#!/bin/bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PACKAGE_PATH="${PACKAGE_PATH:-$SCRIPT_DIR/macOSApp}"
APP_NAME="${APP_NAME:-Aurum}"
BUNDLE_ID="${BUNDLE_ID:-com.rdsinteractive.aurum}"
TEAM_ID="${TEAM_ID:-6QSB7UUV7B}"
SIGN_IDENTITY="${SIGN_IDENTITY:-Apple Development: DMITRII RYBALKA (8U6N4X7SJ6)}"
CONFIGURATION="${CONFIGURATION:-release}"
DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-$SCRIPT_DIR/.build-macos}"
APP_PATH="$SCRIPT_DIR/$APP_NAME.app"
LOG_FILE="${LOG_FILE:-$SCRIPT_DIR/build_macos.log}"
BUILD_JOBS="${BUILD_JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 8)}"

timestamp() { date +"%Y-%m-%d %H:%M:%S"; }
log() { local message="$1"; printf '[%s] %s\n' "$(timestamp)" "$message" | tee -a "$LOG_FILE"; }
fail() { local message="$1"; log "❌ $message"; exit 1; }
require_cmd() { local cmd="$1"; command -v "$cmd" >/dev/null 2>&1 || fail "Command not found: $cmd"; }

START_TS="$(date +%s)"
on_error() {
    local exit_code="$1"
    local line_no="$2"
    log "❌ Script failed at line $line_no (exit code: $exit_code)."
    log "📄 Log: $LOG_FILE"
    exit "$exit_code"
}
finish() {
    local exit_code="$?"
    local elapsed="$(( $(date +%s) - START_TS ))"
    if [[ "$exit_code" -eq 0 ]]; then log "✅ Done in ${elapsed}s."; else log "❌ Failed after ${elapsed}s."; fi
}
trap 'on_error $? $LINENO' ERR
trap finish EXIT

LOG_FILE="${LOG_FILE:-$SCRIPT_DIR/build_macos.log}"
: > "$LOG_FILE"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export PATH="$DEVELOPER_DIR/usr/bin:$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

for command_name in swift codesign codesign_allocate plutil; do require_cmd "$command_name"; done

log "Building $APP_NAME ($BUNDLE_ID)"
swift build --package-path "$PACKAGE_PATH" -c "$CONFIGURATION" --jobs "$BUILD_JOBS" --build-path "$DERIVED_DATA_PATH"

EXECUTABLE="$DERIVED_DATA_PATH/$CONFIGURATION/$APP_NAME"
[[ -x "$EXECUTABLE" ]] || fail "Built executable not found: $EXECUTABLE"

rm -rf "$APP_PATH"
mkdir -p "$APP_PATH/Contents/MacOS" "$APP_PATH/Contents/Resources"
cp "$EXECUTABLE" "$APP_PATH/Contents/MacOS/$APP_NAME"

cat > "$APP_PATH/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleDisplayName</key><string>$APP_NAME</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>© 2026 RDS Interactive</string>
</dict></plist>
EOF

codesign --force --deep --options runtime --timestamp=none --sign "$SIGN_IDENTITY" \
    --identifier "$BUNDLE_ID" "$APP_PATH"
codesign --verify --deep --strict --verbose=2 "$APP_PATH"
TEAM_FROM_SIGNATURE="$(codesign -dv --verbose=4 "$APP_PATH" 2>&1 | sed -n 's/^TeamIdentifier=//p')"
[[ "$TEAM_FROM_SIGNATURE" == "$TEAM_ID" ]] || fail "Expected team $TEAM_ID, got $TEAM_FROM_SIGNATURE"
log "Signed $APP_PATH with team $TEAM_FROM_SIGNATURE"
