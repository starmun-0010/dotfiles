# ~/.profile: executed by the command interpreter for login shells.
# This file is not read by bash(1), if ~/.bash_profile or ~/.bash_login
# exists.
# see /usr/share/doc/bash/examples/startup-files for examples.
# the files are located in the bash-doc package.

# the default umask is set in /etc/profile; for setting the umask
# for ssh logins, install and configure the libpam-umask package.
#umask 022

# if running bash
if [ -n "$BASH_VERSION" ]; then
    # include .bashrc if it exists
    if [ -f "$HOME/.bashrc" ]; then
	. "$HOME/.bashrc"
    fi
fi

# set PATH so it includes user's private bin if it exists
if [ -d "$HOME/bin" ] ; then
    PATH="$HOME/bin:$PATH"
fi

# set PATH so it includes user's private bin if it exists
if [ -d "$HOME/.local/bin" ] ; then
    PATH="$HOME/.local/bin:$PATH"
fi

if [ -f  "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" ];
then
	. "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
fi
. "$HOME/.cargo/env"
export CARGO_HOME="$HOME/.cargo"
export GTK_USE_PORTAL=1
# XDG_SESSION_DESKTOP is set by logind/greetd per-session (from the
# .desktop entry's own filename -- "i3" or "hyprland") before this login
# shell ever starts, so it's a reliable branch key. Previously this was a
# flat `export XDG_CURRENT_DESKTOP=i3` with no session awareness at all --
# harmless while i3 was the only session, but wrong the moment a second,
# Hyprland-sourced login shell went through this same file (Phase 6 of the
# Hyprland migration): Hyprland's own hyprland.lua just forwards whatever
# XDG_CURRENT_DESKTOP it inherits via `dbus-update-activation-environment`,
# so the stale "i3" value was leaking straight into the Hyprland session's
# systemd/dbus environment.
case "$XDG_SESSION_DESKTOP" in
	hyprland) export XDG_CURRENT_DESKTOP=Hyprland ;;
	*) export XDG_CURRENT_DESKTOP=i3 ;;
esac
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

