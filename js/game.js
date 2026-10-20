/* City Raid presentation: 320x240 framebuffer, PS1-style grade, bitmap HUD. */
(function () {
  "use strict";

  var W = 320;
  var H = 240;
  var view = document.getElementById("view");
  var ctx = view.getContext("2d", { alpha: false });
  var world = document.createElement("canvas");
  world.width = W;
  world.height = H;
  var wctx = world.getContext("2d", { alpha: false });

  var atTitle = true;
  var paused = false;
  var run = null;
  var decor = null;
  var shipBank = 0;
  var bursts = [];
  var notes = [];
  var late = [];
  var flash = 0;
  var bestLatch = false;
  var lastWarn = -10;
  var reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  var held = {};
  var pointer = false;
  var pointerAxis = 0;
  var padWas = {};
  var colorCache = {};

  var BAYER = [
    0, 8, 2, 10,
    12, 4, 14, 6,
    3, 11, 1, 9,
    15, 7, 13, 5
  ];

  var SHIP = [
    ".........4.........",
    "......1111111......",
    "....11222222211....",
    "..222211111111222..",
    "2222211115111122222",
    "..222211111111222..",
    "...22...111...22...",
    "...33....1....33...",
    "......3333333......"
  ];
  var SHIP_COLOR = {
    "1": "#d5dbe6",
    "2": "#8b93a6",
    "3": "#ff6a2a",
    "4": "#f0c84a",
    "5": "#1c2430"
  };
  var MINI = ["..4..", ".111.", "11111", ".131."];

  var ART = {
    heli: {
      colors: { "1": "#9aa890", "2": "#d5e2c4", "3": "#e8f0dc", "4": "#1a221c" },
      frames: [
        ["..333.333..", ".....1.....", "..1111111..", ".112222211.", "..1111111..", "....111....", "...1...1..."],
        ["333.....333", ".....1.....", "..1111111..", ".112222211.", "..1111111..", "....111....", "...1...1..."]
      ],
      lift: 4
    },
    car: {
      colors: { "1": "#6a7380", "2": "#c8d0d8", "3": "#8fd0e8" },
      armor: { "1": "#6a4038", "2": "#e8d0c0", "3": "#e05038" },
      frames: [["..2222222..", ".111111111.", ".113333311.", ".111111111.", "2.........2"]],
      lift: 0
    },
    drone: {
      colors: { "1": "#d0d4dc", "2": "#f8f8f8", "3": "#7af0ff", "4": "#ff48a0" },
      frames: [["3....4....3", "..1111111..", ".111111111.", "..1144411..", "....111...."]],
      lift: 6
    },
    jet: {
      colors: { "1": "#d8dce4", "2": "#9aa2b0", "3": "#ff7840", "4": "#f0d060" },
      frames: [[".....4.....", "..2222222..", ".111111111.", "..1133311..", "...11111...", "..3.....3.."]],
      lift: 5
    },
    fuel: {
      colors: { "1": "#d8d2c4", "2": "#f0d35a", "3": "#e05038" },
      frames: [["..1111111..", "..1212121..", "..1111111..", "..3333333..", "..1111111.."]],
      lift: 0
    },
    rubble: {
      colors: { "1": "#5a5048", "2": "#2a2420" },
      frames: [[".2..1.1..2.", "11221112211", ".211111112.", "..2.....2.."]],
      lift: 0
    }
  };

  function checkArt() {
    var name, art, f, r, w;
    for (name in ART) {
      art = ART[name];
      w = art.frames[0][0].length;
      for (f = 0; f < art.frames.length; f++) {
        for (r = 0; r < art.frames[f].length; r++) {
          if (art.frames[f][r].length !== w) throw new Error("sprite " + name + " row " + r);
        }
      }
    }
    w = SHIP[0].length;
    for (r = 0; r < SHIP.length; r++) if (SHIP[r].length !== w) throw new Error("ship row " + r);
  }

  function rgb(hex) {
    var hit = colorCache[hex];
    if (hit) return hit;
    var n = parseInt(hex.slice(1), 16);
    hit = [(n >> 16) & 255, (n >> 8) & 255, n & 255];
    colorCache[hex] = hit;
    return hit;
  }

  function mix(a, b, t) {
    if (t < 0) t = 0;
    if (t > 1) t = 1;
    return [
      (a[0] + (b[0] - a[0]) * t) | 0,
      (a[1] + (b[1] - a[1]) * t) | 0,
      (a[2] + (b[2] - a[2]) * t) | 0
    ];
  }

  function css(c) { return "rgb(" + c[0] + "," + c[1] + "," + c[2] + ")"; }

  function palOf(stage) {
    if (stage._rgb) return stage._rgb;
    var o = {};
    var k;
    for (k in stage.pal) o[k] = rgb(stage.pal[k]);
    stage._rgb = o;
    return o;
  }

  function pad(n, width) {
    var s = String(Math.max(0, n | 0));
    while (s.length < width) s = "0" + s;
    return s;
  }

  function formatTime(t) {
    var s = Math.max(0, Math.floor(t));
    var m = Math.floor(s / 60);
    var r = s % 60;
    return m + ":" + (r < 10 ? "0" : "") + r;
  }

  function blit(ctx2, text, x, y, scale, color) {
    ctx2.fillStyle = color;
    var pen = x;
    var i, row, col, bits, glyph, ch;
    for (i = 0; i < text.length; i++) {
      ch = text.charAt(i);
      glyph = Font.glyphs[ch] || Font.glyphs[" "];
      for (row = 0; row < 7; row++) {
        bits = glyph[row];
        for (col = 0; col < 5; col++) {
          if (bits & (1 << (4 - col))) {
            ctx2.fillRect(pen + col * scale, y + row * scale, scale, scale);
          }
        }
      }
      pen += 6 * scale;
    }
  }

  function drawText(ctx2, text, x, y, scale, color, align, shadow) {
    var s = String(text).toUpperCase();
    var width = s.length * 6 * scale;
    var pen = x;
    if (align === "center") pen = x - width / 2;
    else if (align === "right") pen = x - width;
    pen = Math.round(pen);
    y = Math.round(y);
    if (shadow !== false) blit(ctx2, s, pen + scale, y + scale, scale, "#120c10");
    blit(ctx2, s, pen, y, scale, color);
  }

  function quad(ctx2, pts) {
    ctx2.beginPath();
    ctx2.moveTo(pts[0][0], pts[0][1]);
    ctx2.lineTo(pts[1][0], pts[1][1]);
    ctx2.lineTo(pts[2][0], pts[2][1]);
    ctx2.lineTo(pts[3][0], pts[3][1]);
    ctx2.closePath();
    ctx2.fill();
  }

  function drawBitmap(ctx2, rows, colors, cx, cy, sc, flashOn) {
    var w = rows[0].length;
    var h = rows.length;
    var left = Math.round(cx - (w * sc) / 2);
    var top = Math.round(cy);
    var r, c, ch;
    for (r = 0; r < h; r++) {
      for (c = 0; c < w; c++) {
        ch = rows[r].charAt(c);
        if (ch === ".") continue;
        ctx2.fillStyle = flashOn ? "#fff8e8" : (colors[ch] || "#fff");
        ctx2.fillRect(left + c * sc, top + r * sc, sc, sc);
      }
    }
  }

  function drawShip(ctx2, bank, hidden, dying, yOverride) {
    if (hidden) return;
    var sc = 2;
    var lean = Math.round(bank * 6);
    var y0 = yOverride != null ? yOverride : (dying ? 212 : 198);
    var x0 = 160 + Math.round(bank * 8);
    ctx2.fillStyle = "rgba(0,0,0,0.4)";
    ctx2.fillRect(x0 - 18, y0 + 20, 36, 3);
    var r, c, row, shift, ch;
    for (r = 0; r < SHIP.length; r++) {
      row = SHIP[r];
      shift = Math.round(lean * (1 - r / SHIP.length));
      for (c = 0; c < row.length; c++) {
        ch = row.charAt(c);
        if (ch === ".") continue;
        ctx2.fillStyle = dying && ((r + c) & 1) === 0 ? "#ffb060" : SHIP_COLOR[ch];
        ctx2.fillRect(Math.round(x0 - (row.length * sc) / 2 + c * sc + shift), y0 + r * sc, sc, sc);
      }
    }
  }

  function drawMini(ctx2, x, y) {
    var r, c, ch;
    for (r = 0; r < MINI.length; r++) {
      for (c = 0; c < MINI[r].length; c++) {
        ch = MINI[r].charAt(c);
        if (ch === ".") continue;
        ctx2.fillStyle = ch === "4" ? "#f0c84a" : ch === "3" ? "#ff6a2a" : "#d5dbe6";
        ctx2.fillRect(x + c, y + r, 1, 1);
      }
    }
  }

  function drawSun(ctx2, color, x, y, radius) {
    var py, px;
    ctx2.fillStyle = css(color);
    for (py = -radius; py <= radius; py++) {
      for (px = -radius; px <= radius; px++) {
        if (px * px + py * py > radius * radius) continue;
        if (((px + py) & 1) && px * px + py * py > (radius - 2) * (radius - 2)) continue;
        ctx2.fillRect(x + px, y + py, 1, 1);
      }
    }
  }

  function drawSkyline(ctx2, pal, pos, seed) {
    var col = mix(pal.buildA, [0, 0, 0], 0.45);
    var shift = Math.floor(pos * 0.02);
    var i, h, bw, x;
    for (i = 0; i < 22; i++) {
      h = 8 + ((i * 37 + seed) % 34);
      bw = 8 + ((i * 13) % 12);
      x = ((i * 16 - shift) % 380 + 380) % 380 - 24;
      ctx2.fillStyle = css(col);
      ctx2.fillRect(x, 120 - h, bw, h);
      if (((i + seed) % 3) === 0 && h > 16) {
        ctx2.fillStyle = css(pal.win);
        ctx2.fillRect(x + 2, 120 - h + 3, 2, 2);
      }
    }
  }

  function drawSky(ctx2, stage, pal, pos) {
    var top = pal.skyTop;
    var bot = pal.skyHor;
    var bands = 8;
    var i, t, y0, y1;
    for (i = 0; i < bands; i++) {
      t = i / (bands - 1);
      y0 = Math.floor(120 * i / bands);
      y1 = Math.floor(120 * (i + 1) / bands);
      ctx2.fillStyle = css(mix(top, bot, t));
      ctx2.fillRect(0, y0, W, y1 - y0 + 1);
    }
    ctx2.fillStyle = css(mix(pal.buildB, [0, 0, 0], 0.55));
    ctx2.fillRect(0, 120, W, H - 120);
    if (stage.stars) {
      for (i = 0; i < 36; i++) {
        var sx = (i * 97 + stage.seed) % W;
        var sy = (i * 53 + stage.seed) % 100;
        if (i % 9 === Math.floor(decorTime(stage) * 2) % 9) continue;
        ctx2.fillStyle = i % 5 === 0 ? "#f4f6ff" : "#8c94b4";
        ctx2.fillRect(sx, sy, 1, 1);
      }
    }
    drawSun(ctx2, pal.sun, stage.sunAt[0], stage.sunAt[1], stage.sunAt[2]);
    drawSkyline(ctx2, pal, pos, stage.seed);
  }

  function decorTime() { return decor ? decor.time : 0; }

  function drawBuilding(ctx2, x1, y1, h1, x2, y2, h2, side, face, roof) {
    var in1 = x1;
    var in2 = x2;
    var o1 = Math.min(26, h1 * 0.2);
    var o2 = Math.min(26, h2 * 0.2);
    ctx2.fillStyle = face;
    quad(ctx2, [
      [in1, y1],
      [in1, y1 - h1],
      [in2, y2 - h2],
      [in2, y2]
    ]);
    ctx2.fillStyle = roof;
    if (side < 0) {
      quad(ctx2, [
        [in1, y1 - h1],
        [in1 - o1, y1 - h1],
        [in2 - o2, y2 - h2],
        [in2, y2 - h2]
      ]);
    } else {
      quad(ctx2, [
        [in1, y1 - h1],
        [in1 + o1, y1 - h1],
        [in2 + o2, y2 - h2],
        [in2, y2 - h2]
      ]);
    }
  }

  function drawWindows(ctx2, edgeX, baseY, height, side, color) {
    if (height < 18) return;
    var rows = Math.min(4, Math.floor(height / 16));
    var ww = Math.max(1, Math.round(height * 0.045));
    var wh = Math.max(1, Math.round(height * 0.04));
    var r, wy, x;
    ctx2.fillStyle = color;
    for (r = 0; r < rows; r++) {
      wy = Math.round(baseY - height * (0.25 + r * 0.18));
      x = side < 0 ? Math.round(edgeX - ww - 2) : Math.round(edgeX + 2);
      ctx2.fillRect(x, wy, ww, wh);
    }
  }

  function drawSegment(ctx2, item, pal) {
    var p1 = item.p1;
    var p2 = item.p2;
    if (p2.y > H + 30) return;
    if (p1.y < -40 && p2.y < -40) return;
    var fogT = Math.pow(item.depth, 1.25);
    var stripe = item.seg.stripe;
    var road = mix(stripe ? pal.roadB : pal.roadA, pal.skyHor, fogT * 0.92);
    var side = mix(pal.side, pal.skyHor, fogT * 0.92);
    var faceL = mix(stripe ? pal.buildA : pal.buildB, pal.skyHor, Math.min(1, fogT + 0.08));
    var faceR = mix(stripe ? pal.buildB : pal.buildA, pal.skyHor, Math.min(1, fogT + 0.08));
    var roof = mix(pal.roof, pal.skyHor, Math.min(1, fogT + 0.12));
    var edge = item.seg.finish ? pal.sun : (stripe ? pal.edge : mix(pal.edge, [0, 0, 0], 0.5));
    edge = mix(edge, pal.skyHor, fogT * 0.8);
    var sw1 = p1.w * ((item.seg.width + 0.14) / item.seg.width);
    var sw2 = p2.w * ((item.next.width + 0.14) / item.next.width);
    var hL1 = item.seg.bhL * p1.scale * H / 2;
    var hL2 = item.seg.bhL * p2.scale * H / 2;
    var hR1 = item.seg.bhR * p1.scale * H / 2;
    var hR2 = item.seg.bhR * p2.scale * H / 2;

    drawBuilding(ctx2, p1.x - sw1, p1.y, hL1, p2.x - sw2, p2.y, hL2, -1, css(faceL), css(roof));
    drawBuilding(ctx2, p1.x + sw1, p1.y, hR1, p2.x + sw2, p2.y, hR2, 1, css(faceR), css(roof));

    ctx2.fillStyle = css(side);
    quad(ctx2, [
      [p1.x - sw1, p1.y], [p1.x - p1.w, p1.y],
      [p2.x - p2.w, p2.y], [p2.x - sw2, p2.y]
    ]);
    quad(ctx2, [
      [p1.x + p1.w, p1.y], [p1.x + sw1, p1.y],
      [p2.x + sw2, p2.y], [p2.x + p2.w, p2.y]
    ]);

    ctx2.fillStyle = css(road);
    quad(ctx2, [
      [p1.x - p1.w, p1.y], [p1.x + p1.w, p1.y],
      [p2.x + p2.w, p2.y], [p2.x - p2.w, p2.y]
    ]);

    var e1 = Math.max(1, p1.w * 0.07);
    var e2 = Math.max(1, p2.w * 0.07);
    ctx2.fillStyle = css(edge);
    quad(ctx2, [
      [p1.x - p1.w, p1.y], [p1.x - p1.w + e1, p1.y],
      [p2.x - p2.w + e2, p2.y], [p2.x - p2.w, p2.y]
    ]);
    quad(ctx2, [
      [p1.x + p1.w - e1, p1.y], [p1.x + p1.w, p1.y],
      [p2.x + p2.w, p2.y], [p2.x + p2.w - e2, p2.y]
    ]);

    if (stripe || item.seg.finish) {
      var cw1 = Math.max(1, p1.w * (item.seg.finish ? 0.05 : 0.03));
      var cw2 = Math.max(1, p2.w * (item.seg.finish ? 0.05 : 0.03));
      ctx2.fillStyle = css(mix(item.seg.finish ? pal.sun : pal.line, pal.skyHor, fogT * 0.75));
      quad(ctx2, [
        [p1.x - cw1, p1.y], [p1.x + cw1, p1.y],
        [p2.x + cw2, p2.y], [p2.x - cw2, p2.y]
      ]);
    }

    if (item.depth < 0.62) {
      var win = css(pal.win);
      var win2 = css(pal.win2 || pal.win);
      var use2 = (item.i % 4) === 0;
      drawWindows(ctx2, p1.x - sw1, p1.y, hL1, -1, use2 ? win2 : win);
      drawWindows(ctx2, p1.x + sw1, p1.y, hR1, 1, use2 ? win : win2);
    }
  }

  function drawGate(ctx2, g) {
    var x = g.p1.x;
    var y = g.p1.y;
    var w = g.p1.w;
    if (w < 2) return;
    var beam = Math.max(8, Math.round(w * 0.2));
    var top = y - beam;
    var left = Math.round(x - w);
    var right = Math.round(x + w);
    var stub, tw, px, stripe, on, cracks, i, cx;
    if (g.hp <= 0) {
      stub = Math.max(3, Math.round(w * 0.16));
      ctx2.fillStyle = "#4a4038";
      ctx2.fillRect(left, top, stub, beam);
      ctx2.fillRect(right - stub, top, stub, beam);
      return;
    }
    tw = Math.max(3, Math.round(w * 0.08));
    ctx2.fillStyle = g.flash > 0 ? "#fff2d0" : "#2a241c";
    ctx2.fillRect(left, top - Math.round(beam * 0.45), tw, Math.round(beam * 1.45));
    ctx2.fillRect(right - tw, top - Math.round(beam * 0.45), tw, Math.round(beam * 1.45));
    stripe = Math.max(3, Math.round(w * 0.05));
    for (px = left; px < right; px += stripe) {
      on = (Math.floor((px - left) / stripe) % 2) === 0;
      ctx2.fillStyle = g.flash > 0 ? "#fff" : (on ? "#f0d35a" : "#16120e");
      ctx2.fillRect(px, top, Math.min(stripe, right - px), beam);
    }
    cracks = g.max - g.hp;
    ctx2.fillStyle = "#100e0c";
    for (i = 0; i < cracks; i++) {
      cx = left + Math.round(((i + 1) * (right - left)) / (cracks + 1));
      ctx2.fillRect(cx, top, 1, beam);
    }
    if (w > 50 && beam > 10) {
      drawText(ctx2, "PARE", x, top + Math.max(0, (beam - 7) / 2), 1, "#1a1208", "center", false);
    }
  }

  function drawSprite(ctx2, d, time) {
    var art = ART[d.s.kind];
    if (!art) return;
    if (d.sx < -90 || d.sx > W + 90) return;
    var frames = art.frames;
    var frame = 0;
    if (frames.length > 1) frame = Math.floor(time * 16 + d.s.phase) % frames.length;
    var rows = frames[frame];
    var sc = Math.max(1, Math.min(5, Math.round((d.halfPx * 2) / rows[0].length)));
    var colors = art.colors;
    if (d.s.kind === "car" && d.s.maxHp >= 3) colors = art.armor;
    var top = d.sy - rows.length * sc - art.lift * sc;
    drawBitmap(ctx2, rows, colors, d.sx, top, sc, d.s.flash > 0);
  }

  function projectAt(byI, lane, z) {
    var idx = Math.floor(z / City.SEG);
    var item = byI[idx];
    if (!item) return null;
    var t = (z - idx * City.SEG) / City.SEG;
    if (t < 0) t = 0;
    if (t > 1) t = 1;
    var px = item.p1.x + (item.p2.x - item.p1.x) * t;
    var py = item.p1.y + (item.p2.y - item.p1.y) * t;
    var pw = item.p1.w + (item.p2.w - item.p1.w) * t;
    var wm = item.seg.width + (item.next.width - item.seg.width) * t;
    if (wm < 0.2) return null;
    return { x: Math.round(px + (lane / wm) * pw), y: Math.round(py) };
  }

  function drawWorld(ctx2, subject, titleMode) {
    var stage = City.stageOf(subject);
    var pal = palOf(stage);
    var frame = City.view(subject, W, H);
    var byI = {};
    var i;
    drawSky(ctx2, stage, pal, subject.pos);
    for (i = frame.items.length - 1; i >= 0; i--) {
      byI[frame.items[i].i] = frame.items[i];
      drawSegment(ctx2, frame.items[i], pal);
    }
    for (i = 0; i < frame.drawables.length; i++) {
      var d = frame.drawables[i];
      if (d.type === "sprite") drawSprite(ctx2, d, subject.time);
      else if (d.type === "shot") {
        var len = Math.max(3, Math.round(d.scale * 5200));
        ctx2.fillStyle = "#ffe6a0";
        ctx2.fillRect(d.sx, d.sy - len, 2, len);
      } else if (d.type === "gate") drawGate(ctx2, d);
    }
    var b, p;
    for (b = 0; b < bursts.length; b++) {
      p = projectAt(byI, bursts[b].lane, bursts[b].z);
      if (!p) continue;
      var rise = bursts[b].age * 36;
      ctx2.fillStyle = bursts[b].color;
      ctx2.fillRect(p.x, p.y - rise, 2, 2);
      ctx2.fillRect(p.x + 3, p.y - rise - 2, 1, 1);
    }
    for (b = 0; b < notes.length; b++) {
      p = projectAt(byI, notes[b].lane, notes[b].z);
      if (!p) continue;
      late.push({
        text: notes[b].text,
        x: p.x,
        y: p.y - 10 - notes[b].age * 16,
        color: "#ffe6a0"
      });
    }
    var hidden = false;
    var dying = false;
    var bank = 0;
    if (titleMode) bank = subject.playerX * 3;
    else {
      bank = shipBank;
      dying = subject.mode === "crash";
      hidden = subject.mode === "over" || subject.mode === "win" ||
        (subject.mode === "play" && subject.invuln > 0 && (Math.floor(subject.time * 14) % 2) === 0);
    }
    drawShip(ctx2, bank, hidden, dying, titleMode ? 142 : null);
  }

  function quantize(context) {
    var img = context.getImageData(0, 0, W, H);
    var d = img.data;
    var y, x, i, m, r, g, b;
    for (y = 0; y < H; y++) {
      for (x = 0; x < W; x++) {
        i = (y * W + x) * 4;
        m = (BAYER[(y & 3) * 4 + (x & 3)] - 7.5) * 1.7;
        r = d[i] + m; if (r < 0) r = 0; else if (r > 255) r = 255;
        g = d[i + 1] + m; if (g < 0) g = 0; else if (g > 255) g = 255;
        b = d[i + 2] + m; if (b < 0) b = 0; else if (b > 255) b = 255;
        d[i] = r & 0xf8;
        d[i + 1] = g & 0xf8;
        d[i + 2] = b & 0xf8;
      }
    }
    context.putImageData(img, 0, 0);
  }

  function dim(ctx2, a) {
    ctx2.fillStyle = "rgba(6,4,10," + a + ")";
    ctx2.fillRect(0, 0, W, H);
  }

  function panel(ctx2, x, y, w, h) {
    ctx2.fillStyle = "#100c12";
    ctx2.fillRect(x, y, w, h);
    ctx2.fillStyle = "#c8a56a";
    ctx2.fillRect(x, y, w, 1);
    ctx2.fillRect(x, y + h - 1, w, 1);
    ctx2.fillRect(x, y, 1, h);
    ctx2.fillRect(x + w - 1, y, 1, h);
  }

  function drawHUD(ctx2, subject) {
    var stage = City.stageOf(subject);
    var ui = City.UI;
    drawText(ctx2, ui.points + " " + pad(subject.score, 6), 8, 6, 1, "#f4efe4", "left");
    drawText(ctx2, ui.phase + " " + pad(subject.phase + 1, 2) + " " + ui.of + " 10", 312, 6, 1, "#f4efe4", "right");
    var i;
    for (i = 0; i < subject.lives; i++) drawMini(ctx2, 8 + i * 8, 17);
    var cells = 10;
    var filled = Math.round(subject.fuel * cells);
    var x0 = 312 - cells * 7;
    var blink = (Math.floor(subject.time * 6) % 2) === 0;
    var c;
    for (c = 0; c < cells; c++) {
      ctx2.fillStyle = c < filled ? (subject.fuel < 0.25 && blink ? "#ff6840" : "#e6a83a") : "#24180e";
      ctx2.fillRect(x0 + c * 7, 17, 5, 7);
    }
    drawText(ctx2, stage.name, 8, 28, 1, "#d8c49a", "left");
    if (subject.mode === "play") {
      var wy = 42;
      if (subject.fuel < 0.25 && blink) {
        drawText(ctx2, ui.low, 160, wy, 1, "#ff7848", "center");
        wy += 10;
      }
      if (subject.warnGate) drawText(ctx2, ui.barricade, 160, wy, 1, "#ffd060", "center");
    }
  }

  function drawBrief(ctx2, subject) {
    var stage = City.stageOf(subject);
    var ui = City.UI;
    dim(ctx2, 0.58);
    panel(ctx2, 16, 26, 288, 190);
    drawText(ctx2, ui.phase + " " + pad(subject.phase + 1, 2) + " " + ui.of + " 10", 160, 38, 1, "#d8c49a", "center");
    drawText(ctx2, stage.name, 160, 54, 2, "#f4efe4", "center");
    drawText(ctx2, stage.sub, 160, 78, 1, "#e0b56a", "center");
    drawText(ctx2, stage.tip[0], 160, 100, 1, "#f4efe4", "center");
    drawText(ctx2, stage.tip[1], 160, 112, 1, "#f4efe4", "center");
    drawText(ctx2, ui.help1, 160, 136, 1, "#b8c0c8", "center");
    drawText(ctx2, ui.help2, 160, 148, 1, "#b8c0c8", "center");
    drawText(ctx2, ui.help3, 160, 160, 1, "#b8c0c8", "center");
    if ((Math.floor(Date.now() / 420) % 2) === 0) drawText(ctx2, ui.go, 160, 184, 1, "#f0d080", "center");
  }

  function drawTitle(ctx2) {
    var ui = City.UI;
    ctx2.fillStyle = "rgba(6,4,10,0.78)";
    ctx2.fillRect(0, 0, W, 64);
    ctx2.fillRect(0, 176, W, 64);
    drawText(ctx2, ui.title, 160, 12, 3, "#f4efe4", "center");
    drawText(ctx2, ui.sub, 160, 42, 1, "#e0b56a", "center");
    drawText(ctx2, ui.phases, 160, 182, 1, "#d8c49a", "center");
    if ((Math.floor(decor.time * 2) % 2) === 0) drawText(ctx2, ui.start, 160, 196, 1, "#f4efe4", "center");
    var best = bestScore();
    if (best > 0) drawText(ctx2, ui.best + " " + pad(best, 6), 160, 214, 1, "#b8a078", "center");
    else drawText(ctx2, ui.practice, 160, 214, 1, "#8a8478", "center");
  }

  function drawOver(ctx2, subject) {
    var ui = City.UI;
    dim(ctx2, 0.66);
    panel(ctx2, 28, 48, 264, 150);
    drawText(ctx2, ui.over, 160, 64, 2, "#f4efe4", "center");
    drawText(ctx2, ui.points + " " + pad(subject.score, 6), 160, 96, 1, "#f0d080", "center");
    drawText(ctx2, ui.time + " " + formatTime(subject.time), 160, 112, 1, "#d8c49a", "center");
    drawText(ctx2, ui.best + " " + pad(bestScore(), 6), 160, 128, 1, "#b8a078", "center");
    if ((Math.floor(Date.now() / 420) % 2) === 0) drawText(ctx2, ui.again, 160, 156, 1, "#f4efe4", "center");
  }

  function drawWin(ctx2, subject) {
    var ui = City.UI;
    dim(ctx2, 0.6);
    panel(ctx2, 20, 40, 280, 164);
    drawText(ctx2, ui.win1, 160, 56, 2, "#f4efe4", "center");
    drawText(ctx2, ui.win2, 160, 80, 1, "#e0b56a", "center");
    drawText(ctx2, ui.points + " " + pad(subject.score, 6), 160, 104, 1, "#f0d080", "center");
    drawText(ctx2, ui.time + " " + formatTime(subject.time), 160, 120, 1, "#d8c49a", "center");
    drawText(ctx2, ui.best + " " + pad(bestScore(), 6), 160, 136, 1, "#b8a078", "center");
    if ((Math.floor(Date.now() / 420) % 2) === 0) drawText(ctx2, ui.again, 160, 164, 1, "#f4efe4", "center");
  }

  function draw() {
    late = [];
    wctx.setTransform(1, 0, 0, 1, 0, 0);
    wctx.imageSmoothingEnabled = false;
    var subject = atTitle ? decor : run;
    var ox = 0;
    if (!reduced && !atTitle && run && run.shake) ox = Math.round(Math.sin(run.time * 42) * run.shake);
    wctx.setTransform(1, 0, 0, 1, ox, 0);
    if (subject) drawWorld(wctx, subject, atTitle);
    wctx.setTransform(1, 0, 0, 1, 0, 0);
    quantize(wctx);
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(world, 0, 0);
    if (flash > 0) {
      ctx.fillStyle = "rgba(255,236,210," + Math.min(0.7, flash) + ")";
      ctx.fillRect(0, 0, W, H);
    }
    var i;
    for (i = 0; i < late.length; i++) drawText(ctx, late[i].text, late[i].x, late[i].y, 1, late[i].color, "center");
    if (atTitle) {
      drawTitle(ctx);
      return;
    }
    if (run.mode === "brief") {
      drawBrief(ctx, run);
      return;
    }
    if (run.mode === "over") {
      drawOver(ctx, run);
      return;
    }
    if (run.mode === "win") {
      drawWin(ctx, run);
      return;
    }
    if (paused) dim(ctx, 0.55);
    else if (run.mode === "clear") dim(ctx, 0.4);
    else if (run.mode === "crash") dim(ctx, 0.22);
    drawHUD(ctx, run);
    if (paused) {
      drawText(ctx, City.UI.pause, 160, 108, 2, "#f4efe4", "center");
      drawText(ctx, City.UI.help3, 160, 132, 1, "#d8c49a", "center");
    } else if (run.mode === "clear") {
      drawText(ctx, City.UI.clear, 160, 96, 2, "#f4efe4", "center");
      if (run.clearBonus) drawText(ctx, "+" + run.clearBonus, 160, 120, 1, "#f0d080", "center");
    } else if (run.mode === "crash" && City.UI.why[run.why]) {
      drawText(ctx, City.UI.why[run.why], 160, 108, 1, "#ffb090", "center");
    }
  }

  function spawnBurst(lane, z, color, n) {
    var i;
    for (i = 0; i < n; i++) {
      if (bursts.length > 64) bursts.shift();
      bursts.push({
        lane: lane + (i - n / 2) * 0.035,
        z: z + (i - n / 2) * 28,
        age: 0,
        life: 0.26 + (i % 3) * 0.08,
        color: color
      });
    }
  }

  function handle(e) {
    if (e.t === "shot") Sfx.shot();
    else if (e.t === "explode") {
      Sfx.explode();
      spawnBurst(e.x, e.z, e.kind === "gate" ? "#ffd060" : "#ff7840", 8);
      flash = Math.max(flash, 0.12);
    } else if (e.t === "spark") spawnBurst(e.x, e.z, "#ffe6a0", 3);
    else if (e.t === "fuel") {
      Sfx.fuel();
      spawnBurst(e.x, e.z, "#b0ff70", 5);
    } else if (e.t === "crash") {
      Sfx.crash();
      spawnBurst(e.x, e.z, "#ff5020", 14);
      flash = 0.5;
    } else if (e.t === "score") notes.push({ text: "+" + e.n, lane: e.x, z: e.z, age: 0, life: 0.75 });
    else if (e.t === "life") Sfx.life();
    else if (e.t === "clear") Sfx.clear();
  }

  function ageFx(dt) {
    var i;
    for (i = bursts.length - 1; i >= 0; i--) {
      bursts[i].age += dt;
      if (bursts[i].age > bursts[i].life) bursts.splice(i, 1);
    }
    for (i = notes.length - 1; i >= 0; i--) {
      notes[i].age += dt;
      if (notes[i].age > notes[i].life) notes.splice(i, 1);
    }
    if (flash > 0) flash = Math.max(0, flash - dt);
  }

  function storageGet(key) {
    try { return localStorage.getItem(key); } catch (e) { return null; }
  }
  function bestScore() {
    return +storageGet("cityraid.best") || 0;
  }
  function saveBest(n) {
    try {
      if (n > bestScore()) localStorage.setItem("cityraid.best", String(n | 0));
    } catch (e) { /* private mode */ }
  }

  function clamp1(v) { return v < -1 ? -1 : v > 1 ? 1 : v; }

  function readInput() {
    var x = 0;
    var accel = 0;
    if (held.ArrowLeft || held.KeyA) x -= 1;
    if (held.ArrowRight || held.KeyD) x += 1;
    if (held.ArrowUp || held.KeyW) accel += 1;
    if (held.ArrowDown || held.KeyS) accel -= 1;
    if (pointer && pointerAxis !== 0) x = pointerAxis;
    var fire = !!(held.Space || held.KeyZ || held.KeyK || (pointer && !atTitle && run && run.mode === "play"));
    var pads = navigator.getGamepads ? navigator.getGamepads() : [];
    var p, i;
    for (i = 0; i < pads.length; i++) {
      p = pads[i];
      if (!p) continue;
      var ax = p.axes && p.axes.length ? p.axes[0] : 0;
      var ay = p.axes && p.axes.length > 1 ? p.axes[1] : 0;
      if (Math.abs(ax) > 0.28) x = clamp1(x + ax);
      if (ay < -0.35) accel = 1;
      else if (ay > 0.35) accel = -1;
      if (p.buttons[14] && p.buttons[14].pressed) x = -1;
      if (p.buttons[15] && p.buttons[15].pressed) x = 1;
      if (p.buttons[12] && p.buttons[12].pressed) accel = 1;
      if (p.buttons[13] && p.buttons[13].pressed) accel = -1;
      if (p.buttons[7] && p.buttons[7].pressed) accel = 1;
      if (p.buttons[6] && p.buttons[6].pressed) accel = -1;
      if (p.buttons[0] && p.buttons[0].pressed) fire = true;
      break;
    }
    return { x: clamp1(x), accel: clamp1(accel), fire: fire };
  }

  function padEdge(index, pressed) {
    var was = !!padWas[index];
    padWas[index] = pressed;
    return pressed && !was;
  }

  function pollMenuGamepad() {
    var pads = navigator.getGamepads ? navigator.getGamepads() : [];
    var p = null;
    var i;
    for (i = 0; i < pads.length; i++) if (pads[i]) { p = pads[i]; break; }
    if (!p) return;
    var fireEdge = padEdge(0, !!(p.buttons[0] && p.buttons[0].pressed));
    var startEdge = padEdge(9, !!(p.buttons[9] && p.buttons[9].pressed));
    if (atTitle && (fireEdge || startEdge)) beginGame(0);
    else if (run && run.mode === "brief" && (fireEdge || startEdge)) City.engage(run);
    else if (run && (run.mode === "over" || run.mode === "win") && (fireEdge || startEdge)) backToTitle();
    else if (startEdge && (run.mode === "play" || run.mode === "crash" || paused)) paused = !paused;
  }

  function beginGame(phase) {
    run = City.createRun(phase || 0);
    atTitle = false;
    paused = false;
    bestLatch = false;
    bursts = [];
    notes = [];
    flash = 0;
    shipBank = 0;
    Sfx.unlock();
  }

  function backToTitle() {
    atTitle = true;
    paused = false;
    run = null;
    bestLatch = false;
    bursts = [];
    notes = [];
  }

  function tick(dt) {
    pollMenuGamepad();
    if (atTitle) {
      decor.time += dt;
      decor.pos += 340 * dt;
      var limit = decor.world.segments[decor.world.lastGate].z - City.SEG * 30;
      if (decor.pos > limit) decor.pos = City.SEG * 16;
      decor.playerX = Math.sin(decor.time * 0.4) * 0.05;
      return;
    }
    if (!run) return;
    if (paused) {
      Sfx.engine(0, false);
      return;
    }
    if (run.mode === "brief" || run.mode === "over" || run.mode === "win") {
      Sfx.engine(0, false);
      ageFx(dt);
      if ((run.mode === "over" || run.mode === "win") && !bestLatch) {
        bestLatch = true;
        saveBest(run.score);
        if (run.mode === "win") Sfx.win();
      }
      return;
    }
    var input = readInput();
    var events = City.step(run, input, dt);
    var i;
    for (i = 0; i < events.length; i++) handle(events[i]);
    var stage = City.stageOf(run);
    Sfx.engine(run.speed / stage.maxSpeed, run.mode === "play");
    if (run.mode === "play") {
      var seg = City.segmentAt(run, run.pos + City.PLAYER_Z);
      shipBank = input.x * 0.9 - seg.curve * 0.16;
      if (run.fuel < 0.25 && run.time - lastWarn > 0.55) {
        lastWarn = run.time;
        Sfx.warn();
      }
    }
    ageFx(dt);
    if ((run.mode === "over" || run.mode === "win") && !bestLatch) {
      bestLatch = true;
      saveBest(run.score);
      if (run.mode === "win") Sfx.win();
    }
  }

  function onKeyDown(e) {
    held[e.code] = true;
    Sfx.unlock();
    try { onKeyDownBody(e); }
    finally { syncMusic(); }
  }

  function onKeyDownBody(e) {
    if (e.code === "ArrowLeft" || e.code === "ArrowRight" || e.code === "ArrowUp" || e.code === "ArrowDown" || e.code === "Space") {
      e.preventDefault();
    }
    var confirm = e.code === "Space" || e.code === "Enter" || e.code === "KeyZ" || e.code === "KeyK";
    if (atTitle && confirm) {
      beginGame(0);
      return;
    }
    if (atTitle && /^Digit[0-9]$/.test(e.code)) {
      var n = e.code === "Digit0" ? 10 : +e.code.slice(5);
      beginGame(n - 1);
      return;
    }
    if (!atTitle && run && run.mode === "brief" && confirm) {
      City.engage(run);
      return;
    }
    if (!atTitle && run && (run.mode === "over" || run.mode === "win") && confirm) {
      backToTitle();
      return;
    }
    if (e.code === "KeyF" && !e.repeat && !e.metaKey && !e.ctrlKey && !e.altKey) {
      toggleFullscreen();
    }
    if (e.code === "Escape" && fullscreenTarget()) return;
    if (!atTitle && (e.code === "KeyP" || e.code === "Escape")) {
      if (run && (run.mode === "play" || run.mode === "crash" || paused)) paused = !paused;
      e.preventDefault();
    }
    if (e.code === "KeyM") {
      Sfx.muted = !Sfx.muted;
      Sfx.engine(0, false);
      try { localStorage.setItem("cityraid.mute", Sfx.muted ? "1" : "0"); } catch (err) { /* ignore */ }
    }
  }

  function onKeyUp(e) { held[e.code] = false; }

  function pointerAxisFrom(e) {
    var r = view.getBoundingClientRect();
    var nx = (e.clientX - r.left) / r.width;
    if (nx < 0.36) return -1;
    if (nx > 0.64) return 1;
    return 0;
  }

  var screenEl = view.parentElement;
  var fullBtn = document.getElementById("fullscreen");

  function fullscreenTarget() {
    return document.fullscreenElement || document.webkitFullscreenElement || null;
  }

  function syncFullButton() {
    if (!fullBtn) return;
    var on = fullscreenTarget() === screenEl;
    fullBtn.textContent = on ? "JANELA" : "TELA CHEIA";
    fullBtn.setAttribute("aria-pressed", on ? "true" : "false");
  }

  function toggleFullscreen() {
    if (fullscreenTarget()) {
      if (document.exitFullscreen) document.exitFullscreen();
      else if (document.webkitExitFullscreen) document.webkitExitFullscreen();
      return;
    }
    var req = screenEl.requestFullscreen || screenEl.webkitRequestFullscreen;
    if (!req) return;
    try {
      var pending = req.call(screenEl);
      if (pending && typeof pending.catch === "function") pending.catch(function () {});
    } catch (err) { /* sem gesto ou sem suporte */ }
  }

  if (fullBtn) fullBtn.addEventListener("click", toggleFullscreen);
  document.addEventListener("fullscreenchange", syncFullButton);
  document.addEventListener("webkitfullscreenchange", syncFullButton);

  window.addEventListener("keydown", onKeyDown);
  window.addEventListener("keyup", onKeyUp);
  view.addEventListener("pointerdown", function (e) {
    pointer = true;
    pointerAxis = pointerAxisFrom(e);
    Sfx.unlock();
    if (atTitle) beginGame(0);
    else if (run && run.mode === "brief") City.engage(run);
    else if (run && (run.mode === "over" || run.mode === "win")) backToTitle();
    syncMusic();
  });
  view.addEventListener("pointermove", function (e) {
    if (pointer) pointerAxis = pointerAxisFrom(e);
  });
  window.addEventListener("pointerup", function () { pointer = false; pointerAxis = 0; });
  document.addEventListener("visibilitychange", function () {
    if (document.hidden && run && run.mode === "play") paused = true;
  });

  window.addEventListener("error", function (e) {
    try {
      ctx.fillStyle = "#2a1010";
      ctx.fillRect(0, 0, W, 36);
      ctx.fillStyle = "#fff";
      ctx.font = "10px monospace";
      ctx.fillText(String(e.message || e).slice(0, 48), 4, 16);
    } catch (err) { /* canvas not ready */ }
  });

  checkArt();
  if (storageGet("cityraid.mute") === "1") Sfx.muted = true;
  decor = City.createRun();
  decor.pos = City.SEG * 16;
  var params = new URLSearchParams(location.search);
  if (params.has("demo")) {
    var fase = Math.max(1, Math.min(10, +(params.get("fase") || 1))) - 1;
    beginGame(fase);
    if (!params.has("brief")) {
      City.engage(run);
      run.pos = City.SEG * Math.max(0, +(params.get("z") || 60));
      run.invuln = 0;
      run.playerX = 0.15;
    }
  }
  view.tabIndex = 0;
  view.focus();

  var last = 0;
  var acc = 0;
  function loop(now) {
    if (!last) last = now;
    var dt = Math.min(0.1, (now - last) / 1000);
    last = now;
    acc += dt;
    var steps = 0;
    while (acc >= 1 / 60 && steps < 5) {
      tick(1 / 60);
      acc -= 1 / 60;
      steps += 1;
    }
    syncMusic();
    draw();
    requestAnimationFrame(loop);
  }

  function syncMusic() {
    var id = null;
    var hold = false;
    if (!Sfx.muted) {
      if (atTitle || !run) id = "title";
      else if (run.mode === "over") id = "over";
      else if (run.mode === "win") id = "win";
      else id = "p" + run.phase;
      hold = !atTitle && !!paused;
    }
    if (Sfx.score) Sfx.score(id, hold);
  }
  draw();
  requestAnimationFrame(loop);
})();
