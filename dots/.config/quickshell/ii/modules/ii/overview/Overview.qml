import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Qt.labs.synchronizer
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.compat

Scope {
    id: overviewScope
    property bool dontAutoCancelSearch: false

    PanelWindow {
        id: panelWindow
        property string searchingText: ""
        readonly property var monitor: Hyprland.monitorFor(panelWindow.screen)
        property bool monitorIsFocused: (Hyprland.focusedMonitor?.id == monitor?.id)
        // mango-style zoom (12/04): 0 = the focused workspace's cell fills the screen like the
        // real desktop, 1 = the grid. Opening zooms out of the desktop into its cell, closing
        // zooms the chosen workspace back to full screen. The window stays up until it's 0.
        property real zoomProgress: 0
        visible: GlobalStates.overviewOpen || zoomProgress > 0
        // Where the zoomed cell sits on screen, in this window's coordinates. The panel is laid
        // out in the area left by the bar's exclusive zone, so shift by what the bar takes.
        readonly property var zoomItem: overviewLoader.item
        readonly property real panelOffsetX: (Config.options.bar.vertical && !Config.options.bar.bottom) ? (screen.width - width) : 0
        readonly property real panelOffsetY: (!Config.options.bar.vertical && !Config.options.bar.bottom) ? (screen.height - height) : 0
        readonly property real zoomFull: zoomItem ? zoomItem.zoomTarget.width / Math.max(1, zoomItem.zoomCell.width) : 1
        readonly property real zoomK: 1 + (zoomFull - 1) * (1 - zoomProgress)
        readonly property real zoomTx: zoomItem ? (zoomItem.zoomTarget.x - panelOffsetX - (columnLayout.x + overviewLoader.x + zoomItem.zoomCell.x)) * (1 - zoomProgress) : 0
        readonly property real zoomTy: zoomItem ? (zoomItem.zoomTarget.y - panelOffsetY - (columnLayout.y + overviewLoader.y + zoomItem.zoomCell.y)) * (1 - zoomProgress) : 0

        NumberAnimation {
            id: zoomAnim
            target: panelWindow
            property: "zoomProgress"
            // ~/.config/mango: animation_duration_workspace_overview_open/close 260,
            // curve 0.33,1,0.68,1 (the user's outCubic)
            duration: 260
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.33, 1, 0.68, 1, 1, 1]
        }
        function zoomTo(to) {
            zoomAnim.stop();
            zoomAnim.from = panelWindow.zoomProgress;
            zoomAnim.to = to;
            zoomAnim.start();
        }

        // Dim the desktop behind, like mango's workspace overview backdrop
        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.3 * panelWindow.zoomProgress
        }

        WlrLayershell.namespace: "quickshell:overview"
        // Scroll: blur behind the search box and the workspace overview (see BlurRegion)
        // The workspace grid only once the zoom has settled: regions follow item geometry, not the
        // zoom transform. The search box isn't transformed; in liquid glass its lens is on for the
        // whole open/close (it slides, see SearchWidget), else the fading pill shows unblurred
        BackgroundEffect.blurRegion: BlurRegion {
            active: Appearance.liquidGlass ? searchWidget.glassShown && panelWindow.zoomProgress > 0
                : GlobalStates.overviewOpen && panelWindow.zoomProgress >= 1
            target: searchWidget.blurTarget
            BlurRegion {
                active: GlobalStates.overviewOpen && panelWindow.zoomProgress >= 1 && overviewLoader.visible
                target: overviewLoader.item?.blurTarget ?? null
            }
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: GlobalStates.overviewOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        mask: Region {
            item: GlobalStates.overviewOpen ? columnLayout : null
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Connections {
            target: GlobalStates
            function onOverviewOpenChanged() {
                if (!GlobalStates.overviewOpen) {
                    panelWindow.zoomTo(0);
                    searchWidget.disableExpandAnimation();
                    overviewScope.dontAutoCancelSearch = false;
                    GlobalFocusGrab.dismiss();
                } else {
                    // Reopened during the close zoom: zoom out of the active workspace again
                    if (overviewLoader.item) overviewLoader.item.zoomTargetWs = -1;
                    panelWindow.zoomTo(1);
                    if (!overviewScope.dontAutoCancelSearch) {
                        searchWidget.cancelSearch();
                    }
                    GlobalFocusGrab.addDismissable(panelWindow);
                }
            }
        }

        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                GlobalStates.overviewOpen = false;
            }
        }
        implicitWidth: columnLayout.implicitWidth
        implicitHeight: columnLayout.implicitHeight

        function setSearchingText(text) {
            searchWidget.setSearchingText(text);
            searchWidget.focusFirstItem();
        }

        Column {
            id: columnLayout
            visible: panelWindow.visible
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
            }
            spacing: -8

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    GlobalStates.overviewOpen = false;
                }
            }

            SearchWidget {
                id: searchWidget
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: Appearance.liquidGlass ? 1 : panelWindow.zoomProgress
                enterProgress: panelWindow.zoomProgress
                Synchronizer on searchingText {
                    property alias source: panelWindow.searchingText
                }
            }

            Loader {
                id: overviewLoader
                anchors.horizontalCenter: parent.horizontalCenter
                active: panelWindow.visible && (Config?.options.overview.enable ?? true)
                visible: (panelWindow.searchingText == "")
                transform: [
                    Scale {
                        origin.x: panelWindow.zoomItem?.zoomCell.x ?? 0
                        origin.y: panelWindow.zoomItem?.zoomCell.y ?? 0
                        xScale: panelWindow.zoomK
                        yScale: panelWindow.zoomK
                    },
                    Translate {
                        x: panelWindow.zoomTx
                        y: panelWindow.zoomTy
                    }
                ]
                sourceComponent: OverviewWidget {
                    screen: panelWindow.screen
                    zoomProgress: panelWindow.zoomProgress
                }
            }
        }
    }

    function toggleClipboard() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        overviewScope.dontAutoCancelSearch = true;
        panelWindow.setSearchingText(Config.options.search.prefix.clipboard);
        GlobalStates.overviewOpen = true;
    }

    function toggleEmojis() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        overviewScope.dontAutoCancelSearch = true;
        panelWindow.setSearchingText(Config.options.search.prefix.emojis);
        GlobalStates.overviewOpen = true;
    }

    IpcHandler {
        target: "search"

        function toggle() {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
        function workspacesToggle() {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
        function close() {
            GlobalStates.overviewOpen = false;
        }
        function open() {
            GlobalStates.overviewOpen = true;
        }
        function toggleReleaseInterrupt() {
            GlobalStates.superReleaseMightTrigger = false;
        }
        function clipboardToggle() {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "searchToggle"
        description: "Toggles search on press"

        onPressed: {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "overviewWorkspacesClose"
        description: "Closes overview on press"

        onPressed: {
            GlobalStates.overviewOpen = false;
        }
    }
    GlobalShortcut {
        name: "overviewWorkspacesToggle"
        description: "Toggles overview on press"

        onPressed: {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "searchToggleRelease"
        description: "Toggles search on release"

        onPressed: {
            GlobalStates.superReleaseMightTrigger = true;
        }

        onReleased: {
            if (!GlobalStates.superReleaseMightTrigger) {
                GlobalStates.superReleaseMightTrigger = true;
                return;
            }
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "searchToggleReleaseInterrupt"
        description: "Interrupts possibility of search being toggled on release. " + "This is necessary because GlobalShortcut.onReleased in quickshell triggers whether or not you press something else while holding the key. " + "To make sure this works consistently, use binditn = MODKEYS, catchall in an automatically triggered submap that includes everything."

        onPressed: {
            GlobalStates.superReleaseMightTrigger = false;
        }
    }
    GlobalShortcut {
        name: "overviewClipboardToggle"
        description: "Toggle clipboard query on overview widget"

        onPressed: {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "overviewEmojiToggle"
        description: "Toggle emoji query on overview widget"

        onPressed: {
            overviewScope.toggleEmojis();
        }
    }
}
