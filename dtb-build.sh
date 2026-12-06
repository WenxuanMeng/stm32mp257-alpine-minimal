#!/bin/bash
set -e
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source ./envsetup.sh

if [ ! -f "$KERNEL_SRC/.config" ]; then
    ./merge-and-make-config.sh
fi

cd "$KERNEL_SRC"

echo "Building DTB..."
make -j20 -L ARCH=arm64 CROSS_COMPILE=$CROSS_COMPILE st/${BOARD_NAME}.dtb
echo "----------------DTB build success---------------"


echo "Copying DTB..."
mkdir -p "$OUTPUT_DIR"
cp "$KERNEL_SRC/arch/arm64/boot/dts/st/"*.dtb "$OUTPUT_DIR"/ 2>/dev/null || echo "No specific DTBs found in st/"
echo "--------------DTB copied to output--------------"


cd "$OUTPUT_DIR/"
fiptool update --hw-config ./${BOARD_NAME}.dtb "$FIP_TARGET"
echo "--------------DTB in FIP updated----------------"
