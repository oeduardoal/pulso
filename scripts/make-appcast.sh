#!/bin/bash
# Writes build/appcast.xml, the Sparkle feed for the in-app updater, for the DMG make-dmg.sh built.
# Run it after make-dmg.sh: the signature covers the final, stapled DMG.
#
# Usage: scripts/make-appcast.sh <version>
#
# Environment:
#   SPARKLE_ED_PRIVATE_KEY  The EdDSA private key. Without it, sign_update uses the key in the login keychain (account com.edew.pulso).
#   REPOSITORY              owner/name on GitHub (default oeduardoal/pulso)
set -euo pipefail

VERSION="${1:?usage: scripts/make-appcast.sh <version>}"
REPOSITORY="${REPOSITORY:-oeduardoal/pulso}"
cd "$(dirname "$0")/.."
DMG="build/Pulso-$VERSION.dmg"
APP="build/release/Build/Products/Release/Pulso.app"
SIGN_UPDATE="build/release/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update"
[[ -f "$DMG" && -d "$APP" ]] || { echo "No $DMG; run scripts/make-dmg.sh $VERSION first" >&2; exit 1; }

BUILD="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")"
if [[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
  ENCLOSURE="$(printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | "$SIGN_UPDATE" --ed-key-file - "$DMG")"
else
  ENCLOSURE="$("$SIGN_UPDATE" --account com.edew.pulso "$DMG")"
fi
[[ "$ENCLOSURE" == *sparkle:edSignature=* ]] || { echo "sign_update gave no signature" >&2; exit 1; }

# The changelog section as simple HTML for the update alert: headings, bullet points and links.
NOTES="$(awk -v version="$VERSION" '
  $0 ~ "^## \\[" version "\\]" { found = 1; next }
  found && /^## \[/ { exit }
  found && /^\[.*\]: / { next }
  found && /^### / { if (list) print "</ul>"; list = 0; sub(/^### /, ""); print "<h3>" $0 "</h3>"; next }
  found && /^- / { if (!list) print "<ul>"; list = 1; sub(/^- /, ""); print "<li>" $0 "</li>"; next }
  END { if (list) print "</ul>" }
' CHANGELOG.md | sed -E 's|\[([^]]+)\]\(([^)]+)\)|<a href="\2">\1</a>|g')"

cat > build/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Pulso</title>
    <item>
      <title>Pulso $VERSION</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>26.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>https://github.com/$REPOSITORY/releases/tag/v$VERSION</sparkle:fullReleaseNotesLink>
      <description><![CDATA[$NOTES]]></description>
      <enclosure url="https://github.com/$REPOSITORY/releases/download/v$VERSION/Pulso-$VERSION.dmg" type="application/octet-stream" $ENCLOSURE/>
    </item>
  </channel>
</rss>
XML
xmllint --noout build/appcast.xml
echo "==> Done: build/appcast.xml (Pulso $VERSION, build $BUILD)"
