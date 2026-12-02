{
  description = "NixOS configuration for home servers, workstations, and WSL";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl.url = "github:nix-community/NixOS-WSL/main";

    nixos-hardware.url = "github:NixOS/nixos-hardware";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence.url = "github:nix-community/impermanence";

    nvf = {
      url = "github:notashelf/nvf/ef1f22efaf4aa37ba9382a7d1807fa8ac9c097fd";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixarr = {
      url = "github:nix-media-server/nixarr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      stylix,
      nixos-wsl,
      nixos-hardware,
      sops-nix,
      impermanence,
      nvf,
      git-hooks,
      ...
    }:
    let
      lib = nixpkgs.lib;
      # Every host is x86_64-linux; standalone Home Manager also targets aarch64.
      system = "x86_64-linux";
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs systems;

      mkPkgs =
        system: allowUnfree:
        import nixpkgs {
          inherit system;
          config.allowUnfree = allowUnfree;
        };

      mkPkgsUnstable =
        system:
        import nixpkgs-unstable {
          inherit system;
          config = {
            allowUnfree = false;
            allowUnfreePredicate = pkg: lib.getName pkg == "claude-code";
          };
        };

      pkgs-unstable = mkPkgsUnstable system;

      # Home Manager modules every user gets, on hosts and standalone: the
      # upstream modules plus the repo's modules and policy.
      homeManagerModules = [
        nvf.homeManagerModules.default
        stylix.homeModules.stylix
        ./modules/home-manager
        ./home/common.nix
      ];

      mkHost =
        {
          hostname,
          path,
          allowUnfree ? false,
        }:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit inputs hostname pkgs-unstable;
          };
          modules = [
            home-manager.nixosModules.home-manager
            {
              home-manager.extraSpecialArgs = { inherit pkgs-unstable; };
              home-manager.sharedModules = homeManagerModules ++ [
                {
                  # `useGlobalPkgs` means Home Manager should consume the system
                  # package set directly, so Stylix must not try to inject its
                  # own nixpkgs overlays at the HM layer.
                  stylix.overlays.enable = false;
                }
              ];
            }
            impermanence.nixosModules.impermanence
            # sops-nix does nothing until a host declares secrets
            # (host.secrets.enable), so every host gets it. Disko is not
            # inert (it sets swapDevices), so disk layouts import it.
            sops-nix.nixosModules.sops
            ./modules/nixos
            path
            {
              nixpkgs.config.allowUnfree = allowUnfree;
            }
          ];
        };

      # Standalone Home Manager configuration for one profile, for machines
      # without NixOS (homeConfigurations) and for checking the examples.
      mkHome =
        {
          system ? "x86_64-linux",
          profile,
        }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = mkPkgs system false;
          extraSpecialArgs.pkgs-unstable = mkPkgsUnstable system;
          modules = homeManagerModules ++ [ profile ];
        };

    in
    {
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);

      checks = forAllSystems (
        system:
        {
          pre-commit-check = git-hooks.lib.${system}.run {
            src = self;
            hooks = {
              nixfmt-rfc-style.enable = true;
              check-merge-conflicts.enable = true;
              detect-private-keys.enable = true;
            };
          };
        }
        // lib.optionalAttrs (system == "x86_64-linux") (
          import ./checks {
            inherit
              lib
              self
              mkHost
              mkHome
              ;
            pkgs = nixpkgs.legacyPackages.${system};
          }
        )
      );

      devShells = forAllSystems (system: {
        default = nixpkgs.legacyPackages.${system}.mkShell {
          inherit (self.checks.${system}.pre-commit-check) shellHook;
        };
      });

      # `home/switch.sh` picks <user>@<system> for the current machine.
      homeConfigurations = lib.listToAttrs (
        map (
          system:
          lib.nameValuePair "heikov@${system}" (mkHome {
            inherit system;
            profile = ./home/heikov/headless.nix;
          })
        ) systems
      );

      nixosConfigurations = {
        mu = mkHost {
          hostname = "mu";
          path = ./hosts/servers/mu;
        };

        desktop = mkHost {
          hostname = "desktop";
          path = ./hosts/workstations/desktop;
          allowUnfree = true;
        };

        laptop = mkHost {
          hostname = "laptop";
          path = ./hosts/workstations/laptop;
          allowUnfree = true;
        };

        wanzl = mkHost {
          hostname = "wanzl";
          path = ./hosts/wsl/wanzl;
        };
      };
    };
}
