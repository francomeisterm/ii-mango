pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

MouseArea {
    id: root
    required property SystemTrayItem item
    property bool targetMenuOpen: false

    signal menuOpened(qsWindow: var)
    signal menuClosed()

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    implicitWidth: 20
    implicitHeight: 20
    onPressed: (event) => {
        switch (event.button) {
        case Qt.LeftButton:
            item.activate();
            break;
        case Qt.RightButton:
            if (item.hasMenu)
                if (menu.active && menu.item && typeof menu.item.close === "function")
                    menu.item.close();
                else 
                    menu.open();
            break;
        }
        event.accepted = true;
    }
    onEntered: {
        tooltip.text = TrayService.getTooltipForItem(root.item);
    }

    Loader {
        id: menu
        function open() {
            menu.active = true;
        }
        active: false
        sourceComponent: SysTrayMenu {
            id: trayMenu
            Component.onCompleted: this.open();
            trayItemMenuHandle: root.item.menu
            trayItemId: root.item.id
            anchor {
                window: root.QsWindow.window
                // Hug: anchor to the whole bar height under the icon, so the menu starts at the bar's edge
                item: trayMenu.hug ? null : root
                rect: {
                    if (!trayMenu.hug) return Qt.rect(0, 0, root.width, root.height);
                    const p = root.mapToItem(null, 0, 0);
                    return Qt.rect(p.x, 0, root.width, Appearance.sizes.barHeight);
                }
                gravity: Config.options.bar.vertical
                    ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                    : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
                edges: Config.options.bar.vertical
                    ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                    : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
            }
            onMenuOpened: (window) => root.menuOpened(window);
            onMenuClosed: {
                root.menuClosed();
                menu.active = false;
            }
        }
    }

    IconImage {
        id: trayIcon
        visible: !root.monochrome
        // Theme names come as image://icon/<name>; ones with a custom path are left alone
        source: {
            const icon = String(root.item.icon);
            const name = icon.match(/^image:\/\/icon\/([^?]+)$/)?.[1];
            return name ? Quickshell.iconPath(name, "image-missing") : icon;
        }
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
    }

    readonly property bool monochrome: Config.options.tray.monochromeIcons
        && !Config.options.tray.colorIconIds.some(id => {
            // Id or title: Electron apps (Vesktop) register a generic id
            const want = id.toLowerCase();
            return (root.item.id ?? "").toLowerCase().includes(want) || (root.item.title ?? "").toLowerCase().includes(want);
        })
    Loader {
        active: root.monochrome
        anchors.fill: trayIcon
        sourceComponent: Item {
            Desaturate {
                id: desaturatedIcon
                visible: false // There's already color overlay
                anchors.fill: parent
                source: trayIcon
                desaturation: 0.8 // 1.0 means fully grayscale
            }
            // Template icon, like the macOS menu bar: the icon's shape in the bar's text colour.
            // Only tinting it kept white icons white, which vanish on a light bar.
            ColorOverlay {
                anchors.fill: desaturatedIcon
                source: desaturatedIcon
                color: Appearance.colors.colOnLayer0
            }
        }
    }

    PopupToolTip {
        id: tooltip
        extraVisibleCondition: root.containsMouse
        alternativeVisibleCondition: extraVisibleCondition
        anchorEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top
    }

}
