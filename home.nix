{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

{
  imports = [
    inputs.walker.homeManagerModules.default
    inputs.helium-flake.homeModules.default
    ./waybar
    ./swaync
  ];

  home.username = "emlyn";
  home.homeDirectory = "/home/emlyn";
  home.stateVersion = "26.11";
  home.enableNixpkgsReleaseCheck = false; # todo: bad timing - released v soon before install [last ignored: 29-11-2026]

  home.packages = with pkgs; [
    zed-editor
    tailscale
    claude-code
    nixd
    nix-ld
    bitwarden-desktop
    prismlauncher
    signal-desktop
    t3code
    
    android-tools
    rlwrap
    swaybg
    python3
    whois
    chafa
    direnv

    ibm-plex
    geist-font
  ];

  fonts.fontconfig.enable = true;

  programs.home-manager.enable = true;

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      cc = "clear && printf '\\e[3J'"; # also wipe scrollback
      rebuild = "sudo nixos-rebuild switch --flake /home/emlyn/.config/nixos";
      ls = "ls -lah";
      whois = "whois -H";
      showimg = "chafa";
      wifi = "nmcli con up id iPhone";
      develop = "nix develop -c $SHELL";
    };

    initContent = ''
      tabs -4

      # -- keys --
      bindkey '^[[1;5D' backward-word      # ctrl+left
      bindkey '^[[1;5C' forward-word       # ctrl+right
      bindkey '^[[1;3D' beginning-of-line  # alt+left
      bindkey '^[[1;3C' end-of-line        # alt+right

      # -- prompt --
      setopt prompt_subst

      function gen_prompt_whoami() {
        local PC_WHOAMI=001
        [[ $(id -u) -eq 0 ]] && PC_WHOAMI=124
        PROMPT_WHOAMI="%K{$PC_WHOAMI}%F{255} %B^-^ %n%b %B|%b %M %k%f%F{$PC_WHOAMI}🭬%f"
      }

      function gen_prompt_branch() {
        local PC_BRANCH=005
        if ! command git rev-parse --is-inside-work-tree &>/dev/null; then
          PROMPT_BRANCH=""
          return
        fi
        PROMPT_BRANCH="%F{$PC_BRANCH}🭨%f%K{$PC_BRANCH}%F{255}%B $(command git branch --show-current) %b%f%k%F{$PC_BRANCH}🭬%f"
      }

      function gen_prompt_workdir() {
        local PC_WORKDIR=003
        PROMPT_WORKDIR="%F{$PC_WORKDIR}🭨%f%K{$PC_WORKDIR}%F{255}%B %~/ %b%f%k%F{$PC_WORKDIR}🭬%f"
      }

      function gen_rprompt_nixdev() {
        local PC_NIXDEV=204
        local PC_NIXDEV_FG=235
        RPROMPT_NIXDEV=""
        if [[ -n "$IN_NIX_SHELL" ]]; then
          RPROMPT_NIXDEV="%K{$PC_NIXDEV}%F{$PC_NIXDEV_FG} nix-dev %f%k"
        fi

      }

      function winterPrecmd() {
        gen_prompt_whoami
        gen_prompt_branch
        gen_prompt_workdir
        gen_rprompt_nixdev
        print ""
      }
      precmd_functions=(''${precmd_functions:#winterPrecmd})
      precmd_functions+=(winterPrecmd)

      PC_EXEC=006
      PROMPT='$PROMPT_WHOAMI$PROMPT_BRANCH$PROMPT_WORKDIR%F{$PC_EXEC}🭨🭬%f'

      PC_ERRNO=204
      PC_ERRNO_FG=235
      RPROMPT='%(?..%F{$PC_ERRNO}🭮%f%K{$PC_ERRNO}%F{$PC_ERRNO_FG} %? %f%k) $RPROMPT_NIXDEV'


      # -- no-arg wrappers --
      function git() { if [[ -n $1 ]]; then command git "$@"; else command git status; fi }
      function adb() { if [[ -n $1 ]]; then command adb "$@"; else command adb devices; fi }
      function ts()  { if [[ -n $1 ]]; then tailscale "$@"; else tailscale status; fi }

      # -- utils --
      function listen() {
        if [[ -z $1 ]]; then
          echo -e "\x1b[38;5;139m\x1b[1musage:\x1b[0m listen [port]"
          return 1
        fi
        rlwrap nc -lvp $1
      }

      function sunset() {
        if [[ -z $1 ]]; then
          echo -e "\x1b[38;5;139m\x1b[1musage:\x1b[0m sunset [temp_k]"
          return 1
        fi
        # wl-gammarelay-rs owns the gamma ramp now (see swaync/), so wlsunset can't run alongside it
        busctl --user set-property rs.wl-gammarelay / rs.wl.gammarelay Temperature q $1
      }

      function markdown() {
        if [[ -z $1 ]]; then
          echo -e "\x1b[38;5;139m\x1b[1musage:\x1b[0m markdown [file]"
          return 1
        fi
        if [[ ! -f $1 ]]; then
          echo -e "\x1b[38;5;139m\x1b[1merror\x1b[0m: \x1b[1m\x1b[38;5;139m$1\x1b[0m is not a file"
          return 2
        fi
        echo -e "serving \x1b[1m\x1b[38;5;139m$1\x1b[0m on \x1b[1m\x1b[38;5;139m:10000\x1b[0m"
        echo -e "  view at \x1b[1m\x1b[38;5;139mhttp://localhost:10000\x1b[0m"
        gh markdown-preview -p 10000 $1 &>/dev/null
      }

      function serve() {
        if [[ -z $1 ]]; then
          echo -e "\x1b[38;5;139m\x1b[1musage:\x1b[0m serve [file|folder ...]"
          return 1
        fi
        local serve_dir="$HOME/tmp/serve"
        mkdir -p "$serve_dir"
        find "$serve_dir" -maxdepth 1 -type l -delete
        for item in "$@"; do
          if [[ ! -e $item ]]; then
            echo -e "\x1b[38;5;139m\x1b[1merror\x1b[0m: \x1b[1m\x1b[38;5;139m$item\x1b[0m does not exist"
            return 2
          fi
          ln -sf "$(realpath "$item")" "$serve_dir/$(basename "$item")"
        done
        echo -e "serving on \x1b[1m\x1b[38;5;139m:10000\x1b[0m"
        echo -e "  view at \x1b[1m\x1b[38;5;139mhttp://localhost:10000\x1b[0m"
        (cd "$serve_dir" && python3 -m http.server 10000)
      }
    '';
  };

  home.sessionVariables = {
    EDITOR = "nano";
    SSH_AUTH_SOCK = "$HOME/.bitwarden-ssh-agent.sock";
  };

  programs.gh = {
    enable = true;
    extensions = [ pkgs.gh-markdown-preview ];
  };

  # mango (wm) config + wallpaper
  xdg.configFile."mango/config.conf".source = ./mango/config.conf;
  xdg.configFile."mango/bg.png".source = ./mango/bg.png;
  
  # walker binary caches
  nix.settings = {
    extra-substituters = [
      "https://walker.cachix.org"
      "https://walker-git.cachix.org"
    ];
    extra-trusted-public-keys = [
      "walker.cachix.org-1:fG8q+uAaMqhsMxWjwvk0IMb4mFPFLqHjuvfwQxE4oJM="
      "walker-git.cachix.org-1:vmC0ocfPWh0S/vRAQGtChuiZBTAe4wiKDeyyXM0/7pM="
    ];
  };
  programs.walker = {
    enable = true;
    runAsService = true;

    config = {
      theme = "bloom";
      providers.default = [
        "desktopapplications"
        "calc"
      ];
    };
    themes.bloom =
      let
        dir = ./walker/themes/bloom;
        xmlFiles = lib.filterAttrs (name: _: lib.hasSuffix ".xml" name) (builtins.readDir dir);
      in
      {
        style = builtins.readFile (dir + "/style.css");
        # every <name>.xml in the theme dir becomes layouts.<name>
        layouts = lib.mapAttrs' (
          name: _: lib.nameValuePair (lib.removeSuffix ".xml" name) (builtins.readFile (dir + "/${name}"))
        ) xmlFiles;
      };
  };
  
  programs.ghostty = {
    enable = true;
    settings = {
      theme = "Rose Pine Dawn";
      font-family = "IBM Plex Mono";
      background-opacity = 0.7;
      window-padding-x = 20;
      window-padding-y = 20;
      window-inherit-working-directory = true;

      keybind = [
        "performable:ctrl+c=copy_to_clipboard"
        "ctrl+v=paste_from_clipboard"

        "alt+1=goto_tab:1"
        "alt+2=goto_tab:2"
        "alt+3=goto_tab:3"
        "alt+4=goto_tab:4"
        "alt+5=goto_tab:5"
        "alt+6=goto_tab:6"
        "alt+7=goto_tab:7"
        "alt+8=goto_tab:8"
        "alt+9=goto_tab:9"

        "ctrl+shift+t=new_tab"
	"ctrl+enter=unbind"
      ];
    };
  };

  programs.helium = {
    enable = true;
    policies = {
      "DownloadDirectory" = "\${user_home}/downloads";
      "PromptForDownloadLocation" = false;
    };
    flags = [
      "--ozone-platform-hint=auto"
    ];
  };

  xdg.desktopEntries.helium = {
    name = "Helium";
    comment = "Helium browser";
    exec = "/etc/profiles/per-user/emlyn/bin/helium";
    icon = "helium";
    type = "Application";
    categories = [ "WebBrowser" ];
    terminal = false;
  };
}
