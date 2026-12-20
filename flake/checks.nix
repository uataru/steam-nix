{
  inputs,
  system,
  pkgs,
  helper,
  docs,
  linters,
  python,
  formatter,
  modules,
}: let
  mkHost = steam:
    inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        modules.nixos
        {
          nixpkgs.config.allowUnfree = true;
          programs.steam = steam;
          system.stateVersion = "26.05";
        }
      ];
    };
  host = mkHost {millennium.enable = true;};
  vanilla = mkHost {enable = true;};
  inactive = mkHost {};
  home = settings:
    (inputs.home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        modules.home
        {
          home = {
            username = "tester";
            homeDirectory = "/home/tester";
            stateVersion = "26.05";
          };
          imports = [settings];
        }
      ];
    }).config;
  steamOnly = home {programs.steam.preferences.startupNews = false;};
  enabled = home {programs.millennium.enable = true;};
  disabled = home {};
  preferences = home ../tests/preferences.nix;
  custom = home {
    programs = {
      steam.localConfig.Custom.value = "ok";
      millennium.settings.misc.hasShownWelcomeModal = true;
    };
  };
  cssPath = "Steam/millennium/themes/steam-nix.css";
  cssImport = ''@import url("https://millennium.host/v1/themes/steam-nix.css");'';
  css = ''
    body { color: red; }
    .SteamButton { opacity: 0.8; }
  '';
  styled = home {programs.millennium.quickCss = css;};
  noCss = home {
    programs.millennium = {
      enable = false;
      quickCss = css;
    };
  };
  missingTheme = home {programs.millennium.conditions.Toggle = "yes";};
  localConfig = import ../modules/home/local-config.nix {inherit (pkgs) lib;};
  rejects = settings: let
    value = localConfig {news.NotifyAvailableGames = "0";} settings;
  in
    !(builtins.tryEval (builtins.deepSeq value true)).success;
  preset = "steam-nix/preferences.json";
in {
  docs = pkgs.runCommand "steam-nix-docs-check" {nativeBuildInputs = [python pkgs.nix];} ''
    export HOME="$TMPDIR"
    python3 ${../tests/docs.py} ${docs}
    touch "$out"
  '';
  theme = pkgs.runCommand "theme-install-check" {nativeBuildInputs = [python];} ''
    PYTHONPATH=${../pkgs/preferences} python3 ${../tests/theme_install.py}
    touch "$out"
  '';
  preferences =
    pkgs.runCommand "steam-preferences-check" {
      nativeBuildInputs = [
        helper
        python
      ];
    } ''
      python3 ${../tests/preferences.py} ${preferences.xdg.configFile.${preset}.source}
      touch "$out"
    '';

  modules =
    assert rejects {NEWS.notifyavailablegames = true;};
    assert rejects {news = "invalid";};
    assert rejects {UserLocalConfigStore.test = 2;};
    assert rejects {Invalid = [1 2];};
    assert !inactive.config.programs.steam.enable;
    assert !vanilla.config.programs.steam.millennium.enable;
    assert vanilla.config.programs.steam.package.pname == vanilla.pkgs.steam.pname;
    assert !(builtins.hasAttr "millennium/quick.css" steamOnly.xdg.configFile);
    assert (builtins.fromJSON steamOnly.xdg.configFile.${preset}.text).millennium == {};
    assert host.config.programs.steam.enable;
    assert host.config.programs.steam.package.pname == host.pkgs.steamWithMillennium.pname;
    assert !(builtins.hasAttr preset disabled.xdg.configFile);
    assert custom.programs.millennium.enable;
    assert (builtins.fromJSON custom.xdg.configFile.${preset}.text).steam.Custom.value == "ok";
    assert (builtins.fromJSON enabled.xdg.configFile.${preset}.text).millennium.theme == null;
    assert (builtins.fromJSON preferences.xdg.configFile.${preset}.text).millennium.theme == "abcdefghijklmnopqrst";
    assert !(builtins.hasAttr "millennium/quick.css" enabled.xdg.configFile);
    assert !(builtins.hasAttr cssPath enabled.xdg.dataFile);
    assert !(builtins.hasAttr "millennium/config.json" enabled.xdg.configFile);
    assert !(builtins.tryEval missingTheme.home.activationPackage.drvPath).success;
    assert styled.programs.millennium.enable;
    assert styled.xdg.dataFile.${cssPath}.text == css;
    assert styled.xdg.configFile."millennium/quick.css".text == cssImport;
    assert !(builtins.hasAttr cssPath noCss.xdg.dataFile);
    assert !(builtins.hasAttr "millennium/quick.css" noCss.xdg.configFile);
      pkgs.runCommand "steam-nix-modules" {} ''
        touch "$out"
      '';

  repository =
    pkgs.runCommand "steam-nix-repository" {
      nativeBuildInputs = [formatter] ++ linters;
    } ''
      export HOME="$TMPDIR"
      cp -R --no-preserve=mode ${../.} source
      cd source
      fmt --ci --walk filesystem --tree-root .
      deadnix --fail .
      statix check .
      shellcheck scripts/*.sh
      actionlint .github/workflows/*.yml
      touch "$out"
    '';
}
