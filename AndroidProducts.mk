#
# Copyright (C) 2018 The LineageOS Project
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

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/lineage_mocha.mk
    
# MOCHA-A14: el lunch de A14 exige <product>-<release>-<variant> (3 partes;
# build/make/envsetup.sh:828-832 rechaza el formato de 2 partes de A13 con
# "Invalid lunch combo"). La release la declara Lineage en
# vendor/lineage/release/release_config_map.mk:20 (declare-release-config ap2a
# -> build_config/ap2a.scl) y vendor/lineage/vars/aosp_target_release=ap2a;
# BUILD_ID resultante: AP2A.240905.003. Medido 2026-12-14:
# lunch lineage_mocha-ap2a-userdebug OK (TARGET_ARCH=arm cortex-a15).
COMMON_LUNCH_CHOICES := \
    lineage_mocha-ap2a-user \
    lineage_mocha-ap2a-userdebug \
    lineage_mocha-ap2a-eng
