#!/bin/sh
set -e

if [ ! -f /etc/alpine-release ]; then
    echo "Error: You're not running in chroot."
    exit 1
fi

# 1. Configure Services (rc-update)
for s in dmesg sysfs mdev devfs localmount hwclock hostname; do
    rc-update add $s sysinit
done

# procfs modules sysctl urandom lo machine-id
for s in syslog sysctl bootmisc loopback; do
    rc-update add $s boot
done

for s in crond net-online iwd; do
    rc-update add $s default
done

# Add our services to default runlevel
ln -sf /etc/init.d/ota-updater /etc/runlevels/default/ota-updater
ln -sf /etc/init.d/time-get /etc/runlevels/default/time-get

for s in killprocs mount-ro; do
    rc-update add $s shutdown
done

# Set timezone
ln -sf /usr/share/zoneinfo/UTC /etc/localtime

# Configure User
# Root password comes from the build environment (never hard-code it)
: "${ROOT_PASSWORD:?ROOT_PASSWORD is not set}"
echo "root:$ROOT_PASSWORD" | chpasswd

# Ensure root login on ttySTM0
if [ -f /etc/securetty ]; then
    if ! grep -q "ttySTM0" /etc/securetty; then
        echo "ttySTM0" >> /etc/securetty
    fi
else
    echo "ttySTM0" > /etc/securetty
fi

# Verify agetty exists for serial console
if [ ! -x /sbin/agetty ]; then
    echo "Error: /sbin/agetty not found. Serial console login will fail."
    # We don't exit here to avoid breaking build if user intends to fix later, 
    # but we warn loudly.
    echo "WARNING: /sbin/agetty MISSING!"
fi
