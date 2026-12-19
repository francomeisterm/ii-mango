# Liquid glass (macOS Tahoe style) on mango

Optional, off by default. The floating top bar, both sidebars, the session screen
and the overview search are drawn as separate pieces of glass ("tiles"), with no
panel slab behind them. The compositor does the glass: mango's `blur_lens` blurs
what is live behind each tile, bends it at the tile's rounded edge, lights the
bevel and pulls the backdrop's brightness towards the theme so text stays readable.
The OSD and notification popups get the same lens.

> [!IMPORTANT]
> `blur_lens` exists only in the [`hdr-effects` mango](README.md#1-mango) (the
> `glass-legibility` patch). ii checks the running mango binary once at start; on
> any other mango, on Hyprland or on another compositor, liquid glass turns itself
> off and ii uses its normal transparency. Without the lens the tiles are only a
> light tint over plain blur, and dark-theme text over bright windows can't be read.
> Tested on one 1920x1080 HDR monitor.

## Turning it on and off

`~/.config/illogical-impulse/config.json`, `appearance.transparency`:

| key | effect |
|---|---|
| `enable` | ii transparency; liquid glass needs it on |
| `liquidGlass` | `true` = glass tiles; `false` (default) = the normal look. No restart needed |

The sidebars use the normal look when `sidebar.hug` is on; the detached left
sidebar is a normal window with its plain fill. Bar glass needs the floating bar
(`bar.cornerStyle: 1`) with its background on.

## Tiles

- `modules/common/widgets/GlassTile.qml`: one tile. Its shader
  (`shaders/glasstile.frag`) draws only what sits on top of the lens: the theme
  tint, a rim light, a glint that follows the pointer and a dark hairline. It never
  samples the backdrop, so nothing is captured.
- `services/GlassTiles.qml`: every visible tile registers its body here, per window.
- `modules/common/widgets/GlassTileRegion.qml`: one BlurRegion per tile of a
  window. A window's blur region is its tiles, and mango gives each region box its
  own lens, so each tile is a separate piece of glass. The lens takes at most 32
  boxes per surface, so long lists (chat messages, notifications) stay flat inside
  one card instead of a tile each.
- A window in glass mode uses its own layer namespace, which the lens rule
  matches: `quickshell:barGlass`, `quickshell:sidebarLeftGlass`,
  `quickshell:sidebarRightGlass`, `quickshell:sessionGlass`. Quickshell can't
  rename a mapped layer surface, so the sidebars switch namespace while hidden
  and the bar recreates its window when glass is turned on or off.

Per surface:

- Bar: tiles for the left group, each centre group and the right group (tray and
  indicators); 36 px high, pill radius, no separators.
- Right sidebar: header, quick toggles, each card; the notification list is one
  card.
- Left sidebar: the tab switcher, the status pill, one content card shared by
  all pages (it sits outside the swipe view, so only the content moves), the
  suggestions and the input box. The card shrinks to the empty-state icon and
  text, and animates its real size. Pinned keeps its exclusive zone. Message
  bubbles get a more solid fill, solved for long text (below).
- Session screen: one tile per button and the title.

## mango options

`dots/.config/mango/look.conf`:

| option | value | meaning |
|---|---|---|
| `blur_lens_strength` | 46 | px the backdrop is bent at the edge |
| `blur_lens_width` | 22 | px the bevel reaches in |
| `blur_lens_chroma` | 0.12 | red/blue split in the bevel |
| `blur_lens_edge_light` | 0.25 | light in the bevel |
| `blur_lens_magnify` | 0.02 | magnification |
| `blur_lens_legibility` | 0.70 | how far the backdrop's brightness is pulled towards `blur_lens_luma` (0 = not at all) |
| `blur_lens_luma` | 0.10 | the brightness it is pulled to |
| `blur_lens_passes` | 2 | blur passes under the lens |

The blur itself is the normal mango blur (`blur_params_*`, radius 5, 3 passes,
brightness 1.1).

`dots/.config/mango/rules.conf`, after the animation rules:

```
layer_rule=blur_lens:1,layer_name:^quickshell:(onScreenDisplay|notificationPopup)$
layer_rule=blur_lens:1,layer_name:^quickshell:(sidebarLeftGlass|sidebarRightGlass|sessionGlass|overview|barGlass)$
```

## Theme sync (luma and legibility)

The values in `look.conf` are the dark theme's, used from mango's start until the
shell is up. `services/GlassLens.qml` sends the current theme's values with
`setoption` whenever the theme changes or glass is turned on, and sends
`blur_lens_legibility 0` when glass is off (the OSD and popups then keep the
plain lens):

| | dark | light |
|---|---|---|
| `blur_lens_legibility` | 0.70 | 0.62 |
| `blur_lens_luma` | 0.10 | 0.97 |
| tile tint | black 14% | white 16% |

These and the readability targets live in `modules/common/Appearance.qml`:
dim text 4.7:1 and accents 5.2:1 against the worst backdrop the lens can give
(`glassTileWorstBackdrop`), long text (chat messages) 8.5:1 in that model, which
reads as at least 7:1 on screen.

### reload_config

A mango config reload resets every `setoption` value to the config file, so in
the light theme the lens would fall back to the dark values. GlassLens re-sends
them after every save of `~/.config/mango/config.conf` or a file it sources
(mango reloads on save). The `Super+Shift+C` bind
runs `mmsg dispatch reload_config` and then `qs -c ii ipc call glassLens apply`.
After a reload started some other way, run that IPC call yourself.

IPC (`qs -c ii ipc call glassLens ...`): `apply`, `legibility <value|default>`,
`passes <n>`.

## Reverting

- Look only: set `liquidGlass` to `false`.
- The tag `glass-before-cleanup` is the tile system together with the earlier
  screenshot-based glass, before that was removed.
- Everything: `git checkout ed5da0fa -- dots/.config/quickshell/ii dots/.config/mango`
  restores the shell and the mango config from before the glass work. Then copy
  the mango files to `~/.config/mango` and run `mmsg dispatch reload_config`.
  Quickshell reloads the shell by itself.

## Acknowledgment

The first version of this glass refracted a screenshot in a shader that used
techniques also found in MacShell's `liquidglass.frag`
(https://github.com/0-ss/MacShell, MIT). That shader is gone and no code from it
remains, so its licence copy was removed from `licenses/`.
