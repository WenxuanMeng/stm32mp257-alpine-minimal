# stm32mp257-alpine-minimal

A minimal, headless Alpine Linux image for the **STM32MP257** (Cortex-A35, aarch64) on a **MYIR LD25X SoM**, built entirely by shell scripts from a single workstation.
The point of the project is aggressive optimization for this SoC: fast boot and a very small image (rootfs target: **under 100 MB**).
No display, video or multimedia features are included.

> Secrets and product-specific parts of the original (private) project were removed before publishing.
> Placeholders (`<your-board>`, `<your-ota-host>`, `ROOT_PASSWORD`, ...) must be filled in, and the binary inputs listed below must be supplied. It is a reference, not a turnkey build.

## How the image stays small and boots fast

- **EROFS root**: the rootfs is packed read-only with `mkfs.erofs -z deflate` (`pack-erofs.sh`) and loop-mounted at boot.
- **Custom initfs** (`initfs/init.sh`, static busybox): picks the lowest-numbered image in `/imgs/[0-9]`, mounts it, falls back to image `1` if image `0` fails to mount (renaming the bad one to `ng`), shifts older images up on a successful new image, binds `/root` and `/var/log` from a persistent `workdata` area, then `pivot_root`s. The old root is hidden under a read-only tmpfs.
- **Kernel built with everything built in**: `CONFIG_MODULES=n`, then `make mod2yesconfig` (`merge-and-make-config.sh`). Config is layered from fragments in `configs/` (01 cleanup, 02 add-ons, 03 custom) on top of the arm64 `defconfig`, with many options disabled.
- **OpenRC with pruned runlevels** (`setup_rootfs.sh`): all default runlevel links are removed and only the needed services are added. Logging, cron and networking stay minimal; `net-online` tries DHCP on `eth0`, then `usb0`.
- **Explicit package set** (`configs/packages.list`): the rootfs is assembled with a static `apk` straight from that list into `rootfs/`. There is no full Alpine install and no package cache in the image.
- **Fewer flash writes**: `/tmp`, `/run` and `/var/tmp` are tmpfs (`overlay/etc/fstab`); logs rotate with `logrotate`.
- **Kernel and DTB go straight into the FIP** with `fiptool update` (`kernel-build.sh`, `dtb-build.sh`).
- **OTA**: `overlay/usr/local/bin/ota-updater.sh` pulls a new rootfs over `rsync` into a tmpfs staging area, repacks it as EROFS and drops it in `imgs/0` for the initfs to pick up and roll back if it fails to mount.

The scripts print image sizes (`du`) after each build; no boot-time or size figures are claimed here beyond the 100 MB rootfs target.

## Layout

| Path | Purpose |
| --- | --- |
| `alpine-cook.sh` | Top-level build: kernel, rootfs via `apk`, chroot setup, then packing |
| `envsetup.sh` | Toolchain, paths and board name variables |
| `kernel-build.sh`, `dtb-build.sh`, `merge-and-make-config.sh` | Kernel config merge, Image and DTB build, FIP update |
| `setup_rootfs.sh` | Runs inside the rootfs chroot: OpenRC services, timezone, root password |
| `pack-erofs.sh` | Applies `overlay/` via overlayfs and creates `rootfs.erofs` |
| `initfs-build.sh`, `initfs/init.sh` | Builds the ext4 initfs image that holds the EROFS images and the early init |
| `configs/` | Kernel config fragments and `packages.list` |
| `overlay/` | Files copied onto the rootfs (OpenRC scripts, `fstab`, `inittab`, network, logrotate, ...) |

## Build

Host: Ubuntu x86_64 with `sudo`, `qemu-user-static`, `erofs-utils`, `e2fsprogs`, TF-A `fiptool`, and an aarch64 GNU toolchain.

You must provide (not included):

1. The ST STM32MP 6.6 kernel tree at `linux-6.6-stm32mp-r3/` (see `KERNEL_SRC` in `envsetup.sh`), with your board's DTS in `arch/arm64/boot/dts/st/`.
2. `tools/apk.static` (from Alpine's `apk-tools-static`).
3. Static aarch64 binaries for the initfs: `initfs/bin/busybox.static`, `initfs/bin/resize2fs`, plus the musl loader and the `libext2fs`, `libe2p` and `libcom_err` libraries in `initfs/lib/`.
4. An existing FIP image (`FIP_TARGET`).

Then:

```sh
export BOARD_NAME=<your-board>        # DTS name without .dts
export ROOT_PASSWORD=<choose-one>     # injected into the rootfs at build time
export FIP_TARGET=/path/to/fip.bin    # optional, defaults to output/fip.bin
# edit overlay/usr/local/bin/ota-updater.sh: set OTA_SERVER (or drop the OTA service)
./alpine-cook.sh
```

`alpine-cook.sh` runs `kernel-build.sh` (config merge, DTB, Image, FIP update), installs the packages, configures the rootfs in a chroot, then calls `pack-erofs.sh`, which in turn calls `initfs-build.sh`.

## Outputs (`output/`)

- `rootfs.erofs`: the compressed read-only root filesystem
- `initfs.ext4`: initfs image containing `init.sh`, the EROFS image as `imgs/1`, and a `workdata/` area (size = EROFS image + 16 MiB)
- kernel `Image` and `*.dtb`, with the kernel and DTB injected into `FIP_TARGET`

## Notes

- The image uses OpenRC (not systemd) with BusyBox.
- Hostname and machine-id are derived from the SoM EEPROM and the SoC's OTP data at boot (`overlay/etc/init.d/hostname`).
- Some scripts contain comments in Chinese.
- The OTA SSH key is not included; generate your own and place it at `/root/.ssh/ota_key` on the target.
