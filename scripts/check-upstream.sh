#!/usr/bin/env bash
# Compare this app with the official eufy-sdk bridge app, and test the patch against it.
#
#   check-upstream.sh check    If the official app has a newer version than build.yaml pins: apply the
#                              patches (patches/*.patch, in order) to that version's bridge source, run the
#                              bridge's tests, build the app image on it, and update this repo's files (app
#                              folder + patches/).
#                              Does nothing when already up to date.
#   check-upstream.sh verify   Do the same tests and build for the version already pinned, changing no
#                              files. Run on every push, so a hand edit can't break the app unnoticed.
#
# Writes status=uptodate|updated|verified, official=<app version> and bridge=<bridge version> to
# $GITHUB_OUTPUT when set. Exits non-zero when the patch doesn't apply, a test fails or the build fails.
# Needs: git, curl, node 24 + npm, python3, docker.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
APP=$ROOT/eufy_sdk_bridge_patched
PATCHES=$ROOT/patches
RAW=https://raw.githubusercontent.com/mega-yfue/ha-eufy-sdk-addon
BRIDGE_GIT=https://github.com/mega-yfue/ha-eufy-sdk-bridge.git
IMAGE=ghcr.io/mega-yfue/addon-eufy-sdk-bridge
MODE=${1:-check}
WORK=$ROOT/work
rm -rf "$WORK" && mkdir -p "$WORK"

out() { echo "$1=$2"; if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "$1=$2" >> "$GITHUB_OUTPUT"; fi; }
yaml_val() { sed -n "s/^ *$1: *\"\{0,1\}\([^\"]*\)\"\{0,1\} *$/\1/p" "$2" | head -1; }

pinned=$(sed -n "s|.*${IMAGE}:\([^ ]*\).*|\1|p" "$APP/build.yaml" | head -1)
pinned_bridge=$(yaml_val BRIDGE_VERSION "$APP/build.yaml")

case "$MODE" in
  check)
    curl -fsSL "$RAW/main/eufy_sdk_bridge/config.yaml" -o "$WORK/config.yaml"
    curl -fsSL "$RAW/main/eufy_sdk_bridge/build.yaml" -o "$WORK/build.yaml"
    official=$(yaml_val version "$WORK/config.yaml")
    bridge=$(sed -n 's|.*ha-eufy-sdk-bridge:\([^ ]*\).*|\1|p' "$WORK/build.yaml" | head -1)
    out official "$official"
    out bridge "$bridge"
    if [ "$official" = "$pinned" ]; then
      echo "Up to date: the official app is $official, and this app is built on it."
      out status uptodate
      exit 0
    fi
    echo "The official app moved from $pinned to $official (bridge $bridge)."
    ;;
  verify)
    official=$pinned
    bridge=$pinned_bridge
    out official "$official"
    out bridge "$bridge"
    ;;
  *) echo "usage: $0 check|verify" >&2; exit 2 ;;
esac
[ -n "$official" ] && [ -n "$bridge" ] || { echo "couldn't read the official versions" >&2; exit 1; }

echo "::group::Apply the patches to bridge $bridge"
git clone -q --depth 1 --branch "$bridge" "$BRIDGE_GIT" "$WORK/bridge"
base=$(git -C "$WORK/bridge" rev-parse HEAD)
shopt -s nullglob
series=("$PATCHES"/*.patch)
[ ${#series[@]} -gt 0 ] || { echo "no patches in $PATCHES" >&2; exit 1; }
git -C "$WORK/bridge" -c user.name=ci -c user.email=ci@localhost am --3way --keep-cr "${series[@]}"
echo "::endgroup::"

echo "::group::Run the bridge's tests with the patch"
# Not all of the tests remove the temporary folders they make: they go in the work folder (emptied by every run).
mkdir -p "$WORK/tmp"
(cd "$WORK/bridge" && npm ci --no-audit --no-fund && TMPDIR="$WORK/tmp" npm test)
rm -rf "$WORK/tmp"
echo "::endgroup::"

if [ "$MODE" = check ]; then
  echo "::group::Update the app to $official"
  # The patches as they now apply to the new bridge (authors and messages kept from the originals).
  rm -f "$PATCHES"/*.patch
  git -C "$WORK/bridge" format-patch -q --no-signature -o "$PATCHES" "$base"..HEAD
  git -C "$WORK/bridge" diff "$base" HEAD -- . ':!test' > "$APP/runtime.patch"
  python3 "$ROOT/scripts/make-app-config.py" "$WORK/config.yaml" "$official" "$APP/config.yaml"
  for f in translations/en.yaml icon.png logo.png; do
    curl -fsSL "$RAW/main/eufy_sdk_bridge/$f" -o "$APP/$f"
  done
  sed -i.bak -E "s|(${IMAGE}:)[^ ]+|\1${official}|; s|(BRIDGE_VERSION: )\"[^\"]*\"|\1\"${bridge}\"|" "$APP/build.yaml"
  rm -f "$APP/build.yaml.bak"
  python3 - "$APP/CHANGELOG.md" "$official" "$bridge" <<'EOF'
import sys
path, official, bridge = sys.argv[1:]
s = open(path).read()
entry = (f"## {official}-audio.1\n\n- Rebuilt on the official eufy-sdk bridge app {official} (bridge {bridge}); "
         "the patch applied and the bridge's tests passed.\n\n")
head, _, rest = s.partition("## ")
open(path, "w").write(head + entry + "## " + rest)
EOF
  echo "::endgroup::"
fi

echo "::group::Build the app image on $IMAGE:$official"
docker build --pull --build-arg "BUILD_FROM=$IMAGE:$official" -t eufy-sdk-bridge-patched:test "$APP"
docker run --rm --entrypoint sh eufy-sdk-bridge-patched:test -c \
  'test -f /app/src/talkback-route.mjs && test -f /app/src/station-events.mjs && grep -q talkAllow /app/src/config.mjs && grep -q station-events /app/server.mjs && grep -q unknown_1131 /app/src/device-view.mjs && test -f /app/src/continuous.mjs && grep -q createContinuous /app/server.mjs && test -f /app/src/ptz-direct.mjs && grep -q sendDirectPtz /app/src/ws-server.mjs && test -f /app/src/playback-export.mjs && grep -q createExports /app/server.mjs && test -f /app/src/playback-stream.mjs && test -f /app/src/mpegts.mjs && grep -q createPlaybackStreams /app/server.mjs && grep -q createPlaybackSlots /app/src/continuous.mjs && grep -q claimForDownload /app/src/station-events.mjs && test -f /app/src/sealed-audio.mjs && grep -q installSealedAudioFix /app/src/client.mjs && grep -q sendSetPayload /app/src/station-events.mjs'
echo "::endgroup::"

out status "$([ "$MODE" = check ] && echo updated || echo verified)"
echo "OK: the patches apply to bridge $bridge, its tests pass, and the app builds on $IMAGE:$official."
