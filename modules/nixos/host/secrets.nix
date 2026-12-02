{
  config,
  lib,
  ...
}:

let
  cfg = config.host.secrets;
  declared = lib.attrNames config.sops.secrets;
in
{
  # ─── sops-nix ─────────────────────────────────────────────────
  # Hosts opt into sops-nix by enabling `host.secrets.enable`. Each module
  # declares the secrets it uses (`sops.secrets.<name>`) inside its own
  # `mkIf`, so enabling a service is enough to request its secrets. They
  # must then exist in the host's sops file.
  #
  # The secrets file defaults to secrets/hosts/<hostname>.yaml
  # (hosts/common.nix).
  options.host.secrets = {
    enable = lib.mkEnableOption "sops-nix host secrets";

    ageKeyFile = lib.mkOption {
      type = lib.types.str;
      default = "/persist/var/lib/sops-nix/key.txt";
      description = "Path to the age key used by sops-nix on this host.";
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = cfg.enable || declared == [ ];
          message = ''
            Enabled features declare sops secrets (${lib.concatStringsSep ", " declared}),
            but host.secrets.enable is false. Enable it and add the secrets to
            this host's sops file.
          '';
        }
      ];
    }

    (lib.mkIf cfg.enable {
      sops = {
        defaultSopsFormat = "yaml";
        age.keyFile = cfg.ageKeyFile;
      };
    })
  ];
}
