import QtQuick
import Quickshell
import qs.modules.common

/**
 * One piece of live glass (macOS Tahoe style). The compositor bends and blurs what is behind
 * it (mango blur_lens, through the window's GlassTileRegion); this draws the tint, the light
 * along the rim, a glint that follows the pointer, and springs like gel when pressed.
 *
 * Use it as a button's background with `pressed` bound to the button's down state (and
 * `tappable: false`), so the button keeps its clicks, right-clicks and keyboard focus.
 * The press grows the body's x/y/width/height, never `scale`: blur regions ignore scale and
 * the lens would drift. Keep tiles minGap px apart: touching ones become one lens.
 */
Item {
    id: root

    property real radius: 28
    property color tint: Appearance.m3colors.darkmode ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.16)
    property real rim: 0.85
    property real hairline: Appearance.m3colors.darkmode ? 0.28 : 0.14
    property real shadow: 1
    property bool interactive: true
    property bool tappable: true
    property bool pressed: tap.pressed
    // Registers the body as a lens; off draws the light only
    property bool lens: true

    readonly property alias body: body
    default property alias content: inner.data
    signal clicked()

    readonly property real maxGrow: 3
    readonly property real minGap: 2 * maxGrow + 2
    property real grow: !interactive ? 0 : pressed ? 2.5 : 0
    Behavior on grow { SpringAnimation { spring: 5.5; damping: 0.22; mass: 0.9; epsilon: 0.02 } }
    readonly property real g: Math.max(-maxGrow, Math.min(maxGrow, grow))

    Item {
        id: body
        readonly property real radius: Math.min(root.radius + root.g, Math.min(width, height) / 2)
        x: -root.g
        y: -root.g
        width: root.width + 2 * root.g
        height: root.height + 2 * root.g
    }

    readonly property var window: QsWindow.window
    readonly property bool registered: lens && visible && width > 0 && height > 0
    function sync() {
        if (registered && window)
            GlassTiles.add(window, body);
        else
            GlassTiles.remove(body);
    }
    onRegisteredChanged: sync()
    onWindowChanged: { GlassTiles.remove(body); sync(); }
    Component.onCompleted: sync()
    Component.onDestruction: GlassTiles.remove(body)

    ShaderEffect {
        readonly property real pad: 12
        x: body.x - pad
        y: body.y - pad
        width: body.width + 2 * pad
        height: body.height + 2 * pad
        fragmentShader: Qt.resolvedUrl("shaders/glasstile.frag.qsb")
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d pointer: Qt.vector2d(root.px - x, root.py - y)
        property color tint: root.tint
        property real radius: body.radius
        property real rim: root.rim
        property real glint: root.glint
        property real press: root.pressed ? 1 : 0
        Behavior on press { NumberAnimation { duration: 140 } }
        property real hairline: root.hairline
        property real shadow: root.shadow
    }

    property real px: hover.hovered ? hover.point.position.x : width * 0.25
    property real py: hover.hovered ? hover.point.position.y : 0
    property real glint: hover.hovered && interactive ? 1 : 0
    Behavior on glint { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    HoverHandler { id: hover; enabled: root.interactive }
    TapHandler { id: tap; enabled: root.interactive && root.tappable; onTapped: root.clicked() }

    Item {
        id: inner
        anchors.fill: parent
        // Content may scale, it is not in the region
        scale: root.width > 0 ? 1 + 2 * root.g / root.width : 1
    }
}
