# Liquid glass (macOS Tahoe style) on mango

The ii sidebars and the floating top bar can be drawn as liquid glass: a shader
(`modules/common/widgets/shaders/liquidglass.frag`) bends what is behind them
through a curved bevel, blurs it, pulls its brightness towards the theme so text
stays readable, and lights the rim. The OSD, notifications and tray menus stay on
mango's compositor lens (`blur_lens`), which is live.

## Turning it on and off

`~/.config/illogical-impulse/config.json`, `appearance.transparency`:

| key | effect |
|---|---|
| `enable` | ii transparency; liquid glass needs it on |
| `liquidGlass` | `true` = shader glass on the sidebars and bar; `false` = the old look, no restart needed |
| `liquidGlassDebug` | refraction, blur, rim, tint, legibility and edgeClear all 0: the glass must then match the screen exactly (alignment tests) |

The sidebars fall back to the plain fill when `sidebar.hug` is on, when the left
sidebar is pinned, or when the bar auto-hides. Bar glass needs a floating
(`bar.cornerStyle: 1`), top bar.

## Where the picture comes from

- Sidebars: `GlassScreenshot.qml`. One ScreencopyView shot of the whole output,
  taken on every open while the window is still unmapped; the slide starts once
  it is there (or after 250 ms, on the plain fill). Never `live`: the glass would
  capture itself. The capture ends when the sidebar unmaps or its screen goes away.
- Bar: `GlassWallpaper.qml`. The wallpaper, laid out like ii's Background
  (cover, × `background.parallax.workspaceZoom`, centred). Off when workspace or
  sidebar parallax is on.

The panels ignore exclusive zones (`ExclusionMode.Ignore`) and keep clear of the
bar with their own margins (`Appearance.barReserved`, from the same
`Appearance.barExclusiveZone` the bars use), so their position on the output is
known and the glass lines up. Setting a PanelWindow's `exclusiveZone` resets its
`exclusionMode` to Normal: the sidebars set zone, then mode, in `syncExclusion()`.

## Presets (Appearance.qml)

| | sidebars | bar |
|---|---|---|
| tint | theme surface (`colLayer0Base`) at 25% | same |
| legibility | 0.70 | 0.70 |
| edgeClear / edgeRange | 0.85 / 0.6 | 0.85 / 0.6 |
| blur | 12 | 3 |
| bezel / refraction | 18 / 48 | 9 / 22 |
| text inset | 16 px (outer margins) | n/a |

In glass mode `colSubtext` (and the calendar's dim days and page placeholders) is
the dimmest text/surface mix that keeps 5:1 against the worst backdrop.
Measured 2026-12-17 over a white window and a colour-stripe wallpaper, dark and
light: body text ≥ 6.9:1, dim text ≥ 4.9:1; alignment ≤ 0.16 px.

Tray: `tray.monochromeIcons` fills only icons drawn as a shape (≥ 30% transparent,
low chroma) with the bar's text colour; `tray.colorIconIds` (id or title
substring) keeps chosen items in colour.

## mango rules (~/.config/mango/rules.conf)

```
layer_rule=blur_lens:1,layer_name:^quickshell:(onScreenDisplay|notificationPopup)$
layer_rule=no_blur:1,no_shadow:1,no_animation:1,layer_name:^quickshell:(sidebarLeft|sidebarRight)$
layer_rule=no_blur:1,no_shadow:1,layer_name:^quickshell:bar$
```

No slide on the sidebars: it would move them after their shot. `look.conf` holds
the blur and `blur_lens_*` values for the compositor lens.

## Dependency on the mango fork

- `blur_lens` exists only in the self-built mango fork (branch `hdr-effects`).
- The glass panels drop their ext-background-effect-v1 blur region in glass mode.
  On mango that protocol, too, comes only from the fork (Scroll's vendored
  wlroots, mango `e4a5d29a` + `947092d4`); upstream mango has neither.
- Direct scanout of fullscreen games in HDR relies on the fork's plane colour
  pipeline. The screen corners hide over a fullscreen window through the toplevel
  list; before that they kept four Overlay surfaces mapped and blocked scanout.

## Reverting

- Look only: set `liquidGlass` to `false`.
- mango rules: `git -C ~/.config/mango revert 73b421d` (look.conf: `97bbebc`),
  then `mmsg dispatch reload_config`.
- Code: the live checkout's `main` was moved to the `glass` branch. The previous
  `main` is kept as `main-pre-glass-20261217`:
  `git -C ~/Projects/ii-mango reset --hard main-pre-glass-20261217`. Run it only
  when the screen isn't locked: the live shell reloads from this tree.

Backups from before the work: `~/Documents/backups/*20261217-tahoe-qsglass*`.
