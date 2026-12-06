#!/bin/bash
set -e
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source ./envsetup.sh

./merge-and-make-config.sh
./dtb-build.sh

cd "$KERNEL_SRC"

echo "Compiling Kernel with all modules built-in..."
make -j20 -L ARCH=arm64 CROSS_COMPILE=$CROSS_COMPILE Image
echo "--------kernel build success--------"

IMAGE="$KERNEL_SRC/arch/arm64/boot/Image"

fiptool update --nt-fw "$IMAGE" "$FIP_TARGET"
echo "------------Kernel in FIP updated---------------"
du -h --apparent-size "$IMAGE"
du -h --apparent-size "$FIP_TARGET"
