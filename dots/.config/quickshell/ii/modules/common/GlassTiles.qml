import QtQuick
import Quickshell
pragma Singleton

/**
 * The glass tiles on screen, by window. A window with glass tiles turns this list into its
 * blur region (GlassTileRegion), and the compositor bends and blurs each tile live (mango
 * layer_rule blur_lens). Tiles add and remove themselves (GlassTile.qml).
 */
Singleton {
    id: root
    property var tiles: [] // { window, body }

    function add(window, body) {
        if (!window || !body || tiles.some(t => t.body === body))
            return;
        tiles = tiles.concat([{ window: window, body: body }]);
    }
    function remove(body) {
        if (tiles.some(t => t.body === body))
            tiles = tiles.filter(t => t.body !== body);
    }
    function bodiesFor(window) {
        return tiles.filter(t => t.window === window).map(t => t.body);
    }
}
