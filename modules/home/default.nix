{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.millennium;
  manageCss = cfg.enable && cfg.quickCss != null;
  cssFile = "steam-nix.css";
in {
  imports = [./preferences.nix];

  options.programs.millennium = {
    enable =
      lib.mkEnableOption "Millennium preferences for Steam"
      // {
        defaultText = lib.literalExpression "theme != null || settings != {} || quickCss != null || conditions != {}";
        description = "Apply Millennium preferences at startup. Any declared theme, settings, conditions or CSS enable this by default. Enable Millennium on the NixOS host too.";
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
      example = ''
        :root .SteamButton::after,
        :root .RootMenuButton:nth-of-type(1)::after {
          content: none !important;
        }
      '';
      description = "CSS overrides for all themes. Home Manager imports steam-nix.css through Millennium’s local theme loader, which remaps named selectors to Steam UI classes at load time. The example hides both parts of the SpaceTheme label. Leave unset to edit Quick CSS in Millennium.";
    };
  };

  config = {
    programs.millennium.enable = lib.mkDefault (cfg.theme != null || cfg.settings != {} || cfg.quickCss != null || cfg.conditions != {});
    assertions = [
      {
        assertion = !cfg.enable || cfg.conditions == {} || cfg.theme != null;
        message = "programs.millennium.conditions requires a theme ID.";
      }
    ];
    # Millennium remaps selectors in stylesheets served through its local theme loader.
    xdg.configFile."millennium/quick.css" = lib.mkIf manageCss {
      text = ''@import url("https://millennium.host/v1/themes/${cssFile}");'';
    };
    xdg.dataFile."Steam/millennium/themes/${cssFile}" = lib.mkIf manageCss {
      text = cfg.quickCss;
    };
  };
}
