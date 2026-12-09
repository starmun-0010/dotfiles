# zoxide.fish — zoxide init for fish (frecency-based `z` dir jumping).
#
# Linked INDIVIDUALLY into ~/.config/fish/conf.d/ (see README.md in this
# directory for why). Guarded exactly like starship.fish: machines without
# zoxide installed (or non-interactive shells) get a silent no-op.
#
# Added 2026-12-10: phase-8 userland pick from the old machine's package
# list (nixos/chezmoi/common.nix). The old NixOS box got its init from
# home-manager's programs.zoxide module; no equivalent exists here, so
# this is the manual equivalent — zoxide's own recommended
# `zoxide init fish | source` for interactive shells. Without this
# snippet, `z` simply doesn't exist after installing the package.

if status is-interactive
    # command -q: real-binary check with no stderr noise, same rationale
    # as starship.fish's guard.
    and command -q zoxide
    zoxide init fish | source
end
