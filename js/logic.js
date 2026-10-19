/* City Raid simulation.
   Frame (pinned by test/logic.test.js):
   +z is forward. Camera z = run.pos. The nose is at pos + PLAYER_Z.
   playerX > 0 is the right side of the avenue.
   Steering right increases playerX.
   On screen, a larger playerX moves the road left.
   Avenue edges are playerX = ±segment.width.
   Screen x grows right, screen y grows down.
*/
(function (root, factory) {
  var api = factory();
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  root.City = api;
})(typeof globalThis !== "undefined" ? globalThis : this, function () {
  "use strict";

  var SEG = 200;
  var ROAD_W = 2000;
  var CAM_H = 1000;
  var CAM_DEPTH = 0.84;
  var DRAW = 100;
  var PLAYER_Z = 840;
  var PLAYER_HALF = 0.09;
  var SHOT_COOLDOWN = 0.14;
  var SHOT_EXTRA = 3400;
  var SHOT_RANGE = 36;
  var SHOT_MAX = 16;
  var FUEL_GAIN = 0.5;

  var UI = {
    title: "CITY RAID",
    sub: "SOBRE A CIDADE",
    phases: "10 FASES",
    start: "ESPAÇO PARA COMEÇAR",
    best: "RECORDE",
    phase: "FASE",
    of: "DE",
    points: "PONTOS",
    fuel: "COMBUSTÍVEL",
    pause: "PAUSA",
    clear: "FASE CONCLUÍDA",
    over: "FIM DE JOGO",
    win1: "CIDADE LIVRE",
    win2: "AS 10 FASES CAÍRAM",
    again: "ESPAÇO PARA VOLTAR",
    low: "TANQUE BAIXO",
    barricade: "BARRICADA À FRENTE",
    why: {
      fuel: "SEM COMBUSTÍVEL",
      wall: "FORA DA AVENIDA",
      gate: "BARRICADA INTACTA",
      hit: "COLISÃO"
    },
    help1: "SETAS OU WASD PILOTAM",
    help2: "ESPAÇO OU Z ATIRA",
    help3: "P PAUSA - M SOM - F TELA",
    go: "ESPAÇO PARA DECOLAR",
    time: "TEMPO",
    practice: "1 A 9 E 0 ESCOLHEM A FASE"
  };

  function S(p) {
    p.thrust = (p.maxSpeed - p.minSpeed) / 1.5;
    p.brake = (p.maxSpeed - p.minSpeed) / 1.05;
    p.seed = 4000 + p.id * 97;
    p.freq = p.freq || 0.02;
    return p;
  }

  var STAGES = [
    S({
      id: 1, name: "DOCKS", sub: "PORTO ALBA",
      tip: ["FIQUE NA AVENIDA.", "PASSE SOBRE O TANQUE PARA ABASTECER."],
      segments: 1000, cruise: 3200, minSpeed: 1800, maxSpeed: 4200, fuelRate: 0.024,
      curve: 0.85, hills: 260, width: [1.08, 1.28], freq: 0.016,
      gates: 1, gateHp: 3, skyline: 2600, stars: false, carHp: 2,
      enemies: { heli: 10, car: 6, drone: 0, jet: 0, rubble: 8, fuel: 6 },
      sunAt: [248, 40, 14],
      pal: { skyTop: "#1c2a4e", skyHor: "#e88858", sun: "#ffd2a8", roadA: "#3c424c", roadB: "#323842", side: "#6a5848", edge: "#e0b25a", buildA: "#6e5348", buildB: "#4e3c36", roof: "#3a2c28", win: "#ffd9a0", win2: "#f0c080", line: "#efe2c8" }
    }),
    S({
      id: 2, name: "MERCADO", sub: "BAIRRO DO MERCADO",
      tip: ["DESVIE DOS CARROS.", "ATIRE ANTES DA BARRICADA."],
      segments: 1100, cruise: 3600, minSpeed: 2000, maxSpeed: 4800, fuelRate: 0.026,
      curve: 1.35, hills: 380, width: [0.92, 1.18], freq: 0.02,
      gates: 1, gateHp: 4, skyline: 3400, stars: false, carHp: 2,
      enemies: { heli: 12, car: 12, drone: 0, jet: 0, rubble: 12, fuel: 6 },
      sunAt: [70, 36, 12],
      pal: { skyTop: "#3e86c8", skyHor: "#f0d0a0", sun: "#fff1c4", roadA: "#5a5348", roadB: "#494238", side: "#8a7048", edge: "#d07038", buildA: "#b06838", buildB: "#8a4c2c", roof: "#5c321c", win: "#ffe6b0", win2: "#f0c070", line: "#f4e2c0" }
    }),
    S({
      id: 3, name: "FUNDIÇÃO", sub: "DISTRITO INDUSTRIAL",
      tip: ["A NÉVOA ESCONDE O PERIGO.", "ACELERE COM CALMA."],
      segments: 1200, cruise: 3900, minSpeed: 2200, maxSpeed: 5200, fuelRate: 0.028,
      curve: 1.25, hills: 720, width: [0.86, 1.14], freq: 0.018,
      gates: 1, gateHp: 4, skyline: 4600, stars: false, carHp: 2,
      enemies: { heli: 14, car: 10, drone: 4, jet: 0, rubble: 10, fuel: 6 },
      sunAt: [200, 34, 18],
      pal: { skyTop: "#3a342e", skyHor: "#c47848", sun: "#ffb060", roadA: "#3a3834", roadB: "#2e2c2a", side: "#5a5048", edge: "#c86830", buildA: "#5c4038", buildB: "#3e302c", roof: "#2a201c", win: "#ff7a32", win2: "#ffb060", line: "#e0a070" }
    }),
    S({
      id: 4, name: "CIDADE VELHA", sub: "TELHADOS E BECOS",
      tip: ["RUAS ESTREITAS.", "O LIXO BLOQUEIA UM LADO."],
      segments: 1200, cruise: 4000, minSpeed: 2200, maxSpeed: 5400, fuelRate: 0.03,
      curve: 2.35, hills: 480, width: [0.74, 1.05], freq: 0.028,
      gates: 1, gateHp: 5, skyline: 3800, stars: false, carHp: 2,
      enemies: { heli: 10, car: 8, drone: 10, jet: 0, rubble: 16, fuel: 6 },
      sunAt: [270, 48, 11],
      pal: { skyTop: "#241430", skyHor: "#c45a78", sun: "#ffb0c0", roadA: "#3a3038", roadB: "#2c242c", side: "#6a4850", edge: "#e07858", buildA: "#7a4050", buildB: "#542838", roof: "#3a1824", win: "#ffc0a8", win2: "#f09070", line: "#f0d0c0" }
    }),
    S({
      id: 5, name: "NEON", sub: "CORTE DA METRÔ",
      tip: ["DOIS BLOQUEIOS.", "DRONES CRUZAM A PISTA."],
      segments: 1300, cruise: 4400, minSpeed: 2400, maxSpeed: 6000, fuelRate: 0.032,
      curve: 1.9, hills: 300, width: [0.76, 1.1], freq: 0.022,
      gates: 2, gateHp: 4, skyline: 5200, stars: true, carHp: 2,
      enemies: { heli: 12, car: 6, drone: 14, jet: 4, rubble: 12, fuel: 7 },
      sunAt: [160, 28, 8],
      pal: { skyTop: "#080c1c", skyHor: "#1a2868", sun: "#88c0ff", roadA: "#1a1c28", roadB: "#12141e", side: "#242838", edge: "#ff3d8a", buildA: "#1e2848", buildB: "#14182c", roof: "#0c1020", win: "#ff3d8a", win2: "#3de0ff", line: "#f0f4ff" }
    }),
    S({
      id: 6, name: "TORRES", sub: "EIXO FINANCEIRO",
      tip: ["JATOS VÊM DE FRENTE.", "NÃO PARE NO MEIO DA AVENIDA."],
      segments: 1300, cruise: 4800, minSpeed: 2600, maxSpeed: 6600, fuelRate: 0.034,
      curve: 1.55, hills: 640, width: [0.82, 1.16], freq: 0.016,
      gates: 2, gateHp: 5, skyline: 9200, stars: false, carHp: 2,
      enemies: { heli: 8, car: 14, drone: 8, jet: 8, rubble: 10, fuel: 6 },
      sunAt: [60, 44, 15],
      pal: { skyTop: "#1a2848", skyHor: "#f0a060", sun: "#ffe0b0", roadA: "#4a4e56", roadB: "#3a3e46", side: "#7a8088", edge: "#f0c060", buildA: "#8a929c", buildB: "#686e78", roof: "#4a5058", win: "#ffe8c8", win2: "#fff6e8", line: "#fff4d8" }
    }),
    S({
      id: 7, name: "EXPRESSA", sub: "VIA ELEVADA",
      tip: ["VELOCIDADE ALTA QUEIMA O TANQUE.", "ABASTEÇA CEDO."],
      segments: 1400, cruise: 5600, minSpeed: 3200, maxSpeed: 7600, fuelRate: 0.04,
      curve: 1.7, hills: 220, width: [0.88, 1.2], freq: 0.014,
      gates: 2, gateHp: 5, skyline: 3000, stars: false, carHp: 2,
      enemies: { heli: 6, car: 18, drone: 6, jet: 10, rubble: 8, fuel: 7 },
      sunAt: [168, 30, 13],
      pal: { skyTop: "#2a68b8", skyHor: "#c0dcf4", sun: "#fff6e0", roadA: "#5a5e62", roadB: "#4a4e52", side: "#8a9094", edge: "#f0d060", buildA: "#9aa2a8", buildB: "#7a8288", roof: "#5a6268", win: "#d8e8f4", win2: "#ffffff", line: "#ffffff" }
    }),
    S({
      id: 8, name: "VIELAS", sub: "BAIRRO BAIXO",
      tip: ["CURVAS FECHADAS EMPURRAM O JATO.", "CORRIJA O TEMPO TODO."],
      segments: 1300, cruise: 4600, minSpeed: 2600, maxSpeed: 6200, fuelRate: 0.036,
      curve: 3.05, hills: 520, width: [0.64, 0.96], freq: 0.032,
      gates: 2, gateHp: 6, skyline: 3600, stars: true, carHp: 2,
      enemies: { heli: 14, car: 8, drone: 16, jet: 6, rubble: 18, fuel: 7 },
      sunAt: [230, 36, 9],
      pal: { skyTop: "#07140c", skyHor: "#143028", sun: "#b0ff70", roadA: "#1a221c", roadB: "#121814", side: "#2a382c", edge: "#c6ff4a", buildA: "#243028", buildB: "#182018", roof: "#101610", win: "#c6ff4a", win2: "#e8ffb0", line: "#e8ffc0" }
    }),
    S({
      id: 9, name: "CIVICO", sub: "CENTRO ADMINISTRATIVO",
      tip: ["BLINDADOS LEVAM MAIS TIROS.", "TEM TRÊS BARRICADAS."],
      segments: 1500, cruise: 5200, minSpeed: 3000, maxSpeed: 7200, fuelRate: 0.04,
      curve: 2.15, hills: 420, width: [0.72, 1.06], freq: 0.02,
      gates: 3, gateHp: 6, skyline: 7400, stars: false, carHp: 3,
      enemies: { heli: 12, car: 16, drone: 12, jet: 12, rubble: 14, fuel: 7 },
      sunAt: [250, 32, 12],
      pal: { skyTop: "#6888b0", skyHor: "#f2efe6", sun: "#fff8ee", roadA: "#6a6864", roadB: "#565450", side: "#b0aaa0", edge: "#c43030", buildA: "#d8d2c8", buildB: "#b8b0a4", roof: "#8a847c", win: "#f8f4ea", win2: "#ffe0c0", line: "#fffaf2" }
    }),
    S({
      id: 10, name: "CIDADELA", sub: "NÚCLEO DA CIDADE",
      tip: ["A CIDADELA NÃO PERDOA.", "DESTRUA OS BLOQUEIOS E SIGA."],
      segments: 1600, cruise: 6000, minSpeed: 3400, maxSpeed: 8200, fuelRate: 0.044,
      curve: 2.7, hills: 860, width: [0.66, 1.02], freq: 0.024,
      gates: 3, gateHp: 8, skyline: 8600, stars: true, carHp: 3,
      enemies: { heli: 16, car: 14, drone: 18, jet: 16, rubble: 16, fuel: 8 },
      sunAt: [150, 26, 10],
      pal: { skyTop: "#10080c", skyHor: "#401018", sun: "#ff4020", roadA: "#221418", roadB: "#160e12", side: "#3a2024", edge: "#ffb040", buildA: "#30181c", buildB: "#1c1014", roof: "#12080c", win: "#ff5a30", win2: "#ffd0a0", line: "#ffd8b0" }
    })
  ];

  var KINDS = {
    heli: { hw: 0.13, hp: 1, points: 150, vz: 160, speedX: 0.42 },
    car: { hw: 0.12, hp: 2, points: 120, vz: 380, speedX: 0 },
    drone: { hw: 0.08, hp: 1, points: 200, vz: 220, speedX: 1.05 },
    jet: { hw: 0.11, hp: 1, points: 250, vz: -760, speedX: 0.22 },
    fuel: { hw: 0.18, hp: 1, points: 0, vz: 0, speedX: 0, fuel: true },
    rubble: { hw: 0.16, hp: 2, points: 40, vz: 0, speedX: 0 }
  };

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }

  function mulberry32(a) {
    return function () {
      a |= 0;
      a = (a + 0x6d2b79f5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function makeGates(n, count) {
    var idx = [];
    var g, t, i;
    for (g = 1; g <= count; g++) {
      t = g === count ? 0.9 : g / (count + 0.4);
      i = Math.floor(n * t);
      if (i < 40) i = 40;
      if (i > n - 8) i = n - 8;
      while (idx.indexOf(i) !== -1) i -= 1;
      idx.push(i);
    }
    return idx;
  }

  function smoothKey(segments, key, passes) {
    var p, i, copy, n = segments.length;
    for (p = 0; p < passes; p++) {
      copy = new Array(n);
      for (i = 0; i < n; i++) copy[i] = segments[i][key];
      for (i = 1; i < n - 1; i++) {
        segments[i][key] = copy[i - 1] * 0.25 + copy[i] * 0.5 + copy[i + 1] * 0.25;
      }
    }
  }

  function corridor(width, x, hw) {
    var leftRoom = (x - hw) + width;
    var rightRoom = width - (x + hw);
    return Math.max(leftRoom, rightRoom);
  }

  function buildPhase(stage) {
    var rnd = mulberry32(stage.seed || 1);
    var n = stage.segments | 0;
    var segments = new Array(n);
    var en = {
      heli: 0, car: 0, drone: 0, jet: 0, rubble: 0, fuel: 0
    };
    var key;
    if (stage.enemies) {
      for (key in en) if (stage.enemies[key]) en[key] = stage.enemies[key];
    }
    var w0 = stage.width ? stage.width[0] : 1;
    var w1 = stage.width ? stage.width[1] : 1;
    var freq = stage.freq || 0.02;
    var hills = stage.hills || 0;
    var curveAmp = stage.curve || 0;
    var skyline = stage.skyline || 2000;
    var y = 0, dy = 0, yTarget = 0, c = 0, target = 0, hold = 0;
    var i;

    for (i = 0; i < n; i++) {
      if (hold <= 0) {
        hold = 34 + Math.floor(rnd() * 56);
        target = (rnd() * 2 - 1) * curveAmp;
      }
      hold -= 1;
      c += (target - c) * 0.045;
      if (i % 36 === 0) yTarget = (rnd() * 2 - 1) * hills;
      dy = (dy + (yTarget - y) * 0.08) * 0.86;
      y += dy;
      var breathe = 0.5 + 0.5 * Math.sin(i * freq + (stage.seed % 9));
      var width = w0 + (w1 - w0) * breathe;
      if (rnd() < 0.035) width *= 0.88;
      width = clamp(width, 0.56, 1.4);
      var bhL = 1500 + rnd() * skyline;
      var bhR = 1500 + rnd() * skyline;
      if (rnd() < 0.07) bhL *= 1.65;
      if (rnd() < 0.07) bhR *= 1.65;
      segments[i] = {
        i: i,
        z: i * SEG,
        curve: c,
        y: y,
        width: width,
        bhL: bhL,
        bhR: bhR,
        stripe: (Math.floor(i / 4) % 2),
        gate: false,
        gateHp: 0,
        gateMax: 0,
        flash: 0,
        finish: false
      };
    }

    smoothKey(segments, "width", 2);
    smoothKey(segments, "curve", 1);
    smoothKey(segments, "y", 1);
    smoothKey(segments, "bhL", 2);
    smoothKey(segments, "bhR", 2);

    var gateIdx = makeGates(n, stage.gates || 1);
    var gateHp = stage.gateHp || 3;
    for (i = 0; i < n; i++) {
      var nearest = 999;
      var g;
      for (g = 0; g < gateIdx.length; g++) {
        nearest = Math.min(nearest, Math.abs(i - gateIdx[g]));
      }
      if (nearest <= 8) {
        segments[i].curve *= nearest / 8;
        segments[i].width = Math.max(segments[i].width, 1.02);
      }
      if (i < 26) {
        segments[i].curve = 0;
        segments[i].width = Math.max(segments[i].width, 1.16);
        segments[i].y *= i / 26;
      }
      if (i > n - 10) {
        segments[i].curve = 0;
        segments[i].width = Math.max(segments[i].width, 1.08);
      }
    }
    for (g = 0; g < gateIdx.length; g++) {
      var gs = segments[gateIdx[g]];
      gs.curve = 0;
      gs.gate = true;
      gs.gateHp = gateHp;
      gs.gateMax = gateHp;
      gs.width = Math.max(gs.width, 1.06);
    }
    var lastGate = gateIdx[gateIdx.length - 1];
    for (i = lastGate + 1; i < n; i++) segments[i].finish = true;

    var sprites = [];
    var occupied = [];
    function freeAt(index, gap) {
      var k;
      if (index < 30 || index > n - 16) return false;
      for (k = 0; k < occupied.length; k++) {
        if (Math.abs(occupied[k] - index) < gap) return false;
      }
      for (k = 0; k < gateIdx.length; k++) {
        if (Math.abs(gateIdx[k] - index) < 7) return false;
      }
      return true;
    }
    function place(kind, count) {
      if (!count) return;
      var spec = KINDS[kind];
      var placed = 0;
      var guard = 0;
      var gap = 5;
      while (placed < count && guard < count * 90) {
        guard += 1;
        if (guard === count * 40) gap = 3;
        var index = 30 + Math.floor(rnd() * (n - 48));
        if (!freeAt(index, gap)) continue;
        var seg = segments[index];
        var hw = spec.hw;
        var x = 0;
        if (kind === "rubble") {
          if (seg.width < 0.72) continue;
          hw = Math.min(spec.hw, seg.width * 0.28);
          var side = rnd() < 0.5 ? -1 : 1;
          x = side * seg.width * 0.36;
          if (corridor(seg.width, x, hw) < 0.32) continue;
        } else if (kind === "fuel") {
          x = (rnd() * 2 - 1) * Math.min(0.2, seg.width * 0.25);
          if (Math.abs(x) + hw > seg.width - 0.06) x = 0;
        } else {
          var span = Math.max(0.05, seg.width - hw - 0.1);
          x = (rnd() * 2 - 1) * span;
        }
        var hp = spec.hp;
        var points = spec.points;
        if (kind === "car" && stage.carHp) {
          hp = stage.carHp;
          if (hp >= 3) points = 180;
        }
        sprites.push({
          id: sprites.length + 1,
          kind: kind,
          z: seg.z + SEG * 0.5,
          x: x,
          hw: hw,
          hp: hp,
          maxHp: hp,
          points: points,
          vz: spec.vz,
          speedX: spec.speedX,
          dir: rnd() < 0.5 ? -1 : 1,
          phase: rnd() * 6.283,
          alive: true,
          awake: false,
          flash: 0,
          fuel: !!spec.fuel
        });
        occupied.push(index);
        placed += 1;
      }
    }
    place("fuel", en.fuel);
    place("rubble", en.rubble);
    place("heli", en.heli);
    place("car", en.car);
    place("drone", en.drone);
    place("jet", en.jet);

    return {
      segments: segments,
      sprites: sprites,
      gates: gateIdx,
      lastGate: lastGate,
      lengthZ: n * SEG,
      segLen: SEG
    };
  }

  function loadPhase(run, index) {
    var stage = STAGES[index];
    run.phase = index;
    run.world = buildPhase(stage);
    run.pos = 0;
    run.playerX = 0;
    run.speed = stage.minSpeed;
    run.fuel = 1;
    run.invuln = 0;
    run.fireCd = 0;
    run.shots = [];
    run.checkpoint = 0;
    run.mode = "brief";
    run.clearT = 0;
    run.crashT = 0;
    run.why = "";
    run.warnGate = false;
    run.shake = 0;
    run.clearBonus = 0;
  }

  function createRun(phaseIndex) {
    var run = {
      score: 0,
      lives: 3,
      time: 0,
      nextLife: 20000
    };
    loadPhase(run, phaseIndex || 0);
    return run;
  }

  function engage(run) {
    if (run.mode === "brief") {
      run.mode = "play";
      run.invuln = Math.max(run.invuln, 1.35);
      run.speed = STAGES[run.phase].minSpeed;
    }
  }

  function stageOf(run) { return STAGES[run.phase]; }

  function segmentAt(run, z) {
    var segs = run.world.segments;
    var i = Math.floor(z / SEG);
    if (i < 0) i = 0;
    if (i >= segs.length) i = segs.length - 1;
    return segs[i];
  }

  function grant(run, events, pts, x, z) {
    if (!pts) return;
    run.score += pts;
    if (pts >= 40) events.push({ t: "score", n: pts, x: x, z: z });
    while (run.score >= run.nextLife) {
      run.lives = Math.min(9, run.lives + 1);
      run.nextLife += 30000;
      events.push({ t: "life" });
    }
  }

  function crash(run, events, why) {
    if (run.mode !== "play") return events;
    run.lives -= 1;
    run.mode = "crash";
    run.crashT = 1.15;
    run.shake = 7;
    run.why = why;
    run.shots = [];
    var nose = run.pos + PLAYER_Z;
    var s;
    for (s = 0; s < run.world.sprites.length; s++) {
      var sp = run.world.sprites[s];
      if (!sp.alive || sp.fuel) continue;
      if (Math.abs(sp.z - nose) < SEG * 2.5 && Math.abs(sp.x - run.playerX) < sp.hw + 0.35) {
        sp.alive = false;
      }
    }
    events.push({ t: "crash", why: why, x: run.playerX, z: nose });
    return events;
  }

  function respawn(run) {
    var why = run.why;
    run.mode = "play";
    run.pos = run.checkpoint;
    run.playerX = 0;
    run.speed = STAGES[run.phase].minSpeed;
    run.fuel = Math.max(run.fuel, why === "fuel" ? 0.8 : 0.7);
    run.invuln = 2.4;
    run.fireCd = 0;
    run.shots = [];
    run.why = "";
    run.shake = 0;
  }

  function minWidthBetween(run, z0, z1) {
    var segs = run.world.segments;
    var a = Math.floor(Math.min(z0, z1) / SEG);
    var b = Math.floor(Math.max(z0, z1) / SEG);
    if (a < 0) a = 0;
    if (b >= segs.length) b = segs.length - 1;
    var w = segs[a].width;
    var i;
    for (i = a; i <= b; i++) if (segs[i].width < w) w = segs[i].width;
    return w;
  }

  function step(run, input, dt) {
    var events = [];
    input = input || {};
    dt = clamp(dt || 0, 0, 0.05);
    if (dt === 0) return events;

    if (run.mode === "crash") {
      run.time += dt;
      run.crashT -= dt;
      run.shake = Math.max(0, run.shake - dt * 8);
      if (run.crashT <= 0) {
        if (run.lives <= 0) run.mode = "over";
        else respawn(run);
      }
      return events;
    }
    if (run.mode === "clear") {
      run.time += dt;
      run.clearT -= dt;
      if (run.clearT <= 0) {
        if (run.phase + 1 >= STAGES.length) run.mode = "win";
        else loadPhase(run, run.phase + 1);
      }
      return events;
    }
    if (run.mode !== "play") return events;

    run.time += dt;
    var stage = STAGES[run.phase];
    var segs = run.world.segments;
    var sprites = run.world.sprites;
    var ix = clamp(input.x || 0, -1, 1);
    var ia = clamp(input.accel || 0, -1, 1);

    if (ia > 0) run.speed += stage.thrust * dt;
    else if (ia < 0) run.speed -= stage.brake * dt;
    else run.speed += (stage.cruise - run.speed) * 0.55 * dt;
    run.speed = clamp(run.speed, stage.minSpeed, stage.maxSpeed);

    var burn = stage.fuelRate * (0.4 + 0.6 * (run.speed / stage.maxSpeed));
    run.fuel -= burn * dt;
    if (run.fuel <= 0) {
      run.fuel = 0;
      return crash(run, events, "fuel");
    }

    var prevNose = run.pos + PLAYER_Z;
    var seg = segmentAt(run, prevNose);
    var steer = 1.55 + 0.75 * (run.speed / stage.maxSpeed);
    run.playerX += ix * steer * dt;
    run.playerX -= seg.curve * (run.speed / stage.maxSpeed) * 0.11 * dt;
    run.playerX = clamp(run.playerX, -2.2, 2.2);
    run.pos += run.speed * dt;
    var newNose = run.pos + PLAYER_Z;
    if (run.invuln > 0) run.invuln -= dt;

    var si;
    for (si = 0; si < sprites.length; si++) {
      var s = sprites[si];
      if (!s.alive) continue;
      s.flash = Math.max(0, s.flash - dt);
      s.pz = s.z;
      var ahead = s.z - newNose;
      if (!s.awake && ahead < DRAW * SEG * 0.75 && ahead > -SEG) s.awake = true;
      if (s.awake && !s.fuel && s.kind !== "rubble") {
        if (s.speedX) {
          var ss = segmentAt(run, s.z);
          s.x += s.dir * s.speedX * dt;
          var limit = Math.max(0.02, ss.width - s.hw - 0.03);
          if (s.x > limit) { s.x = limit; s.dir = -1; }
          else if (s.x < -limit) { s.x = -limit; s.dir = 1; }
        }
        s.z += s.vz * dt;
      }
      if (s.z < run.pos - SEG * 2) s.alive = false;
    }

    var gi;
    for (gi = 0; gi < run.world.gates.length; gi++) {
      segs[run.world.gates[gi]].flash = Math.max(0, segs[run.world.gates[gi]].flash - dt);
    }

    run.fireCd = Math.max(0, run.fireCd - dt);
    if (input.fire && run.fireCd <= 0 && run.shots.length < SHOT_MAX) {
      run.shots.push({ x: run.playerX, z: newNose + SEG * 0.15, pz: newNose });
      run.fireCd = SHOT_COOLDOWN;
      events.push({ t: "shot", x: run.playerX, z: newNose });
    }
    var shot;
    for (shot = 0; shot < run.shots.length; shot++) {
      var sh = run.shots[shot];
      sh.pz = sh.z;
      sh.z += (run.speed + SHOT_EXTRA) * dt;
    }
    for (shot = 0; shot < run.shots.length; shot++) {
      sh = run.shots[shot];
      if (sh.dead) continue;
      var lo = Math.min(sh.pz, sh.z) - 24;
      var hi = Math.max(sh.pz, sh.z) + 24;
      var best = null;
      var bestG = null;
      for (si = 0; si < sprites.length; si++) {
        s = sprites[si];
        if (!s.alive || s.fuel) continue;
        if (s.z < lo || s.z > hi) continue;
        if (Math.abs(sh.x - s.x) > s.hw + 0.07) continue;
        if (!best || s.z < best.z) best = s;
      }
      for (gi = 0; gi < run.world.gates.length; gi++) {
        var gate = segs[run.world.gates[gi]];
        if (gate.gateHp <= 0) continue;
        if (gate.z < lo || gate.z > hi) continue;
        if (Math.abs(sh.x) > gate.width) continue;
        if (!bestG || gate.z < bestG.z) bestG = gate;
      }
      var useSprite = best && (!bestG || best.z <= bestG.z);
      if (useSprite) {
        best.hp -= 1;
        best.flash = 0.08;
        sh.dead = true;
        events.push({ t: "spark", x: best.x, z: best.z });
        if (best.hp <= 0) {
          best.alive = false;
          grant(run, events, best.points, best.x, best.z);
          events.push({ t: "explode", x: best.x, z: best.z, kind: best.kind });
        }
      } else if (bestG) {
        bestG.gateHp -= 1;
        bestG.flash = 0.08;
        sh.dead = true;
        events.push({ t: "spark", x: sh.x, z: bestG.z });
        if (bestG.gateHp <= 0) {
          grant(run, events, 500, 0, bestG.z);
          events.push({ t: "explode", x: 0, z: bestG.z, kind: "gate" });
        } else {
          grant(run, events, 20, sh.x, bestG.z);
        }
      }
    }
    var kept = [];
    for (shot = 0; shot < run.shots.length; shot++) {
      sh = run.shots[shot];
      if (sh.dead) continue;
      if (sh.z - newNose > SEG * SHOT_RANGE) continue;
      if (sh.z > run.world.lengthZ + SEG) continue;
      kept.push(sh);
    }
    run.shots = kept;

    var widthHere = minWidthBetween(run, prevNose, newNose);
    if (run.invuln > 0) {
      var lim = Math.max(0.12, widthHere - PLAYER_HALF - 0.02);
      run.playerX = clamp(run.playerX, -lim, lim);
    } else if (Math.abs(run.playerX) + PLAYER_HALF > widthHere) {
      return crash(run, events, "wall");
    }

    if (run.invuln <= 0) {
      for (gi = 0; gi < run.world.gates.length; gi++) {
        gate = segs[run.world.gates[gi]];
        if (gate.gateHp > 0 && prevNose < gate.z && newNose + 16 >= gate.z) {
          return crash(run, events, "gate");
        }
      }
    }

    for (si = 0; si < sprites.length; si++) {
      s = sprites[si];
      if (!s.alive) continue;
      var sz0 = s.pz == null ? s.z : s.pz;
      var zHit = Math.abs(s.z - newNose) < SEG * 0.55 ||
        (Math.max(Math.min(prevNose, newNose), Math.min(sz0, s.z)) <=
          Math.min(Math.max(prevNose, newNose), Math.max(sz0, s.z)) + 40);
      if (!zHit) continue;
      if (Math.abs(s.z - newNose) > SEG * 0.85 && Math.abs(sz0 - prevNose) > SEG * 0.85) {
        var cross = !(newNose < Math.min(sz0, s.z) - 30 || prevNose > Math.max(sz0, s.z) + 30);
        if (!cross && Math.abs(s.z - newNose) > SEG * 0.55) continue;
      }
      if (Math.abs(run.playerX - s.x) >= PLAYER_HALF + s.hw) continue;
      if (s.fuel) {
        if (!s.used) {
          s.used = true;
          s.alive = false;
          run.fuel = Math.min(1, run.fuel + FUEL_GAIN);
          events.push({ t: "fuel", x: s.x, z: s.z });
        }
      } else if (run.invuln <= 0) {
        return crash(run, events, "hit");
      }
    }

    run.warnGate = false;
    for (gi = 0; gi < run.world.gates.length; gi++) {
      gate = segs[run.world.gates[gi]];
      var dz = gate.z - newNose;
      if (gate.gateHp > 0 && dz > 0 && dz < SEG * 18) run.warnGate = true;
    }

    var len = run.world.lengthZ;
    var marks = [0.16, 0.44, 0.72];
    var m;
    for (m = 0; m < marks.length; m++) {
      var mz = len * marks[m];
      if (run.checkpoint >= mz) continue;
      if (newNose < mz + len * 0.04) continue;
      var blocked = false;
      for (gi = 0; gi < run.world.gates.length; gi++) {
        gate = segs[run.world.gates[gi]];
        if (gate.gateHp > 0 && Math.abs(gate.z - mz) < SEG * 12) blocked = true;
      }
      if (!blocked) run.checkpoint = mz;
    }

    var lastZ = segs[run.world.lastGate].z;
    if (newNose >= lastZ + SEG * 8) {
      var open = true;
      for (gi = 0; gi < run.world.gates.length; gi++) {
        if (segs[run.world.gates[gi]].gateHp > 0) open = false;
      }
      if (open) {
        var bonus = 1000 * (run.phase + 1);
        run.clearBonus = bonus;
        run.mode = "clear";
        run.clearT = 2.6;
        grant(run, events, bonus, 0, newNose);
        events.push({ t: "clear", n: bonus });
      }
    }

    run.shake = Math.max(0, run.shake - dt * 12);
    return events;
  }

  function project(wx, wy, wz, camX, camY, camZ, screenW, screenH, roadWorldW) {
    var cz = wz - camZ;
    if (cz < 10) return null;
    var scale = CAM_DEPTH / cz;
    return {
      x: Math.round(screenW / 2 + scale * (wx - camX) * screenW / 2),
      y: Math.round(screenH / 2 - scale * (wy - camY) * screenH / 2),
      w: Math.max(0, Math.round(scale * roadWorldW * screenW / 2)),
      scale: scale,
      cz: cz
    };
  }

  function view(run, screenW, screenH) {
    var segs = run.world.segments;
    var nSeg = segs.length;
    var pos = run.pos;
    var base = Math.floor(pos / SEG);
    if (base < 0) base = 0;
    if (base >= nSeg) base = nSeg - 1;
    var basePercent = clamp((pos - base * SEG) / SEG, 0, 1);
    var yA = segs[base].y;
    var yB = segs[Math.min(nSeg - 1, base + 1)].y;
    var playerY = yA + (yB - yA) * basePercent;
    var x = 0;
    var dx = -(segs[base].curve * basePercent);
    var items = [];
    var byIndex = {};
    var n;
    for (n = 0; n < DRAW; n++) {
      var idx = base + n;
      if (idx >= nSeg - 1) break;
      var seg = segs[idx];
      var next = segs[idx + 1];
      var camY = playerY + CAM_H;
      var p1 = project(0, seg.y, seg.z, run.playerX * ROAD_W - x, camY, pos, screenW, screenH, ROAD_W * seg.width);
      var p2 = project(0, next.y, next.z, run.playerX * ROAD_W - x - dx, camY, pos, screenW, screenH, ROAD_W * next.width);
      x += dx;
      dx += seg.curve;
      if (!p1 || !p2) continue;
      if (p2.y >= p1.y) continue;
      if (Math.abs(p1.y) > 8000 || Math.abs(p2.y) > 8000) continue;
      var item = { i: idx, seg: seg, next: next, p1: p1, p2: p2, depth: n / DRAW };
      items.push(item);
      byIndex[idx] = item;
    }

    var drawables = [];
    var sprites = run.world.sprites;
    var si;
    for (si = 0; si < sprites.length; si++) {
      var s = sprites[si];
      if (!s.alive) continue;
      var sIdx = Math.floor(s.z / SEG);
      var itemS = byIndex[sIdx];
      if (!itemS) continue;
      var t = clamp((s.z - sIdx * SEG) / SEG, 0, 1);
      var px = itemS.p1.x + (itemS.p2.x - itemS.p1.x) * t;
      var py = itemS.p1.y + (itemS.p2.y - itemS.p1.y) * t;
      var pw = itemS.p1.w + (itemS.p2.w - itemS.p1.w) * t;
      var widthMul = itemS.seg.width + (itemS.next.width - itemS.seg.width) * t;
      var scale = itemS.p1.scale + (itemS.p2.scale - itemS.p1.scale) * t;
      if (widthMul < 0.2) continue;
      var sx = px + (s.x / widthMul) * pw;
      drawables.push({
        type: "sprite",
        s: s,
        sx: Math.round(sx),
        sy: Math.round(py),
        scale: scale,
        halfPx: Math.abs((s.hw / widthMul) * pw)
      });
    }
    var shots = run.shots || [];
    var shot;
    for (shot = 0; shot < shots.length; shot++) {
      var sh = shots[shot];
      var qIdx = Math.floor(sh.z / SEG);
      var itemQ = byIndex[qIdx];
      if (!itemQ) continue;
      var tq = clamp((sh.z - qIdx * SEG) / SEG, 0, 1);
      var qpx = itemQ.p1.x + (itemQ.p2.x - itemQ.p1.x) * tq;
      var qpy = itemQ.p1.y + (itemQ.p2.y - itemQ.p1.y) * tq;
      var qpw = itemQ.p1.w + (itemQ.p2.w - itemQ.p1.w) * tq;
      var qwm = itemQ.seg.width + (itemQ.next.width - itemQ.seg.width) * tq;
      var qs = itemQ.p1.scale + (itemQ.p2.scale - itemQ.p1.scale) * tq;
      if (qwm < 0.2) continue;
      drawables.push({
        type: "shot",
        sx: Math.round(qpx + (sh.x / qwm) * qpw),
        sy: Math.round(qpy),
        scale: qs
      });
    }
    var gi;
    for (gi = 0; gi < run.world.gates.length; gi++) {
      var itemG = byIndex[run.world.gates[gi]];
      if (!itemG) continue;
      drawables.push({
        type: "gate",
        hp: itemG.seg.gateHp,
        max: itemG.seg.gateMax,
        flash: itemG.seg.flash,
        p1: itemG.p1,
        scale: itemG.p1.scale
      });
    }
    drawables.sort(function (a, b) { return a.scale - b.scale; });

    return {
      items: items,
      drawables: drawables,
      horizon: Math.round(screenH / 2),
      stage: STAGES[run.phase],
      playerY: playerY
    };
  }

  return {
    SEG: SEG,
    ROAD_W: ROAD_W,
    CAM_H: CAM_H,
    CAM_DEPTH: CAM_DEPTH,
    DRAW: DRAW,
    PLAYER_Z: PLAYER_Z,
    PLAYER_HALF: PLAYER_HALF,
    STAGES: STAGES,
    UI: UI,
    KINDS: KINDS,
    createRun: createRun,
    loadPhase: loadPhase,
    engage: engage,
    step: step,
    view: view,
    project: project,
    buildPhase: buildPhase,
    segmentAt: segmentAt,
    stageOf: stageOf
  };
});
