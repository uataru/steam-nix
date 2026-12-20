# steam-nix

[![Check](https://github.com/uataru/steam-nix/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/uataru/steam-nix/actions/workflows/check.yml)
[![Options](https://img.shields.io/badge/docs-options-15798b)](https://uataru.github.io/steam-nix/)
[![License](https://img.shields.io/badge/license-MIT-35649b)](LICENSE)

Configure Steam on x86_64-linux with NixOS and Home Manager. Set shortcuts,
per-game launch options and other client preferences. Optionally add
[Millennium](https://github.com/SteamClientHomebrew/Millennium) and install a
[Steam Homebrew theme](https://steambrew.app/themes) by ID.

## Installation

Add the default branch to your flake and pass `inputs` to NixOS through
`specialArgs`. The host must allow the unfree Steam package.

```nix
inputs.steam-nix = {
  url = "github:uataru/steam-nix";
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.home-manager.follows = "home-manager";
};
```

With Home Manager already integrated into NixOS, start with plain Steam.

```nix
{inputs, ...}: {
  imports = [inputs.steam-nix.nixosModules.default];
  programs.steam.enable = true;

  home-manager.sharedModules = [
    inputs.steam-nix.homeManagerModules.default
    {programs.steam.preferences.startupNews = false;}
  ];
}
```

The NixOS module supplies the Steam package and launcher. Omit a separate
`programs.steam.package` definition. Home Manager writes each user's preset.
Move the example preference into the user's home module to configure just
one user.

| Setup           | NixOS                                      | Home Manager                                  |
| --------------- | ------------------------------------------ | --------------------------------------------- |
| Steam           | `programs.steam.enable = true;`            | Set any Steam preferences                     |
| With Millennium | `programs.steam.millennium.enable = true;` | Optionally set `programs.millennium.settings` |
| With a theme    | `programs.steam.millennium.enable = true;` | Set `programs.millennium.theme` to a theme ID |

Enabling Millennium also enables Steam. The plain Steam launcher skips
Millennium settings and theme downloads, even with an older preset present.

[Browse all options](https://uataru.github.io/steam-nix/) or run `just docs`
and open `result-docs/index.html`. The offline page includes types, defaults
and copyable examples. Press `/` to search.

## Themes

Copy a 20-character ID from the theme page. The example uses
[SpaceTheme](https://steambrew.app/theme/zQndv1rI0FXLh3QTRgOL).
Omit `programs.millennium.theme` to leave theme selection alone.

At Steam startup the launcher resolves the ID through Steam Homebrew and
downloads the advertised GitHub archive. Choose a theme you trust. Themes
can run JavaScript in Steam. The launcher checks the repository and writes
Millennium's `metadata.json` into the writable theme directory under
`$XDG_DATA_HOME/Steam/millennium/themes`. A matching local theme is reused.
An unrelated directory or symlink is left alone. Remove any previous Home
Manager theme declaration when migrating. A failed download leaves Steam
available and retries at the next full startup.

The launcher remembers each successful ID lookup under
`$XDG_STATE_HOME/steam-nix/themes` (default
`~/.local/state/steam-nix/themes`). Later starts use this local
mapping. If you uninstall the theme in Millennium, the launcher respects
the removal. Delete the corresponding `<ID>.json` mapping to reinstall it.

### CSS overrides

Enable `programs.steam.millennium.enable` on the NixOS host, then set
`programs.millennium.quickCss` in Home Manager. No theme ID is required.
This example hides the two parts of the SpaceTheme label beside the Steam icon.

```nix
programs.millennium.quickCss = ''
  :root .SteamButton::after,
  :root .RootMenuButton:nth-of-type(1)::after {
    content: none !important;
  }
'';
```

#### Find a Steam UI selector

Search the [Steam UI class map](https://uataru.github.io/steam-nix/#class-map)
by name or paste a generated class from Steam's inspector. The same lookup
works offline in `result-docs/index.html` after `just docs`.

- Copy the **left-hand selector** with its original capitalization. For
  example, `.SteamButton:hover` targets the Steam button on hover. Millennium
  leaves attribute selectors such as `[class~="SteamButton"]` unchanged.
- Check the **right-hand classes** for other matches. A name such as
  `.PlayButton` can expand to several classes via `:is()`. Add a parent
  selector from the inspected UI to limit the rule to one area.
- Unknown names stay literal. The reference shows the map bundled with
  this project's pinned Millennium version. Your host's `nixpkgs` may
  supply a different version.

#### Organize overrides

As the stylesheet grows, split it by UI area. Home Manager joins
`quickCss` definitions from separate modules with newlines. To control
the order explicitly, read the files together in one definition.

```nix
programs.millennium.quickCss = builtins.concatStringsSep "\n" [
  (builtins.readFile ./menu.css)
  (builtins.readFile ./library.css)
];
```

Home Manager writes the combined CSS to
`$XDG_DATA_HOME/Steam/millennium/themes/steam-nix.css` and imports it from
`$XDG_CONFIG_HOME/millennium/quick.css` through
`https://millennium.host/v1/themes/steam-nix.css`. This lets Millennium's
local theme loader remap selectors at load time. The files on disk keep
the original names. Rules apply across themes and survive theme updates.
Leave `quickCss` unset to use Millennium's editor.

After applying the configuration, fully exit and restart Steam. If a
selector stops matching after a Steam update, look for
`theme class remapper` in Millennium's log. If the table is out of date,
update the host's Millennium package once a compatible map is available.

## Steam preferences

Use both modules for launch-time preferences. Home Manager writes a small
preset. The NixOS launcher applies it before Steam starts. For example, put
this in the Home Manager configuration.

```nix
{
  programs.steam.preferences = {
    overlayShortcut = "Alt+O";
    screenshotShortcut = "Alt+S";
    performanceMonitorShortcut = "Alt+F";
    performanceMonitorDetail = 3;
    startupNews = false;
  };

  programs.millennium = {
    theme = "zQndv1rI0FXLh3QTRgOL";
    conditions."News button" = "yes";
  };
}
```

Only declared fields are managed. Steam keeps control of the writable VDF
and JSON files. Changes made in the UI to a managed field last until the
next full Steam start. Remove its declaration to stop managing that field.
Steam and Millennium settings are applied independently. If one file is
unreadable, the launcher reports the error and still processes the other.
Before replacing an existing file, the launcher saves a separate `.bak`
copy beside it. Unchanged files generate no backups.

On a new machine, sign in once, exit Steam and launch it again. When multiple
accounts exist, set `programs.steam.preferences.account` to the numeric
userdata directory name as a string. Without a selection the launcher skips
account-specific preferences. The theme is shared across accounts.

## Other Steam and Millennium fields

To configure an arbitrary field in `userdata/<account>/config/localconfig.vdf`,
copy its nesting below `UserLocalConfigStore` into `programs.steam.localConfig`.
For example, set launch options for app 730 alongside a Millennium preference.

```nix
{
  programs.steam.localConfig.Software.Valve.Steam.apps."730".LaunchOptions = "-novid";
  programs.millennium.settings.misc.hasShownWelcomeModal = true;
}
```

- **Steam** accepts nested sections, strings, integers and booleans. Integers
  become strings and booleans become `"1"` or `"0"`. Use a string for any
  other scalar format. Field names are case-insensitive. Assign a field
  once across `localConfig` and `preferences`. If a target is ambiguous due
  to duplicate keys, the launcher leaves the file untouched.
- **Millennium** merges `settings` into `config.json` recursively and replaces
  declared arrays as a whole. A nonempty object enables the module. Explicit
  settings override update defaults. The selected theme and declared
  conditions take precedence over the same fields in `settings`.

Check the key names against your installed client. This mechanism only
writes these two files and cannot configure server-side account settings.
It does not validate game-specific arguments or third-party theme options.
Keep passwords and other secrets out of the generated preset in the Nix store.

## Updates

Use **Steam → Millennium → Updates** to apply theme updates. The theme
version lives on each machine and may differ between hosts. Switching
NixOS generations leaves installed themes in place.

The host's `nixpkgs` input supplies Millennium. Enabling the Home Manager
module disables Millennium's own update checks. Setting a theme ID enables
the shared theme and plugin update check. You can override these defaults
in `programs.millennium.settings.general`.

Run `nix flake update steam-nix` in the host flake to update the modules.

## Development

Use `dev` for development and merge tested changes into `main` for users.
The [workflow](.github/workflows/check.yml) checks pushes and pull requests
to either branch. To publish the option reference, select **GitHub Actions**
in **Settings → Pages**, then run **Check** on `main`. Subsequent successful
pushes to `main` update the site. Run `just docs-serve` in the development
shell to preview it locally, or pass a port with `just docs-serve 9000`.

Enter `nix develop` or run `direnv allow` once after reviewing `.envrc`
with the direnv shell hook enabled. Both load the same flake shell with
Python and vdf, curl, procps, Git, jq, just, formatters and linters.
The checks build the option reference and run the tests without contacting Steam.

| Command           | Purpose                                                      |
| ----------------- | ------------------------------------------------------------ |
| `just docs-serve` | Preview the site at `http://127.0.0.1:8000/steam-nix/`       |
| `just docs`       | Generate the searchable option reference in `result-docs/`   |
| `just fmt`        | Format tracked files with treefmt                            |
| `just build`      | Build the launcher helper and print the store path           |
| `just check`      | Test modules, preferences, installation, formatting and lint |
| `just update`     | Refresh all inputs and run checks                            |

## License

[MIT](LICENSE) covers steam-nix. Steam, Millennium and installed themes
have their own licenses.
