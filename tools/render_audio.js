#!/usr/bin/env node
/* Offline renderer for the Godot remake's audio.
   Reads the original cues from ../js/music.js (same notes, tempos and
   arrangement) and renders them with a synthwave-style synth chain, plus a
   set of one-shot SFX and a loopable engine bed. Plain Node, no deps.
   Writes float WAVs to a temp dir and converts them to OGG Vorbis with ffmpeg.

   usage: node tools/render_audio.js [outDir] [tmpDir] [only1,only2,...]          */
"use strict";

const fs = require("fs");
const path = require("path");
const os = require("os");
const { execFileSync } = require("child_process");
const { cues } = require("../js/music.js");

const SR = 44100;
const FFMPEG = process.env.FFMPEG || "/opt/homebrew/bin/ffmpeg";
const OUT_DIR = process.argv[2] || path.join(__dirname, "..", "godot", "assets", "audio");
const TMP_DIR = process.argv[3] || fs.mkdtempSync(path.join(os.tmpdir(), "city-raid-audio-"));
const ONLY = process.argv[4] ? process.argv[4].split(",") : null;
const LOOP_MIN_SECONDS = 40;
const LOOP_TAIL_SECONDS = 8; // reverb/delay tail rendered past the loop end and folded back to the start
// ffmpeg's native Vorbis encoder pads the stream to a multiple of 64 frames, so every loop is
// rendered at an exact multiple of 64 frames (tempo stretched by < 0.002%) and decodes sample-exact.
const FRAME_ALIGN = 64;
const align = (n) => Math.round(n / FRAME_ALIGN) * FRAME_ALIGN;

// ---------------------------------------------------------------- utilities

function rng(seed) { // mulberry32
  let a = seed >>> 0;
  return function () {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const R = rng(0xc17a);
const noise = () => R() * 2 - 1;
const hz = (m) => 440 * Math.pow(2, (m - 69) / 12);
const dbToGain = (db) => Math.pow(10, db / 20);

function blep(t, dt) {
  if (t < dt) { t /= dt; return t + t - t * t - 1; }
  if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; }
  return 0;
}
function sawBL(ph, dt) { return 2 * ph - 1 - blep(ph, dt); }
function sqrBL(ph, dt) {
  let p2 = ph + 0.5; if (p2 >= 1) p2 -= 1;
  return (ph < 0.5 ? 1 : -1) + blep(ph, dt) - blep(p2, dt);
}

class SVF { // TPT state-variable filter (Simper)
  constructor() { this.ic1 = 0; this.ic2 = 0; this.k = 1; this.a1 = 1; this.a2 = 0; this.a3 = 0; this.lp = 0; this.bp = 0; this.hp = 0; }
  set(fc, q) {
    fc = Math.max(10, Math.min(fc, SR * 0.45));
    const g = Math.tan(Math.PI * fc / SR);
    this.k = 1 / q;
    this.a1 = 1 / (1 + g * (g + this.k));
    this.a2 = g * this.a1;
    this.a3 = g * this.a2;
    return this;
  }
  tick(v0) {
    const v3 = v0 - this.ic2;
    const v1 = this.a1 * this.ic1 + this.a2 * v3;
    const v2 = this.ic2 + this.a2 * this.ic1 + this.a3 * v3;
    this.ic1 = 2 * v1 - this.ic1;
    this.ic2 = 2 * v2 - this.ic2;
    this.lp = v2; this.bp = v1; this.hp = v0 - this.k * v1 - v2;
    return v2;
  }
}
class OnePole {
  constructor(fc) { this.z = 0; this.set(fc); }
  set(fc) { this.a = Math.exp(-2 * Math.PI * fc / SR); return this; }
  lp(x) { this.z = x * (1 - this.a) + this.z * this.a; return this.z; }
  hp(x) { return x - this.lp(x); }
}

function stereo(n) { return [new Float32Array(n), new Float32Array(n)]; }

// ------------------------------------------------------------------ effects

class Freeverb {
  constructor(room = 0.82, damp = 0.35, spread = 23) {
    const combs = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
    const aps = [556, 441, 341, 225];
    const mk = (len) => ({ buf: new Float32Array(len), i: 0, fs: 0 });
    this.cl = combs.map(mk); this.cr = combs.map((l) => mk(l + spread));
    this.al = aps.map(mk); this.ar = aps.map((l) => mk(l + spread));
    this.fb = room; this.d1 = damp; this.d2 = 1 - damp;
  }
  comb(c, x) {
    const o = c.buf[c.i];
    c.fs = o * this.d2 + c.fs * this.d1;
    c.buf[c.i] = x + c.fs * this.fb;
    if (++c.i >= c.buf.length) c.i = 0;
    return o;
  }
  ap(a, x) {
    const b = a.buf[a.i];
    a.buf[a.i] = x + b * 0.5;
    if (++a.i >= a.buf.length) a.i = 0;
    return b - x;
  }
  // in-place-safe: reads inL/inR, writes outL/outR (wet only)
  process(inL, inR, outL, outR, width = 1) {
    const hp = new OnePole(220);
    const wet1 = 0.5 * (width / 2 + 0.5), wet2 = 0.5 * ((1 - width) / 2);
    for (let n = 0; n < inL.length; n++) {
      const x = hp.hp((inL[n] + inR[n]) * 0.015);
      let l = 0, r = 0;
      for (let k = 0; k < 8; k++) { l += this.comb(this.cl[k], x); r += this.comb(this.cr[k], x); }
      for (let k = 0; k < 4; k++) { l = this.ap(this.al[k], l); r = this.ap(this.ar[k], r); }
      outL[n] += l * wet1 + r * wet2;
      outR[n] += r * wet1 + l * wet2;
    }
  }
}

// tempo-synced ping-pong delay; adds wet signal into outL/outR
function pingPong(inL, inR, outL, outR, delaySec, fb = 0.42, wet = 1) {
  const D = Math.max(1, Math.round(delaySec * SR));
  const bl = new Float32Array(D), br = new Float32Array(D);
  const lpL = new OnePole(3800), lpR = new OnePole(3800), hpL = new OnePole(260), hpR = new OnePole(260);
  let i = 0;
  for (let n = 0; n < inL.length; n++) {
    const x = (inL[n] + inR[n]) * 0.5;
    const oL = bl[i], oR = br[i];
    bl[i] = x + fb * hpR.hp(lpR.lp(oR));
    br[i] = hpL.hp(lpL.lp(oL));
    if (++i >= D) i = 0;
    outL[n] += oL * wet;
    outR[n] += oR * wet;
  }
}

// ------------------------------------------------------------- instruments

// Lead: two detuned polyBLEP saws (L/R) + centre square, SVF lowpass with envelope.
function leadNote(L, R0, s0, midi, gate, level, opts = {}) {
  const rel = 0.09;
  const n = Math.ceil((gate + rel * 6) * SR);
  const f0 = hz(midi);
  const det = [-0.08, 0.08, 0];
  const ph = [R(), R(), R()];
  const fl = new SVF(), fr = new SVF();
  const glide = gate > 0.09 && !opts.noGlide;
  const keyTrack = Math.pow(f0 / 440, 0.35);
  const sus = 0.72;
  for (let i = 0; i < n; i++) {
    const idx = s0 + i; if (idx >= L.length) break;
    const t = i / SR;
    let semi = glide ? -1 * Math.exp(-t / 0.012) : 0;
    if (t > 0.22) semi += 0.12 * Math.min(1, (t - 0.22) / 0.25) * Math.sin(2 * Math.PI * 5.6 * (t - 0.22));
    let env = (t < 0.004 ? t / 0.004 : sus + (1 - sus) * Math.exp(-(t - 0.004) / 0.16));
    if (t > gate) env *= Math.exp(-(t - gate) / rel);
    const fenv = (t < 0.003 ? t / 0.003 : 0.3 + 0.7 * Math.exp(-(t - 0.003) / 0.1)) * (t > gate ? Math.exp(-(t - gate) / 0.12) : 1);
    if ((i & 7) === 0) { const fc = (600 + 5200 * fenv) * keyTrack; fl.set(fc, 0.95); fr.set(fc, 0.95); }
    const o = [0, 0, 0];
    for (let v = 0; v < 3; v++) {
      const f = f0 * Math.pow(2, (semi + det[v]) / 12);
      const dt = f / SR;
      o[v] = v < 2 ? sawBL(ph[v], dt) : sqrBL(ph[v], dt);
      ph[v] += dt; if (ph[v] >= 1) ph[v] -= 1;
    }
    const xl = o[0] * 0.42 + o[1] * 0.12 + o[2] * 0.3;
    const xr = o[1] * 0.42 + o[0] * 0.12 + o[2] * 0.3;
    L[idx] += fl.tick(xl) * env * level;
    R0[idx] += fr.tick(xr) * env * level;
  }
}

// Pad: four detuned saws, soft lowpass, slow attack/release, wide.
function padNote(L, R0, s0, midi, gate, level) {
  const rel = 0.35;
  const n = Math.ceil((gate + rel * 6) * SR);
  const f0 = hz(midi);
  const det = [-0.13, -0.045, 0.05, 0.12];
  const pan = [0.9, 0.35, 0.65, 0.1]; // left gain share
  const ph = det.map(() => R());
  const fl = new SVF().set(1500, 0.7), fr = new SVF().set(1500, 0.7);
  let sub = 0;
  for (let i = 0; i < n; i++) {
    const idx = s0 + i; if (idx >= L.length) break;
    const t = i / SR;
    let env = 1 - Math.exp(-t / 0.05);
    if (t > gate) env *= Math.exp(-(t - gate) / rel);
    if ((i & 15) === 0) { const fc = 900 + 900 * Math.exp(-t / 0.4); fl.set(fc, 0.7); fr.set(fc, 0.7); }
    let xl = 0, xr = 0;
    for (let v = 0; v < 4; v++) {
      const f = f0 * Math.pow(2, det[v] / 12), dt = f / SR;
      const s = sawBL(ph[v], dt);
      ph[v] += dt; if (ph[v] >= 1) ph[v] -= 1;
      xl += s * pan[v]; xr += s * (1 - pan[v]);
    }
    const s2 = Math.sin(2 * Math.PI * sub) * 0.5; sub += f0 * 0.5 / SR; if (sub >= 1) sub -= 1;
    L[idx] += (fl.tick(xl * 0.5) + s2 * 0.35) * env * level;
    R0[idx] += (fr.tick(xr * 0.5) + s2 * 0.35) * env * level;
  }
}

// Bass: sine sub + saw through enveloped lowpass. Mono.
function bassNote(B, s0, midi, gate, level) {
  const rel = 0.03;
  const n = Math.ceil((gate + rel * 6) * SR);
  const f0 = hz(midi);
  const flt = new SVF();
  let ps = 0, pw = R();
  for (let i = 0; i < n; i++) {
    const idx = s0 + i; if (idx >= B.length) break;
    const t = i / SR;
    let env = t < 0.002 ? t / 0.002 : 0.85 + 0.15 * Math.exp(-t / 0.08);
    if (t > gate) env *= Math.exp(-(t - gate) / rel);
    if ((i & 7) === 0) flt.set(160 + 1900 * Math.exp(-t / 0.06), 1.3);
    const dt = f0 / SR;
    const saw = sawBL(pw, dt); pw += dt; if (pw >= 1) pw -= 1;
    const sine = Math.sin(2 * Math.PI * ps); ps += dt; if (ps >= 1) ps -= 1;
    B[idx] += (sine * 0.62 + flt.tick(saw) * 0.5) * env * level;
  }
}

function kick(L, R0, s0, level) {
  const n = Math.ceil(0.42 * SR);
  let ph = 0;
  const hp = new OnePole(1200);
  for (let i = 0; i < n; i++) {
    const idx = s0 + i; if (idx >= L.length) break;
    const t = i / SR;
    const f = 44 + 120 * Math.exp(-t / 0.032);
    ph += f / SR;
    const body = Math.sin(2 * Math.PI * ph) * (t < 0.0015 ? t / 0.0015 : 1) * Math.exp(-t / 0.2);
    const click = hp.hp(noise()) * Math.exp(-t / 0.0022) * fadeIn(t, 0.0004) * 0.45 + Math.sin(2 * Math.PI * 1700 * t) * Math.exp(-t / 0.004) * 0.25;
    const s = Math.tanh((body + click) * 1.6) * level;
    L[idx] += s; R0[idx] += s;
  }
}

function snare(L, R0, SL, SR0, s0, level, send) {
  const n = Math.ceil(0.32 * SR);
  const bp = new SVF().set(2600, 0.6), hp = new OnePole(900);
  for (let i = 0; i < n; i++) {
    const idx = s0 + i; if (idx >= L.length) break;
    const t = i / SR;
    const nz = noise();
    const sn = (bp.tick(nz) * 0.7 + hp.hp(nz) * 0.45) * Math.exp(-t / 0.075);
    const tone = (Math.sin(2 * Math.PI * (175 + 30 * Math.exp(-t / 0.02)) * t) * 0.8 + Math.sin(2 * Math.PI * 330 * t) * 0.35) * Math.exp(-t / 0.045);
    const s = (sn + tone) * (t < 0.001 ? t / 0.001 : 1) * level;
    L[idx] += s * 0.95; R0[idx] += s;
    SL[idx] += s * send; SR0[idx] += s * send;
  }
}

function hat(L, R0, s0, open, level) {
  const n = Math.ceil((open ? 0.45 : 0.09) * SR);
  const f = new SVF().set(open ? 7200 : 8200, 0.8);
  const tau = open ? 0.11 : 0.017;
  for (let i = 0; i < n; i++) {
    const idx = s0 + i; if (idx >= L.length) break;
    const t = i / SR;
    f.tick(noise());
    const s = f.hp * Math.exp(-t / tau) * (t < 0.0008 ? t / 0.0008 : 1) * level;
    L[idx] += s * (open ? 1.0 : 0.8); R0[idx] += s * (open ? 0.8 : 1.0);
  }
}

// ----------------------------------------------------------------- master

function softClip(x) {
  const a = Math.abs(x), k = 0.62;
  if (a <= k) return x;
  return Math.sign(x) * (k + (1 - k) * Math.tanh((a - k) / (1 - k)));
}

function master(L, R0, targetDb = -1, rmsTarget = 0.2, maxPre = 2.0) {
  let peak = 0, sum = 0;
  for (let i = 0; i < L.length; i++) {
    peak = Math.max(peak, Math.abs(L[i]), Math.abs(R0[i]));
    sum += L[i] * L[i] + R0[i] * R0[i];
  }
  const rms = Math.sqrt(sum / (2 * L.length)) || 1e-9;
  const g = Math.min(rmsTarget / rms, maxPre / (peak || 1));
  let p2 = 0;
  for (let i = 0; i < L.length; i++) {
    L[i] = softClip(L[i] * g); R0[i] = softClip(R0[i] * g);
    p2 = Math.max(p2, Math.abs(L[i]), Math.abs(R0[i]));
  }
  normalize(L, R0, targetDb, p2);
}

function normalize(L, R0, targetDb, knownPeak) {
  let p = knownPeak;
  if (p === undefined) { p = 0; for (let i = 0; i < L.length; i++) p = Math.max(p, Math.abs(L[i]), Math.abs(R0[i])); }
  const g = dbToGain(targetDb) / (p || 1);
  for (let i = 0; i < L.length; i++) { L[i] *= g; R0[i] *= g; }
}

// ------------------------------------------------------------------- music

function renderCue(id, loop) {
  const cue = cues[id];
  const stepDur = 60 / cue.bpm / 4;
  const patSec = cue.steps * stepDur;
  const reps = loop ? Math.ceil(LOOP_MIN_SECONDS / patSec) : 1;
  const loopSamples = align(reps * patSec * SR);
  const stretch = loopSamples / (reps * patSec * SR);
  const tail = loop ? LOOP_TAIL_SECONDS : 6;
  const N = loopSamples + Math.round(tail * SR);

  const lead = stereo(N), pad = stereo(N), drums = stereo(N), dsend = stereo(N);
  const bass = new Float32Array(N);
  const kicks = [];
  const holds = { lead: 0.94, harm: 1.0, bass: 0.8 };

  for (let rep = 0; rep < reps; rep++) {
    for (let st = 0; st < cue.steps; st++) {
      const s0 = Math.round(((rep * cue.steps + st) * stepDur) * SR * stretch);
      for (const nt of cue.lead[st]) leadNote(lead[0], lead[1], s0, nt.midi, nt.dur * stepDur * holds.lead, 0.32);
      for (const nt of cue.harm[st]) padNote(pad[0], pad[1], s0, nt.midi, nt.dur * stepDur * holds.harm, 0.22);
      for (const nt of cue.bass[st]) bassNote(bass, s0, nt.midi, nt.dur * stepDur * holds.bass, 0.55);
      for (const d of cue.drums[st]) {
        if (d === "k") { kick(drums[0], drums[1], s0, 0.95); kicks.push(s0); }
        else if (d === "s") snare(drums[0], drums[1], dsend[0], dsend[1], s0, 0.42, 0.45);
        else if (d === "h") hat(drums[0], drums[1], s0, false, 0.16);
        else if (d === "H") hat(drums[0], drums[1], s0, true, 0.13);
      }
    }
  }

  // sidechain ducking envelope (circular over the loop for looping cues)
  const P = loop ? loopSamples : N;
  const duck = new Float32Array(P);
  const att = Math.round(0.004 * SR), relS = 0.14, dlen = Math.round(0.6 * SR);
  for (const k of kicks) {
    for (let j = 0; j < dlen; j++) {
      const v = j < att ? j / att : Math.exp(-(j - att) / (relS * SR));
      let p = k + j;
      if (p >= P) { if (!loop) break; p -= P; }
      if (v > duck[p]) duck[p] = v;
    }
  }
  for (let i = 0; i < N; i++) {
    const d = duck[loop ? i % P : i];
    const gb = 1 - 0.5 * d, gp = 1 - 0.6 * d;
    bass[i] *= gb; pad[0][i] *= gp; pad[1][i] *= gp;
  }

  // effects
  const mix = stereo(N);
  const revIn = stereo(N);
  const dly = stereo(N);
  pingPong(lead[0], lead[1], dly[0], dly[1], 60 / cue.bpm / 2, 0.45, 1);
  for (let i = 0; i < N; i++) {
    revIn[0][i] = lead[0][i] * 0.22 + pad[0][i] * 0.35 + dsend[0][i] + dly[0][i] * 0.3;
    revIn[1][i] = lead[1][i] * 0.22 + pad[1][i] * 0.35 + dsend[1][i] + dly[1][i] * 0.3;
  }
  const rev = stereo(N);
  new Freeverb(0.84, 0.4).process(revIn[0], revIn[1], rev[0], rev[1], 1);
  const hpL = new OnePole(22), hpR = new OnePole(22);
  for (let i = 0; i < N; i++) {
    const b = bass[i];
    mix[0][i] = hpL.hp(drums[0][i] + b + pad[0][i] * 0.8 + lead[0][i] + dly[0][i] * 0.32 + rev[0][i] * 0.45);
    mix[1][i] = hpR.hp(drums[1][i] + b + pad[1][i] * 0.8 + lead[1][i] + dly[1][i] * 0.32 + rev[1][i] * 0.45);
  }

  if (loop) {
    // fold the tail past the loop end back onto the start
    const out = stereo(loopSamples);
    for (let c = 0; c < 2; c++) {
      out[c].set(mix[c].subarray(0, loopSamples));
      for (let i = loopSamples, j = 0; i < N; i++, j++) out[c][j % loopSamples] += mix[c][i];
    }
    master(out[0], out[1]);
    return { data: out, loopSamples, reps, patSec };
  }
  // stinger: trim trailing silence, short fade
  master(mix[0], mix[1]);
  let end = N;
  const thr = dbToGain(-62);
  while (end > 0 && Math.abs(mix[0][end - 1]) < thr && Math.abs(mix[1][end - 1]) < thr) end--;
  end = Math.min(N, end + Math.round(0.05 * SR));
  const out = [mix[0].slice(0, end), mix[1].slice(0, end)];
  fadeOut(out, 0.25);
  return { data: out, loopSamples: null, reps: 1, patSec };
}

function fadeOut(st, sec) {
  const n = st[0].length, f = Math.min(n, Math.round(sec * SR));
  for (let i = 0; i < f; i++) {
    const g = Math.pow((f - i) / f, 2);
    st[0][n - 1 - (f - 1 - i)] *= g;
    st[1][n - 1 - (f - 1 - i)] *= g;
  }
}

// --------------------------------------------------------------------- SFX

function sfxBuffer(sec) { return stereo(Math.round(sec * SR)); }
function addMono(st, fn, from = 0, pan = 0.5) {
  const n = st[0].length;
  const gl = Math.sqrt(1 - pan), gr = Math.sqrt(pan);
  for (let i = from; i < n; i++) {
    const v = fn((i - from) / SR, i - from);
    if (v === null) break;
    st[0][i] += v * gl; st[1][i] += v * gr;
  }
}
function withReverb(st, room, damp, wet) {
  const r = stereo(st[0].length);
  new Freeverb(room, damp).process(st[0], st[1], r[0], r[1], 1);
  for (let i = 0; i < st[0].length; i++) { st[0][i] += r[0][i] * wet; st[1][i] += r[1][i] * wet; }
}
function finishSfx(st, peakDb, fade = 0.03) {
  normalize(st[0], st[1], 1.5); // drive ~+1.5 dB into the soft clipper, then set the final peak
  for (let i = 0; i < st[0].length; i++) { st[0][i] = softClip(st[0][i]); st[1][i] = softClip(st[1][i]); }
  normalize(st[0], st[1], peakDb);
  const a = Math.round(0.001 * SR); // 1 ms de-click fade-in
  for (let i = 0; i < a; i++) { st[0][i] *= i / a; st[1][i] *= i / a; }
  fadeOut(st, fade);
  return st;
}
function fadeIn(t, a) { return t < a ? t / a : 1; }

function bell(f, level, decay = 0.35) {
  // simple 2-op FM bell
  return (t) => {
    const idx = 1.8 * Math.exp(-t / 0.08) + 0.25;
    const m = Math.sin(2 * Math.PI * f * 2 * t) * idx;
    return (Math.sin(2 * Math.PI * f * t + m) + 0.25 * Math.sin(2 * Math.PI * f * 3.01 * t) * Math.exp(-t / 0.05))
      * Math.exp(-t / decay) * fadeIn(t, 0.002) * level;
  };
}

const SFX = {
  shot() {
    const st = sfxBuffer(0.2);
    let ph = 0;
    const lp = new SVF().set(5500, 0.8), hp = new OnePole(2500);
    addMono(st, (t) => {
      const f = 250 + 2100 * Math.exp(-t / 0.035);
      ph += f / SR; if (ph >= 1) ph -= 1;
      const zap = lp.tick(sqrBL(ph, f / SR) * 0.6 + sawBL(ph, f / SR) * 0.4) * Math.exp(-t / 0.045) * fadeIn(t, 0.001);
      const tick = hp.hp(noise()) * Math.exp(-t / 0.01) * 0.6;
      const thump = Math.sin(2 * Math.PI * (60 * t + 90 * 0.025 * (1 - Math.exp(-t / 0.025)))) * Math.exp(-t / 0.035) * 0.7;
      return zap * 0.7 + tick + thump;
    });
    withReverb(st, 0.5, 0.5, 0.18);
    return finishSfx(st, -3, 0.04);
  },
  explode() { return boom(1.2, 1); },
  crash() { return boom(1.6, 1.45); },
  fuel() {
    const st = sfxBuffer(0.9);
    let ph = 0; const lp = new SVF().set(2200, 0.7);
    addMono(st, (t) => {
      if (t > 0.3) return 0;
      const f = 380 * Math.pow(2.4, t / 0.28); ph += f / SR; if (ph >= 1) ph -= 1;
      return lp.tick(sqrBL(ph, f / SR)) * 0.18 * fadeIn(t, 0.01) * (1 - t / 0.3);
    });
    [[659.25, 0], [987.77, 0.07], [1318.5, 0.14]].forEach(([f, at], k) =>
      addMono(st, bell(f, 0.5, 0.22 + k * 0.05), Math.round(at * SR), 0.35 + k * 0.15));
    withReverb(st, 0.7, 0.4, 0.3);
    return finishSfx(st, -3, 0.15);
  },
  warn() {
    const st = sfxBuffer(0.32);
    const ph = [0, 0]; const lp = new SVF().set(3800, 0.9);
    addMono(st, (t) => {
      const g = (t < 0.18 ? fadeIn(t, 0.004) : Math.exp(-(t - 0.18) / 0.012));
      if (g < 1e-4) return 0;
      const fs = [880, 1318.5];
      let s = 0;
      for (let v = 0; v < 2; v++) { const f = fs[v] * (1 + 0.004 * Math.sin(2 * Math.PI * 30 * t)); s += sqrBL(ph[v], f / SR) * (v ? 0.35 : 0.6); ph[v] += f / SR; if (ph[v] >= 1) ph[v] -= 1; }
      return lp.tick(s) * g;
    });
    withReverb(st, 0.5, 0.5, 0.15);
    return finishSfx(st, -4, 0.05);
  },
  life() {
    const st = sfxBuffer(1.1);
    [[659.25, 0], [987.77, 0.06], [1318.5, 0.12], [1975.5, 0.18]].forEach(([f, at], k) =>
      addMono(st, bell(f, 0.45, 0.3 + k * 0.06), Math.round(at * SR), 0.3 + k * 0.13));
    withReverb(st, 0.78, 0.35, 0.32);
    return finishSfx(st, -3, 0.2);
  },
  clear() {
    const st = sfxBuffer(1.6);
    const dry = sfxBuffer(1.6);
    [[72, 0, 0.1], [76, 0.11, 0.1], [79, 0.22, 0.32]].forEach(([m, at, gate]) => {
      leadNote(dry[0], dry[1], Math.round(at * SR), m, gate, 0.35, { noGlide: true });
      addMono(dry, bell(hz(m + 12), 0.12, 0.25), Math.round(at * SR));
    });
    for (let c = 0; c < 2; c++) st[c].set(dry[c]);
    pingPong(dry[0], dry[1], st[0], st[1], 60 / 150 / 2, 0.35, 0.3);
    withReverb(st, 0.8, 0.35, 0.3);
    return finishSfx(st, -3, 0.25);
  },
  hit() {
    const st = sfxBuffer(0.14);
    const parts = [2410, 3730, 5290, 7120, 9050];
    const hp = new OnePole(4000);
    addMono(st, (t) => {
      let s = 0;
      parts.forEach((f, k) => { s += Math.sin(2 * Math.PI * f * t + k) * Math.exp(-t / (0.028 / (1 + k * 0.4))) * 0.22; });
      return s * fadeIn(t, 0.0005) + hp.hp(noise()) * Math.exp(-t / 0.006) * 0.7;
    });
    withReverb(st, 0.4, 0.5, 0.12);
    return finishSfx(st, -6, 0.03);
  },
  ui() {
    const st = sfxBuffer(0.18);
    [[1046.5, 0], [1568, 0.045]].forEach(([f, at]) => addMono(st, (t) =>
      (Math.sin(2 * Math.PI * f * t) + 0.15 * Math.sin(2 * Math.PI * f * 2 * t)) * Math.exp(-t / 0.035) * fadeIn(t, 0.002) * 0.5,
      Math.round(at * SR)));
    addMono(st, (t) => Math.sin(2 * Math.PI * 180 * t) * Math.exp(-t / 0.012) * 0.3);
    withReverb(st, 0.45, 0.5, 0.12);
    return finishSfx(st, -8, 0.04);
  },
  engine() {
    // 4 s seamless bed. Tonal parts are exactly periodic in 4 s (all freqs are multiples of 0.25 Hz);
    // the noise parts are rendered long and the overhang is equal-power crossfaded into the start.
    const LEN = align(4 * SR), X = Math.round(0.5 * SR), WARM = SR;
    const N = WARM + LEN + X;
    const nz = stereo(N);
    const lpA = new SVF().set(850, 0.6), lpB = new SVF().set(850, 0.6);
    const bpA = new SVF().set(380, 1.2), bpB = new SVF().set(380, 1.2);
    const hiA = new SVF().set(2600, 0.9), hiB = new SVF().set(2600, 0.9);
    for (let i = 0; i < N; i++) {
      const a = noise(), b = noise();
      lpA.tick(a); lpB.tick(b); bpA.tick(a); bpB.tick(b); hiA.tick(a * 0.5); hiB.tick(b * 0.5);
      nz[0][i] = lpA.lp * 0.55 + bpA.bp * 0.5 + hiA.bp * 0.08;
      nz[1][i] = lpB.lp * 0.55 + bpB.bp * 0.5 + hiB.bp * 0.08;
    }
    const st = stereo(LEN);
    const T = LEN / SR, q = (f) => Math.round(f * T) / T; // whole cycles per loop
    for (let i = 0; i < LEN; i++) {
      const t = i / SR;
      let l = nz[0][WARM + i], r = nz[1][WARM + i];
      if (i < X) {
        const u = i / X, gin = Math.sin(u * Math.PI / 2), gout = Math.cos(u * Math.PI / 2);
        l = l * gin + nz[0][WARM + LEN + i] * gout;
        r = r * gin + nz[1][WARM + LEN + i] * gout;
      }
      const whoosh = 0.85 + 0.15 * Math.sin(2 * Math.PI * q(0.5) * t) + 0.05 * Math.sin(2 * Math.PI * q(1.25) * t + 1);
      // turbine hum (fundamental 55 Hz with odd-ish harmonics), slight beating
      const hum = Math.sin(2 * Math.PI * q(55) * t) * 0.32 + Math.sin(2 * Math.PI * q(110.25) * t) * 0.16
        + Math.sin(2 * Math.PI * q(165) * t + 0.6) * 0.08 + Math.sin(2 * Math.PI * q(220.5) * t + 1.1) * 0.04;
      const humL = hum * (0.9 + 0.1 * Math.sin(2 * Math.PI * q(0.25) * t));
      // high whine with periodic vibrato
      const wp = 2 * Math.PI * q(3200) * t + 6 * Math.sin(2 * Math.PI * q(0.5) * t);
      const whine = Math.sin(wp) * 0.03 + Math.sin(1.5 * wp) * 0.012;
      st[0][i] = l * whoosh + humL + whine;
      st[1][i] = r * whoosh + humL * 0.97 + whine;
    }
    normalize(st[0], st[1], -6);
    return st;
  }
};

function boom(sec, size) {
  const st = sfxBuffer(sec);
  const body = new SVF(), body2 = new SVF(), hp = new OnePole(3000), crk = new OnePole(1500);
  let ph = 0, brown = 0;
  const parts = size > 1.2 ? [233, 371, 587, 811, 1187, 1663] : [];
  addMono(st, (t) => {
    const f = 26 + 62 * Math.exp(-t / (0.35 * size));
    ph += f / SR;
    const sub = Math.tanh(2 * Math.sin(2 * Math.PI * ph)) * Math.exp(-t / (0.33 * size)) * fadeIn(t, 0.002) * 0.9;
    const w = noise();
    brown = (brown + w * 0.08) * 0.985;
    body.set(120 + 3200 * Math.exp(-t / (0.12 * size)), 0.8);
    const nb = body.tick(w * 0.6 + brown * 2) * Math.exp(-t / (0.28 * size)) * fadeIn(t, 0.003) * 1.1;
    body2.set(70 + 500 * Math.exp(-t / (0.4 * size)), 1.1);
    const rumble = body2.tick(brown * 3) * Math.exp(-t / (0.45 * size)) * 0.9;
    const transient = hp.hp(w) * Math.exp(-t / 0.012) * 0.8;
    const crackle = (R() < 0.004 * Math.exp(-t / 0.35) ? (R() * 2 - 1) * 3 : 0);
    let metal = 0;
    parts.forEach((pf, k) => { metal += Math.sin(2 * Math.PI * pf * t + k * 1.7) * Math.exp(-t / (0.55 / (1 + k * 0.35))) * 0.07; });
    const debris = size > 1.2 && t > 0.18 && t < 1.1 && R() < 0.0025 ? (R() * 2 - 1) * 1.5 * Math.exp(-(t - 0.18) / 0.4) : 0;
    return Math.tanh(1.0 * (sub + nb + rumble + transient + crk.hp(crackle + debris) + metal * fadeIn(t, 0.004)));
  });
  withReverb(st, size > 1.2 ? 0.86 : 0.8, 0.45, 0.35);
  return finishSfx(st, -2, 0.3 * size);
}

// ------------------------------------------------------------------ output

function writeWav(file, st) {
  const n = st[0].length, ch = 2;
  const buf = Buffer.alloc(44 + n * ch * 4);
  buf.write("RIFF", 0); buf.writeUInt32LE(36 + n * ch * 4, 4); buf.write("WAVE", 8);
  buf.write("fmt ", 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(3, 20); buf.writeUInt16LE(ch, 22);
  buf.writeUInt32LE(SR, 24); buf.writeUInt32LE(SR * ch * 4, 28); buf.writeUInt16LE(ch * 4, 32); buf.writeUInt16LE(32, 34);
  buf.write("data", 36); buf.writeUInt32LE(n * ch * 4, 40);
  let o = 44;
  for (let i = 0; i < n; i++) { buf.writeFloatLE(st[0][i], o); buf.writeFloatLE(st[1][i], o + 4); o += 8; }
  fs.writeFileSync(file, buf);
}

function toOgg(wav, ogg) {
  // libvorbis is preferred when the local ffmpeg has it; otherwise the native encoder.
  let enc = "libvorbis";
  try {
    const list = execFileSync(FFMPEG, ["-hide_banner", "-encoders"], { encoding: "utf8" });
    if (!/libvorbis/.test(list)) enc = "vorbis";
  } catch (e) { enc = "vorbis"; }
  const args = ["-y", "-loglevel", "error", "-i", wav, "-c:a", enc, "-q:a", "6"];
  if (enc === "vorbis") args.push("-strict", "-2");
  args.push(ogg);
  execFileSync(FFMPEG, args);
}

// pad one-shots with silence to a 64-frame boundary (+ a spare block the encoder may drop)
function padOneShot(st) {
  const n = Math.ceil((st[0].length + 2048) / FRAME_ALIGN) * FRAME_ALIGN;
  const out = stereo(n); out[0].set(st[0]); out[1].set(st[1]);
  return out;
}

function decodedFrames(ogg) {
  const raw = execFileSync(FFMPEG, ["-v", "error", "-i", ogg, "-f", "f32le", "-ac", "2", "-"], { maxBuffer: 1 << 30 });
  return raw.length / 8;
}

function main() {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  fs.mkdirSync(TMP_DIR, { recursive: true });
  const report = [];
  const emit = (name, st, extra) => {
    const wav = path.join(TMP_DIR, name + ".wav");
    const ogg = path.join(OUT_DIR, name + ".ogg");
    if (!(extra && extra.loop)) st = padOneShot(st);
    writeWav(wav, st);
    toOgg(wav, ogg);
    const got = decodedFrames(ogg);
    if (extra && extra.loop && got !== st[0].length) throw new Error(name + ": decoded " + got + " frames, expected " + st[0].length);
    report.push(Object.assign({ name: name + ".ogg", samples: st[0].length, seconds: +(st[0].length / SR).toFixed(6) }, extra));
    console.log("rendered", name, (st[0].length / SR).toFixed(3) + "s", extra ? JSON.stringify(extra) : "");
  };
  const want = (n) => !ONLY || ONLY.includes(n);

  for (const id of ["title", "p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7", "p8", "p9"]) {
    if (!want("music_" + id)) continue;
    const r = renderCue(id, true);
    emit("music_" + id, r.data, { loop: true, loopSamples: r.loopSamples, loopSeconds: r.loopSamples / SR, repeats: r.reps, bpm: cues[id].bpm, bars: cues[id].steps / 16 });
  }
  for (const id of ["win", "over"]) {
    if (!want("music_" + id)) continue;
    emit("music_" + id, renderCue(id, false).data, { loop: false });
  }
  for (const k of Object.keys(SFX)) {
    if (!want("sfx_" + k)) continue;
    emit("sfx_" + k, SFX[k](), k === "engine" ? { loop: true, loopSamples: align(4 * SR), loopSeconds: align(4 * SR) / SR } : { loop: false });
  }
  fs.writeFileSync(path.join(TMP_DIR, "report.json"), JSON.stringify(report, null, 2));
  console.log("wav dir:", TMP_DIR);
}

main();
