pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.compat

/**
 * Keeps mango's glass readable for the current theme. The lens (blur_lens) pulls the brightness
 * behind glass tiles towards blur_lens_luma by blur_lens_legibility (mango glass-legibility
 * patch); the luma must sit near the panels' surface: dark behind light text, light behind dark
 * text. Sent with `setoption` on start, on theme change, and again whenever mango re-reads its
 * config (auto_reload_config on a save, or ii's own reload), since a reload restores look.conf.
 * mango has no reload event: a reload_config keybind with no file change keeps look.conf's luma
 * until the next of these; `qs -c ii ipc call glassLens apply` sends it again.
 *
 * Legibility (per theme too) is sent from here, only while liquid glass is on (0 with it off), so the
 * compositor's other lenses (OSD, notifications) keep look.conf's value unless glass is on.
 */
Singleton {
    id: root

    readonly property bool enabled: Appearance.liquidGlass && Mango.active
    // Per theme, from Appearance (the one place the tiles' colours are solved from)
    readonly property real luma: Appearance.glassLensLuma
    readonly property real defaultLegibility: Appearance.glassLensLegibility
    // A live try (ipc legibility), else the theme's
    property var legibilityOverride: null
    readonly property real legibility: legibilityOverride ?? defaultLegibility

    // mango's blur_params_brightness scales the lens output after legibility: Appearance needs
    // it for the dim text colour (mango's default 0.9 when the config doesn't set it)
    readonly property real blurBrightness: {
        const m = /^\s*blur_params_brightness\s*=\s*([0-9.]+)/m.exec(Mango.configText);
        return m ? parseFloat(m[1]) : 0.9;
    }
    onBlurBrightnessChanged: Appearance.glassBlurBrightness = blurBrightness

    function apply() {
        if (!Mango.active)
            return;
        if (root.enabled) {
            Mango.dispatch(`setoption,blur_lens_luma,${root.luma.toFixed(2)}`);
            Mango.dispatch(`setoption,blur_lens_legibility,${root.legibility.toFixed(2)}`);
        } else {
            // also after a reload, which brings back look.conf's legibility
            Mango.dispatch("setoption,blur_lens_legibility,0");
        }
    }

    onLumaChanged: applyTimer.restart()
    onEnabledChanged: applyTimer.restart()
    onLegibilityChanged: applyTimer.restart()
    Component.onCompleted: {
        Appearance.glassBlurBrightness = root.blurBrightness;
        applyTimer.restart();
    }

    // After mango's own reload has run: it reloads on save too, so wait a moment
    Timer {
        id: applyTimer
        interval: 400
        onTriggered: root.apply()
    }

    Connections {
        target: HyprlandConfig
        function onReloaded() {
            applyTimer.restart();
        }
    }

    // mango's config files (config.conf and what it sources from ~/.config/mango): a save makes
    // mango reload them, which resets the luma
    readonly property string configDir: `${Quickshell.env("HOME")}/.config/mango`
    readonly property list<string> configFiles: {
        const files = ["config.conf"];
        for (const line of mainConfig.text().split("\n")) {
            const m = line.match(/^\s*source(?:_optional)?\s*=\s*\.\/(\S+)\s*$/);
            if (m)
                files.push(m[1]);
        }
        return files;
    }
    FileView {
        id: mainConfig
        path: `${root.configDir}/config.conf`
        watchChanges: true
        onFileChanged: {
            reload();
            applyTimer.restart();
        }
    }
    Instantiator {
        model: root.configFiles.slice(1)
        delegate: FileView {
            required property string modelData
            path: `${root.configDir}/${modelData}`
            watchChanges: true
            preload: false
            onFileChanged: applyTimer.restart()
        }
    }

    IpcHandler {
        target: "glassLens"
        function apply(): void {
            root.apply();
        }
        // Try a legibility live (0..1), or "default"
        function legibility(value: string): void {
            root.legibilityOverride = value === "default" ? null : parseFloat(value);
        }
        // Try blur passes for glass live (0 = same as other blur)
        function passes(value: int): void {
            Mango.dispatch(`setoption,blur_lens_passes,${value}`);
        }
    }
}
