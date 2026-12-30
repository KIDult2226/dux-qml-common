import QtQuick
import QtTest
import "../../DCommon/Widgets" as Widgets
TestCase {
    name: "InertiaExtent"
    width: 418
    height: 500
    when: windowShown
    Flickable {
        id: view
        width: 418; height: 500
        contentHeight: 2500
        Item { width: 410; x: 4; height: 2500 }
        Widgets.DScrollStopArea { id: guard; view: view }
    }
    function test_stopArea() {
        view.contentY = 940;
        const before = view.contentItem.childrenRect.width;
        guard.extraMotion = true;
        compare(guard.mapToItem(view, 0, 0).y, 0);
        compare(view.contentItem.childrenRect.width, before);
        compare(before, 410);
        verify(!view.contentItem.children.includes(guard));
        guard.extraMotion = false;
        compare(view.contentItem.childrenRect.width, before);
    }
}