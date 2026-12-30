import QtQuick
import QtQuick.Controls
import QtQuick.Window
import qs.DCommon.Common
import qs.DCommon.Widgets
import "ScrollConstants.js" as Scroll
import "Reveal.js" as Reveal
import "../Common/WheelInput.js" as WheelInput

Flickable {
    id: flickable

    property alias verticalScrollBar: vbar
    property alias horizontalScrollBar: hbar
    property bool showScrollBar: true
    // Scrolls along x. The wheel then only answers horizontal input (touchpad x, wheel x, shift+wheel), so a vertical list inside keeps its own wheel.
    property bool horizontal: false
    property bool fadeEdges: true
    property real fadeLength: Style.spacingXL
    readonly property real fadeInset: fadeEdges && Style.scrollShadowsEnabled ? fadeLength : 0
    // Space at the view's top that the fade or something drawn over it covers
    property real revealInsetTop: fadeInset

    function revealRange(top, bottom) {
        scrollController.scrollToY(Reveal.contentYFor(flickable, top, bottom, revealInsetTop), true);
    }
    property real mouseWheelSpeed: Scroll.mouseWheelSpeed
    property bool wheelEnabled: true
    property real momentumVelocity: 0
    property bool isMomentumActive: false
    readonly property bool windowVisible: flickable.Window.window?.visible ?? false
    property real friction: Scroll.friction
    property bool _scrollBarActive: false
    readonly property var _bar: horizontal ? hbar : vbar

    DScrollController {
        id: scrollController
        view: flickable
        reduceMotion: Style.reduceMotion
    }

    function _axisPos() {
        return horizontal ? contentX : contentY;
    }

    function _axisMax() {
        return Math.max(0, horizontal ? contentWidth - width : contentHeight - height);
    }

    function _scrollTo(pos) {
        const clamped = Math.max(0, Math.min(_axisMax(), pos));
        if (horizontal)
            contentX = clamped;
        else
            contentY = clamped;
    }

    flickDeceleration: Scroll.flickDeceleration
    maximumFlickVelocity: Scroll.maximumFlickVelocity
    boundsBehavior: Flickable.DragOverBounds
    boundsMovement: Flickable.FollowBoundsBehavior
    pressDelay: 0
    synchronousDrag: true
    // Raw drag keeps Flickable's own overscroll coordinates; the controller maps
    // them through StretchEdgeEffect and applies the damped offset here.
    property Translate _overscrollTranslate: Translate {
        x: scrollController.visualOffsetX
        y: scrollController.visualOffsetY
    }
    // DEdgeFadeGeometry samples contentItem with mapFromItem, which includes this
    // transform; these properties re-evaluate its binding while it animates.
    readonly property real overscrollOffsetX: scrollController.visualOffsetX
    readonly property real overscrollOffsetY: scrollController.visualOffsetY
    flickableDirection: horizontal ? Flickable.HorizontalFlick : Flickable.VerticalFlick
    Component.onCompleted: contentItem.transform = [_overscrollTranslate]

    WheelHandler {
        id: wheelHandler
        enabled: flickable.wheelEnabled

        property real touchpadSpeed: Scroll.touchpadSpeed
        property real momentumRetention: Scroll.momentumRetention
        property real lastWheelTime: 0
        property real momentum: 0
        property var velocitySamples: []
        property bool sessionUsedMouseWheel: false

        function startMomentum() {
            if (!flickable.visible || !flickable.Window.window?.visible)
                return;
            flickable.isMomentumActive = true;
            momentumAnim.running = true;
        }

        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

        onWheel: event => handleWheel(event)

        function handleWheel(event) {
            if (flickable.horizontal && !WheelInput.isHorizontal(event)) {
                event.accepted = false;
                return;
            }
            scrollController.stop();
            flickable._bar._scrollBarActive = true;
            flickable._bar.hideTimer.restart();

            const currentTime = Date.now();
            const timeDelta = currentTime - lastWheelTime;
            lastWheelTime = currentTime;

            const deltaY = flickable.horizontal ? event.angleDelta.x || event.angleDelta.y : event.angleDelta.y;
            const pixelDelta = flickable.horizontal ? event.pixelDelta.x || event.pixelDelta.y : event.pixelDelta.y;
            const kind = WheelInput.axisKind(event, deltaY);

            if (kind === WheelInput.Kind.wheel) {
                sessionUsedMouseWheel = true;
                momentumAnim.running = false;
                flickable.isMomentumActive = false;
                velocitySamples = [];
                momentum = 0;
                flickable.momentumVelocity = 0;

                const lines = Math.round(Math.abs(deltaY) / 120);
                const scrollAmount = (deltaY > 0 ? -lines : lines) * flickable.mouseWheelSpeed;

                scrollController.stop();

                flickable._scrollTo(flickable._axisPos() + scrollAmount);
            } else if (kind === WheelInput.Kind.highResWheel) {
                sessionUsedMouseWheel = true;
                momentumAnim.running = false;
                flickable.isMomentumActive = false;
                velocitySamples = [];
                momentum = 0;
                flickable.momentumVelocity = 0;

                const delta = deltaY / 8 * touchpadSpeed;

                scrollController.stop();

                flickable._scrollTo(flickable._axisPos() - delta);
            } else if (kind === WheelInput.Kind.touchpad) {
                sessionUsedMouseWheel = false;
                momentumAnim.running = false;
                flickable.isMomentumActive = false;

                let delta = pixelDelta * touchpadSpeed;

                velocitySamples.push({
                    "delta": delta,
                    "time": currentTime
                });
                velocitySamples = velocitySamples.filter(s => currentTime - s.time < Scroll.velocitySampleWindowMs);
                flickable.momentumVelocity = WheelInput.flingVelocity(velocitySamples, currentTime, Scroll.velocitySampleWindowMs, Scroll.maxMomentumVelocity);

                if (timeDelta < Scroll.momentumTimeThreshold) {
                    momentum = momentum * momentumRetention + delta * Scroll.momentumDeltaFactor;
                    delta += momentum;
                } else {
                    momentum = 0;
                }

                scrollController.stop();

                flickable._scrollTo(flickable._axisPos() - delta);
            }

            event.accepted = true;
        }

        onActiveChanged: {
            if (!active)
                release();
        }

        function release() {
            if (!sessionUsedMouseWheel) {
                flickable.momentumVelocity = WheelInput.flingVelocity(velocitySamples, Date.now(), Scroll.velocitySampleWindowMs, Scroll.maxMomentumVelocity);
                if (Math.abs(flickable.momentumVelocity) >= Scroll.minMomentumVelocity) {
                    startMomentum();
                    return;
                }
            }
            velocitySamples = [];
            flickable.momentumVelocity = 0;
        }
    }

    // a vertical WheelHandler never gets pure sideways wheel events, and a non-interactive Flickable drops them too
    WheelHandler {
        enabled: flickable.wheelEnabled && flickable.horizontal && !flickable.interactive
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y === 0 && event.pixelDelta.y === 0)
                wheelHandler.handleWheel(event);
        }
    }

    onMovementStarted: {
        _bar._scrollBarActive = true;
        _bar.hideTimer.stop();
    }
    onMovementEnded: _bar.hideTimer.restart()

    function forwardWheel(event) {
        if (!wheelEnabled)
            return;
        wheelHandler.handleWheel(event);
    }

    function _handlePointerPress() {
        scrollController.interrupt();
        if (momentumAnim.running) {
            momentumAnim.running = false;
            momentumVelocity = 0;
            wheelHandler.momentum = 0;
            wheelHandler.velocitySamples = [];
            isMomentumActive = false;
        }
    }

    onDraggingChanged: {
        if (dragging)
            scrollController.beginTrack(Date.now());
        else
            scrollController.endTrack(Date.now());
    }

    onContentXChanged: {
        if (dragging)
            scrollController.track(Date.now());
    }

    onContentYChanged: {
        if (dragging)
            scrollController.track(Date.now());
    }

    onFlickStarted: {
        if (!scrollController.inertiaActive && !scrollController.reboundActive)
            scrollController.adoptFlick(horizontalVelocity, verticalVelocity, Date.now());
        cancelFlick();
    }

    TapHandler {
        id: stopMotionTap
        target: null
        enabled: scrollController.interruptible || momentumAnim.running
        onPressedChanged: {
            if (pressed)
                flickable._handlePointerPress();
        }
    }

    Connections {
        target: scrollController
        function onBusyChanged() {
            if (scrollController.busy) {
                flickable._bar._scrollBarActive = true;
                flickable._bar.hideTimer.stop();
                flickable.isMomentumActive = true;
            } else {
                flickable.isMomentumActive = momentumAnim.running;
                if (!flickable.isMomentumActive)
                    flickable._bar.hideTimer.restart();
            }
        }
    }

    function forwardWheelEnd() {
        wheelHandler.release();
    }

    function stopMomentum() {
        cancelFlick();
        scrollController.stop();
        momentumAnim.running = false;
        isMomentumActive = false;
        momentumVelocity = 0;
        wheelHandler.momentum = 0;
        wheelHandler.velocitySamples = [];
    }

    onVisibleChanged: {
        if (!visible)
            stopMomentum();
    }

    onWindowVisibleChanged: {
        if (!windowVisible)
            stopMomentum();
    }

    FrameAnimation {
        id: momentumAnim
        running: false

        onTriggered: {
            const dt = frameTime;
            const next = flickable._axisPos() - flickable.momentumVelocity * dt;
            const max = flickable._axisMax();

            if (next < 0 || next > max) {
                flickable._scrollTo(next);
                running = false;
                flickable.isMomentumActive = false;
                flickable.momentumVelocity = 0;
                return;
            }

            flickable._scrollTo(next);
            flickable.momentumVelocity *= Math.pow(flickable.friction, dt / 0.016);

            if (Math.abs(flickable.momentumVelocity) < Scroll.momentumStopThreshold) {
                running = false;
                flickable.isMomentumActive = false;
                flickable.momentumVelocity = 0;
            }
        }
    }

    DTopFade {
        view: flickable
    }

    ScrollBar.vertical: DScrollbar {
        id: vbar
        z: 2
        targetFlickable: flickable
        allowed: flickable.showScrollBar && !flickable.horizontal
    }

    ScrollBar.horizontal: DHorizontalScrollbar {
        id: hbar
        targetFlickable: flickable
        allowed: flickable.showScrollBar && flickable.horizontal
    }
    Connections {
        target: vbar
        function onPressedChanged() {
            if (vbar.pressed)
                scrollController.stop();
        }
    }

    Connections {
        target: hbar
        function onPressedChanged() {
            if (hbar.pressed)
                scrollController.stop();
        }
    }

}
