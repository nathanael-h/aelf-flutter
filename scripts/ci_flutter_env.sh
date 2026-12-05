# Sourced by the jobs in .gitlab-ci.yml: `. scripts/ci_flutter_env.sh`
#
# Puts Flutter $FLUTTER_VERSION first on PATH, so the job scripts can call
# `flutter` and `dart` on both kinds of runner:
#
# - self-hosted Mac (Tart VM, image aelf-ios): Flutter comes from fvm, whose
#   cache already holds the usual version (docs/ci-macos-runner.md);
# - GitLab shared runners (Linux image ghcr.io/adrianjagielak/flutter): Flutter
#   is already on PATH, and there is no fvm. Nothing to do.
#
# Sourced, not executed: it must change the job shell's PATH.

: "${FLUTTER_VERSION:?FLUTTER_VERSION must be set (see .gitlab-ci.yml)}"

if command -v fvm >/dev/null 2>&1; then
  fvm use "$FLUTTER_VERSION" --force --skip-pub-get
  export PATH="$PWD/.fvm/flutter_sdk/bin:$PATH"
fi
flutter --version
