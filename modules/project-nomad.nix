{
  config,
  helpers,
  lib,
  pkgs,
  ...
}:

with lib;
let
  cfg = config.control.nomad;
in
{
  options.control.nomad =
    (helpers.webServiceDefaults {
      name = "Nomad";
      version = "latest";
      subdomain = "nomad";
      port = 10017;
    })
    // {
      appKey = mkOption {
        type = types.str;
        description = "Secret key (16 chars min).";
      };

      mysqlPassword = mkOption {
        type = types.str;
        description = "MySQL Database password.";
      };

      mysqlRootPassword = mkOption {
        type = types.str;
        description = "MySQL Database root password";
      };

      # enableDozzle = mkOption {
      #   type = types.bool;
      #   default = true;
      #   description = "Enable Dozzle to view logs from UI.";
      # };

      paths = {
        default = helpers.mkInheritedPathOption {
          parentName = "home server global default path";
          parent = config.control.defaultPath;
          defaultSubpath = "nomad";
          description = "Default path for Project Nomad";
        };

        storage = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "storage";
          description = "Storage of libraries, AIs, and NOMAD files.";
        };

        mysql = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "mysql";
          description = "MySQL Database storage.";
        };

        redis = helpers.mkInheritedPathOption {
          parentName = "paths.default";
          parent = cfg.paths.default;
          defaultSubpath = "redis";
          description = "Redis data.";
        };
      };
    };

  config = mkIf cfg.enable {
    virtualisation.docker.enable = true;
    virtualisation.oci-containers.backend = "docker";

    virtualisation.oci-containers.containers = {
      nomad-admin = {
        image = "ghcr.io/crosstalk-solutions/project-nomad:${cfg.version}";
        ports = helpers.webServicePort config cfg 8080;
        environment = {
          NODE_ENV = "production";
          NOMAD_STORAGE_PATH = "${cfg.paths.storage}";
          PORT = "8080";
          HOST = "0.0.0.0";
          LOG_LEVEL = "info";
          APP_KEY = cfg.appKey;
          URL = "https://${cfg.subdomain}.${config.control.routing.domain}";
          DB_HOST = "nomad-mysql";
          DB_PORT = "3306";
          DB_DATABASE = "nomad";
          DB_USER = "nomad_user";
          DB_PASSWORD = cfg.mysqlPassword;
          DB_NAME = "nomad";
          DB_SSL = "false";
          REDIS_HOST = "nomad-redis";
          REDIS_PORT = "6379";
          DISABLE_COMPRESSION = "false";
        };
        volumes = [
          "${cfg.paths.storage}:/app/storage"
          "/var/run/docker.sock:/var/run/docker.sock"
          "nomad-update-shared:/app/update-shared"
        ];
        networks = [ "nomad-net" ];
        extraOptions = [
          "--add-host=host.docker.internal:host-gateway"
          (mkIf config.control.updateContainers "--pull=always")
        ];
        dependsOn = [
          "nomad-mysql"
          "nomad-redis"
        ];
      };

      nomad-mysql = {
        image = "mysql:8.0";
        environment = {
          MYSQL_DATABASE = "nomad";
          MYSQL_USER = "nomad_user";
          MYSQL_PASSWORD = cfg.mysqlPassword;
          MYSQL_ROOT_PASSWORD = cfg.mysqlRootPassword;
        };
        volumes = [
          "${cfg.paths.mysql}:/var/lib/mysql"
        ];
        networks = [ "nomad-net" ];
        extraOptions = [
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      nomad-redis = {
        image = "redis:7-alpine";
        volumes = [
          "${cfg.paths.redis}:/data"
        ];
        networks = [ "nomad-net" ];
        extraOptions = [
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      nomad-updater = {
        image = "ghcr.io/crosstalk-solutions/project-nomad-sidecar-updater:${cfg.version}";
        volumes = [
          "/var/run/docker.sock:/var/run/docker.sock"
          "${cfg.paths.default}:/opt/project-nomad"
          "nomad-update-shared:/shared"
        ];
        networks = [ "nomad-net" ];
        extraOptions = [
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      nomad-disk-collector = {
        image = "ghcr.io/crosstalk-solutions/project-nomad-disk-collector:${cfg.version}";
        volumes = [
          "/:/host:ro,rslave"
          "${cfg.paths.storage}:/storage"
        ];
        networks = [ "nomad-net" ];
        extraOptions = [
          (mkIf config.control.updateContainers "--pull=always")
        ];
      };

      # nomad-dozzle = mkIf cfg.enableDozzle {
      #   image = "amir20/dozzle:v10.0";
      #   ports = [ "9999:8080" ];
      #   environment = {
      #     DOZZLE_ENABLE_ACTIONS = "false";
      #     DOZZLE_ENABLE_SHELL = "false";
      #   };
      #   volumes = [
      #     "/var/run/docker.sock:/var/run/docker.sock"
      #   ];
      #   networks = [ "nomad-net" ];
      #   extraOptions = [
      #     (mkIf config.control.updateContainers "--pull=always")
      #   ];
      # };
    };

    systemd.services.nomad-init-volumes = {
      description = "Create Docker volume for NOMAD updater";
      wantedBy = [ "docker-nomad-admin.service" ];
      before = [ "docker-nomad-admin.service" "docker-nomad-updater.service" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${config.virtualisation.docker.package}/bin/docker volume create nomad-update-shared";
        RemainAfterExit = true;
      };
    };

    systemd.services = helpers.mkDockerNetworkService {
      networkName = "nomad-net";
      dockerCli = "${config.virtualisation.docker.package}/bin/docker";
    };
  };
}