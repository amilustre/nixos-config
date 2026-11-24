{ config, pkgs, ... }:

{
  home.packages = with pkgs; [
    alacritty
    chromium
    discord
    obsidian
    rofi
    telegram-desktop
    thunar
    thunar-volman
    wlogout
    pkgs.hyprlock
    unzip
    wget
    grim
    calibre
    thunderbird
    vlc
    # Cliente Matrix (tuwunel en CT130, matrix.ilustre.es).
    element-desktop
    # Blender con su MCP (Blender Lab): lo usan omp y Pulpi (perfil taller).
    # uv lanza el servidor blender-mcp fijado por el plugin.
    blender
    # Los CPython que descarga uv son binarios genéricos que NixOS no ejecuta
    # (stub-ld): uv usa solo el python3 de nixpkgs.
    (symlinkJoin {
      name = "uv-${uv.version}";
      paths = [ uv ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/uv \
          --suffix PATH : ${python3}/bin \
          --set-default UV_PYTHON_DOWNLOADS never \
          --set-default UV_PYTHON_PREFERENCE only-system
      '';
    })
  ];

  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        no_fade_in = false;
        no_fade_out = false;
        ignore_empty_input = true;
        hide_cursor = true;
        grace = 5;
      };
      background = [{
        path = "~/Pictures/wallpapers/nothing-dots.png";
        blur_passes = 3;
        blur_size = 8;
        brightness = 0.5;
      }];
      input-field = [{
        monitor = "";
        size = "300, 50";
        outline_thickness = 2;
        dots_size = 0.2;
        dots_center = true;
        outer_color = "rgba(d71921ee)";
        inner_color = "rgba(10, 10, 12ee)";
        font_color = "rgba(e4e4e7ee)";
        fade_on_empty = true;
        placeholder_text = "<i>Password...</i>";
        hide_input = false;
        position = "0, -120";
        halign = "center";
        valign = "center";
      }];
      label = [
        {
          monitor = "";
          text = "<b>Locked</b>";
          font_size = 24;
          color = "rgba(e4e4e7ee)";
          position = "0, -60";
          halign = "center";
          valign = "center";
        }
        {
          monitor = "";
          text = "cmd[update:1000] echo \"$(date '+%H:%M')\"";
          font_size = 64;
          color = "rgba(e4e4e7ee)";
          position = "0, 60";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

  programs.wlogout = {
    enable = true;
    layout = [
      {
        label = "lock";
        action = "loginctl lock-session";
        text = " Lock";
        keybind = "l";
      }
      {
        label = "logout";
        action = "hyprctl dispatch exit";
        text = " Logout";
        keybind = "e";
      }
      {
        label = "reboot";
        action = "systemctl reboot";
        text = " Reboot";
        keybind = "r";
      }
      {
        label = "shutdown";
        action = "systemctl poweroff";
        text = " Shutdown";
        keybind = "s";
      }
    ];
    style = ''
      * {
        font-family: "JetBrainsMono Nerd Font", "Noto Sans", sans-serif;
      }
      window {
        background: rgba(10, 10, 12, 0.88);
      }
      button {
        margin: 10px;
        padding: 15px;
        border: 2px solid #33333a;
        background: rgba(10, 10, 12, 0.6);
        color: #e4e4e7;
        font-size: 18px;
      }
      button:hover {
        background: rgba(215, 25, 33, 0.28);
        border-color: #d71921;
      }
    '';
  };

  # Flameshot >= 14 captura vía xdg-desktop-portal (xdph → grim); el adaptador
  # grim propio desapareció y las claves `useGrimAdapter`/`disabledGrimWarning`
  # ahora se rechazan como inválidas: el daemon se bloquea con un diálogo modal
  # y `flameshot gui` nunca llega a abrir.
  # `enable` instala flameshot + configura ~/.config/flameshot/flameshot.ini.
  services.flameshot = {
    enable = true;
    settings = {
      General = {
        disabledTrayIcon = true;
        showStartupLaunchMessage = false;
        saveAsFileExtension = ".png";
        savePath = "/home/alexis/Pictures/screenshots";
      };
    };
  };

  # Asegura que el directorio de capturas exista (flameshot no lo crea).
  home.file."Pictures/screenshots/.keep" = { text = ""; };

  # Wallpaper Nothing OS (dot-matrix) — del repo 0xbbuddha/dotfiles_nothing_os.
  # 1920x1080; swww hace crop/cover en los 2560x1080.
  home.file."Pictures/wallpapers/nothing-dots.png" = {
    source = pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/0xbbuddha/dotfiles_nothing_os/main/hypr/wallpapers/nothing-dots-16-9.png";
      sha256 = "sha256-Ja8Qv1eMCUnCr+VAEWNt0A3vTq/m2qmxpJlCdq1j7r8=";
    };
  };
}
