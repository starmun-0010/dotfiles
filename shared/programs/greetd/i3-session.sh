#!/bin/sh
# Split out of i3.desktop's Exec= line because /usr/bin/startx builds its
# xinit call from an unquoted `$clientargs` string variable -- any
# multi-word argument (like a `sh -c "cmd1; cmd2"`) gets re-word-split on
# every space right before xinit runs it, no matter how it was quoted at
# the .desktop level, silently truncating `sh -c`'s script to its first
# word. A single-token script path here has nothing left to word-split.
XDG_SESSION_TYPE=i3 /usr/bin/dbus-run-session /home/hermes/.nix-profile/bin/i3
systemctl --user unset-environment DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS
