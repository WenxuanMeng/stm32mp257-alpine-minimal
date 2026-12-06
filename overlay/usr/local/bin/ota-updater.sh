#!/bin/sh

# 定义退出时的清理逻辑
trap '{
    echo "[ota_updater]: Exiting......"
    cd /
    umount /underlay || true
    cd /underlay || true
    if [ -d "otaing/staging" ]; then
        umount otaing/staging || true
    fi
    rm -rf otaing || true
    mount -t tmpfs -o ro,mode=555 tmpfs /underlay
}' EXIT

OTA_SERVER="<your-ota-host>"   # fill in before building
echo "[ota_updater]: Remote host: $OTA_SERVER"

OTAVER=$(grep -o '[1-9][0-9]*' /etc/otaver | head -n1)
echo "[ota_updater]: Current otaver: $OTAVER"

while : ; do
    sleep 3
    # 捕获 rsync 输出和返回码
    output=$(rsync -e "ssh -i /root/.ssh/ota_key -o StrictHostKeyChecking=no -o ConnectTimeout=5" root@$OTA_SERVER::)
    ret=$?
    if [ $ret -eq 0 ]; then

        # 从输出中提取第一列的正整数，筛选大于 $OTAVER 的，取最小值
        min=$(echo "$output" \
            | awk '{print $1}' \
            | grep -E '^[1-9][0-9]*$' \
            | awk -v n="$OTAVER" '$1 > n' \
            | sort -n \
            | head -n1)

        # 如果 min 有内容，就跳出循环 
        if [ -n "$min" ]; then
            echo "[ota_updater]: New version found: $min"
            break
        fi
    fi

    sleep 300
done

echo "[ota_updater]: Updating. Unshadowing /underlay"
umount /underlay
cd /underlay

STAGING='otaing/staging'
mkdir -p $STAGING

if mount -t tmpfs -o size=128M tmpfs $STAGING; then
    echo "[ota_updater]: Created tmpfs at $STAGING, size 128M"
else
    echo "[ota_updater]: Failed to create tmpfs for updating"
    exit 1
fi

if rsync -aHx / $STAGING; then
    echo "[ota_updater]: Created update base at $STAGING"
else
    echo "[ota_updater]: Failed when writing to tmpfs"
    exit 1
fi

if rsync -aHxz --delete --timeout=60 -e 'ssh -i /root/.ssh/ota_key -o StrictHostKeyChecking=no -o ConnectTimeout=5' root@$OTA_SERVER::$min/ $STAGING; then
    echo "[ota_updater]: Downloading complete"    
else
    echo "[ota_updater]: Failed when downloading from cloud"
    exit 1
fi

mkfs.erofs -zdeflate otaing/0 $STAGING
if fsck.erofs --extract otaing/0; then
    echo "[ota_updater]: EroFS image creation okay"
    
    mv -f otaing/0 imgs/0
    echo "[ota_updater]: image copied to imgs/0"
fi

#umount otaing/staging
#rm -rf otaing

#mount -t tmpfs -o ro,mode=555 tmpfs /underlay