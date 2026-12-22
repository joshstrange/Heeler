#!/bin/sh
# Re-brand this checkout to Josh's own App ID so it can be signed by the
# GrubBux LLC team and installed beside the official TestFlight app.
# Idempotent: safe to re-run after a rebase that took upstream's version of a
# file. Only identifiers Apple ties to a team are changed; keychain service
# names, logger subsystems and task identifiers stay as upstream has them.
set -eu
# HEELER_ROOT: update.sh runs a saved copy of this script mid-rebase, when the
# checked-out copy may be an older one.
cd "${HEELER_ROOT:-$(dirname "$0")/../..}"

TEAM=6TVZ6QN944                      # GrubBux LLC
OLD=dev.bybee.heeler
NEW=com.joshstrange.heeler
NAME="Heeler J"                      # home-screen name, to tell it from TestFlight's
RELAY=https://heeler-apns.joshstrange.com   # relay/wrangler.josh.toml; signs for $NEW

# Signing.xcconfig: team and the bundle ID every target's ID derives from.
sed -i '' \
  -e "s/^DEVELOPMENT_TEAM = .*/DEVELOPMENT_TEAM = $TEAM/" \
  -e "s/^HEELER_BUNDLE_ID = .*/HEELER_BUNDLE_ID = $NEW/" \
  Configs/Signing.xcconfig

# project.yml: display name.
sed -i '' \
  -e "s/INFOPLIST_KEY_CFBundleDisplayName: Heeler\$/INFOPLIST_KEY_CFBundleDisplayName: $NAME/" \
  project.yml

# Entitlements and the one Swift constant that names the app group.
for f in Sources/Heeler/Heeler.entitlements \
         Sources/HeelerNotificationService/HeelerNotificationService.entitlements \
         Sources/HeelerWidgets/HeelerWidgets.entitlements \
         Packages/HeelerKit/Sources/HeelerExtensionCore/NotificationCore/NotificationKeyStore.swift; do
  sed -i '' "s/group\.$OLD\.shared/group.$NEW.shared/" "$f"
done

# Default Push Relay. The app writes this into each Host's notify.json, so the
# Host Helper follows it; the official relay can only sign for upstream's ID.
sed -i '' -E "s#(static let productionBaseURLString = )\"[^\"]*\"#\\1\"$RELAY\"#" \
  Packages/HeelerKit/Sources/HeelerCore/Notifications/NotificationRelayEndpoint.swift

# Fail loudly if upstream moved something this script expects to change.
left=$(grep -nE "9VM4RM39R3|PRODUCT_BUNDLE_IDENTIFIER: $OLD|group\.$OLD" project.yml Configs/Signing.xcconfig \
  Sources/*/*.entitlements Packages/HeelerKit/Sources/HeelerExtensionCore/NotificationCore/NotificationKeyStore.swift || true)
if [ -n "$left" ]; then
  echo "apply-identity: still names the upstream identity:" >&2
  echo "$left" >&2
  exit 1
fi
grep -qx "DEVELOPMENT_TEAM = $TEAM" Configs/Signing.xcconfig || { echo "apply-identity: team not set" >&2; exit 1; }
grep -qx "HEELER_BUNDLE_ID = $NEW" Configs/Signing.xcconfig || { echo "apply-identity: bundle ID not set" >&2; exit 1; }
grep -q "CFBundleDisplayName: $NAME" project.yml || { echo "apply-identity: display name not set" >&2; exit 1; }
grep -q "productionBaseURLString = \"$RELAY\"" Packages/HeelerKit/Sources/HeelerCore/Notifications/NotificationRelayEndpoint.swift \
  || { echo "apply-identity: relay default not set" >&2; exit 1; }
echo "apply-identity: $NEW on team $TEAM"
