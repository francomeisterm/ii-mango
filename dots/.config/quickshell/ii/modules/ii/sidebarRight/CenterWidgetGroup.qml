import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs.modules.ii.sidebarRight.notifications
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1
    // Sized to the content (glass tiles): no empty-state picture, the list's own height
    property bool compact: false
    readonly property real contentHeight: notificationList.wantedHeight + 10
    readonly property real minimumContentHeight: notificationList.statusRowHeight + 10

    NotificationList {
        id: notificationList
        compact: root.compact
        anchors.fill: parent
        anchors.margins: 5
    }
}
