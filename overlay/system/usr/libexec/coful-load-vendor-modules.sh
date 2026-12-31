#!/bin/sh
# Load essential Moto G31 (coful) stock vendor .ko modules in dependency order.
# Never fail the unit so alternate touchscreen/sensor panel variants never block boot.

MOD_DIR=""
for candidate in /vendor/lib/modules /android/vendor/lib/modules; do
    if [ -d "$candidate" ]; then
        MOD_DIR="$candidate"
        break
    fi
done

# Mask crashing / unnecessary stock debug & tuning modules before Android init starts
for d in /vendor/lib/modules /android/vendor/lib/modules; do
    for bad in trace_mmstat.ko fpsgo.ko met.ko; do
        if [ -f "${d}/${bad}" ]; then
            mount --bind /dev/null "${d}/${bad}" 2>/dev/null || true
        fi
    done
done

# Patch Trustonic libMcGatekeeper.so before Android LXC starts
if [ -x /usr/libexec/coful-patch-gatekeeper.sh ]; then
    /usr/libexec/coful-patch-gatekeeper.sh || true
fi

if [ -z "$MOD_DIR" ]; then
    echo "coful-load-vendor-modules: no vendor modules directory found"
    exit 0
fi

# BT/GPS/Wi-Fi drivers (bt_drv_connac1x, gps_drv, wmt_chrdev_wifi, wlan_drv_gen4m)
# MUST load only after Android's wmt_loader sets vendor.connsys.driver.ready=yes
# so gConEmiPhyBaseFinal is populated before wlan_drv_gen4m initializes.
MODULES="
utags.ko
mmi_info.ko
sensors_class.ko
abov_sar_mmi_overlay_7ch.ko
bq2597x_mmi.ko
mmi_parallel_charger.ko
qpnp_adaptive_charge.ko
fs16xx_dlkm.ko
focaltech_mtk_v2_mmi.ko
goodix_mtk_gtx8_mmi.ko
goodix_mtk_gtx8_gesture_mmi.ko
wmt_drv.ko
connfem.ko
"

for mod in $MODULES; do
    mod_path="${MOD_DIR}/${mod}"
    [ -f "$mod_path" ] || continue
    mod_name="${mod%.ko}"
    if grep -q "^${mod_name} " /proc/modules 2>/dev/null; then
        continue
    fi
    echo "coful-load-vendor-modules: loading $mod" > /dev/kmsg 2>/dev/null || true
    insmod "$mod_path" 2>/dev/null || insmod -f "$mod_path" 2>/dev/null || \
        echo "coful-load-vendor-modules: skipped or failed: $mod"
done

exit 0
