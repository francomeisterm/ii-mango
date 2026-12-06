pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.compat

/**
 * Keybinds for the cheatsheet, from mango's config (parsed by the compat Mango
 * singleton, with source= files inlined) instead of `hyprctl binds -j`:
 * `bind[flags]=MODS,KEY,FUNC,ARGS`. Category = the nearest preceding "### Heading"
 * comment, text = a "#! text" comment directly above the bind. Release binds (bindr)
 * and binds of other key_modes are left out.
 *
 * Output objects mimic hyprctl's: { key, modmask, description: "Category: text" }.
 */
Singleton {
    id: root
    property var keybinds: []
    property var keybindCategories: []

    // Hyprland modmask bits, as CheatsheetKeybindsCategory decodes them
    readonly property var modBits: ({
        "shift": 1, "lock": 2, "caps": 2, "ctrl": 4, "control": 4,
        "alt": 8, "mod1": 8, "mod2": 16, "mod3": 32,
        "mod4": 64, "super": 64, "logo": 64, "mod5": 128
    })

    function _setKeybinds(list) {
        root.keybinds = list;
        var groups = [];
        for (var i = 0; i < list.length; i++) {
            var bind = list[i].description;
            var group = bind.substring(0, bind.indexOf(":"));
            if (!groups.includes(group) && group.length > 0)
                groups.push(group);
        }
        root.keybindCategories = groups;
    }

    function fromMango(binds) {
        return binds.filter(b => !b.flags.includes("r") && (b.mode === "default" || b.mode === "common")).map(b => {
            let modmask = 0;
            b.mods.forEach(p => modmask |= (root.modBits[p] ?? 0));
            const text = b.desc;
            return {
                key: b.key,
                modmask: modmask,
                description: text.length === 0 ? "" : (b.category.length > 0 ? `${b.category}: ${text}` : text),
                dispatcher: b.func,
                arg: b.args
            };
        });
    }

    // Re-read mango's config whenever the cheatsheet opens (mango has no reload event)
    function reload() {
        Mango.reloadConfig();
    }

    Component.onCompleted: root._setKeybinds(root.fromMango(Mango.binds))

    Connections {
        target: Mango
        function onBindsChanged() {
            root._setKeybinds(root.fromMango(Mango.binds));
        }
    }
}
