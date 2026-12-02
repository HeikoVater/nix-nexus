{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab.coolercontrol;
  port = 11987;
in
{
  options.homelab.coolercontrol.enable = lib.mkEnableOption "CoolerControl fan management";

  config = lib.mkIf cfg.enable {
    homelab.homepage-dashboard.services.coolercontrol = {
      name = "CoolerControl";
      description = "Cooling control";
      group = "Cooling Control";
      icon = "mdi-fan";
      siteMonitor = "http://127.0.0.1:${toString port}/";
    };

    homelab.backups.paths = [ "/etc/coolercontrol" ];

    host.impermanence.directories = [ "/etc/coolercontrol" ];

    programs.coolercontrol.enable = true;

    # lm_sensors CLI for debugging fan/temp readings via `sensors`
    environment.systemPackages = [ pkgs.lm_sensors ];

    services.caddy.virtualHosts."coolercontrol.${config.homelab.domain}" = {
      extraConfig = ''
        tls internal
        reverse_proxy localhost:${toString port}
      '';
    };
  };
}
