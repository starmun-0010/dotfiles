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

    # --- trailing `❯ ` indicator (parity with hermes/nushell) --------------
    #
    # WHY: hermes' prompt ends with `❯ ` (glyph + one space) and this
    # machine's did not (user report 2026-12-10: "on hermes there is a space
    # after starship prompt, here whatever i type starts immediately after
    # the prompt"). Neither machine's STARSHIP output contains it: the shared
    # starship.toml is byte-identical on both (`git show 066eb07` ==
    # worktree) and ends its format with `$character` (starship.toml:22)
    # while disabling the module (`disabled = true`, starship.toml:121), so
    # starship's own output ends at `$time` everywhere. hermes' gap comes
    # from the NUSHELL layer: `starship init nu` sets PROMPT_INDICATOR ""
    # itself, and nixos/programs/nushell/env.nu:16-29 installs
    # PROMPT_INDICATOR_VI_INSERT/NORMAL = bold catppuccin ❯ (red when the
    # last command failed) + a LITERAL TRAILING SPACE, which nu appends
    # after the prompt body (env.nu:13-15 documents why: starship's
    # character module can't detect nu's vi mode, so nu re-implements it).
    # fish has no equivalent layer — `starship init fish` renders the toml
    # verbatim (verified 2026-12-10: `fish -i -c 'fish_prompt' | cat -A`
    # ended at `03:32^[[0m`, no glyph, no space).
    #
    # WHY NOT re-enable [character] in the shared starship.toml instead:
    # hermes still sources that same file (home.sh links programs/starship/;
    # env.nu:10 points STARSHIP_CONFIG at it) and appends its own indicator
    # — enabling the module would double-render `❯ ❯ ` on hermes. The
    # toml's character-disable is deliberate for nu; the fish-side
    # counterpart belongs here.
    #
    # WHAT: keep starship's own fish_prompt verbatim (`functions --copy`,
    # fish >= 3.6; this box runs 4.9.3 — and the `if` guard degrades to the
    # old no-indicator behavior instead of erroring on every prompt if the
    # copy ever fails), call it, then append the exact bytes env.nu renders:
    # bold #a6e3a1 (catppuccin green) + `❯ ` on success, bold #f38ba8
    # (catppuccin red) + `❯ ` when the last command failed. The RGB values
    # are verbatim from env.nu:18,20 so both shells render byte-identically
    # (raw-escape printf precedent: wezterm-shell.fish:105-107). nu's
    # normal-mode `❮` (env.nu:23-29) is deliberately NOT mirrored: this repo
    # enables no fish vi key bindings, so $fish_bind_mode is never `normal`
    # on any machine here.
    #
    # Exit status is captured BEFORE calling the base function: the base runs
    # `starship prompt` as a command, which overwrites $status (starship's
    # own init captures $status the same way, first thing in its fish_prompt).
    if functions --copy fish_prompt __starship_fish_prompt_base
        function fish_prompt --description 'starship prompt + trailing indicator (hermes/nu parity)'
            set -l last_status $status
            # Mirror starship's own branch condition: in transient/final-rendering
            # mode the base prints its OWN `❯ ` fallback (already space-terminated),
            # so appending ours there would double the glyph. --final-rendering is
            # only passed when fish_transient_prompt=1 (fish 4.9.3 docs: not set
            # anywhere in this repo); capture BEFORE the call because the base
            # resets TRANSIENT to 0 itself.
            set -l base_draws_own_glyph 0
            if contains -- --final-rendering $argv; or test "$TRANSIENT" = "1"
                set base_draws_own_glyph 1
            end
            __starship_fish_prompt_base $argv
            if test $base_draws_own_glyph = 0
                if test $last_status -ne 0
                    printf '\033[1;38;2;243;139;168m❯ \033[0m'
                else
                    printf '\033[1;38;2;166;227;161m❯ \033[0m'
                end
            end
        end
    end
end