import QtQuick
import Quickshell

QtObject {
    id: root

    required property Item strip
    required property Flickable view
    required property real pixelRatio

    // Watch the viewport and the strip, never the scrolling content item.
    readonly property TransformWatcher sceneTransform: TransformWatcher {
        a: root.strip.Window.window?.contentItem ?? null
        b: root.strip
    }
    readonly property TransformWatcher viewTransform: TransformWatcher {
        a: root.view
        b: root.strip
    }

    function snap(pixels: real): real {
        return Math.round(pixels * 64) / 64;
    }

    readonly property rect grid: {
        void sceneTransform.transform;
        void strip.parent;
        const at = strip.mapToItem(null, 0, 0);
        const left = Math.floor(snap(at.x * pixelRatio));
        const right = Math.ceil(snap((at.x + strip.width) * pixelRatio) - 0.01);
        const seam = Math.round(snap((at.y + strip.height) * pixelRatio));
        const rows = Math.max(1, Math.round(strip.height * pixelRatio));
        return Qt.rect(left / pixelRatio - at.x, (seam - rows) / pixelRatio - at.y, Math.max(1, right - left), rows);
    }
    readonly property point origin: {
        void viewTransform.transform;
        void view.parent;
        void view.contentX;
        void view.contentY;
        // DFlickable/DListView translate contentItem for overscroll. mapFromItem
        // includes the content item's transform and position, so the sampled
        // edge-fade strip follows the content instead of staying on the old slice.
        void view.overscrollOffsetX;
        void view.overscrollOffsetY;
        return view.contentItem.mapFromItem(strip, grid.x, grid.y);
    }
}
