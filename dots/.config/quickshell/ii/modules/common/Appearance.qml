import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common.functions
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    property QtObject m3colors
    property QtObject animation
    property QtObject animationCurves
    property QtObject colors
    property QtObject rounding
    property QtObject font
    property QtObject sizes
    property string syntaxHighlightingTheme

    // Transparency. The quadratic functions were derived from analysis of hand-picked transparency values.
    ColorQuantizer {
        id: wallColorQuant
        property string wallpaperPath: Config.options.background.wallpaperPath
        property bool wallpaperIsVideo: wallpaperPath.endsWith(".mp4") || wallpaperPath.endsWith(".webm") || wallpaperPath.endsWith(".mkv") || wallpaperPath.endsWith(".avi") || wallpaperPath.endsWith(".mov")
        source: Qt.resolvedUrl(wallpaperIsVideo ? Config.options.background.thumbnailPath : Config.options.background.wallpaperPath)
        depth: 0 // 2^0 = 1 color
        rescaleSize: 10
    }
    property real wallpaperVibrancy: (wallColorQuant.colors[0]?.hslSaturation + wallColorQuant.colors[0]?.hslLightness) / 2
    property real autoBackgroundTransparency: { // y = 0.5768x^2 - 0.759x + 0.2896
        let x = wallpaperVibrancy
        let y = 0.5768 * (x * x) - 0.759 * (x) + 0.2896
        if (isNaN(y)) return 0 // Scroll port: wallpaper colour not loaded yet; alpha 0 here leaves the bar's hug corners unpainted under blur
        return Math.max(0, Math.min(0.22, y)) - 0.12 * (m3colors.darkmode ? 0 : 1)
    }
    property real autoContentTransparency: 0.9
    property real backgroundTransparency: Config?.options.appearance.transparency.enable ? Config?.options.appearance.transparency.automatic ? autoBackgroundTransparency : Config?.options.appearance.transparency.backgroundTransparency : 0
    property real contentTransparency: Config?.options.appearance.transparency.automatic ? autoContentTransparency : Config?.options.appearance.transparency.contentTransparency
    // Liquid glass: one sheet of glass per panel, like macOS Tahoe. The cards inside a panel
    // (layer 1) are only a faint wash, and the items on them (layer 2) are light glass pills.
    // Liquid glass: the floating panels refract what is behind them in a shader (LiquidGlass.qml)
    readonly property bool liquidGlass: (Config?.options.appearance.transparency.enable ?? false)
        && (Config?.options.appearance.transparency.liquidGlass ?? false) && glassLensAvailable
    // Glass needs the blur_lens layer rule (furansi's mango fork): without it the tiles are only a
    // light tint over plain blur and text over bright windows is unreadable, so glass mode turns
    // itself off (normal transparency) on plain mango, Hyprland or anything else. Probed once: the
    // running mango binary carries the option name only if it has the lens.
    property bool glassLensAvailable: false
    Process {
        id: lensProbe
        running: true
        command: ["sh", "-c", 'p="${MANGO_INSTANCE_SIGNATURE##*/mango-}"; p="${p%.sock}"; case "$p" in ""|*[!0-9]*) exit 1 ;; esac; grep -aqm1 blur_lens_legibility "/proc/$p/exe"']
        onExited: (exitCode, exitStatus) => {
            root.glassLensAvailable = exitCode === 0;
            if (exitCode !== 0 && (Config?.options.appearance.transparency.liquidGlass ?? false))
                console.info("[Appearance] liquid glass needs mango with blur_lens; using normal transparency");
        }
    }
    readonly property bool liquidGlassDebug: Config?.options.appearance.transparency.liquidGlassDebug ?? false
    // Panels full of text: a light theme-surface tint, with the shader's legibility pulling the
    // backdrop's brightness towards it (colour kept) so text reads over any window, and the
    // bevel left as clear glass (edgeClear, its brightness tamed by edgeRange). Text keeps
    // liquidGlassTextInset px from the edge, where legibility is at full strength.
    readonly property real liquidGlassTintAlpha: 0.25
    readonly property color liquidGlassPanelTint: ColorUtils.transparentize(colors.colLayer0Base, 1 - liquidGlassTintAlpha)
    readonly property real liquidGlassLegibility: 0.70
    readonly property real liquidGlassEdgeClear: 0.85
    readonly property real liquidGlassEdgeRange: 0.6
    readonly property int liquidGlassBezel: 18
    readonly property int liquidGlassTextInset: 16
    // Glass tiles (GlassTile.qml over mango's blur_lens, kept in step by services/GlassLens.qml).
    // The one place for the values the compositor gets and the tiles draw with, and for the
    // colours solved from them. mango pulls the backdrop's brightness towards glassLensLuma by
    // glassLensLegibility (blur.comp legible()); what comes out is scaled by about
    // blur_params_brightness (glassBlurBrightness, read from mango's config by GlassLens; at 1.1
    // measured live 1.065 light / 1.084 dark), then the tile tint goes on top.
    readonly property real glassLensLegibility: m3colors.darkmode ? 0.70 : 0.62
    readonly property real glassLensLuma: m3colors.darkmode ? 0.10 : 0.97
    readonly property color glassTileTint: m3colors.darkmode ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.16)
    property real glassBlurBrightness: 0.9 // mango's default until GlassLens has read the config
    // What a glass tile shows at worst for its text: white behind (dark theme, light text) or
    // black behind (light theme, dark text), through legibility, brightness and tint
    readonly property color glassTileWorstBackdrop: {
        const k = glassLensLegibility, s = glassLensLuma, t = glassTileTint;
        const v = Math.min(1, glassBlurBrightness * ((1 - k) * (m3colors.darkmode ? 1 : 0) + k * s));
        return Qt.rgba(v * (1 - t.a) + t.r * t.a, v * (1 - t.a) + t.g * t.a, v * (1 - t.a) + t.b * t.a, 1);
    }
    // Items inside a glass tile (notifications, buttons; colLayer2 with glass on): a light wash
    readonly property color glassInnerFill: Qt.rgba(1, 1, 1, m3colors.darkmode ? 0.03 : 0.24)
    // The same worst backdrop under that wash: text sits on both
    readonly property color glassInnerWorstBackdrop: {
        const b = glassTileWorstBackdrop, f = glassInnerFill;
        return Qt.rgba(b.r * (1 - f.a) + f.r * f.a, b.g * (1 - f.a) + f.g * f.a, b.b * (1 - f.a) + f.b * f.a, 1);
    }
    // Contrast the dim text keeps over that worst backdrop: 4.5:1 plus a margin for what the model
    // leaves out (the light-theme grey measured ~4/255 darker than this predicts)
    readonly property real glassSubtextContrast: 4.7
    // An accent (toggled, selected) glass tile: the accent as see-through as it can be while the
    // text on it (onAccent) keeps glassAccentContrast over the worst backdrop showing through:
    // the brightest the lens gives behind light text, the darkest behind dark text
    // 5.2: at 4.7 a live (HDR-captured) screenshot read 4.2 for the white icon on the light
    // theme's accent, so this keeps that reading above 4.5 too
    readonly property real glassAccentContrast: 5.2
    function glassAccentTint(accent, onAccent) {
        const k = glassLensLegibility, s = glassLensLuma;
        const onL = relativeLuminance(onAccent);
        const v = Math.min(1, glassBlurBrightness * ((1 - k) * (onL > 0.18 ? 1 : 0) + k * s));
        for (let a = 0.8; a < 1; a += 0.02) {
            const l = relativeLuminance(Qt.rgba(accent.r * a + v * (1 - a), accent.g * a + v * (1 - a), accent.b * a + v * (1 - a), 1));
            if ((Math.max(l, onL) + 0.05) / (Math.min(l, onL) + 0.05) >= glassAccentContrast)
                return ColorUtils.transparentize(accent, 1 - a);
        }
        return accent;
    }
    // Long text on glass (chat messages): at least 7:1. 8.5 in the model, because live HDR
    // captures read ~7 levels brighter on dark fills (model 7.75 read as 6.7 over a white window)
    readonly property real glassLongTextContrast: 8.5
    // A surface on a glass tile that holds long text (message bubbles): the theme's surface,
    // as see-through as it can be while `text` keeps `target` over the tile's worst backdrop
    function glassSolidFill(surface, text, target) {
        const b = glassTileWorstBackdrop, tl = relativeLuminance(text);
        for (let a = 0.3; a < 1; a += 0.05) {
            const l = relativeLuminance(Qt.rgba(surface.r * a + b.r * (1 - a), surface.g * a + b.g * (1 - a), surface.b * a + b.b * (1 - a), 1));
            if ((Math.max(l, tl) + 0.05) / (Math.min(l, tl) + 0.05) >= target)
                return ColorUtils.transparentize(surface, 1 - a);
        }
        return surface;
    }
    // Text keeps this far from a glass tile's edge: mango's lens bevel (blur_lens_width 22) clears
    // part of the legibility near the edge; measured 21 px in it's back to the flat value
    readonly property int glassTileTextInset: 20

    // Dim text on liquid glass (subtitles, placeholders, weekday labels): the dimmest mix of
    // text and surface colour that still gives glassSubtextContrast against the worst backdrop
    // of both glass kinds in use: the glass tiles above, and the screenshot glass (bar, left
    // sidebar: white behind light text, black behind dark text, through the legibility and
    // tint above, liquidglass.frag)
    function relativeLuminance(c) {
        const f = x => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }
    // Luminances of the worst backdrops dim text meets on glass (see above)
    readonly property var glassWorstLuminances: {
        const base = colors.colLayer0Base;
        const k = liquidGlassLegibility, a = liquidGlassTintAlpha;
        const worst = m3colors.darkmode ? 1 : 0;
        const g = c => (1 - a) * ((1 - k) * worst + k * c) + a * c;
        return [relativeLuminance(Qt.rgba(g(base.r), g(base.g), g(base.b), 1)),
            relativeLuminance(glassTileWorstBackdrop), relativeLuminance(glassInnerWorstBackdrop)];
    }
    function glassReadable(c) {
        const l = relativeLuminance(c);
        return glassWorstLuminances.every(lb => (Math.max(l, lb) + 0.05) / (Math.min(l, lb) + 0.05) >= glassSubtextContrast);
    }
    readonly property color liquidGlassSubtext: {
        const base = colors.colLayer0Base;
        const text = colors.colOnLayer0;
        for (let p = 0.4; p < 1; p += 0.02) {
            const c = ColorUtils.mix(text, base, p);
            if (glassReadable(c))
                return c;
        }
        return text;
    }
    // The exclusive zone the bar asks for while shown: Bar.qml and VerticalBar.qml pass this
    // very value, so panels that ignore exclusive zones (to know their own position on the
    // output, for liquid glass) keep clear of the bar with the same numbers
    readonly property real barExclusiveZone: (Config?.options.bar.vertical ? sizes.baseVerticalBarWidth : sizes.baseBarHeight)
        + (Config?.options.bar.cornerStyle === 1 ? sizes.hyprlandGapsOut : 0)
    // Space the bar reserves on each edge, or null when it changes on its own (auto-hide):
    // such panels can't follow it, so liquid glass is off for them then
    readonly property var barReserved: {
        const bar = Config?.options.bar;
        if (!bar || bar.autoHide.enable)
            return null;
        const z = barExclusiveZone;
        return {
            top: !bar.vertical && !bar.bottom ? z : 0,
            bottom: !bar.vertical && bar.bottom ? z : 0,
            left: bar.vertical && !bar.bottom ? z : 0,
            right: bar.vertical && bar.bottom ? z : 0
        };
    }
    readonly property bool flatGlass: (Config?.options.appearance.transparency.enable ?? false)
        && (Config?.options.appearance.transparency.flatCards ?? false)

    m3colors: QtObject {
        property bool darkmode: true
        property bool transparent: false
        property color m3background: "#141313"
        property color m3onBackground: "#e6e1e1"
        property color m3surface: "#141313"
        property color m3surfaceDim: "#141313"
        property color m3surfaceBright: "#3a3939"
        property color m3surfaceContainerLowest: "#0f0e0e"
        property color m3surfaceContainerLow: "#1c1b1c"
        property color m3surfaceContainer: "#201f20"
        property color m3surfaceContainerHigh: "#2b2a2a"
        property color m3surfaceContainerHighest: "#363435"
        property color m3onSurface: "#e6e1e1"
        property color m3surfaceVariant: "#49464a"
        property color m3onSurfaceVariant: "#cbc5ca"
        property color m3inverseSurface: "#e6e1e1"
        property color m3inverseOnSurface: "#313030"
        property color m3outline: "#948f94"
        property color m3outlineVariant: "#49464a"
        property color m3shadow: "#000000"
        property color m3scrim: "#000000"
        property color m3surfaceTint: "#cbc4cb"
        property color m3primary: "#cbc4cb"
        property color m3onPrimary: "#322f34"
        property color m3primaryContainer: "#2d2a2f"
        property color m3onPrimaryContainer: "#bcb6bc"
        property color m3inversePrimary: "#615d63"
        property color m3secondary: "#cac5c8"
        property color m3onSecondary: "#323032"
        property color m3secondaryContainer: "#4d4b4d"
        property color m3onSecondaryContainer: "#ece6e9"
        property color m3tertiary: "#d1c3c6"
        property color m3onTertiary: "#372e30"
        property color m3tertiaryContainer: "#31292b"
        property color m3onTertiaryContainer: "#c1b4b7"
        property color m3error: "#ffb4ab"
        property color m3onError: "#690005"
        property color m3errorContainer: "#93000a"
        property color m3onErrorContainer: "#ffdad6"
        property color m3primaryFixed: "#e7e0e7"
        property color m3primaryFixedDim: "#cbc4cb"
        property color m3onPrimaryFixed: "#1d1b1f"
        property color m3onPrimaryFixedVariant: "#49454b"
        property color m3secondaryFixed: "#e6e1e4"
        property color m3secondaryFixedDim: "#cac5c8"
        property color m3onSecondaryFixed: "#1d1b1d"
        property color m3onSecondaryFixedVariant: "#484648"
        property color m3tertiaryFixed: "#eddfe1"
        property color m3tertiaryFixedDim: "#d1c3c6"
        property color m3onTertiaryFixed: "#211a1c"
        property color m3onTertiaryFixedVariant: "#4e4447"
        property color m3success: "#B5CCBA"
        property color m3onSuccess: "#213528"
        property color m3successContainer: "#374B3E"
        property color m3onSuccessContainer: "#D1E9D6"
        property color term0: "#EDE4E4"
        property color term1: "#B52755"
        property color term2: "#A97363"
        property color term3: "#AF535D"
        property color term4: "#A67F7C"
        property color term5: "#B2416B"
        property color term6: "#8D76AD"
        property color term7: "#272022"
        property color term8: "#0E0D0D"
        property color term9: "#B52755"
        property color term10: "#A97363"
        property color term11: "#AF535D"
        property color term12: "#A67F7C"
        property color term13: "#B2416B"
        property color term14: "#8D76AD"
        property color term15: "#221A1A"
    }

    colors: QtObject {
        property color colSubtext: root.liquidGlass ? root.liquidGlassSubtext : m3colors.m3outline
        // Layer 0
        property color colLayer0Base: ColorUtils.mix(m3colors.m3background, m3colors.m3primary, Config.options.appearance.extraBackgroundTint ? 0.99 : 1)
        property color colLayer0: ColorUtils.transparentize(colLayer0Base, root.backgroundTransparency)
        property color colOnLayer0: m3colors.m3onBackground
        property color colLayer0Hover: ColorUtils.transparentize(ColorUtils.mix(colLayer0, colOnLayer0, 0.9, root.contentTransparency))
        property color colLayer0Active: ColorUtils.transparentize(ColorUtils.mix(colLayer0, colOnLayer0, 0.8, root.contentTransparency))
        // Glass has no outline: its edge is the blur and the compositor's lens
        property color colLayer0Border: root.backgroundTransparency > 0 ? "transparent" : ColorUtils.mix(root.m3colors.m3outlineVariant, colLayer0, 0.4)
        // Layer 1
        property color colLayer1Base: m3colors.m3surfaceContainerLow
        property color colLayer1: root.flatGlass ? ColorUtils.transparentize(colLayer1Base, 0.96)
            : ColorUtils.solveOverlayColor(colLayer0Base, colLayer1Base, 1 - root.contentTransparency);
        // Glass: the theme's dim colour if it reads over the worst backdrop, else the solved one
        property color colOnLayer1: root.liquidGlass && !root.glassReadable(m3colors.m3onSurfaceVariant)
            ? root.liquidGlassSubtext : m3colors.m3onSurfaceVariant;
        property color colOnLayer1Inactive: ColorUtils.mix(colOnLayer1, colLayer1, 0.45);
        property color colLayer1Hover: ColorUtils.transparentize(ColorUtils.mix(colLayer1, colOnLayer1, 0.92), root.contentTransparency)
        property color colLayer1Active: ColorUtils.transparentize(ColorUtils.mix(colLayer1, colOnLayer1, 0.85), root.contentTransparency);
        // Layer 2
        property color colLayer2Base: m3colors.m3surfaceContainer
        // Items inside a glass card (notifications, buttons): a light, flat wash
        property color colLayer2: root.flatGlass ? root.glassInnerFill
            : ColorUtils.solveOverlayColor(colLayer1Base, colLayer2Base, 1 - root.contentTransparency)
        property color colLayer2Hover: ColorUtils.solveOverlayColor(colLayer1Base, ColorUtils.mix(colLayer2Base, colOnLayer2, 0.90), 1 - root.contentTransparency)
        property color colLayer2Active: ColorUtils.solveOverlayColor(colLayer1Base, ColorUtils.mix(colLayer2Base, colOnLayer2, 0.80), 1 - root.contentTransparency);
        property color colLayer2Disabled: ColorUtils.solveOverlayColor(colLayer1Base, ColorUtils.mix(colLayer2Base, m3colors.m3background, 0.8), 1 - root.contentTransparency);
        property color colOnLayer2: m3colors.m3onSurface;
        property color colOnLayer2Disabled: ColorUtils.mix(colOnLayer2, m3colors.m3background, 0.4);
        // Layer 3
        property color colLayer3Base: m3colors.m3surfaceContainerHigh
        property color colLayer3: ColorUtils.solveOverlayColor(colLayer2Base, colLayer3Base, 1 - root.contentTransparency)
        property color colLayer3Hover: ColorUtils.solveOverlayColor(colLayer2Base, ColorUtils.mix(colLayer3Base, colOnLayer3, 0.90), 1 - root.contentTransparency)
        property color colLayer3Active: ColorUtils.solveOverlayColor(colLayer2Base, ColorUtils.mix(colLayer3Base, colOnLayer3, 0.80), 1 - root.contentTransparency);
        property color colOnLayer3: m3colors.m3onSurface;
        // Layer 4
        property color colLayer4Base: m3colors.m3surfaceContainerHighest
        property color colLayer4: ColorUtils.solveOverlayColor(colLayer3Base, colLayer4Base, 1 - root.contentTransparency)
        property color colLayer4Hover: ColorUtils.solveOverlayColor(colLayer3Base, ColorUtils.mix(colLayer4Base, colOnLayer4, 0.90), 1 - root.contentTransparency)
        property color colLayer4Active: ColorUtils.solveOverlayColor(colLayer3Base, ColorUtils.mix(colLayer4Base, colOnLayer4, 0.80), 1 - root.contentTransparency);
        property color colOnLayer4: m3colors.m3onSurface;
        // Primary
        property color colPrimary: m3colors.m3primary
        property color colOnPrimary: m3colors.m3onPrimary
        property color colPrimaryHover: ColorUtils.mix(colors.colPrimary, colLayer1Hover, 0.87)
        property color colPrimaryActive: ColorUtils.mix(colors.colPrimary, colLayer1Active, 0.7)
        property color colPrimaryContainer: m3colors.m3primaryContainer
        property color colPrimaryContainerHover: ColorUtils.mix(colors.colPrimaryContainer, colors.colOnPrimaryContainer, 0.9)
        property color colPrimaryContainerActive: ColorUtils.mix(colors.colPrimaryContainer, colors.colOnPrimaryContainer, 0.8)
        property color colOnPrimaryContainer: m3colors.m3onPrimaryContainer
        // Secondary
        property color colSecondary: m3colors.m3secondary
        property color colSecondaryHover: ColorUtils.mix(m3colors.m3secondary, colLayer1Hover, 0.85)
        property color colSecondaryActive: ColorUtils.mix(m3colors.m3secondary, colLayer1Active, 0.4)
        property color colOnSecondary: m3colors.m3onSecondary
        property color colSecondaryContainer: m3colors.m3secondaryContainer
        property color colSecondaryContainerHover: ColorUtils.mix(m3colors.m3secondaryContainer, m3colors.m3onSecondaryContainer, 0.90)
        property color colSecondaryContainerActive: ColorUtils.mix(m3colors.m3secondaryContainer, m3colors.m3onSecondaryContainer, 0.54)
        property color colOnSecondaryContainer: m3colors.m3onSecondaryContainer
        // Tertiary
        property color colTertiary: m3colors.m3tertiary
        property color colTertiaryHover: ColorUtils.mix(m3colors.m3tertiary, colLayer1Hover, 0.85)
        property color colTertiaryActive: ColorUtils.mix(m3colors.m3tertiary, colLayer1Active, 0.4)
        property color colTertiaryContainer: m3colors.m3tertiaryContainer
        property color colTertiaryContainerHover: ColorUtils.mix(m3colors.m3tertiaryContainer, m3colors.m3onTertiaryContainer, 0.90)
        property color colTertiaryContainerActive: ColorUtils.mix(m3colors.m3tertiaryContainer, colLayer1Active, 0.54)
        property color colOnTertiary: m3colors.m3onTertiary
        property color colOnTertiaryContainer: m3colors.m3onTertiaryContainer
        // Surface
        property color colBackgroundSurfaceContainer: ColorUtils.transparentize(m3colors.m3surfaceContainer, root.backgroundTransparency)
        property color colSurfaceContainerLow: ColorUtils.solveOverlayColor(m3colors.m3background, m3colors.m3surfaceContainerLow, 1 - root.contentTransparency)
        property color colSurfaceContainer: ColorUtils.solveOverlayColor(m3colors.m3surfaceContainerLow, m3colors.m3surfaceContainer, 1 - root.contentTransparency)
        property color colSurfaceContainerHigh: ColorUtils.solveOverlayColor(m3colors.m3surfaceContainer, m3colors.m3surfaceContainerHigh, 1 - root.contentTransparency)
        property color colSurfaceContainerHighest: ColorUtils.solveOverlayColor(m3colors.m3surfaceContainerHigh, m3colors.m3surfaceContainerHighest, 1 - root.contentTransparency)
        property color colSurfaceContainerHighestHover: ColorUtils.mix(m3colors.m3surfaceContainerHighest, m3colors.m3onSurface, 0.95)
        property color colSurfaceContainerHighestActive: ColorUtils.mix(m3colors.m3surfaceContainerHighest, m3colors.m3onSurface, 0.85)
        property color colOnSurface: m3colors.m3onSurface
        property color colOnSurfaceVariant: m3colors.m3onSurfaceVariant
        // Misc
        property color colTooltip: m3colors.m3inverseSurface
        property color colOnTooltip: m3colors.m3inverseOnSurface
        property color colScrim: ColorUtils.transparentize(m3colors.m3scrim, 0.5)
        property color colShadow: ColorUtils.transparentize(m3colors.m3shadow, 0.7)
        property color colOutline: m3colors.m3outline
        property color colOutlineVariant: m3colors.m3outlineVariant
        property color colError: m3colors.m3error
        property color colErrorHover: ColorUtils.mix(m3colors.m3error, colLayer1Hover, 0.85)
        property color colErrorActive: ColorUtils.mix(m3colors.m3error, colLayer1Active, 0.7)
        property color colOnError: m3colors.m3onError
        property color colErrorContainer: m3colors.m3errorContainer
        property color colErrorContainerHover: ColorUtils.mix(m3colors.m3errorContainer, m3colors.m3onErrorContainer, 0.90)
        property color colErrorContainerActive: ColorUtils.mix(m3colors.m3errorContainer, m3colors.m3onErrorContainer, 0.70)
        property color colOnErrorContainer: m3colors.m3onErrorContainer
    }

    rounding: QtObject {
        property int unsharpen: 2
        property int unsharpenmore: 6
        property int verysmall: 8
        property int small: 12
        property int normal: 17
        property int large: 23
        property int verylarge: 30
        property int full: 9999
        property int screenRounding: large
        property int windowRounding: 18
    }

    font: QtObject {
        property QtObject family: QtObject {
            property string main: Config.options.appearance.fonts.main
            property string numbers: Config.options.appearance.fonts.numbers
            property string title: Config.options.appearance.fonts.title
            property string iconMaterial: "Material Symbols Rounded"
            property string iconNerd: Config.options.appearance.fonts.iconNerd
            property string monospace: Config.options.appearance.fonts.monospace
            property string reading: Config.options.appearance.fonts.reading
            property string expressive: Config.options.appearance.fonts.expressive
        }
        property QtObject variableAxes: QtObject {
            property var main: ({
                "wght": 450,
                "wdth": 100,
            })
            property var numbers: ({
                "wght": 450,
            })
            property var title: ({ // Slightly bold weight for title
                "wght": 550, // Weight (Lowered to compensate for increased grade)
            })
        }
        property QtObject pixelSize: QtObject {
            property int smallest: 10
            property int smaller: 12
            property int smallie: 13
            property int small: 15
            property int normal: 16
            property int large: 17
            property int larger: 19
            property int huge: 22
            property int hugeass: 23
            property int title: huge
        }
    }

    animationCurves: QtObject {
        readonly property list<real> expressiveFastSpatial: [0.42, 1.67, 0.21, 0.90, 1, 1] // Default, 350ms
        readonly property list<real> expressiveDefaultSpatial: [0.38, 1.21, 0.22, 1.00, 1, 1] // Default, 500ms
        readonly property list<real> expressiveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1, 1] // Default, 650ms
        readonly property list<real> expressiveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1] // Default, 200ms
        readonly property list<real> emphasized: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1]
        readonly property list<real> emphasizedFirstHalf: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82]
        readonly property list<real> emphasizedLastHalf: [5 / 24, 0.82, 0.25, 1, 1, 1]
        readonly property list<real> emphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
        readonly property list<real> emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property list<real> standard: [0.2, 0, 0, 1, 1, 1]
        readonly property list<real> standardAccel: [0.3, 0, 1, 1, 1, 1]
        readonly property list<real> standardDecel: [0, 0, 0, 1, 1, 1]
        readonly property real expressiveFastSpatialDuration: 350
        readonly property real expressiveDefaultSpatialDuration: 500
        readonly property real expressiveSlowSpatialDuration: 650
        readonly property real expressiveEffectsDuration: 200
    }

    animation: QtObject {
        property QtObject elementMove: QtObject {
            property int duration: animationCurves.expressiveDefaultSpatialDuration
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.expressiveDefaultSpatial
            property int velocity: 650
            property Component numberAnimation: Component {
                NumberAnimation {
                    duration: root.animation.elementMove.duration
                    easing.type: root.animation.elementMove.type
                    easing.bezierCurve: root.animation.elementMove.bezierCurve
                }
            }
        }

        property QtObject elementMoveSmall: QtObject {
            property int duration: animationCurves.expressiveFastSpatialDuration
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.expressiveFastSpatial
            property int velocity: 650
            property Component numberAnimation: Component {
                NumberAnimation {
                    duration: root.animation.elementMoveSmall.duration
                    easing.type: root.animation.elementMoveSmall.type
                    easing.bezierCurve: root.animation.elementMoveSmall.bezierCurve
                }
            }
        }

        property QtObject elementMoveEnter: QtObject {
            property int duration: 400
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.emphasizedDecel
            property int velocity: 650
            property Component numberAnimation: Component {
                NumberAnimation {
                    alwaysRunToEnd: true
                    duration: root.animation.elementMoveEnter.duration
                    easing.type: root.animation.elementMoveEnter.type
                    easing.bezierCurve: root.animation.elementMoveEnter.bezierCurve
                }
            }
        }

        property QtObject elementMoveExit: QtObject {
            property int duration: 200
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.emphasizedAccel
            property int velocity: 650
            property Component numberAnimation: Component {
                NumberAnimation {
                    alwaysRunToEnd: true
                    duration: root.animation.elementMoveExit.duration
                    easing.type: root.animation.elementMoveExit.type
                    easing.bezierCurve: root.animation.elementMoveExit.bezierCurve
                }
            }
        }

        property QtObject elementMoveFast: QtObject {
            property int duration: animationCurves.expressiveEffectsDuration
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.expressiveEffects
            property int velocity: 850
            property Component colorAnimation: Component { ColorAnimation {
                duration: root.animation.elementMoveFast.duration
                easing.type: root.animation.elementMoveFast.type
                easing.bezierCurve: root.animation.elementMoveFast.bezierCurve
            }}
            property Component numberAnimation: Component { NumberAnimation {
                alwaysRunToEnd: true
                duration: root.animation.elementMoveFast.duration
                easing.type: root.animation.elementMoveFast.type
                easing.bezierCurve: root.animation.elementMoveFast.bezierCurve
            }}
        }

        property QtObject elementResize: QtObject {
            property int duration: 300
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.emphasized
            property int velocity: 650
            property Component numberAnimation: Component {
                NumberAnimation {
                    alwaysRunToEnd: true
                    duration: root.animation.elementResize.duration
                    easing.type: root.animation.elementResize.type
                    easing.bezierCurve: root.animation.elementResize.bezierCurve
                }
            }
        }

        property QtObject clickBounce: QtObject {
            property int duration: 400
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.expressiveDefaultSpatial
            property int velocity: 850
            property Component numberAnimation: Component { NumberAnimation {
                alwaysRunToEnd: true
                duration: root.animation.clickBounce.duration
                easing.type: root.animation.clickBounce.type
                easing.bezierCurve: root.animation.clickBounce.bezierCurve
            }}
        }
        
        property QtObject scroll: QtObject {
            property int duration: 200
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: root.animationCurves.standardDecel
        }

        property QtObject menuDecel: QtObject {
            property int duration: 350
            property int type: Easing.OutExpo
        }
    }

    sizes: QtObject {
        property real baseBarHeight: 40
        property real barHeight: Config.options.bar.cornerStyle === 1 ? 
            (baseBarHeight + root.sizes.hyprlandGapsOut * 2) : baseBarHeight
        property real barCenterSideModuleWidth: Config.options?.bar.verbose ? 360 : 140
        property real barCenterSideModuleWidthShortened: 280
        property real barCenterSideModuleWidthHellaShortened: 190
        property real barShortenScreenWidthThreshold: 1200 // Shorten if screen width is at most this value
        property real barHellaShortenScreenWidthThreshold: 1000 // Shorten even more...
        property real elevationMargin: 10
        property real fabShadowRadius: 5
        property real fabHoveredShadowRadius: 7
        property real hyprlandGapsOut: 5
        property real mediaControlsWidth: 440
        property real mediaControlsHeight: 160
        property real notificationPopupWidth: 410
        property real osdWidth: 180
        property real searchWidthCollapsed: 210
        property real searchWidth: 360
        property real sidebarWidth: 460
        property real sidebarWidthExtended: 750
        property real baseVerticalBarWidth: 46
        property real verticalBarWidth: Config.options.bar.cornerStyle === 1 ? 
            (baseVerticalBarWidth + root.sizes.hyprlandGapsOut * 2) : baseVerticalBarWidth
        property real wallpaperSelectorWidth: 1200
        property real wallpaperSelectorHeight: 690
        property real wallpaperSelectorItemMargins: 8
        property real wallpaperSelectorItemPadding: 6
    }

    syntaxHighlightingTheme: root.m3colors.darkmode ? "Monokai" : "ayu Light"
}
