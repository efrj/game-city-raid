/* Original flight cues in the manner of a Super Nintendo shooter:
   square brass, a galloping bass, noise drums and a tempo-synced echo.
   These are not arrangements of any Nintendo piece. */
(function (root, factory) {
  var api = factory();
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  if (root && root.Sfx) api.install(root.Sfx);
})(typeof globalThis !== "undefined" ? globalThis : this, function () {
  "use strict";

  var NAMES = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
  var DUR = { 1: 16, 2: 8, 4: 4, 8: 2, 16: 1 };
  var DRUMS = {
    hero: "k.h.s.h.k.h.s.H.",
    drive: "k.h.sh.hk.h.s.h.",
    half: "k...s...k...s..H",
    fast: "khshkhshkhshkhsh",
    tense: "k.k.s.h.kk.ss.h."
  };
  var FILLS = {
    hero: "k.h.s.sskkh.s.H.",
    drive: "k.h.s.sskkh.s.H."
  };

  function midiOf(name) {
    var m = /^([A-G])([#b]?)(-?\d+)$/.exec(name);
    if (!m) throw new Error("nota " + name);
    var n = NAMES[m[1]];
    if (m[2] === "#") n += 1;
    if (m[2] === "b") n -= 1;
    return (+m[3] + 1) * 12 + n;
  }

  function stepsOf(token) {
    var dotted = /\.$/.test(token);
    var n = DUR[parseInt(token, 10)];
    if (!n) throw new Error("duracao " + token);
    return dotted ? Math.floor(n * 1.5) : n;
  }

  function parseTrack(str) {
    var ev = [];
    var at = 0;
    var parts = str.trim().split(/\s+/);
    var i, tok, slash, name, dur;
    for (i = 0; i < parts.length; i++) {
      tok = parts[i];
      slash = tok.lastIndexOf("/");
      if (slash < 0) throw new Error(tok);
      name = tok.slice(0, slash);
      dur = stepsOf(tok.slice(slash + 1));
      if (name !== "R") ev.push({ at: at, midi: midiOf(name), dur: dur });
      at += dur;
    }
    return { events: ev, steps: at };
  }

  function bins(events, steps) {
    var out = [];
    var i;
    for (i = 0; i < steps; i++) out.push([]);
    for (i = 0; i < events.length; i++) {
      if (events[i].at < 0 || events[i].at >= steps) throw new Error("passo " + events[i].at);
      out[events[i].at].push(events[i]);
    }
    return out;
  }

  function makeBass(style, roots) {
    var ev = [];
    var b, i, root, pat, at;
    for (b = 0; b < roots.length; b++) {
      root = roots[b];
      if (style === "gallop") {
        pat = [0, 12, 0, 7, 0, 12, 7, 0];
        at = [0, 2, 4, 6, 8, 10, 12, 14];
        for (i = 0; i < 8; i++) ev.push({ at: b * 16 + at[i], midi: root + pat[i], dur: 2 });
      } else if (style === "octave") {
        for (i = 0; i < 8; i++) ev.push({ at: b * 16 + i * 2, midi: root + (i % 2 ? 12 : 0), dur: 2 });
      } else if (style === "pulse") {
        for (i = 0; i < 4; i++) ev.push({ at: b * 16 + i * 4, midi: root, dur: 3 });
      } else {
        ev.push({ at: b * 16, midi: root, dur: 6 });
        ev.push({ at: b * 16 + 8, midi: root + 7, dur: 6 });
      }
    }
    return ev;
  }

  function makeDrums(style, bars) {
    var pat = DRUMS[style];
    var fill = FILLS[style];
    var total = bars * 16;
    var out = [];
    var bar, i, src, ch, idx;
    if (pat.length !== 16) throw new Error("bateria " + style);
    for (i = 0; i < total; i++) out.push([]);
    for (bar = 0; bar < bars; bar++) {
      src = fill && bar === bars - 1 ? fill : pat;
      for (i = 0; i < 16; i++) {
        ch = src.charAt(i);
        idx = bar * 16 + i;
        if (ch === "k" || ch === "x") out[idx].push("k");
        if (ch === "s" || ch === "S") out[idx].push("s");
        if (ch === "h" || ch === "x" || ch === "S") out[idx].push("h");
        if (ch === "H") out[idx].push("H");
      }
    }
    return out;
  }

  function rootsOf(str) {
    var parts = str.trim().split(/\s+/);
    var i, out = [];
    for (i = 0; i < parts.length; i++) out.push(midiOf(parts[i]));
    return out;
  }

  function cue(bpm, bass, drum, roots, lead, harm) {
    var r = rootsOf(roots);
    var a = parseTrack(lead);
    var h = parseTrack(harm);
    var steps = r.length * 16;
    if (a.steps !== steps || h.steps !== steps) {
      throw new Error("compasso " + a.steps + "/" + h.steps + " esperado " + steps);
    }
    return {
      bpm: bpm,
      steps: steps,
      lead: bins(a.events, steps),
      harm: bins(h.events, steps),
      bass: bins(makeBass(bass, r), steps),
      drums: makeDrums(drum, r.length)
    };
  }

  var cues = {
    title: cue(148, "gallop", "hero", "C2 A1 F1 G1 F1 C2 G1 C2",
      "G4/8 C5/8 E5/8 G5/8 E5/8 C5/8 D5/4 \
       E5/8 G5/8 A5/4 G5/8 E5/8 D5/8 C5/8 \
       D5/4 F5/8 G5/8 E5/4 D5/8 C5/8 \
       D5/8 E5/8 G5/4 E5/8 D5/8 C5/4 \
       C5/4 B4/8 C5/8 D5/4 E5/4 \
       G5/8 E5/8 C5/4 A4/8 G4/8 E4/4 \
       F4/4 A4/4 G4/8 F4/8 E4/4 \
       D4/8 E4/8 G4/4 E4/8 D4/8 C4/4",
      "E4/2 G4/2 E4/2 C5/2 A3/2 C4/2 B3/2 D4/2 \
       A3/2 C4/2 E4/2 G4/2 B3/2 D4/2 E4/2 C5/2"),
    p0: cue(132, "gallop", "hero", "A1 F1 C2 G1",
      "A4/4 C5/8 E5/4 D5/8 C5/4 \
       A4/8 C5/4 E5/8 A5/4 G5/8 E5/8 \
       E5/4 D5/8 C5/4 A4/8 G4/4 \
       A4/8 C5/8 E5/4 D5/8 C5/8 A4/4",
      "E4/2 C5/2 A3/2 C4/2 G4/2 E4/2 B3/2 D4/2"),
    p1: cue(158, "gallop", "drive", "G2 E2 C2 D2",
      "D5/8 B4/8 D5/8 G5/4 B5/8 G5/4 \
       A5/4 G5/8 E5/4 D5/8 B4/4 \
       C5/8 E5/8 G5/8 E5/8 G5/4 D5/8 B4/8 \
       D5/8 F#5/8 A5/4 G5/8 D5/8 B4/4",
      "B3/2 D4/2 G3/2 B3/2 E4/2 G4/2 A3/2 F#4/2"),
    p2: cue(124, "half", "half", "D2 Bb1 F2 C2",
      "D4/4 F4/4 A4/4 D5/4 \
       C5/2 A4/4 F4/4 \
       G4/4 A4/4 D5/2 \
       A4/4 G4/8 F4/4 E4/8 D4/4",
      "A3/2 D4/2 F3/2 Bb3/2 A3/2 C4/2 G3/2 E4/2"),
    p3: cue(118, "half", "half", "F#2 D2 B1 C#2",
      "F#4/4 A4/8 C#5/4 B4/8 A4/4 \
       F#4/2 A4/4 E4/4 \
       F#4/4 E4/4 D4/2 \
       E4/4 F#4/8 A4/4 G#4/8 F#4/4",
      "C#4/2 F#4/2 A3/2 D4/2 F#3/2 B3/2 G#3/2 E4/2"),
    p4: cue(166, "pulse", "fast", "E2 C2 G2 D2",
      "E5/16 G5/16 B5/16 E6/16 B5/16 G5/16 E5/16 G5/16 E5/16 G5/16 B5/16 D6/16 B5/16 G5/16 E5/16 B4/16 \
       C5/16 E5/16 G5/16 C6/16 G5/16 E5/16 C5/16 E5/16 C5/16 E5/16 G5/16 C6/16 E6/16 C6/16 G5/16 E5/16 \
       D5/16 G5/16 B5/16 D6/16 B5/16 G5/16 D5/16 G5/16 B4/16 D5/16 G5/16 B5/16 D6/16 B5/16 G5/16 D5/16 \
       D5/16 F#5/16 A5/16 D6/16 A5/16 F#5/16 D5/16 A5/16 D5/16 F#5/16 A5/16 C6/16 A5/16 F#5/16 D5/16 A4/16",
      "B3/2 E4/2 G3/2 C4/2 B3/2 D4/2 A3/2 D4/2"),
    p5: cue(150, "gallop", "hero", "Bb2 G2 Eb2 F2",
      "Bb4/4 D5/4 F5/8 D5/8 Bb4/4 \
       G4/4 Bb4/8 D5/4 C5/8 Bb4/4 \
       G4/8 Bb4/4 Eb5/4 D5/8 C5/4 \
       D5/4 C5/8 Bb4/4 A4/8 Bb4/4",
      "D4/2 F4/2 B3/2 D4/2 Bb3/2 Eb4/2 C4/2 A4/2"),
    p6: cue(176, "octave", "fast", "A2 F#2 D2 E2",
      "A4/8 C#5/8 E5/4 A5/8 E5/8 C#5/4 \
       F#4/8 A4/8 C#5/4 A4/8 F#4/8 E4/4 \
       D5/8 C#5/8 D5/4 A4/8 F#4/8 E4/4 \
       E4/8 A4/4 C#5/8 E5/4 D5/8 C#5/8",
      "C#4/2 E4/2 C#4/2 F#4/2 A3/2 D4/2 B3/2 E4/2"),
    p7: cue(142, "half", "tense", "C2 Ab1 Eb2 Bb1",
      "C5/8 R/8 Eb5/8 G5/8 R/8 Eb5/4 C5/8 \
       C5/4 G4/8 C5/8 Eb5/4 D5/8 C5/8 \
       Bb4/8 C5/4 Eb5/8 D5/4 C5/8 Bb4/8 \
       C5/8 Eb5/8 G5/4 Eb5/8 C5/4 G4/8",
      "Eb4/2 G4/2 C4/2 Eb4/2 Bb3/2 Eb4/2 D4/2 F4/2"),
    p8: cue(128, "pulse", "hero", "Eb2 C2 Ab1 Bb1",
      "Eb5/4. Bb4/8 Eb5/4. G5/8 \
       Eb5/4 C5/4 Bb4/2 \
       Ab4/4. C5/8 Bb4/4 Ab4/8 G4/8 \
       Bb4/4. Ab4/8 G4/8 Bb4/8 Eb5/4",
      "G4/2 Bb4/2 E4/2 G4/2 C4/2 Eb4/2 D4/2 F4/2"),
    p9: cue(160, "gallop", "tense", "E2 F2 E2 D2",
      "E4/8 F4/8 E4/8 B4/4 E5/8 B4/4 \
       F4/8 E4/8 F4/4 A4/4 E4/4 \
       E4/8 F4/8 G4/8 A4/8 B4/4 E4/4 \
       D4/8 E4/8 F4/4 E4/4 D4/4",
      "B3/2 E4/2 A3/2 C4/2 B3/2 E4/2 A3/2 D4/2"),
    win: cue(136, "gallop", "hero", "C2 F1 G1 C2",
      "C5/4 E5/4 G5/4 C6/4 \
       A5/4 G5/8 F5/4 E5/8 D5/4 \
       B4/8 D5/4 G5/4 F5/8 E5/4 \
       E5/8 D5/8 C5/2 E4/4",
      "E4/2 G4/2 A3/2 C4/2 B3/2 D4/2 E4/2 G4/2"),
    over: cue(80, "half", "half", "A1 D2",
      "A4/2 E4/4 C4/4 A4/4 G4/4 E4/2",
      "E4/2 C4/2 F4/2 D4/2")
  };

  function hz(m) { return 440 * Math.pow(2, (m - 69) / 12); }

  function install(Sfx) {
    var wanted = null;
    var held = false;
    var currentId = null;
    var step = 0;
    var nextTime = 0;
    var timer = null;
    var bus = null;
    var delay = null;
    var echoSend = null;
    var audible = null;
    var noiseBuf = null;
    var live = [];

    function ctx() { return Sfx.ctx; }

    function ensure() {
      var c = ctx();
      if (!c || bus) return;
      bus = c.createGain();
      bus.gain.value = 0.0001;
      var comp = c.createDynamicsCompressor();
      comp.threshold.value = -16;
      comp.knee.value = 8;
      comp.ratio.value = 3;
      comp.attack.value = 0.004;
      comp.release.value = 0.12;
      bus.connect(comp);
      comp.connect(c.destination);
      delay = c.createDelay(1);
      delay.delayTime.value = 0.2;
      var fb = c.createGain();
      fb.gain.value = 0.28;
      var tone = c.createBiquadFilter();
      tone.type = "lowpass";
      tone.frequency.value = 2400;
      echoSend = c.createGain();
      echoSend.gain.value = 0.55;
      echoSend.connect(delay);
      delay.connect(tone);
      tone.connect(fb);
      fb.connect(delay);
      tone.connect(bus);
      var frames = Math.floor(c.sampleRate * 0.4);
      noiseBuf = c.createBuffer(1, frames, c.sampleRate);
      var data = noiseBuf.getChannelData(0);
      var i;
      for (i = 0; i < frames; i++) data[i] = Math.random() * 2 - 1;
    }

    function setAudible(on) {
      if (!bus || audible === on) return;
      audible = on;
      Sfx.musicOn = on;
      bus.gain.setTargetAtTime(on ? 0.8 : 0.0001, ctx().currentTime, 0.04);
    }

    function silenceLive() {
      var c = ctx();
      if (!c) { live = []; return; }
      var t = c.currentTime;
      var i;
      for (i = 0; i < live.length; i++) {
        try { live[i].stop(t); } catch (err) { /* already ended */ }
      }
      live = [];
    }

    function env(g, t, dur, peak) {
      var attack = t + Math.min(0.02, Math.max(0.005, dur * 0.35));
      var end = Math.max(t + Math.max(0.03, dur), attack + 0.02);
      g.gain.setValueAtTime(0.0001, t);
      g.gain.exponentialRampToValueAtTime(Math.max(0.0002, peak), attack);
      g.gain.exponentialRampToValueAtTime(0.0001, end);
      return end;
    }

    function voice(midi, t, dur, peak, color) {
      var c = ctx();
      var osc = c.createOscillator();
      var osc2 = null;
      var g = c.createGain();
      var filter = c.createBiquadFilter();
      filter.type = "lowpass";
      osc.type = "square";
      osc.frequency.setValueAtTime(hz(midi), t);
      if (color === "lead" && dur > 0.09) {
        osc.frequency.setValueAtTime(hz(midi - 1), t);
        osc.frequency.exponentialRampToValueAtTime(hz(midi), t + 0.035);
      }
      var bite = Math.min(0.03, Math.max(0.008, dur * 0.3));
      filter.frequency.setValueAtTime(color === "bass" ? 280 : 500, t);
      filter.frequency.exponentialRampToValueAtTime(color === "bass" ? 520 : 2100, t + bite);
      if (dur > bite + 0.015) {
        filter.frequency.exponentialRampToValueAtTime(color === "bass" ? 240 : 780, t + dur);
      }
      var end = env(g, t, dur, peak);
      osc.connect(filter);
      if (color === "lead") {
        osc2 = c.createOscillator();
        osc2.type = "square";
        osc2.detune.value = 9;
        osc.detune.value = -7;
        osc2.frequency.setValueAtTime(hz(midi), t);
        osc2.connect(filter);
        osc2.start(t);
        osc2.stop(end + 0.02);
        live.push(osc2);
      }
      filter.connect(g);
      g.connect(bus);
      if (color === "lead" && echoSend) g.connect(echoSend);
      osc.start(t);
      osc.stop(end + 0.02);
      live.push(osc);
      if (live.length > 200) live.splice(0, live.length - 200);
    }

    function hit(kind, t) {
      var c = ctx();
      if (kind === "k") {
        var osc = c.createOscillator();
        var g = c.createGain();
        osc.type = "sine";
        osc.frequency.setValueAtTime(168, t);
        osc.frequency.exponentialRampToValueAtTime(48, t + 0.08);
        var end = env(g, t, 0.12, 0.28);
        osc.connect(g);
        g.connect(bus);
        osc.start(t);
        osc.stop(end + 0.02);
        live.push(osc);
        return;
      }
      var src = c.createBufferSource();
      src.buffer = noiseBuf;
      var filter = c.createBiquadFilter();
      var g = c.createGain();
      var dur = kind === "H" ? 0.16 : kind === "s" ? 0.11 : 0.035;
      var peak = kind === "s" ? 0.16 : kind === "H" ? 0.07 : 0.045;
      if (kind === "s") {
        filter.type = "bandpass";
        filter.frequency.value = 1800;
        filter.Q.value = 0.7;
      } else {
        filter.type = "highpass";
        filter.frequency.value = kind === "H" ? 6000 : 7500;
      }
      var end = env(g, t, dur, peak);
      src.connect(filter);
      filter.connect(g);
      g.connect(bus);
      src.start(t);
      src.stop(end + 0.02);
      live.push(src);
    }

    function playStep(song, index, t, stepDur) {
      var i, note, kind;
      var tracks = ["lead", "harm", "bass"];
      var peaks = { lead: 0.09, harm: 0.04, bass: 0.13 };
      var holds = { lead: 0.94, harm: 1, bass: 0.62 };
      var tr;
      for (tr = 0; tr < tracks.length; tr++) {
        kind = tracks[tr];
        var list = song[kind][index];
        for (i = 0; i < list.length; i++) {
          note = list[i];
          voice(note.midi, t, note.dur * stepDur * holds[kind], peaks[kind], kind);
        }
      }
      var drums = song.drums[index];
      for (i = 0; i < drums.length; i++) hit(drums[i], t);
    }

    function pump() {
      var c = ctx();
      if (!c || !currentId || held || Sfx.muted) return;
      var song = cues[currentId];
      if (!song) return;
      var now = c.currentTime;
      var stepDur = 60 / song.bpm / 4;
      if (nextTime < now) nextTime = now + 0.06;
      var guard = 0;
      while (nextTime < now + 0.2 && guard < 24) {
        playStep(song, step % song.steps, nextTime, stepDur);
        step += 1;
        nextTime += stepDur;
        guard += 1;
      }
    }

    function score(id, hold) {
      var c = ctx();
      wanted = id || null;
      held = !!hold;
      if (!c) return;
      if (c.state === "suspended") c.resume();
      ensure();
      if (Sfx.muted || !wanted || !cues[wanted]) {
        currentId = null;
        setAudible(false);
        silenceLive();
        Sfx.musicOn = false;
        return;
      }
      if (currentId !== wanted) {
        silenceLive();
        currentId = wanted;
        step = 0;
        nextTime = 0;
        delay.delayTime.setTargetAtTime(60 / cues[wanted].bpm / 2, c.currentTime, 0.05);
      }
      setAudible(!held);
      if (held) silenceLive();
      if (!timer) timer = setInterval(pump, 40);
      pump();
    }

    var prev = Sfx.unlock;
    Sfx.unlock = function () {
      prev.call(Sfx);
      score(wanted, held);
    };
    Sfx.score = score;
    Sfx.musicOn = false;
    Sfx.musicState = function () {
      return { id: currentId, wanted: wanted, hold: held, step: step, timer: !!timer };
    };
    document.addEventListener("pointerdown", function () { Sfx.unlock(); });
  }

  return { install: install, cues: cues };
});
