pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.modules.compat

/**
 * mango port of upstream's "Configs Hyprland" service.
 *
 * Upstream writes Hyprland keywords into a Lua overrides file. mango has no such thing,
 * so the Hyprland keys ii toggles become runtime `setoption` dispatches, and the
 * overrides are kept in memory (they don't survive a mango reload or relogin). Keys with
 * no mango equivalent are remembered (so toggles show the right state) but otherwise
 * ignored. Resetting a key that changed something runs `reload_config`, which restores
 * ~/.config/mango, then re-applies the remaining overrides.
 */
Singleton {
    id: root

    signal reloaded()

    // key -> value currently overridden by the shell
    property var overrides: ({})

    // Values Hyprland would report when nothing is overridden (for HyprlandConfigOption)
    readonly property var defaults: ({
        "animations:enabled": 1,
        "decoration:blur:enabled": 1,
        "decoration:shadow:enabled": 1,
        "general:allow_tearing": 0
    })

    function _bool(v) {
        return !(v === 0 || v === "0" || v === false || v === "false" || v === "no");
    }

    // mango: Hyprland key -> list of "setoption,<key>,<value>" dispatches
    function translateMango(key, value) {
        const b = root._bool(value) ? 1 : 0;
        switch (key) {
        case "general:gaps_in":
            return [`setoption,gap_inner_horizontal,${parseInt(value)}`, `setoption,gap_inner_vertical,${parseInt(value)}`];
        case "general:gaps_out":
            return [`setoption,gap_outer_horizontal,${parseInt(value)}`, `setoption,gap_outer_vertical,${parseInt(value)}`];
        case "general:border_size":
            return [`setoption,border_px,${parseInt(value)}`];
        case "decoration:rounding":
            return [`setoption,border_radius,${parseInt(value)}`];
        case "decoration:blur:enabled":
            return [`setoption,blur,${b}`];
        case "decoration:shadow:enabled":
            return [`setoption,shadows,${b}`];
        case "animations:enabled":
            return [`setoption,animations,${b}`];
        case "general:allow_tearing":
            return [`setoption,allow_tearing,${b}`];
        default:
            return [];
        }
    }

    function _changes(key, value) {
        return root.translateMango(key, value).length > 0;
    }

    function valueOf(key) {
        return (key in root.overrides) ? root.overrides[key] : (root.defaults[key] ?? null);
    }

    function isSet(key) {
        return key in root.overrides;
    }

    function _apply(entries) {
        for (let key in entries)
            root.translateMango(key, entries[key]).forEach(d => Mango.dispatch(d));
    }

    function set(key: string, value: var) {
        let e = {};
        e[key] = value;
        root.setMany(e);
    }

    function setMany(entries: var) {
        let next = Object.assign({}, root.overrides);
        for (let key in entries)
            next[key] = entries[key];
        root.overrides = next;
        root._apply(entries);
        root.reloaded();
    }

    function reset(key: string) {
        root.resetMany([key]);
    }

    function resetMany(keys: list<string>) {
        let next = Object.assign({}, root.overrides);
        let needReload = false;
        for (let i = 0; i < keys.length; i++) {
            if (keys[i] in next && root._changes(keys[i], next[keys[i]]))
                needReload = true;
            delete next[keys[i]];
        }
        root.overrides = next;
        if (needReload) {
            Hyprland.reloadCompositor();
            reapplyTimer.restart();
        } else {
            root.reloaded();
        }
    }

    Timer {
        id: reapplyTimer
        interval: 300
        onTriggered: {
            root._apply(root.overrides);
            root.reloaded();
        }
    }
}
