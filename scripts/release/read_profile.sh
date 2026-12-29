#!/usr/bin/env bash
set -euo pipefail

PROFILE="${1:?Usage: read_profile.sh <profile to write> <signing certificate>}"
CERTIFICATE="${2:?Signing certificate required}"
TEAM_ID="${TEAM_ID:-KM569NM77P}"
BUNDLE_ID="io.github.obadasemary.sakina"
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"

if [[ "${GITHUB_EVENT_NAME:?}" == workflow_dispatch && "${TRIAL_WITH_FOCUS:-}" != true ]]; then
  echo "ADHAN_FOCUS=no"
  exit 0
fi

[[ -n "${PROVISIONING_PROFILE_BASE64:-}" ]] || {
  echo "::error::The repository secret PROVISIONING_PROFILE_BASE64 is missing. See docs/release.md." >&2
  exit 1
}
printf '%s' "$PROVISIONING_PROFILE_BASE64" | base64 --decode > "$PROFILE" 2>/dev/null || {
  echo "::error::PROVISIONING_PROFILE_BASE64 is not valid base64. See docs/release.md." >&2
  exit 1
}
python3 "$SCRIPTS/provisioning.py" profile "$PROFILE" "$CERTIFICATE" "$TEAM_ID" "$BUNDLE_ID" >&2 || {
  echo "::error::The Focus profile does not fit this release. See docs/release.md." >&2
  exit 1
}
echo "ADHAN_FOCUS=yes"
echo "PROVISIONING_PROFILE=$PROFILE"
