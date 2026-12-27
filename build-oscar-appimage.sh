#!/usr/bin/env bash
# Build OSCAR as an x86_64 AppImage in an Ubuntu 22.04 container.
# Host requirement: Podman or Docker. No host Qt development packages required.
# Usage: ./build-oscar-appimage.sh (automatically selects the latest stable GitLab version tag)
# Options: REF=<branch or tag> QT_VERSION=<x.y.z>
set -Eeuo pipefail

REPO=${REPO:-https://gitlab.com/CrimsonNape/oscar-sql.git}
REF=${REF:-auto}
GITLAB_PROJECT_ID=${GITLAB_PROJECT_ID:-CrimsonNape%2Foscar-sql}
QT_VERSION=${QT_VERSION:-6.10.1}

if [[ "${1:-}" != "--inside" ]]; then
    engine=$(command -v podman || command -v docker) || {
        echo "Install Podman or Docker first." >&2
        exit 1
    }

    build_dir="${OSCAR_BUILD_ROOT:-$HOME/src/oscar-build}/appimage"
    mkdir -p "$build_dir"
    cp -- "$(readlink -f -- "$0")" "$build_dir/build.sh"

    exec "$engine" run --rm \
        -v "$build_dir:/work:Z" \
        -e REPO="$REPO" \
        -e REF="$REF" \
        -e GITLAB_PROJECT_ID="$GITLAB_PROJECT_ID" \
        -e QT_VERSION="$QT_VERSION" \
        docker.io/library/ubuntu:22.04 \
        bash /work/build.sh --inside
fi

WORK=${WORK:-/work}
cd "$WORK"
export DEBIAN_FRONTEND=noninteractive
export LANG=C.UTF-8
export LC_ALL=C.UTF-8

# Install a known build environment and the matching Qt SDK inside the container.
apt-get update
apt-get install -y --no-install-recommends \
    build-essential git curl ca-certificates file pkg-config python3-venv \
    libgl1-mesa-dev libegl1-mesa-dev libglu1-mesa-dev \
    libx11-dev libx11-xcb-dev libxkbcommon-dev libxkbcommon-x11-0 \
    libxcb-cursor0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 \
    libxcb-randr0 libxcb-render-util0 libxcb-shape0 libxcb-sync1 \
    libxcb-xfixes0 libxcb-xinerama0 libxcb-xkb1 \
    libfontconfig1 libfreetype6 libcups2 libdbus-1-3 libglib2.0-0 \
    zlib1g-dev libudev-dev librsvg2-bin

# This project publishes versioned Git tags, but its GitLab Releases API is
# empty. Query repository tags instead, then choose the highest stable
# MAJOR.MINOR.PATCH tag. Alpha/beta/rc tags are deliberately excluded.
# Set REF=<branch-or-tag> to bypass automatic version detection.
if [[ "$REF" == "auto" ]]; then
    echo "Checking GitLab repository tags for the latest stable OSCAR release..."
    TAGS_API_URL="https://gitlab.com/api/v4/projects/${GITLAB_PROJECT_ID}/repository/tags"
    tags_file=$(mktemp)
    page=1

    while :; do
        response=$(curl -fsSL --retry 3 --retry-delay 2 \
            "${TAGS_API_URL}?per_page=100&order_by=version&sort=desc&page=${page}") || {
            rm -f -- "$tags_file"
            echo "ERROR: Could not retrieve OSCAR tags from GitLab." >&2
            exit 1
        }

        python3 -c '''
import json, re, sys
items = json.load(sys.stdin)
if not isinstance(items, list):
    raise SystemExit("GitLab returned an unexpected tags response")
pattern = re.compile(r"v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\Z")
for item in items:
    tag = item.get("name", "")
    match = pattern.fullmatch(tag)
    if match:
        print(".".join(match.groups()) + "\t" + tag)
''' <<< "$response" >> "$tags_file"

        count=$(python3 -c '''import json,sys; print(len(json.load(sys.stdin)))''' <<< "$response")
        if (( count < 100 )); then
            break
        fi
        page=$((page + 1))
    done

    REF=$(python3 -c '''
import sys
candidates = []
for line in sys.stdin:
    line = line.rstrip("\n")
    if not line:
        continue
    version, tag = line.split("\t", 1)
    candidates.append((tuple(int(part) for part in version.split(".")), tag))
if candidates:
    print(max(candidates, key=lambda item: item[0])[1])
''' < "$tags_file")
    rm -f -- "$tags_file"

    if [[ -z "$REF" ]]; then
        echo "ERROR: GitLab contains no stable OSCAR tag in MAJOR.MINOR.PATCH format." >&2
        exit 1
    fi
    echo "Latest stable OSCAR release tag: $REF"
fi

echo "Building OSCAR source ref: $REF"

python3 -m venv /opt/aqt
/opt/aqt/bin/pip install --disable-pip-version-check -q aqtinstall
/opt/aqt/bin/aqt install-qt linux desktop "$QT_VERSION" linux_gcc_64 \
    -m qtserialport qtconnectivity -O /opt/qt

QT_DIR="/opt/qt/$QT_VERSION/gcc_64"
[[ -x "$QT_DIR/bin/qmake" ]] || {
    echo "Qt qmake was not installed at $QT_DIR/bin/qmake" >&2
    exit 1
}

# OSCAR uses SQLite. Keep Qt's SQLite SQL driver and remove every other
# optional SQL driver: they can require client libraries (Firebird, Oracle,
# MySQL, PostgreSQL, ODBC, DB2, etc.) that are neither used by OSCAR nor
# appropriate to bundle. Keeping only QSQLite also prevents linuxdeploy's
# Qt plugin scanner from failing on an unrelated optional driver.
SQL_DRIVER_DIR="$QT_DIR/plugins/sqldrivers"
[[ -f "$SQL_DRIVER_DIR/libqsqlite.so" ]] || {
    echo "Qt's SQLite SQL driver is missing: $SQL_DRIVER_DIR/libqsqlite.so" >&2
    exit 1
}
for driver in "$SQL_DRIVER_DIR"/libqsql*.so; do
    [[ -e "$driver" ]] || continue
    if [[ "$(basename -- "$driver")" != "libqsqlite.so" ]]; then
        echo "Removing unused Qt SQL driver: $(basename -- "$driver")"
        rm -f -- "$driver"
    fi
done

export QMAKE="$QT_DIR/bin/qmake"
export LD_LIBRARY_PATH="$QT_DIR/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Clone once, then refresh the chosen branch/tag on every build.
if [[ ! -d src/.git ]]; then
    rm -rf src
    git clone "$REPO" src
fi
git config --global --add safe.directory "$WORK/src"
git -C src remote set-url origin "$REPO"
git -C src fetch --prune --tags origin
if git -C src show-ref --verify --quiet "refs/remotes/origin/$REF"; then
    git -C src checkout --force -B "$REF" "origin/$REF"
else
    git -C src checkout --force --detach "$REF"
fi

# The upstream project promotes compiler warnings to errors. Retain the
# original build-script workaround for toolchain/Qt warning differences.
sed -i -E 's/-Werror([[:space:]]|$)/\1/g' src/oscar/oscar.pro

# Remove all prior objects so this is unambiguously a clean Release build.
rm -rf build
mkdir -p build
(
    cd build
    # qmake uses whichever of debug/release appears last in CONFIG.
    "$QMAKE" CONFIG-=debug CONFIG+=release ../src/OSCAR_QT.pro
    make -j"$(nproc)"
)

# Assemble the AppDir. OSCAR expects Html and Translations beside its binary.
rm -rf AppDir
mkdir -p AppDir/usr/bin
cp build/oscar/OSCAR20 AppDir/usr/bin/
cp -r build/oscar/Html build/oscar/Translations AppDir/usr/bin/

# The upstream desktop file contains an absolute icon path; AppImage expects
# the icon's desktop-file name instead.
sed 's|^Icon=.*|Icon=OSCAR20|' \
    src/Building/Linux/OSCAR20.desktop > OSCAR20.desktop

for tool in linuxdeploy linuxdeploy-plugin-qt; do
    appimage="$tool-x86_64.AppImage"
    if [[ ! -x "$appimage" ]]; then
        curl -fL --retry 3 -o "$appimage" \
            "https://github.com/linuxdeploy/$tool/releases/download/continuous/$appimage"
        chmod +x "$appimage"
    fi
done

# AppImage requires a root-level raster icon matching Icon=OSCAR20.
rsvg-convert --width=256 --height=256 \
    --output=AppDir/OSCAR20.png src/Building/Linux/OSCAR20.svg

export APPIMAGE_EXTRACT_AND_RUN=1  # The container does not provide FUSE.
APP_VERSION=$(git -C src describe --tags --always HEAD)
APP_VERSION="${APP_VERSION#v}"
export LDAI_OUTPUT="OSCAR-${APP_VERSION}-x86_64.AppImage"
# The workspace survives between container runs; remove any previous output so
# a failed packaging run cannot be mistaken for a successful old AppImage.
rm -f -- "$LDAI_OUTPUT"
./linuxdeploy-x86_64.AppImage --appdir AppDir \
    --desktop-file OSCAR20.desktop \
    --icon-file src/Building/Linux/OSCAR20.svg \
    --plugin qt --output appimage

[[ -s "$LDAI_OUTPUT" ]] || {
    echo "linuxdeploy did not create $LDAI_OUTPUT" >&2
    exit 1
}
chmod +x "$LDAI_OUTPUT"
echo "Done: $WORK/$LDAI_OUTPUT"
