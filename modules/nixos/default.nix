{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.steam;
  apply = pkgs.callPackage ../../pkgs/preferences {};
  options = lib.optionalString (!cfg.millennium.enable) " --steam-only";
  package =
    if cfg.millennium.enable
    then pkgs.steamWithMillennium
    else pkgs.steam;
in {
  options.programs.steam.millennium.enable =
    lib.mkEnableOption "Steam with Millennium"
    // {
      description = "Enable Steam and load Millennium. Leave this off and set programs.steam.enable for the standard Steam client. Both launchers apply Home Manager preferences before Steam starts.";
    };

  config.programs.steam = {
    enable = lib.mkIf cfg.millennium.enable true;
    package = lib.mkIf cfg.enable (package.override (prev: {
      extraPreBwrapCmds =
        (prev.extraPreBwrapCmds or "")
        + ''
          if [[ -f "''${XDG_CONFIG_HOME:-$HOME/.config}/steam-nix/preferences.json" ]]; then
            ${lib.getExe apply}${options} || echo "steam-nix: continuing with the available settings." >&2
          fi
        '';
    }));
  };
}
