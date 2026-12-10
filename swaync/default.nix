# swaync (notifications + control centre), ported from the old arch install.
#   config.json  - swaync settings; @name@ placeholders are swapped for store paths below
#   style.css    - bloom theme; imports a warmth-state.css that warmth rewrites at runtime
#   scripts/
#     warmth.sh   - screen warmth slider/toggle, via wl-gammarelay-rs
#     battery.sh  - low-battery toasts (battery-notify.service)
#     osd.sh      - volume/brightness keys + progress toast (bound in mango/config.conf)
{
  config,
  pkgs,
  lib,
  ...
}:

let
  swaync = config.services.swaync.package;

  script =
    name: file: deps:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = deps;
      # plain sh scripts, not written for errexit/nounset
      bashOptions = [ ];
      text = builtins.replaceStrings [ "@sounds@" ] [ "${pkgs.sound-theme-freedesktop}/share/sounds/freedesktop/stereo" ] (
        builtins.readFile ./scripts/${file}
      );
    };

  warmth = script "warmth" "warmth.sh" [
    pkgs.systemd # busctl
    pkgs.gawk
    swaync
  ];
  battery-notify = script "battery-notify" "battery.sh" [
    pkgs.libnotify
    pkgs.gawk
    pkgs.gnused
    pkgs.pipewire # pw-play
  ];
  osd = script "osd" "osd.sh" [
    pkgs.libnotify
    pkgs.pamixer
    pkgs.brightnessctl
  ];

  substitute = import ../lib/substitute.nix {
    brightnessctl = lib.getExe pkgs.brightnessctl;
    warmth = lib.getExe warmth;
  };

  session = {
    After = [ "graphical-session.target" ];
    PartOf = [ "graphical-session.target" ];
  };
in
{
  home.packages = [
    osd # mango binds call it by name
    warmth # handy from a shell too: `warmth set 40`
    pkgs.playerctl
  ];

  services.swaync = {
    enable = true;
    settings = substitute (builtins.fromJSON (builtins.readFile ./config.json));
    style = ./style.css;
  };

  # style.css @imports this; it has to exist before swaync first loads
  home.activation.swayncWarmthState = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    f="${config.xdg.configHome}/swaync/warmth-state.css"
    [ -e "$f" ] || { run mkdir -p "$(dirname "$f")"; run sh -c "echo '/* unlit */' > '$f'"; }
  '';

  systemd.user.services.wl-gammarelay = {
    Unit = session // {
      Description = "wl-gammarelay-rs (D-Bus colour temperature, drives the swaync warmth slider)";
    };
    Service = {
      Type = "dbus";
      BusName = "rs.wl-gammarelay";
      ExecStart = "${lib.getExe pkgs.wl-gammarelay-rs} run";
      Restart = "on-failure";
      RestartSec = 1;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.battery-notify = {
    Unit = session // {
      Description = "Low-battery toasts for swaync (15% / 5% / 0.5% \"run.\")";
      After = session.After ++ [ "swaync.service" ];
    };
    Service = {
      ExecStart = lib.getExe battery-notify;
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
