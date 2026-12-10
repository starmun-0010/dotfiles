{ config, pkgs, ... }: {
 nixpkgs = {
    config = {
      allowUnfree = true;
      allowUnfreePredicate = (_:true);
    };
  }; 
  imports =
    [ 
      ./common.nix
    ];

  home.username = "muqsit";
  home.homeDirectory = "/home/muqsit";
  home.packages = with pkgs; [
   (with pkgs.dotnetCorePackages; combinePackages [
      sdk_6_0
      sdk_7_0
      sdk_8_0
      sdk_9_0
    ])
   popcorntime
    qbittorrent
    qbittorrent
    vlc
    vesktop
    lua-language-server    
    steam
  ];
  
  # i3 config lives in repo-top `shared/programs/` (promoted out of nixos/
  # 2026-12-10); `../../` reaches it from this flake's subdirectory --
  # legal because `--flake .` from a git repo copies the WHOLE repo as
  # the flake source tree (NixOS/nix#4414, intended behavior).
  home.file.i3 = {
    enable = true;
    text = (builtins.readFile ../../shared/programs/i3/config) + ''
      exec --no-startup-id picom -b 
      bindsym $mod+t exec wezterm
    '';
    force = true;
    target = "${config.home.homeDirectory}/.config/i3/config";
  };
  
}
