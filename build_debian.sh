#!/bin/bash
# Builds the showmethekey .deb for one architecture from an upstream release.
#
# Upstream (AlynxZhou/showmethekey) tags releases but publishes no binaries,
# so it is compiled here, natively: amd64 on an amd64 host, arm64 on an arm64
# host (GitHub's ubuntu-24.04-arm runner).

showmethekey_VERSION=$1
BUILD_VERSION=$2
ARCH=${3:-amd64}

UPSTREAM_REPO="AlynxZhou/showmethekey"

if [ -z "$showmethekey_VERSION" ] || [ -z "$BUILD_VERSION" ]; then
    echo "Usage: $0 <showmethekey_version> <build_version> [architecture]"
    echo "Example: $0 1.22.0 1 amd64"
    echo "Supported architectures: amd64, arm64 (the host's own: the build is native)"
    exit 1
fi

# Runtime dependencies, measured with dpkg-shlibdeps on the binaries built in
# ubuntu:24.04 (glibc 2.34). The floor that matters is libadwaita: the UI uses
# AdwToolbarView (1.4) and, built against 1.5, the about dialog. bookworm
# (1.2) and jammy (1.1) can't run it, so the mirror leaves those suites out.
# pkexec runs the showmethekey-cli backend as root to read /dev/input; a
# gsettings backend stores the settings (what dh_installgsettings adds).
SHOWMETHEKEY_DEPENDS="libc6 (>= 2.34), libadwaita-1-0 (>= 1.5~beta), libgtk-4-1 (>= 4.0.0), libglib2.0-0t64 (>= 2.79.0) | libglib2.0-0 (>= 2.79.0), libcairo2 (>= 1.10.0), libpango-1.0-0 (>= 1.14.0), libpangocairo-1.0-0 (>= 1.14.0), libjson-glib-1.0-0 (>= 1.5.2), libx11-6, libxkbcommon0 (>= 0.5.0), libxkbregistry0 (>= 1.0.0), libinput10 (>= 0.15.0), libevdev2 (>= 0.9.1), libudev1 (>= 183), dconf-gsettings-backend | gsettings-backend, pkexec | policykit-1"

case "$ARCH" in
    amd64|arm64) ;;
    *)
        echo "❌ Unsupported architecture: $ARCH"
        echo "Supported architectures: amd64, arm64"
        exit 1
        ;;
esac

HOST_ARCH=$(dpkg --print-architecture 2>/dev/null || true)
if [ -z "$HOST_ARCH" ]; then
    case "$(uname -m)" in
        x86_64) HOST_ARCH=amd64 ;;
        aarch64) HOST_ARCH=arm64 ;;
        *) HOST_ARCH=$(uname -m) ;;
    esac
fi
if [ "$ARCH" != "$HOST_ARCH" ]; then
    echo "❌ $ARCH is compiled natively and this host is $HOST_ARCH"
    exit 1
fi

SRC_DIR="showmethekey-src"
rm -rf "$SRC_DIR"
mkdir -p "$SRC_DIR"
if ! wget -q "https://github.com/${UPSTREAM_REPO}/archive/refs/tags/v${showmethekey_VERSION}.tar.gz" -O "$SRC_DIR.tar.gz"; then
    echo "❌ Failed to download upstream source for v${showmethekey_VERSION}"
    exit 1
fi
tar -xzf "$SRC_DIR.tar.gz" -C "$SRC_DIR" --strip-components=1
rm -f "$SRC_DIR.tar.gz"
for f in meson.build LICENSE showmethekey-cli/main.c showmethekey-gtk/main.c dists/one.alynx.showmethekey.desktop.in; do
    if [ ! -e "$SRC_DIR/$f" ]; then
        echo "❌ Unexpected source layout: $SRC_DIR/$f not found"
        exit 1
    fi
done
MESON_VERSION=$(sed -n "s/^  version: '\(.*\)',$/\1/p" "$SRC_DIR/meson.build" | head -1)
if [ "$MESON_VERSION" != "$showmethekey_VERSION" ]; then
    echo "❌ meson.build at v${showmethekey_VERSION} says version '${MESON_VERSION}'"
    exit 1
fi

# One package for every suite, versioned <ver>-<build>~gaofn: the ~ keeps it
# below a distro's own build of the same version.
FULL_VERSION="$showmethekey_VERSION-${BUILD_VERSION}~gaofn_${ARCH}"
echo "🚀 Building showmethekey $FULL_VERSION"

if ! docker build . -t "showmethekey-$ARCH" \
    --build-arg showmethekey_VERSION="$showmethekey_VERSION" \
    --build-arg BUILD_VERSION="$BUILD_VERSION" \
    --build-arg FULL_VERSION="$FULL_VERSION" \
    --build-arg ARCH="$ARCH" \
    --build-arg SHOWMETHEKEY_SRC="$SRC_DIR" \
    --build-arg SHOWMETHEKEY_DEPENDS="$SHOWMETHEKEY_DEPENDS"; then
    echo "❌ Failed to build Docker image for $ARCH"
    exit 1
fi

id="$(docker create "showmethekey-$ARCH")"
if ! docker cp "$id:/showmethekey_$FULL_VERSION.deb" - > "./showmethekey_$FULL_VERSION.deb"; then
    echo "❌ Failed to extract .deb package for $ARCH"
    exit 1
fi
docker rm "$id" >/dev/null || true

if ! tar -xf "./showmethekey_$FULL_VERSION.deb"; then
    echo "❌ Failed to extract .deb contents for $ARCH"
    exit 1
fi

rm -rf "$SRC_DIR"
echo "✅ Successfully built showmethekey_$FULL_VERSION.deb"
