/* Small square-wave and noise voices. Nothing loads from disk. */
(function () {
  "use strict";
  var Sfx = {
    ctx: null,
    muted: false,
    osc: null,
    gain: null,
    filter: null
  };

  function ac() {
    if (Sfx.muted) return null;
    if (!Sfx.ctx) return null;
    return Sfx.ctx;
  }

  Sfx.unlock = function () {
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    if (!Sfx.ctx) {
      try { Sfx.ctx = new AC(); } catch (e) { return; }
    }
    if (Sfx.ctx.state === "suspended") Sfx.ctx.resume();
    if (!Sfx.osc) {
      Sfx.osc = Sfx.ctx.createOscillator();
      Sfx.osc.type = "square";
      Sfx.filter = Sfx.ctx.createBiquadFilter();
      Sfx.filter.type = "lowpass";
      Sfx.filter.frequency.value = 280;
      Sfx.gain = Sfx.ctx.createGain();
      Sfx.gain.gain.value = 0.0001;
      Sfx.osc.connect(Sfx.filter);
      Sfx.filter.connect(Sfx.gain);
      Sfx.gain.connect(Sfx.ctx.destination);
      Sfx.osc.frequency.value = 46;
      Sfx.osc.start();
    }
  };

  Sfx.engine = function (ratio, on) {
    if (!Sfx.osc || !Sfx.ctx) return;
    var f = 42 + Math.max(0, ratio) * 40;
    Sfx.osc.frequency.setTargetAtTime(f, Sfx.ctx.currentTime, 0.08);
    var bed = Sfx.musicOn ? 0.004 : 0.015;
    var g = (!on || Sfx.muted) ? 0.0001 : bed + ratio * bed;
    Sfx.gain.gain.setTargetAtTime(g, Sfx.ctx.currentTime, 0.06);
  };

  function tone(freq, dur, type, gainV) {
    var ctx = ac();
    if (!ctx) return;
    var osc = ctx.createOscillator();
    var g = ctx.createGain();
    osc.type = type || "square";
    osc.frequency.value = freq;
    g.gain.setValueAtTime(gainV, ctx.currentTime);
    g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + dur);
    osc.connect(g);
    g.connect(ctx.destination);
    osc.start();
    osc.stop(ctx.currentTime + dur);
  }

  function noise(duration, freq, gainV) {
    var ctx = ac();
    if (!ctx) return;
    var frames = Math.max(1, Math.floor(ctx.sampleRate * duration));
    var buffer = ctx.createBuffer(1, frames, ctx.sampleRate);
    var data = buffer.getChannelData(0);
    var i;
    for (i = 0; i < frames; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / frames);
    var src = ctx.createBufferSource();
    src.buffer = buffer;
    var filter = ctx.createBiquadFilter();
    filter.type = "lowpass";
    filter.frequency.value = freq;
    var g = ctx.createGain();
    g.gain.value = gainV;
    src.connect(filter);
    filter.connect(g);
    g.connect(ctx.destination);
    src.start();
  }

  Sfx.shot = function () { noise(0.05, 1800, 0.08); };
  Sfx.explode = function () { noise(0.28, 700, 0.16); tone(90, 0.2, "sawtooth", 0.04); };
  Sfx.crash = function () { noise(0.45, 400, 0.2); tone(70, 0.35, "square", 0.05); };
  Sfx.fuel = function () { tone(520, 0.08, "square", 0.05); tone(780, 0.1, "square", 0.04); };
  Sfx.warn = function () { tone(880, 0.07, "square", 0.04); };
  Sfx.life = function () { tone(660, 0.08, "square", 0.05); tone(990, 0.12, "square", 0.05); };
  Sfx.clear = function () {
    tone(523, 0.12, "square", 0.05);
    setTimeout(function () { tone(659, 0.12, "square", 0.05); }, 110);
    setTimeout(function () { tone(784, 0.18, "square", 0.05); }, 220);
  };
  Sfx.win = function () {
    [523, 659, 784, 1046].forEach(function (f, i) {
      setTimeout(function () { tone(f, 0.16, "square", 0.05); }, i * 140);
    });
  };

  window.Sfx = Sfx;
})();
