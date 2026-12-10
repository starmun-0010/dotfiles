#!/bin/bash
# machine.sh — bootstrap/rebuild script for `machine` on CachyOS.
#
# MAJOR GOAL (see arch/MACHINE_PLAN.md): quickly restore the full system
# after a reinstall, or configure a brand-new machine. Every piece of
# software this machine needs — repo packages, AUR/manual installs, tool
# chains, system tweaks — lives in here. Nothing is installed ad-hoc.
#
# Idempotent: safe to re-run at any time; every step checks before acting.
#
# Usage:
#   bash machine.sh              # run every section, in order
#   bash machine.sh packages     # only package installs
#   bash machine.sh devtools     # only tool chains / manual binaries
#   bash machine.sh symlinks     # only config symlinks
#   bash machine.sh services     # only udev/groups/systemd setup
#
# CONFIGS ARE SYMLINKED FROM THE REPO, NEVER COPIED — same pattern as
# nixos/home.sh / nixos/hermes.sh (ln -sfn, back up any real file/dir
# that stands in the way).

# Repo root = the worktree this script lives in (arch/ is one level down)
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO" || exit 1

# ---------------------------------------------------------------- packages
# Phase 1 of arch/MACHINE_PLAN.md. --needed makes re-runs no-ops.
install_packages() {
    echo "== packages: desktop rice =="
    # swaybg: spawned by sway's `output * bg` wallpaper line (arch/sway/
    # config) -- NOT built into sway; without it the config logs
    # output.c:1219 errors + swaynag on every reload (hit live 2026-12-09).
    # firefox: shipped by the old machine (nixos/chezmoi/common.nix);
    # arch/sway/config keeps its workspace-1 assign rule for it. NOT
    # autostarted (user dropped firefox-at-login 2026-12-10) -- installed,
    # just never exec'd at login.
    # zoxide + bottom: userland picks from the phase-8 audit's deferred
    # old-machine list (user chose these two, 2026-12-10). zoxide needs
    # the guarded conf.d/zoxide.fish init snippet (linked by
    # install_symlinks below) or `z` won't exist in fish.
    sudo pacman -S --needed --noconfirm \
        wezterm starship zellij neovim firefox \
        ttf-firacode-nerd papirus-icon-theme \
        swaylock swayidle cliphist flameshot swaybg \
        zoxide bottom

    echo "== packages: AUR / manually-installed (pacman -Qm inventory 2026-12-09) =="
    # kanata: key-remapper + hjkl nav layer (repo: shared/programs/kanata)
    # apps2samsung-bin / everythingx-bin / nuvio-desktop-bin: were manually
    # installed on this system; included so a rebuild restores them.
    # input-remapper: KEPT (user decision 2026-12-09). Division of labor:
    # kanata owns KEYBOODARDS (evdev grab + layers); input-remapper is for
    # NON-keyboard devices (gamepads/joysticks/controllers/etc). No conflict
    # as long as input-remapper never gets a KEYBOARD preset while kanata
    # is active (its grab is per-preset/per-device; empty config = idle).
    # base-devel first: paru's AUR builds need make/gcc/etc (hermes.sh's
    # build-essential equivalent; phase-8 audit flagged the omission).
    sudo pacman -S --needed --noconfirm base-devel
    paru -S --needed --noconfirm \
        kanata \
        input-remapper \
        apps2samsung-bin everythingx-bin nuvio-desktop-bin
}

# ---------------------------------------------------------------- devtools
# Tool chains and manually-installed binaries (inventory 2026-12-09).
# Idempotent: each step checks whether the tool already exists.
install_devtools() {
    echo "== devtools =="

    # rustup toolchain (~/.cargo) — was manually installed
    if ! command -v rustup >/dev/null 2>&1; then
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    fi

    # nvm + node (~/.nvm, v24.23.0 was installed) — was manually installed
    if [ ! -d "$HOME/.nvm" ]; then
        curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
    fi
    # node version: install only if the recorded one is missing
    export NVM_DIR="$HOME/.nvm"
    # shellcheck disable=SC1091
    [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
    if ! nvm ls v24.23.0 >/dev/null 2>&1; then
        nvm install v24.23.0
    fi

    # gh CLI — currently a manual binary in ~/.local/bin; repo package
    # `gh` exists and is cleaner for rebuilds. Kept manual for now to
    # avoid shadowing surprises; flip to `sudo pacman -S --needed gh`
    # if desired (flagged in MACHINE_PLAN.md).
    if ! command -v gh >/dev/null 2>&1; then
        echo "!! gh missing — install manually or uncomment:"
        echo "!!   sudo pacman -S --needed gh"
    fi

    # arduino-cli + cloudflared — manual ~/.local/bin binaries; both are
    # in the repos. Same flag as gh: left manual for now.
    #   sudo pacman -S --needed arduino-cli cloudflared

    # opencode (~/.opencode/bin) — installer-managed
    if ! command -v opencode >/dev/null 2>&1 && [ ! -x "$HOME/.opencode/bin/opencode" ]; then
        curl -fsSL https://opencode.ai/install | bash
    fi

    # strata / ML stack (~/src/Strata, llama.cpp, model weights in
    # ~/.local/share/strata-qwen4 + rusting_strata): source-built, huge
    # weights, own build steps — OUT OF SCOPE for this script for now.
    # Rebuild procedure TBD (flagged in MACHINE_PLAN.md; likely its own
    # strata.sh once the workflow settles).
    echo "== strata/ML stack: not scripted yet (see MACHINE_PLAN.md open question) =="
}

# ---------------------------------------------------------------- tweaks
# Small user-level configs the old machine got declaratively from
# home-manager (nixos/chezmoi/common.nix); CachyOS ships no equivalent.
# Write-if-missing semantics: a fresh/reinstalled system gets the old
# machine's behavior, a live system with user-customized files is left
# alone (nothing here clobbers).
install_tweaks() {
    echo "== tweaks: git identity =="
    # Same values + pattern as nixos/hermes.sh's top-level git config.
    git config --global user.name "starmun-0010"
    git config --global user.email "abdemuqsit@hotmail.com"

    echo "== tweaks: GTK icon theme (Papirus-Dark) =="
    # common.nix's home-manager gtk module forced Papirus-Dark icons; the
    # papirus-icon-theme package alone doesn't make it the DEFAULT.
    for v in 3.0 4.0; do
        f="$HOME/.config/gtk-$v/settings.ini"
        if [ -f "$f" ]; then
            echo "   leaving existing $f alone"
            continue
        fi
        mkdir -p "$HOME/.config/gtk-$v"
        printf '[Settings]\ngtk-icon-theme-name=Papirus-Dark\n' > "$f"
        echo "   wrote $f"
    done
}

# ---------------------------------------------------------------- symlinks
# Configs link INTO the repo, never the reverse, never copies. Generic
# helper: if the target is already a correct symlink, skip; if it's a
# real file/dir, back it up once, then symlink.
link_config() {
    local src="$1" dst="$2"
    if [ ! -e "$src" ]; then
        echo "skip (source missing yet): $src"
        return 0
    fi
    if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
        echo "ok (already linked): $dst"
        return 0
    fi
    if [ -e "$dst" ]; then
        mv "$dst" "$dst.bak"
        echo "backed up real $dst -> $dst.bak"
    fi
    mkdir -p "$(dirname "$dst")"
    ln -sfn "$src" "$dst"
    echo "linked: $dst -> $src"
}

install_symlinks() {
    echo "== symlinks =="
    # Phase 2 (pending sign-off): sway config — whole-directory link;
    # the distro's default ~/.config/sway gets backed up automatically.
    link_config "$REPO/arch/sway" "$HOME/.config/sway"
    # Phase 3 (pending): waybar 1:1 i3bar config
    link_config "$REPO/arch/waybar" "$HOME/.config/waybar"
    # Phase 4: shared configs from repo-top shared/programs/ (OS-agnostic;
    # promoted out of nixos/ 2026-12-10 -- structure debt #1 done)
    link_config "$REPO/shared/programs/rofi"      "$HOME/.config/rofi"
    link_config "$REPO/shared/programs/dunst"     "$HOME/.config/dunst"
    link_config "$REPO/shared/programs/kanata"    "$HOME/.config/kanata"
    link_config "$REPO/shared/programs/nvim"      "$HOME/.config/nvim"
    link_config "$REPO/shared/programs/zellij"    "$HOME/.config/zellij"
    link_config "$REPO/shared/programs/wezterm"   "$HOME/.config/wezterm"
    link_config "$REPO/shared/wallpapers"         "$HOME/.config/wallpapers"
    # starship reads ~/.config/starship.toml (a FILE), not the
    # starship/ dir home.sh links — file symlink is the correct target.
    # (Flag: hermes' home.sh links the directory; worth checking there
    # whether STARSHIP_CONFIG is set somewhere or the config never loads.)
    link_config "$REPO/shared/programs/starship/starship.toml" "$HOME/.config/starship.toml"
    # Phase 7: flameshot -- machine-SPECIFIC ini (arch/flameshot/, not the
    # hermes-tuned shared one: hermes' savePath + useX11LegacyScreenshot=true
    # are both wrong under sway; rationale in the file header)
    link_config "$REPO/arch/flameshot/flameshot.ini" "$HOME/.config/flameshot/flameshot.ini"
    # Phase 5: fish integration — per-FILE links into the distro's real
    # ~/.config/fish/conf.d/ (NOT a whole-dir link: CachyOS's config.fish
    # and conf.d/rustup.fish must survive; full rationale in
    # shared/programs/fish/conf.d/README.md). conf.d is sourced by every
    # fish; every file guards itself (starship.fish/zoxide.fish:
    # missing-binary no-op; vi-mode.fish: interactive-only;
    # wezterm-shell.fish: no-op outside wezterm).
    link_config "$REPO/shared/programs/fish/conf.d/starship.fish"      "$HOME/.config/fish/conf.d/starship.fish"
    link_config "$REPO/shared/programs/fish/conf.d/vi-mode.fish"       "$HOME/.config/fish/conf.d/vi-mode.fish"
    link_config "$REPO/shared/programs/fish/conf.d/wezterm-shell.fish" "$HOME/.config/fish/conf.d/wezterm-shell.fish"
    link_config "$REPO/shared/programs/fish/conf.d/zoxide.fish"        "$HOME/.config/fish/conf.d/zoxide.fish"
}

# ---------------------------------------------------------------- services
# udev rules, groups, systemd user services (phase 6, kanata). Ported from
# nixos/hermes.sh's kanata section + nixos/chezmoi/common.nix's user
# services. RUN AS THE NORMAL USER (`bash machine.sh services`), NOT
# `sudo bash machine.sh`: the privileged steps below sudo per-command, and
# the systemd --user work must target THIS user's manager ($HOME/$USER/
# XDG_RUNTIME_DIR intact -- under `sudo bash` they'd point at root).
install_services() {
    echo "== services =="

    # --- groups: input + uinput for $USER --------------------------------
    # kanata grabs real keyboards via evdev (/dev/input/event* -> input
    # group) and injects the remapped ones via /dev/uinput (uinput group).
    # hermes.sh does the same two usermods; the groupadd guards matter here
    # too -- Arch has `input` out of the box but NOT `uinput` (verified
    # live 2026-12-10), and the udev rule below references GROUP="uinput".
    # NOTE: membership only applies at NEXT LOGIN -- after this step,
    # relogin/reboot before `kanata --list` shows any keyboards.
    if ! getent group uinput >/dev/null; then
        echo "-- creating uinput group (absent on Arch by default)"
        sudo groupadd uinput
    fi
    if ! id -nG "$USER" | grep -qw input || ! id -nG "$USER" | grep -qw uinput; then
        sudo usermod -aG input,uinput "$USER"
        echo "-- $USER added to input+uinput (EFFECTIVE AT NEXT LOGIN)"
    else
        echo "ok: $USER already in input+uinput"
    fi

    # --- udev rule: /dev/uinput writable by the uinput group -------------
    # Same filename + content as hermes.sh (kanata.rules) so both machines'
    # rulesets stay identical. hermes relied on the next reboot to apply
    # it; the udevadm calls below make it immediate instead.
    if [ ! -f /etc/udev/rules.d/kanata.rules ]; then
        echo 'KERNEL=="uinput", MODE="0660", GROUP="uinput", OPTIONS+="static_node=uinput"' \
            | sudo tee /etc/udev/rules.d/kanata.rules >/dev/null
        echo "-- wrote /etc/udev/rules.d/kanata.rules"
    else
        echo "ok: /etc/udev/rules.d/kanata.rules already present"
    fi
    # Ensure the uinput device exists (module loaded or built in) so there's
    # something to re-apply the rule to -- hermes does the same modprobe;
    # no-op when already present/built in.
    sudo modprobe uinput
    sudo udevadm control --reload-rules
    # Scoped re-trigger of JUST the uinput device (not a bare `udevadm
    # trigger`, which would re-fire every RUN+= rule system-wide) so an
    # existing root:root /dev/uinput node picks up 0660+uinput now, without
    # a reboot.
    if [ -e /sys/devices/virtual/misc/uinput ]; then
        sudo udevadm trigger --action=change /sys/devices/virtual/misc/uinput
    fi

    # --- systemd --user services ------------------------------------------
    # Units go in ~/.config/systemd/user/ -- NOT inside ~/.config/kanata/:
    # that dir is a symlink into the repo, and systemd only reads units from
    # ~/.config/systemd/user/ (a unit dropped inside the linked tree is
    # inert -- same lesson as dunst's service.d/override.conf, see
    # arch/MACHINE_PLAN.md). ExecStarts reference the config/scripts via
    # %h/.config/kanata/... (through the symlink install_symlinks() makes),
    # never $REPO paths: if the repo moves, re-running `machine.sh symlinks`
    # fixes the link and the services keep working untouched; $REPO paths
    # would hard-code this worktree's location.
    #
    # NOTE: the AUR kanata package ships its own SYSTEM-level
    # /usr/lib/systemd/system/kanata.service (disabled here). The
    # same-named user unit below shadows it in the --user manager; do NOT
    # enable the system one (two kanatas would fight over the keyboards).
    mkdir -p "$HOME/.config/systemd/user"

    # Write-if-changed helper: keeps re-runs quiet (no mtime churn -> no
    # needless daemon-reload noise) while still converging on the repo's
    # content. $1 = unit filename, unit text on stdin.
    install_unit() {
        local dst="$HOME/.config/systemd/user/$1" tmp
        tmp="$(mktemp)"
        cat > "$tmp"
        chmod 644 "$tmp"
        if [ -f "$dst" ] && cmp -s "$tmp" "$dst"; then
            rm -f "$tmp"
            echo "ok (unchanged): $1"
        else
            mv "$tmp" "$dst"
            echo "-- wrote $1"
        fi
    }

    # kanata.service: --port 127.0.0.1:5829 exposes LayerChange events for
    # kanata-nav-indicator (port per nixos/chezmoi/common.nix). The IP:PORT
    # form is deliberate: kanata's docs say a BARE --port 5829 (what
    # common.nix uses) listens on ALL interfaces -- this endpoint is
    # unauthenticated plaintext control, so pin it to loopback. -c is
    # explicit because a systemd --user service doesn't guarantee
    # XDG_CONFIG_HOME for kanata's default-config search (hermes got away
    # without -c only because home-manager placed the config where kanata's
    # default looks). Restart=on-failure per common.nix.
    install_unit kanata.service <<'EOF'
[Unit]
Description=kanata key remapper (hjkl nav layer)

[Service]
ExecStart=/usr/bin/kanata -c %h/.config/kanata/kanata.kbd --port 127.0.0.1:5829
Restart=on-failure
RestartSec=3

[Install]
WantedBy=default.target
EOF

    # kanata-nav-indicator.service: port of common.nix's unit. No
    # Environment=PATH needed here (unlike hermes' nix-profile hack):
    # python3/swaymsg/systemctl all live in /usr/bin, which is already on
    # the default user-service PATH (arch/MACHINE_PLAN.md phase-6 note).
    # After=kanata.service: ordering only -- the indicator tolerates kanata
    # being down (it just retries its TCP connect every 2s).
    install_unit kanata-nav-indicator.service <<'EOF'
[Unit]
Description=Bridge kanata's nav layer to the WM mode indicator (sway/i3/Hyprland)
After=kanata.service

[Service]
ExecStart=%h/.config/kanata/scripts/nav-indicator
Restart=on-failure

[Install]
WantedBy=default.target
EOF

    systemctl --user daemon-reload
    # enable --now is idempotent (no-op when already enabled+active); the
    # is-enabled/is-active guards below just keep the output informative.
    if ! systemctl --user is-enabled --quiet kanata.service; then
        systemctl --user enable kanata.service
    else
        echo "ok: kanata.service already enabled"
    fi
    if ! systemctl --user is-enabled --quiet kanata-nav-indicator.service; then
        systemctl --user enable kanata-nav-indicator.service
    else
        echo "ok: kanata-nav-indicator.service already enabled"
    fi
    if ! systemctl --user is-active --quiet kanata.service; then
        systemctl --user start kanata.service
    fi
    if ! systemctl --user is-active --quiet kanata-nav-indicator.service; then
        systemctl --user start kanata-nav-indicator.service
    fi
}

# ---------------------------------------------------------------- dispatch
case "${1:-all}" in
    packages) install_packages ;;
    devtools) install_devtools ;;
    symlinks) install_symlinks ;;
    services) install_services ;;
    tweaks) install_tweaks ;;
    all)
        install_packages
        install_devtools
        install_symlinks
        install_services
        install_tweaks
        ;;
    *)
        echo "usage: bash machine.sh [packages|devtools|symlinks|services|tweaks|all]"
        exit 1
        ;;
esac