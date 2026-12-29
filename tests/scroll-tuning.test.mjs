import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const read = relative => readFileSync(new URL("../" + relative, import.meta.url), "utf8");

test("flick velocity stays paired with flick deceleration", () => {
    const constants = read("DCommon/Widgets/ScrollConstants.js");
    const velocity = constants.match(/const\s+maximumFlickVelocity\s*=\s*(\d+)\s*;/);
    const deceleration = constants.match(/const\s+flickDeceleration\s*=\s*(\d+)\s*;/);
    assert.ok(velocity && deceleration, "flick constants must be declared");
    assert.equal(Number(velocity[1]), 2000);
    assert.equal(Number(deceleration[1]), 1500);
});

test("synchronous drag is limited to the accelerated pointer views", () => {
    for (const file of ["DCommon/Widgets/DFlickable.qml", "DCommon/Widgets/DListView.qml"])
        assert.match(read(file), /^\s*synchronousDrag:\s*true\s*$/m, file);
    for (const file of ["DCommon/Widgets/DGridView.qml", "DCommon/Widgets/DHorizontalList.qml"])
        assert.doesNotMatch(read(file), /^\s*synchronousDrag\s*:/m, file);
});

test("plain retarget keeps its original side-effect-free contract", () => {
    const source = read("DCommon/Common/SpringMotion.qml");
    assert.match(source, /function retarget\(v\)\s*\{\s*if \(!enabled \|\| effectiveReducedMotion\)/s);
    assert.doesNotMatch(source, /function retarget\(v\)\s*\{\s*retargetWithVelocity\(/s);
    assert.match(source, /function retargetWithVelocity\(v, initialVelocity\)/);
    assert.match(source, /velocity = initialVelocity;/);
});

test("bottom sheet settles its drag offset through the spring", () => {
    const source = read("DCommon/Widgets/DBottomSheet.qml");
    assert.match(source, /data:\s*\[\s*SpringMotion\s*\{\s*id:\s*motion/);
    assert.match(source, /motion\.retargetWithVelocity\(0, velocity\)/);
    assert.doesNotMatch(source, /Behavior\s+on\s+dragOffset/);
});
