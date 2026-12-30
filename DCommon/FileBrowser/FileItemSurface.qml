pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets

StyledButton {
    id: surface

    required property int index
    required property string path
    required property bool isDir

    property Item view: null
    property bool selected: false
    property bool cursor: false
    property bool cut: false
    property bool renaming: false
    property var hitTargets: []
    property real contentRadius: Style.groupedListInnerRadius
    property bool touchDragArmed: false
    property bool touchDragStarted: false
    property real touchLastX: 0
    property real touchLastY: 0
    property string previewIconName: ""
    property string previewThumbnail: ""
    property string previewMime: ""
    readonly property bool touchGhostVisible: touchGhostPreview.visible
    // Must stay below the Flickable's drag threshold (~10 logical px):
    // otherwise slow small steps let the list/grid Flickable grab the touch
    // first, cancel touchTap and clear touchDragArmed before this handler can
    // activate. A long press must win the arbitration even for 2-3 px steps.
    readonly property real touchDragLimit: 3

    function beginTouchDrag() {
        if (touchDragStarted || surface.renaming || surface.view?.dragEnabled !== true) {
            touchDragArmed = false;
            return;
        }
        touchDragStarted = true;
        touchDragArmed = false;
        if (touchTap)
            touchTap.longPressConsumed = true;
        surface.view.itemDragStarted(surface.index);
    }

    function poolGesture() {
        finishTouchGesture();
        touchTap.longPressConsumed = false;
        rowState.endPress();
    }

    function finishTouchGesture() {
        touchDragArmed = false;
        touchDragStarted = false;
    }

    readonly property bool dropTarget: isDir && !renaming && dropZone.containsDrag
    readonly property color contentColor: selected ? Style.onSelectedContainer : dropTarget ? Style.onPrimaryContainer : Style.surfaceText
    readonly property color supportingColor: selected ? Style.onSelectedContainer : Style.surfaceVariantText

    default property alias content: holder.data

    function containsContent(pointX, pointY) {
        if (renaming || hitTargets.length === 0)
            return true;
        const padding = Style.spacingXS;
        for (const target of hitTargets) {
            if (!target.visible || target.width <= 0 || target.height <= 0)
                continue;
            const point = target.mapFromItem(surface, pointX, pointY);
            const width = Math.min(target.width, target.contentWidth ?? target.width);
            const height = Math.min(target.height, target.contentHeight ?? target.height);
            let left = 0;
            switch (target.effectiveHorizontalAlignment) {
            case Text.AlignHCenter:
                left = (target.width - width) / 2;
                break;
            case Text.AlignRight:
                left = target.width - width;
                break;
            }
            const top = target.verticalAlignment === Text.AlignVCenter ? (target.height - height) / 2 : 0;
            if (point.x >= left - padding && point.x <= left + width + padding && point.y >= top - padding && point.y <= top + height + padding)
                return true;
        }
        return false;
    }

    focusPolicy: Qt.NoFocus
    radius: contentRadius
    color: selected ? Style.selectedColor(Style.isFloatingWindow(surface)) : dropTarget ? Style.primaryContainer : "transparent"
    Accessible.name: path.substring(path.lastIndexOf("/") + 1)
    Accessible.selected: selected

    // Inset, not outset: the views clip, so an outset ring loses its side strokes.
    Rectangle {
        anchors.fill: parent
        anchors.margins: Style.focusRingOffset
        visible: surface.cursor && !surface.renaming
        radius: Math.max(0, parent.radius - Style.focusRingOffset)
        color: "transparent"
        border.width: Style.focusRingWidth
        border.color: Style.focusRingColor
    }

    HoverHandler {
        enabled: surface.view?.singleClickActivates === true && !surface.renaming
        cursorShape: Qt.PointingHandCursor
    }

    StateLayer {
        id: rowState

        acceptedButtons: touchTap.pressed ? Qt.NoButton : Qt.LeftButton | Qt.RightButton
        held: touchTap.pressed
        enabled: !surface.renaming
        hovered: surface.hovered
        stateColor: surface.contentColor
        cornerRadius: surface.radius

        onClicked: mouse => {
            // Touch is handled by the TapHandler below, off the delayed
            // synthesized mouse stream that can hit the wrong row.
            if (mouse.source !== Qt.MouseEventNotSynthesized)
                return;
            if (mouse.button === Qt.RightButton) {
                const point = mapToItem(surface.view, mouse.x, mouse.y);
                surface.view.itemContextMenu(surface.index, point.x, point.y, mouse.modifiers);
                return;
            }
            surface.view.itemClicked(surface.index, mouse.modifiers);
        }

        onDoubleClicked: mouse => {
            if (mouse.source !== Qt.MouseEventNotSynthesized)
                return;
            if (mouse.button !== Qt.LeftButton || surface.view?.singleClickActivates === true)
                return;
            surface.view.itemActivated(surface.index);
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: !surface.renaming
        onTapped: surface.view.itemMiddleClicked(surface.index)
    }

    DragHandler {
        target: null
        // Touch drags must scroll the view; only the mouse/touchpad may
        // start a file drag-and-drop from a row. Take over from the row's
        // StateLayer MouseArea once the pointer moves past the drag threshold;
        // Wayland pointer devices can arrive as either Mouse or TouchPad.
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: !surface.renaming && surface.view?.dragEnabled === true
        grabPermissions: PointerHandler.CanTakeOverFromAnything | PointerHandler.ApprovesTakeOverByAnything
        onActiveChanged: {
            if (!active)
                return;
            surface.view.itemDragStarted(surface.index);
        }
    }

    // A touch drag must wait for the long-press menu gesture to arm it.
    // While unarmed the huge threshold keeps this handler passive so the
    // Flickable owns scrolling; once armed the next movement takes over.
    DragHandler {
        id: touchDragHandler

        target: null
        acceptedDevices: PointerDevice.TouchScreen
        enabled: !surface.renaming && surface.view?.dragEnabled === true
        dragThreshold: surface.touchDragArmed ? surface.touchDragLimit : 32767
        grabPermissions: surface.touchDragArmed
            ? (PointerHandler.CanTakeOverFromAnything | PointerHandler.ApprovesTakeOverByAnything)
            : PointerHandler.ApprovesTakeOverByAnything
        onActiveChanged: {
            if (active && surface.touchDragArmed && !surface.touchDragStarted)
                surface.beginTouchDrag();
        }
        onCanceled: surface.finishTouchGesture()
    }

    FileDropArea {
        id: dropZone

        anchors.fill: parent
        dropPath: surface.path
        enabled: surface.isDir && !surface.renaming && surface.view?.dropEnabled === true
        springLoad: surface.isDir && !surface.selected
        onDropped: drop => surface.view.itemDropped(surface.index, drop)
        onSpringLoaded: surface.view.itemSpringLoaded(surface.index)
    }

    Item {
        id: holder

        anchors.fill: parent

        TapHandler {
            id: touchTap
            property bool longPressConsumed: false

            acceptedDevices: PointerDevice.TouchScreen
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            longPressThreshold: 0.5
            enabled: !surface.renaming

            onPressedChanged: {
                if (pressed) {
                    // A new press starts a new gesture; only the release of the
                    // press that opened the menu must be swallowed.
                    longPressConsumed = false;
                    surface.finishTouchGesture();
                    rowState.pressRipple(point.position.x, point.position.y);
                } else {
                    rowState.endPress();
                    // Long press only arms selection/drag mode. Releasing
                    // without crossing the drag threshold keeps the selection
                    // and never opens the context menu; that is now the
                    // two-finger gesture's job.
                    surface.touchDragArmed = false;
                    surface.touchDragStarted = false;
                    // Clear the consumed flag after this release, so the next
                    // independent tap is not swallowed.
                    Qt.callLater(() => {
                        longPressConsumed = false;
                    });
                }
            }

            onPointChanged: {
                if (!pressed)
                    return;
                surface.touchLastX = point.position.x;
                surface.touchLastY = point.position.y;
            }

            onCanceled: {
                rowState.endPress();
                surface.finishTouchGesture();
            }

            onTapped: (point, button) => {
                if (surface.view?.dragging || surface.view?.flicking || surface.view?.isMomentumActive) {
                    longPressConsumed = false;
                    return;
                }
                if (surface.view?.suppressTouchTap) {
                    longPressConsumed = false;
                    return;
                }
                if (longPressConsumed) {
                    longPressConsumed = false;
                    return;
                }
                if (button === Qt.RightButton) {
                    const viewPoint = holder.mapToItem(surface.view, point.position.x, point.position.y);
                    surface.view.itemContextMenu(surface.index, viewPoint.x, viewPoint.y, Qt.NoModifier);
                    return;
                }
                if (surface.view?.touchSelection) {
                    surface.view.itemClicked(surface.index, Qt.ControlModifier);
                    return;
                }
                // A finger tap opens the entry; mouse expectations are still
                // governed by clickToOpen in the state layer below. Views
                // expose the debounced touch path so a double tap opens once.
                if (surface.view?.itemTouchTapped)
                    surface.view.itemTouchTapped(surface.index);
                else
                    surface.view.itemActivated(surface.index);
            }

            onLongPressed: {
                if (surface.view?.dragging || surface.view?.flicking || surface.view?.isMomentumActive)
                    return;
                longPressConsumed = true;
                // Long press enters touch-selection mode and arms the drag
                // preview; the item menu is opened later by a two-finger tap
                // in FileViewBody, never by this single-finger long press.
                surface.touchDragArmed = true;
                surface.touchDragStarted = false;
                surface.touchLastX = point.position.x;
                surface.touchLastY = point.position.y;
                if (surface.view?.itemTouchHold)
                    surface.view.itemTouchHold(surface.index);
            }
        }
    }

    // Immediate visual preview as soon as the touch long-press arms a drag.
    // The native DnD icon takes over once the finger moves past the drag
    // threshold and itemDragStarted launches QDrag.
    Rectangle {
        id: touchGhostPreview

        visible: surface.touchDragArmed && !surface.touchDragStarted
        z: 1000
        width: 64
        height: 64
        radius: Style.cornerRadiusL
        color: Style.chipSurface
        border.width: Style.outlineWidth
        border.color: Style.primary
        opacity: visible ? 0.96 : 0
        enabled: false
        x: Math.max(4, Math.min(Math.max(4, surface.width - width - 4), surface.touchLastX - width / 2))
        y: Math.max(4, Math.min(Math.max(4, surface.height - height - 4), surface.touchLastY - height / 2))

        Behavior on opacity {
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }

        FileIcon {
            anchors.centerIn: parent
            iconName: surface.previewIconName !== "" ? surface.previewIconName : (surface.isDir ? "folder" : "insert_drive_file")
            thumbnail: surface.previewThumbnail !== "" ? surface.previewThumbnail : surface.previewMime === "image/svg+xml" ? surface.path : ""
            size: 40
            color: surface.isDir ? Style.primary : Style.surfaceText
            asynchronous: false
        }

        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: -4
            anchors.bottomMargin: -4
            width: 24
            height: 24
            radius: Style.fullRadius(width, height)
            color: Style.primary
            border.width: 2
            border.color: Style.chipSurface

            DIcon {
                anchors.centerIn: parent
                name: "content_copy"
                size: 13
                color: Style.onPrimary
            }
        }
    }
}
