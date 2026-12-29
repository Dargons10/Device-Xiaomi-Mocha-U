#
# Copyright (C) 2014 The CyanogenMod Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

$(call inherit-product, $(SRC_TARGET_DIR)/product/languages_full.mk)
LOCAL_PATH := device/xiaomi/mocha

$(call inherit-product-if-exists, vendor/xiaomi/mocha/mocha-vendor.mk)
$(call inherit-product-if-exists, vendor/xiaomi/mocha/consolemode-blobs.mk)

# mocha (Tegra K1/GK20A): el stack EGL/GL privativo de NVIDIA (libglcore.so,
# libEGL_tegra_impl.so, ...) también se carga en system_server (RenderThread,
# GrallocUploadTh) y precisa memoria ejecutable para su JIT / caché de shaders.
# En AOSP esto sólo se permite con este flag: system_server.te:1329 hace
#   ifelse(target_requires_insecure_execmem_for_swiftshader,
#          `allow system_server self:process execmem;',
#          `neverallow system_server self:process execmem;')
# Sin el flag rige el neverallow y se acumulan denials
# "system_server self:process execmem" (34 en el barrido). A pesar del nombre,
# el flag SOLO conmuta ese ifelse y NO instala swiftshader: 0 referencias a
# swiftshader en los únicos device.mk que lo usan (cuttlefish, goldfish/fvp).
PRODUCT_REQUIRES_INSECURE_EXECMEM_FOR_SWIFTSHADER := true

# API
PRODUCT_PACKAGES += $(PRODUCT_PACKAGES_SHIPPING_API_LEVEL_29)

# MOCHA-A14 (Fase 5, entrada 40): paquetes legacy HIDL huérfanos tras la
# refactor de A14. En A13 venían directo de base_system.mk:110
# (hwservicemanager); en A14 viven solo en PRODUCT_PACKAGES_SHIPPING_API_
# LEVEL_34 (base_system_ext.mk:28-30, handheld_system_ext.mk:34-36,
# telephony_system_ext.mk:25-27) y android.hidl.memory@1.0-impl en
# base_system.mk:350-351. Esas listas las consume generic_system.mk:112-115,
# que nuestra cadena legacy NO alcanza: full_base.mk:56 -> generic_no_
# telephony.mk -> handheld_{system,system_ext,vendor,product}.mk, y
# generic_system.mk solo lo heredan aosp_*.mk / generic_system_*.mk. Aquí
# únicamente se consumía _29 (:37; lista vendor de base_vendor.mk:92-95).
# Evidencia en la imagen de la iteración 18: hwservicemanager (binario+rc) y
# android.hidl.allocator@1.0-service nunca se compilaron (cero intermediates
# de soong; regla de instalación installs-lineage_mocha.mk:105458 huérfana) y
# el symlink de compatibilidad (base_system.mk:357-360) quedó colgando.
# En el primer arranque eso impidió que hwservicemanager arrancase (early-
# init hw/init.rc:384 'start hwservicemanager') y tumbar a
# vendor.mocha.keymaster@4.1 (registerAsService -> -2147483648,
# /data/tombstones/tombstone_00) y a keystore2 (TEE/HARDWARE_TYPE_
# UNAVAILABLE, tombstone_01): boot colgado en el logo Mi. Se añaden
# explícitos con el mismo criterio que android.hardware.media.omx@1.0-
# service (:271, mismo orfaneo vía lista _33). Blast radius: solo este
# producto legacy; ningún cambio de plataforma. El rc de hwservicemanager
# usa /system/system_ext/bin/ y coincide con la ruta de instalación
# (system_ext plegado a system/system_ext); el symlink de compatibilidad
# pasa a resolver. La variante .vendor de memory@1.0-impl (base_vendor.mk:
# 76-77) NO se añade: sin módulo .vendor definido en sus bp y sin cliente
# vendor identificado en esta cadena.
PRODUCT_PACKAGES += \
    hwservicemanager \
    android.hidl.allocator@1.0-service \
    android.hidl.memory@1.0-impl

# mocha (A13/A14) K-119: vndservicemanager — misma orfandad de empaquetado que
# hwservicemanager (entrada 40). Vive en PRODUCT_PACKAGES_SHIPPING_API_LEVEL_29
# (base_vendor.mk:92-95), lista que la cadena legacy de mocha NO alcanza (solo la
# consumen generic_system.mk:113 / mainline_system.mk:113). Sin él, init fallaba
# con 'service vndservicemanager not found' (init.rc:385), /dev/vndbinder se
# quedaba sin context manager y el composer HIDL —que fuerza vndbinder— no se
# registraba (pantalla negra). Su rc
# (frameworks/native/cmds/servicemanager/vndservicemanager.rc) define
# 'service vndservicemanager /vendor/bin/vndservicemanager /dev/vndbinder'.
PRODUCT_PACKAGES += vndservicemanager

# Audio
# mocha (A13): fuera `audio.a2dp.default`. En 20.0 ese modulo vive dentro del modulo mainline
# de Bluetooth (packages/modules/Bluetooth/system/audio_a2dp_hw) y solo es apex_available, no
# de plataforma; kati lo rechaza con:
#   platform_availability_check.mk:37: error: Following modules are requested to be installed.
#   But are not available for platform ... audio.a2dp.default:packages/modules/Bluetooth/...
# El HAL de A2DP lo aporta el APEX com.android.btservices (ya presente), que es lo que resuelve
# el audio_policy al pedir el modulo a2dp.
PRODUCT_PACKAGES += \
    android.hardware.audio@6.0 \
    android.hardware.audio@6.0-impl \
    android.hardware.audio.effect@6.0-impl \
    android.hardware.soundtrigger@2.0-impl \
    audio.usb.default \
    audio.r_submix.default \
    audio.primary.tegra \
    libaudiohalcm \
    libaudio-resampler \
    libaudiospdif \
    libstagefrighthw \
    libtinycompress \
    tinycap_mocha \
    tinymix_mocha \
    tinyplay_mocha \
    libtinyalsa_mocha \
    tinypcminfo_mocha \
    libtinyalsa

# mocha (A13): fuera `xaplay` del listado: el unico modulo con ese nombre en el tree es
# `slesTest_xaplay` (test de frameworks/wilhelm), no el reproductor de arboles antiguos.
PRODUCT_COPY_FILES += \
    frameworks/av/services/audiopolicy/config/a2dp_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/a2dp_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usb_audio_policy_configuration.xml \
    $(LOCAL_PATH)/audio/audio.mocha.xml:system/vendor/etc/audio.mocha.xml \
    $(LOCAL_PATH)/audio/audio_policy_configuration.xml:system/vendor/etc/audio_policy_configuration.xml \
    $(LOCAL_PATH)/audio/nvaudio_conf.xml:system/etc/nvaudio_conf.xml \
    $(LOCAL_PATH)/audio/nvaudio_fx.xml:system/etc/nvaudio_fx.xml  \
    $(LOCAL_PATH)/audio/audio_effects.xml:system/vendor/etc/audio_effects.xml

PRODUCT_COPY_FILES += \
    frameworks/av/services/audiopolicy/enginedefault/config/example/phone/audio_policy_engine_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_configuration.xml \
    frameworks/av/services/audiopolicy/enginedefault/config/example/phone/audio_policy_engine_default_stream_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_default_stream_volumes.xml \
    frameworks/av/services/audiopolicy/enginedefault/config/example/phone/audio_policy_engine_product_strategies.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_product_strategies.xml \
    frameworks/av/services/audiopolicy/enginedefault/config/example/phone/audio_policy_engine_stream_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_stream_volumes.xml

# Bluetooth
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/bluetooth/bt_vendor.conf:system/etc/bluetooth/bt_vendor.conf \
    $(LOCAL_PATH)/initfiles/bt_loader.sh:system/bin/bt_loader.sh

# MOCHA-A13: el stack de Bluetooth de A13 (packages/modules/Bluetooth/system/gd/hal/
# hci_hal_android_hidl.cc:217) pide SIEMPRE IBluetoothHci@1.1 y solo despues hace fallback a
# 1.0. Si el manifest declara solo 1.0, hwservicemanager intenta arrancar el 1.1 como HAL
# perezoso (>500 ms) y la alarma LOG_ALWAYS_FATAL de ese mismo fichero aborta com.android.bluetooth:
# "Unable to get a Bluetooth service after 500ms, start the HAL before starting Bluetooth".
# El servicio @1.1 de AOSP (hardware/interfaces/bluetooth/1.1/default) enlaza nuestro
# @1.0-impl (el de siempre, que carga libbt-vendor de Broadcom), asi que se sube solo el
# servicio y la declaracion del manifest; el vendor blob no cambia.
PRODUCT_PACKAGES += \
    android.hardware.bluetooth@1.0-impl \
    android.hardware.bluetooth@1.1-service \
    libbt-vendor

# MOCHA-R66 (28-dic 2026): precarga de la clave RSA PÚBLICA del host de desarrollo en
# /system/etc, para que init la vuelque a /data/misc/adb/adb_keys (ver init.tn8.rc,
# trigger on post-fs-data) y adbd confíe en este PC sin pedir el diálogo «¿Permitir
# depuración USB?». La clave pública NO compromete la seguridad: es lo que el host
# comparte abiertamente; el diálogo RSA solo guarda esta misma clave en el dispositivo.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/adb_keys_mocha:system/etc/adb_keys_mocha

# Camera
PRODUCT_PACKAGES += \
    android.hardware.camera.provider@2.4-impl \
    android.hardware.camera.provider@2.4-service \
    camera.device@1.0-impl \
    camera.tegra \
    camera.mocha \
    libmocha_camera \
    libmocha_sensor_shim \
    libmocha_cpp_shim \
    libbeautify \
    libpowerservice_client \
    libshim_camera \
    libFaceProc

# NVIDIA camera blob configuration (the blob reads /etc/nvcamera.conf and
# /etc/model_frontal.xml = /system/etc at runtime)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/camera/nvcamera.conf:system/etc/nvcamera.conf \
    $(LOCAL_PATH)/camera/model_frontal.xml:system/etc/model_frontal.xml

# ChargerTile
PRODUCT_PACKAGES += \
    charger \
    charger_res_images

# LED de carga
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/charger_led.sh:system/bin/charger_led.sh

# MOCHA-A14 (Fase 5, entrada 47 — diagnóstico): script de captura del log del
# kernel a /cache/screen_log.txt (servicio screen_log_capture en
# initfiles/init.tn8_common.rc; reglas DT en sepolicy/mocha/screen_log.te).
# Mismo mecanismo que bt_loader.sh (:122) / charger_led.sh.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/screen_log.sh:system/bin/screen_log.sh

# MOCHA-A14 (K-110, entrada 64): script de IP estatica en rndis0 (canal adb
# USB-Ethernet: adbd solo-TCP, f_fs 3.10 sin AIO). Servicio mocha_rndis_ip en
# initfiles/init.tn8.usb.rc; reglas DT en sepolicy/mocha/rndis_ip.te +
# file_contexts. Mismo mecanismo que screen_log.sh.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/mocha-rndis-ip.sh:system/bin/mocha-rndis-ip.sh

# MOCHA-A14 (K137): captura del arbol de procesos + memoria durante el boot.
# Forense K136 mostro thrashing (kswapd0 64%) y un 'sh' con ~500k faults.
# Este script vuelca cada 2s a /cache/mem_capture.txt para identificar al
# culpable. Servicio mocha_mem_capture en initfiles/init.tegra.rc.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/mocha-mem-capture.sh:system/bin/mocha-mem-capture.sh

# MOCHA (29-dic-2026): fix del governor devfreq de la GPU. El nodo
# /sys/class/devfreq/gk20a.0 no existe cuando init dispara "on boot" (~T+110 s),
# y el write suelto de power.mocha.rc fallaba con "No such device" -> GPU clavada
# a 72 MHz (parpadeo/ANR al tocar). Este script ESPERA al nodo y fija
# simple_ondemand + min_freq 396 MHz. Servicio mocha_gpu_devfreq en
# initfiles/power.mocha.rc.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/mocha_gpu_devfreq.sh:system/bin/mocha_gpu_devfreq.sh

# MOCHA-A14 (K147): script post-mortem del boot — a T+75 s vuelca
# logcat/dmesg/ps/props/sf.err a /data/local/tmp/mocha_diag/, legible desde
# TWRP sin adb ni sudo. Servicio mocha_diag en initfiles/init.tegra.rc;
# reglas en sepolicy/mocha/mocha_diag.te + file_contexts.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/mocha-diag.sh:system/bin/mocha-diag.sh

# Comm Permissions
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/handheld_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/handheld_core_hardware.xml \
    frameworks/native/data/etc/android.hardware.sensor.proximity.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.proximity.xml \
    frameworks/native/data/etc/android.software.sip.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.sip.xml \
    frameworks/native/data/etc/android.software.sip.voip.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.sip.voip.xml

# Configstore HAL
# mocha (A13): solo el servicio; el alias `-impl` de configstore@1.1 ya no lo aporta nadie
# en hardware/interfaces (0 coincidencias en el ninja del ultimo build valido).
PRODUCT_PACKAGES += \
    android.hardware.configstore@1.1-service

# Dexpreopt
PRODUCT_DEXPREOPT_SPEED_APPS += \
    SystemUI

# DRM HAL
# MOCHA-A14 (Fase 1): fuera android.hardware.drm@1.4-service.clearkey -- el modulo no
# existe en A14 (auditoria 04 s6 / 06 s4). El CDM real es Widevine @1.3 (prebuilt en
# vendor/xiaomi/mocha); sus fqname se mantienen y las clearkey salieron de manifest.xml.
# drm@1.0-impl/service si existen en A14 y se conservan.
PRODUCT_PACKAGES += \
    android.hardware.drm@1.0-impl \
    android.hardware.drm@1.0-service
   

# fastbootd
PRODUCT_PACKAGES += \
    fastbootd

# Filesystem management tools
# mocha (A13): fuera `setup_fs`. Se construia en system/extras y A13 lo elimina; el entry
# colgando hace fallar el analisis de Soong con 'module not found'. La particion cache se
# formatea con mke2fs (TARGET_USES_MKE2FS := true en BoardConfig), no se necesita setup_fs.

# FM
# MOCHA-A14 (Fase 1): se MANTIENE el stack FM completo, a pesar de que la auditoria
# (06 s6) recomendaria recortarlo. Motivo: brcm-uim-sysfs (mismo repo
# hardware/broadcom/fm) instala y mantiene el line discipline del transporte COMPARTIDO
# del combo BCM4350 (ttyTHS2 multiplexa HCI con FM/UIM); sin uim vivo el puerto de
# Bluetooth no se abre (medido en A13, ver init.comms.rc y el parche del registry).
# El repo fm se clono de LineageOS (rama lineage-18.1, la mas nueva; BASE del registry
# = c7fa50b = HEAD) y el parche hardware/broadcom/fm/0001 aplica limpio (--check OK,
# verificado 2026-12-13). La radio FM en si queda funcionalmente apagada
# (V4L2_SNOOP_ENABLE=0 es politica aqui); si el usuario confirma que no la usa,
# FMRadio/libfmjni/libfmradio.v4l2-fm podrian salir del producto -- brcm-uim-sysfs NO
# debe salir nunca.
PRODUCT_PACKAGES += \
    FMRadio \
    libfmjni \
    libfmradio.v4l2-fm \
    brcm-uim-sysfs

# Graphics
PRODUCT_AAPT_CONFIG += xlarge large
TARGET_SCREEN_HEIGHT := 2048
TARGET_SCREEN_WIDTH := 1536
TARGET_TEGRA_VERSION := t124

PRODUCT_PACKAGES += \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.composer@2.1-service \
    hwcomposer.tegra \
    hwcgovernor.tegra \
    android.hardware.graphics.mapper@2.0-impl \
    android.hardware.renderscript@1.0-impl \
    libs \
    libshim_zw \
    libshim_atomic \
    libmocha_omx \
    libnvomxadaptor_shim \
    # mocha_glprobe  # MOCHA-A13: sonda de diagnostica, solo bajo demanda (ver init.nvgpu_shims.rc)El unico allocator con servicio/manifest de este dispositivo es @2.0 (arriba y en
# manifest.xml:67). En A14 la cascada de versiones de libui se mudo de
# GraphicBufferAllocator a GraphicBufferMapper (Gralloc5->4->3->2 via
# getService()); cada HAL ausente hace que hwservicemanager pierda ~1 s
# intentando arrancarlo como HAL lazy: ~3 s por cada proceso grafico. Ver el
# comentario en frameworks/native/libs/ui/GraphicBufferMapper.cpp (parche local).
# Debe coincidir con la unica version de mapper instalada (mapper@2.0-impl).
PRODUCT_VENDOR_PROPERTIES += \
    ro.vendor.graphics.allocator.max_version=2

# MOCHA-A14 (opción B / diagnóstico GPU): sonda EGL de la pila NVIDIA (Tegra K1/GK20A).
# Se compila aquí y se lanza en post-fs-data (init.tegra.rc); vuelca
# /data/local/tmp/glprobe.txt (fases 1-2: dlopen de blobs + símbolos + maps).
PRODUCT_PACKAGES += mocha_glprobe

#GO
#$(call inherit-product, device/xiaomi/mocha/go_mocha.mk)


# HIDL
# mocha (A13): fuera las variantes `_system` de android.hidl.base@1.0 / manager@1.0. En 19.1
# las fabricabamos nosotros en device/xiaomi/mocha/libhidl/Android.mk; en 20.0 upstream ya las
# aporta hardware/lineage/compat (system_ext + vendor) y el modulo `..._system` no existe en
# ningun sitio -> 'module not found'. Ademas nuestro Android.mk esta renombrado a
# Android.mk.descartado-en-20.0 para no colisionar (ver libhidl/README.txt).
PRODUCT_PACKAGES += \
    android.hidl.base@1.0 \
    android.hidl.manager@1.0

# Binder
PRODUCT_PACKAGES += \
    libhidltransport \
    libhwbinder

# Healthd
PRODUCT_PACKAGES += \
    android.hardware.health@2.1-impl \
    android.hardware.health@2.1-impl.recovery \
    android.hardware.health@2.1-service

# HIDL Manifest
# MOCHA-A14 (Fase 1): fuera el bloque vintf_fragments -- muerto en A14 (Makefile:135
# avisa al parsearlo; en 20.0 ya no lo consumia nadie). El canal real del manifest es
# DEVICE_MANIFEST_FILE en BoardConfig.mk.
    
# Key layouts
PRODUCT_PACKAGES += \
    tegra-kbc.kl \
    Vendor_0955_Product_7210.kl

# Gatekeeper
PRODUCT_PACKAGES += \
    vendor.mocha.gatekeeper@1.0-service

# Keymaster
PRODUCT_PACKAGES += \
    vendor.mocha.keymaster@4.1-service

# Light
PRODUCT_PACKAGES += \
    android.hardware.light@2.0-service.mocha

# LiveDisplay
#PRODUCT_PACKAGES += vendor.lineage.livedisplay@2.0-service-nvidia

# Media config
# mocha (A13): fuera `android.hardware.media.omx@1.0-impl` (retirado upstream: ya no hay host
# OMX que implemtemtar; ver el comentario de debug.stagefright.ccodec mas abajo). El servicio
# si existe y se mantiene.
PRODUCT_PACKAGES += \
    android.hardware.media.omx@1.0-service

PRODUCT_COPY_FILES += \
    frameworks/av/media/libstagefright/data/media_codecs_google_audio.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_audio.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_video.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_video.xml \
    $(LOCAL_PATH)/media/media_codecs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs.xml \
    $(LOCAL_PATH)/media/media_codecs_performance.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance.xml \
    $(LOCAL_PATH)/media/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_V1_0.xml

# Memtrack
PRODUCT_PACKAGES += \
    android.hardware.memtrack@1.0-service-nvidia  

# NVIDIA
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/permissions/com.nvidia.blakemanager.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/com.nvidia.blakemanager.xml \
    $(LOCAL_PATH)/permissions/com.nvidia.feature.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/com.nvidia.feature.xml \
    $(LOCAL_PATH)/permissions/com.nvidia.feature.opengl4.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/com.nvidia.feature.opengl4.xml \
    $(LOCAL_PATH)/permissions/com.nvidia.nvsi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/com.nvidia.nvsi.xml

# Codec selection.  debug.stagefright.ccodec=0 used to force the legacy OMX path (the comment here
# said "OMX(SOFTWARE)"), but Android 12 no longer builds libOmxCore/libOmxVenc/libOmxVdec (grep over
# frameworks/av/media/libstagefright/Android.bp returns nothing), so with that property set there is
# no component host at all and every video encoder creation fails.  Measured on the device:
#   MOCHA-REC: setupMediaSource err=-19  /  E/MediaRecorder: start failed: -19  (-19 = -ENODEV)
# and after setting the property to 1 the encoder probe passes and the recorder reaches the camera
# source.  CCodec (codec2) is therefore left at its default so the software codecs declared by
# media_codecs_google_video.xml are used.
# 2026-11-21: 'debug.stagefright.ccodec' se fija aqui en 4, NO en 1.  Leido el codigo en
# frameworks/av/media/codec2/sfplugin/Codec2InfoBuilder.cpp:302-327: la propiedad admite 0..4 y el
# valor que realmente se usa cuando la propiedad NO esta puesta es 4 ('All components are available
# with their normal ranks'), mientras que 1 coloca primero los 'c2.android.' de audio y empuja al
# FINAL de la clasificacion todos los '.avc.decoder' y '.avc.encoder'.  Medido en la tableta con la
# grabacion funcionando: 'getprop debug.stagefright.ccodec' esta VACIO (o sea, opcion 4) y aun asi
# el clip salio h264 Constrained Baseline 1280x720 + aac LC 48 kHz estereo con moov valido
# (VID_20261121_091725.mp4, 6630715 B, 8,48 s).  Lo que de verdad arreglo la grabacion fue el
# media_codecs.xml limpio (fueras las entradas muertas de OMX.Nvidia; md5 instalado 540becf4210f =
# el que produce la compilacion), no esta propiedad.  Se pone 4 de forma explicita para reproducir
# la configuracion verificada y para que un cambio de defecto aguas arriba no nos mueva a 1.
# Ademas 'find out/target/product/mocha -name libOmxCore.so' devuelve 0: en Android 12 no existe el
# host OMX, asi que cualquier valor que dependa de OMX queda descartado.
PRODUCT_PROPERTY_OVERRIDES += \
    debug.stagefright.ccodec=4 \
    debug.stagefright.c2-poolmask=0x50000

# Overlay
DEVICE_PACKAGE_OVERLAYS += \
    $(LOCAL_PATH)/overlay
        
# Permissions
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.audio.low_latency.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.audio.low_latency.xml \
    frameworks/native/data/etc/android.hardware.audio.output.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.audio.output.xml \
    frameworks/native/data/etc/android.hardware.audio.pro.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.audio.pro.xml \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.camera.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.xml \
    frameworks/native/data/etc/android.hardware.camera.autofocus.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.autofocus.xml \
    frameworks/native/data/etc/android.hardware.camera.manual_postprocessing.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.manual_postprocessing.xml \
    frameworks/native/data/etc/android.hardware.camera.manual_sensor.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.manual_sensor.xml \
    frameworks/native/data/etc/android.hardware.camera.front.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.front.xml \
    frameworks/native/data/etc/android.hardware.camera.full.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.full.xml \
    frameworks/native/data/etc/android.hardware.camera.raw.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.raw.xml \
    frameworks/native/data/etc/android.hardware.ethernet.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.ethernet.xml \
    frameworks/native/data/etc/android.hardware.faketouch.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.faketouch.xml \
    frameworks/native/data/etc/android.hardware.location.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.location.xml \
    frameworks/native/data/etc/android.hardware.location.gps.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.location.gps.xml \
    frameworks/native/data/etc/android.hardware.opengles.aep.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.opengles.aep.xml \
    frameworks/native/data/etc/android.hardware.vulkan.compute-0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.compute-0.xml \
    frameworks/native/data/etc/android.hardware.vulkan.level-1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.level.xml \
    frameworks/native/data/etc/android.hardware.vulkan.version-1_0_3.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.version.xml \
    frameworks/native/data/etc/android.hardware.sensor.accelerometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.accelerometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.compass.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.compass.xml \
    frameworks/native/data/etc/android.hardware.sensor.gyroscope.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.gyroscope.xml \
    frameworks/native/data/etc/android.hardware.sensor.light.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.light.xml \
    frameworks/native/data/etc/android.hardware.sensor.proximity.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.proximity.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.distinct.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.distinct.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml \
    frameworks/native/data/etc/android.hardware.usb.accessory.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.accessory.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.hardware.wifi.direct.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.direct.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/handheld_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/handheld_core_hardware.xml \
    frameworks/native/data/etc/tablet_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/tablet_core_hardware.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepcounter.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepcounter.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepdetector.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepdetector.xml \
    frameworks/native/data/etc/android.software.freeform_window_management.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.freeform_window_management.xml\
    frameworks/native/data/etc/android.hardware.sensor.stepcounter.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepcounter.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepdetector.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepdetector.xml \
    frameworks/native/data/etc/android.software.app_widgets.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.app_widgets.xml

PRODUCT_CHARACTERISTICS := tablet

# PHS
# mocha (A13): el modulo de device/xiaomi/mocha/nvphs/Android.mk se llama `nvphsd.conf`
# (LOCAL_MODULE) y su SRC es nvphsd.tn8.conf; el nombre `nvphsd.tn8.conf` no es un modulo.
PRODUCT_PACKAGES += \
    nvphsd.conf

# Power
# mocha (A13): fuera `power.tegra`: no existe ese modulo en el tree (el HAL de energia de este
# device es el nuestro, android.hardware.power@1.0-service.mocha en hidl/power, que enlaza
# vendor.lineage.power@1.0 aportado por patches/hardware/lineage/interfaces).
PRODUCT_PACKAGES += \
    android.hardware.power@1.0-service.mocha

# Ship libprotobuf-cpp-lite-v29.so for fix _ZN6google8protobuf8internal13empty_string_E
PRODUCT_COPY_FILES += \
    prebuilts/vndk/v29/arm/arch-arm-armv7-a-neon/shared/vndk-core/libprotobuf-cpp-lite.so:$(TARGET_COPY_OUT_VENDOR)/lib/libprotobuf-cpp-lite-v29.so \

# Product
PRODUCT_CHARACTERISTICS := tablet

# Ramdisk
# mocha (A13): fuera `init.ussrd.rc`, `ussrd.conf` y `ussr_setup`: el bloque de
# initfiles/Android.mk que construia init.ussrd.rc esta comentado y no hay modulos para
# ussrd.conf/ussr_setup en todo el arbol (0 coincidencias en Android.bp/Android.mk).
# Los blobs /system/etc/ussrd.conf del volcado stock siguen instalandose por PRODUCT_COPY_FILES
# en vendor/xiaomi/mocha/mocha-vendor.mk; lo que no existe es el daemon ni su rc.
PRODUCT_PACKAGES += \
    fstab.tn8 \
    init.cal.rc \
    init.comms.rc \
    init.hdcp.rc \
    init.t124.rc \
    init.tegra.rc \
    init.tlk.rc \
    init.tn8.rc \
    init.tn8.usb.rc \
    init.tn8_common.rc \
    power.tn8.rc \
    power.mocha.rc \
    ueventd.tn8.rc \
    init.nvgpu_shims.rc

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/initfiles/init.renderer.sh:$(TARGET_COPY_OUT_VENDOR)/bin/init.renderer.sh

# Sensors
PRODUCT_PACKAGES += \
    android.hardware.sensors@1.0-impl \
    android.hardware.sensors@1.0-service \
    sensors.tegra

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/sensors/_hals.conf:$(TARGET_COPY_OUT_VENDOR)/etc/sensors/_hals.conf

# Soong namespaces
PRODUCT_SOONG_NAMESPACES += device/xiaomi/mocha
# MOCHA-A14 (Fase 4): el namespace packages/apps/FMRadio/jni/fmr NO se lista
# aquí a propósito. Su libfmjni (JNI genérica de AOSP) choca por nombre con
# la libfmjni de Broadcom (hardware/broadcom/fm/libfmjni, módulo make) que es
# la que empareja con FmNative (System.loadLibrary("fmjni"),
# FmNative.java:24) — ver parche de registro patches/packages/apps/FMRadio/
# y bitácora entrada 18. Exportarlo a kati (PRODUCT_SOONG_NAMESPACES)
# provoca "MODULE.TARGET.SHARED_LIBRARIES.libfmjni already defined".

# System properties
-include $(LOCAL_PATH)/system_prop.mk

# Thermal
PRODUCT_PACKAGES += \
    android.hardware.thermal@1.0-impl \
    android.hardware.thermal@1.0-service \
    thermalhal.tn8.xml

# TimeKeep
# mocha (A13): fuera `timekeep` y `TimeKeep`. A13 elimina system/extras/timekeep (no hay
# modulo en todo el arbol). El reloj del kernel sigue sincronizandose por el propio driver
# tegra; si algun dia hace falta, habria que traerlo como modulo propio en el DT.

# Trust HAL
# MOCHA-A14 (Fase 1): fuera vendor.lineage.trust@1.0-service -- el modulo no existe en
# A14, no se declara en manifest.xml (servicio sin declarador) y su politica
# (sepolicy/lineage/vendor/hal_trust_default.te) esta inerte: ese directorio no esta en
# BOARD_VENDOR_SEPOLICY_DIRS. Si algun dia hiciera falta, se portaria al DT.

# Touch
PRODUCT_PACKAGES += \
    vendor.lineage.touch@1.0-service.mocha

# USB HAL
# MOCHA-A14 (Fase 1): @1.0-service.basic -> @1.3-service.basic. El modulo 1.0-basic se
# borro en A14; el sustituto vive en hardware/lineage/interfaces/usb/1.3-basic
# (Android.bp:17, nombre verificado 2026-12-13) y trae su propio rc. mocha no declara
# usb en manifest.xml: el servicio queda como binario huerfano, aceptable en modo
# LEGACY (auditoria 06 s2).
PRODUCT_PACKAGES += \
    android.hardware.usb@1.3-service.basic

# ==== MOCHA-A13: nota sobre adb por USB ==============================
# El adbd de A12/A13 (packages/modules/adb/daemon/usb.cpp) SOLO sabe hablar con el
# gadget por AIO (io_submit sobre /dev/usb-ffs/adb/ep{0,1,2}). El f_fs de este kernel
# 3.10 (drivers/usb/gadget/f_fs.c: ffs_epfile_operations) no define .aio_read/.aio_write,
# solo .read/.write -> io_submit devuelve EINVAL y adbd cierra el transporte
# ("UsbFfs: connection terminated: failed to submit read: Invalid argument"); el host
# enumerate el gadget pero ve el equipo como "offline" (por eso el adb de TWRP, que usa
# lecturas sincronas, si funciona).
# La propiedad ro.adb.nonblocking_ffs del A9/A10 ya NO existe en A13, asi que se quito.
# Opciones pendientes para adb por USB:
#   1) retropalpar al kernel el soporte AIO de f_fs (es lo que hicieron los puertos de
#      dispositivos legacy: ffs_epfile_io(struct file*, struct ffs_io_data*) + is_aio), o
#   2) parchear adbd para usar read/write sincronos en el endpoint.
# Mientras tanto se habilita adb por TCP en init.tn8.rc (no pasa por f_fs).
# =====================================================================

# Vibrator
PRODUCT_PACKAGES += \
    android.hardware.vibrator@1.0-service.mocha

# Vendor seccomp policy files for media components:
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/seccomp/mediacodec.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/mediacodec.policy

# Widevine DRM
# mocha (A13): fuera `libprotobuf_shim`: no hay ningun modulo con ese nombre en el arbol.
# El shim de protobuf que necesita el stack Widevine stock se resuelve instalando la variant
# v29 de libprotobuf-cpp-lite (ver el PRODUCT_COPY_FILES de prebuilts/vndk/v29 mas arriba).

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/seccomp/mediacodec.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/mediacodec.policy

# Wifi
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/wifi/dhcpcd.conf:$(TARGET_COPY_OUT_VENDOR)/etc/dhcpcd/dhcpcd.conf

# Wifi (All Shield devices xurrently use broadcom wifi / bluetooth modules)
    $(call inherit-product-if-exists, hardware/broadcom/wlan/bcmdhd/config/config-bcm.mk)
    $(call inherit-product-if-exists, hardware/broadcom/wlan/bcmdhd/firmware/bcm4354/device-bcm.mk)

# MOCHA-A14 (Fase 1): fuera android.hardware.wifi@1.0-service -- el modulo no existia
# en A14 (hardware/interfaces ya no trae default/). Fase 3.5 (2026-12-14): PORTADO
# al DT en wifi-hal/ desde hardware/interfaces/wifi/1.6/default de 20.0 (la
# evidencia muestra que A13 usaba ESE y no el 1.0-legacy de hardware/lineage --
# ver cabecera de wifi-hal/Android.mk y bitacora Entrada 14). Se conserva el
# nombre de modulo original (no .mocha) para que la etiqueta
# hal_wifi_default_exec del file_contexts de plataforma
# (system/sepolicy/vendor/file_contexts:128-129) siga emparejando; no hace
# falta entrada en manifest.xml (fragmento VINTF via LOCAL_VINTF_FRAGMENTS,
# mismo mecanismo que A13) ni sepolicy extra (misc_hal.te:7-8 ya trae las
# reglas hal_wifi_default). hostapd/wpa_supplicant/conn_init siguen (existen
# en A14).
PRODUCT_PACKAGES += \
    android.hardware.wifi@1.0-service \
    hostapd \
    conn_init \
    wpa_supplicant \
    wpa_supplicant.conf


# Camera app
PRODUCT_PACKAGES += \
    Camera2

# Vendor security patch level

PRODUCT_PROPERTY_OVERRIDES += \
    ro.lineage.build.vendor_security_patch=2018-01-05 \
    ro.vendor.build.security_patch=2018-01-05

# Puerta de registro (T-02): un brunch de mocha no arranca si el registro de parches no
# reproduce el arbol.  Ver patches/README.md y patches/check.sh.
include $(LOCAL_PATH)/patches/registry_gate.mk

# ==== MOCHA-A13 (cuarentena de camara para estabilizar el arranque) =========
# El provider de camara revienta con SIGSEGV nada mas arrancar y entra en crash-loop
# cada 2 s (arrastra a cameraserver/system_server y machaca tombstoned). Para validar el
# resto del arranque se saca el frente de camara del producto Y de la entrada VINTF de
# manifest.xml (declarar una instancia sin binario hace fallar el chequeo de
# compatibilidad VINTF de A13). Los modulos tampoco se definen: ver camera/Android.mk,
# puerta con MOCHA_CAMERA_OFF.
# Reactivar: MOCHA_CAMERA_OFF := false y descomentar el bloque <hal> en manifest.xml.
MOCHA_CAMERA_OFF := false
ifeq ($(MOCHA_CAMERA_OFF),true)
PRODUCT_PACKAGES := $(filter-out \
    android.hardware.camera.provider@2.4-service \
    android.hardware.camera.provider@2.4-impl \
    camera.device@1.0-impl \
    camera.tegra \
    camera.mocha \
    libbeautify \
    libmocha_cpp_shim \
, $(PRODUCT_PACKAGES))
endif
# ============================================================================

# ==== MOCHA-K178: UI apps que faltaban en PRODUCT_PACKAGES ==================
# SystemUI existe en frameworks/base/packages/SystemUI pero nunca se compilaba
# porque solo estaba en PRODUCT_DEXPREOPT_SPEED_APPS, no en PRODUCT_PACKAGES.
# Trebuchet (launcher de LineageOS) ya estaba en el árbol pero tampoco se compilaba.
PRODUCT_PACKAGES += \
    SystemUI \
    Trebuchet
# ============================================================================
