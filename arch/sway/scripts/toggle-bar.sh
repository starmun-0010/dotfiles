#!/bin/sh
# toggle-bar.sh -- mod+m bar visibility toggle for sway + waybar.
#
# arch/sway/config binds `$mod+m` to
#   exec --no-startup-id $HOME/.config/sway/scripts/toggle-bar.sh
# (phase 4 symlinks arch/sway -> ~/.config/sway, so the installed path is
# ~/.config/sway/scripts/toggle-bar.sh -- this file).
#
# Why a script instead of a direct swaymsg/pkill bind: waybar has NO IPC or
# query for its current visibility, and its SIGUSR1/SIGUSR2 hooks are
# explicit "show"/"hide" (not toggle) -- so a safe toggle has to track the
# state itself. This script keeps one bit of state in a file under
# $XDG_RUNTIME_DIR (per-user runtime dir, wiped at login):
#
#   state file present  => bar is HIDDEN  => SIGUSR1 (show) + remove file
#   state file absent   => bar is SHOWN   => SIGUSR2 (hide) + create file
#
# First-run correctness: waybar's phase-3 config starts the bar hidden
# ("start_hidden": true), and sway/waybar only start at login -- which is
# also when $XDG_RUNTIME_DIR is created fresh. So "absent" is truthfully
# "hidden" on the very first press even before anything seeds the file.
# arch/sway/config additionally seeds the file at startup
# (`exec ... touch $XDG_RUNTIME_DIR/sway-bar-hidden`) so both paths agree
# from sway's first moment; the seed is belt-and-suspenders, not
# load-bearing -- delete it and this script still behaves.
#
# Phase-9 interaction (hold-to-peek.py): the Meta-key peek bridge READS this
# file on the final key release (present -> hide, absent -> show) and NEVER
# writes it -- this script (mod+m) stays the state file's sole writer, so
# the peek can't desync the toggle. A peek press also shows the bar even
# when this file says "hidden" (peek overrides the pin; hermes-parity, see
# shared/programs/hyprland/hyprland.lua:691-718 and arch/sway/config's exec
# section).
#
# Signals match waybar's hooks (phase-3 arch/waybar config, same as
# shared/programs/waybar/config.jsonc): on-sigusr1 = "show", on-sigusr2 =
# "hide" -- explicit, not toggle, so every press states what it wants
# outright (same reasoning as hermes' hyprland.lua visibility helpers:
# idempotent signals can't desync).
#
# Known limitation (unavoidable without a waybar visibility query): if
# waybar is restarted/crashed outside sway's knowledge, the state file can
# desync from reality; the press after a desync "corrects" the tracked
# state, so one wrong press re-syncs it.

set -u

# sway guarantees XDG_RUNTIME_DIR under a systemd user session, but fall
# back to /tmp so the script never dies on an unset var (worst case: state
# lost at reboot, which the first-run logic above already handles).
STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/sway-bar-hidden"

# Don't flip state if there's no waybar to receive the signal -- otherwise
# a press while waybar is down (e.g. phase 2, before waybar is started)
# would leave the file lying about the bar's actual state. Exit non-zero
# so the failure is visible if the script is ever run by hand.
if ! pgrep -x waybar >/dev/null 2>&1; then
    echo "toggle-bar: waybar is not running; state unchanged" >&2
    exit 1
fi

if [ -f "$STATE_FILE" ]; then
    # tracked as hidden -> ask waybar to show, then clear the state
    if pkill -USR1 -x waybar; then
        rm -f "$STATE_FILE"
    fi
else
    # tracked as shown -> ask waybar to hide, then set the state
    if pkill -USR2 -x waybar; then
        touch "$STATE_FILE"
    fi
fi
