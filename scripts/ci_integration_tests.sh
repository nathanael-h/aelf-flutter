#!/usr/bin/env bash
#
# CI entry point for the integration suite: picks the desktop target the
# runner can drive, prepares it, then hands the files to
# scripts/run_integration_tests.sh.
#
# - macOS (self-hosted Mac, Tart VM): runs on the `macos` device. The VM has
#   no signing certificate, so the macOS app is signed ad hoc ("Sign to Run
#   Locally") through FLUTTER_XCODE_* build settings; the project files are
#   not touched.
# - Linux (GitLab shared runners): installs the GTK toolchain and runs on the
#   `linux` device under Xvfb.
#
# Usage: scripts/ci_integration_tests.sh <test files...>
# Expects Flutter on PATH (`. scripts/ci_flutter_env.sh` first).
set -euo pipefail

if [ "$#" -eq 0 ]; then
  echo "usage: $0 <integration test files...>" >&2
  exit 2
fi

case "$(uname -s)" in
  Darwin)
    # Flutter passes FLUTTER_XCODE_* variables to xcodebuild as build
    # settings, which override the project's.
    export FLUTTER_XCODE_CODE_SIGN_IDENTITY=- FLUTTER_XCODE_CODE_SIGN_STYLE=Manual \
      FLUTTER_XCODE_DEVELOPMENT_TEAM=
    exec scripts/run_integration_tests.sh macos "$@"
    ;;
  Linux)
    apt-get update -qq
    # lld is required and not pulled in by clang: Flutter's Linux build looks
    # for a linker in /usr/lib/llvm-18/bin, which only the lld package
    # populates (binutils' /usr/bin/ld is not found there).
    # dpkg prints ~1000 lines even with -qq; keep them out of the job log
    # unless the install fails.
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
      clang lld cmake ninja-build pkg-config libgtk-3-dev liblzma-dev \
      libstdc++-12-dev libsqlite3-dev xvfb > apt.log 2>&1 \
      || { cat apt.log; exit 1; }
    flutter config --enable-linux-desktop
    exec xvfb-run -a --server-args="-screen 0 1280x800x24" \
      scripts/run_integration_tests.sh linux "$@"
    ;;
  *)
    echo "Unsupported CI host: $(uname -s)" >&2
    exit 1
    ;;
esac
