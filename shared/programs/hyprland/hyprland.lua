-- Hyprland config (Phase 1 of the i3 -> Hyprland migration).
-- Ported from shared/programs/i3/config.hermes. See nixos/HYPRLAND_MIGRATION.md
-- and nixos/HYPRLAND_PHASES.md (Phase 1 Handoff) for the "why" behind the
-- deviations from a literal line-by-line port.
--
-- Hyprland 0.56.x has moved off the classic hyprlang `.conf` keyword syntax
-- onto this Lua config (hyprlang is deprecated as of 0.55) -- there is no
-- `hyprland.conf` file, this *is* the config.

local mod = "SUPER"

-- Catppuccin Mocha -- same hex values as shared/programs/rofi/config.rasi
-- and shared/programs/nushell/config.nu, kept in sync deliberately.
local catppuccin = {
  rosewater = "f5e0dc", flamingo = "f2cdcd", pink = "f5c2e7", mauve = "cba6f7",
  red = "f38ba8", maroon = "eba0ac", peach = "fab387", yellow = "f9e2af",
  green = "a6e3a1", teal = "94e2d5", sky = "89dceb", sapphire = "74c7ec",
  blue = "89b4fa", lavender = "b4befe", text = "cdd6f4", subtext1 = "bac2de",
  subtext0 = "a6adc8", overlay2 = "9399b2", overlay1 = "7f849c", overlay0 = "6c7086",
  surface2 = "585b70", surface1 = "45475a", surface0 = "313244", base = "1e1e2e",
  mantle = "181825", crust = "11111b",
}

-- Hyprland's color fields want 0xAARRGGBB; Catppuccin hexes are bare RGB.
local function argb(hex)
  return "0xff" .. hex
end

-- i3's `set $ws1 "1:"` etc (config.hermes lines 89-98).
--
-- REVISED after a live waybar animation bug: the `name:N:` prefix approach
-- below (kept as a comment for history) put workspaces 1/5/8/9/10 on
-- Hyprland's "named workspace" path, which auto-assigns them NEGATIVE IDs
-- in creation order -- completely unrelated to N. `hyprctl workspaces`
-- confirmed this live: "10:" got id -1339, "1:" got -1338, "5:" got -1337
-- (created in that order this session). hyprland/workspaces' slide
-- animation picks direction from `new_id > old_id`, so switching 5 -> 10
-- (-1337 -> -1339, a decrease) animated backwards despite 10 being "to the
-- right" of 5 in every visual/numeric sense.
--
-- Fix: keep `ws` as plain numeric strings (real ID == N, so ID order always
-- matches N order -- no more direction bugs, for any pair of workspaces)
-- and get the Nerd Font glyph back via each workspace rule's `default_name`
-- field instead of baking it into the ws string itself. See `ws_icons` and
-- the workspace_rule loop below.
--
-- (Old approach, now unused: bare numeric strings without `name:` were
-- confirmed live to error -- `hyprctl dispatch 'hl.dsp.focus({workspace =
-- "5:"})'` -> `Bad workspace` -- which is why `name:` got added in the
-- first place; `default_name` sidesteps that dispatcher-syntax limit
-- entirely since it's set via workspace_rule, not the workspace selector.)
local ws = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" }

-- Nerd Font glyphs for the icon-bearing workspaces (firefox/code/
-- wezterm+AWS VPN/postman/slack, matching the assign rules below) --
-- applied via `default_name` in the workspace_rule loop below, not baked
-- into `ws` (see comment above for why).
local ws_icons = {
  [1] = "", [5] = "", [8] = "", [9] = "", [10] = "",
}

------------------------------------------------------------
---- AUTOSTART ----
------------------------------------------------------------

-- Only the bar itself, since it's this phase's own deliverable and won't
-- render otherwise. Everything else i3 auto-started (wallpaper, lock
-- daemon, bluetooth, dex, firefox/slack) is deliberately NOT here -- that's
-- Phase 4/5 territory, not this phase's job.
--
-- lxpolkit ADDED in Phase 2 (not Phase 1's original scope): Phase 2's own
-- Verify checklist requires triggering a real polkit prompt to confirm the
-- float/center/stay_focused window rule below actually works, which is
-- untestable with no agent running -- no other phase's To-do claims this
-- (checked Phase 1 and Phase 5 explicitly), so it's picked up here rather
-- than left as a dangling gap.
--
-- hypridle/hyprpaper ADDED in Phase 4: without hypridle actually running,
-- the existing mod+Escape -> `loginctl lock-session` bind (below) has
-- nobody listening for logind's Lock D-Bus signal and does nothing --
-- confirmed live this phase (see HYPRLAND_PHASES.md Phase 4 Handoff) that
-- hypridle is what turns that signal into an actual `hyprlock` launch via
-- its own `general.lock_cmd`. hyprlock itself is NOT autostarted here --
-- it's launched on demand (by hypridle's lock_cmd, or the bind below),
-- never as a standing background process.
--
-- Phase 5 addition, and the FIRST thing this hook does: the systemd --user
-- manager does NOT automatically learn WAYLAND_DISPLAY/
-- HYPRLAND_INSTANCE_SIGNATURE/XDG_CURRENT_DESKTOP just because Hyprland is
-- running -- confirmed live by unsetting them from `systemctl --user
-- show-environment` and watching a freshly `systemd-run --user`-spawned
-- process come up with neither var set, and `hyprctl` fail outright
-- ("HYPRLAND_INSTANCE_SIGNATURE not set!"). This is the exact same class of
-- gap i3's config.hermes lines 17-29 papers over for DISPLAY/XAUTHORITY/
-- DBUS_SESSION_BUS_ADDRESS (that workaround's own `set-environment` line),
-- just with Wayland-native variable names -- the migration doc's guess that
-- it'd be "likely unnecessary" under Hyprland was wrong, confirmed wrong by
-- this exact live test, not assumed. Real, load-bearing consequence: dunst
-- is D-Bus/systemd-activated (see the dunst section below and Phase 5
-- Handoff), so without this line it starts with no WAYLAND_DISPLAY and
-- can't reach the compositor at all. `dbus-update-activation-environment
-- --systemd` updates both the D-Bus activation environment and the
-- systemd --user manager's environment in one call (confirmed installed at
-- /usr/bin, ships with dbus itself, not Nix-specific).
--
-- DBUS_SESSION_BUS_ADDRESS ADDED here for the same reason, found live:
-- the systemd --user manager is one long-lived daemon per UID, so i3's own
-- `set-environment DBUS_SESSION_BUS_ADDRESS=...` (config.hermes line 29,
-- pointed at i3's private dbus-run-session bus) has no matching reset when
-- i3 exits -- that override just sits there as stale global state. A
-- fresh boot straight into Hyprland never hits this (nothing has touched
-- the var yet, so it's still the real /run/user/$UID/bus), but i3 -> exit
-- -> Hyprland does: dbus-activated services Hyprland needs (the portal,
-- at-spi, etc. that waybar's own startup depends on) inherit the stale
-- address and try to register on i3's now-dead bus, which times out --
-- this is the exact failure chased down in HYPRLAND_PHASES.md's Waybar
-- section. Re-propagating Hyprland's own (correct) DBUS_SESSION_BUS_ADDRESS
-- here self-heals it on every start regardless of what the prior session
-- left behind.
hl.on("hyprland.start", function()
  hl.exec_cmd(
    "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS"
  )
  hl.exec_cmd("waybar")
  -- Hidden by default (see the bar-visibility section below) -- waybar's
  -- own `start_hidden` config option turned out to only apply a CSS
  -- class with no effect in our theme (style.css has no `.hidden` rule),
  -- so this drives the same proven SIGUSR2 signal used everywhere else
  -- instead. The delay gives waybar time to actually start and register
  -- its signal handlers first (HYPRLAND_PHASES.md notes a fresh launch's
  -- full startup, IPC included, can take a couple seconds).
  hl.exec_cmd("sleep 2 && pkill -SIGUSR2 waybar")
  hl.exec_cmd("lxpolkit")
  hl.exec_cmd("hypridle")
  hl.exec_cmd("hyprpaper")

  -- Phase 5: bluetooth autoconnect (config.hermes lines 43-44) -- unchanged,
  -- bluetoothctl is compositor-agnostic per the migration doc's own note.
  hl.exec_cmd("echo -e 'connect 23:02:24:14:13:2E' | bluetoothctl")
  hl.exec_cmd("echo -e 'nconnect 74:45:CE:F5:01:59' | bluetoothctl")

  -- Phase 5: firefox/slack (config.hermes lines 46-47). NOT routed through
  -- dex -- see Phase 5 Handoff: dex was never actually installed on this
  -- machine (confirmed via both `apt` and the live nix profile), so i3's
  -- own `exec_always dex --autostart --environment i3` line has silently
  -- been a no-op (ENOENT, i3 doesn't surface exec_always failures) this
  -- whole time. Direct exec lines here are a straight port of the two
  -- autostart apps i3 actually manages to launch (its own explicit exec
  -- lines, not dex), not a new dependency on a tool that was never real.
  hl.exec_cmd("firefox")
  hl.exec_cmd("slack")
end)

------------------------------------------------------------
---- MONITORS / MULTI-OUTPUT (Phase 3 -- autorandr replacement) ----
------------------------------------------------------------

-- autorandr is X11/xrandr-based and cannot run under Wayland at all (the
-- gap HYPRLAND_PHASES.md's intro flags) -- it isn't "ported" below, it's
-- replaced. Chose Hyprland's native hl.monitor()/hl.on("monitor.added"/
-- "monitor.removed") over kanshi: this build already deviates heavily from
-- mainline Hyprland (deprecated hyprlang, hl.* Lua config, hl.dsp.*
-- dispatcher names -- Phase 0), so kanshi's compatibility with this
-- specific fork's wlr-output-management support is completely unverified,
-- whereas every hl.* call below was live-probed against the real running
-- instance first (see Phase 3 Handoff) -- more confidence for less new
-- surface area (no extra package, no second config file). Revisit if the
-- native approach proves flaky under a real hotplug.
--
-- Connector names: only "eDP-1" is confirmed live (`hyprctl monitors` on
-- this actual session) -- this machine has never been physically docked
-- during any phase 0-3 session (Phase 2's Handoff already flagged this).
-- "HDMI-1" below is carried over unverified from hermes.nix's autorandr
-- `profiles.docked` EDID-fingerprint block (grep "programs.autorandr" in
-- nixos/chezmoi/hermes.nix), not independently confirmed under Wayland.
-- **Needs a real physical dock test** -- see Phase 3 Handoff for exactly
-- what to check when that happens.
--
-- Real gap found this phase, not guessed around: the i3 config
-- (config.hermes lines 236-238) assigns workspaces across THREE outputs
-- ($monitor_left = "HDMI-1", $monitor_right = "DP2", $monitor_internal =
-- "eDP1"), but hermes.nix's autorandr `profiles.docked` only ever defines
-- TWO outputs (eDP-1 + HDMI-1) -- there is no DP2 fingerprint or config
-- entry anywhere in this repo. Rather than invent a third connector name
-- with zero backing data, monitor_right collapses onto the same output as
-- monitor_left (HDMI-1) below. If a real third monitor turns up at the
-- dock, this needs revisiting with actual `hyprctl monitors` output.
local monitor_internal = "eDP-1"
local monitor_external = "HDMI-1" -- serves both i3's old "left" and "right" roles, see above

-- Workspace -> output assignment (i3 config.hermes lines 242-251). Unlike
-- hl.window_rule, hl.workspace_rule's `monitor` field was confirmed live to
-- accept a monitor name that doesn't currently exist without erroring
-- (`hyprctl configerrors` stayed empty) -- the same graceful-fallback
-- behavior Phase 1 already found for hl.dsp.workspace.move({monitor=...}).
-- So these rules load safely even while undocked; they simply have no
-- effect until "HDMI-1" actually exists.
local workspace_outputs = {
  monitor_external, monitor_external, monitor_internal, monitor_external, monitor_external,
  monitor_internal, monitor_external, monitor_external, monitor_internal, monitor_internal,
}
for i = 1, 10 do
  local icon = ws_icons[i]
  hl.workspace_rule({
    workspace = ws[i],
    monitor = workspace_outputs[i],
    -- ws is now plain numeric (see comment above ws_icons) -- this is what
    -- puts the glyph back without reintroducing the negative-ID bug.
    default_name = icon and (tostring(i) .. ":" .. icon) or nil,
  })
end

-- Docked/mobile position+resolution switching -- the actual autorandr
-- replacement; the workspace pinning above is static and doesn't need
-- this, it only tells Hyprland where a workspace *prefers* to live once a
-- monitor exists. Values are ported directly from hermes.nix's autorandr
-- `profiles.docked`/`profiles.mobile` `config` blocks -- mode + position
-- only. `primary` is dropped, not missed: HL.MonitorSpec (the shipped
-- hl.meta.lua stub's full field list) has no `primary` field at all --
-- Hyprland has no single-primary-monitor concept to carry autorandr's
-- `primary = true` to.
--
-- `scale = 1` on eDP-1 is a REAL fix, not a straight port: autorandr's
-- config blocks never set a scale either, but under X11 that meant "no
-- scaling" (X11 has no auto-DPI-detection path autorandr would need to
-- override). Hyprland DOES auto-detect a scale from the monitor's physical
-- size/resolution, and was picking 1.50 for this same eDP-1 panel --
-- confirmed as the cause of the reported "everything way too zoomed in on
-- Hyprland vs i3" symptom. Forcing 1 here reproduces i3's actual effective
-- scale instead of leaving Hyprland's own guess in place.
local function apply_mobile_layout()
  hl.monitor({ output = monitor_internal, mode = "1920x1200", position = "0x0", scale = 1 })
end

local function apply_docked_layout()
  hl.monitor({ output = monitor_internal, mode = "1920x1200", position = "2560x0", scale = 1 })
  hl.monitor({ output = monitor_external, mode = "2560x1440", position = "0x0" })
end

-- Fires once at real startup (hyprland.start) and again on every hotplug
-- event -- confirmed live that hl.on accepts both "monitor.added" and
-- "monitor.removed" as event names without erroring. Detects "docked" by
-- literally checking whether monitor_external is in the current monitor
-- list, rather than by EDID fingerprint like autorandr did -- Wayland/DRM
-- connector names are stable per physical port (unlike X11's, which is why
-- autorandr needed fingerprint matching in the first place), so this is
-- the simpler equivalent, not a corner cut.
local function reconcile_monitors()
  local docked = false
  for _, m in ipairs(hl.get_monitors()) do
    if m.name == monitor_external then
      docked = true
    end
  end
  if docked then
    apply_docked_layout()
  else
    apply_mobile_layout()
  end
end

hl.on("hyprland.start", reconcile_monitors)
hl.on("monitor.added", reconcile_monitors)
hl.on("monitor.removed", reconcile_monitors)

------------------------------------------------------------
---- GENERAL / THEME ----
------------------------------------------------------------

-- config.hermes: `gaps inner 10` / `smart_gaps inverse_outer`. Outer gaps
-- were never set in the i3 config (defaulted to 0), so inverse_outer (which
-- only removes the *outer* gap for a lone window) was already a no-op there
-- -- ported as gaps_out = 0 directly, nothing lost.
--
-- `default_border none` / `hide_edge_borders smart` / `smart_borders on` are
-- dropped: i3 ran borderless and relied on gaps/picom opacity for focus
-- indication. This phase's own brief asks for Catppuccin colors in
-- general.col.active_border/inactive_border, which only render with a
-- nonzero border_size -- so unlike i3, this config keeps a visible 2px
-- border to actually show those colors. No Hyprland equivalent exists for
-- "smart" edge-border suppression anyway.
hl.config({
  general = {
    gaps_in = 10,
    gaps_out = 0,
    border_size = 2,
    layout = "dwindle",
    col = {
      -- client.focused border $lavender / client.unfocused+focused_inactive
      -- border $overlay0 (config.hermes lines 200-202). Hyprland's general{}
      -- only has one active + one inactive slot (no separate
      -- focused_inactive, no urgent slot) -- accepted simplification.
      active_border = argb(catppuccin.lavender),
      inactive_border = argb(catppuccin.overlay0),
    },
  },
  misc = {
    -- client.background $base (config.hermes line 205).
    background_color = argb(catppuccin.base),
  },

  -- Phase 2: picom -> Hyprland decoration port. picom ran as a separate
  -- X11 compositor process with its own config file
  -- (shared/programs/picom/picom.conf); Hyprland's compositor is built in, so all
  -- of this lives here in general config instead of a second process.
  decoration = {
    -- picom `active-opacity = 0.96` / `inactive-opacity = 0.90` -- these
    -- are genuinely native Hyprland options with matching names, direct
    -- port per HYPRLAND_MIGRATION.md's mapping table.
    --
    -- REVISED off that direct port: at 0.90/0.96 both states sat close
    -- enough to opaque that the blur below (a picom feature with no
    -- opacity equivalent there, so never tuned against transparency before)
    -- was barely visible -- reported live as looking "dark"/muddy rather
    -- than glassy. Split the two states instead of moving them together:
    -- active stays close to opaque so the focused window -- the one
    -- actually being read -- stays crisp, but not fully opaque like the
    -- first pass (0.98) landed -- brought down slightly so the glass
    -- effect shows on the focused window too, not just unfocused ones;
    -- inactive drops a lot further (0.70) so unfocused windows lean into
    -- the blur/vibrancy below and read as glassy rather than as a
    -- slightly-dimmed opaque window.
    active_opacity = 0.92,
    inactive_opacity = 0.70,
    -- picom `corner-radius = 15` -- direct port.
    rounding = 15,
    -- Net-new, no picom equivalent (picom's rounding was a plain circular
    -- radius). Default rounding_power (2.0) is that same plain circular
    -- corner; raising it bends the curve into a squircle/superellipse --
    -- closer to the smooth, continuous curvature "liquid glass" UIs use
    -- instead of a flat quarter-circle bite out of each corner.
    rounding_power = 3.5,
    shadow = {
      enabled = true,
      -- picom `shadow { radius = 10; opacity = 70; }`. Hyprland's shadow
      -- has no separate radius/opacity pair, so this is an approximation,
      -- not a literal transcription (per the migration doc's own caveat):
      -- `range` is the closest analog to picom's blur radius, kept at the
      -- same value (10); `opacity 70` (out of 100) becomes the alpha
      -- channel of the color itself (0xb3 = ~70% of 0xff). picom never set
      -- an explicit shadow color, which defaults to black there, so this
      -- stays black rather than pulling in a Catppuccin color that was
      -- never part of the original.
      range = 10,
      render_power = 3,
      color = "0xb3000000",
    },
    blur = {
      enabled = true,
      -- picom `blur { method = "gaussian"; size = 10; deviation = 25.0; }`.
      -- Hyprland's blur is a multi-pass box/kawase-style blur, not
      -- gaussian, so size/deviation don't map 1:1 -- these are tuned to
      -- look comparably strong, not copied numbers. Confirmed live (no
      -- configerrors) but not yet visually eyeballed side-by-side with the
      -- old picom look -- see Handoff.
      --
      -- REVISED down from size=8/passes=3: that combo (heavy diffusion,
      -- 3 box-blur passes stacked) reads as a uniform frosted/matte smear
      -- -- what's behind the window turns into one averaged blob of color.
      -- "Liquid glass" wants the opposite: enough blur to read as glass,
      -- not so much that individual shapes/colors behind it flatten out --
      -- so less size and fewer passes, leaning on contrast/vibrancy below
      -- to do the "glassy" work instead of raw diffusion strength.
      size = 6,
      passes = 2,
      -- Default contrast (0.8916, <1) softens/flattens whatever's blurred
      -- -- another matte contributor. >1 sharpens it back up, closer to
      -- looking through actual glass than through a wax-paper diffuser.
      contrast = 1.1,
      -- Net-new, no picom equivalent (picom's blur had no vibrancy/
      -- brightness knobs). Left at Hyprland's own defaults (vibrancy
      -- 0.1696, brightness 1.0) the blur read flat/dark once
      -- inactive_opacity above dropped low enough to actually show it.
      -- Pushed up to lean into the "glassy" look on unfocused windows
      -- rather than fight it: vibrancy boosts saturation of whatever's
      -- blurred behind the window instead of washing it out gray;
      -- brightness > 1 lightens it back up.
      vibrancy = 0.35,
      brightness = 1.1,
      -- Default false: each transparent window blurs whatever's directly
      -- behind it, including *other* already-blurred transparent windows,
      -- so overlapping windows compound into a muddier, more matte blur
      -- the more of them stack. xray samples the real desktop background
      -- once instead -- cleaner, more distinct "glass" per window rather
      -- than blur-on-blur soup.
      xray = true,
    },
  },
  animations = {
    enabled = true,
  },

  -- Phase 5: touchpad parity (config.hermes lines 253-262).
  input = {
    touchpad = {
      -- `xinput set-prop ... 'libinput Tapping Enabled' 1` -- clean 1:1
      -- port, field name confirmed live via `hyprctl getoption
      -- input:touchpad:tap_to_click` (returned `true` after being set,
      -- zero configerrors), not guessed from the classic `.conf` name
      -- (`tap-to-click`, hyphenated -- the Lua field is underscored).
      tap_to_click = true,
    },
  },
})

-- Single-window border suppression. The `border_size = 2` decision above
-- (see that comment) deliberately keeps a border always on so the
-- active/inactive Catppuccin colors have something to render onto -- but a
-- lone window on a workspace has nothing to distinguish itself *from*, so
-- suppressing just its border recovers a bit of i3's borderless feel
-- without reverting that decision for the multi-window case. `w[tv1]` /
-- `f[1]` are Hyprland's window-count selectors (tiled+visible count == 1 /
-- floating count == 1); `no_border` on a workspace_rule was confirmed live
-- (`hyprctl eval`, `hyprctl configerrors` empty after) to suppress the
-- border directly, no window_rule/`onworkspace` matcher needed.
hl.workspace_rule({ workspace = "w[tv1]", no_border = true })
hl.workspace_rule({ workspace = "f[1]", no_border = true })

------------------------------------------------------------
---- HYPRGLASS (liquid-glass plugin) ----
------------------------------------------------------------

-- Installed via hyprpm, not nix (hyprpm add https://github.com/hyprnux/
-- hyprglass && hyprpm enable hyprglass -- see session notes; needed a
-- sudoers PATH fix first, hyprpm's sudo'd `make installheaders` step
-- couldn't see the nix devshell's cmake/wayland-scanner otherwise).
--
-- The decoration.blur block above is diffusion + color-grading only -- no
-- refraction, no chromatic aberration, no specular highlight -- so no
-- amount of tuning it produces an actual "looks like glass" result, just
-- a tinted frosted pane. hyprglass adds a real render pass for those
-- (edge refraction, chromatic aberration, specular highlight, lens
-- distortion) and auto-sets `noblur` on every window it applies to, so it
-- replaces decoration.blur wherever it's active. That block stays as the
-- fallback for whatever hyprglass doesn't cover (below: fullscreen; also
-- anything if the plugin is later disabled/unloaded).
--
-- Guarded so this file still loads on a machine where the plugin hasn't
-- been hyprpm-enabled yet (`hl.plugin.hyprglass` is nil until it is).
if hl.plugin.hyprglass then
  -- REVISED off default_preset="glass": settings resolve preset chain
  -- first, global overrides second (per the plugin's own README), so a
  -- named preset's baked-in numbers were winning over anything set here.
  -- Dropping the preset entirely and driving every effect knob directly
  -- guarantees these numbers are what actually renders.
  --
  -- REVISED again off a first pass that pushed every knob up uniformly
  -- (reported live as "matte bloomy"): fresnel_strength/specular_strength
  -- are glow/highlight terms, and blur_strength/blur_iterations (left at
  -- plugin defaults 2.0/3 in that first pass, never actually touched) are
  -- the literal Gaussian-frost step of the pipeline -- cranking glow on
  -- top of un-lowered heavy blur is exactly "matte base with a bloomy
  -- sheen on top," not glass. Those two pairs pull toward soft/diffuse;
  -- refraction_strength/chromatic_aberration/contrast pull toward crisp/
  -- lensy instead, which is the actual "looks like glass" direction --
  -- lowered the first pair well under their defaults, kept the second
  -- pair high.
  hl.plugin.hyprglass.config({
    -- Matches the Catppuccin Mocha theme used everywhere else in this
    -- config, rather than the plugin's own light-theme default.
    default_theme = "dark",
    blur_strength = 0.8, -- default 2.0 -- less frosting, more clarity
    blur_iterations = 1, -- default 3
    refraction_strength = 0.9, -- default 0.6 -- the actual lensing effect
    chromatic_aberration = 0.7, -- default 0.5
    fresnel_strength = 0.3, -- default 0.6 -- dialed down, was contributing bloom
    specular_strength = 0.35, -- default 0.8 -- crisp small highlight, not a glow
    lens_distortion = 0.7, -- default 0.5 (center dome magnification)
    edge_thickness = 0.05, -- default 0.06 -- crisp thin edge, not a wide soft band
    tint_color = 0x8899aa33, -- same hue as default, moderate alpha (was 0x55, too washed)
    -- Dark theme's own defaults (brightness 0.82, contrast 0.90,
    -- saturation 0.80, vibrancy 0.15) all pull toward muted/dim -- the
    -- same "matte" direction already fought once on Hyprland's own blur.
    -- contrast pushed above 1.0 specifically for crispness, not just to
    -- neutralize the dim default.
    dark = { brightness = 1.0, contrast = 1.15, saturation = 1.0, vibrancy = 0.3 },
  })
end

-- Fullscreen content (video, games) refracted through a glass edge reads
-- as broken, not stylish -- called out explicitly in the plugin's own
-- README as the standard exclusion.
hl.window_rule({ match = { fullscreen = true }, tag = "+hyprglass_disabled" })

-- Middle-click-zone flatten (`xinput set-button-map ... 1 1 3 4 5 6 7`,
-- config.hermes lines 254-262) -- RESEARCHED, NOT PORTED: accepted
-- regression, per this phase's own brief ("if so, document it as an
-- accepted regression rather than forcing a hack"). Hyprland/libinput's
-- touchpad config exposes exactly two click methods: the default
-- (`clickfinger_behavior = false`), which is libinput's "buttonareas" --
-- the same 3-zone bottom-strip behavior the touchpad already has without
-- any extra config, left/middle/right -> button 1/2/3, matching what i3's
-- xinput line was overriding *away* from -- or `clickfinger_behavior =
-- true`, which drops zones entirely in favor of finger-count-based
-- clicking (1/2/3 fingers anywhere on the pad -> left/right/middle).
-- Neither one has a "remap just this one zone to a different button"
-- knob -- confirmed via the shipped `hl.meta.lua` stub's full
-- `HL.ConfigOpt.Input.Touchpad` field list (`clickfinger_behavior`,
-- `disable_while_typing`, `drag_3fg`, `drag_lock`, `flip_x`, `flip_y`,
-- `middle_button_emulation`, `natural_scroll`, `scroll_factor`,
-- `tap_and_drag`, `tap_button_map`, `tap_to_click` -- `tap_button_map` is
-- for TAP finger-count mapping, not physical click-zone remapping, a
-- plausible-sounding false lead ruled out by reading its actual meaning).
-- Switching to `clickfinger_behavior = true` would be a strictly bigger
-- behavior change than i3 ever had (it would also change how right-click
-- itself works, not just flatten the unwanted middle zone), so this stays
-- on the default buttonareas method with the middle zone un-flattened --
-- a real, small regression (bottom-middle now fires an actual middle
-- click instead of a left click), left as-is rather than forced.

------------------------------------------------------------
---- ANIMATIONS (net-new -- picom did no window animations) ----
------------------------------------------------------------

-- Not a port of anything in picom.conf (picom never animated windows) --
-- this phase's brief calls it net-new and asks to "keep it simple/subtle
-- to start". Two curves, five leaves, all confirmed live (`hyprctl eval`
-- against the real running instance, `hyprctl configerrors` empty after
-- each) rather than guessed: `bezier` needs a curve name that was actually
-- defined via `hl.curve` first (or the "default" builtin), and `hl.animation`
-- validates `leaf` against a fixed set of real animation leaf names --
-- typing an invalid one (tested with a deliberately bogus leaf name) errors
-- immediately rather than silently no-op'ing.
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })

hl.animation({ leaf = "global", enabled = true, speed = 6, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "linear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "linear" })
hl.animation({ leaf = "border", enabled = true, speed = 5, bezier = "easeOutQuint" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "linear" })

------------------------------------------------------------
---- WINDOW RULES (i3 `assign`) ----
------------------------------------------------------------

-- i3's `assign` rules are evaluated top-to-bottom, first match wins
-- (config.hermes lines 124-135 comment). Hyprland's window rules are the
-- OPPOSITE: last matching rule wins for a given property, and this only
-- holds among rules of the same name-status (named rules all evaluate
-- before anonymous ones, regardless of position) -- confirmed via Hyprland
-- wiki/community docs. So: no `name` field on any of these (keeps them all
-- anonymous, meaning pure declaration order applies), and the specific
-- per-project VS Code title rules are placed AFTER the catch-all
-- `class="^code$"` rule so they win, the reverse order from the i3 original.
--
-- `silent` is NOT a separate field (that errors: "unknown field 'silent'",
-- confirmed live) -- like the old flat `.conf` syntax, it's a suffix on the
-- `workspace` string itself (`"<name> silent"`), confirmed via the actual
-- format-string template ("workspace {} silent") found in the installed
-- binary.
local function ws_silent(name)
  return name .. " silent"
end

hl.window_rule({ match = { class = "^firefox$" }, workspace = ws_silent(ws[1]) })
hl.window_rule({ match = { class = "^code$" }, workspace = ws_silent(ws[5]) })
hl.window_rule({
  match = { class = "^code$", title = ".* %- cld %- Visual Studio Code$" },
  workspace = ws_silent(ws[7]),
})
hl.window_rule({
  match = { class = "^code$", title = ".* %- 2025 %- Visual Studio Code$" },
  workspace = ws_silent(ws[7]),
})
-- literal dots need escaping for the regex matcher; `\\.`, not `\.` --
-- Lua's double-quoted strings error on unrecognized escapes like `\.`.
hl.window_rule({ match = { class = "^org\\.wezfurlong\\.wezterm$" }, workspace = ws_silent(ws[8]) })
hl.window_rule({ match = { class = "^AWS VPN Client$" }, workspace = ws_silent(ws[8]) })
hl.window_rule({ match = { class = "^postman$" }, workspace = ws_silent(ws[9]) })
hl.window_rule({ match = { class = "^slack$" }, workspace = ws_silent(ws[10]) })

------------------------------------------------------------
---- WINDOW RULES (picom opacity-rule / polkit for_window port) ----
------------------------------------------------------------

-- picom `opacity-rule = ["100:name *= 'YouTube'"]` -- full opacity for
-- video playback to avoid banding. picom matched on a substring of the
-- X11 window _name_; the only browser in this config is Firefox (see the
-- `^firefox$` assign rule above), and a YouTube tab's title always
-- contains "YouTube" somewhere (position varies by video), so `.*YouTube.*`
-- on `title` is the equivalent substring match, not a guessed class/title --
-- confirmed live that this field/value combination parses with no
-- configerrors. `"1.0 override"` (not just `"1.0"`) forces this window
-- past the general active/inactive opacity above regardless of focus
-- state, matching picom's `opacity-rule` semantics (an unconditional
-- override, not just a different default).
hl.window_rule({
  match = { class = "^firefox$", title = ".*YouTube.*" },
  opacity = "1.0 override",
})

-- i3 `for_window [class="Lxpolkit"] floating enable, move position center,
-- focus, urgent enable` (config.hermes line 38) -- load-bearing fix from
-- the prior session: lxpolkit's auth dialog doesn't grab focus or switch
-- workspace on its own, so fprintd enroll/delete can silently time out
-- waiting on a prompt nobody sees. `float`/`center`/`stay_focused` are the
-- three fields confirmed live (via deliberate "unknown field" probing
-- against a real running instance, not guessed from the classic
-- windowrulev2 keyword names) to replicate that intent. No Hyprland
-- window-rule field exists for i3's "urgent enable" (probed and confirmed
-- `unknown field 'urgent'` live) -- dropped, not silently missed; the
-- float+center+stay_focused combination already makes the dialog
-- impossible to miss without it.
hl.window_rule({
  match = { class = "^Lxpolkit$" },
  float = true,
  center = true,
  stay_focused = true,
})

------------------------------------------------------------
---- KEYBINDS ----
------------------------------------------------------------

-- Session / WM control
hl.bind(mod .. " + SHIFT + Q", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd("hyprctl reload"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())

-- Launchers / utilities -- unchanged 1:1 ports of config.hermes lines
-- 58-60, 263. rofi and flameshot run as-is via XWayland for now (no
-- rofi-wayland/grim+slurp swap in this phase -- out of Phase 1's scope).
hl.bind(mod .. " + D", hl.dsp.exec_cmd("rofi -modi drun,run -show drun"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("flameshot gui"))
hl.bind(mod .. " + Escape", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mod .. " + T", hl.dsp.exec_cmd("nixGL wezterm"))

-- Bar visibility (config.hermes lines 49 + 214: `$mod+m` `bar mode toggle`
-- plus `mode hide`, which auto-hid i3bar except while holding $mod).
-- Hidden by default (config.jsonc `start_hidden`); waybar's
-- `on-sigusr1`/`on-sigusr2` are set to explicit "show"/"hide"
-- (config.jsonc), not their toggle/reload defaults -- both signals are
-- idempotent, so every trigger below just computes what it wants and
-- fires the matching signal outright. (An earlier version tried to track
-- a mirrored "is it visible" boolean to use a single toggle signal
-- safely across independent triggers; that mirror desynced from reality
-- after config reloads and duplicate press events, which is exactly the
-- stuck-bar bug this replaced.)
local function waybar_show()
  hl.exec_cmd("pkill -SIGUSR1 waybar")
end

local function waybar_hide()
  hl.exec_cmd("pkill -SIGUSR2 waybar")
end

-- nil = no manual pin, default hidden; true/false = pinned shown/hidden
-- (i3's dock/hide mode toggle) -- holding mod to peek still overrides a
-- pin (see below).
local waybar_manual_pin = nil

-- config.hermes's nav-indicator script forced the i3bar visible
-- (`i3-msg bar hidden_state show`) whenever entering the nav/resize
-- binding_mode, so you could actually see the mode indicator, resetting
-- it back on exit -- ported here the same way: a submap being active
-- forces the bar visible regardless of the pin, since the whole point is
-- to see the "resize"/"nav" indicator (`hyprland/submap` module) even
-- while otherwise hidden.
local function submap_active()
  local name = hl.get_current_submap()
  return name ~= nil and name ~= ""
end

local function waybar_wants_visible()
  if submap_active() then
    return true
  end
  if waybar_manual_pin ~= nil then
    return waybar_manual_pin
  end
  return false
end

local function apply_waybar_visibility()
  if waybar_wants_visible() then
    waybar_show()
  else
    waybar_hide()
  end
end

hl.on("keybinds.submap", apply_waybar_visibility)

hl.bind(mod .. " + M", function()
  waybar_manual_pin = not waybar_wants_visible()
  apply_waybar_visibility()
end)

-- Hold-to-peek: pressing bare mod (no other key) shows the bar for as
-- long as it's held, then releasing restores whatever state it was
-- already tracking towards (the manual pin if set, otherwise fullscreen
-- state). kanata's tabmeta tap-hold (shared/programs/kanata/kanata.kbd)
-- is what actually sends this Super_L down/up to Hyprland when the
-- mapped key is held past its tap threshold.
--
-- Both edges are read off the low-level "input.keyboard.key" event
-- rather than a `bind`/`bindr` pair on the Super_L keysym -- confirmed
-- live via debug logging that Hyprland silently drops a `bindr`'s
-- press/release pairing for this key whenever another keybind (e.g. the
-- mod+8 workspace switch) fires while it's held; the physical release
-- still happens (visible on the raw input event) but the paired bindr
-- callback just never runs. 133 is the XKB keycode Hyprland reports for
-- physical Super_L (evdev KEY_LEFTMETA=125, +8 XKB offset) on this
-- machine's keyboard -- captured live off the same debug log.
local SUPER_L_KEYCODE = 133

hl.on("input.keyboard.key", function(keycode, _timestamp, state)
  if keycode ~= SUPER_L_KEYCODE then
    return
  end
  if state == 1 then
    waybar_show()
  elseif state == 0 then
    apply_waybar_visibility()
  end
end)

-- Brightness (config.hermes lines 51-52). No modifier, same as the i3
-- originals -- confirmed live that hl.bind accepts a bare XF86 key string
-- with no `mod .. " + "` prefix, registers correctly (`hyprctl binds`),
-- and the exec_cmd dispatcher actually moves real backlight brightness
-- (`brightnessctl -m` before/after: 20% -> 30% -> back to 20%).
-- `brightnessctl` writes straight to the intel_backlight sysfs node, no
-- X11/xbacklight dependency (added to home.packages in hermes.nix).
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set +10%"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 10%-"))

-- Split / fullscreen / floating-focus toggle
--
-- i3 let you force a container's split axis explicitly (`split vertical` /
-- `split horizontal`, config.hermes lines 62-63). Dwindle has no equivalent
-- of forcing an axis -- only `togglesplit`, which flips whatever the current
-- axis is. Both binds are kept (so both original keys still do something)
-- but they now perform the same toggle rather than two distinct actions --
-- documented, not silently dropped.
hl.bind(mod .. " + CTRL + V", hl.dsp.layout("togglesplit"))
hl.bind(mod .. " + CTRL + H", hl.dsp.layout("togglesplit"))

hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ action = "toggle", mode = "fullscreen" }))

-- i3's `focus mode_toggle` (config.hermes line 76) toggles which stack --
-- floating or tiled -- has focus; Hyprland has no equivalent concept of
-- separate floating/tiled focus stacks. Nearest useful behavior: toggle the
-- focused window's own floating state.
hl.bind(mod .. " + SPACE", hl.dsp.window.float({ action = "toggle" }))

-- Focus movement (config.hermes lines 66-69)
hl.bind(mod .. " + J", hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + K", hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + L", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + H", hl.dsp.focus({ direction = "left" }))

-- Move window in a direction (config.hermes lines 71-74)
hl.bind(mod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + SHIFT + J", hl.dsp.window.move({ direction = "down" }))
hl.bind(mod .. " + SHIFT + K", hl.dsp.window.move({ direction = "up" }))

-- Move whole workspace to an adjacent output (config.hermes lines 78-79).
-- Preserved verbatim including the h=right/l=left inversion from the i3
-- original -- not a typo to "fix", just how it was bound there.
hl.bind(mod .. " + CTRL + SHIFT + H", hl.dsp.workspace.move({ monitor = "r" }))
hl.bind(mod .. " + CTRL + SHIFT + L", hl.dsp.workspace.move({ monitor = "l" }))

-- config.hermes line 82 `focus parent` -- intentionally dropped. Hyprland's
-- dwindle/master layouts have no i3-style container tree with parent nodes
-- to focus; there is nothing to port this to.

-- Workspace switch / move-to (config.hermes lines 100-122)
for i = 1, 10 do
  local key = i % 10 -- 10 maps to key 0, same as i3's $ws10 -> key "0"
  hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = ws[i] }))
  hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = ws[i] }))
end

------------------------------------------------------------
---- SUBMAPS (i3 modes) ----
------------------------------------------------------------

-- i3 `mode "resize"` (config.hermes lines 139-155). NOTE: the i3 original
-- has a bug here -- two `bindsym j` lines (146 "resize grow up", 147 "resize
-- grow down"), so i3 silently only ever ran the second ("grow down"), and
-- "grow up" had no working key at all. Also, Hyprland's window.resize
-- dispatcher resizes by a relative width/height delta (not a specific
-- edge), so the 8 edge-specific i3 binds (4 grow + 4 shrink) don't have a
-- literal 1:1 target. Rather than port the bug forward or invent 8 fake
-- edge-specific binds Hyprland can't actually express, this collapses to 4
-- binds -- h/l shrink/grow width, j/k shrink/grow height -- which covers the
-- same shrink-or-grow-in-either-axis functionality the original was going
-- for. Resize step is 20px (tuned for dwindle's typical window sizes, not a
-- literal port of i3's "5 px or 5 ppt").
--
-- CORRECTED via live testing: `window.resize({x=, y=})` without
-- `relative = true` treats x/y as an ABSOLUTE target size, not a delta --
-- and rejects 0 in either axis outright (`Invalid size`, confirmed live,
-- since a 0-width/height window is nonsensical). `relative = true` is
-- required to get the delta-resize behavior these binds actually want.
hl.define_submap("resize", function()
  hl.bind("H", hl.dsp.window.resize({ x = -20, y = 0, relative = true }))
  hl.bind("L", hl.dsp.window.resize({ x = 20, y = 0, relative = true }))
  hl.bind("K", hl.dsp.window.resize({ x = 0, y = -20, relative = true }))
  hl.bind("J", hl.dsp.window.resize({ x = 0, y = 20, relative = true }))

  hl.bind("Return", hl.dsp.submap("reset"))
  hl.bind("Escape", hl.dsp.submap("reset"))
  hl.bind(mod .. " + R", hl.dsp.submap("reset"))
end)
hl.bind(mod .. " + R", hl.dsp.submap("resize"))

-- i3 `mode "nav"` (config.hermes lines 159-167) -- entered/exited by the
-- kanata nav-indicator script via (currently) `i3-msg mode nav|default`,
-- ported in Phase 5 to `hyprctl dispatch "hl.dsp.submap('nav')"` /
-- `"hl.dsp.submap('reset')"`. Submap name kept identical ("nav") so Phase 5
-- doesn't need to touch this file. Same placeholder-bind requirement as i3
-- carries over defensively (unconfirmed whether Hyprland also refuses to
-- enter a submap with zero binds, but costs nothing to keep the escape
-- hatch).
hl.define_submap("nav", function()
  hl.bind(mod .. " + SHIFT + N", hl.dsp.submap("reset"))
end)
