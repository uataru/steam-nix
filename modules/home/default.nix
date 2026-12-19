{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.millennium;
  requested = c: c.theme != null || c.settings != {} || c.quickCss != null || c.conditions != {};
in {
  imports = [./preferences.nix];

  options.programs.millennium = {
    enable =
      lib.mkEnableOption "Millennium preferences for Steam"
      // {
        defaultText = lib.literalExpression "theme != null || settings != {} || quickCss != null || conditions != {}";
        description = "Apply Millennium preferences at startup. Any declared theme, settings, conditions or Quick CSS enable this by default. Enable Millennium on the NixOS host too.";
      };
    settings = lib.mkOption {
      type = lib.types.attrsOf (pkgs.formats.json {}).type;
      default = {};
      example = {misc.hasShownWelcomeModal = true;};
      description = "Fields to merge into Millennium’s writable config.json. Objects merge recursively. Arrays replace whole arrays. The dedicated theme and conditions options take priority for the fields they manage.";
    };
    theme = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[a-zA-Z0-9_-]{20}");
      default = null;
      example = "zQndv1rI0FXLh3QTRgOL";
      description = "Copy the 20-character ID from a Steam Homebrew theme page. The launcher installs it on first launch and selects it on each start. Apply updates in Millennium. Only use themes you trust, as they can run JavaScript.";
    };
    conditions = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example = {"News button" = "yes";};
      description = "Set condition names and string values from the selected theme. Requires a theme ID. Available names depend on the theme. The example uses SpaceTheme.";
    };
    quickCss = lib.mkOption {
      type = lib.types.nullOr lib.types.lines;
      default = null;
      example = "body { font-size: 15px; }";
      description = "Optional CSS overrides. Leave unset to edit Quick CSS in Millennium.";
    };
  };

  config = {
    programs.millennium.enable = lib.mkDefault (requested cfg);
    assertions = [
      {
        assertion = !cfg.enable || cfg.conditions == {} || cfg.theme != null;
        message = "programs.millennium.conditions requires a theme ID.";
      }
    ];
    xdg.configFile."millennium/quick.css" = lib.mkIf (cfg.enable && cfg.quickCss != null) {
      text = cfg.quickCss;
    };
  };
}
