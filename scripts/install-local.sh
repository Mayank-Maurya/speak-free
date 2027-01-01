#!/usr/bin/env bash
# Builds this fork and installs it as /Applications/MuesliDev.app, signed with your
# own Apple Development certificate so macOS keeps its permissions between rebuilds.
# Telemetry and upstream auto-update are off.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IDENTITY="${MUESLI_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development: .*\)"/\1/p' | head -1)}"
[[ -n "$IDENTITY" ]] || { echo "No Apple Development certificate found. Add one in Xcode > Settings > Accounts." >&2; exit 1; }
pkill -f '^/Applications/MuesliDev.app/Contents/MacOS/Muesli$' || true
env MUESLI_APP_NAME=MuesliDev MUESLI_BUNDLE_ID=com.muesli.dev MUESLI_SUPPORT_DIR_NAME=MuesliDev \
  MUESLI_SWIFTPM_SCRATCH_PATH="$HOME/Library/Caches/muesli-spm/release" \
  MUESLI_SPARKLE_FEED_URL="" MUESLI_SKIP_SIGN=1 MUESLI_SIGN_IDENTITY="$IDENTITY" \
  MUESLI_ENTITLEMENTS="$ROOT/scripts/MuesliLocalOnly.entitlements" \
  "$ROOT/scripts/build_native_app.sh" release
open /Applications/MuesliDev.app
