#!/bin/bash
set -e
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source ./envsetup.sh

mkdir -p "$OUTPUT_DIR"
EROFS_IMG="$OUTPUT_DIR/rootfs.erofs"

if [ -f "$EROFS_IMG" ]; then
    rm "$EROFS_IMG"
fi

echo "[pack-erofs] Preparing source directory..."

# Use a temporary directory for overlayfs mount
# We place it in OUTPUT_DIR to ensure it's on the same filesystem if that matters (though tmpfs is often used for /tmp)
# Using mktemp ensures uniqueness
WORK_BASE=$(mktemp -d -p "$OUTPUT_DIR" erofs-build.XXXXXX)
UPPER_DIR="$WORK_BASE/upper"
WORK_DIR="$WORK_BASE/work"
MOUNT_POINT="$WORK_BASE/mnt"

mkdir -p "$UPPER_DIR" "$WORK_DIR" "$MOUNT_POINT"

# Resolve absolute paths for overlayfs
ABS_ROOTFS_DIR=$(realpath "$ROOTFS_DIR")

# Mount overlayfs
# lowerdir: The original rootfs (read-only)
# upperdir: Where changes (our overlay/) will be written
# workdir: Required by overlayfs
sudo mount -t overlay overlay -o lowerdir="$ABS_ROOTFS_DIR",upperdir="$UPPER_DIR",workdir="$WORK_DIR" "$MOUNT_POINT"

# Apply the overlay/ directory contents
if [ -d "overlay" ]; then
    echo "[pack-erofs] Applying overlay directory..."
    # Copy overlay files into the mount point (which lands in upperdir)
    # Ensure they are owned by uid 0
    sudo rsync -a --chown=0:0 overlay/ "$MOUNT_POINT/"
fi

echo "[pack-erofs] Creating EROFS image with deflate compression..."
# Create EROFS filesystem
sudo mkfs.erofs -z deflate "$EROFS_IMG" "$MOUNT_POINT"
# sudo tar -cvpJf $TAR_IMG -C $MOUNT_POINT .

# Cleanup
sudo umount "$MOUNT_POINT"
sudo rm -rf --one-file-system "$WORK_BASE"

# Fix ownership of the output file
sudo chown $(id -u):$(id -g) "$EROFS_IMG"

echo "[pack-erofs] EROFS image created: $EROFS_IMG"

# Check filesystem
if command -v fsck.erofs >/dev/null 2>&1; then
    echo "[pack-erofs] Checking filesystem integrity..."
    fsck.erofs --extract "$EROFS_IMG"
else
    echo "[pack-erofs] Warning: fsck.erofs not found, skipping check."
fi

sudo du -hs "$ROOTFS_DIR"
du -h --apparent-size "$EROFS_IMG"

echo "[pack-erofs] Calling additional scripts..."

$PROJECT_ROOT/initfs-build.sh