LOCAL_PATH:= $(call my-dir)

PROTOBUF_SYMLINK := $(TARGET_OUT_VENDOR)/lib/libprotobuf-cpp-lite-3.9.1.so
$(PROTOBUF_SYMLINK):
	$(hide) mkdir -p $(TARGET_OUT_VENDOR)/lib
	$(hide) ln -sf /system/lib/libprotobuf-cpp-lite.so $@

ALL_DEFAULT_INSTALLED_MODULES += $(PROTOBUF_SYMLINK)

# Vendor-side alias so the NVIDIA camera stack resolves libcamera_client.so
# against our legacy-ABI reimplementation (libmocha_camera) instead of the
# Android 12 system library, which has an incompatible ABI for vendor modules.
LIBCAMERA_SYMLINK := $(TARGET_OUT_VENDOR)/lib/libcamera_client.so
$(LIBCAMERA_SYMLINK):
	$(hide) mkdir -p $(TARGET_OUT_VENDOR)/lib
	$(hide) ln -sf libmocha_camera.so $@

ALL_DEFAULT_INSTALLED_MODULES += $(LIBCAMERA_SYMLINK)

## libshim_atomic
include $(CLEAR_VARS)
LOCAL_SRC_FILES := atomic.cpp
LOCAL_MODULE := libshim_atomic
LOCAL_MODULE_CLASS := SHARED_LIBRARIES
LOCAL_CFLAGS := -O3 -Wno-unused-variable -Wno-unused-parameter
# MOCHA-A14 (K-112, entrada 69): DF_1_GLOBAL es OBLIGATORIO -- bionic construye
# el alcance de reubicacion (linker.cpp:1858 get_global_group + local_group) con
# linker_namespaces.cpp:127-135: "main executable, LD_PRELOADs y librerias con
# la bandera ELF DF_1_GLOBAL"; RTLD_GLOBAL (dlopen) NO cuenta ahi (solo
# get_shared_group, no usado en relocations). Medido boots #16/#17/#18: el shim
# cargado via android_load_sphal_library(RTLD_GLOBAL) en el ns "default" (mismo
# ns que el blob, rama sphal:/vendor/lib OK) PERO sin DF_1_GLOBAL -> el blob
# (hwcomposer/gralloc.tegra.so) sigue sin localizar android_atomic_*
# ("cannot locate symbol"). Con -Wl,-z,global se marca DF_1_GLOBAL en
# DT_FLAGS_1 (verificado con lld del arbol: "NOW GLOBAL"; patron ya usado en
# bionic/tests/libs/Android.bp) -> el shim entra en get_global_group() del ns
# "default" -> la reubicacion del blob lo encuentra. K-111 (orden de carga sphal
# /vendor/lib) se conserva: el shim debe estar en el ns del blob antes de
# reubicarlo.
LOCAL_LDFLAGS += -Wl,-z,global
LOCAL_PROPRIETARY_MODULE := true
include $(BUILD_SHARED_LIBRARY)

include $(CLEAR_VARS)
LOCAL_SRC_FILES := stdio_vsnprintf.cpp
LOCAL_C_INCLUDES := \
    bionic/libc \
    bionic/libc/stdio \
    bionic/libc/async_safe/include
LOCAL_SHARED_LIBRARIES := liblog
LOCAL_MODULE := libs
LOCAL_MODULE_TAGS := optional
LOCAL_LDFLAGS_arm += -Wl,--version-script,$(LOCAL_PATH)/stdio_vsnprintf.arm.map
include $(BUILD_SHARED_LIBRARY)

include $(CLEAR_VARS)
LOCAL_SRC_FILES := zygote_whitelist.cpp
LOCAL_C_INCLUDES := frameworks/base/core/jni \
                    system/core/base/include \
                    system/libbase/include
ifneq ($(ZYGOTE_WHITELIST_PATH_EXTRA),)
    LOCAL_CFLAGS += -DPATH_WHITELIST_EXTRA=$(ZYGOTE_WHITELIST_PATH_EXTRA)
endif
LOCAL_SHARED_LIBRARIES := liblog
LOCAL_MODULE := libshim_zw
LOCAL_MODULE_TAGS := optional
include $(BUILD_SHARED_LIBRARY)

# libnvomxadaptor_shim
include $(CLEAR_VARS)
LOCAL_SRC_FILES := libnvomxadaptor_shim.cpp
LOCAL_SHARED_LIBRARIES := libui libgui libstagefright_foundation
LOCAL_C_INCLUDES := frameworks/native/include frameworks/av/include frameworks/av/media/ndk/include
LOCAL_CFLAGS := -Wno-unused-private-field
LOCAL_MODULE := libnvomxadaptor_shim
LOCAL_MODULE_TAGS := optional
include $(BUILD_SHARED_LIBRARY)

include $(CLEAR_VARS)

LOCAL_SRC_FILES := \
    camera_shim.cpp

LOCAL_SHARED_LIBRARIES := \
    libgui \
    libui

LOCAL_C_INCLUDES := \
    frameworks/native/include

LOCAL_MODULE := libshim_camera
LOCAL_MODULE_TAGS := optional
LOCAL_MULTILIB := 32
LOCAL_VENDOR_MODULE := true

include $(BUILD_SHARED_LIBRARY)