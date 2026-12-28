#!/system/bin/sh
# MOCHA-A14 (Fase 5, entrada 47 — diagnóstico): vuelca el log del kernel a
# /cache/screen_log.txt cada 2 s. Motivo: en los hangs de arranque el USB no
# enumera (medido en los boots #4/#5/#6) y logcat/dmesg en vivo se pierden,
# mientras que /cache sobrevive (ya contiene recovery/last_log.gz) y se puede
# leer desde TWRP o adb posterior. dmesg vuelca el buffer COMPLETO en cada
# iteración (overwrite: sin duplicados, siempre fresco <=2 s; el buffer son
# 2 MB: CONFIG_LOG_BUF_SHIFT=21 en tegra12_android_defconfig). Bucle
# resiliente: mientras /cache no esté montado la redirección falla en silencio
# y el bucle reintenta solo (nunca termina, así que init no lo reinicia en
# bucle ni lo marca critical).
# SELinux: dominio shell (el servicio ejecuta /system/bin/sh sin seclabel;
# transición desde shell_exec, system/sepolicy/private/file_contexts:269);
# dmesg usa syslog(2), no /dev/kmsg, así que sólo se necesita permiso de
# escritura sobre cache_file (reglas en sepolicy/mocha/screen_log.te).
while true; do
    dmesg > /cache/screen_log.txt 2>/dev/null
    sleep 2
done
