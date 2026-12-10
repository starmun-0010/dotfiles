# fish conf.d snippets

OS-agnostic fish configuration, shared across machines (same treatment
as the rest of `shared/programs/`).

## How it gets linked

Each `.fish` file here is linked **individually** into
`~/.config/fish/conf.d/<same-name>` by `arch/machine.sh` (its
`link_config` helper: backs up any real file once, then `ln -sfn`).

## Why per-file links, not a whole-dir link

`~/.config/fish/` on this machine's distro (CachyOS) is a REAL directory
owned by the system config, not ours:

- `config.fish` sources `/usr/share/cachyos-fish-config/cachyos-config.fish`
  and adds `~/.opencode/bin` to PATH
- `conf.d/` contains `rustup.fish`

Linking the whole directory would clobber the distro defaults. fish
sources `config.fish` first, then `conf.d/*.fish` in alphabetical order,
so per-file links in conf.d layer cleanly on top of everything the
distro sets up.

## Files

| file | what it does |
|---|---|
| `starship.fish` | starship prompt init + trailing `❮`/`❯` indicator (hermes/nu prompt parity — rationale in the file); glyph is vi-mode-aware (`❮` in vi normal, `❯` in insert-and-everything-else, red on last-command failure); guarded — silent no-op where starship isn't installed |
| `vi-mode.fish` | vi key bindings for interactive shells (`fish_vi_key_bindings`) + empty `fish_mode_prompt` override, so the `❮`/`❯` glyph rendered by `starship.fish` is the only mode signal — hermes/nu parity, rationale in the file; guarded — interactive-only, degrades silently |
| `wezterm-shell.fish` | wezterm OSC 1337 user vars. Hand-written (wezterm ships no official fish script — only bash/zsh). OSC 7 cwd reporting, OSC 133 semantic zones and OSC 0 title come from fish 4.x natively; the file header documents the evidence |
| `zoxide.fish` | zoxide init (`z` frecency dir jumping); guarded — silent no-op where zoxide isn't installed. Phase-8 userland pick, 2026-12-10 |