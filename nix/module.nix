# NixOS module for the KrakenD API Gateway.
#
# Consumed via the flake's `nixosModules.default` output, which pins the default
# package to the flake build for the host's system. It can also be imported
# standalone, in which case you must set `services.krakend.package`.
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.krakend;
  jsonFormat = pkgs.formats.json { };

  # Either an explicit config file or one rendered from `settings`. `version`
  # (the KrakenD config-format version, required and 3 for KrakenD 2.x) is a
  # safe default that `settings` can still override; `port` is authoritative so
  # the listen port and the firewall opening can never diverge.
  configFile =
    if cfg.configFile != null then
      cfg.configFile
    else
      jsonFormat.generate "krakend.json" ({ version = 3; } // cfg.settings // { port = cfg.port; });
in
{
  options.services.krakend = {
    enable = lib.mkEnableOption "the KrakenD API gateway";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.krakend;
      defaultText = lib.literalExpression "krakend flake package for the host system";
      description = "The KrakenD package to run.";
    };

    settings = lib.mkOption {
      type = jsonFormat.type;
      default = { };
      example = lib.literalExpression ''
        {
          name = "My gateway";
          endpoints = [ ];
        }
      '';
      description = ''
        KrakenD configuration, rendered to JSON and passed to `krakend run -c`.
        `version` defaults to 3 (the KrakenD config-format version) and the
        listen port is set from {option}`services.krakend.port`; both can be
        overridden here but usually should not be. Ignored when
        {option}`services.krakend.configFile` is set.
      '';
    };

    configFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression "./krakend.json";
      description = ''
        Path to a KrakenD configuration file. Takes precedence over
        {option}`services.krakend.settings`. Useful for flexible-config
        setups or configs that reference other files/templates.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = ''
        Port the gateway listens on. Written into the rendered configuration
        and opened in the firewall when {option}`services.krakend.openFirewall`
        is enabled. When {option}`services.krakend.configFile` is set the port
        cannot be injected, so this only controls the firewall — make sure the
        file listens on the same port.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open {option}`services.krakend.port` in the firewall.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "-d" ];
      description = "Extra command-line arguments passed to `krakend run`.";
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        FC_ENABLE = "1";
      };
      description = "Extra environment variables for the KrakenD process.";
    };

    memoryDenyWriteExecute = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Set systemd's `MemoryDenyWriteExecute` hardening on the service.
        Left off by default because KrakenD can load Go plugins (`.so` via
        `dlopen`), which this restriction can break. Safe to enable if you do
        not use custom plugins.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.krakend = {
      description = "KrakenD API Gateway";
      documentation = [ "https://www.krakend.io/docs/overview/" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      environment = cfg.environment;

      serviceConfig = {
        ExecStart = lib.escapeShellArgs (
          [
            (lib.getExe cfg.package)
            "run"
            "-c"
            configFile
          ]
          ++ cfg.extraArgs
        );
        Restart = "on-failure";
        RestartSec = "5s";

        # Run as an unprivileged, ephemeral user.
        DynamicUser = true;
        StateDirectory = "krakend";
        WorkingDirectory = "/var/lib/krakend";

        # Hardening.
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = cfg.memoryDenyWriteExecute;
        RestrictRealtime = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
          "~@resources"
        ];

        LimitNOFILE = 65536;
      };
    };
  };
}
