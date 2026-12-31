{
  description = "Home Server Service Modules (aggregated)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  };

  outputs =
    { self, nixpkgs, ... }:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      helpers = import ./helpers { inherit lib; };

      pkgs = import nixpkgs { inherit system; };

      mkModule = path: { ... }@args: import path (args // { inherit helpers lib pkgs; });
    in
    {
      nixosModules = {
        immich = mkModule ./modules/immich.nix;
        jellyfin = mkModule ./modules/jellyfin.nix;
        transmission = mkModule ./modules/transmission.nix;
        openspeedtest = mkModule ./modules/openspeedtest.nix;
        terminal = mkModule ./modules/terminal.nix;
        chibisafe = mkModule ./modules/chibisafe.nix;
        hdd-spindown = mkModule ./modules/hdd-spindown.nix;
        psitransfer = mkModule ./modules/psitransfer.nix;
        routing = mkModule ./modules/routing.nix;
        pihole = mkModule ./modules/pihole.nix;
        siyuan = mkModule ./modules/siyuan.nix;
        cloudreve = mkModule ./modules/cloudreve.nix;
        custom-routing = mkModule ./modules/custom-routing.nix;
        gitlab = mkModule ./modules/gitlab.nix;
        gitea = mkModule ./modules/gitea.nix;
        seerr = mkModule ./modules/seerr.nix;
        prowlarr = mkModule ./modules/prowlarr.nix;
        radarr = mkModule ./modules/radarr.nix;
        arr-stack = mkModule ./modules/arr-stack.nix;
        project-nomad = mkModule ./modules/project-nomad.nix;

        default = { lib, ... }: {
          imports = [
            self.nixosModules.immich
            self.nixosModules.jellyfin
            self.nixosModules.transmission
            self.nixosModules.openspeedtest
            self.nixosModules.terminal
            self.nixosModules.chibisafe
            self.nixosModules.hdd-spindown
            self.nixosModules.psitransfer
            self.nixosModules.routing
            self.nixosModules.pihole
            self.nixosModules.siyuan
            self.nixosModules.cloudreve
            self.nixosModules.custom-routing
            self.nixosModules.gitlab
            self.nixosModules.gitea
            self.nixosModules.seerr
            self.nixosModules.prowlarr
            self.nixosModules.radarr
            self.nixosModules.arr-stack
            self.nixosModules.project-nomad
          ];

          options.control = {
            defaultPath = lib.mkOption {
              type = lib.types.str;
              default = "/control_appdata";
              defaultText = "/control_appdata";
              description = "Subdomain to use for all Control apps";
            };

            updateContainers = lib.mkEnableOption "Pulls the newest image of each enabled container";
          };
        };
      };
    };
}
