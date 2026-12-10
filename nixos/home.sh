#!/bin/bash
# home.sh -- bootstrap/refresh entrypoint for the nix-managed machines.
#
# Run from the nixos/ directory (the flake root): every $PWD/../shared/...
# link target below and the `--flake .` invocations at the bottom assume
# that cwd.
#
# Machine selection is by HOSTNAME, not $USER (structure debt #2, done
# 2026-12-10). The old $USER dispatch was ambiguous: user `muqsit` exists
# on BOTH the old NixOS box and this CachyOS box, so running this script
# on CachyOS would source machine.sh -- a nixos-rebuild wrapper -- on a
# machine with no nix on it at all.

# Hostname read ONCE into a variable: guard + case below test one
# consistent value, and a dry-run can stub MACHINE without touching the
# real hostname.
MACHINE="$(hostname)"

# --- guard: is this even a nix-managed box? ------------------------------
# Two markers, EITHER one passing:
#   /run/booted-system -- created at every NixOS boot by stage 2
#     (nixpkgs nixos/modules/system/boot/stage-2-init.sh:
#     `ln -sfn "$systemConfig" /run/booted-system`), so the old NixOS box
#     has it. (NOTE: /etc/NixOS-release_info does NOT exist on NixOS --
#     what stage 2 creates is /etc/nixos, a config dir, not a marker;
#     verified against the nixos-23.11 source, the old box's stateVersion.)
#   /nix/var/nix/profiles/default -- the nix installation's default
#     profile dir. Needed IN ADDITION to the NixOS marker because hermes
#     is NOT NixOS (Ubuntu + determinate nix + standalone home-manager,
#     see chezmoi/hermes.nix's comments) yet legitimately runs this
#     script -- a NixOS-only guard would lock hermes out of her own
#     bootstrap.
# What the pair excludes is the CachyOS box (hostname `machine`, user
# `muqsit`, no nix -- verified 2026-12-10: no /nix, no /run/booted-system,
# no nix binary): exactly the box the old $USER dispatch wrongly let into
# machine.sh. arch/machine.sh (repo root) is that box's bootstrap now.
if [ ! -e /run/booted-system ] && [ ! -e /nix/var/nix/profiles/default ]; then
	echo "home.sh: this does not look like a nix-managed machine"
	echo "(neither /run/booted-system nor /nix/var/nix/profiles/default exists)."
	echo "This script bootstraps the nix boxes (old NixOS machine + hermes)."
	echo "Non-nix machines (e.g. CachyOS): use arch/machine.sh from the repo root."
	exit 1
fi

# --- machine dispatch ------------------------------------------------------
# Hostname collision, documented (structure debt #2): the old NixOS box
# AND this CachyOS box are both hostname `machine` (and both ran user
# `muqsit`). The guard above is what disambiguates: the CachyOS box never
# reaches this case (the guard exits first), so landing on `machine)` here
# means the old NixOS box (guard passed => /run/booted-system present).
case "$MACHINE" in
	hermes)
		source ./hermes.sh
		;;
	machine)
		source ./machine.sh
		;;
	*)
		echo "home.sh: unknown machine '$MACHINE' (nix-managed boxes: hermes, machine)."
		exit 1
		;;
esac

# Everything below is the hermes-flavored symlink section (kanata, picom,
# rofi, starship, wezterm, nvim, zellij, nushell, stylua, i3blocks,
# i3->config.hermes, omnisharp, waybar, hyprland files, dunst units) --
# deliberately left running for BOTH nix boxes exactly as before
# (behavior-identical minimal change; per-machine scoping is future work).
# Sources point at the repo-top shared/ tree (promoted out of nixos/
# 2026-12-10, structure debt #1).


if ! [ -L "$HOME/.config/kanata" ] || ! [ -e "$HOME/.config/kanata" ];
then
	ln -sfn "$PWD/../shared/programs/kanata" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/picom" ] || ! [ -e "$HOME/.config/picom" ];
then
	ln -sfn "$PWD/../shared/programs/picom" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/rofi" ] || ! [ -e "$HOME/.config/rofi" ];
then
	ln -sfn "$PWD/../shared/programs/rofi" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/starship" ] || ! [ -e "$HOME/.config/starship" ];
then
	ln -sfn "$PWD/../shared/programs/starship" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/wezterm" ] || ! [ -e "$HOME/.config" ];
then
	ln -sfn "$PWD/../shared/programs/wezterm" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/nvim" ] || ! [ -e "$HOME/.config" ];
then
	ln -sfn "$PWD/../shared/programs/nvim" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/zellij" ] || ! [ -e "$HOME/.config/zellij" ];
then
	ln -sfn "$PWD/../shared/programs/zellij" "$HOME/.config/"
fi


if ! [ -L "$HOME/.config/nushell" ] || ! [ -e "$HOME/.config/nushell" ];
then
	ln -sfn "$PWD/../shared/programs/nushell" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/stylua" ] || ! [ -e "$HOME/.config/stylua" ];
then
	ln -sfn "$PWD/../shared/programs/stylua" "$HOME/.config/"
fi

if ! [ -L "$HOME/.config/i3blocks" ] || ! [ -e "$HOME/.config/i3blocks" ];
then
	ln -sfn "$PWD/../shared/programs/i3blocks" "$HOME/.config/"
fi

if ! [ -d "$HOME/.config/i3" ];
then
	mkdir -p "$HOME/.config/i3"
fi

if ! [ -L "$HOME/.config/i3/config" ] || ! [ -e "$HOME/.config/i3/config" ];
then
	ln -sfn "$PWD/../shared/programs/i3/config.hermes" "$HOME/.config/i3/config"
fi

if ! [ -L "$HOME/.omnisharp" ] || ! [ -e "$HOME/.omnisharp" ];
then
	ln -sfn "$PWD/../shared/programs/omnisharp" "$HOME/.omnisharp"
fi

if ! [ -L "$HOME/.config/waybar" ] || ! [ -e "$HOME/.config/waybar" ];
then
	ln -sfn "$PWD/../shared/programs/waybar" "$HOME/.config/"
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
	ln -sfn "$PWD/../shared/programs/hyprland/hyprland.lua" "$HOME/.config/hypr/hyprland.lua"
fi

# hypridle/hyprlock/hyprpaper (Phase 4) -- separate hyprwm projects from
# core Hyprland, still classic hyprlang `.conf` syntax on the installed
# versions (confirmed live, see HYPRLAND_PHASES.md Phase 4 Handoff) --
# symlinked individually, same reasoning as hyprland.lua above.
if ! [ -L "$HOME/.config/hypr/hypridle.conf" ] || ! [ -e "$HOME/.config/hypr/hypridle.conf" ];
then
	ln -sfn "$PWD/../shared/programs/hyprland/hypridle.conf" "$HOME/.config/hypr/hypridle.conf"
fi

if ! [ -L "$HOME/.config/hypr/hyprlock.conf" ] || ! [ -e "$HOME/.config/hypr/hyprlock.conf" ];
then
	ln -sfn "$PWD/../shared/programs/hyprland/hyprlock.conf" "$HOME/.config/hypr/hyprlock.conf"
fi

if ! [ -L "$HOME/.config/hypr/hyprpaper.conf" ] || ! [ -e "$HOME/.config/hypr/hyprpaper.conf" ];
then
	ln -sfn "$PWD/../shared/programs/hyprland/hyprpaper.conf" "$HOME/.config/hypr/hyprpaper.conf"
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
	ln -sfn "$PWD/../shared/programs/dunst/dunst.service.d/override.conf" "$HOME/.config/systemd/user/dunst.service.d/override.conf"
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

