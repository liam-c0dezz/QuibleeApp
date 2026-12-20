#!/usr/bin/env bash
# Syntax-check every .swift file under a directory (default: project root)
# with the official Swift toolchain image, in parse-only mode:
#   swiftc -frontend -parse <files...>
# Parse-only does not resolve imports or types, so SwiftUI/Foundation are not
# needed on Linux. Prints "relative/path.swift:LINE: message" per problem and
# exits 1 if any problem is found, 2 if the check itself could not run, 0 if clean.
#
# Requires a running Docker daemon. Image: $SWIFT_IMAGE (default swift:6.0-noble).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
IMAGE="${SWIFT_IMAGE:-swift:6.0-noble}"

if [[ ! -d "${1:-$PROJECT_ROOT}" ]]; then
  echo "check-swift: not a directory: ${1:-$PROJECT_ROOT}" >&2
  exit 2
fi
TARGET="$(cd "${1:-$PROJECT_ROOT}" && pwd)"

if ! docker info >/dev/null 2>&1; then
  echo "check-swift: Docker daemon not reachable; start it with: nohup dockerd >/tmp/dockerd.log 2>&1 &" >&2
  exit 2
fi

# Runs inside the container. Lists .swift files (skipping build and tool dirs)
# and parses them all. Output lines look like ./Path/File.swift:3:5: error: ...
CONTAINER_CMD='
set -o pipefail
files=$(find . -name "*.swift" -not -path "*/.build/*" -not -path "*/.git/*" -not -path "*/.tools/*" -not -path "*/node_modules/*")
if [ -z "$files" ]; then echo "__NO_FILES__"; exit 0; fi
printf "%s\n" "$files" | xargs -d "\n" swiftc -frontend -parse -diagnostic-style llvm 2>&1
'

RAW_OUTPUT="$(docker run --rm -v "$TARGET":/src -w /src "$IMAGE" bash -c "$CONTAINER_CMD")"
RC=$?

if [[ "$RAW_OUTPUT" == "__NO_FILES__" ]]; then
  echo "check-swift: no .swift files under $TARGET" >&2
  exit 0
fi

# Keep only error diagnostics, strip the leading ./ and the :col, and reformat.
PROBLEMS="$(printf '%s\n' "$RAW_OUTPUT" \
  | grep -E '^\./.*:[0-9]+:[0-9]+: error: ' \
  | sed -E 's#^\./##; s#^([^:]+):([0-9]+):[0-9]+: error: #\1:\2: #')"

if [[ -n "$PROBLEMS" ]]; then
  printf '%s\n' "$PROBLEMS"
  echo "check-swift: $(printf '%s\n' "$PROBLEMS" | wc -l) problem(s) found" >&2
  exit 1
fi

if [[ $RC -ne 0 ]]; then
  # Non-zero exit without a parsed error line: the toolchain itself failed.
  printf '%s\n' "$RAW_OUTPUT" | tail -20 >&2
  echo "check-swift: swiftc exited $RC without a file:line diagnostic" >&2
  exit 2
fi

echo "check-swift: OK ($TARGET)"
exit 0
