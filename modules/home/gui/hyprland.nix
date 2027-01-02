{
  config,
  pkgs,
  hyprLib,
  ...
}:
let
  c = config.lib.stylix.colors;
  cmdTerminal = "footclient";
  cmdLauncher = "fuzzel";
  cmdBrowser = "zen";
  cmdFileManager = "nautilus";
  cmdPowermenu = "powermenu";
in
{

  home.packages = [
    pkgs.sysutils
  ];

  wayland.windowManager.hyprland = {
    enable = true;
    systemd.enable = true;
    package = null;
    portalPackage = null;
    configType = "lua";

    settings = hyprLib {

      locals = rec {
        mainMod = "SUPER";
        shiftMod = "${mainMod} + SHIFT";
        altMod = "${mainMod} + ALT";
        ctrlMod = "${mainMod} + CTRL";
      };

      env = {
        XDG_CURRENT_DESKTOP = "Hyprland";
        XDG_SESSION_TYPE = "wayland";
        XDG_SESSION_DESKTOP = "Hyprland";
        QT_QPA_PLATFORM = "wayland;xcb";
        QT_WAYLAND_DISABLE_WINDOWDECORATION = 1;
        QT_AUTO_SCREEN_SCALE_FACTOR = 1;
        MOZ_ENABLE_WAYLAND = 1;
        GDK_SCALE = 1;
        # Disable ext-background-effect-v1 so compositor blur applies to GTK4
        GDK_WAYLAND_DISABLE = "ext_background_effect_manager_v1";
      };

      onStart = [
        "start-polkit-agent"
        "avizo-service & nm-applet --indicator &"
      ];

      monitor = {
        output = "eDP-1";
        mode = "preferred";
        position = "auto";
        scale = 1;
      };

      device = {
        name = "logitech-wireless-receiver-mouse";
        sensitivity = 1.0;
        scroll_method = "on_button_down";
        scroll_button_lock = true;
      };

      gesture = {
        fingers = 3;
        direction = "horizontal";
        action = "workspace";
      };

      config = {
        general = {
          gaps_in = 1;
          gaps_out = 0;
          border_size = 2;
          col = {
            active_border = {
              colors = [
                "rgba(${c.base0A}cc)"
                "rgba(${c.base04}99)"
              ];
              angle = 45;
            };
            inactive_border = "rgba(${c.base02}88)";
          };
          layout = "dwindle";
          resize_on_border = true;
          allow_tearing = true;

          snap = {
            enabled = true;
            window_gap = true;
            monitor_gap = 20;
            border_overlap = true;
            respect_gaps = true;
          };
        };

        decoration = {
          rounding = 5;
          rounding_power = 2.5;

          active_opacity = 0.94;
          inactive_opacity = 0.87;
          fullscreen_opacity = 1.0;

          dim_modal = true;
          dim_inactive = true;
          dim_strength = 0.10;
          dim_special = 0.4;
          dim_around = 0.8;

          shadow = {
            enabled = true;
            range = 10;
            render_power = 3;
            color = "rgba(${c.base00}80)";
          };

          blur = {
            enabled = true;
            size = 5;
            passes = 2;
            new_optimizations = true;
            xray = true;
            ignore_opacity = true;
            special = false;
            contrast = 0.90;
            brightness = 0.72;
            vibrancy = 0.22;
            vibrancy_darkness = 0.10;
            noise = 0.0;
          };
        };

        input = {
          kb_layout = "us";
          follow_mouse = 1;
          sensitivity = 0.4;
          accel_profile = "adaptive";

          touchpad = {
            natural_scroll = false;
            disable_while_typing = true;
            drag_lock = true;
          };
        };

        cursor = {
          inactive_timeout = 4;
          hide_on_key_press = true;
        };

        misc = {
          background_color = "rgb(${c.base00})";
          force_default_wallpaper = 0;
          disable_hyprland_logo = true;
          disable_splash_rendering = true;
          focus_on_activate = true;
          initial_workspace_tracking = 1;
        };

        dwindle = {
          preserve_split = true;
        };

        binds = {
          workspace_back_and_forth = true;
          hide_special_on_workspace_change = true;
        };

        render = {
          direct_scanout = 2;
        };
      };

      curve = [
        [
          "easeOutExpo"
          0.16
          1.0
          0.3
          1.0
        ]
        [
          "easeOutQuint"
          0.22
          1.0
          0.36
          1.0
        ]
        [
          "fluid"
          0.16
          0.96
          0.24
          1.02
        ]
        [
          "smoothOut"
          0.36
          0.0
          0.66
          (-0.56)
        ]
        [
          "smoothIn"
          0.25
          1.0
          0.5
          1.0
        ]
        [
          "snappy"
          0.12
          0.95
          0.18
          1.04
        ]
        [
          "md3_decel"
          0.05
          0.7
          0.1
          1.0
        ]
        [
          "overshot"
          0.14
          0.88
          0.22
          1.08
        ]
        [
          "crazy"
          0.68
          (-0.55)
          0.265
          1.55
        ]
        [
          "jiggle"
          0.1
          1.1
          0.1
          1.1
        ]
        [
          "linear"
          0.0
          0.0
          1.0
          1.0
        ]
      ];

      animation = [
        [
          "windows"
          true
          1.8
          "easeOutExpo"
          "popin 88%"
        ]
        [
          "windowsIn"
          true
          1.8
          "easeOutExpo"
          "popin 88%"
        ]
        [
          "windowsOut"
          true
          1.4
          "easeOutQuint"
          "popin 90%"
        ]
        [
          "windowsMove"
          true
          1.8
          "easeOutExpo"
        ]
        [
          "workspaces"
          true
          2.0
          "easeOutExpo"
          "slide"
        ]
        [
          "specialWorkspace"
          true
          1.8
          "easeOutExpo"
          "slidefadevert 15%"
        ]
        [
          "layersIn"
          true
          1.2
          "easeOutExpo"
        ]
        [
          "layersOut"
          true
          1.0
          "easeOutQuint"
        ]
        [
          "fade"
          true
          1.5
          "easeOutQuint"
        ]
        [
          "border"
          true
          1.5
          "easeOutQuint"
        ]
        [
          "borderangle"
          false
          30
          "linear"
          "once"
        ]
      ];

      workspaces = {
        count = 10;
        bind = "mainMod";
        move = "shiftMod";
      };

      bind = [
        # System
        [
          "mainMod"
          "Q"
          "window.close()"
        ]
        [
          "mainMod"
          "F"
          "window.fullscreen()"
        ]
        [
          "mainMod"
          "W"
          "exec_cmd('systemctl --user kill -s SIGUSR1 waybar.service')"
        ]
        [
          "mainMod"
          "G"
          "layout('togglegroup')"
        ]
        [
          "mainMod"
          "T"
          "layout('togglesplit')"
        ]
        [
          "shiftMod"
          "P"
          "window.pseudo()"
        ]
        [
          "shiftMod"
          "F"
          "window.float({ action = 'toggle' })"
        ]
        [
          "shiftMod"
          "Q"
          "exec_cmd('hyprctl kill')"
        ]
        [
          "altMod"
          "M"
          "exit()"
        ]

        # Applications
        [
          "mainMod"
          "RETURN"
          "exec_cmd('${cmdTerminal}')"
        ]
        [
          "mainMod"
          "SPACE"
          "exec_cmd('${cmdLauncher}')"
        ]
        [
          "shiftMod"
          "SPACE"
          "exec_cmd('cage-run')"
        ]
        [
          "mainMod"
          "E"
          "exec_cmd('${cmdFileManager}')"
        ]
        [
          "mainMod"
          "B"
          "exec_cmd('${cmdBrowser}')"
        ]
        [
          "mainMod"
          "P"
          "exec_cmd('${cmdPowermenu}')"
        ]

        # Clipboard & screen & camera
        [
          "mainMod"
          "V"
          "exec_cmd('clipboard --manage')"
        ]
        [
          "mainMod"
          "C"
          "exec_cmd('clipboard --clear')"
        ]
        [
          "shiftMod"
          "V"
          "exec_cmd('vcam --gui')"
        ]
        [
          "shiftMod"
          "C"
          "exec_cmd('vcam --hw toggle')"
        ]
        [
          "mainMod"
          "PRINT"
          "exec_cmd('screenshot --region')"
        ]
        [
          ""
          "PRINT"
          "exec_cmd('screenshot --full')"
        ]
        [
          "shiftMod"
          "R"
          "exec_cmd('record-screen --region')"
        ]
        [
          "altMod"
          "R"
          "exec_cmd('record-screen --full')"
        ]

        # Media
        [
          "mainMod"
          "BACKSLASH"
          "exec_cmd('playerctl play-pause')"
        ]
        [
          "mainMod"
          "bracketright"
          "exec_cmd('playerctl next')"
        ]
        [
          "mainMod"
          "bracketleft"
          "exec_cmd('playerctl previous')"
        ]
        [
          ""
          "XF86AudioPlay"
          "exec_cmd('playerctl play-pause')"
        ]
        [
          ""
          "XF86AudioPrev"
          "exec_cmd('playerctl previous')"
        ]
        [
          ""
          "XF86AudioNext"
          "exec_cmd('playerctl next')"
        ]
        [
          ""
          "XF86AudioRaiseVolume"
          "exec_cmd('volumectl -u up')"
        ]
        [
          ""
          "XF86AudioLowerVolume"
          "exec_cmd('volumectl -u down')"
        ]
        [
          ""
          "XF86AudioMute"
          "exec_cmd('volumectl toggle-mute')"
        ]
        [
          ""
          "XF86AudioMicMute"
          "exec_cmd('volumectl -m toggle-mute')"
        ]
        [
          ""
          "XF86MonBrightnessUp"
          "exec_cmd('lightctl up')"
        ]
        [
          ""
          "XF86MonBrightnessDown"
          "exec_cmd('lightctl down')"
        ]

        # Focus
        [
          "mainMod"
          "Tab"
          "window.cycle_next()"
        ]
        [
          "mainMod"
          "h"
          "focus({ direction = 'left' })"
        ]
        [
          "mainMod"
          "j"
          "focus({ direction = 'down' })"
        ]
        [
          "mainMod"
          "k"
          "focus({ direction = 'up' })"
        ]
        [
          "mainMod"
          "l"
          "focus({ direction = 'right' })"
        ]
        [
          "mainMod"
          "left"
          "focus({ direction = 'left' })"
        ]
        [
          "mainMod"
          "down"
          "focus({ direction = 'down' })"
        ]
        [
          "mainMod"
          "up"
          "focus({ direction = 'up' })"
        ]
        [
          "mainMod"
          "right"
          "focus({ direction = 'right' })"
        ]

        # Move Window
        [
          "shiftMod"
          "h"
          "window.move({ direction = 'l' })"
        ]
        [
          "shiftMod"
          "j"
          "window.move({ direction = 'd' })"
        ]
        [
          "shiftMod"
          "k"
          "window.move({ direction = 'u' })"
        ]
        [
          "shiftMod"
          "l"
          "window.move({ direction = 'r' })"
        ]
        [
          "shiftMod"
          "left"
          "window.move({ direction = 'l' })"
        ]
        [
          "shiftMod"
          "down"
          "window.move({ direction = 'd' })"
        ]
        [
          "shiftMod"
          "up"
          "window.move({ direction = 'u' })"
        ]
        [
          "shiftMod"
          "right"
          "window.move({ direction = 'r' })"
        ]

        # Resize
        [
          "altMod"
          "h"
          "window.resize({ x = -20, y = 0 })"
        ]
        [
          "altMod"
          "j"
          "window.resize({ x = 0, y = 20 })"
        ]
        [
          "altMod"
          "k"
          "window.resize({ x = 0, y = -20 })"
        ]
        [
          "altMod"
          "l"
          "window.resize({ x = 20, y = 0 })"
        ]
        [
          "altMod"
          "left"
          "window.resize({ x = -20, y = 0 })"
        ]
        [
          "altMod"
          "down"
          "window.resize({ x = 0, y = 20 })"
        ]
        [
          "altMod"
          "up"
          "window.resize({ x = 0, y = -20 })"
        ]
        [
          "altMod"
          "right"
          "window.resize({ x = 20, y = 0 })"
        ]

        # Scratchpad & relative
        [
          "mainMod"
          "S"
          "workspace.toggle_special('magic')"
        ]
        [
          "shiftMod"
          "S"
          "window.move({ workspace = 'special:magic' })"
        ]
        [
          "mainMod"
          "M"
          "focus({ workspace = 'r+1' })"
        ]
        [
          "mainMod"
          "N"
          "focus({ workspace = 'r-1' })"
        ]
        [
          "shiftMod"
          "M"
          "window.move({ workspace = 'r+1' })"
        ]
        [
          "shiftMod"
          "N"
          "window.move({ workspace = 'r-1' })"
        ]
        [
          "shiftMod"
          "E"
          "focus({ workspace = 'empty' })"
        ]

        # Mouse
        [
          "mainMod"
          "mouse:272"
          "window.drag()"
          { mouse = true; }
        ]
        [
          "mainMod"
          "mouse:273"
          "window.resize()"
          { mouse = true; }
        ]
      ];

      window_rule =
        let
          browserPattern = "(firefox|librewolf|zen|zen-beta|zen-twilight|chromium|chromium-browser|brave-browser|brave-origin|brave-.*|org\\.qutebrowser\\.qutebrowser)";
          mediaPattern = "(.*mpv.*|.*imv.*|.*vlc.*|org\\.gnome\\.Loupe)";
          launcherPattern = "(steam|com\\.heroicgameslauncher\\.hgl|heroic|lutris|net\\.lutris\\.Lutris|bottles|com\\.usebottles\\.bottles|org\\.prismlauncher\\.PrismLauncher|PrismLauncher)";
          desktopAppPattern = "(foot|footclient|kitty|alacritty|wezterm|org\\.wezfurlong\\.wezterm|nvim|code|codium|VSCodium|obsidian|org\\.pwmt\\.zathura|org\\.kde\\.okular|libreoffice.*|ONLYOFFICE.*|gimp.*|kdenlive|obs|com\\.obsproject\\.Studio|org\\.telegram\\.desktop|org\\.gnome\\.Nautilus|nautilus)";
          nonGamePattern = "(${browserPattern}|${mediaPattern}|${launcherPattern}|${desktopAppPattern}|)";
          gamePattern = "(steam_app_.*|gamescope|.*\\.(exe|EXE)|Minecraft.*|retroarch|pcsx2-qt|ppsspp|PPSSPP.*|dolphin-emu|Cemu|org\\.azahar_emu\\.Azahar|mGBA|moonlight|love|ruffle|rs\\.ruffle\\.Ruffle|flashplayer.*|UnityPlayer.*|Godot.*|godot.*)";
        in
        [
          {
            name = "DefaultFloating";
            match.class = "^()$";
            match.title = "^(.+)$";
            float = true;
            center = true;
            size = "(monitor_w*0.55) (monitor_h*0.55)";
          }
          {
            name = "ModalDialogs";
            match.modal = true;
            float = true;
            center = true;
          }
          {
            name = "FileManagersAndPortals";
            match.class = "^((org\\.gnome\\.Nautilus)|(org\\.gnome\\.FileRoller)|(file-roller)|(nemo)|(thunar)|(pcmanfm(-qt)?)|(xdg-desktop-portal-(gtk|gnome))|(org\\.freedesktop\\.impl\\.portal\\.desktop\\.(gtk|gnome))|(hyprland-file-picker))$";
            float = true;
            center = true;
            size = "(monitor_w*0.66) (monitor_h*0.72)";
            suppress_event = "maximize fullscreen";
          }
          {
            name = "PictureInPicture";
            match.class = "^${browserPattern}$";
            match.title = "^(Picture-in-Picture|Picture in picture)$";
            float = true;
            pin = true;
            size = "(monitor_w*0.32) (monitor_h*0.32)";
            move = "(monitor_w-window_w-16) (monitor_h-window_h-16)";
          }
          {
            name = "BrowserLibrary";
            match.class = "^${browserPattern}$";
            match.title = "^(Library)$";
            float = true;
            center = true;
            size = "(monitor_w*0.65) (monitor_h*0.70)";
          }
          {
            name = "BrowserExtensions";
            match.class = "^${browserPattern}$";
            match.title = "^((Extension:.*)|(moz-extension://.*)|(Bitwarden.*))$";
            float = true;
            center = true;
            size = "(monitor_w*0.35) (monitor_h*0.65)";
          }
          {
            name = "FileDialogs";
            match.class = "^((${browserPattern})|(org\\.telegram\\.desktop))$";
            match.title = "^((Opening.*)|(Open File.*)|(Open Folder.*)|(Open.*Files?)|(Select.*)|(Save.*)|(.*Save As.*)|(All Files)|(File Upload)|(Choose.*)|(Enter name.*))$";
            suppress_event = "maximize fullscreen";
            float = true;
            center = true;
            size = "(monitor_w*0.62) (monitor_h*0.68)";
          }
          {
            name = "TelegramMedia";
            match.class = "^(org\\.telegram\\.desktop)$";
            match.title = "^(Media viewer)$";
            float = true;
            center = true;
            size = "(monitor_w*0.80) (monitor_h*0.82)";
          }
          {
            name = "AuthDialogs";
            match.class = "^((.*polkit-gnome.*)|(gcr-prompter)|(.*pinentry.*))$";
            float = true;
            center = true;
            stay_focused = true;
          }
          {
            name = "SystemTools";
            match.class = "^((.*blueman-(manager|adapters).*)|(.*pavucontrol.*)|(org\\.pulseaudio\\.pavucontrol)|(.*nm-applet.*)|(.*nm-connection-editor.*)|(.*kvantummanager.*)|(.*qt[56]ct.*)|(org\\.gnome\\.Calculator)|(org\\.gnome\\.DiskUtility)|(org\\.gnome\\.SystemMonitor))$";
            float = true;
            center = true;
            size = "(monitor_w*0.64) (monitor_h*0.70)";
            suppress_event = "maximize fullscreen";
          }
          {
            name = "GParted";
            match.class = "^(GParted)$";
            match.initial_title = "^(GParted)$";
            float = true;
            center = true;
            size = "(monitor_w*0.68) (monitor_h*0.72)";
            suppress_event = "maximize fullscreen";
          }
          {
            name = "MediaPlayers";
            match.class = "^${mediaPattern}$";
            float = true;
            center = true;
            opaque = true;
            no_blur = true;
            size = "(monitor_w*0.68) (monitor_h*0.72)";
            suppress_event = "maximize";
          }
          {
            name = "Steam";
            match.class = "^(steam)$";
            match.title = "^(Steam)$";
            maximize = true;
            opaque = true;
            no_blur = true;
          }
          {
            name = "GameLaunchers";
            match.class = "^${launcherPattern}$";
            opaque = true;
            no_blur = true;
          }
          {
            name = "Games";
            match.class = "^${gamePattern}$";
            opaque = true;
            no_blur = true;
            content = "game";
            immediate = true;
          }
          {
            name = "GamesTagged";
            match.xdg_tag = "^(game|.*-game)$";
            opaque = true;
            no_blur = true;
            content = "game";
            immediate = true;
          }
          {
            name = "GamesFullscreen";
            match = {
              fullscreen = true;
              class = "negative:^${nonGamePattern}$";
            };
            opaque = true;
            no_blur = true;
            content = "game";
            immediate = true;
          }
          {
            name = "XWaylandGhostFix";
            match = {
              class = "^$";
              title = "^$";
              xwayland = true;
            };
            no_initial_focus = true;
            suppress_event = "activatefocus";
          }
        ];

      layer_rule = [
        {
          name = "Bar";
          match.namespace = "^(waybar)$";
          blur = false;
          no_anim = true;
        }
        {
          name = "Notifications";
          match.namespace = "^(notifications)$";
          blur = true;
          ignore_alpha = 0.2;
          animation = "slide";
        }
        {
          name = "Launcher";
          match.namespace = "^(launcher|fuzzel|wofi|rofi|logout_dialog|wlogout|powermenu)$";
          blur = true;
          dim_around = true;
          ignore_alpha = 0.2;
          animation = "popin 92%";
        }
      ];
    };
  };
}
