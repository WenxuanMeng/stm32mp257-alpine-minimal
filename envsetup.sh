#!/bin/bash
export PROJECT_ROOT="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"

# Toolchain path (override from the environment)
export TOOLCHAIN_LINUX_DIR="${TOOLCHAIN_LINUX_DIR:-/opt/arm-gnu-toolchain-15.2.rel1-x86_64-aarch64-none-linux-gnu}"

# Kernel source path is 
export KERNEL_SRC="${PROJECT_ROOT}/linux-6.6-stm32mp-r3"

# Build paths
export OUTPUT_DIR="${PROJECT_ROOT}/output"
export ROOTFS_DIR="${PROJECT_ROOT}/rootfs"
export OVERLAY_DIR="${PROJECT_ROOT}/overlay"

# Tools
export TOOLS_DIR="${PROJECT_ROOT}/tools"
export APK_STATIC="${PROJECT_ROOT}/tools/apk.static"
export QEMU_STATIC="/usr/bin/qemu-aarch64-static"

# Build args
export CROSS_COMPILE="${TOOLCHAIN_LINUX_DIR}/bin/aarch64-none-linux-gnu-"
export ARCH=arm64
export MAKEFLAGS="-j20"

export PACK_SCRIPT="${PROJECT_ROOT}/pack-erofs.sh"

# Board device tree name (without .dts), placed in arch/arm64/boot/dts/st/ of the kernel tree
export BOARD_NAME="${BOARD_NAME:-<your-board>}"

# FIP image that gets the kernel and DTB injected with fiptool
export FIP_TARGET="${FIP_TARGET:-$OUTPUT_DIR/fip.bin}"
