import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const read = relative => readFileSync(new URL("../" + relative, import.meta.url), "utf8");

test("scroll controller wires all five C++ physics primitives", () => {
    const source = read("DCommon/Widgets/DScrollController.qml");
    assert.match(source, /import Quickshell\.Widgets/);
    for (const type of ["TouchResampler", "VelocityTracker", "OverScroller", "StretchEdgeEffect", "SpringValue"])
        assert.match(source, new RegExp("property\\s+" + type + "\\s+\\w+:"), type);
    assert.match(source, /FrameAnimation\s*\{[\s\S]*running:\s*root\._mode === 2 \|\| root\._mode === 4/);
    assert.match(source, /function beginTrack\(/);
    assert.match(source, /function endTrack\(/);
    assert.match(source, /function interrupt\(/);
    assert.match(source, /scroller\.fling\(/);
    assert.match(source, /edge\.pullBy\(/);
    assert.match(source, /revealSpring\.retargetWithVelocity\(/);
    assert.doesNotMatch(source, /trackerY\.velocityY/);
});

test("DFlickable and DListView feed and replace Flickable inertia", () => {
    for (const file of ["DCommon/Widgets/DFlickable.qml", "DCommon/Widgets/DListView.qml"]) {
        const source = read(file);
        assert.match(source, /synchronousDrag:\s*true/, file);
        assert.match(source, /DScrollController\s*\{\s*id:\s*scrollController/, file);
        assert.doesNotMatch(source, /DragHandler\s*\{/, file);
        assert.match(source, /onDraggingChanged:[\s\S]*scrollController\.beginTrack\(/, file);
        assert.match(source, /scrollController\.endTrack\(/, file);
        assert.match(source, /onContentYChanged:[\s\S]*scrollController\.track\(/, file);
        assert.match(source, /onFlickStarted:[\s\S]*cancelFlick\(\)/, file);
        assert.match(source, /TapHandler\s*\{[\s\S]*scrollController\.interruptible/, file);
        assert.match(source, /scrollController\.stop\(\)/, file);
        assert.doesNotMatch(source, /if \((listView|flickable)\.flicking\)/, file);
    }
});

test("scroll controller is referenced by id, never as an item property", () => {
    for (const file of ["DCommon/Widgets/DFlickable.qml", "DCommon/Widgets/DListView.qml"]) {
        const source = read(file);
        assert.doesNotMatch(source, /(?:listView|flickable)\.scrollController/, file);
        assert.match(source, /Connections\s*\{\s*target:\s*scrollController/, file);
    }
    assert.match(read("DCommon/Widgets/DListView.qml"), /onMovementEnded:\s*\{\s*if \(scrollController\.busy\)/);
});
