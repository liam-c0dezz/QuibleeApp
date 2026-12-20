#!/usr/bin/env bash
# Build and unit-test a pure-Swift package (Foundation only) on Linux using the
# official Swift toolchain image: `swift build` then `swift test`.
# Usage: test-core.sh [PACKAGE_DIR]   (default: /home/user/quiblee-ios/QuibleeCore)
# Exits non-zero if the build or any test fails. Build output lands in
# PACKAGE_DIR/.build (created as root, as the container runs as root).
# Image: $SWIFT_IMAGE (default swift:6.0-noble). Requires a running Docker daemon.
set -uo pipefail

DEFAULT_PACKAGE_DIR="/home/user/quiblee-ios/QuibleeCore"
IMAGE="${SWIFT_IMAGE:-swift:6.0-noble}"
PACKAGE_ARG="${1:-$DEFAULT_PACKAGE_DIR}"

if [[ ! -f "$PACKAGE_ARG/Package.swift" ]]; then
  echo "test-core: no Package.swift in $PACKAGE_ARG" >&2
  exit 2
fi
PACKAGE_DIR="$(cd "$PACKAGE_ARG" && pwd)"

if ! docker info >/dev/null 2>&1; then
  echo "test-core: Docker daemon not reachable; start it with: nohup dockerd >/tmp/dockerd.log 2>&1 &" >&2
  exit 2
fi

echo "test-core: swift build in $PACKAGE_DIR"
docker run --rm -v "$PACKAGE_DIR":/pkg -w /pkg "$IMAGE" swift build 2>&1 || {
  echo "test-core: swift build FAILED" >&2
  exit 1
}

echo "test-core: swift test in $PACKAGE_DIR"
docker run --rm -v "$PACKAGE_DIR":/pkg -w /pkg "$IMAGE" swift test 2>&1 || {
  echo "test-core: swift test FAILED" >&2
  exit 1
}

echo "test-core: build and tests PASSED"
exit 0
