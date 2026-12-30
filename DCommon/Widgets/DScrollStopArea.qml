import QtQuick

// Covers a scrolling view while inertia or an edge rebound is still moving.
// A press meant to stop the motion must not also click the row or control
// under the finger.
MouseArea {
    id: root

    property var view: null
    property var scrollController: null
    property bool extraMotion: false
    property bool _stopping: false
    readonly property bool active: _stopping || extraMotion || (scrollController?.interruptible ?? false)

    // The guard covers the viewport. Parenting it to contentItem would make its
    // visibility affect scrollbar placement and move the hit area on scroll.
    parent: root.view
    anchors.fill: parent
    z: 1000
    visible: active
    enabled: active
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    preventStealing: false

    onPressed: {
        _stopping = true;
        if (root.view && typeof root.view._handlePointerPress === "function") {
            root.view._handlePointerPress();
        } else if (root.scrollController) {
            root.scrollController.interrupt();
        }
    }
    onReleased: _stopping = false
    onCanceled: _stopping = false
}
