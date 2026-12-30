import QtQuick
import Quickshell.Widgets

// Touch scrolling acceleration for DFlickable and DListView.
// The built-in Flickable keeps synchronous drag (with DragOverBounds so drag
// past an edge is available as raw input). Drag samples feed the C++ resampler
// and tracker; release cancels Qt's inertia in favor of the AOSP-spline
// OverScroller. Drag overscroll is damped with StretchEdgeEffect and applied as
// a contentItem transform, then released back to the edge with the same spring.
// Fling overscroll uses the OverScroller spring with StretchEdgeEffect damping.
// Programmatic reveal uses SpringValue.
QtObject {
    id: root

    property Flickable view: null
    property bool reduceMotion: false
    property real maxFlingVelocity: 6000
    property real minFlingVelocity: 40
    property real edgeMaxStretch: 0.20
    property real edgeResistance: 160

    // 0 idle, 2 fling, 3 drag-edge rebound, 4 reveal spring
    property int _mode: 0
    property bool _tracking: false
    property string _axis: "y"
    property string _edgeAxis: "y"
    property real _lastExcessX: 0
    property real _lastExcessY: 0
    property real _dragExcessX: 0
    property real _dragExcessY: 0
    property bool _reboundActive: false
    property real visualOffsetX: 0
    property real visualOffsetY: 0
    property double _lastTickMs: 0

    readonly property bool busy: _tracking || _mode !== 0 || _reboundActive
    readonly property bool dragging: _tracking
    readonly property bool inertiaActive: _mode === 2
    readonly property bool reboundActive: _reboundActive
    readonly property bool interruptible: _mode === 2 || _mode === 3 || _mode === 4 || _reboundActive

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
    signal flingStarted()
    signal flingFinished()

    property TouchResampler resamplerX: TouchResampler {
        intervalMs: 8
        maxGapMs: 120
    }
    property TouchResampler resamplerY: TouchResampler {
        intervalMs: 8
        maxGapMs: 120
    }
    property VelocityTracker trackerX: VelocityTracker {
        horizonMs: 80
        maxVelocity: root.maxFlingVelocity
    }
    property VelocityTracker trackerY: VelocityTracker {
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
    property StretchEdgeEffect dragEdgeX: StretchEdgeEffect {
        maxStretch: root.edgeMaxStretch
        pullResistance: root.edgeResistance
        springStiffness: 420
        springDamping: 34.8
    }
    property StretchEdgeEffect dragEdgeY: StretchEdgeEffect {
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
        running: root._mode === 2 || root._mode === 3 || root._mode === 4 || root._reboundActive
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

    function _minX() {
        return view ? view.originX : 0;
    }

    function _maxX() {
        if (!view)
            return 0;
        const min = root._minX();
        return Math.max(min, min + view.contentWidth - view.width);
    }

    function _minY() {
        return view ? view.originY : 0;
    }

    function _maxY() {
        if (!view)
            return 0;
        const min = root._minY();
        return Math.max(min, min + view.contentHeight - view.height);
    }

    function _excessOf(value, minimum, maximum) {
        if (value < minimum)
            return value - minimum;
        if (value > maximum)
            return value - maximum;
        return 0;
    }

    function _feed(xPos, yPos, now) {
        const xPoints = root.resamplerX.addSample(xPos, 0, now);
        for (let i = 0; i < xPoints.length; ++i) {
            const point = xPoints[i];
            root.trackerX.addSample(point.x, 0, point.time);
        }
        const yPoints = root.resamplerY.addSample(yPos, 0, now);
        for (let i = 0; i < yPoints.length; ++i) {
            const point = yPoints[i];
            root.trackerY.addSample(point.x, 0, point.time);
        }
    }

    function _resetSampling() {
        root.resamplerX.reset();
        root.resamplerY.reset();
        root.trackerX.reset();
        root.trackerY.reset();
    }

    function _resetEdge() {
        root.edge.reset();
        root._lastExcessX = 0;
        root._lastExcessY = 0;
    }

    function _resetDragEdges() {
        root.dragEdgeX.reset();
        root.dragEdgeY.reset();
        root._dragExcessX = 0;
        root._dragExcessY = 0;
        root._reboundActive = false;
        root.visualOffsetX = 0;
        root.visualOffsetY = 0;
    }

    function _syncDragOverscroll() {
        if (!view)
            return;
        const minX = root._minX();
        const maxX = root._maxX();
        const minY = root._minY();
        const maxY = root._maxY();
        if (!root.scrollable) {
            if (view.contentX < minX || view.contentX > maxX)
                view.contentX = Math.max(minX, Math.min(maxX, view.contentX));
            if (view.contentY < minY || view.contentY > maxY)
                view.contentY = Math.max(minY, Math.min(maxY, view.contentY));
            if (root._dragExcessX !== 0 || root._dragExcessY !== 0 || root.visualOffsetX !== 0 || root.visualOffsetY !== 0)
                root._resetDragEdges();
            return;
        }
        if (!root.allowX && (view.contentX < minX || view.contentX > maxX))
            view.contentX = Math.max(minX, Math.min(maxX, view.contentX));
        if (!root.allowY && (view.contentY < minY || view.contentY > maxY))
            view.contentY = Math.max(minY, Math.min(maxY, view.contentY));

        const excessX = root.allowX ? root._excessOf(view.contentX, minX, maxX) : 0;
        const excessY = root.allowY ? root._excessOf(view.contentY, minY, maxY) : 0;

        if (excessX === 0) {
            if (root._dragExcessX !== 0 || root.dragEdgeX.pullDistance !== 0)
                root.dragEdgeX.reset();
        } else {
            const deltaX = excessX - root._dragExcessX;
            if (deltaX !== 0)
                root.dragEdgeX.pullBy(deltaX);
        }
        root._dragExcessX = excessX;

        if (excessY === 0) {
            if (root._dragExcessY !== 0 || root.dragEdgeY.pullDistance !== 0)
                root.dragEdgeY.reset();
        } else {
            const deltaY = excessY - root._dragExcessY;
            if (deltaY !== 0)
                root.dragEdgeY.pullBy(deltaY);
        }
        root._dragExcessY = excessY;

        const dimX = Math.max(1, view.width);
        const dimY = Math.max(1, view.height);
        root.visualOffsetX = excessX === 0 ? 0 : excessX - root.dragEdgeX.stretch * dimX;
        root.visualOffsetY = excessY === 0 ? 0 : excessY - root.dragEdgeY.stretch * dimY;
    }

    function beginTrack(now) {
        if (!view)
            return;
        if (root._mode !== 0 || root._reboundActive)
            root.interrupt();
        root._tracking = true;
        root._resetSampling();
        root._resetEdge();
        root._resetDragEdges();
        root._syncDragOverscroll();
        root._feed(view.contentX, view.contentY, now);
        root.dragStarted();
    }

    function track(now) {
        if (!root._tracking || !view)
            return;
        root._syncDragOverscroll();
        root._feed(view.contentX, view.contentY, now);
    }

    function _flushTrack(now) {
        const xTrailing = root.resamplerX.flush();
        for (let i = 0; i < xTrailing.length; ++i) {
            const point = xTrailing[i];
            root.trackerX.addSample(point.x, 0, point.time);
        }
        const yTrailing = root.resamplerY.flush();
        for (let i = 0; i < yTrailing.length; ++i) {
            const point = yTrailing[i];
            root.trackerY.addSample(point.x, 0, point.time);
        }
        root.trackerX.addSample(view.contentX, 0, now);
        root.trackerY.addSample(view.contentY, 0, now);
    }

    function endTrack(now) {
        if (!root._tracking || !view)
            return;
        root._tracking = false;
        root._flushTrack(now);
        let velocityX = root.allowX ? root.trackerX.velocityX : 0;
        let velocityY = root.allowY ? root.trackerY.velocityX : 0;
        root._resetSampling();
        root._resetEdge();
        root._syncDragOverscroll();

        const minX = root._minX();
        const maxX = root._maxX();
        const minY = root._minY();
        const maxY = root._maxY();
        const hadExcessX = root.allowX ? root._excessOf(view.contentX, minX, maxX) : 0;
        const hadExcessY = root.allowY ? root._excessOf(view.contentY, minY, maxY) : 0;
        const hasOverscroll = hadExcessX !== 0 || hadExcessY !== 0;

        if (!hasOverscroll) {
            root._resetDragEdges();
            root._startFling(velocityX, velocityY, now);
            root.dragEnded();
            return;
        }

        const dimX = Math.max(1, view.width);
        const dimY = Math.max(1, view.height);
        const mappedX = root.dragEdgeX.stretch * dimX;
        const mappedY = root.dragEdgeY.stretch * dimY;
        if (view.contentX < minX || view.contentX > maxX)
            view.contentX = Math.max(minX, Math.min(maxX, view.contentX));
        if (view.contentY < minY || view.contentY > maxY)
            view.contentY = Math.max(minY, Math.min(maxY, view.contentY));
        root.visualOffsetX = hadExcessX !== 0 ? -mappedX : 0;
        root.visualOffsetY = hadExcessY !== 0 ? -mappedY : 0;
        root._dragExcessX = 0;
        root._dragExcessY = 0;

        if (root.reduceMotion) {
            root._resetDragEdges();
            root._startFling(0, 0, now);
            root.dragEnded();
            return;
        }

        let rebound = false;
        if (hadExcessX !== 0) {
            root.dragEdgeX.release(velocityX, now);
            if (root.dragEdgeX.animating)
                rebound = true;
            if (velocityX * hadExcessX >= 0)
                velocityX = 0;
        }
        if (hadExcessY !== 0) {
            root.dragEdgeY.release(velocityY, now);
            if (root.dragEdgeY.animating)
                rebound = true;
            if (velocityY * hadExcessY >= 0)
                velocityY = 0;
        }
        root._reboundActive = rebound;
        if (!rebound)
            root._resetDragEdges();
        root._startFling(velocityX, velocityY, now);
        if (rebound && root._mode === 0)
            root._mode = 3;
        root.dragEnded();
    }

    function adoptFlick(velocityX, velocityY, now) {
        if (root._mode !== 0 || root._tracking || root._reboundActive)
            return;
        root._startFling(root.allowX ? velocityX : 0, root.allowY ? velocityY : 0, now);
    }

    function _startFling(velocityX, velocityY, now) {
        if (!view || root.reduceMotion) {
            root._mode = 0;
            return;
        }
        const minX = root._minX();
        const maxX = root._maxX();
        const minY = root._minY();
        const maxY = root._maxY();
        const canX = root.allowX && maxX > minX + 0.5 && Math.abs(velocityX) >= root.minFlingVelocity;
        const canY = root.allowY && maxY > minY + 0.5 && Math.abs(velocityY) >= root.minFlingVelocity;
        if (!canX && !canY) {
            root._mode = 0;
            return;
        }
        if (!canX)
            velocityX = 0;
        if (!canY)
            velocityY = 0;
        root.scroller.fling(view.contentX, view.contentY, velocityX, velocityY,
                            minX, maxX, minY, maxY, now);
        if (root.scroller.finished) {
            root._mode = 0;
            return;
        }
        root._lastTickMs = now;
        root._mode = 2;
        root.flingStarted();
    }

    function _advanceDragRebound(now) {
        if (!root._reboundActive || !view)
            return;
        const aliveX = root.dragEdgeX.advance(now);
        const aliveY = root.dragEdgeY.advance(now);
        root.visualOffsetX = -root.dragEdgeX.stretch * Math.max(1, view.width);
        root.visualOffsetY = -root.dragEdgeY.stretch * Math.max(1, view.height);
        if (!aliveX && !aliveY) {
            root._reboundActive = false;
            root._resetDragEdges();
            if (root._mode === 3)
                root._mode = 0;
        }
    }

    function interrupt() {
        if (!view)
            return;
        if (!root.busy) {
            root._resetEdge();
            root._resetDragEdges();
            return;
        }
        const previous = root._mode;
        const wasFling = previous === 2 || previous === 3 || root._reboundActive;
        root._tracking = false;
        if (previous === 4)
            root.revealSpring.snapTo(root._axisPos());
        else if (previous === 2)
            root.scroller.abortAnimation();
        root._mode = 0;
        root._resetEdge();
        root._resetDragEdges();
        root._resetSampling();
        const minX = root._minX();
        const maxX = root._maxX();
        const minY = root._minY();
        const maxY = root._maxY();
        if (view.contentX < minX || view.contentX > maxX)
            view.contentX = Math.max(minX, Math.min(maxX, view.contentX));
        if (view.contentY < minY || view.contentY > maxY)
            view.contentY = Math.max(minY, Math.min(maxY, view.contentY));
        if (wasFling)
            root.flingFinished();
        root.interrupted();
    }

    function stop() {
        if (!root.busy)
            return;
        const wasTracking = root._tracking;
        const wasFling = root._mode === 2 || root._mode === 3 || root._reboundActive;
        root._tracking = false;
        root._mode = 0;
        root._resetEdge();
        root._resetDragEdges();
        root._resetSampling();
        if (wasFling)
            root.flingFinished();
        if (wasTracking)
            root.dragEnded();
        root.interrupted();
    }

    function _updateFlingPosition() {
        const minX = root._minX();
        const maxX = root._maxX();
        const minY = root._minY();
        const maxY = root._maxY();
        let x = root.scroller.x;
        let y = root.scroller.y;
        const excessX = x < minX ? x - minX : (x > maxX ? x - maxX : 0);
        const excessY = y < minY ? y - minY : (y > maxY ? y - maxY : 0);
        if (excessX === 0 && excessY === 0) {
            if (root.edge.stretch !== 0 || root._lastExcessX !== 0 || root._lastExcessY !== 0)
                root._resetEdge();
            view.contentX = x;
            view.contentY = y;
            return;
        }
        const useY = Math.abs(excessY) >= Math.abs(excessX);
        const axis = useY ? "y" : "x";
        const excess = useY ? excessY : excessX;
        if (axis !== root._edgeAxis) {
            root._resetEdge();
            root._edgeAxis = axis;
        }
        const last = useY ? root._lastExcessY : root._lastExcessX;
        if (excess !== last) {
            root.edge.pullBy(excess - last);
            if (useY)
                root._lastExcessY = excess;
            else
                root._lastExcessX = excess;
        }
        const dimension = Math.max(1, useY ? view.height : view.width);
        if (useY) {
            const clampedY = Math.max(minY, Math.min(maxY, y));
            view.contentX = x;
            view.contentY = clampedY + root.edge.stretch * dimension;
        } else {
            const clampedX = Math.max(minX, Math.min(maxX, x));
            view.contentX = clampedX + root.edge.stretch * dimension;
            view.contentY = y;
        }
    }

    function scrollToAxis(axis, pos, animated) {
        if (!view)
            return;
        if (root._tracking)
            return;
        if (root._mode !== 0 || root._reboundActive)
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
            root._updateFlingPosition();
            if (root._reboundActive)
                root._advanceDragRebound(now);
            if (!alive || root.scroller.finished) {
                view.contentX = root.scroller.x;
                view.contentY = root.scroller.y;
                root._resetEdge();
                root._mode = root._reboundActive ? 3 : 0;
                root.flingFinished();
            }
            return;
        }
        if (root._mode === 3) {
            root._advanceDragRebound(now);
            if (!root._reboundActive && root._mode === 3)
                root._mode = 0;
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
