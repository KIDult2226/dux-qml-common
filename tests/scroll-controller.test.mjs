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
        assert.match(source, /DScrollStopArea\s*\{[\s\S]*scrollController:\s*scrollController/, file);
        assert.match(source, /scrollController\.stop\(\)/, file);
        assert.doesNotMatch(source, /if \((listView|flickable)\.flicking\)/, file);
    }
});

test("DGridView, DHorizontalList, and FileItemSurface guard against scroll-stop clicks", () => {
    for (const file of ["DCommon/Widgets/DGridView.qml", "DCommon/Widgets/DHorizontalList.qml"]) {
        const source = read(file);
        assert.match(source, /DScrollStopArea\s*\{[\s\S]*flicking/, file);
        assert.match(source, /cancelFlick\(\)/, file);
    }
    const item = read("DCommon/FileBrowser/FileItemSurface.qml");
    assert.match(item, /onTapped:[\s\S]*surface\.view\?\.dragging \|\| surface\.view\?\.flicking \|\| surface\.view\?\.isMomentumActive/);
    assert.match(item, /onLongPressed:[\s\S]*surface\.view\?\.dragging \|\| surface\.view\?\.flicking \|\| surface\.view\?\.isMomentumActive/);
    assert.match(read("DCommon/Widgets/DScrollStopArea.qml"), /preventStealing:\s*false/);
    const settingsRow = read("DCommon/Settings/SettingsRow.qml");
    assert.match(settingsRow, /onReleased:\s*ripple\.release\(\)/);
    assert.match(settingsRow, /onCanceled:\s*ripple\.stop\(\)/);
});

test("scroll controller is referenced by id, never as an item property", () => {
    for (const file of ["DCommon/Widgets/DFlickable.qml", "DCommon/Widgets/DListView.qml"]) {
        const source = read(file);
        assert.doesNotMatch(source, /(?:listView|flickable)\.scrollController/, file);
        assert.match(source, /Connections\s*\{\s*target:\s*scrollController/, file);
    }
    assert.match(read("DCommon/Widgets/DListView.qml"), /onMovementEnded:\s*\{\s*if \(scrollController\.busy\)/);
});

test("DFlickable and DListView support drag-past-edge stretch", () => {
    const controller = read("DCommon/Widgets/DScrollController.qml");
    assert.match(controller, /property StretchEdgeEffect dragEdgeX:/);
    assert.match(controller, /property StretchEdgeEffect dragEdgeY:/);
    assert.match(controller, /property real visualOffsetX/);
    assert.match(controller, /property real visualOffsetY/);
    assert.match(controller, /function _syncDragOverscroll\(/);
    assert.match(controller, /function _advanceDragRebound\(/);
    assert.match(controller, /dragEdgeX\.release\(/);
    assert.match(controller, /dragEdgeY\.release\(/);
    assert.match(controller, /root\._mode = 3/);
    assert.match(controller, /root\._mode === 3/);
    for (const file of ["DCommon/Widgets/DFlickable.qml", "DCommon/Widgets/DListView.qml"]) {
        const source = read(file);
        assert.match(source, /boundsBehavior:\s*Flickable\.DragOverBounds/, file);
        assert.doesNotMatch(source, /boundsBehavior:\s*Flickable\.StopAtBounds/, file);
        assert.match(source, /property Translate _overscrollTranslate: Translate/, file);
        assert.match(source, /Component\.onCompleted:\s*contentItem\.transform = \[_overscrollTranslate\]/, file);
        assert.match(source, /onFlickStarted:[\s\S]*!scrollController\.inertiaActive && !scrollController\.reboundActive/, file);
    }
    assert.match(read("DCommon/Widgets/DListView.qml"), /savedY = Math\.max\(originY, Math\.min\(maximumContentY, contentY\)\)/);
});
