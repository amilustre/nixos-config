{ config, pkgs, inputs, ... }:

{
  imports = [
    ../../modules/common/core.nix
    ../../modules/common/users.nix
    #../../modules/desktop/nvidia.nix
    ../../modules/desktop/hyprland.nix
    ../../modules/display/dashboard.nix
    ../../modules/keyboard/sofle.nix
    ../../modules/programs/android.nix
  ];

  # Docker para el sandbox de trading-crypto (25-08-2026)
  virtualisation.docker.enable = true;

  time.timeZone = "Europe/Madrid";
  
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = false;
    open = false;
    prime = {
      sync.enable = true;
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };
  hardware.graphics.enable = true;
  # ===== STEAM (2026-08-10) =====
  # enable32Bit obligatorio para juegos 32-bit con drivers NVIDIA
  programs.steam.enable = true;
  hardware.graphics.enable32Bit = true;
  boot.kernelParams = [ "nvidia-drm.modeset=1" "root=/dev/nvme0n1p2" ];

  hardware.enableRedistributableFirmware = true;

  # ===== KEYBOARD LAYOUT (SPANISH) =====
  services.xserver.xkb.layout = "es";
  console.keyMap = "es";
  
  # ===== SISTEMA DE ARCHIVOS (CORREGIDO - BTRFS) =====
  fileSystems = {
    "/" = {
      device = "/dev/nvme0n1p2";
      fsType = "btrfs";
      options = [ "subvol=@" ];
    };
    "/home" = {
      device = "/dev/nvme0n1p2";
      fsType = "btrfs";
      options = [ "subvol=@home" ];
    };
    "/nix" = {
      device = "/dev/nvme0n1p2";
      fsType = "btrfs";
      options = [ "subvol=@nix" ];
    };
    "/var/log" = {
      device = "/dev/nvme0n1p2";
      fsType = "btrfs";
      options = [ "subvol=@log" ];
    };
    "/.snapshots" = {
      device = "/dev/nvme0n1p2";
      fsType = "btrfs";
      options = [ "subvol=@.snapshots" ];
    };
    "/boot" = {
      device = "/dev/nvme0n1p1";
      fsType = "vfat";
    };
  };

  boot.initrd.supportedFilesystems = [ "btrfs" ];

  # ===== SWAP =====
  # No hay partición de swap (nvme0n1 = boot + btrfs): el antiguo
  # swapDevices = /dev/nvme0n1p3 hacía esperar 90 s a cada switch/arranque
  # ("Timed out waiting for device /dev/nvme0n1p3"). Swap comprimida en RAM.
  zramSwap.enable = true;

  # ===== SIN MEMORIA =====
  # tmux mete cada panel en su propio scope de systemd, que por defecto lleva
  # OOMPolicy=stop: si el kernel mata un solo proceso por falta de memoria,
  # systemd cierra el panel entero (23-12-2026: un osmium de 13 GB cerró una
  # sesión de omp). Con «continue» cae solo ese proceso, que es lo que ya hace
  # logind con las sesiones de usuario. Vale también para los paneles abiertos.
  systemd.user.units."tmux-spawn-.scope" = {
    overrideStrategy = "asDropin";
    text = ''
      [Scope]
      OOMPolicy=continue
    '';
  };

  # ===== BOOTLOADER =====
  boot.loader = {
    systemd-boot.enable = true;
    systemd-boot.configurationLimit = 10;
    efi.canTouchEfiVariables = true;
  };

  # 6.12.114 rompe Bluetooth: el backport "L2CAP: convert to getsockopt_iter"
  # deja l2cap_sock_ops sin .getsockopt y el net/socket.c de 6.12 no despacha
  # getsockopt_iter -> bluetoothd falla con getsockopt(L2CAP_OPTIONS) EOPNOTSUPP
  # ("Unable to register new adapter"). 6.18 (LTS) no lleva ese backport.
  boot.kernelPackages = pkgs.linuxPackages_6_18;
  
  nixpkgs.config.allowUnfree = true;

  # ===== HARDWARE =====
  boot.initrd.availableKernelModules = [ "nvme" "btrfs" "xhci_pci" "ahci" "usbhid" "sr_mod" ];
  boot.initrd.kernelModules = [ "nvme" "btrfs" ];
  boot.kernelModules = [ "kvm-intel" "iwlwifi" "btintel" "bluetooth" "i2c-dev" "i2c-i801" ];
  boot.extraModulePackages = [ ];

  hardware.cpu.intel.updateMicrocode = true;

  # ===== PLATFORMIO / ESP32 =====
  services.udev.packages = with pkgs; [ platformio-core.udev openrgb ];
  environment.systemPackages = with pkgs; [ platformio openrgb ];

  # ===== LOGITECH HID++ (MX Master 3 por Bluetooth — OpenLogi) =====
  # Paquete y módulo de nixpkgs (antes input github:AprilNEA/OpenLogi, cuyo
  # build de nov-26 falla con zstd-sys). El paquete ya envuelve
  # openlogi-overlay con libGL/wayland/vulkan y trae sus reglas udev uaccess
  # (hidraw USB+BT, uinput); el módulo no activa el agente, así que se
  # define aquí su unidad de usuario ligada a la sesión gráfica.
  programs.openlogi.enable = true;
  systemd.user.services.openlogi-agent = {
    description = "OpenLogi background agent";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${config.programs.openlogi.package}/bin/openlogi-agent";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
  # Regla extra de grupo input: cubre casos sin asiento logind (p.ej. SSH).
  services.udev.extraRules = ''
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="046d", MODE="0660", GROUP="input"
    # ProtoArc EM06: hidraw accesible para WebHID (hub.protoarc.com) en Chromium.
    # Bluetooth (0005:25A7:FA67) — sin padre USB, se casa por el nombre del dispositivo HID.
    SUBSYSTEM=="hidraw", KERNELS=="0005:25A7:FA67.*", MODE="0660", GROUP="input"
    # Receptor USB 2.4G (260d:1254)
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="260d", ATTRS{idProduct}=="1254", MODE="0660", GROUP="input"
    # OpenRGB: acceso a TODOS los buses i2c (la regla oficial i2c-[0-99]* no cubre i2c-10+)
    SUBSYSTEM=="i2c-dev", MODE="0660", GROUP="input"
  '';

  # ===== BLUETOOTH =====
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General.Experimental = true;  # nivel de batería de dispositivos BT
    };
  };
  services.blueman.enable = true;

  # ===== SYNCTHING =====
  # Dispositivos y carpetas declarativos: lo añadido desde la GUI se borra al activar.
  services.syncthing = {
    enable = true;
    user = "alexis";
    dataDir = "/home/alexis/.local/share/syncthing";
    configDir = "/home/alexis/.config/syncthing";
    # 22000/tcp+udp (sync) y 21027/udp (descubrimiento local); sin esto los peers no pueden conectar a nixtopus
    openDefaultPorts = true;
    settings = {
      devices = {
        CT110 = {
          id = "475AOEQ-B6SLCEK-IGWTPKQ-KIZGXYA-OKKUXWR-AFMDPXB-MHBXJFV-ZCKF6QT";
          addresses = [ "tcp://192.168.1.110:22000" "dynamic" ];
        };
        CT129 = {
          id = "FQYY7KY-YBBBUJ7-B3QVGIV-YV35EUM-VHF6O2P-5KQGJN6-OX4KNEO-46MWTQU";
          addresses = [ "tcp://192.168.1.129:22000" "dynamic" ];
        };
        A001.id = "ITWC5Z2-X3MT3TO-XYOWLP5-UEGKBGM-UXTCB27-BKIPZJK-JH5UWRW-BLD7FAY";
      };
      folders = {
        pulpi-vault = {
          label = "Pulpi Vault";
          path = "/home/alexis/vault";
          devices = [ "CT110" "CT129" ]; # el A001 recibe el vault a través de CT110
          rescanIntervalS = 60;
          versioning = {
            type = "trashcan";
            params.cleanoutDays = "60";
          };
          # Estado de ventanas de Obsidian: es de cada equipo y solo genera conflictos
          ignorePatterns = [
            "/.obsidian/workspace.json"
            "/.obsidian/workspace-mobile.json"
          ];
        };
        keepass = {
          id = "tvsjm-rqjhf"; # ID generado por Syncthing-Fork en el A001 (/sdcard/Keepass)
          label = "Keepass";
          path = "/home/alexis/keepass";
          devices = [ "A001" "CT110" ];
        };
      };
    };
  };

  # ===== RED =====
  networking.hostName = "nixtopus";
  networking.networkmanager.enable = true;

  # Accesibles desde la LAN (móvil de Alexis): dashboard trading-crypto (8090), Mando (9090, ~/Proyectos/mando) y
  # servidores de desarrollo (9091 y 8899)
  networking.firewall.allowedTCPPorts = [ 8090 9090 9091 8899 ];

  system.stateVersion = "26.05";
}
