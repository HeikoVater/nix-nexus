{
  config,
  lib,
  ...
}:

{
  # Defaults for the PostgreSQL cluster, whichever services enable it.
  config = lib.mkIf config.services.postgresql.enable {
    services.postgresql.initdbArgs = lib.mkDefault [ "--data-checksums" ];
  };
}
