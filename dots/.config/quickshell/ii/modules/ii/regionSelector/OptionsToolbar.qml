pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.compat

// Options toolbar
Toolbar {
    id: root

    // Use a synchronizer on these
    property var action
    property var selectionMode
    // Signals
    signal dismiss()

    ToolbarTabBar {
        id: tabBar
        tabButtonList: [
            {"icon": "activity_zone", "name": Translation.tr("Rect")},
            {"icon": "gesture", "name": Translation.tr("Circle")}
        ]
        currentIndex: root.selectionMode === RegionSelection.SelectionMode.RectCorners ? 0 : 1
        onCurrentIndexChanged: {
            root.selectionMode = currentIndex === 0 ? RegionSelection.SelectionMode.RectCorners : RegionSelection.SelectionMode.Circle;
        }
    }

    // Text extractor: switches a screenshot snip to OCR (tesseract >> clipboard) and back.
    // Hidden for Lens search and recording, which keep their own action. T toggles it too.
    IconToolbarButton {
        implicitHeight: 40
        visible: root.action === RegionSelection.SnipAction.Copy
            || root.action === RegionSelection.SnipAction.Edit
            || root.action === RegionSelection.SnipAction.CharRecognition
        toggled: root.action === RegionSelection.SnipAction.CharRecognition
        text: "document_scanner"
        onClicked: {
            root.action = toggled ? RegionSelection.SnipAction.Copy : RegionSelection.SnipAction.CharRecognition;
        }
        StyledToolTip {
            text: Translation.tr("Extract text (T)")
        }
    }
}
