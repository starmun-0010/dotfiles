# vi-mode.fish — vi (normal/insert) key bindings for interactive fish.
#
# Linked INDIVIDUALLY into ~/.config/fish/conf.d/ (same pattern as the
# sibling files; see README.md in this directory and the link_config line
# in arch/machine.sh). conf.d is sourced by EVERY fish, scripts included,
# so everything here sits behind `status is-interactive` exactly like
# starship.fish / zoxide.fish.
#
# WHY: user request 2026-12-10 ("i want vim mode in the terminal"). The
# hermes machine gets modal editing from NUSHELL's vi mode plus the
# PROMPT_INDICATOR_VI_INSERT/NORMAL glyphs in
# shared/programs/nushell/env.nu:16-29. This machine's fish ran emacs
# bindings — no modes at all (probe 2026-12-10: interactive fish reported
# an empty $fish_key_bindings and $fish_bind_mode=default). Enabling
# fish_vi_key_bindings here + the mode-aware trailing glyph in
# starship.fish's fish_prompt wrapper completes the parity:
#   ❮ in vi normal (mapping below), ❯ in insert-and-everything-else.
# Both glyphs are byte-identical to env.nu's (bold catppuccin #a6e3a1
# green / #f38ba8 red on last-command failure); the rendering itself
# lives in starship.fish, where the indicator is appended.
#
# WHAT fish_vi_key_bindings does (fish 4.9.3, verified live):
# - erases PRESET bindings only (`bind --erase --all --preset`), so
#   user-level bindings survive — fzf's ctrl-r/ctrl-t/alt-c hooks (when
#   the user loads fzf_key_bindings) keep working; fzf itself runs as an
#   external program with its own key handling, unaffected either way.
# - installs the vi binding set across the default/insert/visual modes,
#   sets $fish_key_bindings=fish_vi_key_bindings (starship's fish_prompt
#   reads that to pass --keymap to its modules), and starts in INSERT
#   mode (`set -l init_mode insert` ... `set fish_bind_mode $init_mode`
#   at the end of the function).
# - installs fish_vi_cursor: block cursor in normal mode, line in
#   insert, wherever the terminal supports shape changes (wezterm does).
# - fish also auto-executes `fish_user_key_bindings` when it exists (fish
#   4.9.3 bind docs, Description; the call is present in the fish binary)
#   — that is the hook for user-added custom bindings on top of vi mode.
#
# MODE VALUES -> GLYPH MAPPING (consumed by starship.fish's wrapper):
# fish 4.9.3's $fish_bind_mode values are exactly (fish_default_mode_prompt
# + `bind --list-modes`): default insert replace replace_one visual
# operator f F t T. THERE IS NO `normal` VALUE: vi's normal/command mode
# IS `default` — the escape binding in fish_vi_key_bindings does `set
# fish_bind_mode default` (fish 4.9.3 source, on_escape), and the bind
# docs say "The default mode is 'default' (in vi-mode, that's vi's
# 'normal' mode)". Mapping onto nu's two indicators (env.nu defines only
# VI_INSERT and VI_NORMAL):
#   default (vi normal), operator, f, F, t, T -> ❮ (nu VI_NORMAL;
#       fish's own fish_default_mode_prompt also paints [N] for all six)
#   insert, replace, replace_one, visual      -> ❯ (nu VI_INSERT bucket;
#       hermes' env.nu sets no VI_VISUAL indicator, so nu's visual mode
#       falls back to its default prompt indicator there — ❯ is the
#       closest fish parity)
#   [FLAGGED for user confirmation: operator-pending -> ❮ and visual ->
#    ❯ are judgment calls; nu has no separate modes for either.]
# NOTE: emacs mode ALSO reports $fish_bind_mode=default, so the wrapper
# gates the ❮ on $fish_key_bindings being vi/hybrid — the same check
# fish_default_mode_prompt itself uses — otherwise emacs sessions would
# render ❮ while typing.
#
# WHY fish_mode_prompt IS OVERRIDDEN TO AN EMPTY FUNCTION:
# 1. Parity: nu shows only the glyph, never a text mode label. fish's
#    built-in fish_mode_prompt (4.9.3) delegates to
#    fish_default_mode_prompt, which paints `[N]`/`[I]`/`[R]`/`[V]`
#    (bold + trailing space) to the LEFT of the prompt whenever
#    $fish_key_bindings is vi/hybrid — that would sit between the
#    starship body and the trailing glyph. fish docs (interactive.html,
#    "Vi mode commands"): "To disable this feature, override it with an
#    empty function."
# 2. Functional (the glyph must repaint on mode switch): every mode
#    switch ends in the `repaint-mode` input function, which per the
#    bind docs "reexecutes the fish_mode_prompt and redraws the prompt.
#    If no fish_mode_prompt exists or it prints nothing, it acts like a
#    normal repaint." With this empty override, Esc/i redraw the FULL
#    prompt — which is what refreshes the ❮/❯ glyph living inside
#    fish_prompt. (Had fish_mode_prompt kept printing, mode switches
#    would repaint ONLY it and our glyph would freeze.)
# To get fish's text indicators back, delete this override (or have it
# call fish_default_mode_prompt).
#
# OUT OF SCOPE (separate asks, not implemented here): zellij's
# pane-vim-mode plugin (this repo's shared/programs/zellij/config.kdl
# enables no plugins at all — verified by grep), wezterm-level vim
# navigation (wezterm needs no change for shell vi mode; its config is
# untouched).

if status is-interactive
    # functions --query: degrade silently instead of erroring at shell
    # start if the function were ever missing (it ships embedded in fish
    # itself, so this is belt-and-braces, same spirit as the
    # functions --copy guard in starship.fish).
    if functions --query fish_vi_key_bindings
        fish_vi_key_bindings
    end

    # Empty override — both reasons documented in the WHY block above.
    function fish_mode_prompt --description 'suppressed: the mode indicator lives in fish_prompt (vi-mode.fish)'
    end
end
