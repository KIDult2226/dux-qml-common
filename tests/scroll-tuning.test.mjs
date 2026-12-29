import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const read = relative => readFileSync(new URL("../" + relative, import.meta.url), "utf8");

test("flick flings reach touch velocity without exceeding the wheel budget", () => {
    const constants = read("DCommon/Widgets/ScrollConstants.js");
    const match = constants.match(/const\s+maximumFlickVelocity\s*=\s*(\d+)\s*;/);
    assert.ok(match, "maximumFlickVelocity must be declared");
    const value = Number(match[1]);
    assert.ok(value >= 6000 && value <= 8000, "maximumFlickVelocity is " + value);
});

test("all shared scroll containers drag synchronously with the pointer", () => {
    for (const file of [
        "DCommon/Widgets/DFlickable.qml",
        "DCommon/Widgets/DListView.qml",
        "DCommon/Widgets/DGridView.qml",
        "DCommon/Widgets/DHorizontalList.qml"
    ]) {
        assert.match(read(file), /^\s*synchronousDrag:\s*true\s*$/m, file);
    }
});

test("SpringMotion retargets with a carried velocity", () => {
    const source = read("DCommon/Common/SpringMotion.qml");
    assert.match(source, /function retargetWithVelocity\(v, initialVelocity\)/);
    assert.match(source, /velocity = initialVelocity;/);
    assert.match(source, /function retarget\(v\)\s*\{\s*retargetWithVelocity\(v, velocity\);/);
});

test("bottom sheet settles its drag offset through the spring", () => {
    const source = read("DCommon/Widgets/DBottomSheet.qml");
    assert.match(source, /SpringMotion\s*\{\s*id:\s*motion/);
    assert.match(source, /motion\.retargetWithVelocity\(0, velocity\)/);
    assert.doesNotMatch(source, /Behavior\s+on\s+dragOffset/);
});
