#!/usr/bin/env bash
# Builds the Android app and publishes it as a GitHub Release with a download link.
# Run from anywhere:  bash mobile/tool/publish_apk.sh            (test build, allows a local http:// server)
#                     bash mobile/tool/publish_apk.sh --release  (smaller, https:// servers only)
set -euo pipefail
cd "$(dirname "$0")/.."

MODE=debug
[ "${1:-}" = "--release" ] && MODE=release

for tool in flutter gh git; do
  command -v "$tool" >/dev/null || { echo "Please install $tool first."; exit 1; }
done
gh auth status >/dev/null || { echo "Run: gh auth login"; exit 1; }
git diff --quiet HEAD || { echo "Commit or undo your changes first."; exit 1; }

bash tool/setup_android.sh
flutter pub get
flutter test
flutter build apk "--$MODE"
cp "build/app/outputs/flutter-apk/app-$MODE.apk" build/hew-companion.apk

# The tag avoids the "v*" prefix so it does not also start the release workflow.
TAG="mvp-$(date +%Y%m%d-%H%M%S)"
gh release create "$TAG" build/hew-companion.apk --target "$(git rev-parse HEAD)" --latest \
  --title "HEW Companion MVP ($MODE build)" \
  --notes "Test build for trying the app. Demo only, not for clinical use."

REPO=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
echo
echo "Download link: https://github.com/$REPO/releases/latest/download/hew-companion.apk"
