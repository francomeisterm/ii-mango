import QtQuick
import QtQuick.Effects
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
 */
Item {
    id: root

    property real radius: 0
    property real rimWidth: 1.5
    property bool rimTop: true
    property bool rimBottom: true
    property bool rimLeft: true
    property bool rimRight: true
    property bool sheen: true
    property bool active: true // e.g. false while the panel has no background
    // White highlights read stronger on a light panel, so tone them down there
    property real strength: Appearance.m3colors.darkmode ? 1.0 : 0.75
    // A faint dark hairline outside the light rim, so the edge still reads over a bright background
    property real outlineOpacity: Appearance.m3colors.darkmode ? 0.30 : 0.12
    readonly property real hideOffset: radius + rimWidth * 2

    visible: active && Config.options.appearance.transparency.enable
        && (Config.options.appearance.transparency.glassRim ?? true)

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

        Rectangle {
            id: rimLight
            anchors.fill: parent
            visible: false
            layer.enabled: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.60 * root.strength) }
                GradientStop { position: 0.18; color: Qt.rgba(1, 1, 1, 0.30 * root.strength) }
                GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.10 * root.strength) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.32 * root.strength) }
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
            // Keep only where the ring is drawn; the small spread keeps its antialiased edge soft
            maskThresholdMin: 0.1
            maskSpreadAtMin: 0.2
        }
    }
}
