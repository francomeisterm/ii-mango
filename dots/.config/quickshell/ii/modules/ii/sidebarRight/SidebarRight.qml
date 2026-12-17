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
        // Liquid glass: the panel refracts one screenshot of the output, taken on every open
        // while this window is still unmapped (GlassScreenshot); the slide starts once it is
        // done. The window ignores other exclusive zones and keeps clear of the bar with its
        // own top margin, so its position on the output is known: screenshot and glass line up.
        readonly property bool liquidWanted: Appearance.liquidGlass && !root.hug && Appearance.barReserved !== null
        readonly property bool liquid: liquidWanted && glassArmed
        // Glass tiles: no panel slab and no screenshot; each item is a live GlassTile that the
        // compositor bends (mango blur_lens on the *Glass namespace, GlassTileRegion)
        readonly property bool glassTiles: liquid
        // Keeps mango's lens luma in step with the theme (services/GlassLens.qml)
        readonly property real lensLuma: GlassLens.luma
        readonly property bool opening: GlobalStates.sidebarRightOpen && (glassTiles || glassShot.done || !liquid)
        // Clear of the bar by hand (exclusive zones are ignored, see syncExclusion)
        readonly property var keepClear: liquid ? Appearance.barReserved : ({ top: 0, bottom: 0, left: 0, right: 0 })
        readonly property real outX: screen.width - keepClear.right - width
        readonly property real outY: keepClear.top
        Connections {
            target: GlobalStates
            function onSidebarRightOpenChanged() {
                if (!panelWindow.liquid || panelWindow.glassTiles)
                    return;
                if (GlobalStates.sidebarRightOpen) {
                    if (!panelWindow.visible) // reopened mid-slide: our pixels are on screen, keep the old shot
                        glassShot.start();
                } else if (!panelWindow.visible) {
                    glassShot.stop(); // closed before the shot arrived
                }
            }
        }
        onLiquidChanged: {
            syncExclusion();
            if (!liquid)
                glassShot.stop();
        }
        // Glass turns on only while the panel is hidden: shown, it has no screenshot to refract
        // (it can't take one of itself), and it would close while waiting for one. Turning glass
        // off takes effect at once. Glass mode has its own layer namespace, so the
        // compositor's glass rules (no blur, shadow or slide) leave the normal sidebar alone.
        // Quickshell can't change the namespace of a live layer surface; the window is deleted
        // while hidden, so the namespace is set only then and is in place when it is shown again.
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
        GlassScreenshot {
            id: glassShot
            screen: panelWindow.screen
            texScale: panelWindow.devicePixelRatio
        }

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
            target: panelWindow.liquid ? null : sidebarContentLoader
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
            if (!visible && liquid)
                glassShot.stop();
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

        LiquidGlass {
            id: sidebarGlass
            visible: panelWindow.liquid && !panelWindow.glassTiles && glassShot.hasContent
            x: sidebarContentLoader.x
            y: sidebarContentLoader.y
            width: sidebarContentLoader.width
            height: sidebarContentLoader.height
            radius: Appearance.rounding.screenRounding - Appearance.sizes.hyprlandGapsOut + 1
            shadow: 0.8
            screenX: panelWindow.outX + x
            screenY: panelWindow.outY + y
            backdrop: glassShot.backdrop
            readonly property bool debug: Appearance.liquidGlassDebug
            bezel: Appearance.liquidGlassBezel
            refraction: debug ? 0 : 48
            legibility: debug ? 0 : Appearance.liquidGlassLegibility
            edgeClear: debug ? 0 : Appearance.liquidGlassEdgeClear
            edgeRange: Appearance.liquidGlassEdgeRange
            dispersion: debug ? 0 : 0.08
            blur: debug ? 0 : 12 // frosted, like the KDE Tahoe "Frosted" preset
            rim: debug ? 0 : 0.75
            // Text stays as readable as on the plain panel: the theme's own surface colour,
            // as see-through as the panels are
            tint: debug ? "transparent" : Appearance.liquidGlassPanelTint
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
                liquidGlass: sidebarGlass.visible || panelWindow.glassTiles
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
