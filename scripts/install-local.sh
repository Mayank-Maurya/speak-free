#!/usr/bin/env bash
# Builds Speak Free and installs it as "/Applications/Speak Free.app". The bundle ID and the
# MuesliDev data folder keep their first names so existing permissions and history carry over.
# Telemetry and upstream auto-update are off. A first install starts with
# scripts/flow-config.json; an existing config is never touched.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$(uname -m)" == arm64 ]] || { echo "This app needs an Apple Silicon Mac." >&2; exit 1; }
xcodebuild -version >/dev/null 2>&1 || { echo "Install Xcode from the App Store, open it once, then run this again." >&2; exit 1; }
xcrun metal --version >/dev/null 2>&1 || { echo "Apple's Metal compiler is missing. Run: xcodebuild -downloadComponent MetalToolchain" >&2; exit 1; }

# With an Apple Development certificate (free, Xcode > Settings > Accounts) macOS keeps the
# app's permissions between rebuilds. Without one it still works, but asks again after each rebuild.
IDENTITY="${MUESLI_SIGN_IDENTITY-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development: .*\)"/\1/p' | head -1)}"
INSTALL_DIR="${MUESLI_INSTALL_DIR:-/Applications}"
pkill -f '^/Applications/Speak Free.app/Contents/MacOS/Muesli$' || true
env MUESLI_APP_NAME=MuesliDev MUESLI_DISPLAY_NAME="Speak Free" MUESLI_APP_BUNDLE_NAME="Speak Free.app" MUESLI_BUILD_BADGE="" \
  MUESLI_BUNDLE_ID=com.muesli.dev MUESLI_SUPPORT_DIR_NAME=MuesliDev \
  MUESLI_SWIFTPM_SCRATCH_PATH="${MUESLI_SWIFTPM_SCRATCH_PATH:-$HOME/Library/Caches/muesli-spm/release}" \
  MUESLI_SPARKLE_FEED_URL="" MUESLI_SKIP_SIGN=1 MUESLI_SIGN_IDENTITY="$IDENTITY" \
  MUESLI_INSTALL_DIR="$INSTALL_DIR" MUESLI_ENTITLEMENTS="$ROOT/scripts/MuesliLocalOnly.entitlements" \
  "$ROOT/scripts/build_native_app.sh" release

CONFIG="$HOME/Library/Application Support/MuesliDev/config.json"
if [[ ! -e "$CONFIG" ]]; then
  mkdir -p "$(dirname "$CONFIG")"
  install -m 600 "$ROOT/scripts/flow-config.json" "$CONFIG"
fi
open "$INSTALL_DIR/Speak Free.app"
