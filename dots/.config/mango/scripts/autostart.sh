#!/bin/bash
# Session autostart for mango, the counterpart of ~/.config/scroll/autostart.
# Started once by exec_once in autostart.conf.
# The session ("Mango") runs without uwsm: ~/.local/bin/mango-session imports the environment
# and mango starts mango-session.target itself, so there is no `uwsm finalize` here any more
# (the uwsm-managed mango entry was removed 12/04; see README "Rollback").
/usr/lib/pam_kwallet_init &
# SDR white is applied by `exec=` in autostart.conf (also after each reload).
# Shell: illogical-impulse (ii). ii has its own polkit agent, so polkit-gnome doesn't start here
# (only one agent can register). nm-applet comes from /etc/xdg/autostart (xdg-desktop-autostart.target, pulled in by
# mango-session.target).
# shell-switch is mango-aware since 12/04 (ii-scroll e1fbbd55): it strips Scroll's socket
# variables from qs's env and turns the screen off with mmsg sleep_monitor. Same script as Scroll.
"$HOME/.local/bin/shell-switch" --start
# Scroll's scratchpad-lock.sh and special-ws.sh daemons aren't needed: the dropdown terminal
# keeps the focus via stay_focused, and the special workspace / app scratchpads are built in.
# Audio effects in the background, like ii upstream execs.lua (11/22). Service mode keeps the
# effects running with no window; open the window from the app launcher, `easyeffects -q` quits.
# Wait (max 15s) for ii's tray watcher first: EasyEffects 8 (Qt) only registers its tray icon
# at startup, so launching alongside qs lost the icon (11/22).
( for _ in $(seq 30); do
    busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && break; sleep 0.5
  done
  exec uwsm app -- easyeffects --hide-window --service-mode ) &
# Solaar in the tray (11/22): PRO X 2 is in Host mode (onboard profiles off) at 1600 DPI, so
# Solaar has to run to reapply DPI/report rate after the mouse sleeps or power-cycles.
# Back to on-board (800 DPI, no Solaar needed): solaar config "PRO X 2" onboard_profiles "Profile 5"
uwsm app -- solaar --window=hide &
