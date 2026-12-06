#!/bin/busybox.static sh

# ==============================================================================
# 1. Initial Environment Setup
# ==============================================================================

# Install busybox symlinks to /bin
/bin/busybox.static --install -s /bin
export PATH=/bin:/sbin:/usr/bin:/usr/sbin

# Mount essential filesystems
mount -t proc proc /proc
mount -t sysfs sysfs /sys
if mountpoint -q /dev; then
    echo "Initfs: /dev already mounted"
else
    mount -t devtmpfs devtmpfs /dev
fi
mkdir -p /dev/pts
mount -t devpts devpts /dev/pts

# The old root (mmcblk0p5) is now mounted at /$PUT_OLD
ROOT_DEV="/dev/mmcblk0p5"
echo "Initfs: Checking if root device $ROOT_DEV needs expansion..."
if [ -e "$ROOT_DEV" ]; then
    resize2fs "$ROOT_DEV"
else
    echo "Initfs Error: Can not find root device $ROOT_DEV"
    exec sh
fi

# ==============================================================================
# 2. Select and mount rootfs image
# ==============================================================================
echo "Initfs: Selecting rootfs image..."

# Find rootfs image (single digit 0-9)
# Select the smallest number (e.g. 0 before 1)
IMG=$(ls -1 /imgs/[0-9] 2>/dev/null | head -n 1)

if [ -z "$IMG" ]; then
    echo "Initfs Error: No rootfs image (0-9) found in /imgs!"
    exec sh
fi

echo "Initfs: Selected rootfs image: $IMG"

# Create mount point for new root
mkdir -p /new_root

# Function to mount image
mount_img() {
    mount -t erofs -o loop "$1" /new_root
}

# Try to mount selected image
mount_img "$IMG"

if [ $? -ne 0 ]; then
    echo "Initfs Error: Failed to mount $IMG"
    
    # Special handling for image "0"
    if [ "$(basename "$IMG")" = "0" ]; then
        echo "Initfs: Image 0 failed. Renaming to 'ng' and trying image 1..."
        mv "$IMG" /imgs/ng
        
        # Check if image 1 exists
        IMG_ONE="/imgs/1"
        if [ -f "$IMG_ONE" ]; then
             echo "Initfs: Found image 1. Attempting mount..."
             mount_img "$IMG_ONE"
             if [ $? -ne 0 ]; then
                 echo "Initfs Error: Failed to mount fallback image 1"
                 exec sh
             fi
             # Update IMG variable for reference
             IMG="$IMG_ONE"
        else
             echo "Initfs Error: Fallback image 1 not found!"
             exec sh
        fi
    else
        # For other images (1, 2, 3...), fail immediately
        exec sh
    fi
fi

# ==============================================================================
# 3. Check critical things in new rootfs
# ==============================================================================

PUT_OLD="underlay"
if [ ! -d "/new_root/$PUT_OLD" ]; then
    echo "Initfs Error: Failed to find $PUT_OLD in new rootfs"
    exec sh
fi

if [ "$(basename "$IMG")" = "0" ]; then
    umount /new_root
    rm -f /imgs/9 || true
    mv /imgs/8 /imgs/9 || true
    mv /imgs/7 /imgs/8 || true
    mv /imgs/6 /imgs/7 || true
    mv /imgs/5 /imgs/6 || true
    mv /imgs/4 /imgs/5 || true
    mv /imgs/3 /imgs/4 || true
    mv /imgs/2 /imgs/3 || true
    mv /imgs/1 /imgs/2 || true
    mv /imgs/0 /imgs/1 || true
    IMG='/imgs/1'
    mount_img "$IMG"
fi

# ==============================================================================
# 4. Setup persistent storage
# ==============================================================================

#etc/network
#etc/ssh
#var/lib/dhcpcd

# Setup persistent storage directories in workdata
PERSISTENT_PATHS="
root
var/log
"

for p in $PERSISTENT_PATHS; do
    src="/workdata/$p"
    dest="/new_root/$p"

    # Create source directory in workdata if it doesn't exist
    if [ ! -d "$src" ]; then
        echo "Initfs: Creating persistent storage $src"
        mkdir -p "$src"
    fi
    
    # Check if destination exists in rootfs
    if [ -d "$dest" ]; then
        echo "Initfs: Binding $src to $dest"
        mount --bind "$src" "$dest"
    else
        echo "Initfs Notice: Destination $dest missing in rootfs, skipping persistence"
    fi
done


# ==============================================================================
# 5. Switching to new root
# ==============================================================================

# Move virtual filesystems to new root
mount --move /proc /new_root/proc
mount --move /sys /new_root/sys
mount --move /dev /new_root/dev

echo "Initfs: Pivoting root to /new_root, old root at /$PUT_OLD"

# Make the current root private to avoid propagation issues during pivot
mount --make-rprivate /

cd /new_root
pivot_root . "$PUT_OLD"

# Protect the old root (underlay)
# Instead of moving it, we mount a read-only tmpfs over it to hide its contents.
# This prevents accidental modifications while keeping the mount active for bind-mounts.
echo "Initfs: Shadowing old root at /$PUT_OLD for protection..."
mount -t tmpfs -o ro,mode=555 tmpfs "/$PUT_OLD"

# Note: We do NOT unmount the old root because it contains the backing store.
# The tmpfs mount effectively hides the underlying mount point from simple view/access.

# Execute real init
# Redirect stdin/stdout/stderr to console to ensure we see errors
echo "Initfs: Executing /sbin/init..."
exec /sbin/init < /dev/console > /dev/console 2>&1
