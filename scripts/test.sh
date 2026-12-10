#!/usr/bin/env bash
# Runs the engine, rules, storage and text tests on macOS, without a simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
swift test "$@"
