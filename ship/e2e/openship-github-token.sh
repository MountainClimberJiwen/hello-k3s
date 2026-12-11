#!/bin/bash
# Give the Openship instance a GitHub token from the clipboard so `openship git publish`
# can open pull requests on hello-k3s. Needs a fine-grained token limited to this repo with
# Contents and Pull requests set to Read and write. Instance administrators only.
# The token goes to the CLI on stdin; it is never printed.
set -euo pipefail
pbpaste | "$(dirname "$0")/openship" github token -
