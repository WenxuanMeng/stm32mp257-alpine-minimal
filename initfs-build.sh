#!/bin/bash
set -e
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source ./envsetup.sh

INITFS_SRC="initfs"
STAGING_DIR="output/initfs_staging"
SYS_IMG="output/rootfs.erofs"
OUTPUT_IMG="output/initfs.ext4"

echo "[initfs-build] Starting initfs build..."

# 计算 IMG_SIZE
if [ -f "$SYS_IMG" ]; then
    CUR_SIZE=$(stat -c%s "$SYS_IMG")
    IMG_SIZE="$(( CUR_SIZE + 16 * 1024 * 1024 ))"
else
    echo "No output image."
    exit 1
fi

# Prepare staging
if [ -d "$STAGING_DIR" ]; then
    # Need sudo to remove if it contains root-owned files from previous run
    sudo rm -rf "$STAGING_DIR"
fi
mkdir -p "$STAGING_DIR"

echo "[initfs-build] Copying initfs content to staging..."
cp -a "$INITFS_SRC"/* "$STAGING_DIR"/


# Ensure directory structure
mkdir -p "$STAGING_DIR/imgs"
mkdir -p "$STAGING_DIR/workdata"
mkdir -p "$STAGING_DIR/dev"
mkdir -p "$STAGING_DIR/proc"
mkdir -p "$STAGING_DIR/sys"

# 确保 init.sh 和 busybox.static 都存在
if [ ! -f "$STAGING_DIR/init.sh" ]; then
    echo "Error: init.sh missing in initfs!"
    exit 1
fi
chmod +x "$STAGING_DIR/init.sh"

if [ ! -f "$STAGING_DIR/bin/busybox.static" ]; then
    echo "Error: bin/busybox.static missing in initfs!"
    exit 1
fi
chmod +x "$STAGING_DIR/bin/busybox.static"

cp "$SYS_IMG" "$STAGING_DIR/imgs/1"


echo "[initfs-build] Creating init symlinks..."
# Link /sbin/init -> ../init.sh (standard for disk root)
mkdir -p "$STAGING_DIR/sbin"
ln -sf ../init.sh "$STAGING_DIR/sbin/init"

echo "[initfs-build] Setting root ownership in staging..."
sudo chown -R 0:0 "$STAGING_DIR"

echo "[initfs-build] Creating ext4 image ($IMG_SIZE)..."

if [ -f "$OUTPUT_IMG" ]; then
    sudo rm "$OUTPUT_IMG"
fi

# Create sparse file
fallocate -l $IMG_SIZE "$OUTPUT_IMG"

# Format and populate
sudo mkfs.ext4 -F -L initfs -d "$STAGING_DIR" "$OUTPUT_IMG"

# Fix image ownership
sudo chown $(id -u):$(id -g) "$OUTPUT_IMG"

echo "[initfs-build] Initfs image created: $OUTPUT_IMG"
fsck.ext4 -nv "$OUTPUT_IMG"
du -h --apparent-size "$OUTPUT_IMG"

# Cleanup staging
sudo rm -rf "$STAGING_DIR"
