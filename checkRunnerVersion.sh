#!/bin/bash
set -euo pipefail

# Check latest GitHub Actions Runner release version
curl -fsSI "https://github.com/actions/runner/releases/latest" \
  | grep -i "^location:" \
  | grep -Eo "[0-9]+\.[0-9]+\.[0-9]+" \
  | head -n1
