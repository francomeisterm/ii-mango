import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import qs.modules.compat

Scope {
    id: root
    property int sidebarWidth: Appearance.sizes.sidebarWidth
    // Caelestia-style: no gaps, flush with the bar and the screen edge, concave corners on the inner side
    readonly property bool hug: Config.options.sidebar.hug
    readonly property int hugRadius: Appearance.rounding.screenRounding

    PanelWindow {
        id: panelWindow
        // Scroll port: Hyprland slides layer surfaces in/out (layer_rule "slide right");
        // Scroll only animates layer resizes, so slide the content here and keep the
        // surface mapped until the exit slide finishes.
        // Glass tiles: no panel slab; each item is a live GlassTile that the compositor bends
        // (mango blur_lens on the *Glass namespace, GlassTileRegion). The window ignores other
        // exclusive zones and keeps clear of the bar with its own margins.
        readonly property bool liquidWanted: Appearance.liquidGlass && !root.hug && Appearance.barReserved !== null
        readonly property bool liquid: liquidWanted && glassArmed
        readonly property bool glassTiles: liquid
        // Keeps mango's lens luma in step with the theme (services/GlassLens.qml)
        readonly property real lensLuma: GlassLens.luma
        readonly property bool opening: GlobalStates.sidebarRightOpen
        // Clear of the bar by hand (exclusive zones are ignored, see syncExclusion)
        readonly property var keepClear: liquid ? Appearance.barReserved : ({ top: 0, bottom: 0, left: 0, right: 0 })
        readonly property real outX: screen.width - keepClear.right - width
        readonly property real outY: keepClear.top
        onLiquidChanged: syncExclusion()
        // Glass mode has its own layer namespace (mango's blur_lens rule matches it). Quickshell
        // can't change the namespace of a live layer surface; the window is deleted while hidden,
        // so the namespace changes only then. Turning glass off applies at once.
        property bool glassArmed: false
        property bool glassNamespace: false
        function syncGlass() {
            if (!visible) {
                glassArmed = liquidWanted;
                glassNamespace = liquidWanted;
            } else if (!liquidWanted) {
                glassArmed = false;
            }
        }
        onLiquidWantedChanged: syncGlass()
        property real reveal: opening ? 1 : 0
        readonly property real slideOffset: (1 - reveal) * sidebarWidth
        Behavior on reveal {
            NumberAnimation {
                duration: GlobalStates.sidebarRightOpen ? Appearance.animation.elementMoveEnter.duration : Appearance.animation.elementMoveExit.duration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: GlobalStates.sidebarRightOpen ? Appearance.animation.elementMoveEnter.bezierCurve : Appearance.animation.elementMoveExit.bezierCurve
            }
        }
        visible: opening || reveal > 0
        margins.top: keepClear.top
        margins.bottom: keepClear.bottom
        margins.right: keepClear.right
        // Setting exclusiveZone puts Quickshell back in ExclusionMode.Normal: set both here,
        // in this order, so Ignore can't be undone by evaluation order
        function syncExclusion() {
            exclusiveZone = 0;
            exclusionMode = liquid ? ExclusionMode.Ignore : ExclusionMode.Normal;
        }
        Component.onCompleted: {
            syncExclusion();
            syncGlass();
        }

        function hide() {
            GlobalStates.sidebarRightOpen = false;
        }

        implicitWidth: sidebarWidth
        WlrLayershell.namespace: glassNamespace ? "quickshell:sidebarRightGlass" : "quickshell:sidebarRight"
        // Scroll: blur behind the background (see BlurRegion)
        BackgroundEffect.blurRegion: glassTiles ? tileRegion : panelRegion
        property Region panelRegion: BlurRegion {
            target: sidebarContentLoader
            radius: Appearance.rounding.screenRounding - Appearance.sizes.hyprlandGapsOut + 1
        }
        property Region tileRegion: GlassTileRegion {
            window: panelWindow
            active: panelWindow.glassTiles
        }
        WlrLayershell.keyboardFocus: GlobalStates.sidebarRightOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: true
            right: true
            bottom: true
        }

        // Grab follows the open state, not visibility (visible lags during the exit slide)
        function syncFocusGrab() {
            if (GlobalStates.sidebarRightOpen && visible) {
                GlobalFocusGrab.addDismissable(panelWindow);
            } else {
                GlobalFocusGrab.removeDismissable(panelWindow);
            }
        }
        onVisibleChanged: {
            syncFocusGrab();
            syncGlass();
        }
        Connections {
            target: GlobalStates
            function onSidebarRightOpenChanged() {
                panelWindow.syncFocusGrab();
            }
        }
        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                panelWindow.hide();
            }
        }

        Loader {
            id: sidebarContentLoader
            active: panelWindow.visible || Config?.options.sidebar.keepRightSidebarLoaded
            anchors {
                fill: parent
                margins: root.hug ? 0 : Appearance.sizes.hyprlandGapsOut
                leftMargin: (root.hug ? root.hugRadius : Appearance.sizes.elevationMargin) + panelWindow.slideOffset
                rightMargin: (root.hug ? 0 : Appearance.sizes.hyprlandGapsOut) - panelWindow.slideOffset
            }
            width: sidebarWidth - Appearance.sizes.hyprlandGapsOut - Appearance.sizes.elevationMargin
            height: parent.height - Appearance.sizes.hyprlandGapsOut * 2

            focus: GlobalStates.sidebarRightOpen
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    panelWindow.hide();
                }
            }

            sourceComponent: SidebarRightContent {
                liquidGlass: panelWindow.glassTiles
                glassTiles: panelWindow.glassTiles
            }
        }

        // Hug: concave corners joining the panel to the bar above and the screen edge below
        RoundCorner {
            visible: root.hug && sidebarContentLoader.active
            anchors.right: sidebarContentLoader.left
            anchors.top: sidebarContentLoader.top
            implicitSize: root.hugRadius
            color: Appearance.colors.colLayer0
            corner: RoundCorner.CornerEnum.TopRight
        }
        RoundCorner {
            visible: root.hug && sidebarContentLoader.active
            anchors.right: sidebarContentLoader.left
            anchors.bottom: sidebarContentLoader.bottom
            implicitSize: root.hugRadius
            color: Appearance.colors.colLayer0
            corner: RoundCorner.CornerEnum.BottomRight
        }
    }

    IpcHandler {
        target: "sidebarRight"

        function toggle(): void {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }

        function close(): void {
            GlobalStates.sidebarRightOpen = false;
        }

        function open(): void {
            GlobalStates.sidebarRightOpen = true;
        }
    }

    GlobalShortcut {
        name: "sidebarRightToggle"
        description: "Toggles right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }
    }
    GlobalShortcut {
        name: "sidebarRightOpen"
        description: "Opens right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = true;
        }
    }
    GlobalShortcut {
        name: "sidebarRightClose"
        description: "Closes right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = false;
        }
    }
}
