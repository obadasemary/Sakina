#!/usr/bin/env bash
set -euo pipefail

SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
OUTPUT="${1:?Usage: fetch_generate_appcast.sh <output file> [Package.resolved] [checksum file]}"
RESOLVED="${2:-$SCRIPTS/../../boringNotch.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved}"
CHECKSUM="${3:-$SCRIPTS/sparkle.sha256}"

VERSION="$(python3 - "$RESOLVED" <<'PY'
import json
import sys

pins = json.load(open(sys.argv[1], encoding="utf-8"))["pins"]
print(next(pin["state"]["version"] for pin in pins if pin["identity"] == "sparkle"))
PY
)"
ARCHIVE="Sparkle-$VERSION.tar.xz"

read -r SHA256 NAME < "$CHECKSUM" || true
if [[ "$NAME" != "$ARCHIVE" || ! "$SHA256" =~ ^[0-9a-f]{64}$ ]]; then
  echo "The app uses Sparkle $VERSION, but $(basename "$CHECKSUM") has no checksum for $ARCHIVE. See docs/release.md." >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

curl -sSL --fail --retry 3 --retry-delay 5 -o "$WORK/$ARCHIVE" \
  "https://github.com/sparkle-project/Sparkle/releases/download/$VERSION/$ARCHIVE"
echo "$SHA256  $WORK/$ARCHIVE" | shasum -a 256 -c - >&2

tar -xJf "$WORK/$ARCHIVE" -C "$WORK" ./bin/generate_appcast
install -m 0755 "$WORK/bin/generate_appcast" "$OUTPUT"
echo "Ready: $OUTPUT from Sparkle $VERSION"
