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

    default property alias content: inner.data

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
    }

    Item {
        id: inner
        anchors.fill: parent
    }
}
