#!/bin/bash
set -e
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source ./envsetup.sh

cd "$KERNEL_SRC"

FRAGMENTS=(
    "$PROJECT_ROOT/configs/fragment-01-defconfig-cleanup.config"
    "$PROJECT_ROOT/configs/fragment-02-defconfig-addons.config"
    "$PROJECT_ROOT/configs/fragment-03-custom.config"
)

TEMP_CONFIG="$OUTPUT_DIR/temp_no_modules.config"
mkdir -p "$OUTPUT_DIR"
echo "CONFIG_MODULES=n" > "$TEMP_CONFIG"
FRAGMENTS=("$TEMP_CONFIG" "${FRAGMENTS[@]}")

echo "Merging fragment files and making .config..."
./scripts/kconfig/merge_config.sh -y arch/arm64/configs/defconfig "${FRAGMENTS[@]}"

echo "Converting all m to y..."
make ARCH=$ARCH mod2yesconfig

echo "--------------.config file updated--------------"
