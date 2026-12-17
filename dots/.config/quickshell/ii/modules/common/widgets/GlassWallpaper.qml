import QtQuick
import qs.modules.common

// The picture a LiquidGlass on the bar refracts: the wallpaper laid out the way ii's
// Background draws it (cover the output, zoomed by parallax.workspaceZoom, centred), so it
// follows wallpaper changes and needs no capture. `exact` is false when the Background would
// place it elsewhere (workspace or sidebar parallax): use the plain fill then.
Item {
    id: root

    required property var screen
    property real texScale: 1

    readonly property var bg: Config.options.background
    readonly property bool isVideo: /\.(mp4|webm|mkv|avi|mov)$/i.test(bg.wallpaperPath)
    readonly property string path: isVideo ? bg.thumbnailPath : bg.wallpaperPath
    readonly property bool exact: !bg.parallax.enableWorkspace && !bg.parallax.enableSidebar
    readonly property bool ready: image.status === Image.Ready
    readonly property var backdrop: ({
            texture: tex,
            ready: root.ready,
            width: picture.width,
            height: picture.height,
            texScale: root.texScale
        })

    Item {
        id: picture
        width: root.screen?.width ?? 0
        height: root.screen?.height ?? 0
        visible: false
        Image {
            id: image
            anchors.fill: parent
            scale: root.bg.parallax.workspaceZoom
            fillMode: Image.PreserveAspectCrop
            source: root.path !== "" ? (root.path.startsWith("file://") ? root.path : "file://" + root.path) : ""
            sourceSize: Qt.size(picture.width * root.texScale * scale, picture.height * root.texScale * scale)
            asynchronous: true
            cache: false
            smooth: true
        }
    }
    ShaderEffectSource {
        id: tex
        width: picture.width
        height: picture.height
        sourceItem: picture
        hideSource: true
        visible: false
        mipmap: true
        smooth: true
    }
}
