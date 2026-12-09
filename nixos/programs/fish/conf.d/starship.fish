# starship.fish — starship prompt init for fish.
#
# Linked INDIVIDUALLY into ~/.config/fish/conf.d/ (see README.md in this
# directory for why not a whole-dir link): CachyOS ships a real
# ~/.config/fish/ whose config.fish sources
# /usr/share/cachyos-fish-config/cachyos-config.fish and puts
# ~/.opencode/bin on PATH, and whose conf.d/ holds rustup.fish. A
# whole-dir link would clobber all of that; per-file conf.d links layer
# our config on top of the distro defaults. fish sources config.fish
# first, then conf.d/*.fish alphabetically, so the distro's PATH tweaks
# are already in place when this runs.
#
# WHY GUARDED: this repo's fish config is shared across machines and not
# all of them install starship. Unguarded, `starship init fish` on a
# machine without starship prints
#     fish: Unknown command: starship
# on EVERY shell start (conf.d is sourced by every fish, scripts
# included). The guards below make this file a silent no-op wherever
# starship is missing or the shell isn't interactive.

if status is-interactive
    # command -q: success iff starship is a real executable on PATH, with
    # no stderr noise (unlike just running it). Note it does NOT see shell
    # functions — correct here, starship is always a real binary (pacman).
    and command -q starship
    # starship's own recommended init: emits the fish_prompt/fish_right_prompt
    # definitions; `| source` installs them. Prompt config lives in
    # ~/.config/starship.toml (file-linked from nixos/programs/starship/).
    starship init fish | source
end