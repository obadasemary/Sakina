#!/usr/bin/env bash
set -euo pipefail

OLD_FEED_URL="https://obadasemary.github.io/sakina/appcast.xml"
LAST_BUILD_USING_IT=277
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

NEWEST=0
if curl --fail --silent --show-error --location --retry 5 --retry-all-errors --retry-delay 5 \
  -o "$WORK/old.xml" "$OLD_FEED_URL"; then
  NEWEST="$(python3 "$SCRIPTS/feed.py" newest "$WORK/old.xml")" || NEWEST=0
fi
if [[ "$NEWEST" -le "$LAST_BUILD_USING_IT" ]]; then
  echo "error: Sakina 0.1.0 to 0.1.4 cannot find this update." >&2
  echo "$OLD_FEED_URL offers build $NEWEST, but it must offer one after $LAST_BUILD_USING_IT." >&2
  echo "The release itself is fine. Follow \"The old feed address\" in docs/release.md, then re-run this job." >&2
  exit 1
fi
echo "$OLD_FEED_URL offers build $NEWEST, which reads the feed at its new address"
