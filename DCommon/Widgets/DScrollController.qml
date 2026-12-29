import QtQuick
import Quickshell.Widgets

// Touch scrolling pipeline shared by DFlickable and DListView.
// Pointer movement stays synchronous in the view; release hands off to the
// C++ spline OverScroller, with drag overscroll damped through StretchEdgeEffect
// and programmatic reveal using SpringValue. All frame updates happen in one
// FrameAnimation callback so the render loop sees at most one position write
// per frame.
QtObject {
    id: root

    property Flickable view: null
    property bool reduceMotion: false
    property real maxFlingVelocity: 6000
    property real minFlingVelocity: 40
    property real edgeMaxStretch: 0.12
    property real edgeResistance: 160

    // 0 idle, 1 drag, 2 fling, 3 edge rebound, 4 reveal spring
    property int _mode: 0
    property string _axis: "y"
    property real _dragStartPos: 0
    property real _dragBaseX: 0
    property real _dragBaseY: 0
    property real _lastRawPos: 0
    property real _lastExcess: 0
    property real _edgeBound: 0
    property real _edgeDim: 0
    property double _lastTickMs: 0

    readonly property bool busy: _mode !== 0
    readonly property bool dragging: _mode === 1
    readonly property bool inertiaActive: _mode === 2 || _mode === 3

    readonly property int _direction: view ? view.flickableDirection : Flickable.VerticalFlick
    readonly property bool allowX: {
        if (!view)
            return false;
        if (_direction === Flickable.HorizontalFlick || _direction === Flickable.HorizontalAndVerticalFlick)
            return true;
        if (_direction === Flickable.AutoFlickDirection || _direction === Flickable.AutoFlickIfNeeded)
            return view.contentWidth > view.width + 0.5;
        return false;
    }
    readonly property bool allowY: {
        if (!view)
            return false;
        if (_direction === Flickable.VerticalFlick || _direction === Flickable.HorizontalAndVerticalFlick)
            return true;
        if (_direction === Flickable.AutoFlickDirection || _direction === Flickable.AutoFlickIfNeeded)
            return view.contentHeight > view.height + 0.5;
        return false;
    }
    readonly property bool scrollable: !!view && ((allowX && view.contentWidth > view.width + 0.5) || (allowY && view.contentHeight > view.height + 0.5))

    signal interrupted()
    signal dragStarted()
    signal dragEnded()

    property TouchResampler resampler: TouchResampler {
        intervalMs: 8
        maxGapMs: 120
    }
    property VelocityTracker tracker: VelocityTracker {
        horizonMs: 80
        maxVelocity: root.maxFlingVelocity
    }
    property OverScroller scroller: OverScroller {
        friction: 0.015
        physicalCoeff: 155000
        overscrollEnabled: true
        overFlingFactor: 0.35
        maxOverfling: 120
        stickiness: 0.55
        stickyRange: 160
        springStiffness: 450
        springDamping: 38.08
    }
    property StretchEdgeEffect edge: StretchEdgeEffect {
        maxStretch: root.edgeMaxStretch
        pullResistance: root.edgeResistance
        springStiffness: 420
        springDamping: 34.8
    }
    property SpringValue revealSpring: SpringValue {
        autoAdvance: false
        stiffness: 500
        damping: 44
        mass: 1
        positionEpsilon: 0.5
        velocityEpsilon: 2
        reduceMotion: root.reduceMotion
    }
    property FrameAnimation ticker: FrameAnimation {
        running: root._mode === 2 || root._mode === 3 || root._mode === 4
        onTriggered: root._tick()
    }

    function _axisPos() {
        if (!view)
            return 0;
        return root._axis === "x" ? view.contentX : view.contentY;
    }

    function _setAxisPos(pos) {
        if (!view)
            return;
        if (root._axis === "x")
            view.contentX = pos;
        else
            view.contentY = pos;
    }

    function _minPos() {
        if (!view)
            return 0;
        return root._axis === "x" ? view.originX : view.originY;
    }

    function _maxPos() {
        if (!view)
            return 0;
        const min = root._minPos();
        if (root._axis === "x")
            return Math.max(min, min + view.contentWidth - view.width);
        return Math.max(min, min + view.contentHeight - view.height);
    }

    function _dimension() {
        if (!view)
            return 1;
        return Math.max(1, root._axis === "x" ? view.width : view.height);
    }

    function _chooseAxis(dx, dy) {
        if (root.allowX && root.allowY)
            return Math.abs(dx) > Math.abs(dy) ? "x" : "y";
        return root.allowX ? "x" : "y";
    }

    function _feed(rawPos, now) {
        const points = root.resampler.addSample(rawPos, 0, now);
        for (let i = 0; i < points.length; ++i) {
            const point = points[i];
            root.tracker.addSample(point.x, 0, point.time);
        }
    }

    function _applyRaw(rawPos, now) {
        root._lastRawPos = rawPos;
        const min = root._minPos();
        const max = root._maxPos();
        const clamped = Math.max(min, Math.min(max, rawPos));
        const excess = rawPos - clamped;
        if (excess !== 0) {
            const delta = excess - root._lastExcess;
            if (delta !== 0)
                root.edge.pullBy(delta);
            root._lastExcess = excess;
            root._edgeBound = rawPos < min ? min : max;
            root._edgeDim = root._dimension();
            root._setAxisPos(clamped + root.edge.stretch * root._edgeDim);
        } else {
            if (root._lastExcess !== 0)
                root.edge.reset();
            root._lastExcess = 0;
            root._setAxisPos(clamped);
        }
        root._feed(rawPos, now);
    }

    function interrupt() {
        if (!view || root._mode === 0)
            return;
        const previous = root._mode;
        if (previous === 4) {
            root.revealSpring.snapTo(root._axisPos());
        } else if (previous === 3) {
            root.edge.reset();
            root._setAxisPos(root._edgeBound);
        } else if (previous === 2) {
            root.scroller.abortAnimation();
            const min = root._minPos();
            const max = root._maxPos();
            const pos = root._axisPos();
            if (pos < min || pos > max)
                root._setAxisPos(Math.max(min, Math.min(max, pos)));
        }
        root._mode = 0;
        root._lastExcess = 0;
        root.edge.reset();
        root.resampler.reset();
        root.tracker.reset();
        root.interrupted();
    }

    function stop() {
        if (root._mode === 1) {
            root._mode = 0;
            root._lastExcess = 0;
            root.edge.reset();
            root.resampler.reset();
            root.tracker.reset();
            root.dragEnded();
            return;
        }
        root.interrupt();
    }

    function beginDrag(pressX, pressY, sceneX, sceneY, now) {
        if (!view)
            return false;
        if (root._mode !== 0)
            root.interrupt();
        const axis = root._chooseAxis(pressX - sceneX, pressY - sceneY);
        if (axis === "x" && !root.allowX)
            return false;
        if (axis === "y" && !root.allowY)
            return false;
        root._axis = axis;
        root._dragStartPos = root._axisPos();
        root._dragBaseX = pressX;
        root._dragBaseY = pressY;
        root._lastRawPos = root._dragStartPos;
        root._lastExcess = 0;
        root.edge.reset();
        root.resampler.reset();
        root.tracker.reset();
        root._mode = 1;
        const initialDelta = axis === "x" ? pressX - sceneX : pressY - sceneY;
        root._applyRaw(root._dragStartPos + initialDelta, now);
        root.dragStarted();
        return true;
    }

    function moveDrag(sceneX, sceneY, now) {
        if (root._mode !== 1)
            return;
        const delta = root._axis === "x" ? root._dragBaseX - sceneX : root._dragBaseY - sceneY;
        root._applyRaw(root._dragStartPos + delta, now);
    }

    function endDrag(now) {
        if (root._mode !== 1)
            return;
        const trailing = root.resampler.flush();
        for (let i = 0; i < trailing.length; ++i) {
            const point = trailing[i];
            root.tracker.addSample(point.x, 0, point.time);
        }
        root.tracker.addSample(root._lastRawPos, 0, now);
        const velocity = root.tracker.velocityX;
        if (root._lastExcess !== 0) {
            root.edge.release(velocity, now);
            if (root.edge.animating) {
                root._lastTickMs = now;
                root._mode = 3;
            } else {
                root.edge.reset();
                root._setAxisPos(root._edgeBound);
                root._mode = 0;
            }
        } else {
            const min = root._minPos();
            const max = root._maxPos();
            const pos = root._axisPos();
            if (!root.reduceMotion && Math.abs(velocity) >= root.minFlingVelocity && max > min + 0.5) {
                if (root._axis === "x")
                    root.scroller.fling(pos, 0, velocity, 0, min, max, 0, 0, now);
                else
                    root.scroller.fling(0, pos, 0, velocity, 0, 0, min, max, now);
                if (root.scroller.finished)
                    root._mode = 0;
                else {
                    root._lastTickMs = now;
                    root._mode = 2;
                }
            } else {
                root._mode = 0;
            }
        }
        root.resampler.reset();
        root.tracker.reset();
        root._lastExcess = 0;
        root.dragEnded();
    }

    function scrollToAxis(axis, pos, animated) {
        if (!view)
            return;
        if (root._mode === 1)
            return;
        if (root._mode !== 0)
            root.interrupt();
        root._axis = axis;
        const min = root._minPos();
        const max = root._maxPos();
        const target = Math.max(min, Math.min(max, pos));
        if (!animated || root.reduceMotion || Math.abs(target - root._axisPos()) <= 0.5) {
            root._setAxisPos(target);
            return;
        }
        root.revealSpring.snapTo(root._axisPos());
        root.revealSpring.retargetWithVelocity(target, 0);
        if (!root.revealSpring.running) {
            root._setAxisPos(target);
            return;
        }
        root._lastTickMs = Date.now();
        root._mode = 4;
    }

    function scrollToY(pos, animated) {
        if (root.allowY)
            root.scrollToAxis("y", pos, animated);
    }

    function scrollToX(pos, animated) {
        if (root.allowX)
            root.scrollToAxis("x", pos, animated);
    }

    function _tick() {
        if (!view)
            return;
        const now = Date.now();
        if (root._mode === 2) {
            const alive = root.scroller.update(now);
            root._setAxisPos(root._axis === "x" ? root.scroller.x : root.scroller.y);
            if (!alive || root.scroller.finished) {
                root._setAxisPos(root._axis === "x" ? root.scroller.x : root.scroller.y);
                root._mode = 0;
            }
            return;
        }
        if (root._mode === 3) {
            const alive = root.edge.advance(now);
            if (root._axis === "x")
                view.contentX = root._edgeBound + root.edge.stretch * root._edgeDim;
            else
                view.contentY = root._edgeBound + root.edge.stretch * root._edgeDim;
            if (!alive) {
                root._setAxisPos(root._edgeBound);
                root._lastExcess = 0;
                root._mode = 0;
            }
            return;
        }
        if (root._mode === 4) {
            const dt = Math.max(1, Math.min(50, now - root._lastTickMs));
            root._lastTickMs = now;
            root.revealSpring.advanceMs(dt);
            const min = root._minPos();
            const max = root._maxPos();
            root._setAxisPos(Math.max(min, Math.min(max, root.revealSpring.value)));
            if (!root.revealSpring.running) {
                root._setAxisPos(Math.max(min, Math.min(max, root.revealSpring.target)));
                root._mode = 0;
            }
        }
    }
}
