import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Qt.labs.synchronizer
import Quickshell

Item {
    id: root
    required property var scopeRoot
    // On liquid glass (set by SidebarLeft.qml), text stays off the clear bevel at the edge
    property bool liquidGlass: false
    property int sidebarPadding: 10
    // Glass tiles (read off the window it sits in: the docked sidebar, not the detached window):
    // no slab; the tab bar and one content card shared by the pages are tiles here, the pages
    // add their own (status, suggestions, input) while current
    readonly property bool glassTiles: root.QsWindow.window?.glassTiles ?? false
    readonly property int edgePadding: glassTiles ? 0 : liquidGlass ? Appearance.liquidGlassTextInset : sidebarPadding
    anchors.fill: parent
    property bool aiChatEnabled: Config.options.policies.ai !== 0
    property bool translatorEnabled: Config.options.sidebar.translator.enable
    property bool animeEnabled: Config.options.policies.weeb !== 0
    property bool animeCloset: Config.options.policies.weeb === 2
    property var tabButtonList: [
        ...(root.aiChatEnabled ? [{"icon": "neurology", "name": Translation.tr("Intelligence")}] : []),
        ...(root.translatorEnabled ? [{"icon": "translate", "name": Translation.tr("Translator")}] : []),
        ...((root.animeEnabled && !root.animeCloset) ? [{"icon": "bookmark_heart", "name": Translation.tr("Anime")}] : [])
    ]
    property int tabCount: swipeView.count

    property var pages: ({})
    function page(name, component) {
        if (!root.pages[name])
            root.pages[name] = component.createObject(root);
        return root.pages[name];
    }

    function focusActiveItem() {
        swipeView.currentItem.forceActiveFocus()
    }

    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.ControlModifier) {
            if (event.key === Qt.Key_PageDown) {
                swipeView.incrementCurrentIndex()
                event.accepted = true;
            }
            else if (event.key === Qt.Key_PageUp) {
                swipeView.decrementCurrentIndex()
                event.accepted = true;
            }
        }
    }

    // Where `item` sits inside `ancestor` (re-evaluated when any step moves)
    function offsetIn(item, ancestor) {
        let x = 0, y = 0;
        for (let i = item; i && i !== ancestor; i = i.parent) {
            x += i.x;
            y += i.y;
        }
        return Qt.point(x, y);
    }

    GlassTile { // Glass tiles: the tab bar
        visible: root.glassTiles && tabToolbar.visible
        interactive: false
        x: contentLayout.x + tabToolbar.x
        y: contentLayout.y + tabToolbar.y
        width: tabToolbar.width
        height: tabToolbar.height
        radius: height / 2
    }

    GlassTile { // Glass tiles: the content card, shared by the pages. Outside the SwipeView, so
        // only the content swipes: it covers the current page's glassCard, or shrinks to its
        // glassFit (the empty state's icon and text). Animates its real geometry, never scale.
        id: cardTile
        readonly property Item page: swipeView.currentItem
        readonly property Item area: page?.glassFit ?? page?.glassCard ?? null
        readonly property real pad: page?.glassFit ? 24 : 0
        readonly property point at: area ? root.offsetIn(area, page) : Qt.point(0, 0)
        visible: root.glassTiles && area !== null
        interactive: false
        radius: 24
        // Animate only when the card changes shape (tab switch, empty state <-> content), so it
        // tracks the window width live (Ctrl+O) instead of lagging behind it
        property bool morph: false
        onAreaChanged: { morph = true; morphTimer.restart(); }
        Timer { id: morphTimer; interval: 700; onTriggered: cardTile.morph = false }
        x: contentLayout.x + cardFrame.x + swipeView.x + at.x - pad
        y: contentLayout.y + cardFrame.y + swipeView.y + at.y - pad
        width: (area?.width ?? 0) + pad * 2
        height: (area?.height ?? 0) + pad * 2
        Behavior on x { enabled: cardTile.visible && cardTile.morph; animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }
        Behavior on y { enabled: cardTile.visible && cardTile.morph; animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }
        Behavior on width { enabled: cardTile.visible && cardTile.morph; animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }
        Behavior on height { enabled: cardTile.visible && cardTile.morph; animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }
    }

    ColumnLayout {
        id: contentLayout
        anchors {
            fill: parent
            margins: root.edgePadding
        }
        spacing: sidebarPadding

        Toolbar {
            id: tabToolbar
            visible: tabButtonList.length > 0
            Layout.alignment: Qt.AlignHCenter
            enableShadow: false
            colBackground: root.glassTiles ? "transparent" : Appearance.m3colors.m3surfaceContainer
            ToolbarTabBar {
                id: tabBar
                Layout.alignment: Qt.AlignHCenter
                tabButtonList: root.tabButtonList
                currentIndex: swipeView.currentIndex
            }
        }

        Rectangle {
            id: cardFrame
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: swipeView.implicitWidth
            implicitHeight: swipeView.implicitHeight
            radius: Appearance.rounding.normal
            color: root.glassTiles ? "transparent" : Appearance.colors.colLayer1

            SwipeView { // Content pages
                id: swipeView
                anchors.fill: parent
                spacing: 10
                currentIndex: tabBar.currentIndex

                clip: true
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: swipeView.width
                        height: swipeView.height
                        radius: Appearance.rounding.small
                    }
                }

                // Each page is made once and kept: rebuilding them whenever this list re-evaluates
                // (config load, policy change) destroyed pages under live bindings ("commandPrefix
                // of null") and lost their state
                contentChildren: [
                    ...(root.aiChatEnabled ? [root.page("aiChat", aiChat)] : []),
                    ...(root.translatorEnabled ? [root.page("translator", translator)] : []),
                    ...((root.tabButtonList.length === 0 || (!root.aiChatEnabled && !root.translatorEnabled && root.animeCloset)) ? [root.page("placeholder", placeholder)] : []),
                    ...(root.animeEnabled ? [root.page("anime", anime)] : []),
                ]
            }
        }

        Component {
            id: aiChat
            AiChat {}
        }
        Component {
            id: translator
            Translator {}
        }
        Component {
            id: anime
            Anime {}
        }
        Component {
            id: placeholder
            Item {
                StyledText {
                    anchors.centerIn: parent
                    text: root.animeCloset ? Translation.tr("Nothing") : Translation.tr("Enjoy your empty sidebar...")
                    color: Appearance.colors.colSubtext
                }
            }
        }
    }
}