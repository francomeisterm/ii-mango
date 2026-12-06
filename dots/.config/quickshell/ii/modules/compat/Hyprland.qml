pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.I3

/**
 * Scroll (sway IPC) / mango stand-in for the Quickshell.Hyprland singleton.
 *
 * Backend: mango when MANGO_INSTANCE_SIGNATURE is set, else Scroll. Under mango the
 * state comes from the Mango singleton (mango IPC watch streams) and is reshaped into
 * the same sway-like snapshots, so HyprlandData and the bar work unchanged; tags are the
 * workspaces (tag N = workspace N), named scratchpads and mango's special tag are the
 * special workspaces.
 *
 * Exposes the subset of the Hyprland API that ii uses, with Hyprland's semantics:
 * workspace `id` is the workspace NUMBER (not the sway con id), monitors have `id`,
 * `name` and `activeWorkspace`. Every refresh replaces the snapshot objects, so
 * bindings that read them re-evaluate.
 *
 * Raw state (sway JSON) is kept in `swayWorkspaces`, `swayOutputs` and `swayTree`
 * for HyprlandData, which turns it into hyprctl-shaped JSON.
 */
Singleton {
    id: root

    readonly property bool isMango: Mango.active
    readonly property string compositorName: isMango ? "Mango" : "Scroll"
    // How many numbered workspaces the compositor has (0 = no limit). mango: tag_num.
    readonly property int workspaceCount: isMango ? Mango.tagCount : 0

    // sway IPC snapshots (under mango: synthesized from mango's JSON, same shape)
    property var swayWorkspaces: []
    property var swayOutputs: []
    property var swayTree: null

    // Hyprland-like snapshots
    property var monitorList: []
    property var focusedMonitor: null
    property var focusedWorkspace: null
    property QtObject workspaces: QtObject {
        property var values: []
    }

    signal rawEvent(var event)

    function monitorFor(screen) {
        if (!screen)
            return null;
        return root.monitorList.find(m => m.name === screen.name) ?? null;
    }

    function refresh() {
        refreshTimer.restart();
    }

    // ---- Dispatch: translate the hl.dsp.* Lua strings ii uses into sway commands ----

    function _target(win) {
        // "address:0x<con id>" -> [con_id=<id>]
        const m = /address:0x([0-9a-fA-F]+)/.exec(win ?? "");
        return m ? `[con_id=${parseInt(m[1], 16)}] ` : "";
    }

    function _wsArg(ws) {
        const s = String(ws).trim().replace(/^"|"$/g, "").trim();  // "2 }" used to give workspace "2 "
        // Hyprland's r±1 is numeric (and creates the workspace), unlike sway's next/prev
        const rel = /^[re]?([+-]\d+)$/.exec(s);
        if (rel) {
            const cur = root.focusedWorkspace?.id ?? root.focusedMonitor?.activeWorkspace?.id ?? 1;
            return `number ${Math.max(1, cur + parseInt(rel[1]))}`;
        }
        if (/^-?\d+$/.test(s))
            return `number ${s}`;
        return `"${s}"`;
    }

    function translate(cmd) {
        let m;
        if ((m = /hl\.dsp\.focus\(\{\s*workspace\s*=\s*("?[^,}"]+"?)\s*\}\)/.exec(cmd)))
            return `workspace ${_wsArg(m[1])}`;
        if ((m = /hl\.dsp\.focus\(\{\s*window\s*=\s*"([^"]+)"\s*\}\)/.exec(cmd)))
            return `${_target(m[1])}focus`;
        if ((m = /hl\.dsp\.window\.close\(\{\s*window\s*=\s*"([^"]+)"\s*\}\)/.exec(cmd)))
            return `${_target(m[1])}kill`;
        if ((m = /hl\.dsp\.window\.pin\(\{\s*window\s*=\s*"([^"]+)"\s*\}\)/.exec(cmd)))
            return `${_target(m[1])}sticky toggle`;
        if ((m = /hl\.dsp\.window\.move\(\{\s*workspace\s*=\s*([^,]+),.*window\s*=\s*"([^"]+)"/.exec(cmd)))
            return `${_target(m[2])}move container to workspace ${_wsArg(m[1].trim())}`;
        if ((m = /hl\.dsp\.window\.move\(\{\s*x\s*=\s*"([\d.]+)",\s*y\s*=\s*"([\d.]+)",.*window\s*=\s*"([^"]+)"/.exec(cmd)))
            return `${_target(m[3])}move position ${Math.round(parseFloat(m[1]))} ${Math.round(parseFloat(m[2]))}`;
        if (/hl\.dsp\.workspace\.toggle_special/.test(cmd))
            return "exec ~/.config/scroll/scripts/special-ws.sh toggle"; // caelestia-style special workspace
        if ((m = /hl\.dsp\.global\("quickshell:([^"]+)"\)/.exec(cmd))) {
            GlobalShortcutRegistry.trigger(m[1]);
            return "";
        }
        if (/hl\.config\(/.test(cmd))
            return ""; // Hyprland options (cursor warps etc.) have no Scroll equivalent
        return cmd; // assume it's already a sway command
    }

    function dispatch(cmd) {
        if (root.isMango) {
            root.translateMango(cmd).forEach(d => Mango.dispatch(d.cmd, d.client));
            return;
        }
        const swayCmd = root.translate(cmd);
        if (swayCmd.length === 0)
            return;
        I3.dispatch(swayCmd);
    }

    // ---- mango ----

    function _mangoId(win) {
        // "address:0x<mango client id>"
        const m = /address:0x([0-9a-fA-F]+)/.exec(win ?? "");
        return m ? parseInt(m[1], 16) : -1;
    }

    // Workspace argument -> tag number (1..tag_num), or -1
    function _mangoTag(ws) {
        const s = String(ws).trim().replace(/^"|"$/g, "").trim();
        let n = -1;
        const rel = /^[re]?([+-]\d+)$/.exec(s);
        if (rel) {
            const cur = root.focusedWorkspace?.id ?? root.focusedMonitor?.activeWorkspace?.id ?? 1;
            n = Math.max(1, Math.min(Mango.tagCount, cur + parseInt(rel[1])));
        } else if (/^\d+$/.test(s)) {
            n = parseInt(s);
        }
        return (n >= 1 && n <= Mango.tagCount) ? n : -1;
    }

    // hl.dsp.* strings -> [{ cmd: "func,args", client: id or undefined }]
    function translateMango(cmd) {
        let m;
        if ((m = /hl\.dsp\.focus\(\{\s*workspace\s*=\s*("?[^,}"]+"?)\s*\}\)/.exec(cmd))) {
            const t = root._mangoTag(m[1]);
            return t > 0 ? [{ cmd: `view,${t}` }] : [];
        }
        if ((m = /hl\.dsp\.focus\(\{\s*window\s*=\s*"([^"]+)"\s*\}\)/.exec(cmd)))
            return [{ cmd: "focusid", client: root._mangoId(m[1]) }];
        if ((m = /hl\.dsp\.window\.close\(\{\s*window\s*=\s*"([^"]+)"\s*\}\)/.exec(cmd)))
            return [{ cmd: "killclient", client: root._mangoId(m[1]) }];
        if ((m = /hl\.dsp\.window\.pin\(\{\s*window\s*=\s*"([^"]+)"\s*\}\)/.exec(cmd)))
            return [{ cmd: "toggleglobal", client: root._mangoId(m[1]) }];
        if ((m = /hl\.dsp\.window\.move\(\{\s*workspace\s*=\s*([^,]+),(.*)window\s*=\s*"([^"]+)"/.exec(cmd))) {
            const t = root._mangoTag(m[1].trim());
            if (t < 0)
                return [];
            const follow = /follow\s*=\s*true/.test(m[2]);
            return [{ cmd: `${follow ? "tag" : "tagsilent"},${t}`, client: root._mangoId(m[3]) }];
        }
        if ((m = /hl\.dsp\.window\.move\(\{\s*x\s*=\s*"([\d.]+)",\s*y\s*=\s*"([\d.]+)",.*window\s*=\s*"([^"]+)"/.exec(cmd))) {
            // ii passes monitor-relative coordinates; movewin wants layout coordinates
            // and floats a tiled window, so only move windows that already float
            const id = root._mangoId(m[3]);
            const c = Mango.clients.find(c => c.id === id);
            if (!c || !c.is_floating)
                return [];
            const mon = Mango.monitors.find(x => x.name === c.monitor);
            return [{ cmd: `movewin,${Math.round(parseFloat(m[1]) + (mon?.x ?? 0))},${Math.round(parseFloat(m[2]) + (mon?.y ?? 0))}`, client: id }];
        }
        if (/hl\.dsp\.workspace\.toggle_special/.test(cmd))
            return [{ cmd: "toggle_special_tag" }]; // mango's own special workspace
        if ((m = /hl\.dsp\.global\("quickshell:([^"]+)"\)/.exec(cmd))) {
            GlobalShortcutRegistry.trigger(m[1]);
            return [];
        }
        if (/hl\.(config|dsp)\b/.test(cmd))
            return []; // Hyprland-only (cursor warps etc.)
        return [{ cmd: cmd }]; // assume it's already a mango dispatch ("func,args")
    }

    // ---- Backend-neutral actions (used where ii spoke sway directly) ----

    // action: "float" | "fullscreen" | "sticky" | "kill" | "move" (to workspace `arg`)
    function windowAction(id, action, arg) {
        if (root.isMango) {
            const cmd = ({ float: "togglefloating", fullscreen: "togglefullscreen", sticky: "toggleglobal", kill: "killclient", move: `tagsilent,${arg}` })[action];
            if (cmd)
                Mango.dispatch(cmd, id);
            return;
        }
        const swayCmd = ({ float: "floating toggle", fullscreen: "fullscreen toggle", sticky: "sticky toggle", kill: "kill", move: `move container to workspace number ${arg}` })[action];
        if (swayCmd)
            I3.dispatch(`[con_id=${id}] ${swayCmd}`);
    }

    // outputName (mango only): show the tag on that monitor (tags are per monitor there)
    function focusWorkspace(num, outputName) {
        if (root.isMango) {
            if (outputName && outputName !== Mango.focusedMonitor?.name)
                Mango.dispatch(`viewcrossmon,${num},${outputName}`);
            else
                Mango.dispatch(`view,${num}`);
        } else {
            I3.dispatch(`workspace number ${num}`);
        }
    }

    function reloadCompositor() {
        if (root.isMango) {
            Mango.dispatch("reload_config");
            Mango.reloadConfig();
        } else {
            I3.dispatch("reload");
        }
    }

    // Special workspaces of an output, by short name ("special", "music", ...), in order
    function specialNamesFor(outputName) {
        return root.swayWorkspaces
            .filter(w => (w.name === "special" || w.name.startsWith("special:")) && (!outputName || w.output === outputName))
            .map(w => w.name === "special" ? "special" : w.name.slice(8));
    }

    // Toggle a special workspace by short name; "" closes whichever is open on `outputName`
    function toggleSpecialNamed(name, outputName) {
        if (!root.isMango) {
            // special-ws.sh: a name toggles that one; no name closes whichever special is open
            Quickshell.execDetached(["bash", "-c", '"$HOME/.config/scroll/scripts/special-ws.sh" toggle "$@"', "special-ws", ...(name ? [name] : [])]);
            return;
        }
        if (!name) {
            const open = root.swayWorkspaces.find(w => w.visible && w.num === -1 && (!outputName || w.output === outputName));
            if (!open)
                return;
            name = open.name === "special" ? "special" : open.name.slice(8);
        }
        if (name === "special") {
            Mango.dispatch("toggle_special_tag");
            return;
        }
        const spec = Mango.scratchpads.find(s => s.name === name);
        if (spec) {
            Mango.dispatch(`toggle_named_scratchpad,${spec.appid || "none"},${spec.title || "none"},${spec.cmd}`);
            return;
        }
        // Not bound in the config: toggle the running window by its app id
        const c = Mango.clients.find(c => c.is_namedscratchpad && Mango.scratchpadName(c) === name);
        if (c)
            Mango.dispatch(`toggle_named_scratchpad,${c.appid || "none"},${c.appid ? "none" : (c.title || "none")},`);
    }

    // mango JSON -> sway-shaped swayOutputs / swayWorkspaces / swayTree
    function _mangoToSway() {
        const mons = Mango.monitors;
        const focusedId = Mango.focusedClientId;
        const outputs = mons.map(m => ({
            name: m.name,
            active: true,
            make: "",
            model: "",
            rect: { x: m.x, y: m.y, width: m.width, height: m.height },
            scale: m.scale ?? 1,
            focused: m.active,
            hdr: m.hdr ?? m.is_hdr ?? false,
            sdr_nits: m.sdr_nits ?? null
        }));
        const activeTags = {};
        mons.forEach(m => activeTags[m.name] = (m.active_tags ?? []).filter(t => t > 0));

        const wsByKey = {};   // "<output>/<name>" -> workspace node
        const order = [];
        function wsFor(output, name, num) {
            const key = `${output}/${name}`;
            if (!wsByKey[key]) {
                const mon = mons.find(m => m.name === output);
                wsByKey[key] = {
                    type: "workspace", num: num, name: name, output: output,
                    visible: false, focused: false, urgent: false,
                    rect: mon ? { x: mon.x, y: mon.y, width: mon.width, height: mon.height } : { x: 0, y: 0, width: 0, height: 0 },
                    nodes: [], floating_nodes: []
                };
                order.push(wsByKey[key]);
            }
            return wsByKey[key];
        }
        const scratch = { type: "workspace", num: -1, name: "__i3_scratch", nodes: [], floating_nodes: [] };

        // Windows
        Mango.clients.forEach(c => {
            const node = {
                type: c.is_floating ? "floating_con" : "con",
                id: c.id,
                pid: c.pid,
                app_id: c.appid ?? "",
                name: c.title ?? "",
                shell: c.is_xwayland ? "xwayland" : "xdg_shell",
                rect: { x: c.x, y: c.y, width: c.width, height: c.height },
                visible: c.is_visible,
                focused: c.id === focusedId,
                fullscreen_mode: c.is_fullscreen ? 1 : 0,
                sticky: c.is_global,
                urgent: c.is_urgent
            };
            const tags = c.tags ?? [];
            let ws;
            if (c.is_namedscratchpad) {
                ws = wsFor(c.monitor, `special:${Mango.scratchpadName(c)}`, -1);
                if (c.is_visible)
                    ws.visible = true;
            } else if (tags.includes(0)) {
                ws = wsFor(c.monitor, "special", -1);
            } else if (tags.length === 0) {
                ws = scratch;
            } else {
                const act = activeTags[c.monitor] ?? [];
                const t = c.is_global ? (act[0] ?? tags[0]) : (tags.find(x => act.includes(x)) ?? Math.min(...tags));
                ws = wsFor(c.monitor, String(t), t);
            }
            if (c.is_urgent)
                ws.urgent = true;
            (node.type === "floating_con" ? ws.floating_nodes : ws.nodes).push(node);
        });

        // Active tags (also when empty), and which special is open per monitor
        mons.forEach(m => {
            const act = activeTags[m.name];
            // The hdr-effects mango build keeps the tag behind the special overlay in
            // active_tags, so [] never shows up. Since 12/04 the monitor JSON has `special`
            // (true for an empty special too, like Hyprland's). Older builds: the special is
            // open when one of its windows is visible.
            const specialShown = m.special !== undefined ? m.special
                : Mango.clients.some(c => c.monitor === m.name && !c.is_namedscratchpad && (c.tags ?? []).includes(0) && c.is_visible);
            if (specialShown)
                wsFor(m.name, "special", -1).visible = true;
            const specialOpen = order.some(w => w.output === m.name && w.num === -1 && w.visible);
            act.forEach(t => {
                const ws = wsFor(m.name, String(t), t);
                ws.visible = !specialOpen;
            });
            order.filter(w => w.output === m.name && w.visible).forEach(w => {
                // the special shown wins focus, like a Hyprland special workspace
                w.focused = m.active && (w.num === -1 || !specialOpen);
            });
        });

        const numbered = order.filter(w => w.num > 0).sort((a, b) => a.num - b.num);
        const specials = order.filter(w => w.num === -1);
        const wsList = [...numbered, ...specials];
        root.swayOutputs = outputs;
        root.swayWorkspaces = wsList.map(w => ({ num: w.num, name: w.name, output: w.output, visible: w.visible, focused: w.focused, urgent: w.urgent, rect: w.rect }));
        root.swayTree = {
            type: "root",
            nodes: [
                { type: "output", name: "__i3", nodes: [scratch] },
                ...outputs.map(o => ({ type: "output", name: o.name, nodes: wsList.filter(w => w.output === o.name) }))
            ]
        };
        root._rebuild();
    }

    // ---- Refresh ----

    function _rebuild() {
        const outputs = root.swayOutputs.filter(o => o.active !== false && !o.name.startsWith("__"));
        const wsList = root.swayWorkspaces.filter(w => w.num >= 1 && w.num <= 100);

        let mons = outputs.map((o, i) => {
            const cur = wsList.find(w => w.output === o.name && w.visible);
            return {
                id: i,
                name: o.name,
                x: o.rect.x,
                y: o.rect.y,
                width: o.rect.width,
                height: o.rect.height,
                scale: o.scale,
                focused: o.focused,
                // On a named workspace (the special one) keep the last numbered one active
                activeWorkspace: cur ? { id: cur.num, name: cur.name } : (root._lastActive[o.name] ?? { id: 1, name: "1" }),
                lastIpcObject: o
            };
        });
        // Windows per workspace number, for HyprlandWorkspace.toplevels (ii only reads
        // toplevel.wayland.fullscreen / activated, title and address from it)
        const winsByWs = {};
        function walk(node, wsNum) {
            if (!node)
                return;
            if (node.type === "workspace")
                wsNum = node.num ?? -1;
            if ((node.type === "con" || node.type === "floating_con") && (node.pid ?? 0) > 0) {
                (winsByWs[wsNum] = winsByWs[wsNum] ?? []).push({
                    address: node.id.toString(16),
                    title: node.name ?? "",
                    wayland: {
                        appId: node.app_id ?? node.window_properties?.class ?? "",
                        title: node.name ?? "",
                        fullscreen: (node.fullscreen_mode ?? 0) > 0,
                        activated: node.focused
                    }
                });
            }
            (node.nodes ?? []).forEach(n => walk(n, wsNum));
            (node.floating_nodes ?? []).forEach(n => walk(n, wsNum));
        }
        walk(root.swayTree, -1);

        let wss = wsList.map(w => {
            const mon = mons.find(m => m.name === w.output) ?? null;
            return {
                id: w.num,
                name: w.name,
                monitor: mon,
                active: w.visible,
                focused: w.focused,
                urgent: w.urgent,
                lastIpcObject: w,
                toplevels: { values: winsByWs[w.num] ?? [] },
                activate: function () { root.focusWorkspace(w.num, w.output); }
            };
        });
        mons.forEach(m => root._lastActive[m.name] = m.activeWorkspace);
        root.monitorList = mons;
        root.workspaces.values = wss;
        const fm = mons.find(m => m.focused) ?? mons[0] ?? null;
        if (JSON.stringify(fm) !== JSON.stringify(root.focusedMonitor))
            root.focusedMonitor = fm;
        const fw = wss.find(w => w.focused) ?? null;
        if (fw?.id !== root.focusedWorkspace?.id || fw?.monitor?.name !== root.focusedWorkspace?.monitor?.name)
            root.focusedWorkspace = fw;
    }

    Timer {
        id: refreshTimer
        interval: 15
        onTriggered: {
            if (root.isMango) {
                root._mangoToSway();
                return;
            }
            // Don't drop an event that lands while a query is running: re-query after it
            if (query.running)
                root._dirty = true;
            else
                query.running = true;
        }
    }

    property bool _dirty: false
    property var _lastActive: ({}) // output name -> last numbered workspace shown on it

    Process {
        id: query
        onExited: {
            if (root._dirty) {
                root._dirty = false;
                query.running = true;
            }
        }
        command: ["sh", "-c", 'printf \'{"ws":%s,"out":%s,"tree":%s}\' "$(scrollmsg -s \"${SWAYSOCK:-$SCROLLSOCK}\" -r -t get_workspaces)" "$(scrollmsg -s \"${SWAYSOCK:-$SCROLLSOCK}\" -r -t get_outputs)" "$(scrollmsg -s \"${SWAYSOCK:-$SCROLLSOCK}\" -r -t get_tree)"']
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    root.swayWorkspaces = data.ws;
                    root.swayOutputs = data.out;
                    root.swayTree = data.tree;
                    root._rebuild();
                } catch (e) {
                    console.warn("[compat/Hyprland] bad scrollmsg output:", e);
                }
            }
        }
    }

    // Scroll only: without a sway socket the listener would just log connection errors
    LazyLoader {
        active: !root.isMango
        I3IpcListener {
            subscriptions: ["workspace", "window", "output", "mode", "input"]
            onIpcEvent: event => {
                root.rawEvent({ name: event.type, data: event.data });
                if (event.type !== "input")
                    root.refresh();
            }
        }
    }

    Connections {
        target: root.isMango ? Mango : null
        function onUpdated() {
            root.refresh();
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { root.refresh(); }
    }

    Component.onCompleted: {
        if (!root.isMango)
            query.running = true;
    }
}
