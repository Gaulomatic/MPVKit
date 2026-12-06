#!/bin/bash
#
# resign.sh - re-signs a macOS app bundle and all code nested in it, inside out, with one identity.
#
# After you replace a framework in an app (for example Libmpv.framework, see RELINKING.md), the
# app's signature is broken. Re-signing only the replaced framework and the app is not enough:
# under the Hardened Runtime, library validation requires every library loaded into the process
# (Sparkle.framework included) to carry the same Team ID as the app. This script therefore
# re-signs everything:
#
#   1. Sparkle's nested code, in the order Sparkle documents: Installer.xpc, Downloader.xpc
#      (entitlements preserved), Autoupdate, Updater.app, then Sparkle.framework itself;
#   2. every other framework in Contents/Frameworks;
#   3. the app itself, keeping its entitlements (and, for a real identity, its flags);
#   4. a strict deep verification; the script exits 0 only when it passes.
#
# Identity "-" signs ad hoc. Ad hoc signatures carry no Team ID, so library validation would
# reject the frameworks under the Hardened Runtime: ad hoc signing therefore omits the Hardened
# Runtime (no `-o runtime`). Any other identity keeps the Hardened Runtime.

set -euo pipefail

usage() {
    cat <<EOF
Usage: $(basename "$0") <App.app> <identity|->

Re-signs <App.app> and all code nested in it with <identity>, inside out, then verifies it
with 'codesign --verify --strict --deep'.

Arguments:
  <App.app>    The app bundle to re-sign (changed in place).
  <identity>   A code signing identity as codesign accepts it (name or SHA-1 hash, see
               'security find-identity -p codesigning -v'), signed with the Hardened Runtime;
               or "-" to sign ad hoc, without the Hardened Runtime.
EOF
}

die() {
    echo "error: $*" >&2
    exit 1
}

if [ $# -eq 1 ] && { [ "$1" = "-h" ] || [ "$1" = "--help" ]; }; then
    usage
    exit 0
fi
if [ $# -ne 2 ]; then
    usage >&2
    exit 1
fi

APP="${1%/}"
IDENTITY="$2"
[ -d "$APP/Contents" ] || die "not an app bundle: $APP"

# The app keeps its entitlements. Its designated requirement is not preserved: the old one names
# the original signing certificate, which the new signature cannot satisfy, so codesign derives a
# new one. Its flags are preserved only for a real identity: an ad hoc signature must drop the
# Hardened Runtime flag the original signature carries.
if [ "$IDENTITY" = "-" ]; then
    SIGN=(codesign --force --sign -)
    APP_METADATA="entitlements"
else
    SIGN=(codesign --force --sign "$IDENTITY" --options runtime)
    APP_METADATA="entitlements,flags"
fi

# Signs one path if it exists; extra arguments go to codesign before the path.
sign() {
    local path="${*: -1}"
    if [ -e "$path" ]; then
        echo "==> signing ${path#"$APP"/}"
        "${SIGN[@]}" "$@"
    fi
}

FRAMEWORKS="$APP/Contents/Frameworks"
SPARKLE="$FRAMEWORKS/Sparkle.framework"

# 1. Sparkle, inside out (https://sparkle-project.org/documentation/sandboxing/#code-signing).
sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
sign "$SPARKLE/Versions/B/Autoupdate"
sign "$SPARKLE/Versions/B/Updater.app"
sign "$SPARKLE"

# 2. Every other framework.
for framework in "$FRAMEWORKS"/*.framework; do
    [ -d "$framework" ] || continue
    [ "$framework" = "$SPARKLE" ] && continue
    sign "$framework"
done

# 3. The app.
sign --preserve-metadata="$APP_METADATA" "$APP"

# 4. Verify.
echo "==> verifying"
codesign --verify --strict --deep --verbose=2 "$APP"
