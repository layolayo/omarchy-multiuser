#!/bin/bash
# Tier 2 UI preview helper: launches the multi-user greeter inside your
# current Wayland session in safe preview mode (does not talk to greetd).
# Press Escape at any time to close the preview cleanly.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if ! command -v quickshell >/dev/null 2>&1; then
  echo "preview-greeter: quickshell is not installed" >&2
  exit 1
fi

export OMARCHY_GREETER_PREVIEW=1
export OMARCHY_GREETER_USERS="${1:-matthew:alice:guest}"
export OMARCHY_GREETER_USER="${2:-matthew}"

echo "Launching multi-user greeter preview (users: $OMARCHY_GREETER_USERS)..."
echo "Use Up/Down or Left/Right (or click arrows) to switch users; press Esc to exit."

exec quickshell --path "$REPO_DIR/greeter/ui/greeter.qml"
