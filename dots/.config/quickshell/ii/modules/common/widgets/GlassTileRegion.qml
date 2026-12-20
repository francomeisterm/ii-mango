import QtQuick
import Quickshell
import qs.modules.common

/**
 * Blur region of a window's glass tiles: one rounded region per tile body, for
 * `BackgroundEffect.blurRegion`. Tiles that touch become one lens in mango, so keep them apart
 * (GlassTile.minGap).
 */
Region {
    id: root
    required property var window
    property bool active: true
    regions: {
        const list = [];
        for (let i = 0; i < tileRegions.count; i++)
            list.push(tileRegions.objectAt(i));
        return list;
    }
    property Instantiator _tileRegions: Instantiator {
        id: tileRegions
        model: root.active ? GlassTiles.bodiesFor(root.window) : []
        delegate: SquircleRegion {
            required property var modelData
            target: modelData
        }
    }
}
