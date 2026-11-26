#!/usr/bin/env bash
# Build the firmware locally in Docker. Output goes to ./firmware/
#
#   ./build-local.sh               build all targets from build.yaml
#   ./build-local.sh corne_left    build only matching targets
#   ./build-local.sh --update      re-fetch ZMK/Zephyr (pull latest main)
#   ./build-local.sh --pristine    clean rebuild
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=corne-zmk-builder
VOLUME=corne-zmk-workspace

docker build -q -t "$IMAGE" . >/dev/null

tty=(); [ -t 1 ] && tty=(-it)
docker run --rm "${tty[@]}" \
    -v "$PWD:/zmk-config" \
    -v "$VOLUME:/workspace" \
    -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
    "$IMAGE" "$@"
