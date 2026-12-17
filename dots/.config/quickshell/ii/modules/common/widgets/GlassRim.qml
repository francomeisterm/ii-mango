import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.modules.common

/**
 * Liquid-glass edge for a translucent panel: a thin light rim, brightest along the top and
 * catching a little light again at the bottom, plus a soft sheen over the top of the panel.
 * Put it last inside the panel's background Rectangle with `anchors.fill: parent` and the
 * same radius. It only shows while shell transparency is on (Settings > Interface), since a
 * rim on an opaque panel just looks like a border, and can be turned off on its own with
 * appearance.transparency.glassRim.
 *
 * Edges that touch the screen or another panel (the hug bar and sidebars) should not get a
 * rim: turn them off with rimTop/rimBottom/rimLeft/rimRight. A hidden edge is pushed outside
 * the clipped item, so its corners go with it and the remaining edges stay rounded.
 *
 * A glint of light sits on the rim near the top left and follows the pointer while it is
 * over the panel, like a highlight moving over curved glass. The blur and the bending of
 * what's behind the glass near its edges come from the compositor (mango blur_lens).
 */
Item {
    id: root

    property real radius: 0
    property real rimWidth: 1.8
    property bool rimTop: true
    property bool rimBottom: true
    property bool rimLeft: true
    property bool rimRight: true
    property bool sheen: true
    property bool active: true // e.g. false while the panel has no background
    // White highlights read stronger on a light panel, so tone them down there; the compositor
    // lens (mango blur_lens_edge_light) already lights the edge in the colours behind it
    property real strength: Appearance.m3colors.darkmode ? 1.0 : 0.7
    // A faint dark hairline outside the light rim, so the edge still reads over a bright background
    property real outlineOpacity: Appearance.m3colors.darkmode ? 0.30 : 0.12
    readonly property real hideOffset: radius + rimWidth * 2
    property bool glint: true
    readonly property real glintSize: Math.max(120, Math.min(width, height) * 0.9)
    // Where the light sits while the pointer is elsewhere
    readonly property point glintRest: Qt.point(Math.min(width * 0.22, 160), 0)
    property real glintX: hover.hovered ? hover.point.position.x : glintRest.x
    property real glintY: hover.hovered ? hover.point.position.y : glintRest.y
    Behavior on glintX { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on glintY { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    visible: active && Config.options.appearance.transparency.enable
        && (Config.options.appearance.transparency.glassRim ?? true)

    HoverHandler {
        id: hover
        enabled: root.glint
    }

    component Glint: Shape {
        id: glintShape
        property real peak: 1
        x: root.glintX - width / 2
        y: root.glintY - height / 2
        width: root.glintSize
        height: root.glintSize
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: glintShape.width / 2
                centerY: glintShape.height / 2
                centerRadius: glintShape.width / 2
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, glintShape.peak) }
                GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, glintShape.peak * 0.35) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
            PathRectangle { x: 0; y: 0; width: glintShape.width; height: glintShape.height }
        }
    }

    // A faint glow on the glass around the glint
    Item {
        anchors.fill: parent
        visible: root.glint
        clip: true
        opacity: hover.hovered ? 1 : 0.6
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Glint { peak: 0.07 * root.strength }
    }

    // Soft top sheen, like light falling on the upper part of the glass
    Rectangle {
        anchors.fill: parent
        visible: root.sheen
        radius: root.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10 * root.strength) }
            GradientStop { position: 0.28; color: Qt.rgba(1, 1, 1, 0.025 * root.strength) }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0) }
        }
    }

    // Light caught inside the thick edge of the glass: a soft glow just inside the rim
    Item {
        anchors.fill: parent
        clip: true
        Rectangle {
            id: innerGlow
            anchors {
                fill: parent
                topMargin: root.rimTop ? 0 : -root.hideOffset
                bottomMargin: root.rimBottom ? 0 : -root.hideOffset
                leftMargin: root.rimLeft ? 0 : -root.hideOffset
                rightMargin: root.rimRight ? 0 : -root.hideOffset
            }
            visible: false
            layer.enabled: true
            radius: root.radius
            color: "transparent"
            border.width: 7
            border.color: Qt.rgba(1, 1, 1, 0.12 * root.strength)
        }
        Rectangle { // The glow spreads both ways: keep only the part inside the glass
            id: glowMask
            anchors.fill: innerGlow
            visible: false
            layer.enabled: true
            radius: root.radius
            antialiasing: true
        }
        MultiEffect {
            anchors.fill: innerGlow
            source: innerGlow
            blurEnabled: true
            blur: 1.0
            blurMax: 12
            maskEnabled: true
            maskSource: glowMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.5
        }
    }

    // The rim: a vertical light gradient, masked down to a thin rounded ring
    Item {
        anchors.fill: parent
        clip: true

        Rectangle { // Dark outer hairline
            anchors {
                fill: parent
                topMargin: root.rimTop ? 0 : -root.hideOffset
                bottomMargin: root.rimBottom ? 0 : -root.hideOffset
                leftMargin: root.rimLeft ? 0 : -root.hideOffset
                rightMargin: root.rimRight ? 0 : -root.hideOffset
            }
            radius: root.radius
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, root.outlineOpacity)
            antialiasing: true
        }

        Item {
            id: rimLight
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.65 * root.strength) }
                    GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, 0.35 * root.strength) }
                    GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.20 * root.strength) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.45 * root.strength) }
                }
            }
            Glint {
                visible: root.glint
                peak: 0.9 * root.strength
            }
        }

        Item {
            id: ringMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle { // Light rim, 1px inside the outline
                anchors {
                    fill: parent
                    topMargin: root.rimTop ? 1 : -root.hideOffset
                    bottomMargin: root.rimBottom ? 1 : -root.hideOffset
                    leftMargin: root.rimLeft ? 1 : -root.hideOffset
                    rightMargin: root.rimRight ? 1 : -root.hideOffset
                }
                radius: Math.max(0, root.radius - 1)
                color: "transparent"
                border.width: root.rimWidth
                border.color: "white"
                antialiasing: true
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: rimLight
            maskEnabled: true
            maskSource: ringMask
            // Keep only where the ring is drawn, with its antialiased edge soft. MultiEffect fades
            // in from threshold * (1 + spread) - spread: below 0 that lets the unmasked
            // gradient show through everywhere, as a faint square around the rounded glass
            maskThresholdMin: 0.3
            maskSpreadAtMin: 0.3
        }
    }
}
