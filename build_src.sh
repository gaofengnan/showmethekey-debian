#!/bin/bash
set -euo pipefail

showmethekey_VERSION=$1
BUILD_VERSION=$2

if [ -z "$showmethekey_VERSION" ] || [ -z "$BUILD_VERSION" ]; then
    echo "Usage: $0 <showmethekey_version> <build_version>"
    echo "Example: $0 1.22.0 1"
    exit 1
fi

PACKAGE_NAME="showmethekey"
ORIG_TARBALL="${PACKAGE_NAME}_${showmethekey_VERSION}.orig.tar.gz"
BUILD_DIR="${PACKAGE_NAME}-${showmethekey_VERSION}"

echo "Creating the source package for showmethekey ${showmethekey_VERSION}-${BUILD_VERSION}..."

# A rebuild of an upstream version already released here (a +N build bump)
# must ship the very same orig tarball: the pool holds one per upstream
# version and reprepro refuses a different one, and nothing guarantees the
# archive download is byte-identical next time. Reuse the earlier release's copy.
if [ ! -f "$ORIG_TARBALL" ]; then
    for ((b = BUILD_VERSION - 1; b >= 1; b--)); do
        if wget -q "https://github.com/gaofengnan/showmethekey-debian/releases/download/${showmethekey_VERSION}%2B${b}/${ORIG_TARBALL}" -O "$ORIG_TARBALL"; then
            echo "  Reusing $ORIG_TARBALL from release ${showmethekey_VERSION}+${b}"
            break
        fi
        rm -f "$ORIG_TARBALL"
    done
fi

# Download upstream source tarball (shared .orig.tar.gz across all distributions)
if [ ! -f "$ORIG_TARBALL" ]; then
    echo "Downloading upstream source from GitHub..."
    wget -q "https://github.com/AlynxZhou/showmethekey/archive/refs/tags/v${showmethekey_VERSION}.tar.gz" -O "$ORIG_TARBALL"
    echo "  Downloaded $ORIG_TARBALL"
else
    echo "  Using existing $ORIG_TARBALL"
fi

build_source_package() {
    local FULL_VERSION="${showmethekey_VERSION}-${BUILD_VERSION}~gaofn"

    echo "  Building source package ${FULL_VERSION}..."

    # Clean and recreate build directory from orig tarball
    # GitHub archives extract as showmethekey-<ver>/, which is BUILD_DIR
    rm -rf "$BUILD_DIR"
    tar -xf "$ORIG_TARBALL"
    if [ ! -f "$BUILD_DIR/meson.build" ]; then
        echo "❌ Unexpected orig tarball layout: $BUILD_DIR/meson.build not found"
        exit 1
    fi

    # Copy Debian packaging directory
    cp -r debian "$BUILD_DIR/"

    # Generate the changelog (overwrites placeholder)
    cat > "$BUILD_DIR/debian/changelog" << EOF2
showmethekey (${FULL_VERSION}) stable; urgency=medium

  * New upstream release ${showmethekey_VERSION}.

 -- Fengnan Gao <gao.fengnan@gmail.com>  $(date -R)
EOF2

    # Build source package (.dsc + .debian.tar.xz); reuses existing .orig.tar.gz
    dpkg-source -b "$BUILD_DIR"

    rm -rf "$BUILD_DIR"
    echo "    ${FULL_VERSION}"
}

echo ""
# One source package for every suite, as with the binaries (see build_debian.sh).
build_source_package

echo ""
echo "Source packages created successfully!"
echo ""
echo "Generated files:"
ls -la "${PACKAGE_NAME}_"*.dsc "${PACKAGE_NAME}_"*.orig.tar.gz "${PACKAGE_NAME}_"*.debian.tar.xz 2>/dev/null || true
