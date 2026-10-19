"use strict";

var test = require("node:test");
var assert = require("node:assert/strict");
var City = require("../js/logic.js");
var Font = require("../js/font.js");

function walk(value, out) {
  if (typeof value === "string") {
    var up = value.toUpperCase();
    var i;
    for (i = 0; i < up.length; i++) out.add(up.charAt(i));
  } else if (Array.isArray(value)) {
    value.forEach(function (v) { walk(v, out); });
  } else if (value && typeof value === "object") {
    Object.keys(value).forEach(function (k) { walk(value[k], out); });
  }
}

test("every drawn character has a glyph", function () {
  var chars = new Set();
  walk(City.UI, chars);
  City.STAGES.forEach(function (s) {
    walk(s.name, chars);
    walk(s.sub, chars);
    walk(s.tip, chars);
  });
  walk("0123456789+:PARE", chars);
  chars.forEach(function (ch) {
    assert.equal(Font.has(ch), true, "missing glyph " + ch);
  });
});

test("ten stages build inside the avenue", function () {
  assert.equal(City.STAGES.length, 10);
  City.STAGES.forEach(function (stage) {
    var world = City.buildPhase(stage);
    assert.equal(world.segments.length, stage.segments, stage.name);
    assert.equal(world.gates.length, stage.gates, stage.name);
    var fuels = 0;
    var rubbles = 0;
    world.sprites.forEach(function (s) {
      var seg = world.segments[Math.floor(s.z / City.SEG)];
      assert.ok(s.z > 20 * City.SEG, stage.name + " " + s.kind);
      if (s.kind === "rubble") {
        rubbles += 1;
        var left = (s.x - s.hw) + seg.width;
        var right = seg.width - (s.x + s.hw);
        assert.ok(Math.max(left, right) >= 0.3, stage.name + " rubble gap");
      } else {
        assert.ok(Math.abs(s.x) + s.hw <= seg.width + 0.02, stage.name + " " + s.kind);
      }
      if (s.fuel) fuels += 1;
      world.gates.forEach(function (gi) {
        assert.ok(Math.abs(Math.floor(s.z / City.SEG) - gi) >= 7, stage.name);
      });
    });
    assert.ok(fuels >= stage.enemies.fuel, stage.name + " fuel " + fuels);
    assert.ok(rubbles >= stage.enemies.rubble - 1, stage.name + " rubble " + rubbles);
    world.segments.forEach(function (seg) {
      assert.ok(isFinite(seg.width) && seg.width > 0.5, stage.name);
      assert.ok(isFinite(seg.y) && isFinite(seg.curve), stage.name);
    });
    var again = City.buildPhase(stage);
    assert.deepEqual(
      world.sprites.map(function (s) { return [s.kind, s.z, Math.round(s.x * 1000)]; }),
      again.sprites.map(function (s) { return [s.kind, s.z, Math.round(s.x * 1000)]; })
    );
  });
});

test("projection keeps the pinned frame", function () {
  var p = City.project(0, 0, 5000, 0, 1000, 0, 320, 240, 2000);
  assert.equal(p.x, 160);
  var right = City.project(0, 0, 5000, 2000, 1000, 0, 320, 240, 2000);
  assert.ok(right.x < p.x, "camera to the right shifts the road left");
});

test("view shifts the avenue left when the jet moves right", function () {
  var run = City.createRun();
  run.playerX = 0;
  var a = City.view(run, 320, 240);
  assert.ok(a.items.length > 25, "items " + a.items.length);
  run.playerX = 0.8;
  var b = City.view(run, 320, 240);
  var sample = a.items[Math.floor(a.items.length / 2)];
  var other = b.items.filter(function (it) { return it.i === sample.i; })[0];
  assert.ok(other, "matching segment");
  assert.ok(other.p1.x < sample.p1.x);
});

test("steer right increases playerX on the opening straight", function () {
  var run = City.createRun();
  City.engage(run);
  var i;
  for (i = 0; i < 30; i++) City.step(run, { x: 1, accel: 0, fire: false }, 1 / 60);
  assert.equal(run.mode, "play");
  assert.ok(run.playerX > 0.4, "playerX " + run.playerX);
});

test("leaving the avenue crashes and spends a life", function () {
  var run = City.createRun();
  City.engage(run);
  run.invuln = 0;
  run.playerX = 3;
  City.step(run, { x: 0, accel: 0, fire: false }, 1 / 60);
  assert.equal(run.mode, "crash");
  assert.equal(run.lives, 2);
  assert.equal(run.why, "wall");
});

test("fuel burns, a tanker refills, and shots open a barricade", function () {
  var run = City.createRun();
  City.engage(run);
  var i;
  for (i = 0; i < 90; i++) City.step(run, { x: 0, accel: 0, fire: false }, 1 / 60);
  assert.ok(run.fuel < 0.98, "fuel " + run.fuel);
  var tanker = null;
  for (i = 0; i < run.world.sprites.length; i++) {
    if (run.world.sprites[i].fuel) { tanker = run.world.sprites[i]; break; }
  }
  assert.ok(tanker);
  run.fuel = 0.2;
  run.playerX = tanker.x;
  run.pos = tanker.z - City.PLAYER_Z;
  run.invuln = 1;
  var before = run.fuel;
  for (i = 0; i < 8; i++) City.step(run, { x: 0, accel: 0, fire: false }, 1 / 60);
  assert.ok(run.fuel > before + 0.3, "refilled " + run.fuel);

  var gateRun = City.createRun(4);
  City.engage(gateRun);
  var gi = gateRun.world.gates[gateRun.world.gates.length - 1];
  var gate = gateRun.world.segments[gi];
  var hp0 = gate.gateHp;
  gateRun.world.sprites.forEach(function (s) { s.alive = false; });
  gateRun.pos = gate.z - City.PLAYER_Z - 2500;
  gateRun.playerX = 0;
  gateRun.invuln = 3;
  for (i = 0; i < 200; i++) City.step(gateRun, { x: 0, accel: 0, fire: true }, 1 / 60);
  assert.ok(gate.gateHp < hp0, "hp " + gate.gateHp + " from " + hp0);
});

test("a cleared barricade ends the phase", function () {
  var run = City.createRun();
  City.engage(run);
  var gi;
  for (gi = 0; gi < run.world.gates.length; gi++) run.world.segments[run.world.gates[gi]].gateHp = 0;
  run.world.sprites.forEach(function (s) { s.alive = false; });
  var lastZ = run.world.segments[run.world.lastGate].z;
  run.pos = lastZ + City.SEG * 10 - City.PLAYER_Z;
  run.playerX = 0;
  run.invuln = 2;
  City.step(run, { x: 0, accel: 0, fire: false }, 1 / 60);
  assert.equal(run.mode, "clear");
  assert.ok(run.score >= 1000);
});

function botInput(state) {
  var nose = state.pos + City.PLAYER_Z;
  var seg = City.segmentAt(state, nose);
  var margin = 0.14;
  var W = Math.max(0.2, seg.width - margin);
  var ahead = state.world.sprites.filter(function (s) {
    return s.alive && !s.fuel && s.z > nose - 80 && s.z < nose + 1200;
  });
  var bestAim = 0;
  var bestCost = 1e9;
  var samples = 9;
  var i, aim, cost, k, s, dist, need, urgency;
  for (i = 0; i < samples; i++) {
    aim = -W + (2 * W) * (i / (samples - 1));
    cost = Math.abs(aim) * 0.08 + Math.abs(aim - state.playerX) * 0.12;
    for (k = 0; k < ahead.length; k++) {
      s = ahead[k];
      dist = Math.abs(aim - s.x);
      need = City.PLAYER_HALF + s.hw + 0.06;
      if (dist < need) {
        urgency = 1 - Math.min(1, Math.max(0, s.z - nose) / 1200);
        cost += (need - dist + 0.25) * (3 + urgency * 10);
      }
    }
    if (cost < bestCost) {
      bestCost = cost;
      bestAim = aim;
    }
  }
  if (state.fuel < 0.48) {
    var fuels = state.world.sprites.filter(function (f) {
      return f.alive && f.fuel && f.z > nose && f.z < nose + 2400;
    });
    fuels.sort(function (a, b) { return a.z - b.z; });
    var nearestThreat = 1e9;
    for (k = 0; k < ahead.length; k++) nearestThreat = Math.min(nearestThreat, ahead[k].z);
    if (fuels[0] && fuels[0].z < nearestThreat) bestAim = Math.max(-W, Math.min(W, fuels[0].x));
  }
  var x = 0;
  if (bestAim > state.playerX + 0.035) x = 1;
  else if (bestAim < state.playerX - 0.035) x = -1;
  return { x: x, accel: 0, fire: true };
}

test("an autopilot clears all ten districts", { timeout: 180000 }, function () {
  var run = City.createRun();
  City.engage(run);
  var guard = 0;
  var seen = {};
  var idle = 0;
  var lastPos = 0;
  while (run.mode !== "win" && run.mode !== "over" && guard < 180000) {
    guard += 1;
    if (run.mode === "brief") City.engage(run);
    if (run.mode === "play") City.step(run, botInput(run), 1 / 60);
    else City.step(run, { x: 0, accel: 0, fire: false }, 1 / 60);
    if (!seen[run.phase] && run.mode === "play") {
      seen[run.phase] = true;
      console.log("phase", run.phase + 1, "score", run.score, "lives", run.lives, "t", run.time.toFixed(1));
    }
    if (run.mode === "play") {
      if (Math.abs(run.pos - lastPos) < 1) idle += 1;
      else idle = 0;
      lastPos = run.pos;
      if (idle > 300) break;
    }
  }
  assert.equal(
    run.mode,
    "win",
    "mode=" + run.mode +
      " phase=" + (run.phase + 1) +
      " pos=" + Math.round(run.pos) +
      " fuel=" + run.fuel.toFixed(2) +
      " lives=" + run.lives +
      " why=" + run.why +
      " steps=" + guard
  );
  assert.ok(run.score > 10000);
});
