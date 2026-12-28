# Copyright (C) 2016 The Android Open Source Project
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
# ============================================================================
# MOCHA-A14 (Fase 3.5, auditoria 04 §5 / 06 §3): port del HAL Wi-Fi legacy HIDL.
#
# Origen: hardware/interfaces/wifi/1.6/default de 20.0. En A14 ese directorio
# default/ YA NO EXISTE (hardware/interfaces conserva solo interfaces 1.0-1.6 +
# aidl + common + apex), y el servicio Wi-Fi de A14 es AIDL (apex
# com.android.hardware.wifi) -- bcmdhd (BCM4350/4354) solo habla HIDL, asi que
# sin este servicio no hay Wi-Fi.
#
# Evidencia del origen real en A13: mocha.mk de 20.0 (linea 473) incluia
# "android.hardware.wifi@1.0-service", modulo definido en
# hardware/interfaces/wifi/1.6/default/Android.mk:96. El "1.0-legacy" de
# hardware/lineage/interfaces NO se uso en ningun producto de A13 (sus modulos
# llevan sufijo .legacy y no se referencian). Por eso se portó 1.6/default y no
# 1.0-legacy (la auditoria 04 §5 daba ambas opciones; 06 §3 recomendaba la
# primera -- corregido con evidencia).
#
# Se CONSERVAN los nombres de modulo originales (android.hardware.wifi@1.0-
# service, -service-lib, -service-lazy) a proposito, no ".mocha" como proponia
# el TODO de Fase 1: el file_contexts de plataforma
# (system/sepolicy/vendor/file_contexts:128-129) etiqueta
# /(vendor|system/vendor)/bin/hw/android.hardware.wifi@1.0-service como
# hal_wifi_default_exec, y el dominio hal_wifi_default existe en A14
# (system/sepolicy/vendor/hal_wifi_default.te) -- renombrar el binario romperia
# la etiqueta y la transicion de dominio bajo enforcing. Las reglas extra del DT
# (misc_hal.te:7-8: sysfs write + system_data_root_file read para
# hal_wifi_default) sobreviven en el port del DT.
#
# Cambios respecto al original (minimos):
#   - fuera tests/, OWNERS, THREADING.README y Android.bp (evitar dobles
#     definiciones soong/make; el DT compila con make via all-makefiles-under
#     de device/xiaomi/mocha/Android.mk:19).
#   - fuera LOCAL_LICENSE_KINDS/CONDITIONS/NOTICE_FILE (el NOTICE relativo
#     ../../../NOTICE no existe en el DT; los modulos del DT no llevan campos
#     de licencia).
#   - comentario de cabecera (esto). El resto (fuentes, rc, xml) identico al
#     de 20.0.
#
# VINTF: el fragmento android.hardware.wifi@1.0-service.xml (IWifi @1.6
# hwbinder/default) se instala via LOCAL_VINTF_FRAGMENTS (mecanismo vivo en
# A14: build/make/core/base_rules.mk:535-552 -> $(TARGET_OUT_VENDOR_ETC)/
# vintf/manifest/). El manifest.xml del DT NO lleva entrada wifi: tampoco la
# tenia el de 20.0 (mismo mecanismo, probado en A13 hasta BOOT_COMPLETED).
#
# Cadena en runtime (A13 medida): framework (WifiHalHidlImpl -- A14 lo elige
# cuando el servicio HIDL esta declarado: WifiHal.java:133-138 y
# serviceDeclared() chequea android.hardware.wifi@1.0::IWifi/default en
# servicemanager) -> este servicio -> nl80211/libnl contra bcmdhd. El factory
# (wifi_legacy_hal_factory.cpp) hace dlopen de un HAL vendor descrito en XML;
# en mocha no hay ninguno instalado (libwifi-hal-bcm no se paquetea en ningun
# producto de 20.0/21.0) -> cae a los stubs (wifi_legacy_hal_stubs.cpp) +
# camino generico nl80211, que es el que dio Wi-Fi funcional en A13 (tras el
# fix IFA_FLAGS de Connectivity, Entrada 11 de bitacora).
#
# Dependencias verificadas presentes en A14 (2026-12-14):
#   libbase libcutils libhidlbase liblog libnl libutils libxml2 (external/libnl
#   y external/libxml2 presentes), android.hardware.wifi@1.0..1.6
#   (hardware/interfaces/wifi/1.0-1.6), libwifi-hal (frameworks/opt/net/wifi/
#   libwifi_hal/Android.bp:209, export_include_dirs include/ con
#   wifi_hal/driver_tool.h + hal_tool.h), libwifi-system-iface
#   (frameworks/opt/net/wifi/libwifi_system_iface/Android.bp:34),
#   hardware_legacy/wifi_hal.h (hardware/libhardware_legacy/include/; mismo
#   mecanismo de resolucion que A13 -- build/make/core/pathmap.mk:41 identico
#   en ambos arboles).
# Pendiente de build (Fase 4): deriva A13->A14 en cabeceras de libwifi-hal;
# wpa_supplicant A14 contra bcmdhd (el parche wlan del registro ya se re-porto
# en Fase 2, Entrada 3 de bitacora).
# ============================================================================
LOCAL_PATH := $(call my-dir)

###
### android.hardware.wifi static library
###
include $(CLEAR_VARS)
LOCAL_MODULE := android.hardware.wifi@1.0-service-lib
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_PROPRIETARY_MODULE := true
LOCAL_CPPFLAGS := -Wall -Werror -Wextra
ifdef WIFI_HAL_INTERFACE_COMBINATIONS
LOCAL_CPPFLAGS += -DWIFI_HAL_INTERFACE_COMBINATIONS="$(WIFI_HAL_INTERFACE_COMBINATIONS)"
endif
ifdef WIFI_HIDL_FEATURE_AWARE
LOCAL_CPPFLAGS += -DWIFI_HIDL_FEATURE_AWARE
endif
ifdef WIFI_HIDL_FEATURE_DUAL_INTERFACE
LOCAL_CPPFLAGS += -DWIFI_HIDL_FEATURE_DUAL_INTERFACE
endif
ifdef WIFI_HIDL_FEATURE_DISABLE_AP
LOCAL_CPPFLAGS += -DWIFI_HIDL_FEATURE_DISABLE_AP
endif
ifdef WIFI_HIDL_FEATURE_DISABLE_AP_MAC_RANDOMIZATION
LOCAL_CPPFLAGS += -DWIFI_HIDL_FEATURE_DISABLE_AP_MAC_RANDOMIZATION
endif
ifdef WIFI_AVOID_IFACE_RESET_MAC_CHANGE
LOCAL_CPPFLAGS += -DWIFI_AVOID_IFACE_RESET_MAC_CHANGE
endif
ifdef WIFI_FORCE_DISABLE_HIDLCHIPCAPS
LOCAL_CPPFLAGS += -DWIFI_FORCE_DISABLE_HIDLCHIPCAPS=${WIFI_FORCE_DISABLE_HIDLCHIPCAPS}
endif
ifdef WIFI_FORCE_DISABLE_HIDLSTAIFACECAPS
LOCAL_CPPFLAGS += -DWIFI_FORCE_DISABLE_HIDLSTAIFACECAPS=${WIFI_FORCE_DISABLE_HIDLSTAIFACECAPS}
endif
# Allow implicit fallthroughs in wifi_legacy_hal.cpp until they are fixed.
LOCAL_CFLAGS += -Wno-error=implicit-fallthrough
LOCAL_SRC_FILES := \
    hidl_struct_util.cpp \
    hidl_sync_util.cpp \
    ringbuffer.cpp \
    wifi.cpp \
    wifi_ap_iface.cpp \
    wifi_chip.cpp \
    wifi_feature_flags.cpp \
    wifi_iface_util.cpp \
    wifi_legacy_hal.cpp \
    wifi_legacy_hal_factory.cpp \
    wifi_legacy_hal_stubs.cpp \
    wifi_mode_controller.cpp \
    wifi_nan_iface.cpp \
    wifi_p2p_iface.cpp \
    wifi_rtt_controller.cpp \
    wifi_sta_iface.cpp \
    wifi_status_util.cpp
LOCAL_SHARED_LIBRARIES := \
    libbase \
    libcutils \
    libhidlbase \
    liblog \
    libnl \
    libutils \
    libwifi-hal \
    libwifi-system-iface \
    libxml2 \
    android.hardware.wifi@1.0 \
    android.hardware.wifi@1.1 \
    android.hardware.wifi@1.2 \
    android.hardware.wifi@1.3 \
    android.hardware.wifi@1.4 \
    android.hardware.wifi@1.5 \
    android.hardware.wifi@1.6
LOCAL_C_INCLUDES += $(TOP)/external/libxml2/include
LOCAL_EXPORT_C_INCLUDE_DIRS := $(LOCAL_PATH)
include $(BUILD_STATIC_LIBRARY)

###
### android.hardware.wifi daemon
###
include $(CLEAR_VARS)
LOCAL_MODULE := android.hardware.wifi@1.0-service
LOCAL_VINTF_FRAGMENTS := android.hardware.wifi@1.0-service.xml
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_PROPRIETARY_MODULE := true
LOCAL_CPPFLAGS := -Wall -Werror -Wextra
LOCAL_SRC_FILES := \
    service.cpp
LOCAL_SHARED_LIBRARIES := \
    libbase \
    libcutils \
    libhidlbase \
    liblog \
    libnl \
    libutils \
    libwifi-hal \
    libwifi-system-iface \
    libxml2 \
    android.hardware.wifi@1.0 \
    android.hardware.wifi@1.1 \
    android.hardware.wifi@1.2 \
    android.hardware.wifi@1.3 \
    android.hardware.wifi@1.4 \
    android.hardware.wifi@1.5 \
    android.hardware.wifi@1.6
LOCAL_STATIC_LIBRARIES := \
    android.hardware.wifi@1.0-service-lib
LOCAL_INIT_RC := android.hardware.wifi@1.0-service.rc
include $(BUILD_EXECUTABLE)

###
### android.hardware.wifi daemon
###
include $(CLEAR_VARS)
LOCAL_MODULE := android.hardware.wifi@1.0-service-lazy
LOCAL_VINTF_FRAGMENTS := android.hardware.wifi@1.0-service.xml
LOCAL_OVERRIDES_MODULES := android.hardware.wifi@1.0-service
LOCAL_CFLAGS := -DLAZY_SERVICE
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_PROPRIETARY_MODULE := true
LOCAL_CPPFLAGS := -Wall -Werror -Wextra
LOCAL_SRC_FILES := \
    service.cpp
LOCAL_SHARED_LIBRARIES := \
    libbase \
    libcutils \
    libhidlbase \
    liblog \
    libnl \
    libutils \
    libwifi-hal \
    libwifi-system-iface \
    libxml2 \
    android.hardware.wifi@1.0 \
    android.hardware.wifi@1.1 \
    android.hardware.wifi@1.2 \
    android.hardware.wifi@1.3 \
    android.hardware.wifi@1.4 \
    android.hardware.wifi@1.5 \
    android.hardware.wifi@1.6
LOCAL_STATIC_LIBRARIES := \
    android.hardware.wifi@1.0-service-lib
LOCAL_INIT_RC := android.hardware.wifi@1.0-service-lazy.rc
include $(BUILD_EXECUTABLE)

###
### android.hardware.wifi unit tests.
###
include $(CLEAR_VARS)
LOCAL_MODULE := android.hardware.wifi@1.0-service-tests
LOCAL_PROPRIETARY_MODULE := true
LOCAL_CPPFLAGS := -Wall -Werror -Wextra
LOCAL_SRC_FILES := \
    tests/hidl_struct_util_unit_tests.cpp \
    tests/main.cpp \
    tests/mock_interface_tool.cpp \
    tests/mock_wifi_feature_flags.cpp \
    tests/mock_wifi_iface_util.cpp \
    tests/mock_wifi_legacy_hal.cpp \
    tests/mock_wifi_mode_controller.cpp \
    tests/ringbuffer_unit_tests.cpp \
    tests/wifi_nan_iface_unit_tests.cpp \
    tests/wifi_chip_unit_tests.cpp \
    tests/wifi_iface_util_unit_tests.cpp
LOCAL_STATIC_LIBRARIES := \
    libgmock \
    libgtest \
    android.hardware.wifi@1.0 \
    android.hardware.wifi@1.1 \
    android.hardware.wifi@1.2 \
    android.hardware.wifi@1.3 \
    android.hardware.wifi@1.4 \
    android.hardware.wifi@1.5 \
    android.hardware.wifi@1.6 \
    android.hardware.wifi@1.0-service-lib
LOCAL_SHARED_LIBRARIES := \
    libbase \
    libcutils \
    libhidlbase \
    liblog \
    libnl \
    libutils \
    libwifi-hal \
    libwifi-system-iface
include $(BUILD_NATIVE_TEST)
