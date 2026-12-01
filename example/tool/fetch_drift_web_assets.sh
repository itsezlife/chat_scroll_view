#!/usr/bin/env bash
# Fetches the two files drift needs to open SQLite on the web into
# web/vendor/drift/: sqlite3.wasm (the sqlite3 package's WebAssembly build)
# and drift_worker.js (drift's prebuilt worker). The web app database opens
# through them (`WasmDatabase.open`); without them the web app fails to start
# at "Connect to database".
#
#   tool/fetch_drift_web_assets.sh
#
# Pinned: each file must match the Dart package the app compiles against
# (drift and sqlite3 in the workspace's pubspec.lock), or the worker and the
# page speak different protocols. A bump of either package edits the
# version here, runs this script, and commits the files; the example's
# drift_web_assets_test fails until the pins, the lock file and the files
# agree. The checksums are the release assets' as first fetched.
set -euo pipefail
cd "$(dirname "$0")/.."

DRIFT_VERSION=2.34.0
DRIFT_WORKER_SHA256=b8b9f88cdfa0582eedacf3b55f6133b7d9bea7c8e74d4dc019a380da9976a7a8
SQLITE3_VERSION=3.5.2
SQLITE3_WASM_SHA256=13d3f11d05b39ba0618a7115fb41640a5d48b6300f5d3f325f554b42bd6688a4

out=web/vendor/drift
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fetch() { # url, file, sha256
  curl -fsSL -o "$tmp/$2" "$1"
  echo "$3  $tmp/$2" | shasum -a 256 -c - >/dev/null || {
    echo "Checksum mismatch for $2 from $1" >&2
    exit 1
  }
  mv "$tmp/$2" "$out/$2"
  echo "$out/$2"
}

fetch "https://github.com/simolus3/drift/releases/download/drift-$DRIFT_VERSION/drift_worker.js" \
  drift_worker.js "$DRIFT_WORKER_SHA256"
fetch "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-$SQLITE3_VERSION/sqlite3.wasm" \
  sqlite3.wasm "$SQLITE3_WASM_SHA256"
