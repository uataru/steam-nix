inputs @ {nixpkgs, ...}: let
  system = "x86_64-linux";
  pkgs = nixpkgs.legacyPackages.${system};
  helper = pkgs.callPackage ../pkgs/preferences {};
  formatters = with pkgs; [treefmt alejandra just prettier ruff shfmt taplo];
  linters = with pkgs; [actionlint shellcheck deadnix statix];
  python = pkgs.python3.withPackages (ps: [ps.vdf]);
  formatter = import ./formatter.nix {inherit pkgs formatters;};
  docs = import ../docs {
    inherit pkgs modules;
    steamEnable =
      (nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [];
      }).options.programs.steam.enable;
  };
  modules = {
    nixos = import ../modules/nixos;
    home = import ../modules/home;
  };
in {
  packages.${system} = {
    default = helper;
    inherit docs;
  };
  nixosModules.default = modules.nixos;
  homeManagerModules.default = modules.home;
  formatter.${system} = formatter;
  checks.${system} = import ./checks.nix {inherit inputs system pkgs helper formatter modules docs linters python;};

  devShells.${system}.default = pkgs.mkShellNoCC {
    packages = [formatter python pkgs.git pkgs.jq pkgs.curl pkgs.procps] ++ formatters ++ linters;
  };
}
