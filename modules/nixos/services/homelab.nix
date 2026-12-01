# Settings shared by all homelab services.
{
  config,
  lib,
  ...
}:

{
  options.homelab = {
    domain = lib.mkOption {
      type = lib.types.str;
      default = "${config.networking.hostName}.lan";
      description = "Base domain for service subdomains (e.g. hass.<domain>).";
    };

    hostIPv4 = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "192.168.188.2";
      description = "Static IPv4 address assigned to this host.";
    };
  };
}
