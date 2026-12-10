#!/usr/bin/env python3
"""hold-to-peek.py -- show waybar while a Meta (Win) key is held, restore
the manual visibility state on release. Phase 9 of arch/MACHINE_PLAN.md.

WHAT IT DOES
    Press edge of KEY_LEFTMETA (125) / KEY_RIGHTMETA (126), on ANY keyboard
    device  -> SIGUSR1 to waybar ("show"), so the bar is visible for as long
    as the key is held (the "peek").
    Release edge, once NO device holds any Meta key anymore -> restore the
    manual state: $XDG_RUNTIME_DIR/sway-bar-hidden present -> SIGUSR2
    ("hide"), absent -> SIGUSR1 ("show").

WHY A RAW-EVDEV BRIDGE INSTEAD OF SWAY BINDS (verdict evidence, 2026-12-10)
    sway 1.12 HAS `bindcode --release` (sway/commands/bind.c:354 sets
    BINDING_RELEASE; sway(5) documents it), and modifier-only binds PARSE
    (`bindsym Mod4 ...` is accepted -- bind.c has no empty-key validation).
    But neither form can carry this feature:

    1. Modifier-only binds are DEAD at runtime: bind.c puts modifier names
       into binding->modifiers and leaves binding->keys empty, and
       keyboard.c's matcher (get_active_binding, sway/input/keyboard.c:179-195)
       only matches when npressed == keys->length or keys->length == 1 -- a
       pressed modifier is always itself in the pressed-key state, so an
       empty-keys binding can never match.
    2. `bindcode 133` / `bindcode --release 133` (133/134 = the XKB keycodes
       of the Win keys; wlroots hands sway raw evdev codes and sway adds +8,
       keyboard.c:385) work for a BARE press/release, but sway's --release
       mechanism stores one `held_binding` (keyboard.c:456-485) and CLEARS it
       on any intervening key event whose release-lookup doesn't match
       (line 480), executing it only on a RELEASED event (line 475). So any
       chord ($mod+f, $mod+1, ...) clears the held hide-binding while its
       second key is pressed, and the hide never fires when the Win key is
       finally released -- the bar sticks visible after every chord. This
       machine chords constantly, so that's disqualifying. (Same failure
       class hermes hit and documented for Hyprland's bindr/bind pair:
       shared/programs/hyprland/hyprland.lua:698-706 -- "Hyprland silently
       drops a bindr's press/release pairing ... whenever another keybind
       fires while it's held".)
    3. sway's NATIVE modifier-peek (`bar { modifier $mod }` + `mode hide`,
       keyboard.c:672 determine_bar_visibility) only drives sway's OWN bar
       (swaybar) via IPC barconfig_update -- it cannot drive waybar, and the
       waybar-as-swaybar_command route has its own known bug showing the bar
       UNDER fullscreen windows (Alexays/Waybar#3512), which phase 9's
       "atop fullscreen" requirement forbids.

    So the bridge reads the raw input event stream directly -- the same
    architecture hermes uses for this exact feature (hyprland.lua's
    "input.keyboard.key" hook, "Hold-to-peek", hyprland.lua:691-718), which
    this is the sway-machine port of. Raw evdev also sidesteps sway's stale-
    modifier ordering (wlroots documents the .key signal as emitted BEFORE
    the xkb/modifier state update -- wlr_keyboard.h), which is what makes
    bindcode's modifier-mask matching so brittle here.

STATE SEMANTICS (deliberate, mirrors hermes -- hyprland.lua:649-689)
    The peek FOLLOWS the key: press shows the bar even when the user has
    manually pinned it hidden (peek overrides the pin). Release does NOT
    unconditionally hide -- it restores whatever the manual state file says,
    so a mod+m "keep visible" pin survives a peek. This script NEVER writes
    the state file: toggle-bar.sh (mod+m) stays its sole writer, so the two
    can never desync (MACHINE_PLAN.md phase 9: "mod+m must stay authoritative
    or state desyncs"). Flagged for user confirmation in the phase-9 report.

DEVICE HANDLING (this box has FOUR keyboards + kanata's virtual keyboard)
    * Devices are discovered from /proc/bus/input/devices (Handlers line
      containing the "kbd" token -> take its eventN handler). In practice
      kanata GRABS the physical keyboards, so while it is up the live feed
      is its uinput virtual keyboard (event "kanata", event19): kanata.kbd
      captures only tab/esc/caps/lsgt/g/h/j/k/l/; (defsrc) -- the WIN KEYS
      ARE NOT AMONG THEM and with process-unmapped-keys yes pass through
      untouched, so LEFT-WIN PEEK WORKS via the virtual device, exactly
      like hermes (whose hold-to-peek, hyprland.lua, watches the
      post-kanata Super_L stream). Tab-hold feeds it too: tabmeta
      (tap-hold-press 200 200 tab lmet) emits Left Meta past its
      tap-hold threshold. (The defsrc `lsgt` entry is kanata's name for
      the ISO 102ND <> key, NOT the Win key -- parser/src/keys/mod.rs --
      mapped to lsft, dead on the ANSI G512.) The physical-device
      watches are failover: kanata dies -> the bridge hears the raw
      keyboards directly and peek keeps working.
    * Meta presses are tracked PER DEVICE: the same Meta code can arrive from
      both a physical device and kanata's virtual one, and a release from one
      must not hide the bar while the other device still holds a Meta key.
      Only the last release (no device holding any Meta) triggers the restore.
    * Kernel auto-repeat (EV_KEY value 2) is a no-op here: the code is already
      in that device's held set from the value-1 press. (Raw /dev/input sees
      kernel repeats -- unlike sway's libinput path, which drops them:
      libinput's evdev_process_key() returns early on value==2.)
    * Hotplug: devices are rescanned every RESCAN_SECS; a device that vanishes
      (kanata restart, USB unplug) is dropped silently -- a vanished device
      does NOT trigger the restore, since a hotplug is not a key release.
    * No sway socket needed: this script never talks to sway IPC, so there is
      nothing to liveness-check (cf. nav-indicator's find_sway_signature()).

ROBUSTNESS
    * waybar is signalled via `pkill -USR1/-USR2 -x waybar`, the same guard
      toggle-bar.sh uses; if waybar is absent the signal is a no-op and the
      script keeps running (waybar may come up later).
    * The main loop never exits on errors: anything unexpected is logged to
      stderr (sway's stderr, i.e. ly's tty) and the loop continues.
"""

import os
import select
import struct
import subprocess
import sys
import time

# linux/input-event-codes.h: KEY_LEFTMETA / KEY_RIGHTMETA. Raw evdev numbers
# (NOT sway bindcode's +8 XKB numbers -- this script reads /dev/input directly).
META_CODES = frozenset({125, 126})

EV_KEY = 1

# struct input_event: struct timeval (two native longs) + __u16 type +
# __u16 code + __s32 value. "l" is the native long (8 bytes on this box's
# x86_64), matching the kernel's layout exactly; calcsize() below guards it.
EVENT_FMT = "llHHi"
EVENT_SIZE = struct.calcsize(EVENT_FMT)

# /proc/bus/input/devices is cheap to parse; 5s bounds hotplug pickup latency
# (a freshly connected keyboard / kanata restart) and doubles as the select()
# timeout.
RESCAN_SECS = 5

STATE_FILE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"),
                          "sway-bar-hidden")


def find_keyboard_devices():
    """Return {evdev path: device name} for every device advertising EV_KEY
    ("kbd" in its Handlers line). /proc/bus/input/devices blocks look like:

        I: Bus=0011 Vendor=0001 Product=0001 Version=ab41
        N: Name="AT Translated Set 2 keyboard"
        P: Phys=isa0060/serio0/input0
        S: sysfs=/devices/.../input/input19
        U: Input device ID: bus 0x11 ...
        W: Phys ...
        H: Handlers=sysrq kbd event19 rfkill mouse1
        B: ...

    Deliberately does NOT filter by device name or try to detect "which
    keyboards really exist" -- the kbd token is the EV_KEY capability flag,
    and non-keyboard devices that carry it (Sleep Button, Power Button,
    PC Speaker on this box) simply never emit META codes.
    """
    devices = {}
    name = None
    try:
        with open("/proc/bus/input/devices") as f:
            lines = f.read().splitlines()
    except OSError:
        return devices
    for line in lines:
        if line.startswith("N: Name="):
            name = line[len("N: Name="):].strip('"')
        elif line.startswith("H: Handlers="):
            tokens = line[len("H: Handlers="):].split()
            if "kbd" in tokens:
                for tok in tokens:
                    if tok.startswith("event") and tok[5:].isdigit():
                        devices["/dev/input/" + tok] = name or "?"
                        break
    return devices


def send_signal(sig_name):
    """Fire waybar's explicit show/hide hooks (arch/waybar/config.jsonc's
    on-sigusr1/on-sigusr2). pkill -x waybar no-ops (exit 1) when waybar is
    not running -- exactly toggle-bar.sh's guard; failures are ignored on
    purpose, the bridge must not die because waybar is down."""
    subprocess.run(["pkill", sig_name, "-x", "waybar"],
                   capture_output=True)


def show():
    send_signal("-USR1")


def restore():
    """Release-edge action: follow the manual state, don't invent one.
    State file present (toggle-bar.sh's contract) = user wants hidden;
    absent = user wants visible. Read fresh every time so a mod+m pressed
    mid-peek is honored. Never written here (see module docstring)."""
    if os.path.exists(STATE_FILE):
        send_signal("-USR2")
    else:
        send_signal("-USR1")


def main():
    fds = {}        # path -> open fd
    fd_path = {}    # fd -> path
    held = {}       # path -> set of META codes currently held on that device
    last_scan = 0.0

    while True:
        try:
            now = time.monotonic()
            if now - last_scan >= RESCAN_SECS:
                last_scan = now
                found = find_keyboard_devices()
                # Drop devices that vanished (or whose fd died earlier).
                for path in list(fds):
                    if path not in found:
                        fd = fds.pop(path)
                        fd_path.pop(fd, None)
                        held.pop(path, None)
                        try:
                            os.close(fd)
                        except OSError:
                            pass
                # Open newly-appeared ones. Open failures (permissions,
                # half-registered hotplug) are skipped and retried next scan.
                for path in found:
                    if path in fds:
                        continue
                    try:
                        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
                    except OSError:
                        continue
                    fds[path] = fd
                    fd_path[fd] = path
                    held.setdefault(path, set())

            readable, _, _ = select.select(list(fds.values()), [], [],
                                           RESCAN_SECS)
            for fd in readable:
                path = fd_path[fd]
                try:
                    data = os.read(fd, 4096)
                except OSError:
                    # Device vanished mid-read (unplug / kanata restart):
                    # drop it; a hotplug is not a key release, so no signal.
                    fds.pop(path, None)
                    fd_path.pop(fd, None)
                    held.pop(path, None)
                    try:
                        os.close(fd)
                    except OSError:
                        pass
                    continue
                for off in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
                    _, _, ev_type, ev_code, ev_value = struct.unpack_from(
                        EVENT_FMT, data, off)
                    if ev_type != EV_KEY or ev_code not in META_CODES:
                        continue
                    if ev_value == 1:
                        # Press edge. value==2 (kernel auto-repeat) lands
                        # here too on a repeat storm, but the code is already
                        # in the held set, so it's a no-op -- no re-show spam.
                        if ev_code not in held.get(path, ()):
                            held.setdefault(path, set()).add(ev_code)
                            show()
                    elif ev_value == 0:
                        # Release edge: restore only when NO device holds any
                        # Meta anymore (physical + kanata-virtual double-feed
                        # and left/right-Win overlaps all reduce to this).
                        held.get(path, set()).discard(ev_code)
                        if not any(sets for sets in held.values()):
                            restore()
        except Exception as exc:  # noqa: BLE001 -- the loop must never die
            sys.stderr.write("hold-to-peek: %s\n" % exc)
            time.sleep(2)


if __name__ == "__main__":
    main()
