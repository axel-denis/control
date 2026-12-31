{
  config,
  helpers,
  lib,
  ...
}:

with lib;
let
  cfg = config.control.immich;
in
{
  options.control.immich =
    (helpers.webServiceDefaults {
      name = "Immich";
      version = "release";
      subdomain = "immich";
      port = 10001;
    })
    // {
      dbPassword = mkOption {
        type = types.str;
        description = ''
          Postgres password for Immich.
        '';
      };

      dbIsHdd = mkEnableOption ''
        Enable if `paths.database` points to an HDD drive.
      '';

      updatePostgres = mkOption {
        type = types.bool;
        default = true;
        defaultText = "Uses the postgres image to switch from Immich v3 to Immich v4. Can be disabled after one usage.";
        description = "Uses the postgres image to switch from Immich v3 to Immich v4. Can be disabled after one usage.";
      };

      paths = {
        default = helpers.mkInheritedPathOption {
          parentName = "home server global default path";
          parent = config.control.defaultPath;
          defaultSubpath = "immich";
          description = "Default path for Immich data";
        };

        database = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "database";
          description = "Path for Immich database.";
        };

        uploads = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "uploads";
          description = "Path for Immich uploads (pictures).";
        };

        cache = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "cache";
          description = "Path for Immich cache.";
        };

        machineLearning = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "machine_learning";
          description = "Path for Immich appdata (machine learning model cache).";
        };
      };
    };

  config = mkIf cfg.enable {

    virtualisation.docker.enable = true;
    virtualisation.oci-containers.backend = "docker";

    virtualisation.oci-containers.containers = {
      immich_server = {
        image = "ghcr.io/immich-app/immich-server:${cfg.version}";
        ports = helpers.webServicePort config cfg 2283;
        environment = {
          DB_USERNAME = "postgres";
          DB_DATABASE_NAME = "immich";
          DB_PASSWORD = cfg.dbPassword;
          IMMICH_VERSION = "v4";
        };
        volumes = [
          "${cfg.paths.cache}:/cache"
          "${cfg.paths.uploads}:/data"
          "/etc/localtime:/etc/localtime:ro"
        ];
        extraOptions = [
          "--network=immich-net"
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      immich-machine-learning = {
        image = "ghcr.io/immich-app/immich-machine-learning:${cfg.version}";
        environment = {
          DB_USERNAME = "postgres";
          DB_DATABASE_NAME = "immich";
          DB_PASSWORD = cfg.dbPassword;
          IMMICH_VERSION = "v4";
        };
        volumes = [ "${cfg.paths.machineLearning}:/cache" ];
        extraOptions = [
          "--network=immich-net"
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      redis = {
        image = "docker.io/valkey/valkey:8-bookworm@sha256:fea8b3e67b15729d4bb70589eb03367bab9ad1ee89c876f54327fc7c6e618571";
        extraOptions = [
          "--network=immich-net"
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      database = {
        image =
          if (cfg.updatePostgres) then
            "ghcr.io/immich-app/postgres:19-vectorchord1.5.0-upgrade"
          else
            "ghcr.io/immich-app/postgres:19-vectorchord1.5.0";
        environment = {
          POSTGRES_PASSWORD = cfg.dbPassword;
          POSTGRES_USER = "postgres";
          POSTGRES_DB = "immich";
          POSTGRES_INITDB_ARGS = "--data-checksums";
          DB_STORAGE_TYPE = mkIf cfg.dbIsHdd "HDD";
        };
        volumes = [ "${cfg.paths.database}:/var/lib/postgresql/data" ];
        extraOptions = [
          "--network=immich-net"
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };
    };

    systemd.services = helpers.mkDockerNetworkService {
      networkName = "immich-net";
      dockerCli = "${config.virtualisation.docker.package}/bin/docker";
    };

    warnings = (
      optionals (cfg.updatePostgres) [
        "After one reboot to Immich v4, you can disable control.immich.updatePostgres."
      ]
    );
  };
}
