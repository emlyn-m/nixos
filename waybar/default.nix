# waybar, ported from the old arch install.
#   config.json  - bar layout + modules; @name@ placeholders are swapped for store paths below
#   style.css    - colours + styling
#   scripts/     - click/scroll helpers, each wrapped with its own runtime deps
{
  config,
  pkgs,
  lib,
  ...
}:

let
  script =
    name: deps:
    lib.getExe (
      pkgs.writeShellApplication {
        inherit name;
        runtimeInputs = deps ++ [ pkgs.libnotify ];
        # the upstream scripts weren't written for errexit/pipefail (read -t timeouts, empty greps)
        bashOptions = [ ];
        text = builtins.readFile ./scripts/${name}.sh;
      }
    );

  fzfDeps = with pkgs; [
    fzf
    ncurses # tput
  ];

  substitute = import ../lib/substitute.nix {
    term = "${lib.getExe config.programs.ghostty.package} -e";
    notify-send = lib.getExe' pkgs.libnotify "notify-send";
    nmcli = lib.getExe' pkgs.networkmanager "nmcli";
    bluetoothctl = lib.getExe' pkgs.bluez "bluetoothctl";
    swaync-client = lib.getExe' config.services.swaync.package "swaync-client";

    backlight = script "backlight" [ pkgs.brightnessctl pkgs.gawk ];
    volume = script "volume" [ pkgs.pulseaudio pkgs.gawk ];
    battery-full = script "battery-full" [ ];
    network = script "network" (fzfDeps ++ [ pkgs.networkmanager pkgs.gawk ]);
    bluetooth = script "bluetooth" (fzfDeps ++ [ pkgs.bluez pkgs.gawk ]);
    power-menu = script "power-menu" fzfDeps;
  };
in
{
  home.packages = [ pkgs.nerd-fonts._0xproto ];

  programs.waybar = {
    enable = true;
    systemd.enable = true; # starts with graphical-session.target, restarts on crash
    settings.mainBar = substitute (builtins.fromJSON (builtins.readFile ./config.json));
    style = builtins.readFile ./style.css;
  };
}
