{
  description = "Standalone Home Manager configuration for heikov";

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

    nvf = {
      url = "github:notashelf/nvf/ef1f22efaf4aa37ba9382a7d1807fa8ac9c097fd";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      stylix,
      nvf,
      ...
    }:
    {
      # One configuration per platform, named after the Nix system string.
      # ./switch.sh picks the one matching the current machine.
      homeConfigurations = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = false;
          };
          pkgs-unstable = import nixpkgs-unstable {
            inherit system;
            config = {
              allowUnfree = false;
              allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "claude-code";
            };
          };
        in
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            nvf.homeManagerModules.default
            stylix.homeModules.stylix
            ../modules/home-manager
            ./common.nix
            ./heikov/headless.nix
          ];
          extraSpecialArgs = {
            inherit pkgs-unstable;
          };
        }
      );
    };
}
