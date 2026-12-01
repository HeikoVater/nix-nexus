# Flake checks beyond the pre-commit hooks (x86_64-linux only).
#
# The work happens at evaluation time. Each check derivation only records
# what it verified, so `nix flake check` instantiates every configuration
# without building any of them.
{
  lib,
  pkgs,
  inputs,
  self,
  mkHost,
  mkHome,
}:

let
  # The example templates leave a root filesystem and a login to whoever
  # copies them. Stub both so the rest of each template is still evaluated.
  templatePlaceholders = {
    fileSystems."/" = {
      device = "none";
      fsType = "tmpfs";
    };
    users.allowNoPasswordLogin = true;
  };

  # Hosts with secrets also need the sops file the template comments out.
  secretsPlaceholder = {
    sops.defaultSopsFile = ../secrets/hosts/example.yaml;
  };

  exampleHosts = lib.mapAttrs (_: host: host.extendModules { modules = [ templatePlaceholders ]; }) {
    server =
      (mkHost {
        hostname = "example";
        path = ../hosts/servers/example;
      }).extendModules
        { modules = [ secretsPlaceholder ]; };
    workstation =
      (mkHost {
        hostname = "example";
        path = ../hosts/workstations/example;
      }).extendModules
        { modules = [ secretsPlaceholder ]; };
    wsl = mkHost {
      hostname = "example";
      path = ../hosts/wsl/example;
      withSops = false;
    };
  };

  exampleHomes = {
    headless = mkHome ../home/example/headless.nix;
    workstation = mkHome ../home/example/workstation.nix;
  };

  # The standalone Home Manager flake, evaluated against this flake's inputs.
  standaloneHomes =
    ((import ../home/flake.nix).outputs {
      inherit (inputs)
        nixpkgs
        nixpkgs-unstable
        home-manager
        stylix
        nvf
        ;
    }).homeConfigurations;

  # name -> derivation whose instantiation proves the configuration evaluates.
  configurations =
    lib.mapAttrs' (
      name: host: lib.nameValuePair "host ${name}" host.config.system.build.toplevel
    ) self.nixosConfigurations
    // lib.mapAttrs' (
      name: host: lib.nameValuePair "example host ${name}" host.config.system.build.toplevel
    ) exampleHosts
    // lib.mapAttrs' (
      name: home: lib.nameValuePair "example home ${name}" home.activationPackage
    ) exampleHomes
    // lib.mapAttrs' (
      name: home: lib.nameValuePair "standalone home ${name}" home.activationPackage
    ) standaloneHomes;
in
{
  # Instantiates every host, example template, and standalone home
  # configuration. A failure names the configuration in its error trace.
  eval = pkgs.writeText "evaluated-configurations" (
    lib.concatLines (
      lib.mapAttrsToList (
        name: drv:
        builtins.addErrorContext "while evaluating the ${name} configuration" (
          "${name}: ${builtins.unsafeDiscardStringContext drv.drvPath}"
        )
      ) configurations
    )
  );
}
