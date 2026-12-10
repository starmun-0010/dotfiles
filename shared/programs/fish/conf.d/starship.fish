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
    # ~/.config/starship.toml (file-linked from shared/programs/starship/).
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
    # itself, and shared/programs/nushell/env.nu:16-29 installs
    # PROMPT_INDICATOR_VI_INSERT/NORMAL = bold catppuccin ❯ (red when the
    # last command failed) + a LITERAL TRAILING SPACE, which nu appends
    # after the prompt body (env.nu:13-15 documents why: starship's
    # character module can't detect nu's vi mode, so nu re-implements it).
    # fish has no equivalent layer — `starship init fish` renders the toml
    # verbatim (verified 2026-12-10: `fish -i -c 'fish_prompt' | cat -A`
    # ended at `03:32^[[0m`, no glyph, no space).
    #
    # WHY NOT re-enable [character] in the shared starship.toml instead:
    # hermes still sources that same file (home.sh links shared/programs/starship/;
    # env.nu:10 points STARSHIP_CONFIG at it) and appends its own indicator
    # — enabling the module would double-render `❯ ❯ ` on hermes. The
    # toml's character-disable is deliberate for nu; the fish-side
    # counterpart belongs here.
    #
    # WHAT: keep starship's own fish_prompt verbatim (`functions --copy`,
    # fish >= 3.6; this box runs 4.9.3 — and the `if` guard degrades to the
    # old no-indicator behavior instead of erroring on every prompt if the
    # copy ever fails), call it, then append the exact bytes env.nu renders:
    # bold #a6e3a1 (catppuccin green) + glyph + space on success, bold
    # #f38ba8 (catppuccin red) + glyph + space when the last command
    # failed. The RGB values are verbatim from env.nu:18,20,25,27 so both
    # shells render byte-identically (raw-escape printf precedent:
    # wezterm-shell.fish:105-107).
    #
    # The glyph is MODE-AWARE since vi-mode.fish landed (user request
    # 2026-12-10, "i want vim mode in the terminal"): ❮ (U+276E, env.nu's
    # VI_NORMAL bytes, env.nu:23-29) in vi's normal-ish modes, ❯ (U+276F,
    # VI_INSERT, env.nu:16-22) in insert-and-everything-else. The mapping
    # caveat — fish's vi normal mode is $fish_bind_mode `default`, NOT
    # `normal` (no such value exists in 4.9.3), and emacs mode reports
    # `default` too, so ❮ is gated on $fish_key_bindings being vi/hybrid —
    # is documented in vi-mode.fish. nu's env.nu defines exactly these two
    # indicators, so both of hermes' glyphs now have a fish counterpart.
    #
    # Exit status is captured BEFORE calling the base function: the base runs
    # `starship prompt` as a command, which overwrites $status (starship's
    # own init captures $status the same way, first thing in its fish_prompt).
    if functions --copy fish_prompt __starship_fish_prompt_base
        function fish_prompt --description 'starship prompt + trailing vi-mode indicator (hermes/nu parity)'
            set -l last_status $status
            # Bind mode + binding set, read at render time (this function
            # IS the render; fish updates $fish_bind_mode per mode switch).
            # Captured BEFORE the base call, adjacent to $status, for the
            # same reason: the base runs `starship prompt` (external, can't
            # touch fish variables) but it resets TRANSIENT itself, so all
            # render inputs are snapshotted up front. Unset (non-interactive
            # script calling fish_prompt directly) -> both reads yield empty
            # -> the ❯ branch below: graceful, never an error at prompt time.
            set -l bind_mode $fish_bind_mode
            set -l key_bindings $fish_key_bindings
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
                # Glyph by mode (mapping rationale + env.nu byte citations:
                # vi-mode.fish): ❮ for vi's normal-ish modes — `default` IS
                # vi normal in fish 4.9.3 (there is no `normal` value), plus
                # the operator-pending modes operator/f/F/t/T (fish's own
                # fish_default_mode_prompt paints [N] for all of them) — and
                # ❯ for everything else (nu VI_INSERT bucket). emacs mode
                # also reports `default`, hence the $fish_key_bindings gate
                # (same check fish_default_mode_prompt uses).
                # NOTE: starship's transient fallback (starship 1.28.0 init:
                # `printf "\e[1;32m❯\e[0m "`) is hardcoded insert-side ❯ with
                # no mode awareness — left as-is deliberately: that branch is
                # dead code while fish_transient_prompt stays unset (grep
                # 2026-12-10); if it's ever enabled, transient prompts simply
                # show a mode-agnostic ❯ rather than erroring.
                set -l glyph '❯'
                if contains -- $key_bindings fish_vi_key_bindings fish_hybrid_key_bindings
                    and contains -- $bind_mode default operator f F t T
                    set glyph '❮'
                end
                if test $last_status -ne 0
                    printf '\033[1;38;2;243;139;168m%s \033[0m' $glyph
                else
                    printf '\033[1;38;2;166;227;161m%s \033[0m' $glyph
                end
            end
        end
    end
end