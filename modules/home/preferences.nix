{
  config,
  lib,
  ...
}: let
  inherit (lib) mkOption types;
  cfg = config.programs.steam.preferences;
  cfgMillennium = config.programs.millennium;
  optional = type: example: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit example description;
    };
  shortcut = optional (types.strMatching "((Alt|Ctrl|Shift)\\+)*[A-Z0-9_]+");
  hotkey = value:
    if value == null
    then null
    else let
      keys = lib.splitString "+" value;
    in
      lib.concatStringsSep "\t" (lib.init keys ++ ["KEY_${lib.last keys}"]);
  system = lib.filterAttrs (_: v: v != null) {
    InGameOverlayShortcutKey = hotkey cfg.overlayShortcut;
    InGameOverlayScreenshotHotKey = hotkey cfg.screenshotShortcut;
    InGameOverlayShowFPSHotKey = hotkey cfg.performanceMonitorShortcut;
    InGameOverlayShowFPSDetailLevel =
      if cfg.performanceMonitorDetail == null
      then null
      else toString cfg.performanceMonitorDetail;
  };
  steam = import ./local-config.nix {inherit lib;} preferences config.programs.steam.localConfig;
  preferences =
    lib.optionalAttrs (system != {}) {inherit system;}
    // lib.optionalAttrs (cfg.startupNews != null) {
      news.NotifyAvailableGames =
        if cfg.startupNews
        then "1"
        else "0";
    };
  millennium = lib.optionalAttrs cfgMillennium.enable {
    inherit (cfgMillennium) theme conditions settings;
  };
in {
  options.programs.steam.localConfig = mkOption {
    type =
      (types.attrsOf types.anything)
      // {
        description = "nested attribute set of strings, integers and booleans";
      };
    default = {};
    example = {Software.Valve.Steam.apps."730".LaunchOptions = "-novid";};
    description = "Nested localconfig.vdf fields under UserLocalConfigStore. Omit the root key. Use strings, integers or booleans (1 or 0). Steam keys are case-insensitive. Declare each field once, including fields managed by preferences. Only the selected account is modified.";
  };

  options.programs.steam.preferences = {
    account = optional (types.strMatching "[0-9]+") "12345678" "Steam userdata directory number. Required when multiple accounts exist.";
    overlayShortcut = shortcut "Alt+O" "Open the in-game overlay. Use an uppercase key name, optionally preceded by Alt, Ctrl or Shift separated by +.";
    screenshotShortcut = shortcut "F12" "Take a screenshot. Use an uppercase key name with optional Alt, Ctrl or Shift modifiers.";
    performanceMonitorShortcut = shortcut "Alt+F" "Toggle the performance monitor. Use an uppercase key name with optional Alt, Ctrl or Shift modifiers.";
    performanceMonitorDetail = optional (types.ints.between 1 4) 3 "Performance monitor detail level.";
    startupNews = optional types.bool false "Show Steam news at startup.";
  };

  config = lib.mkIf (steam != {} || millennium != {}) {
    xdg.configFile."steam-nix/preferences.json".text = builtins.toJSON {
      inherit (cfg) account;
      inherit steam millennium;
    };
  };
}
