# wezterm-shell.fish — wezterm shell integration for fish.
#
# PROVENANCE: hand-written equivalent, NOT a vendor copy (2026-12-09).
# The migration plan referenced wezterm's "official fish integration" at
# shell-integration/fish/wezterm.fish, but no such file exists: the
# wezterm repo ships bash/zsh integration only (assets/shell-integration/
# wezterm.sh — vendored in this repo at shared/programs/wezterm/wezterm.sh,
# which early-returns under fish). Verified 2026-12-09 against wezterm
# main (full git tree, zero *.fish files anywhere) and the 20240203
# release tag. So this is a from-scratch fish equivalent of that script.
#
# WHY IT LIVES IN fish/conf.d/: every interactive fish session sources
# conf.d snippets, so the integration activates wherever fish runs —
# wezterm panes, zellij panes inside wezterm, ssh sessions, etc. The
# placement is terminal-agnostic; the guards below make it a no-op
# anywhere but inside wezterm.
#
# WHAT THIS FILE DELIBERATELY DOES *NOT* EMIT (fish >= 4.0 does it
# natively; verified on fish 4.9.3 on `machine`):
#
#   * OSC 7 (cwd reporting) — fish's embedded config defines
#     __fish_update_cwd_osc (share/functions/__fish_config_interactive.fish),
#     printing `ESC]7;file://$hostname$PWD` on every PWD change and every
#     prompt. Confirmed live on this box (`fish -i` emits
#     `]7;file://machine/...`). wezterm uses it so new tabs/splits inherit
#     the cwd (its docs: "spawning a new tab will use the current working
#     directory of the current tab").
#   * OSC 133 (semantic zones) — fish marks prompt/input/output regions
#     itself (src/terminal.rs: `A;click_events=1` / `B` / `C;cmdline_url=…`
#     / `D;<status>`; MarkPrompt feature flag defaults on since 4.0).
#     Confirmed live on this box. wezterm 20240203's parser
#     (termwiz/src/escape/osc.rs) accepts all of these: unknown key=value
#     params (click_events, cmdline_url) are ignored, and fish URL-escapes
#     cmdline_url, so no raw ';' can corrupt OSC parsing.
#   * OSC 0 (window/tab title) — fish sets it natively too
#     ("]0;<cmd> <cwd> - fish").
#
# Emitting duplicates here would double-mark semantic zones and race on
# OSC 7, so this file adds only the one piece fish does NOT do natively:
#
# WHAT THIS FILE DOES: OSC 1337 user vars, mirroring wezterm's official
# bash/zsh script (shared/programs/wezterm/wezterm.sh):
#   WEZTERM_PROG      command line being run ("" at each prompt)
#   WEZTERM_USER      `id -un` (cached per session)
#   WEZTERM_HOST      hostname (cached; $WEZTERM_HOSTNAME overrides)
#   WEZTERM_IN_TMUX   1/0
# These feed wezterm's Lua hooks (window-events format-tab-title etc.)
# and pane:get_user_vars().
#
# Escape hatches, same names as the official script:
#   WEZTERM_SHELL_SKIP_ALL=1        — disable everything here
#   WEZTERM_SHELL_SKIP_USER_VARS=1 — disable user vars (the only feature left)
#
# NOTE (zellij): this box runs wezterm -> zellij -> fish (wezterm.lua
# default_prog). Whether zellij forwards OSC 1337 (and fish's native
# OSC 7/133/0) through to wezterm is UNVERIFIED — check during live
# testing; if it swallows them, the fix belongs in zellij config or
# passthrough, not in this file.

# --- guards ---------------------------------------------------------------

# Interactive only: conf.d is sourced by EVERY fish (scripts included);
# shell integration is pointless (and noisy) elsewhere.
status is-interactive
or return 0

# Only inside wezterm: wezterm sets WEZTERM_PANE and WEZTERM_UNIX_SOCKET
# in every pane it spawns. Outside wezterm (bare tty, other terminals)
# this file is a pure no-op — non-wezterm fish sessions are unaffected.
set -q WEZTERM_PANE
or set -q WEZTERM_UNIX_SOCKET
or return 0

# Official-script-compatible kill switches.
if set -q WEZTERM_SHELL_SKIP_ALL
    return 0
end
if set -q WEZTERM_SHELL_SKIP_USER_VARS
    return 0
end

# Terminals that choke on OSC sequences (same check as the official
# bash/zsh script). Inside wezterm TERM is xterm-256color, so this never
# fires there; it's pure parity insurance.
switch "$TERM"
    case linux dumb
        return 0
end

# --- implementation -------------------------------------------------------

function __wezterm_set_user_var --argument-names name value
    # wezterm expects base64-encoded values; base64 ships in coreutils
    # everywhere, but guard anyway (the official script does the same).
    type -q base64
    or return 0
    # NOTE: no `--` here — fish's printf does NOT treat `--` as an option
    # terminator (it would be printed as data: `printf '%s' -- foo` -> "--foo").
    # Everything after the format string is data, so values starting with '-'
    # are safe without it. Command substitution strips base64's trailing newline.
    set -l encoded (printf '%s' $value | base64)
    # Under tmux, wrap in tmux's passthrough so the OUTER terminal sees
    # the sequence (needs `set -g allow-passthrough on` in tmux.conf).
    if set -q TMUX
        printf '\033Ptmux;\033\033]1337;SetUserVar=%s=%s\007\033\\' $name $encoded
    else
        printf '\033]1337;SetUserVar=%s=%s\007' $name $encoded
    end
end

function __wezterm_user_vars_prompt --on-event fish_prompt
    # Official script clears WEZTERM_PROG on each prompt (precmd); mirror.
    __wezterm_set_user_var WEZTERM_PROG ""

    # user/host don't change within a session — cache them instead of
    # spawning id/hostname on every prompt (the official script re-runs
    # them each time; prompt latency matters more than staleness here).
    if not set -q __wezterm_cached_user
        set -g __wezterm_cached_user (id -un)
    end
    __wezterm_set_user_var WEZTERM_USER $__wezterm_cached_user

    if set -q WEZTERM_HOSTNAME
        # official script's override hook
        set -g __wezterm_cached_host $WEZTERM_HOSTNAME
    else if not set -q __wezterm_cached_host
        # fish's own $hostname fact — no subprocess needed
        set -g __wezterm_cached_host $hostname
    end
    __wezterm_set_user_var WEZTERM_HOST $__wezterm_cached_host

    if set -q TMUX
        __wezterm_set_user_var WEZTERM_IN_TMUX 1
    else
        __wezterm_set_user_var WEZTERM_IN_TMUX 0
    end
end

function __wezterm_user_vars_preexec --on-event fish_preexec
    # Tell wezterm the full command line about to run (official: WEZTERM_PROG).
    __wezterm_set_user_var WEZTERM_PROG $argv[1]
end