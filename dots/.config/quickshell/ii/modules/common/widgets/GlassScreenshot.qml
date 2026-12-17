import QtQuick
import Quickshell
import Quickshell.Wayland

// The picture a LiquidGlass on a popup panel refracts: one screenshot of the whole output.
// start() it on every open while the panel window is still unmapped, so the panel is never
// in its own picture, and map the window once `done` (the shot arrived, or 250 ms passed
// without one: the panel then shows its plain fill). stop() once the window is unmapped: an
// open capture keeps fullscreen games off direct scanout. Never live: the glass would
// capture itself.
Item {
    id: root

    required property var screen
    property real texScale: 1

    readonly property bool hasContent: shot.hasContent
    property bool done: false
    readonly property var backdrop: ({
            texture: tex,
            ready: shot.hasContent,
            width: picture.width,
            height: picture.height,
            texScale: root.texScale
        })

    function start() {
        done = false;
        shot.captureSource = null; // ends the old capture, hasContent -> false
        shot.captureSource = root.screen; // a new one: one full frame
        timeout.restart();
    }
    // The output went away (monitor off or unplugged): drop the capture with it
    onScreenChanged: if (!screen) stop()
    function stop() {
        timeout.stop();
        shot.captureSource = null;
        done = false;
    }

    Timer {
        id: timeout
        interval: 250
        onTriggered: root.done = true
    }

    Item {
        id: picture
        width: root.screen?.width ?? 0
        height: root.screen?.height ?? 0
        visible: false
        ScreencopyView {
            id: shot
            anchors.fill: parent
            live: false
            onHasContentChanged: {
                if (hasContent && timeout.running) {
                    timeout.stop();
                    root.done = true;
                }
            }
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
