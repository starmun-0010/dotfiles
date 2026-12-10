#!/bin/bash
if [ "$2" == "kernel" ];
then
	sudo add-apt-repository ppa:cappelikan/ppa
	sudo apt update
	sudo apt install -y pkexec
	sudo apt install -y mainline
	sudo mainline install-latest
fi
if [ "$2" == "upgrade" ];
then
	nix-channel --add 'https://nixos.org/channels/nixos-24.11' nixpkgs
	nix-channel --update
	nix flake update
fi
git config --global user.email "abdemuqsit@hotmail.com"
git config --global user.name "starmun-0010"

# Create xdg config folder
if ! [ -d "$HOME/.config" ]; then
	mkdir "$HOME/.config"
fi

#mask systemd network waiting service
if ! [ -L "/etc/systemd/system/systemd-networkd-wait-online.service" ] || ! [ -e "/etc/systemd/system/systemd-networkd-wait-online.service" ];
then
	echo "masking network waiting service"
	sudo systemctl mask systemd-networkd-wait-online.service
fi

#audio
if ! command -v pipewire &> /dev/null
then
	sudo apt -y install pipewire pipewire-pulse pipewire-alsa wireplumber libspa-0.2-bluetooth
fi

if ! command -v alsa &> /dev/null
then
	sudo apt -y install alsa
fi

#install bluetooth
if ! command -v bluetoothd &> /dev/null
then
	sudo apt -y install bluez
fi


#install xorg
if ! command -v startx &> /dev/null
then
	echo "startx not found, installing xorg"
	sudo apt -y install xorg
fi

#install nix
if ! command -v nix &> /dev/null
then
	echo "nix not found, installing nix"
	curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install --no-confirm
	if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
		. '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
	fi

	nix-channel --add https://nixos.org/channels/nixos-23.11 nixpkgs
	nix-channel --update
fi

if ! [ -f "$HOME/.config/nix/nix.conf" ]; then
	if ! [ -d "$HOME/.config/nix" ]; then
		mkdir ~/.config/nix
	fi
	cp ./../shared/programs/nix/nix.conf ~/.config/nix/nix.conf
fi

if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
	. '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
fi

# End Nix


if [ "$1" == "init" ];
then
	nix run nixpkgs#home-manager -- switch --flake . --impure
	sudo ln -sf /usr/share/zoneinfo/Asia/Karachi  /etc/localtime
fi

#kanata
if ! [ -f "/etc/udev/rules.d/kanata.rules" ]; 
then
	getent group uinput || sudo groupadd uinput
	getent group input  || sudo groupadd input

	sudo usermod -aG input $USER
	sudo usermod -aG uinput $USER

	echo 'KERNEL=="uinput", MODE="0660", GROUP="uinput", OPTIONS+="static_node=uinput"' | sudo tee /etc/udev/rules.d/kanata.rules
        sudo modprobe uinput
fi

#gpu render access (avoids DRI3 fallback to llvmpipe, which crashes citrix wfica)
if ! groups $USER | grep -qw render;
then
	sudo usermod -aG render,video $USER
fi

if ! [ -f "/etc/udev/rules.d/backlight.rules" ];
then
	echo 'ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="intel_backlight", RUN+="/usr/bin/chgrp video /sys/class/backlight/intel_backlight/brightness"
ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="intel_backlight", RUN+="/usr/bin/chmod 777 /sys/class/backlight/intel_backlight/brightness"
' | sudo tee /etc/udev/rules.d/backlight.rules
fi

# autorandr hotplug: on DRM change events, ask the user systemd instance to
# run autorandr.service. Content lives in the repo, so symlink it in the
# same way as xorg.conf/awsvpnclient.service below, rather than inlining it
# with `tee` like the rules above.
if ! [ -L "/etc/udev/rules.d/40-monitor-hotplug.rules" ] || ! [ -e "/etc/udev/rules.d/40-monitor-hotplug.rules" ];
then
	sudo ln -sfn "$PWD/../shared/programs/autorandr/40-monitor-hotplug.rules" "/etc/udev/rules.d/40-monitor-hotplug.rules"
fi
if ! command -v cargo &> /dev/null 
then
	curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y 
       	. "$HOME/.cargo/env"
fi

#install build essentials 
if ! command -v gcc &> /dev/null 
then
	sudo apt -y install build-essential 
fi

#install greetd
if ! command -v greetd &> /dev/null 
then
	sudo apt -y install greetd
fi

if ! [ -d "/etc/greetd" ]; then
	sudo mkdir /etc/greetd
fi

if ! [ -f "/usr/local/bin/tuigreet/tuigreet" ]; then
	git clone https://github.com/apognu/tuigreet /tmp/tuigreet 
	pushd /tmp/tuigreet
	cargo build --release

	if ! [ -d "/usr/local/bin/tuigreet" ]; then
        	sudo mkdir /usr/local/bin/tuigreet
		sudo mkdir /var/cache/tuigreet
		sudo chmod 777 /var/cache/tuigreet
	fi
	sudo mv target/release/tuigreet /usr/local/bin/tuigreet
	popd
fi

if ! [ -L "/etc/greetd/config.toml" ] || ! [ -e "/etc/greetd/config.toml" ];
then
        sudo ln -sf "$PWD/../shared/programs/greetd/config.toml" "/etc/greetd/config.toml"
fi

# Phase 6: tuigreet session picker. Neither directory exists on this
# machine by default -- created here (root-owned) so the .desktop entries
# below can be discovered by tuigreet's -x/-s flags.
if ! [ -d "/usr/share/xsessions" ]; then
	sudo mkdir -p /usr/share/xsessions
fi

if ! [ -L "/usr/share/xsessions/i3.desktop" ] || ! [ -e "/usr/share/xsessions/i3.desktop" ];
then
	sudo ln -sf "$PWD/../shared/programs/greetd/i3.desktop" "/usr/share/xsessions/i3.desktop"
fi

if ! [ -d "/usr/share/wayland-sessions" ]; then
	sudo mkdir -p /usr/share/wayland-sessions
fi

if ! [ -L "/usr/share/wayland-sessions/hyprland.desktop" ] || ! [ -e "/usr/share/wayland-sessions/hyprland.desktop" ];
then
	sudo ln -sf "$PWD/../shared/programs/greetd/hyprland.desktop" "/usr/share/wayland-sessions/hyprland.desktop"
fi

if ! [ -L "$HOMR/.profile" ] || ! [ -e "$HOME/.profile" ]; 
then
	ln -sf "$PWD/../shared/programs/bash/.profile" "$HOME/.profile"
fi

if ! [ -L "$HOME/.config/nvim" ] || ! [ -e "$HOME/.config/nvim" ]; 
then
	ln -sfn "$PWD/../shared/programs/nvim" "$HOME/.config/nvim"
fi

if ! [ -L "$HOME/.config/kanata" ] || ! [ -e "$HOME/.config/kanata" ]; 
then
	ln -sfn "$PWD/../shared/programs/kanata" "$HOME/.config/kanata"
fi

if ! [ -L "$HOME/.config/zellij" ] || ! [ -e "$HOME/.config/zellij" ]; 
then
	ln -sfn "$PWD/../shared/programs/zellij" "$HOME/.config/zellij"
fi

if ! [ -L "$HOME/.config/nushell" ] || ! [ -e "$HOME/.config/nushell" ]; 
then
	ln -sfn "$PWD/../shared/programs/nushell" "$HOME/.config/nushell"
fi

if ! [ -L "$HOME/.config/wezterm" ] || ! [ -e "$HOME/.config/wezterm" ];
then
	ln -sfn "$PWD/../shared/programs/wezterm" "$HOME/.config/wezterm"
fi

# useX11LegacyScreenshot=true makes flameshot bypass xdg-desktop-portal's
# Screenshot interface (no backend on this machine implements it outside
# Hyprland's xdg-desktop-portal-hyprland) and grab X11 directly instead --
# ignored on Wayland per the setting's own tooltip text, so safe to share
# with the Hyprland session unchanged.
if ! [ -d "$HOME/.config/flameshot" ]; then
	mkdir "$HOME/.config/flameshot"
fi

if ! [ -L "$HOME/.config/flameshot/flameshot.ini" ] || ! [ -e "$HOME/.config/flameshot/flameshot.ini" ];
then
	ln -sfn "$PWD/../shared/programs/flameshot/flameshot.ini" "$HOME/.config/flameshot/flameshot.ini"
fi

#if ! [ -L "$HOME/.config/picom" ] || ! [ -e "$HOME/.config/picom" ];
#then
#	ln -sfn "$PWD/../shared/programs/picom" "$HOME/.config/picom"
#fi

if ! [ -L "$HOME/.bash_profile" ] || ! [ -e "$HOME/.bash_profile" ];
then
	ln -sf "$PWD/../shared/programs/bash/.bash_profile" "$HOME/.bash_profile"
fi

if ! [ -L "/etc/X11/xorg.conf.d/20-intel.conf" ] || ! [ -e "/etc/X11/xorg.conf.d/20-intel.conf" ];
then
	sudo ln -sfn "$PWD/../shared/programs/X11/xorg.conf" "/etc/X11/xorg.conf.d/20-intel.conf"
fi

if ! [ -L "/etc/systemd/system/awsvpnclient.service" ] || ! [ -e "/etc/systemd/system/awsvpnclient.service" ];
then
	sudo ln -sfn "$PWD/../shared/programs/awsvpn/awsvpnclient.service" "/etc/systemd/system/awsvpnclient.service"
fi

