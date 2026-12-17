# Liquid glass (macOS Tahoe style) on mango

Optional, off by default. The ii sidebars and the floating top bar can be drawn as
liquid glass: a shader (`modules/common/widgets/shaders/liquidglass.frag`) bends
what is behind them through a curved bevel, blurs it, pulls its brightness towards
the theme so text stays readable, and lights the rim. The OSD and notifications get
mango's compositor lens (`blur_lens`) instead, which follows them live.

> [!NOTE]
> Tested only with the [`hdr-effects` mango](README.md#1-mango), on one 1920x1080
> HDR monitor. `blur_lens` exists only in that build: on any other mango the lens
> lines in `dots/.config/mango` are reported as unknown options.

## Turning it on and off

`~/.config/illogical-impulse/config.json`, `appearance.transparency`:

| key | effect |
|---|---|
| `enable` | ii transparency; liquid glass needs it on |
| `liquidGlass` | `true` = shader glass on the sidebars and bar; `false` (default) = the normal blur. No restart needed |
| `liquidGlassDebug` | refraction, blur, rim, tint, legibility and edgeClear all 0: the glass must then match the screen exactly (for alignment tests) |

The sidebars use the normal look when `sidebar.hug` is on, when the left sidebar
is pinned, or when the bar auto-hides. Bar glass needs a floating
(`bar.cornerStyle: 1`) top bar.

## Where the picture comes from

- Sidebars: `GlassScreenshot.qml`. One ScreencopyView shot of the whole output,
  taken on every open while the window is still unmapped; the panel opens once
  the shot is there (or after 250 ms, with the normal fill). Never `live`: the
  glass would capture itself. The capture ends when the sidebar unmaps or its
  screen goes away.
- Bar: `GlassWallpaper.qml`. The wallpaper, laid out like ii's Background
  (cover, × `background.parallax.workspaceZoom`, centred). Off when workspace or
  sidebar parallax is on, because the bar can't follow the shift.

The panels ignore exclusive zones (`ExclusionMode.Ignore`) and keep clear of the
bar with their own margins (`Appearance.barReserved`, from the same
`Appearance.barExclusiveZone` the bars reserve), so their place on the output is
known and the glass lines up. Setting a PanelWindow's `exclusiveZone` resets its
`exclusionMode` to Normal, so the sidebars set the zone first and the mode after
it, in `syncExclusion()`.

## Presets (Appearance.qml)

| | sidebars | bar |
|---|---|---|
| tint | theme surface (`colLayer0Base`) at 25% | same |
| legibility | 0.70 | 0.70 |
| edgeClear / edgeRange | 0.85 / 0.6 | 0.85 / 0.6 |
| blur | 12 | 3 |
| bezel / refraction | 18 / 48 | 9 / 22 |
| text inset | 16 px (outer margins) | n/a |

In glass mode `colSubtext` (also the calendar's dim days and page placeholders)
is the dimmest text/surface mix that keeps 5:1 against the worst backdrop.
Measured over a white window and a colour-stripe wallpaper, dark and light: body
text ≥ 6.9:1, dim text ≥ 4.9:1, glass offset from the screen ≤ 0.16 px.

Tray: `tray.monochromeIcons` fills only icons drawn as a shape (≥ 30%
transparent, low chroma) with the bar's text colour; `tray.colorIconIds` (id or
title substring) keeps chosen items in colour.

The shader uses techniques also found in MacShell's `liquidglass.frag`; see
[`licenses/`](licenses/README.md).

## mango rules

In `dots/.config/mango/rules.conf`, after the animation rules:

```
layer_rule=blur_lens:1,layer_name:^quickshell:(onScreenDisplay|notificationPopup)$
layer_rule=no_blur:1,no_shadow:1,no_animation:1,layer_name:^quickshell:sidebar(Left|Right)Glass$
layer_rule=no_blur:1,no_shadow:1,layer_name:^quickshell:bar$
```

In glass mode the sidebars use their own layer namespaces,
`quickshell:sidebarLeftGlass` and `quickshell:sidebarRightGlass`: no compositor
blur, shadow or slide there (a slide would move them after their shot). With
`liquidGlass` off they keep `quickshell:sidebarLeft` / `quickshell:sidebarRight`
and the usual slide, blur and shadow. The namespace changes only while a sidebar
is hidden, so turning glass on takes effect the next time it opens; turning it
off (or pinning the left sidebar) applies at once. The bar keeps
`quickshell:bar`; with glass off its rule changes nothing visible: the bar still
blurs through its blur region, and `layer_shadows=0` already leaves layers
without a compositor shadow.
`dots/.config/mango/look.conf` holds the lighter blur (radius 5, brightness 1.1)
and the `blur_lens_*` values.

ext-background-effect-v1 also comes from the `hdr-effects` mango (its wlroots).
In glass mode the panels drop their blur region.

## Reverting

- Look only: set `liquidGlass` to `false`.
- Everything: `git checkout ed5da0fa -- dots/.config/quickshell/ii dots/.config/mango`
  restores the shell and the mango config from before the glass work
  (`ed5da0fa`, "switchwall: give the generated video-restore script the hyprctl
  shim"). Then copy the mango files to `~/.config/mango` and run
  `mmsg dispatch reload_config`. Quickshell reloads the shell by itself.
