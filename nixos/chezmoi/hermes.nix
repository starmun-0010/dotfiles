{ config, pkgs, ... }: {

  imports =
    [ 
      ./common.nix
    ];

  home.username = "hermes";
  home.homeDirectory = "/home/hermes";
  home.packages = with pkgs; [
        #    (with pkgs.dotnetCorePackages; combinePackages [
        # sdk_8_0
        # ])
    acpi
    lazygit
    testdisk
    ddrescue
    udiskie
    slack
    bitwarden-desktop
    bitwarden-cli
    acpilight
    dunst
    # Hyprland's brightness-key replacement for xbacklight (Phase 5):
    # writes directly to /sys backlight, no X11/xbacklight dependency.
    brightnessctl
    arandr
    glibcLocales
    nixgl.auto.nixGLDefault
    # nixpkgs lags upstream Postman; pin newer src here. Drop this override
    # once nixpkgs' postman.version >= the version below.
    (postman.overrideAttrs (old: rec {
      version = "12.39.1";
      # 12.39 bundles resources/data/postman-cli (a node app). nixpkgs'
      # postFixup patchelfs every file matching postman / *.node / *.so*, which
      # now hits its bin/postman shell script and zod's *.source.ts -> build
      # dies with "patchelf: not an ELF executable". Skip that subtree.
      postFixup = builtins.replaceStrings
        [ "find $out/share/postman -type f" ]
        [ "find $out/share/postman -type f -not -path '*/postman-cli/*'" ]
        old.postFixup;
      src = fetchurl {
        name = "postman-${version}.tar.gz";
        url = "https://dl.pstmn.io/download/version/${version}/linux64";
        hash = "sha256-pvtkzVgeJqX6kfbUcJLoxWrVstUB0Hj+YuV6zNPhB2U=";
      };
    }))
    chromium
    i3
    hyprland
    # hyprlock deliberately NOT here (Phase 4 amendment, see
    # HYPRLAND_PHASES.md Phase 4 Handoff): nixpkgs' hyprlock links Nix's
    # own linux-pam, which cannot do local password auth at all on a
    # non-NixOS host (no working unix_chkpwd path, no @include support --
    # a documented nixpkgs-on-non-NixOS limitation, not fixable via config).
    # Installed instead from ppa:cppiber/hyprland (0.9.6-1ppa1 for noble,
    # matching this repo's nix version exactly), which links the system's
    # real libpam and Just Works with the existing /etc/pam.d/hyprlock.
    # hypridle/hyprpaper stay on nix -- neither does its own PAM auth.
    hypridle
    hyprpaper
    waybar
    # Phase 2 discovery: rofi ($mod+D), flameshot ($mod+Shift+S, both
    # Phase 1 binds) and lxpolkit (this phase's polkit agent) are all
    # XWayland apps, but nixpkgs' `hyprland` derivation does not pull in
    # `xwayland` as a runtime dependency on its own -- confirmed via
    # `nix-store -q --references` on the installed hyprland closure
    # returning zero built xwayland package (only unbuilt .drv files
    # existed anywhere in the store). Without it, no XWayland client can
    # ever connect; the resulting failure is silent (no Hyprland log line,
    # no configerrors, no crash report -- the client just exits, same
    # class of "trust hyprctl state, not app output" trap Phase 0/1 hit).
    xwayland
  ];
  home.sessionVariables = {
    LOCALES_ARCHIVE = "${pkgs.glibcLocales}/lib/locale/locale-archive";
    LANG = "en_US.UTF-8";
  };

  # Flagged as a known gap back in Phase 0 of the Hyprland migration
  # (xdg-desktop-portal-hyprland not installed yet) -- turned out to be
  # load-bearing sooner than expected: without a portal backend
  # registered, any GTK app's (e.g. waybar's) first dbus call that touches
  # org.freedesktop.portal.Desktop blocks for ~25s waiting on a service
  # that was never going to appear, then times out. `xdg.portal.enable`
  # is home-manager's standalone (non-NixOS) equivalent of the system
  # module -- installs the `xdg-desktop-portal` frontend plus the
  # Hyprland-native backend and wires up the systemd user service.
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-hyprland ];
    config.common.default = "*";
  };

  # Auto-switch monitor layout on hotplug instead of re-running xrandr by
  # hand. Fingerprints are the raw EDID hex read from
  # /sys/class/drm/card*-<output>/edid on this machine; the actual
  # hotplug -> udev -> autorandr wiring lives in the system-level
  # services.autorandr.enable in nixos/configuration.nix.
  programs.autorandr = {
    enable = true;
    profiles = {
      docked = {
        fingerprint = {
          "eDP-1" = "00ffffffffffff0009e5310a000000000f1f0104a5221678073755965d58922920505400000001010101010101010101010101010101333f80dc70b03c403020360059d71000001a000000fd00283c4c4c10010a202020202020000000fe00424f452043510a202020202020000000fe004e5631363057554d2d4e34330a015902030000681a00000101283c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000015fe";
          "HDMI-1" = "00ffffffffffff0030aeb363000000001221010380351e782ea3d5ab524f9d240f5054adcf00714f8180818a9500a9c0a9cfb300d1c0565e00a0a0a02950302035000f282100001a000000fc00503234682d33300a2020202020000000fd00324c1c701e000a202020202020000000ff00563930425a3241450a20202020014402032bf1480102030413901f1223090f0783010000e200ca67030c0010001844e305c000e60605015252498c0ad08a20e02d10103e96000f2821000018011d007251d01e206e2855000f282100001e023a801871382d40582c45000f282100001ecc7400a0a0a01e50302035000f282100001a0000000000000000000000005f";
        };
        config = {
          "eDP-1" = {
            enable = true;
            primary = true;
            position = "2560x0";
            mode = "1920x1200";
          };
          "HDMI-1" = {
            enable = true;
            position = "0x0";
            mode = "2560x1440";
          };
        };
      };
      mobile = {
        fingerprint = {
          "eDP-1" = "00ffffffffffff0009e5310a000000000f1f0104a5221678073755965d58922920505400000001010101010101010101010101010101333f80dc70b03c403020360059d71000001a000000fd00283c4c4c10010a202020202020000000fe00424f452043510a202020202020000000fe004e5631363057554d2d4e34330a015902030000681a00000101283c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000015fe";
        };
        config = {
          "eDP-1" = {
            enable = true;
            primary = true;
            position = "0x0";
            mode = "1920x1200";
          };
        };
      };
    };
  };
  services.autorandr.enable = true;


  # i3 config is symlinked directly via home.sh (like i3blocks, kanata,
  # etc.) instead of being rendered here, so editing
  # shared/programs/i3/config.hermes takes effect on the next i3 reload
  # without needing a home-manager switch.

 home.file.xinitrc = {
   enable = true;
   # Paths reach repo-top `shared/programs/` (promoted out of nixos/
   # 2026-12-10); `../../` is legal from a subdirectory flake because
   # `--flake .` copies the whole git repo as the flake source tree
   # (NixOS/nix#4414, intended behavior).
   source = config.lib.file.mkOutOfStoreSymlink ../../shared/programs/xinit/.xinitrc;
   target = "${config.home.homeDirectory}/.xinitrc";
   force = true;
 };

 home.file.dunstrc = {
   enable = true;
   source = config.lib.file.mkOutOfStoreSymlink ../../shared/programs/dunst/dunstrc;
   target = "${config.home.homeDirectory}/.config/dunst/dunstrc";
   force = true;
 };
}
