#!/bin/bash
# Log the Openship CLI in with the token currently on the clipboard
# (copied from Settings -> API tokens). The token goes straight to the CLI on stdin;
# it is never printed or written anywhere except the CLI's own ~/.openship/config.json.
set -euo pipefail
pbpaste | "$(dirname "$0")/openship" login \
  --api-url "${OPENSHIP_URL:-http://openship.ship.localhost:18080}" --token-file -
