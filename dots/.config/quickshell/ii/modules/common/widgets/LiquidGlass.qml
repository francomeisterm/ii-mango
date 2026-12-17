import QtQuick

// A piece of liquid glass (macOS Tahoe style): the backdrop is refracted through a curved
// bezel, blurred, tinted and lit along the rim (shaders/liquidglass.frag). Holds content like
// a Rectangle.
//
// backdrop: { texture, ready, width, height, texScale }, the picture behind this glass
// covering the whole output. screenX/screenY: where this glass sits on that output, in
// logical px; when they are wrong the refraction is misaligned.
Item {
    id: root

    required property var backdrop
    property real screenX: x
    property real screenY: y

    property real radius: height / 2
    property real bezel: 18
    property real refraction: 42
    property real dispersion: 0.08
    property real blur: 5
    property real saturation: 1.35
    property real rim: 0.75
    property real shadow: 1
    property color tint: Qt.rgba(1, 1, 1, 0.08)
    // Pulls the backdrop's brightness towards the tint's while keeping its colour, so text on
    // the glass stays readable over any window; 0 = off
    property real legibility: 0
    // How much of tint, legibility and blur is taken off at the curved edge, so the bevel
    // stays clear glass; 0 = off
    property real edgeClear: 0
    // How far the rim's brightness may stray from the tint's where edgeClear applies: tames a
    // white window seen through the bevel of dark glass while keeping its colour
    property real edgeRange: 0.6
    // The content drawn on this glass, covering exactly the glass's rect (e.g. the panel's
    // content). With it the glass is clearer away from text and icons (openClear: how much of
    // legibility, tint and blur goes there) and keeps them in full in a haloRadius px halo
    // around the text, so the panel reads like clear glass without losing contrast
    property Item textSource: null
    property real openClear: 0
    property real haloRadius: 6

    default property alias content: inner.data

    ShaderEffectSource {
        id: textTexture
        sourceItem: root.textSource
        hideSource: false
        live: true
        mipmap: true
        smooth: true
        visible: false
        width: 1
        height: 1
    }

    ShaderEffect {
        readonly property real pad: 16
        x: -pad
        y: -pad
        width: root.width + pad * 2
        height: root.height + pad * 2
        visible: root.backdrop.ready
        fragmentShader: Qt.resolvedUrl("shaders/liquidglass.frag.qsb")

        property var source: root.backdrop.texture
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d srcSize: Qt.vector2d(root.backdrop.width, root.backdrop.height)
        property vector2d srcOffset: Qt.vector2d(root.screenX - pad, root.screenY - pad)
        property color tint: root.tint
        property real radius: root.radius
        property real bezel: root.bezel
        property real refraction: root.refraction
        property real dispersion: root.dispersion
        property real blurPx: root.blur
        property real texScale: root.backdrop.texScale
        property real saturation: root.saturation
        property real rim: root.rim
        property real shadow: root.shadow
        property real legibility: root.legibility
        property real edgeClear: root.edgeClear
        property real edgeRange: root.edgeRange
        property var textSource: root.textSource ? textTexture : root.backdrop.texture
        property real openClear: root.openClear
        property real haloRadius: root.haloRadius
        property real hasText: root.textSource ? 1 : 0
    }

    Item {
        id: inner
        anchors.fill: parent
    }
}
