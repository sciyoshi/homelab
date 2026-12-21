{ config, ... }:
{
  # Wine creates a fresh default prefix here instead of ~/.wine.
  # Launchers that explicitly choose another WINEPREFIX retain their own prefix.
  home.sessionVariables.WINEPREFIX = "${config.xdg.dataHome}/wine";
}
