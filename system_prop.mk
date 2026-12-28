# VNDK
# ro.product.first_api_level is set in vendor.prop (it is blacklisted from the
# system build.prop, so it must live in the vendor build.prop to be seen at boot).
#
# MOCHA-A14 (Fase 5, entrada 43): ro.vndk.version=9 ELIMINADO (valor legacy
# pre-Treble heredado del DT original; medido en build.prop:67 del sistema instalado).
# En A14 ROMPE el arranque: linkerconfig (exec por init, builtins.cpp:1227-1249
# GenerateLinkerConfiguration) lee ro.vndk.version vía fallback a property
# (variables.cc:33-36 GetProperty) => IsVendorVndkVersionDefined()=true
# (environment.cc:46) => entra al bloque VNDK de vendordefault.cc:55-59 => pero
# variableloader.cc:83-88 busca /apex/com.android.vndk.v9, NO existe en A14 =>
# return anticipado SIN setear SANITIZER_DEFAULT_VENDOR / VNDK_*_VENDOR =>
# Var("SANITIZER_DEFAULT_VENDOR") sin default (vendordefault.cc:57) =>
# CHECK(!"undefined var") abort (context.cc:101) => linkerconfig SIGABRT
# (tombstone_00 medido 22:08:07, uptime 1s, pid 334) => la namespace default
# nunca queda 'ready' (builtins.cpp:1240 SetDefaultMountNamespaceReady solo si
# el exec tuvo éxito) => boot colgado en el logo Mi.
# A13 (lineage-20.0) tenía la misma prop pero su linkerconfig tenía otra lógica
# (vendordefault.cc:51, sin guard IsVendorVndkVersionDefined) y arrancó bien.
# Este dispositivo es legacy SIN VNDK (BOARD_VNDK_VERSION vacío en BoardConfig),
# la semántica correcta es "prop ausente". Sin consumidores de ro.vndk.version
# en device/xiaomi/mocha ni vendor/xiaomi/mocha (grep medido); build/make solo
# la escribe si BOARD/PLATFORM_VNDK_VERSION está definido (main.mk:231-233).
# Blast radius: solo system build.prop de mocha. productdefault.cc queda guardado
# por IsProductVndkVersionDefined() (ro.product.vndk.version ausente) y el resto
# de Var() sin default está guardado por IsVndkAvailable()/guards VNDK (auditado).
# PRODUCT_PROPERTY_OVERRIDES += \
#     ro.vndk.version=9

# ADB
# MOCHA-A14 (K-110, entrada 64): persist.sys.usb.config pasa de mtp,adb a
# rndis,adb -- canal de acceso USB-Ethernet: adbd es solo-TCP desde MOCHA-A13
# (f_fs 3.10 sin AIO: io_submit -> EINVAL medido), de modo que el transporte
# util por USB es rndis0 + TCP:5555 (IP estatica 192.168.99.2/24 via
# mocha-rndis-ip.sh; host: 192.168.99.1/24 + adb connect 192.168.99.2:5555).
# MOCHA-A14 (K-111, entrada 66): el alias "adb" (ffs) DESBALANCEA
# disable_depth del gadget -- ffs_function_enable (android.c:259-268) llama
# android_disable con el functionfs sin abrir (nuestro adbd solo-TCP nunca lo
# abre) -> depth 1->2->3 -> android_enable nunca llega a usb_gadget_connect ->
# el gadget NUNCA se conecta (deadlock medido en boots #16/#17: sin pullup(1),
# sin rndis0, sin enumeracion). Intento K-111 de quitar ",adb" aqui: MEDIDO
# INEFICAZ -- post_process_props.py:32-42 lo re-anade cuando ro.adb.secure=0
# (build 20261216-075502: "# Value overridden by post_process_props.py.
# Original value: rndis"). Fix final (K-111-bis, entrada 67): el bloque
# rndis,adb de init.tn8.usb.rc escribe "functions rndis" fijo (sin alias ffs)
# + start adbd (TCP:5555).
# Se restaura mtp,adb cuando el sistema sea estable (cambio de una linea).
PRODUCT_PROPERTY_OVERRIDES += \
  persist.service.adb.enable=1 \
  persist.service.debuggable=1 \
  persist.sys.usb.config=rndis,adb \
  persist.sys.root_access=2 \
  ro.secure=0 \
  ro.adb.secure=0 \
  ro.debuggable = 1

# AptX
PRODUCT_PROPERTY_OVERRIDES += \
    persist.bt.enableAptXHD=true \
    persist.service.btui.use_aptx=1 \
    persist.vendor.bt.a2dp_offload_cap=sbc-aptx-aptxtws-aptxhd-aac-ldac \
    persist.vendor.btstack.a2dp_offload_cap=sbc-aptx-aptxtws-aptxhd-aac-ldacs

# BPF (TEMPORAL: mantener hasta portar compatibilidad bpfloader A12
# renameat2/clsact/obj-ids desde serie smartisan sfo; al quitar esto
# otra vez, bpfloader CRITICAL-falla y init hace reboot_on_failure)
PRODUCT_PROPERTY_OVERRIDES += \
    ro.kernel.ebpf.supported=false

# BT
PRODUCT_PROPERTY_OVERRIDES += \
    ro.bt.bdaddr_path=/data/mocha_btmacaddr.txt

# BT profiles.  On A13 the stack only starts a profile service when the matching
# bluetooth.profile.*.enabled sysprop is true (BluetoothProperties.isProfileXxxEnabled,
# default false).  Without them com.android.bluetooth boots with GattService only and
# A2DP/HFP/HID never register, so an already-paired headset can never connect (the
# "pairs but never connects / no A2DP audio" symptom).  mocha is a tablet, so the
# source-side roles: A2DP Source (outgoing audio), AVRCP Target (the headset's buttons
# drive mocha's player), HFP Audio Gateway (calls), HID Host (keyboard/mouse/gamepad).
# LE Audio / BAP / COP profiles are deliberately left out: the BCM4350 on kernel 3.10
# has no LE Audio support.  Contexts already exist in AOSP sepolicy
# (bluetooth_config_prop, readable by every domain via get_prop(domain,
# bluetooth_config_prop)), so no sepolicy change is needed.
PRODUCT_PROPERTY_OVERRIDES += \
    bluetooth.profile.a2dp.source.enabled=true \
    bluetooth.profile.avrcp.target.enabled=true \
    bluetooth.profile.hfp.ag.enabled=true \
    bluetooth.profile.hid.host.enabled=true

# Timezone (default; TimeZoneDetector auto-detect falls back to a wrong zone)
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.timezone=Europe/Madrid

# Dalvik
# NOTA MOCHA-A14 (K125): el JIT dual-view de ART (A14) exige memfd_create() (Linux >=3.17)
# para la región privada de system_server; el kernel 3.10.108 de mocha no lo tiene. Arreglado
# en la RAÍZ con fallback a ashmem en art/runtime/jit/jit_memory_region.cc (K125), por lo que
# el JIT se deja ON (default AOSP dalvik.vm.usejit=true). NO fijar usejit=false aquí.
# MOCHA-A14 (K136): heap reducido para aliviar la presión de memoria del boot (forense K135c:
# thrashing, kswapd0 63%, system_server 3686 major faults). heapsize 512m->384m,
# heapgrowthlimit 192m->160m, heaptargetutilization 0.75->0.6. Complementa el zram 768MB->1GB.
PRODUCT_PROPERTY_OVERRIDES += \
    dalvik.vm.heapstartsize=16m \
    dalvik.vm.heapgrowthlimit=160m \
    dalvik.vm.heapsize=384m \
    dalvik.vm.heaptargetutilization=0.6 \
    dalvik.vm.heapminfree=2m \
    dalvik.vm.heapmaxfree=8m

# DIDIM
PRODUCT_PROPERTY_OVERRIDES += \
   persist.tegra.didim.enable = 1 \
   persist.tegra.didim.video = 5 \
   persist.tegra.didim.normal = 3

# DRM
PRODUCT_PROPERTY_OVERRIDES += \
    drm.service.enabled=true

# fastbootd
PRODUCT_PROPERTY_OVERRIDES += \
    ro.fastbootd.available=true


# Graphics
PRODUCT_PROPERTY_OVERRIDES += \
    ro.opengles.version=196610 \
    ro.sf.lcd_density=320 \
    persist.tegra.compression=0 \
    persist.tegra.compositor=glcomposer \
    persist.tegra.decompression=disabled \
    ro.surface_flinger.use_frame_rate_api=false \
    debug.sf.latch_unsignaled=0 \
    debug.sf.disable_backpressure=0 \
    ro.input.noresample=1 \
    ro.zygote.disable_gl_preload=true \
    persist.vendor.tegra.composite.policy=composite-yuv \
    debug.hwc.force_gpu=0 \
    persist.sys.ui.hw=true \
    debug.hwui.use_buffer_age=false \
    debug.hwui.renderer=opengl \
    ro.surface_flinger.max_frame_buffer_acquired_buffers=2 \
    ro.sf.use_hwc_vsync=0 \
    debug.renderengine.backend=threaded

# MOCHA GPU composition (adopted from the lineageos-23-hwc2 reference tree).
# Device composition is unusable on this vendor stack: gralloc.nvgpu hands the
# composer block-linear buffers whose NVIDIA modifier "kind" field is 0x00 while
# hwcomposer.tegra (TegraLayoutFromModifier) demands 0xfe, so every plane rejects
# every layer and present() fails with BadDisplay -> bright black screen. The
# reference avoids device composition entirely by forcing SurfaceFlinger GPU
# composition and repairing the Skia GL path that used to SIGBUS:
#   - patches/external/skia/0001 binds AHardwareBuffer as GL_TEXTURE_2D (opt-in
#     via debug.re.legacy_egl) so Ganesh can sample it with the 2015 Tegra EGL.
#   - debug.re.texture_release=1 makes AutoBackendTexture delete paths safe
#     (the CleanupManager::add UAF that made K150 disable this).
#   - persist.sf.force_gpu_composition=true keeps SF off the device composer.
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sf.force_gpu_composition=true \
    debug.re.legacy_egl=1 \
    debug.re.texture_release=1

# MOCHA-A14 (K150): ANTES se fijaba aqui debug.sf.disable_hwc=1 y
# persist.sf.force_gpu_composition=1, lo que obligaba a SurfaceFlinger a componer
# TODAS las capas (incluido el bootanimation) por la ruta GL
# SkiaRenderEngine::drawLayersInternal -> AutoBackendTexture::makeImage. Esa ruta
# crashea con SIGBUS en CleanupManager::add (UAF del ABT con el stack EGL 2015 de
# gk20a; ver k149-evidencia). El hwcomposer-2-1 SI corre (pid medido en props.txt
# K149) y hwc_eventmon genera ioctls, asi que se re-habilita la composicion HWC y
# se deja de forzar la composicion GPU: SF componera el bootanimation por HWC/CPU
# y NO entrara en la ruta GL que muere. Objetivo: al menos bootanimation.
# Evidencia: props.txt K149 debug.sf.disable_hwc=1, persist.sf.force_gpu_composition=1;
# logcat K149 4x 'SurfaceFlinger died' con SIGBUS en AutoBackendTexture::makeImage.

# MOCHA-A14 (K131): forense boot K130 (#30). queryHdrSupport() y queryWideColorGamutSupport()
# de WindowManagerService se quedan >60s dentro de ISurfaceFlingerConfigs.getService() (JNI
# FindClass) en displayReady; el Watchdog aborta system_server en bucle (6x SIGABRT 08:31-08:43)
# y el boot no completa. Fijar estas props evita la llamada HIDL colgada (SurfaceFlingerProperties
# devuelve valor y se omite el HIDL). mocha (panel 2015) no soporta HDR ni wide-color.
# Evidencia: /cache/boot_log.txt K130 + ANR /data/anr/anr_2026-12-19-08-30-57-283 (stack main
# thread en HwBinder.getService -> JHwRemoteBinder::NewObject -> JNI FindClass, state=S).
PRODUCT_PROPERTY_OVERRIDES += \
    ro.surface_flinger.has_HDR_display=false \
    ro.surface_flinger.has_wide_color_display=false

# Diagnóstico GPU (K-115): los blobs NVIDIA/Tegra escriben sus avisos de inicialización
# (NvOsDebugPrintf) por stderr, que init manda a /dev/null. Con debug.sf.stderr=1 el parche
# de main_surfaceflinger.cpp vuelca el stderr de SurfaceFlinger (incluida la traza EGL del
# blob) a /data/misc/sf.err, legible desde TWRP montando UDA. Retirar cuando la GPU arranque.
PRODUCT_PROPERTY_OVERRIDES += \
    debug.sf.stderr=1

# Legacy NVIDIA EGL stack: eglDestroyDisplay/eglReleaseThread crash on
# shutdown paths (egl_display_t::initialize strstr). Skip the release thread.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.egl.skip_release_thread=true

# Camera
# Stock Tegra camera HAL blob reaches SurfaceFlinger/legacy services through
# the framework binder domain; opt the HIDL provider process into /dev/binder.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.camera.legacy_system_binder=true

# Lineage genuine
PRODUCT_PROPERTY_OVERRIDES += \
    persist.lineage.nofool=true

# LMKD options
PRODUCT_PROPERTY_OVERRIDES += \
   ro.lmk.low=1001 \
   ro.lmk.medium=800  \
   ro.lmk.critical=0 \
   ro.lmk.critical_upgrade=false \
   ro.lmk.upgrade_pressure=100 \
   ro.lmk.downgrade_pressure=100 \
   ro.lmk.kill_heaviest_task=true \
   ro.lmk.kill_timeout_ms=100 \
   ro.lmk.use_minfree_levels=true

# OMX
PRODUCT_PROPERTY_OVERRIDES += \
   persist.media.treble_omx=false

# PBC
PRODUCT_PROPERTY_OVERRIDES += \
  pbc.enabled=0 \
  pbc.log=0 \
  pbc.board_power_threshold=20000 \
  pbc.low_polling_freq_threshold=1000 \
  pbc.rails=cpu,core,dram,gpu \
  pbc.cpu.power=/sys/bus/i2c/devices/7-0045/power1_input \
  pbc.cpu.cap=/dev/cpu_freq_max \
  pbc.cpu.cap.af=/sys/devices/system/cpu/cpu0/cpufreq/scaling_available_frequencies \
  pbc.core.power=/sys/bus/i2c/devices/7-0043/power1_input \
  pbc.dram.power=/sys/bus/i2c/devices/7-0049/power1_input \
  pbc.gpu.power=/sys/bus/i2c/devices/7-004b/power1_input \
  pbc.gpu.cap=/dev/gpu_freq_max \
  pbc.gpu.cap.af=/sys/devices/platform/host1x/gk20a.0/devfreq/gk20a.0/available_frequencies

# GNSS
# This tablet has no GNSS hardware and the device manifest declares no IGnss interface.  Left
# alone, GnssNative.initializeHal() runs the JNI HAL search (waitForVintfService plus
# IGnss@2.1/@2.0/@1.1/@1.0::getService()), and the HIDL lookups retry with sleeps when the
# instance is missing.  Measured on 02-12-2026: the chain burned ~2,2 s of system_server's main
# thread during boot (init logged 'Could not find android.hardware.gnss@2.1 / @2.0 / @1.1 /
# @1.0::IGnss/default' 2,1 s apart) and produced a watchdog ANR 'Blocked in handler on main
# thread'.  frameworks/base (patched GnssNative) honours this property and reports GNSS as
# unsupported, which is the truth for this hardware.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.mocha.gnss=none

# Radio
PRODUCT_PROPERTY_OVERRIDES += \
    ro.radio.noril=yes
    
# Storage
PRODUCT_PROPERTY_OVERRIDES += \
    ro.sys.sdcardfs=true \
    persist.sys.fuse=false \
    persist.sys.fuse.passthrough=false \
    persist.sys.fflag.override.settings_fuse=false


# MediaProvider FUSE passthrough deadlocks /storage/emulated (ENOTCONN until
# reboot) whenever the provider restarts (storage_session_controller reset,
# user lifecycle) - the 3.10 sdcardfs path is the stable one on this device.
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.fuse=0

# Wifi
PRODUCT_PROPERTY_OVERRIDES += \
    persist.debug.wfd.enable=1 \
    wifi.interface=wlan0 \
    ap.interface=wlan0 \
    persist.tegra.nvmmlite = 1 \
    persist.wlan.ti.calibrated = 0

