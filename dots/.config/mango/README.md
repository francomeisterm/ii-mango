# mango config (ported from Scroll 2026-12-04; Scroll and uwsm dropped since)

Mango session for the patched build in `~/Projects/mango` (branch `hdr-effects`: upstream
`wl-only` with HDR on the Vulkan renderer, the scenefx effects restored, and the `sdr_nits`
dispatch), installed as `~/.local/bin/mango` and `~/.local/bin/mmsg`.
It is the only session now: Scroll and uwsm were removed, and mango runs natively through
`~/.local/bin/mango-session`. The ii-mango repo (`dots/`) holds this folder and the session
files listed below.

## Files

| File | What |
| :--- | :--- |
| `config.conf` | Entry point: variables, the VRR state file, the `source=` list |
| `env.conf` | `WLR_RENDERER=vulkan` (also in `session/env-mango`) |
| `monitors.conf` | DP-1 280 Hz, HDR + EDID luminance, `hdr_depth`, tearing |
| `look.conf` | Gaps, border, radius, colors, cursor, dim, shadows, blur, animations, overviews |
| `layout.conf` | Tile (mango default) layout, scroller settings, tags, special workspace, scratchpads, focus behaviour |
| `input.conf` | Keyboard, mouse, PRO X 2 device rule |
| `rules.conf` | Window rules (floats, games, tags, scratchpads) and ii layer rules |
| `binds.conf` | Window/workspace/media binds (Scroll's `config` binds) |
| `shell-ii.conf` | ii shell binds (Scroll's `shell-ii.conf`) |
| `autostart.conf` | `exec_once` autostart script, `exec` SDR-white re-apply |
| `scripts/autostart.sh` | Session start: kwallet, ii, EasyEffects, Solaar |
| `scripts/vrr-toggle.sh` | Super+F12 |
| `scripts/vm-mode.sh` | Super+Alt+F1 virtual-machine key mode + notification |
| `scripts/screenshot.sh` | Print / Ctrl+Print on the focused output |
| `scripts/ii-settings-toggle.sh` | Super+I, `mmsg` version |
| `scripts/fuzzel-emoji.sh` | Copy of Scroll's (emoji fallback when ii isn't running) |
| `scripts/launch_first_available.sh` | Runs the first installed command of a list (ii's volume mixer setting) |
| `session/env` | Session-wide env (cursor, Qt, Electron), read by `mango-session`. Not in git yet: move `~/.config/uwsm/env` here |
| `session/env-mango` | Session env (renderer, PATH), read by `mango-session` after `session/env` |
| `session/mango-session.target` | Native session target (upstream's + `xdg-desktop-autostart.target`), symlinked from `~/.config/systemd/user/` |
| `session/mango.desktop` | Copy of the greeter entry in `/usr/share/wayland-sessions/` |

Outside this folder (in ii-mango's `dots/` unless noted):

- `/usr/share/wayland-sessions/mango.desktop` (**Mango**, the only session entry; copy in `session/`): runs `~/.local/bin/mango-session`. That script builds the login env (/etc/profile, environment.d, `session/env` + `session/env-mango`, falling back to the old `~/.config/uwsm/` copies), imports it into systemd/dbus, runs mango (log: `journalctl --user -t mango`), and on exit, crash included, stops `mango-session.target`/`graphical-session.target` and restores the manager env. mango itself starts `mango-session.target`, which pulls in graphical-session.target (tweaker, portals, Sunshine, ...) and XDG autostart.
- `~/.config/xdg-desktop-portal/mango-portals.conf`: wlr for ScreenCast/Screenshot, gtk for the rest; Inhibit, GlobalShortcuts and InputCapture off.
- `~/.local/bin/shell-switch`: starts ii, the clipboard watcher and swayidle (`--start` at login, `--restart-ii` on Ctrl+Super+R, `--restart-idle`, `--dpms`).
- `~/.local/bin/sdr-nits` and `~/.local/lib/ii-ddc/ddcutil` (were `scroll-sdr-nits` and `noctalia-ddc-scroll`): SDR white on the HDR output, shared state `~/.local/state/hypr-sdr-nits`.
- `~/.local/state/mango/vrr.conf` (not in git): the Super+F12 state. It is created on the first toggle.

Check after edits, as furansi (`~` and `./` resolve against `$HOME`):
`mango -c ~/.config/mango/config.conf -p`. Saving any sourced file reloads the running session.

## Scroll → mango (migration notes, 12-04)

| Scroll | mango |
| :--- | :--- |
| `output DP-1 mode 1920x1080@280.002Hz` | `monitor_rule=name:^DP-1$,…,refresh:280.002` |
| `hdr on`, `render_bit_depth 10` | `hdr:1` + `hdr_max_lum:446,hdr_max_avg_lum:446` (EDID), `hdr_depth=2` (HDR10) |
| `adaptive_sync fullscreen` | `vrr:0` on the monitor + `vrr_only_fullscreen:$vrr_fs` on every window |
| `allow_tearing yes` + per-game `allow_tearing yes` | `allow_tearing=2` + per-game `force_tearing:1` |
| `sdr_nits` (scroll-sdr-nits) | `mmsg dispatch sdr_nits,N` (`sdr-nits`, same state file `~/.local/state/hypr-sdr-nits`) |
| `gaps inner 4`, `gaps outer 1` | `gap_inner_*=8`, `gap_outer_*=5` (Scroll puts the inner gap on both sides of a window: 8 between windows, 5 at the edge) |
| `default_border pixel 1`, `border_radius 18` | `border_px=1`, `border_radius=18` |
| `shadow … floating only` | `shadows=1`, `shadow_only_floating=1`, size/blur 20, offset 0 2, `0x00000040` |
| `dim true dim_color #0000000D` | `dim_enable=1`, `dim_unfocused_color=0x0000000d` |
| `blur_passes 3`, `blur_style 10 0.89 1 0.5 0.05`, `window_blur off` | `blur=1`, `blur_layer=1`, `blur_params_*`, `window_rule=no_blur:1,app_id:.*` |
| `client.focused` / `unfocused` | `focus_color=0x89b4faff`, `border_color=0x595959ff` |
| `seat seat0 xcursor_theme capitaine-cursors 24` | `cursor_theme`, `cursor_size` |
| animations: outCubic 150 ms, open 100 ms, `style scale` | `animation_curve_*=0.33,1,0.68,1`, durations 150/100, `animation_type_open=zoom` |
| scrolling layout: width 0.5, `layout_widths`, `maximize_if_single` | since 12-04 every tag uses mango's default `tile` (new window = master at 0.55, others stack right); the Scroll-like `scroller` is still on Super+Backslash: `scroller_default_proportion=0.5`, preset `0.333,0.5,0.667,1.0` (Super+R), proportion 1.0 when single |
| `focus_wrapping no` | `focus_cross_tag=0` (focus stops at the strip ends) |
| `focus_follows_mouse yes`, `focus_on_window_activation focus` | `sloppy_focus=1`, `focus_on_activate=1`, `warp_cursor=0` |
| input: numlock, us, 250/40, flat 0, PRO X 2 | `numlock_on=1`, `xkb_rules_layout=us`, `repeat_*`, `mouse_accel_profile=1`, `device_rule=name:Logitech PRO X 2,…` |
| workspaces 1-10 | tags 1-10 (`tag_num=10`, so Super+0 = tag 10) |
| `workspace number N` / `move container … ; workspace` / `move container` (stay) | `view,N` / `tag,N` (follows) / `tagsilent,N` |
| `workspace prev/next_on_output` (Ctrl+Super+arrows, PgUp/PgDn, wheel) | `viewtoleft/right_have_client` (only occupied tags, like sway's existing workspaces), `tag_carousel=1` wraps |
| `move container to workspace prev/next_on_output` | `tagtoleft/right` |
| `focus` / `move` left/right/up/down | `focusdir` / `move_client` |
| `resize shrink/grow width 10 ppt` | `resizewin,-192,+0` / `+192,+0` |
| `toggle_size this 1.0 1.0` (Super+D) | `togglemaximizescreen` |
| `fullscreen`, `fullscreen toggle application`, `floating toggle`, `sticky toggle` | `togglefullscreen`, `togglefakefullscreen`, `togglefloating`, `toggleglobal` |
| `kill`; zap via `scrollmsg -t get_tree` pid + `kill -9` | `killclient`; `killclient,force` (mango sends SIGKILL to the window's pid itself, no `mmsg` round trip) |
| `floating_modifier $mod normal` | `mousebind=SUPER,btn_left,moveresize,curmove` / `btn_right … curresize` |
| `bindsym --locked` | `bindl` |
| `bindsym --release Super_L` | `bindr=SUPER,Super_L` |
| `bindcode $mod+87` (numpad) | `bind=SUPER,code:87` |
| `mode virtual-machine` | `key_mode=virtual-machine` + `scripts/vm-mode.sh` |
| `reload` | `reload_config` (and auto-reload on save) |
| `uwsm stop` | `quit` (Super+Shift+E, ii's and wlogout's logout) |
| Super+S special workspace (special-ws.sh) | `toggle_special_tag` (tag 0: a tiled overlay, `special_dim=0.2`, 10 px gaps) |
| Super+Alt+S send to/from special | `tag_special_tag` |
| Super+` dropterm (dropterm script + scratchpad-lock.sh) | `toggle_named_scratchpad,^kitty-dropterm$,…` + rule `is_named_scratchpad:1,stay_focused:1,width:0.7,height:0.55` |
| special:music / communication / sysmon (special-ws.sh app) | named scratchpads for `spotify`, `vesktop`, `btop-special` (Super+Alt+M, Super+Shift+D, Ctrl+Shift+Esc) |
| `assign … workspace number 4/5` | `window_rule=tags:4` / `tags:5` |
| `for_window … floating enable, resize set …, move position …` | `is_floating:1,width:…,height:…,offset_x/offset_y` |
| games: `fullscreen enable, allow_tearing yes, inhibit_idle fullscreen` | `is_fullscreen:1` (titled window only), `force_tearing:1`, `idle_inhibit_when_focus:1` |
| autostart: `uwsm finalize SWAYSOCK I3SOCK SCROLLSOCK …` | nothing: `mango-session` imports the env, mango starts `mango-session.target` |
| `scroll-sdr-nits apply` in autostart | `sdr-nits apply` as `exec=` in autostart.conf, which also re-applies after each reload |
| `shell-switch --start` | the same `shell-switch --start` (mango only now, screen-off via `mmsg dispatch sleep_monitor`) |
| `uwsm app -- <app>` (`$app` in binds, scratchpads, autostart) | the app started directly |

## Added with mango

- Super+Tab opens the workspace overview, a grid of all 10 tags. You can click a tag, or drag windows between tags.
- Super+Alt+Tab shows the same overview as a vertical strip, and Super+Shift+Tab shows only the occupied tags.
- ii's own overview moved to Ctrl+Super+Tab.
- Tag switching animates vertically (`tag_animation_direction=0`) to match the strip.
- Super+Shift+O opens the window overview, Super+Shift+J the jump hints, and Alt+Tab / Alt+Shift+Tab the thumbnail switcher.
- Super+R cycles the window width through 1/3, 1/2, 2/3 and full.
- Super+Backslash cycles the layout: tile (default), scroller, dwindle (the ii-like layout from Scroll 11/9-11/27), monocle, grid.
- To give one tag its own layout, add `tag_rule=id:N,layout_name:…`.
- Super+Ctrl+Alt+arrows move a window into or out of a scroller column.
- Super+Shift+F12 runs `togglehdr`, which lasts until the next reload.
- Border colors show the window state: pinned windows are mauve, overlays peach and scratchpads teal. Maximized windows stay blue.

## Intentional differences and losses

- **Numbered special workspaces 1-10 (Ctrl+Super+N, Ctrl+Super+Shift+N).**
  - mango has a single special workspace, so every number opens or sends to that one. The binds stay for muscle memory.
  - Separate groups would need tags beyond `tag_num`, which the workspace overview would then show as normal tags.
  - Scroll's 5-window cap and its close-when-empty behaviour are gone.
- **App specials are floating scratchpads, not tiled special workspaces.**
  - They open at 95% × 93% with no dimmed backdrop.
  - Only one scratchpad shows at a time (`single_scratchpad=1`), as with Scroll's specials.
  - The ii bar's special-workspace pill won't show for them.
- **Dropterm focus lock.**
  - `stay_focused` keeps new windows and activation requests from taking the focus.
  - A mouse click on another window still moves the focus. Scroll's `mode scratchpad` also blocked the keyboard.
- **VRR toggle (Super+F12).**
  - The toggle switches VRR for fullscreen windows on and off, which is what `game-novrr` needs. It writes `~/.local/state/mango/vrr.conf`, and mango's auto-reload picks the change up.
  - The output only changes at the next focus or fullscreen change, because mango re-checks VRR then.
  - The reload also re-applies the monitor rule, which resets a runtime `togglehdr`, and the `exec=` line re-applies the SDR white. If a reload flickers HDR, that is the cost of each toggle.
  - Scroll's `adaptive_sync toggle` went to always-on or off. Always-on would be `vrr:1` in the monitor rule.
- **SDR white on reload.**
  - Fixed 12-04 in the build (mango `acbfc6cd`): a reload only re-applies `sdr_nits` / `sdr_gamut` when their value in the config changed, so the slider's value survives reloads and there is no brightness blip.
  - Still keep `sdr_nits=` out of the config: the `exec=` line in `autostart.conf` restores the saved value at login.
- **Super+Alt+M was bound twice on Scroll**: to music and, with `--locked`, to the mic toggle. It is music here. The mic toggle is Alt+XF86AudioMute (and XF86AudioMicMute).
- **Moving a window to the next or previous workspace** (Super+Shift+PgUp/PgDn, Ctrl+Super+Shift+arrows, Super+Shift/Alt+wheel) follows the window in mango (`tagtoleft/right`). Scroll stayed. It also goes to the adjacent tag even when that tag is empty.
- **Alt+Tab** is now the switcher, so games and RDP no longer receive it. VM mode (Super+Alt+F1) or the app's shortcut inhibitor gets it back.
- **No mango counterpart** for these Scroll features:
  - `focus_flash` (the opacity dip on focus change). The focus animation fades the dim and border instead.
  - `crossfade` and `window_size decay 20` (resize animations).
  - Blur of the workspace under the special workspace (Scroll's `special_blur`). It was off on Scroll anyway.
  - The 10-bit SDR output (`render_bit_depth 10` without HDR). HDR10 comes from `hdr_depth=2` while HDR is on.
- **Layer blur samples the cached wallpaper** (`blur_optimized=1`), like ii's xray layers on Hyprland. For real blur over windows, set it to 0, which costs more GPU.
- **`hdr_min_lum` does nothing** on wlroots 0.20.x. It is set for later.
- **The game fullscreen rules need a titled window.** Untitled Proton helper windows don't go fullscreen; mango's FAQ explains why.
- **The dropterm and app specials are scratchpads on the current monitor only.** That doesn't matter on one monitor.

## Scripts in ~/.local/bin that still speak only Scroll

These are not in ii-mango and need a mango path before they work:

- **`game-novrr`**: `scrollmsg output DP-1 adaptive_sync off|fullscreen`. A mango path would run `~/.config/mango/scripts/vrr-toggle.sh off` and then `on`, or a per-game window rule with `vrr_only_fullscreen:0`.
- **`monitor-hdr-auto`**: `scrollmsg -t get_tree` and `subscribe`. The mango replacements are `mmsg get all-clients` (appid/pid/is_focused) and `mmsg watch focusing-client` / `all-clients`.
- **`jp-translate`**: `scrollmsg -t get_tree` for the window list. `mmsg get all-clients` has `foreign_toplevel_id`, x/y/width/height and `is_visible`. Without that path, the region picker falls back to having no window list.
- **`sunshine-headless-prep`**: disables Sunshine's virtual input devices on the live desktop through `scrollmsg input … events disabled`. mango has no runtime input toggle. The nearest option is a `device_rule=name:libvirtualhid …,send_events_mode:1` behind a variable plus a reload.

These are not Scroll-specific: `headless-faugus`, `sunshine-headless-start` and the `swaymsg` half of `sunshine-headless-prep` target the headless sway instance (`/run/user/1000/sway-headless.sock`).
`gsr-toggle.sh`, `discord-game-alias` and `xdpw-chooser` don't talk to the compositor.

## Removing mango

```sh
sudo rm /usr/share/wayland-sessions/mango.desktop
rm ~/.local/bin/mango-session ~/.config/systemd/user/mango-session.target
rm ~/.config/xdg-desktop-portal/mango-portals.conf
rm -r ~/.local/state/mango
```
