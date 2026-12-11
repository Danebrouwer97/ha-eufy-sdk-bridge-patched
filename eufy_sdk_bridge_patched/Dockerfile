# The official eufy-sdk bridge app image, plus runtime.patch (push-to-talk, door event recordings, the
# deviceStatus name, the indoor camera's recordings, playback, range downloads and streaming; see README.md). The official image already has the bridge in /app and the app's /run.sh as its command; this only
# patches /app. If the patch no longer applies to a newer base, the build fails and the installed version keeps
# running, so an update can't silently drop a feature.
ARG BUILD_FROM=ghcr.io/mega-yfue/addon-eufy-sdk-bridge:0.9.0
FROM ${BUILD_FROM}

COPY runtime.patch /tmp/
RUN apk add --no-cache --virtual .patch-deps patch \
 && cd /app \
 && patch -p1 --forward --no-backup-if-mismatch < /tmp/runtime.patch \
 && for f in server.mjs src/config.mjs src/http-routes.mjs src/talkback-route.mjs src/station-events.mjs src/device-view.mjs src/continuous.mjs src/ws-server.mjs src/ptz-direct.mjs src/playback-export.mjs src/playback-stream.mjs src/mpegts.mjs; do node --check "$f"; done \
 && apk del .patch-deps \
 && rm /tmp/runtime.patch

LABEL \
    org.opencontainers.image.title="Home Assistant app: eufy-sdk bridge (patched)" \
    org.opencontainers.image.description="The official eufy-sdk bridge with local push-to-talk, door event recordings and indoor camera recordings patches."
