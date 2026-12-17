import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.common.functions

RippleButton {
    id: button

    property string buttonIcon
    property string buttonText
    property bool keyboardDown: false
    property real size: 120

    // Liquid glass (set by the session window): a live GlassTile behind a clear background, one
    // fixed radius, the accent only on the selected button; hover shows the tile's glint
    readonly property bool glassTile: button.QsWindow.window?.glassTiles ?? false
    readonly property bool selected: button.focus || button.keyboardDown

    buttonRadius: glassTile ? Appearance.rounding.verylarge
        : (button.focus || button.down) ? size / 2 : Appearance.rounding.verylarge
    colBackground: glassTile ? "transparent"
        : button.keyboardDown ? Appearance.colors.colSecondaryContainerActive :
        button.focus ? Appearance.colors.colPrimary :
        Appearance.colors.colSecondaryContainer
    colBackgroundHover: glassTile ? "transparent" : Appearance.colors.colPrimary
    colRipple: glassTile ? ColorUtils.transparentize(colText, 0.85) : Appearance.colors.colPrimaryActive
    property color colText: (glassTile ? button.selected : (button.down || button.keyboardDown || button.focus || button.hovered)) ?
        Appearance.m3colors.m3onPrimary : Appearance.colors.colOnLayer0

    GlassTile {
        z: -2
        visible: button.glassTile
        anchors.fill: parent
        radius: button.buttonRadius
        tappable: false
        pressed: button.down || button.keyboardDown
        tint: button.selected ? ColorUtils.transparentize(Appearance.colors.colPrimary, 0.2)
            : (Appearance.m3colors.darkmode ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.16))
        Behavior on tint {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }

    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
    background.implicitHeight: size
    background.implicitWidth: size

    Behavior on buttonRadius {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            keyboardDown = true
            button.clicked()
            event.accepted = true;
        }
    }
    Keys.onReleased: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            keyboardDown = false
            event.accepted = true;
        }
    }

    contentItem: MaterialSymbol {
        id: icon
        anchors.fill: parent
        color: button.colText
        horizontalAlignment: Text.AlignHCenter
        iconSize: 45
        text: buttonIcon
    }

    StyledToolTip {
        text: buttonText
    }

}
