#!/usr/bin/env bash
# Builds shadow-plugin/, the small C++ QML module that gives the flyout and
# the OSD their shadow and the blur behind them, and copies it into Qt's own
# QML folder: the only one plasmashell searches without an environment
# variable. The widget works without it, just with neither.
#
# Standalone and idempotent like the other step scripts; install.sh runs it as
# step 4 of 4. When the installed copy is already identical it says so and
# exits 0 without asking for a password. The files are staged as the normal
# user first, so nothing in target/ ends up owned by root.
#
# A running Plasma keeps the old copy until it restarts.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
REPO_DIR="$(cd -- "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"
SOURCE_DIR="${REPO_DIR}/shadow-plugin"
BUILD_DIR="${CARGO_TARGET_DIR:-${REPO_DIR}/target}/shadow-plugin"
STAGE_DIR="${BUILD_DIR}/stage"

die() {
    echo "install-shadow-plugin: error: $*" >&2
    exit 1
}

command -v cmake >/dev/null 2>&1 || die "cmake not found on PATH (pacman -S cmake)"
[ -f "${SOURCE_DIR}/CMakeLists.txt" ] || die "${SOURCE_DIR}/CMakeLists.txt not found - this script must live in <repo>/scripts/"

echo "install-shadow-plugin: building..."
{ cmake -S "$SOURCE_DIR" -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release && cmake --build "$BUILD_DIR"; } \
    || die "build failed - see the output above. It needs a C++ compiler and the development files of Qt 6 Declarative and KWindowSystem (on Arch: base-devel; the rest comes with Plasma)"
rm -rf -- "$STAGE_DIR"
DESTDIR="$STAGE_DIR" cmake --install "$BUILD_DIR" >/dev/null || die "cmake --install into ${STAGE_DIR} failed"

# Where Qt's QML folder is differs between distributions; CMake knows.
staged_qmldir="$(find "$STAGE_DIR" -type f -name qmldir)"
[ -n "$staged_qmldir" ] || die "no qmldir in ${STAGE_DIR} after the build"
STAGED="$(dirname -- "$staged_qmldir")"
DEST_DIR="${STAGED#"$STAGE_DIR"}"

if command -v pacman >/dev/null 2>&1 && pacman -Qqo "${DEST_DIR}/qmldir" >/dev/null 2>&1; then
    die "${DEST_DIR} belongs to the package $(pacman -Qqo "${DEST_DIR}/qmldir") - remove that first"
fi

if diff -rq "$STAGED" "$DEST_DIR" >/dev/null 2>&1; then
    echo "install-shadow-plugin: done, ${DEST_DIR} already up to date, nothing to copy."
    exit 0
fi

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
    command -v sudo >/dev/null 2>&1 || die "${DEST_DIR} needs root and sudo is not available - run as root"
    SUDO="sudo"
    echo "install-shadow-plugin: ${DEST_DIR} needs root - sudo may prompt for your password."
fi

# install unlinks the old file first, so a running Plasma keeps its own copy.
$SUDO install -Dm0755 -t "$DEST_DIR" "$STAGED"/*.so \
    && $SUDO install -Dm0644 -t "$DEST_DIR" "$STAGED"/qmldir "$STAGED"/*.qmltypes \
    || die "install into ${DEST_DIR} failed (sudo denied or filesystem error) - re-run this script to retry"
diff -rq "$STAGED" "$DEST_DIR" || die "${DEST_DIR} does not match the build after install"

echo "install-shadow-plugin: done, installed to ${DEST_DIR}. Restart Plasma to load it."
