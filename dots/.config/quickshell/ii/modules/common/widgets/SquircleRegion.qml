import QtQuick
import Quickshell
import "GlassShape.js" as GlassShape

/**
 * Blur region of one glass tile body with continuous corners (see GlassShape.js), as rows of
 * rectangles: mango reads the rows back to shape its lens the same way. Follows the target like
 * BlurRegion does (walks the parents for its window position).
 */
Region {
    id: root
    property Item target: null
    readonly property bool shown: target !== null && target.visible
    readonly property point origin: {
        let px = 0, py = 0;
        for (let i = root.target; i && i.parent; i = i.parent) {
            px += i.x;
            py += i.y;
        }
        return Qt.point(px, py);
    }
    readonly property var parts: shown ? GlassShape.rects(Math.round(origin.x), Math.round(origin.y),
        Math.ceil(target.width), Math.ceil(target.height), target.radius ?? 0) : []
    // The region's own rectangle is empty; the parts are its child regions
    width: 0
    height: 0
    regions: {
        const list = [];
        for (let i = 0; i < partRegions.count; i++)
            list.push(partRegions.objectAt(i));
        return list;
    }
    property Instantiator _partRegions: Instantiator {
        id: partRegions
        model: root.parts.length
        delegate: Region {
            required property int index
            readonly property var part: root.parts[index] ?? { x: 0, y: 0, w: 0, h: 0 }
            x: part.x
            y: part.y
            width: part.w
            height: part.h
        }
    }
}
