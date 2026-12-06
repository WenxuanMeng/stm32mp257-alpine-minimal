#!/bin/bash
set -e
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source ./envsetup.sh

$PROJECT_ROOT/kernel-build.sh

ALPINE_MIRROR="${ALPINE_MIRROR:-https://dl-cdn.alpinelinux.org/alpine/v3.23}"
mkdir -p "$OUTPUT_DIR/apk-cache"

# ==============================================================================
# 1. bake repository file
# ==============================================================================

sudo mkdir -p "$ROOTFS_DIR/etc/apk"
echo "$ALPINE_MIRROR/main" | sudo tee "$ROOTFS_DIR/etc/apk/repositories" > /dev/null
echo "$ALPINE_MIRROR/community" | sudo tee -a "$ROOTFS_DIR/etc/apk/repositories" > /dev/null

# ==============================================================================
# 2. Initialize Database
# ==============================================================================

if [ ! -f "$ROOTFS_DIR/lib/apk/db/installed" ]; then
    echo "Fresh install, Creating Alpine database..."
    sudo "$APK_STATIC" \
        --allow-untrusted \
        --arch aarch64 \
        --root "$ROOTFS_DIR" \
        --cache-dir "$OUTPUT_DIR/apk-cache" \
        --initdb \
        add
fi

# ==============================================================================
# 3. Sync world file
# ==============================================================================

if [ -f "configs/packages.list" ]; then
    echo "[Printing World File]"
    cut -d'#' -f1 configs/packages.list | tr -d '[:blank:]' | grep . | sudo tee "$ROOTFS_DIR/etc/apk/world"
    echo ""
else
    echo "Warning: configs/packages.list not found."
    exit 1
fi

# ==============================================================================
# 4. Install and Delete packages
# ==============================================================================

echo "Changing installed state with apk-fix..."
sudo "$APK_STATIC" \
    --allow-untrusted \
    --arch aarch64 \
    --root "$ROOTFS_DIR" \
    --repositories-file "$ROOTFS_DIR/etc/apk/repositories" \
    --cache-dir "$OUTPUT_DIR/apk-cache" \
    --cache-predownload \
    fix -d -u --directory-permissions

# ==============================================================================
# 5. Configure
# ==============================================================================

echo "Configuring OpenRC services and Users via Chroot..."

sudo rm -f --one-file-system "$ROOTFS_DIR"/etc/runlevels/sysinit/*
sudo rm -f --one-file-system "$ROOTFS_DIR"/etc/runlevels/boot/*
sudo rm -f --one-file-system "$ROOTFS_DIR"/etc/runlevels/nonetwork/*
sudo rm -f --one-file-system "$ROOTFS_DIR"/etc/runlevels/default/*
sudo rm -f --one-file-system "$ROOTFS_DIR"/etc/runlevels/shutdown/*

# Copy QEMU static to rootfs
sudo cp "$QEMU_STATIC" "$ROOTFS_DIR/usr/bin/"

# Copy configuration script to rootfs
sudo cp "$PROJECT_ROOT/setup_rootfs.sh" "$ROOTFS_DIR/setup_rootfs.sh"

# Execute chroot
echo "Entering chroot to configure..."
sudo ROOT_PASSWORD="${ROOT_PASSWORD:?set ROOT_PASSWORD at build time}" chroot "$ROOTFS_DIR" /bin/sh /setup_rootfs.sh

# Cleanup
sudo rm "$ROOTFS_DIR/setup_rootfs.sh"
sudo rm "$ROOTFS_DIR/usr/bin/$(basename "$QEMU_STATIC")"

# ==============================================================================
# 6. Removing temporary packages for build
# ==============================================================================

#echo "Removing temporary packages for build..."
#sudo "$APK_STATIC" \
#    --allow-untrusted \
#    --arch aarch64 \
#    --root "$ROOTFS_DIR" \
#    --repositories-file "$ROOTFS_DIR/etc/apk/repositories" \
#    --cache-dir "$OUTPUT_DIR/apk-cache" \
#    --cache-predownload \
#    del shadow

# ==============================================================================
# 7. Update local package cache
# ==============================================================================

echo "Updating local package cache ..."
sudo "$APK_STATIC" \
    --allow-untrusted \
    --arch aarch64 \
    --root "$ROOTFS_DIR" \
    --repositories-file "$ROOTFS_DIR/etc/apk/repositories" \
    --cache-dir "$OUTPUT_DIR/apk-cache" \
    cache clean

# ==============================================================================
# 8. Cleanup & Call additional scripts
# ==============================================================================
echo "Alpine rootfs build complete. Calling additional scripts..."

$PACK_SCRIPT
