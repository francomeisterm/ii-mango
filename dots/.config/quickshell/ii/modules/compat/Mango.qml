pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * mango (mangowm) IPC for the compat layer. Inert unless MANGO_INSTANCE_SIGNATURE is set.
 *
 * Talks to mango's socket directly (the protocol is one text line per connection:
 * "get ...", "watch ...", "dispatch ..."), so ii doesn't need mmsg on PATH:
 *  - `watch all-monitors` and `watch all-clients` stream the state (one JSON line per
 *    change). all-monitors also fires on focus, tag and keyboard layout changes.
 *  - dispatches go out one connection at a time, in order (mango closes the connection
 *    after replying).
 * Also reads mango's config (the `-c` file of the running mango, else
 * ~/.config/mango/config.conf, with every source= file inlined) for the cheatsheet,
 * the named scratchpads and the keyboard layouts.
 */
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("MANGO_INSTANCE_SIGNATURE") ?? ""
    readonly property bool active: socketPath.length > 0

    // Raw state, as mango sends it
    property var monitors: []      // `get all-monitors`.monitors
    property var clients: []       // `get all-clients`.clients
    readonly property int tagCount: monitors[0]?.tag_num ?? 9
    readonly property string keyboardLayout: monitors.find(m => m.active)?.keyboardlayout ?? monitors[0]?.keyboardlayout ?? ""
    readonly property var focusedMonitor: monitors.find(m => m.active) ?? null
    // mango's focus is per monitor (m->sel); the focused client is the active monitor's
    readonly property int focusedClientId: focusedMonitor?.active_client?.id ?? -1

    signal updated()

    // ---- Config ----

    property string configText: ""
    property var binds: []          // { flags, mods: [..], key, func, args, desc, category, mode }
    property var scratchpads: []    // { name, appid, title, cmd } from toggle_named_scratchpad binds
    property var xkbLayouts: []     // xkb_rules_layout, split

    // Short names for the bar's special pill (Caelestia's names where there is one)
    readonly property var scratchpadAliases: ({
        "spotify": "music",
        "vesktop": "communication",
        "discord": "communication",
        "btop-special": "sysmon",
        "kitty-dropterm": "dropterm"
    })

    // mango matches with PCRE2; JS has no inline flags, so a leading (?i) becomes the i flag
    function _regex(pattern) {
        const m = /^\(\?([a-z]+)\)/.exec(pattern);
        const flags = m ? m[1].replace(/[^ims]/g, "") : "";
        return new RegExp(m ? pattern.slice(m[0].length) : pattern, flags);
    }

    function _unanchor(s) {
        return (s ?? "").replace(/^\(\?[a-z]+\)/, "").replace(/^\^/, "").replace(/\$$/, "");
    }

    function _matches(pattern, value) {
        if (!pattern || pattern === "none")
            return false;
        try {
            return root._regex(pattern).test(value ?? "");
        } catch (e) {
            return pattern === value;
        }
    }

    // Cut a whitespace-led " #..." comment that is not inside '...' or "..."
    function _stripComment(line) {
        let quote = "";
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (quote) {
                if (ch === quote)
                    quote = "";
            } else if (ch === "\"" || ch === "'") {
                quote = ch;
            } else if (ch === "#" && i > 0 && /\s/.test(line[i - 1])) {
                return line.slice(0, i).trimEnd();
            }
        }
        return line;
    }

    function aliasFor(key) {
        const k = root._unanchor(key);
        return root.scratchpadAliases[k.toLowerCase()] ?? k;
    }

    // Special-workspace name of a named scratchpad client
    function scratchpadName(client) {
        const spec = root.scratchpads.find(s => root._matches(s.appid, client.appid) || root._matches(s.title, client.title));
        if (spec)
            return spec.name;
        return root.aliasFor(client.appid || client.title || "scratchpad");
    }

    function parseConfig(text) {
        const vars = {};
        const binds = [];
        const pads = [];
        let layouts = [];
        let category = "";
        let pendingDesc = "";
        let mode = "default";
        const expand = s => s.replace(/\$\{([A-Za-z_]\w*)\}|\$([A-Za-z_]\w*)/g, (all, a, b) => vars[a ?? b] ?? all);
        for (const raw of text.split("\n")) {
            const line = raw.trim();
            let m;
            if ((m = /^###\s*(.+)$/.exec(line))) {
                category = m[1].trim();
                pendingDesc = "";
                continue;
            }
            if ((m = /^#!\s*(.+)$/.exec(line))) {
                pendingDesc = m[1].trim();
                continue;
            }
            if (line.length === 0 || line.startsWith("#"))
                continue;
            // mango strips " #..." trailing comments outside quotes, so a quoted "#fff" stays
            const content = root._stripComment(line);
            const eq = content.indexOf("=");
            if (eq < 0) {
                pendingDesc = "";
                continue;
            }
            const key = content.slice(0, eq).trim();
            const value = content.slice(eq + 1).trim();
            if (key === "var" && (m = /^([A-Za-z_]\w*)\s*,\s*(.*)$/.exec(value))) {
                vars[m[1]] = m[2].trim();
            } else if (key === "key_mode") {
                mode = value;
            } else if (key === "xkb_rules_layout") {
                layouts = expand(value).split(",").map(s => s.trim()).filter(s => s.length > 0);
            } else if ((m = /^bind([a-z]*)$/.exec(key))) {
                // bind[flags]=MODS,KEY,FUNC,ARGS...
                const parts = expand(value).split(",");
                if (parts.length >= 3) {
                    const bind = {
                        flags: m[1],
                        mods: parts[0].split("+").map(s => s.trim().toLowerCase()).filter(s => s.length > 0 && s !== "none"),
                        key: parts[1].trim(),
                        func: parts[2].trim(),
                        args: parts.slice(3).join(",").trim(),
                        desc: pendingDesc,
                        category: category,
                        mode: mode
                    };
                    binds.push(bind);
                    const release = bind.flags.includes("r");
                    if (release)
                        bind.desc = "";
                    if (bind.func === "toggle_named_scratchpad") {
                        const a = parts.slice(3);
                        const appid = (a[0] ?? "").trim();
                        const title = (a[1] ?? "").trim();
                        pads.push({
                            name: root.aliasFor(appid && appid !== "none" ? appid : title),
                            appid: appid,
                            title: title,
                            cmd: a.slice(2).join(",").trim()
                        });
                    }
                    // Like the Scroll parser: release binds (Super tap) are left out of the
                    // cheatsheet, so their "#!" text goes to the next bind (Super+Space)
                    if (release)
                        continue;
                }
            }
            pendingDesc = "";
        }
        root.binds = binds;
        root.scratchpads = pads;
        root.xkbLayouts = layouts;
    }

    function reloadConfig() {
        if (!root.active)
            return;
        if (configProc.running)
            configProc.again = true;
        else
            configProc.running = true;
    }

    Process {
        id: configProc
        property bool again: false
        // The running mango's -c file (from /proc via the socket's pid), else the default.
        // Prints it with each source=/source_optional= line replaced by that file, using
        // mango's path rules: ./x = next to the -c file (else ~/.config/mango), ~/x = $HOME.
        command: ["bash", "-c", `
            pid=\${MANGO_INSTANCE_SIGNATURE##*mango-}; pid=\${pid%.sock}
            cfg=
            if [[ $pid =~ ^[0-9]+$ && -r /proc/$pid/cmdline ]]; then
                mapfile -d '' args < /proc/$pid/cmdline
                for ((i = 1; i < \${#args[@]}; i++)); do
                    case "\${args[i]}" in
                        -c) cfg=\${args[i+1]} ;;
                        -c?*) cfg=\${args[i]#-c} ;;
                    esac
                done
            fi
            if [[ -n $cfg ]]; then base=$(dirname -- "$cfg"); else cfg=$HOME/.config/mango/config.conf; base=$HOME/.config/mango; fi
            emit() {
                (( $2 > 8 )) && return
                local line f
                while IFS= read -r line || [[ -n $line ]]; do
                    if [[ $line =~ ^[[:space:]]*source(_optional)?[[:space:]]*=[[:space:]]*(.*[^[:space:]])[[:space:]]*$ ]]; then
                        f=\${BASH_REMATCH[2]}; f=\${f%\\"}; f=\${f#\\"}
                        case "$f" in
                            ./*) f=$base/\${f#./} ;;
                            "~"|"~/"*) f=$HOME\${f#"~"} ;;
                        esac
                        [[ -r $f ]] && emit "$f" $(( $2 + 1 ))
                    else
                        printf '%s\\n' "$line"
                    fi
                done < "$1"
            }
            [[ -r $cfg ]] && emit "$cfg" 0
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                root.configText = this.text;
                root.parseConfig(this.text);
            }
        }
        onExited: {
            if (configProc.again) {
                configProc.again = false;
                configProc.running = true;
            }
        }
    }

    // ---- Dispatch ----

    property var _queue: []
    property bool _busy: false
    property var _current: null

    // `cmd` is "func,arg1,arg2"; clientId targets a window instead of the focused one
    function dispatch(cmd, clientId) {
        if (!root.active || !cmd)
            return;
        const line = (clientId !== undefined && clientId !== null && clientId >= 0) ? `dispatch ${cmd} client,${clientId}` : `dispatch ${cmd}`;
        root._queue.push(line);
        root._pump();
    }

    function _pump() {
        if (root._busy || root._queue.length === 0)
            return;
        root._busy = true;
        const s = dispatchSocket.createObject(root, { line: root._queue.shift() });
        root._current = s;
        dispatchTimeout.restart();
        s.connected = true;
    }

    function _done(s) {
        if (s.finished)
            return;
        s.finished = true;
        s.destroy();
        if (root._current !== s)
            return; // already given up on by the timeout
        root._current = null;
        dispatchTimeout.stop();
        root._busy = false;
        root._pump();
    }

    Component {
        id: dispatchSocket
        Socket {
            id: ds
            property string line
            property bool finished: false
            property bool sent: false
            path: root.socketPath
            parser: SplitParser {
                onRead: data => {
                    if (data.indexOf("\"error\"") !== -1)
                        console.warn(`[compat/Mango] ${ds.line}: ${data}`);
                    // Hang up first: mango closing on us logs a PeerClosedError per dispatch
                    ds.connected = false;
                }
            }
            onConnectedChanged: {
                if (connected && !sent) {
                    sent = true;
                    write(ds.line + "\n");
                    flush();
                } else if (!connected) {
                    root._done(ds);
                }
            }
            onError: root._done(ds)
        }
    }

    Timer {
        id: dispatchTimeout
        interval: 2000
        onTriggered: {
            // A connection that never answered; don't let it block the queue
            console.warn("[compat/Mango] dispatch timed out");
            if (root._current) {
                root._current.finished = true;
                root._current.destroy();
                root._current = null;
            }
            root._busy = false;
            root._pump();
        }
    }

    // ---- State streams ----

    function _parse(data, field) {
        try {
            const obj = JSON.parse(data);
            return obj[field] ?? null;
        } catch (e) {
            console.warn(`[compat/Mango] bad ${field} JSON:`, e);
            return null;
        }
    }

    Socket {
        id: monitorsWatch
        path: root.socketPath
        connected: root.active
        parser: SplitParser {
            onRead: data => {
                const v = root._parse(data, "monitors");
                if (v) {
                    root.monitors = v;
                    root.updated();
                }
            }
        }
        onConnectedChanged: {
            if (connected) {
                write("watch all-monitors\n");
                flush();
            } else if (root.active) {
                reconnectTimer.restart();
            }
        }
        onError: if (root.active) reconnectTimer.restart()
    }

    Socket {
        id: clientsWatch
        path: root.socketPath
        connected: root.active
        parser: SplitParser {
            onRead: data => {
                const v = root._parse(data, "clients");
                if (v) {
                    root.clients = v;
                    root.updated();
                }
            }
        }
        onConnectedChanged: {
            if (connected) {
                write("watch all-clients\n");
                flush();
            } else if (root.active) {
                reconnectTimer.restart();
            }
        }
        onError: if (root.active) reconnectTimer.restart()
    }

    Timer {
        id: reconnectTimer
        interval: 1000
        onTriggered: {
            if (!monitorsWatch.connected)
                monitorsWatch.connected = true;
            if (!clientsWatch.connected)
                clientsWatch.connected = true;
        }
    }

    Component.onCompleted: root.reloadConfig()
}
