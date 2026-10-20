"use strict";

var test = require("node:test");
var assert = require("node:assert/strict");
var music = require("../js/music.js");

var IDS = ["title", "p0", "p1", "p2", "p3", "p4", "p5", "p6", "p7", "p8", "p9", "win", "over"];

test("title, ten phases, win and game over each have a cue", function () {
  assert.deepEqual(Object.keys(music.cues), IDS);
  IDS.forEach(function (id) {
    var cue = music.cues[id];
    assert.equal(cue.steps % 16, 0, id);
    assert.ok(cue.bpm >= 80 && cue.bpm <= 190, id);
    assert.equal(cue.lead.length, cue.steps, id);
    assert.equal(cue.harm.length, cue.steps, id);
    assert.equal(cue.bass.length, cue.steps, id);
    assert.equal(cue.drums.length, cue.steps, id);
    assert.ok(cue.lead.some(function (bin) { return bin.length > 0; }), id);
    assert.ok(cue.bass.some(function (bin) { return bin.length > 0; }), id);
    assert.ok(cue.drums.some(function (bin) { return bin.length > 0; }), id);
  });
  assert.ok(music.cues.title.steps > music.cues.p0.steps);
});
