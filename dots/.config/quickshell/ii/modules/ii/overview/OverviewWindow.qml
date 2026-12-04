pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

Item { // Window
    id: root
    property var toplevel
    property var windowData
    property var monitorData
    property var scale
    property bool restrictToWorkspace: true
    property real widthRatio: {
        const widgetWidth = widgetMonitor.transform & 1 ? widgetMonitor.height : widgetMonitor.width;
        const monitorWidth = monitorData.transform & 1 ? monitorData.height : monitorData.width;
        return (widgetWidth * monitorData.scale) / (monitorWidth * widgetMonitor.scale);
    }
    property real heightRatio: {
        const widgetHeight = widgetMonitor.transform & 1 ? widgetMonitor.width : widgetMonitor.height;
        const monitorHeight = monitorData.transform & 1 ? monitorData.width : monitorData.height;
        return (widgetHeight * monitorData.scale) / (monitorHeight * widgetMonitor.scale);
    }
    // Where the window really is within its workspace cell (mango 12/04): may be negative or past
    // the cell, e.g. scroller windows scrolled off screen. Upstream clamped to 0, which piled
    // off-screen windows on top of the visible ones. Now the preview shows only the part that is
    // on screen, so a cell looks like the workspace does (like mango's own overview).
    readonly property real rawX: (windowData?.at[0] - (monitorData?.x ?? 0) - monitorData?.reserved[0]) * widthRatio * root.scale
    readonly property real rawY: (windowData?.at[1] - (monitorData?.y ?? 0) - monitorData?.reserved[1]) * heightRatio * root.scale
    property real cellWidth: 0 // 0 = don't clip on that axis
    property real cellHeight: 0
    readonly property real clipLeft: Math.max(0, -rawX)
    readonly property real clipTop: Math.max(0, -rawY)
    readonly property real clipRight: cellWidth > 0 ? Math.max(0, rawX + targetWindowWidth - cellWidth) : 0
    readonly property real clipBottom: cellHeight > 0 ? Math.max(0, rawY + targetWindowHeight - cellHeight) : 0
    readonly property real visibleWidth: Math.max(0, targetWindowWidth - clipLeft - clipRight)
    readonly property real visibleHeight: Math.max(0, targetWindowHeight - clipTop - clipBottom)
    property real initX: rawX + clipLeft + xOffset
    property real initY: rawY + clipTop + yOffset
    property real xOffset: 0
    property real yOffset: 0
    property var widgetMonitor
    property int widgetMonitorId: widgetMonitor.id

    property var targetWindowWidth: windowData?.size[0] * scale * widthRatio
    property var targetWindowHeight: windowData?.size[1] * scale * heightRatio
    property bool hovered: false
    property bool pressed: false

    property bool centerIcons: Config.options.overview.centerIcons
    property real iconGapRatio: 0.06
    property real iconToWindowRatio: centerIcons ? 0.35 : 0.15
    property real xwaylandIndicatorToIconRatio: 0.35
    property real iconToWindowRatioCompact: 0.6
    property string iconPath: Quickshell.iconPath(AppSearch.guessIcon(windowData?.class), "image-missing")
    property bool compactMode: Appearance.font.pixelSize.smaller * 4 > visibleHeight || Appearance.font.pixelSize.smaller * 4 > visibleWidth

    property bool indicateXWayland: windowData?.xwayland ?? false

    x: initX
    y: initY
    width: visibleWidth
    height: visibleHeight
    visible: visibleWidth > 0 && visibleHeight > 0
    opacity: windowData.monitor == widgetMonitorId ? 1 : 0.4

    property real topLeftRadius
    property real topRightRadius
    property real bottomLeftRadius
    property real bottomRightRadius

    // mango-style zoom (12/04): the zoomed workspace's windows grow to full screen, so render
    // their rounded-corner layer at the real window size instead of the thumbnail size
    property bool fullResolution: false
    property real dim: 0 // black overlay, mango's workspace_overview_unfocused_dim_opacity
    property bool showIcon: true
    property color frameColor: ColorUtils.transparentize(Appearance.m3colors.m3outline, 0.88)
    property real frameWidth: 1
    property real chromeOpacity: 1 // icon + overlay; faded while zoomed in so the cell looks like the desktop
    layer.enabled: true
    layer.textureSize: fullResolution
        ? Qt.size(Math.ceil(width / root.scale * (monitorData?.scale ?? 1)), Math.ceil(height / root.scale * (monitorData?.scale ?? 1)))
        : Qt.size(0, 0)
    layer.smooth: true
    layer.effect: OpacityMask {
        maskSource: Rectangle {
            width: root.width
            height: root.height
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomRightRadius: root.bottomRightRadius
            bottomLeftRadius: root.bottomLeftRadius
        }
    }

    Behavior on x {
        animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
    }
    Behavior on y {
        animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
    }
    Behavior on width {
        animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
    }
    Behavior on height {
        animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
    }

    ScreencopyView {
        id: windowPreview
        // The whole window, shifted so only its on-screen part falls inside (the layer clips)
        x: -root.clipLeft
        y: -root.clipTop
        width: root.targetWindowWidth
        height: root.targetWindowHeight
        // Not gated on overviewOpen: the preview has to stay up while the close zoom runs
        // (the overview Loader unloads these once the zoom is done)
        captureSource: root.toplevel
        live: true

        Rectangle {
            x: root.clipLeft
            y: root.clipTop
            width: root.width
            height: root.height
            color: "black"
            opacity: root.dim
            visible: opacity > 0
        }

        // Color overlay for interactions
        Rectangle {
            x: root.clipLeft
            y: root.clipTop
            width: root.width
            height: root.height
            opacity: root.chromeOpacity
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomRightRadius: root.bottomRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            color: pressed ? ColorUtils.transparentize(Appearance.colors.colLayer2Active, 0.5) : 
                hovered ? ColorUtils.transparentize(Appearance.colors.colLayer2Hover, 0.7) : 
                ColorUtils.transparentize(Appearance.colors.colLayer2)
        }

        Rectangle { // Window border (not faded: it stands in for the compositor's own border)
            x: root.clipLeft
            y: root.clipTop
            width: root.width
            height: root.height
            color: "transparent"
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomRightRadius: root.bottomRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            border.color: root.frameColor
            border.width: root.frameWidth
        }

        Item { // fades the icon with the zoom (StyledImage animates its own opacity)
            x: root.clipLeft
            y: root.clipTop
            width: root.width
            height: root.height
            opacity: root.chromeOpacity
            visible: opacity > 0 && root.showIcon
            StyledImage {
                id: windowIcon
                property real baseSize: Math.min(root.visibleWidth, root.visibleHeight)
                anchors {
                    top: root.centerIcons ? undefined : parent.top
                    left: root.centerIcons ? undefined : parent.left
                    centerIn: root.centerIcons ? parent : undefined
                    margins: baseSize * root.iconGapRatio
                }
                property var iconSize: {
                    // console.log("-=-=-", root.toplevel.title, "-=-=-")
                    // console.log("Target window size:", targetWindowWidth, targetWindowHeight)
                    // console.log("Icon ratio:", root.compactMode ? root.iconToWindowRatioCompact : root.iconToWindowRatio)
                    // console.log("Scale:", root.monitorData.scale)
                    // console.log("Final:", Math.min(targetWindowWidth, targetWindowHeight) * (root.compactMode ? root.iconToWindowRatioCompact : root.iconToWindowRatio) / root.monitorData.scale)
                    return baseSize * (root.compactMode ? root.iconToWindowRatioCompact : root.iconToWindowRatio);
                }
                mipmap: true
                Layout.alignment: Qt.AlignHCenter
                source: root.iconPath
                width: iconSize
                height: iconSize

                Behavior on width {
                    animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
                }
                Behavior on height {
                    animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
                }
            }
        }
    }
}
