import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const read = relative => readFileSync(new URL("../" + relative, import.meta.url), "utf8");

test("scroll controller wires all five C++ physics primitives", () => {
    const source = read("DCommon/Widgets/DScrollController.qml");
    assert.match(source, /import Quickshell\.Widgets/);
    for (const type of ["TouchResampler", "VelocityTracker", "OverScroller", "StretchEdgeEffect", "SpringValue"])
        assert.match(source, new RegExp("property\\s+" + type + "\\s+\\w+:"), type);
    assert.match(source, /FrameAnimation\s*\{[\s\S]*running:\s*root\._mode === 2 \|\| root\._mode === 3 \|\| root\._mode === 4/);
    assert.match(source, /function beginDrag\(/);
    assert.match(source, /function endDrag\(/);
    assert.match(source, /function interrupt\(/);
    assert.match(source, /scroller\.fling\(/);
    assert.match(source, /edge\.release\(/);
    assert.match(source, /revealSpring\.retargetWithVelocity\(/);
});

test("DFlickable and DListView use the synchronous pointer pipeline", () => {
    for (const file of ["DCommon/Widgets/DFlickable.qml", "DCommon/Widgets/DListView.qml"]) {
        const source = read(file);
        assert.match(source, /DScrollController\s*\{\s*id:\s*scrollController/, file);
        assert.match(source, /DragHandler\s*\{\s*id:\s*pointerDrag/, file);
        assert.match(source, /scrollController\.beginDrag\(/, file);
        assert.match(source, /scrollController\.moveDrag\(/, file);
        assert.match(source, /scrollController\.endDrag\(/, file);
        assert.match(source, /transition === PointerDevice\.GrabPassive/, file);
        assert.match(source, /scrollController\.stop\(\)/, file);
        assert.doesNotMatch(source, /if \((listView|flickable)\.flicking\)/, file);
    }
});
