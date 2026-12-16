#!/usr/bin/env bash
# Build the SONOFF Dongle Plus MG24 OpenThread RCP firmware with NabuCasa/silabs-firmware-builder.
# Needs git and Docker. Output: ./artifacts/*.gbl
set -euo pipefail

BUILDER_REPO=https://github.com/NabuCasa/silabs-firmware-builder
BUILDER_COMMIT=${BUILDER_COMMIT:-dc4bdba54a8ed1bdcb255e0e19dd7577a12317c7}
BUILDER_IMAGE=${BUILDER_IMAGE:-ghcr.io/nabucasa/silabs-firmware-builder@sha256:aaeedf3cceb95dc15a9d3333093e76957ef20d06f94d3f7b23d5bd88d337a85d}
MANIFEST=sonoff_pmg24_openthread_rcp.yaml

here=$(cd "$(dirname "$0")" && pwd)

# Reproducible builds: the image embeds a build time (also shown by `ot-ctl rcp version`). The default is the
# time of the released, tested build, so ./build.sh reproduces it byte for byte. Override with
# BUILD_TIMESTAMP=YYYYMMDDHHmmss (UTC) when building something new.
BUILD_TIMESTAMP=${BUILD_TIMESTAMP:-20261216213617}

work="$here/.builder"

if [ ! -d "$work/.git" ]; then
    git clone --quiet "$BUILDER_REPO" "$work"
fi
git -C "$work" fetch --quiet origin "$BUILDER_COMMIT"
git -C "$work" checkout --quiet "$BUILDER_COMMIT"

mkdir -p "$work/manifests/local"
cp "$here/manifests/$MANIFEST" "$work/manifests/local/"

# The builder runs as root, so clear its previous output with Docker rather than rm.
docker run --rm -v "$work:/repo" --entrypoint rm "$BUILDER_IMAGE" -rf /repo/artifacts

docker run --rm -v "$work:/repo" "$BUILDER_IMAGE" \
    --manifest "manifests/local/$MANIFEST" \
    --output gbl \
    --build-timestamp "$BUILD_TIMESTAMP" \
    --build-dir build \
    --output-dir artifacts

rm -rf "$here/artifacts"
mkdir -p "$here/artifacts"
cp "$work"/artifacts/*.gbl "$here/artifacts/"
echo "build timestamp: $BUILD_TIMESTAMP"
(cd "$here/artifacts" && sha256sum *.gbl)
