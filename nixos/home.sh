#!/bin/bash

if [ "$USER" == "hermes" ];
then
    source ./hermes.sh
elif [ "$USER" == "muqsit" ];
then
    source ./machine.sh
fi


if ! [ -L "$HOME/.config/kanata" ] || ! [ -e "$HOME/.config/kanata" ];
then
	ln -sfn "$PWD/programs/kanata" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/picom" ] || ! [ -e "$HOME/.config/picom" ];
then
	ln -sfn "$PWD/programs/picom" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/rofi" ] || ! [ -e "$HOME/.config/rofi" ];
then
	ln -sfn "$PWD/programs/rofi" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/starship" ] || ! [ -e "$HOME/.config/starship" ];
then
	ln -sfn "$PWD/programs/starship" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/wezterm" ] || ! [ -e "$HOME/.config" ];
then
	ln -sfn "$PWD/programs/wezterm" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/nvim" ] || ! [ -e "$HOME/.config" ];
then
	ln -sfn "$PWD/programs/nvim" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/zellij" ] || ! [ -e "$HOME/.config/zellij" ];
then
	ln -sfn "$PWD/programs/zellij" "$HOME/.config/"
fi


if ! [ -L "$HOME/.config/nushell" ] || ! [ -e "$HOME/.config/nushell" ];
then
	ln -sfn "$PWD/programs/nushell" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/stylua" ] || ! [ -e "$HOME/.config/stylua" ];
then
	ln -sfn "$PWD/programs/stylua" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/i3blocks" ] || ! [ -e "$HOME/.config/i3blocks" ];
then
	ln -sfn "$PWD/programs/i3blocks" "$HOME/.config/"
fi

if ! [ -d "$HOME/.config/i3" ];
then
	mkdir -p "$HOME/.config/i3"
fi

if ! [ -L "$HOME/.config/i3/config" ] || ! [ -e "$HOME/.config/i3/config" ];
then
	ln -sfn "$PWD/programs/i3/config.hermes" "$HOME/.config/i3/config"
fi

if ! [ -L "$HOME/.omnisharp" ] || ! [ -e "$HOME/.omnisharp" ];
then
	ln -sfn "$PWD/programs/omnisharp" "$HOME/.omnisharp"
fi

if ! [ -L "$HOME/.config/waybar" ] || ! [ -e "$HOME/.config/waybar" ];
then
	ln -sfn "$PWD/programs/waybar" "$HOME/.config/"
fi

# hyprland.lua is symlinked by file, not by directory, like i3/config --
# Hyprland itself writes other files into ~/.config/hypr/ (hyprlock.conf,
# hypridle.conf, hyprpaper.conf in later phases) that shouldn't be forced
# into this repo by a whole-directory symlink.
if ! [ -d "$HOME/.config/hypr" ];
then
	mkdir -p "$HOME/.config/hypr"
fi

if ! [ -L "$HOME/.config/hypr/hyprland.lua" ] || ! [ -e "$HOME/.config/hypr/hyprland.lua" ];
then
	ln -sfn "$PWD/programs/hyprland/hyprland.lua" "$HOME/.config/hypr/hyprland.lua"
fi

# hypridle/hyprlock/hyprpaper (Phase 4) -- separate hyprwm projects from
# core Hyprland, still classic hyprlang `.conf` syntax on the installed
# versions (confirmed live, see HYPRLAND_PHASES.md Phase 4 Handoff) --
# symlinked individually, same reasoning as hyprland.lua above.
if ! [ -L "$HOME/.config/hypr/hypridle.conf" ] || ! [ -e "$HOME/.config/hypr/hypridle.conf" ];
then
	ln -sfn "$PWD/programs/hyprland/hypridle.conf" "$HOME/.config/hypr/hypridle.conf"
fi

if ! [ -L "$HOME/.config/hypr/hyprlock.conf" ] || ! [ -e "$HOME/.config/hypr/hyprlock.conf" ];
then
	ln -sfn "$PWD/programs/hyprland/hyprlock.conf" "$HOME/.config/hypr/hyprlock.conf"
fi

if ! [ -L "$HOME/.config/hypr/hyprpaper.conf" ] || ! [ -e "$HOME/.config/hypr/hyprpaper.conf" ];
then
	ln -sfn "$PWD/programs/hyprland/hyprpaper.conf" "$HOME/.config/hypr/hyprpaper.conf"
fi

# Phase 5 discovery: dunst's own shipped systemd/dbus service files live
# under ~/.nix-profile/share/{systemd,dbus-1/services}/, which -- despite
# both being listed in `systemd-analyze --user unit-paths` /
# $XDG_DATA_DIRS -- are NOT reliably picked up (same class of gap Phase 1
# hit for the portal units: systemd's unit cache and this session's
# dbus-daemon both only re-scan the directories they were told about at
# their own startup, not nix-profile's dynamic path, later). Symlinking
# directly into ~/.config/systemd/user/ (systemd) and
# ~/.local/share/dbus-1/services/ (dbus activation -- XDG_DATA_HOME is
# static, unlike XDG_DATA_DIRS, so this sidesteps the staleness issue
# entirely) fixes both; confirmed live this phase (see HYPRLAND_PHASES.md
# Phase 5 Handoff).
if ! [ -d "$HOME/.config/systemd/user" ];
then
	mkdir -p "$HOME/.config/systemd/user"
fi

if ! [ -L "$HOME/.config/systemd/user/dunst.service" ] || ! [ -e "$HOME/.config/systemd/user/dunst.service" ];
then
	ln -sfn "$HOME/.nix-profile/share/systemd/user/dunst.service" "$HOME/.config/systemd/user/dunst.service"
fi

# Drop-in override: gates dunst's start on DISPLAY actually being set in
# systemd --user's environment (see programs/dunst/dunst.service.d/override.conf
# for why -- the first boot-time activation attempt otherwise fails
# immediately with "Cannot open X11 display").
if ! [ -d "$HOME/.config/systemd/user/dunst.service.d" ];
then
	mkdir -p "$HOME/.config/systemd/user/dunst.service.d"
fi

if ! [ -L "$HOME/.config/systemd/user/dunst.service.d/override.conf" ] || ! [ -e "$HOME/.config/systemd/user/dunst.service.d/override.conf" ];
then
	ln -sfn "$PWD/programs/dunst/dunst.service.d/override.conf" "$HOME/.config/systemd/user/dunst.service.d/override.conf"
fi

if ! [ -d "$HOME/.local/share/dbus-1/services" ];
then
	mkdir -p "$HOME/.local/share/dbus-1/services"
fi

# The org.knopwob.dunst.service symlink that used to live here (Phase 5) is
# deliberately gone: config.hermes' own DBUS_SESSION_BUS_ADDRESS override
# (line 29) means i3's private dbus-run-session bus -- not systemd --user's
# native one -- also scans this directory via XDG_DATA_HOME, so that raw
# .service file let it classically activate its own untracked dunst,
# racing the systemd-tracked dunst.service for the same BusName with no
# coordination between the two. That untracked copy always won (no journal
# entry, no cgroup under dunst.service, output straight to /dev/tty7) and
# then squatted the name for the rest of the session/boot -- confirmed live
# 2026-08-12 as the cause of "Failed to activate service
# 'org.freedesktop.Notifications': timed out" recurring every reboot.
# Removing it leaves systemd's dunst.service (see dunst.service.d/override.conf
# for the matching Type=simple fix) as the only activation path.

# Same gap, same fix, one more unit: xdg-desktop-portal-hyprland's dbus
# activation file (org.freedesktop.impl.portal.desktop.hyprland.service)
# only ever got the systemd-side symlink in Phase 1 -- the dbus-side one
# was missed, so the running dbus-daemon's stale $XDG_DATA_DIRS still
# can't find it, and D-Bus activation for it fails on first use
# ("was not provided by any .service files") even though the systemd
# unit itself starts fine once triggered manually. This is what broke
# flameshot's screenshot capture under Hyprland (confirmed live,
# 2026-08-02).
if ! [ -L "$HOME/.local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.hyprland.service" ] || ! [ -e "$HOME/.local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.hyprland.service" ];
then
	ln -sfn "$HOME/.nix-profile/share/dbus-1/services/org.freedesktop.impl.portal.desktop.hyprland.service" "$HOME/.local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.hyprland.service"
fi

#github
TOKEN=$(gh auth token 2>&1 >/dev/null)
if [ "$TOKEN" == "no oauth token" ];
then
	rm ~/.config/git/config
	gh auth login
	home-manager switch --flake . --impure
	git push -u origin 2024
fi

if [ "$1" == "gen" ];
then
	printf "\nHome Manager Changes\n\n"
	git diff -U0
	read -p "Continue? " answer
	if [ "$answer" != "${answer#[Nn]}" ]; 
	then
		exit 0
	fi
	git add --all
	home-manager switch -b backup --flake . --impure && git commit -am "$(home-manager generations | head -n 1)" && git push
fi

