#!/usr/bin/env bash

set -euo pipefail

# Resolve the formatter before it can edit files or consume --stdin.
# Avoid building missing dependencies from source during the offline attempt.
if formatter=$(nix formatter build --offline --max-jobs 0 --no-link --no-update-lock-file </dev/null); then
  export PRJ_ROOT="$PWD"
  exec "$formatter" "$@"
else
  status=$?
  ((status < 128)) || exit "$status"
fi

echo "Could not prepare the formatter offline. Retrying with normal Nix settings." >&2
exec nix fmt --no-update-lock-file -- "$@"
