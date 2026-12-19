# ii-mango

[end-4's illogical-impulse](https://github.com/end-4/dots-hyprland) Quickshell desktop, ported from Hyprland to [mango](https://github.com/mangowm/mango) (mangowm).

The shell talks to mango's IPC directly. The bar, overview, sidebars, lock screen and region tools run without Hyprland as the compositor.

> [!IMPORTANT]
> These are the dotfiles of one desktop, shared as they are. The mango config is written for a single 1920x1080 280 Hz HDR monitor on `DP-1`, and `./setup` does not install it. Read [Install](#install) before you run anything.

## What you get

**The shell**

- Two styles, switched with `Ctrl+Super+P`: `ii` (Material, colored from the wallpaper) and `waffle` (Windows 11 look, still a work in progress upstream)
- App search, clipboard history, emoji picker and a cheatsheet that reads the keybinds from your mango config
- Region tools: screenshot, Google Lens, text recognition, on-screen translation and recording
- Optional [liquid glass](LIQUID_GLASS.md) sidebars and bar, in the style of macOS Tahoe (off by default; tested only with the [`hdr-effects` mango](#1-mango))

**The mango port**

- Mango's tags act as workspaces 1-10 in the bar and the overview, tracked per monitor
- Named scratchpads, such as the dropdown terminal, show up as special workspaces
- `modules/compat/` stands in for Quickshell's Hyprland module, so most of the upstream code stays unchanged
- A session launcher, `mango-session`, that sets up systemd and the portals without uwsm
- With HDR on, the brightness slider changes the SDR brightness (needs the [patched mango](#1-mango))

## Requirements

- Arch Linux or a derivative. The installer still has upstream's Fedora, Gentoo and Nix paths, but they are not tested with mango.
- systemd
- mango, see [step 1](#1-mango)

## Install

> [!WARNING]
> `./setup` comes from upstream. It runs a full system upgrade, removes some conflicting `-git` packages, and installs the Hyprland packages because the shell uses several of their tools. It also **replaces** folders such as `~/.config/quickshell`. Say yes when it offers to make a backup.

### 1. mango

This config is used with a patched mango, the [`hdr-effects` branch](https://github.com/francomeisterm/mango/tree/hdr-effects). It combines HDR with blur, shadows and rounded corners, and adds the SDR brightness control.

```sh
git clone -b hdr-effects https://github.com/francomeisterm/mango.git
cd mango
meson setup build -Dbuildtype=release && ninja -C build
install -Dm755 -t ~/.local/bin build/mango build/mmsg
```

> [!IMPORTANT]
> Updating? Rebuild mango from `hdr-effects` first. The mango config uses options that only newer builds know, and an older build reports them: `Unknown keyword: blur_lens_legibility` (also `blur_lens_luma`, `blur_lens_passes`) from a build before the glass legibility patch, `Unknown keyword: blur_lens_strength` and `Unknown layer rule option: blur_lens` from one without the lens at all. Liquid glass ([LIQUID_GLASS.md](LIQUID_GLASS.md)) stays off until mango has the lens.

The stock `mangowm` package is not tested with this config, and the SDR brightness control will not work on it. To try it, link it to where the session expects it:

```sh
mkdir -p ~/.local/bin
ln -s /usr/bin/mango /usr/bin/mmsg ~/.local/bin/
```

### 2. The shell

```sh
git clone --recurse-submodules https://github.com/francomeisterm/ii-mango.git
cd ii-mango
./setup install --core --skip-hyprland
```

`--core` leaves your fish, fontconfig, terminal and other app configs alone, and `--skip-hyprland` leaves out the Hyprland config. For all the options, run `./setup install -h`.

Then install what the mango session needs on top:

```sh
sudo pacman -S --needed swayidle grim satty flameshot qt6ct xdg-desktop-portal-wlr capitaine-cursors
```

### 3. The mango session

`./setup` skips these files on purpose. If you already have a `~/.config/mango`, move it away first. From the `ii-mango` folder:

```sh
mkdir -p ~/.config/xdg-desktop-portal ~/.config/systemd/user ~/.local/bin ~/.local/lib
cp -r dots/.config/mango ~/.config/
cp dots/.config/xdg-desktop-portal/mango-portals.conf ~/.config/xdg-desktop-portal/
cp dots/.local/bin/* ~/.local/bin/
cp -r dots/.local/lib/ii-ddc ~/.local/lib/
ln -s ~/.config/mango/session/mango-session.target ~/.config/systemd/user/
sed "s|/home/furansi|$HOME|" dots/.config/mango/session/mango.desktop | sudo tee /usr/share/wayland-sessions/mango.desktop
```

### 4. Make it yours

Edit these in `~/.config/mango/` before you log in:

| File | Change |
| :--- | :--- |
| `monitors.conf` | Monitor name, resolution and refresh rate. Remove the `hdr` options if you don't use HDR. |
| `config.conf` | Your terminal, file manager and browser |
| `scripts/autostart.sh` | Remove what you don't use: KWallet, EasyEffects, Solaar (Logitech) |
| `binds.conf` | Some binds start apps you may not have, such as Zed, btop and `jp-translate` (not in this repo) |
| `rules.conf`, `input.conf` | Window rules for specific apps and games, and one mouse's settings |

Check the config, then log out and pick **Mango** in your login screen:

```sh
~/.local/bin/mango -c ~/.config/mango/config.conf -p
```

## Keybinds

Press `Super+/` for the full list.

| Keys | Action |
| :--- | :--- |
| `Super` (tap) or `Super+Space` | Search |
| `Super+Return` | Terminal |
| `` Super+` `` | Dropdown terminal |
| `Super+E` / `Super+W` | File manager / browser |
| `Super+Q` | Close window |
| `Super+1` to `Super+0` | Go to workspace 1-10 |
| `Super+Shift+1` to `Super+Shift+0` | Move the window there and follow it |
| `Super+Tab` | Overview of all workspaces |
| `Alt+Tab` | Window switcher |
| `Super+\` | Next layout: tile, scroller, dwindle, monocle, grid and more |
| `Super+A` / `Super+N` | Left / right sidebar |
| `Super+V` / `Super+.` | Clipboard history / emoji |
| `Super+Shift+S` | Screenshot a region |
| `Super+Shift+X` / `Super+Shift+T` | Copy text from the screen / translate the screen |
| `Super+F2` / `Super+F3` | HDR: SDR brightness down / up |
| `Super+I` | Settings |
| `Super+L` | Lock |
| `Ctrl+Super+T` | Change wallpaper |
| `Ctrl+Super+R` | Restart the shell |
| `Ctrl+Alt+Delete` | Session menu |

## Where things are

| Path | What |
| :--- | :--- |
| `dots/.config/quickshell/ii/` | The shell |
| `dots/.config/quickshell/ii/modules/compat/` | The mango backend |
| `dots/.config/mango/` | The mango config, with [detailed notes](dots/.config/mango/README.md) |
| `dots/.local/bin/` | `mango-session`, `shell-switch`, `sdr-nits` and the recording toggle |
| `sdata/`, `setup` | Upstream's installer |

## Troubleshooting

- **The shell doesn't start or looks broken:** run `qs -c ii` in a terminal and read the errors.
- **The session ends right after login:** read mango's log with `journalctl --user -t mango`.

For the shell itself, see the [illogical-impulse documentation](https://ii.clsty.link). Please don't report problems with this port to upstream.

## Credits

- [end-4](https://github.com/end-4/dots-hyprland) and contributors, for illogical-impulse. Their [original README](.github/README.upstream.md) has screenshots and the full credits.
- [mangowm](https://github.com/mangowm/mango), for mango
- [Quickshell](https://quickshell.org)
- [MacShell](https://github.com/0-ss/MacShell), whose liquid glass shader shares techniques with ours (MIT, see [`licenses/`](licenses/))

Licensed under the [GPL-3.0](LICENSE), like upstream. Code from other projects is listed in [`licenses/`](licenses/).
