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

Scope { // Scope
    id: root
    property bool detach: false
    property bool pin: false
    property Component contentComponent: SidebarLeftContent {
        // The docked window draws it on liquid glass unless pinned or hugging (screenshot glass);
        // with glass tiles the content draws its own tiles (it reads glassTiles off its window)
        liquidGlass: Appearance.liquidGlass && !Config.options.sidebar.hug && !root.pin && !root.detach
    }
    property Item sidebarContent

    function toggleDetach() {
        root.detach = !root.detach;
    }

    Process { // Dodge cursor away, pin, move cursor back
        id: pinWithFunnyHyprlandWorkaroundProc
        property var hook: null
        property int cursorX;
        property int cursorY;
        function doIt() {
            command = ["hyprctl", "cursorpos"]
            hook = (output) => {
                cursorX = parseInt(output.split(",")[0]);
                cursorY = parseInt(output.split(",")[1]);
                doIt2();
            }
            running = true;
        }
        function doIt2(output) {
            command = ["bash", "-c", "hyprctl dispatch 'hl.dsp.cursor.move({x=9999,y=9999})'"];
            hook = () => {
                doIt3();
            }
            running = true;
        }
        function doIt3(output) {
            root.pin = !root.pin;
            command = ["bash", "-c", `sleep 0.01; hyprctl dispatch 'hl.dsp.cursor.move({x=${cursorX},y=${cursorY}})'`];
            hook = null
            running = true;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                pinWithFunnyHyprlandWorkaroundProc.hook(text);
            }
        }
    }

    function togglePin() {
        // Scroll port: upstream dodges the cursor away via hyprctl first (a Hyprland focus
        // workaround); a plain toggle is enough on Scroll.
        root.pin = !root.pin;
    }

    Component.onCompleted: {
        root.sidebarContent = contentComponent.createObject(null, {
            "scopeRoot": root,
        });
        sidebarLoader.item.contentParent.children = [root.sidebarContent];
    }

    onDetachChanged: {
        if (root.detach) {
            GlobalFocusGrab.removeDismissable(sidebarLoader.item) // Remove sidebar from the focus grab system
            sidebarContent.parent = null; // Detach content from sidebar
            sidebarLoader.active = false; // Unload sidebar
            detachedSidebarLoader.active = true; // Load detached window
            detachedSidebarLoader.item.contentParent.children = [sidebarContent];
        } else {
            sidebarContent.parent = null; // Detach content from window
            detachedSidebarLoader.active = false; // Unload detached window
            sidebarLoader.active = true; // Load sidebar
            sidebarLoader.item.contentParent.children = [sidebarContent];
        }
    }

    Loader {
        id: sidebarLoader
        active: true
        
        sourceComponent: PanelWindow { // Window
            id: panelWindow
            // Scroll port: Hyprland slides layer surfaces in/out (layer_rule "slide left");
            // Scroll only animates layer resizes, so slide the content here and keep the
            // surface mapped until the exit slide finishes.
            // Liquid glass, as in SidebarRight.qml: one screenshot per open, slide once it is done,
            // position known through ExclusionMode.Ignore + own top margin. Not when pinned: a
            // pinned sidebar reserves space, so it keeps the normal exclusion and plain fill.
            // Glass tiles (GlassTile + mango blur_lens, as the right sidebar): no slab, the content
            // draws a tile per part; no screenshot or known position needed, so pinned too (it keeps
            // its exclusive zone and ExclusionMode.Normal). Replaces the screenshot glass below.
            readonly property bool glassTilesWanted: Appearance.liquidGlass && !hug
            readonly property bool glassTiles: glassTilesWanted && glassArmed
            readonly property bool liquidWanted: Appearance.liquidGlass && !hug && !root.pin && Appearance.barReserved !== null && !glassTilesWanted
            readonly property bool liquid: liquidWanted && glassArmed
            readonly property bool opening: GlobalStates.sidebarLeftOpen && (glassShot.done || !liquid)
            // Clear of the bar by hand (exclusive zones are ignored, see syncExclusion)
            readonly property var keepClear: liquid ? Appearance.barReserved : ({ top: 0, bottom: 0, left: 0, right: 0 })
            readonly property real outX: keepClear.left
            readonly property real outY: keepClear.top
            Connections {
                target: GlobalStates
                function onSidebarLeftOpenChanged() {
                    if (!panelWindow.liquid)
                        return;
                    if (GlobalStates.sidebarLeftOpen) {
                        if (!panelWindow.visible) // reopened mid-slide: keep the old shot
                            glassShot.start();
                    } else if (!panelWindow.visible) {
                        glassShot.stop(); // closed before the shot arrived
                    }
                }
            }
            GlassScreenshot {
                id: glassShot
                screen: panelWindow.screen
                texScale: panelWindow.devicePixelRatio
            }

            property real reveal: opening ? 1 : 0
            Behavior on reveal {
                NumberAnimation {
                    duration: GlobalStates.sidebarLeftOpen ? Appearance.animation.elementMoveEnter.duration : Appearance.animation.elementMoveExit.duration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: GlobalStates.sidebarLeftOpen ? Appearance.animation.elementMoveEnter.bezierCurve : Appearance.animation.elementMoveExit.bezierCurve
                }
            }
            visible: opening || reveal > 0
            
            property bool extend: false
            property real sidebarWidth: panelWindow.extend ? Appearance.sizes.sidebarWidthExtended : Appearance.sizes.sidebarWidth
            property var contentParent: sidebarLeftBackground

            function hide() {
                GlobalStates.sidebarLeftOpen = false
            }

            margins.top: keepClear.top
            margins.bottom: keepClear.bottom
            margins.left: keepClear.left
            // Setting exclusiveZone puts Quickshell back in ExclusionMode.Normal, so a binding
            // on it would silently undo Ignore (the window was then pushed below the bar and
            // its glass sampled 45 px off). Set both here, in this order.
            function syncExclusion() {
                exclusiveZone = root.pin ? sidebarWidth : 0;
                exclusionMode = liquid ? ExclusionMode.Ignore : ExclusionMode.Normal;
            }
            Component.onCompleted: {
                syncExclusion();
                // Glass tiles need no screenshot: a new window (e.g. re-attached, shown at once)
                // gets the glass namespace before it maps
                if (glassTilesWanted) {
                    glassNamespace = true;
                    glassArmed = true;
                } else {
                    syncGlass();
                }
            }
            // Glass turns on only while the panel is hidden: shown, it has no screenshot to refract
            // (it can't take one of itself), and it would close while waiting for one. Turning glass
            // off (also pinning) takes effect at once. Glass mode has its own layer namespace, so the
            // compositor's glass rules (no blur, shadow or slide) leave the normal sidebar alone.
            // Quickshell can't change the namespace of a live layer surface; the window is deleted
            // while hidden, so the namespace is set only then and is in place when it is shown again.
            property bool glassArmed: false
            property bool glassNamespace: false
            function syncGlass() {
                const wanted = liquidWanted || glassTilesWanted;
                if (!visible) {
                    glassArmed = wanted;
                    glassNamespace = wanted;
                } else if (!wanted) {
                    glassArmed = false;
                } else if (glassTilesWanted && glassNamespace) {
                    glassArmed = true; // tiles back on while shown (pinned): the namespace never left
                }
            }
            onLiquidWantedChanged: syncGlass()
            onGlassTilesWantedChanged: syncGlass()
            onLiquidChanged: {
                syncExclusion();
                if (!liquid)
                    glassShot.stop();
            }
            onSidebarWidthChanged: syncExclusion()
            Connections {
                target: root
                function onPinChanged() {
                    panelWindow.syncExclusion();
                }
            }
            implicitWidth: Appearance.sizes.sidebarWidthExtended + Appearance.sizes.elevationMargin
            WlrLayershell.namespace: glassNamespace ? "quickshell:sidebarLeftGlass" : "quickshell:sidebarLeft"
            // Scroll: blur behind the background (see BlurRegion)
            BackgroundEffect.blurRegion: panelWindow.glassTiles ? tileRegion : panelRegion
            property Region panelRegion: BlurRegion { target: panelWindow.liquid ? null : sidebarLeftBackground }
            property Region tileRegion: GlassTileRegion { window: panelWindow; active: panelWindow.glassTiles }
            // Hyprland 0.49: OnDemand is Exclusive, Exclusive just breaks click-outside-to-close
            WlrLayershell.keyboardFocus: GlobalStates.sidebarLeftOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            color: "transparent"

            anchors {
                top: true
                left: true
                bottom: true
            }

            mask: Region {
                item: sidebarLeftBackground
            }

            // Grab follows the open state, not visibility (visible lags during the exit slide)
            function syncFocusGrab() {
                if (GlobalStates.sidebarLeftOpen && visible) {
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
                function onSidebarLeftOpenChanged() {
                    panelWindow.syncFocusGrab();
                }
            }
            Connections {
                target: GlobalFocusGrab
                function onDismissed() {
                    panelWindow.hide();
                }
            }

            // Caelestia-style: no gaps, flush with the bar and the screen edge, concave corners on the inner side
            readonly property bool hug: Config.options.sidebar.hug
            readonly property int hugRadius: Appearance.rounding.screenRounding

            // Content
            StyledRectangularShadow {
                target: sidebarLeftBackground
                radius: sidebarLeftBackground.radius
                visible: !panelWindow.hug && !sidebarGlass.visible && !panelWindow.glassTiles
            }
            LiquidGlass {
                id: sidebarGlass
                visible: panelWindow.liquid && glassShot.hasContent
                x: sidebarLeftBackground.x
                y: sidebarLeftBackground.y
                width: sidebarLeftBackground.width
                height: sidebarLeftBackground.height
                radius: sidebarLeftBackground.radius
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
                tint: debug ? "transparent" : Appearance.liquidGlassPanelTint
            }
            Rectangle {
                id: sidebarLeftBackground
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: panelWindow.hug ? 0 : Appearance.sizes.hyprlandGapsOut
                anchors.leftMargin: (panelWindow.hug ? 0 : Appearance.sizes.hyprlandGapsOut) - (1 - panelWindow.reveal) * panelWindow.sidebarWidth
                width: panelWindow.hug ? panelWindow.sidebarWidth - panelWindow.hugRadius
                    : panelWindow.sidebarWidth - Appearance.sizes.hyprlandGapsOut - Appearance.sizes.elevationMargin
                height: panelWindow.hug ? parent.height : parent.height - Appearance.sizes.hyprlandGapsOut * 2
                color: sidebarGlass.visible || panelWindow.glassTiles ? "transparent" : Appearance.colors.colLayer0
                border.width: panelWindow.hug || sidebarGlass.visible || panelWindow.glassTiles ? 0 : 1
                border.color: Appearance.colors.colLayer0Border
                // Hug: square, the concave corners below join it to the bar and the screen edge
                radius: panelWindow.hug ? 0 : Appearance.rounding.screenRounding - Appearance.sizes.hyprlandGapsOut + 1

                GlassRim { // Not when hugging: a full-height straight rim just reads as a stripe
                    anchors.fill: parent
                    active: !panelWindow.hug && !sidebarGlass.visible && !panelWindow.glassTiles
                    radius: sidebarLeftBackground.radius
                    rimTop: !panelWindow.hug
                    rimBottom: !panelWindow.hug
                    rimLeft: !panelWindow.hug
                }

                Behavior on width {
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        panelWindow.hide();
                    }
                    if (event.modifiers === Qt.ControlModifier) {
                        if (event.key === Qt.Key_O) {
                            panelWindow.extend = !panelWindow.extend;
                        } else if (event.key === Qt.Key_D) {
                            root.toggleDetach();
                        } else if (event.key === Qt.Key_P) {
                            root.togglePin();
                        }
                        event.accepted = true;
                    }
                }
            }
            // Hug: concave corners joining the panel to the bar above and the screen edge below.
            // Siblings, not children: the background's children get replaced by the content.
            RoundCorner {
                visible: panelWindow.hug
                anchors.left: sidebarLeftBackground.right
                anchors.top: sidebarLeftBackground.top
                implicitSize: panelWindow.hugRadius
                color: Appearance.colors.colLayer0
                corner: RoundCorner.CornerEnum.TopLeft
            }
            RoundCorner {
                visible: panelWindow.hug
                anchors.left: sidebarLeftBackground.right
                anchors.bottom: sidebarLeftBackground.bottom
                implicitSize: panelWindow.hugRadius
                color: Appearance.colors.colLayer0
                corner: RoundCorner.CornerEnum.BottomLeft
            }
        }
    }

    Loader {
        id: detachedSidebarLoader
        active: false

        sourceComponent: FloatingWindow {
            id: detachedSidebarRoot
            property var contentParent: detachedSidebarBackground
            color: "transparent"

            visible: GlobalStates.sidebarLeftOpen
            onVisibleChanged: {
                if (!visible) GlobalStates.sidebarLeftOpen = false;
            }
            
            Rectangle {
                id: detachedSidebarBackground
                anchors.fill: parent
                color: Appearance.colors.colLayer0

                Keys.onPressed: (event) => {
                    if (event.modifiers === Qt.ControlModifier) {
                        if (event.key === Qt.Key_D) {
                            root.toggleDetach();
                        }
                        event.accepted = true;
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "sidebarLeft"

        function toggle(): void {
            GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen
        }

        function close(): void {
            GlobalStates.sidebarLeftOpen = false
        }

        function open(): void {
            GlobalStates.sidebarLeftOpen = true
        }
    }

    GlobalShortcut {
        name: "sidebarLeftToggle"
        description: "Toggles left sidebar on press"

        onPressed: {
            GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
        }
    }

    GlobalShortcut {
        name: "sidebarLeftOpen"
        description: "Opens left sidebar on press"

        onPressed: {
            GlobalStates.sidebarLeftOpen = true;
        }
    }

    GlobalShortcut {
        name: "sidebarLeftClose"
        description: "Closes left sidebar on press"

        onPressed: {
            GlobalStates.sidebarLeftOpen = false;
        }
    }

    GlobalShortcut {
        name: "sidebarLeftToggleDetach"
        description: "Detach left sidebar into a window/Attach it back"

        onPressed: {
            root.detach = !root.detach;
        }
    }

}
