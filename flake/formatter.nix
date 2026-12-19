{
  pkgs,
  formatters,
}:
pkgs.writeShellApplication {
  name = "fmt";
  runtimeInputs = formatters;
  text = ''exec treefmt "$@"'';
}
