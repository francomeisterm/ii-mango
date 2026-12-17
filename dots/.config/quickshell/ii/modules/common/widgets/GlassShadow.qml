import QtQuick
import QtQuick.Effects
import qs.modules.common

/**
 * StyledRectangularShadow for a translucent (glass) surface: the shadow is cut out under the
 * surface, so it only falls outside its edge instead of showing through the glass as a dark
 * patch. Put it as a sibling of the target, before it. Falls back to the plain shadow while
 * transparency is off.
 */
Item {
    id: root
    required property Item target
    property real pad: Appearance.sizes.elevationMargin * 2 + 4
    readonly property bool glass: Config.options.appearance.transparency.enable

    Item {
        x: root.target.x - root.pad
        y: root.target.y - root.pad
        width: root.target.width + root.pad * 2
        height: root.target.height + root.pad * 2

        Item { // Stands in for the target, which isn't a sibling of the shadows here
            id: proxy
            x: root.pad
            y: root.pad
            width: root.target.width
            height: root.target.height
            property real radius: root.target.radius ?? 0
        }
        StyledRectangularShadow {
            target: proxy
            visible: !root.glass
        }

        Item {
            id: shadowSource
            anchors.fill: parent
            visible: false
            layer.enabled: root.glass
            Item {
                id: layerProxy
                x: root.pad
                y: root.pad
                width: root.target.width
                height: root.target.height
                property real radius: root.target.radius ?? 0
            }
            StyledRectangularShadow {
                target: layerProxy
                cached: false
            }
        }
        Item {
            id: cutout
            anchors.fill: parent
            visible: false
            layer.enabled: root.glass
            Rectangle {
                x: root.pad
                y: root.pad
                width: root.target.width
                height: root.target.height
                radius: root.target.radius ?? 0
                color: "white"
                antialiasing: true
            }
        }
        MultiEffect {
            anchors.fill: parent
            visible: root.glass
            source: shadowSource
            maskEnabled: true
            maskInverted: true
            maskSource: cutout
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.5
        }
    }
}
