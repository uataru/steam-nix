set no-exit-message
set positional-arguments

[private]
default:
    @just --list --unsorted --list-heading $'steam-nix\n'

# Build the Steam preferences helper without creating a result link
build:
    @nix build --no-link --print-out-paths --no-update-lock-file .#default

# Build the standalone options reference
docs:
    @nix build --out-link result-docs --no-update-lock-file .#docs
    @echo "$PWD/result-docs/index.html"

# Preview the Pages site on localhost
docs-serve port="8000": docs
    @python3 scripts/preview.py "$1"

# Format the repository or selected paths
fmt *paths:
    @bash scripts/fmt.sh "$@"

# Verify packages, modules, formatting and automation
check:
    @nix flake check --no-update-lock-file

# Update all inputs or named inputs, then verify the result
update *inputs:
    @nix flake update "$@"
    @just check
