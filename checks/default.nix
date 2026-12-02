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
  snapshot = import ./snapshot.nix { inherit lib; };
  pretty = lib.generators.toPretty { multiline = true; };

  # The repo's own options (name -> type), i.e. the keys hosts and users set.
  # Every module is imported on every host, so one host shows them all.
  optionSurface =
    let
      nixos = self.nixosConfigurations.mu.options;
      home = standaloneHomes.x86_64-linux.options;
      describe =
        options:
        lib.listToAttrs (
          map (opt: lib.nameValuePair opt.name opt.type) (
            # Submodules' internal _module.* options are not part of the surface.
            lib.filter (opt: !(lib.hasInfix "._module." opt.name)) (lib.optionAttrSetToDocList options)
          )
        );
    in
    describe {
      inherit (nixos) host homelab workstation;
      services = {
        inherit (nixos.services) comfyui;
      };
    }
    // describe { inherit (home) user; };

  # name -> snapshot of every real configuration (templates are excluded),
  # plus the option surface.
  snapshots =
    lib.mapAttrs (_: host: snapshot.host host.config) self.nixosConfigurations
    // lib.mapAttrs' (
      system: home: lib.nameValuePair "home-${system}" (snapshot.home home.config)
    ) standaloneHomes
    // {
      options = optionSurface;
    };

  snapshotFile = name: ./snapshots + "/${name}.nix";
  hasSnapshot = name: builtins.pathExists (snapshotFile name);
  staleSnapshots = lib.filterAttrs (
    name: actual: !(hasSnapshot name) || import (snapshotFile name) != actual
  ) snapshots;

  snapshotDiff = name: actual: ''
    echo "checks/snapshots/${name}.nix does not match the ${name} configuration:" >&2
    diff -u --label expected --label actual \
      ${
        if hasSnapshot name then
          pkgs.writeText "${name}-expected.nix" (pretty (import (snapshotFile name)))
        else
          "/dev/null"
      } \
      ${pkgs.writeText "${name}-actual.nix" (pretty actual)} >&2 || true
  '';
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

  # Compares each configuration's safety-critical facts (checks/snapshot.nix)
  # with checks/snapshots/<name>.nix and prints a diff when they differ.
  snapshots =
    pkgs.runCommand "snapshots"
      {
        # Read by checks/update-snapshots.sh.
        passthru.pretty = lib.mapAttrs (_: pretty) snapshots;
      }
      (
        if staleSnapshots == { } then
          "touch $out"
        else
          lib.concatStrings (lib.mapAttrsToList snapshotDiff staleSnapshots)
          + ''
            echo "If these changes are intended, run checks/update-snapshots.sh and commit the result." >&2
            exit 1
          ''
      );

  # Grep-based module boundary rules; see checks/boundaries.sh.
  boundaries = pkgs.runCommand "boundaries" { } ''
    bash ${./boundaries.sh} ${self}
    touch $out
  '';
}
