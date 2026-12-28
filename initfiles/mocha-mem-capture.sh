#!/system/bin/sh
# MOCHA-A14 (K140): captura de boot ENRIQUECIDA. El boot K139 se cuelga (pantalla
# negra) sin dejar ANR/tombstone/dropbox => hay que VER donde se detiene. Esta
# version ademas del RSS/memoria (K137) vuelca cada 2s:
#   - estado de los servicios de init (getprop init.svc.*)  -> que servicio no arranca
#   - /proc/loadavg y /proc/stat (cpu iowait)               -> si es CPU/IO bound
#   - pila del hilo principal de system_server (/proc/<pid>/wchan + stack)
# Se vuelca a /cache/boot_trace.txt. Dura ~6 min (180 iteraciones x 2s).
# MOCHA-A14 (K160): se anade a cada iteracion el estado USB (sys.usb.config /
# sys.usb.state / persist.sys.usb.config, nodo /sys/class/android_usb/android0,
# init.svc.adbd, rndis0) y el estado de display (backlight, fb0/blank). Motivo:
# el sistema arranca (boot_completed) pero el gadget RNDIS no se habilita (sin
# enumeracion USB) y la logcat muestra 'UsbDeviceManager: usb gadget hidl hal
# service not found' (android.hardware.usb.gadget no esta en el manifest). Hay
# que VER si sys.usb.config llega a rndis,adb y si el nodo android_usb se
# habilita, para separar 'el trigger init no dispara' de 'el gadget no se activa'.
OUT=/cache/boot_trace.txt
N=0
while [ $N -lt 180 ]; do
    {
        echo "=== $(date '+%H:%M:%S') iter=$N ==="
        grep -E "MemTotal|MemFree|MemAvailable|SwapFree" /proc/meminfo 2>/dev/null
        echo "loadavg: $(cat /proc/loadavg 2>/dev/null)"
        echo "--- init.svc (servicios NO running) ---"
        getprop 2>/dev/null | grep "init.svc" | grep -v "running" | head -20
        echo "--- top RSS ---"
        ps -eo pid,rss,comm --sort=-rss 2>/dev/null | head -12
        echo "--- USB (K160) ---"
        echo "sys.usb.config=$(getprop sys.usb.config 2>/dev/null) sys.usb.state=$(getprop sys.usb.state 2>/dev/null) persist.sys.usb.config=$(getprop persist.sys.usb.config 2>/dev/null)"
        echo "android_usb enable=$(cat /sys/class/android_usb/android0/enable 2>/dev/null) functions=$(cat /sys/class/android_usb/android0/functions 2>/dev/null) state=$(cat /sys/class/android_usb/android0/state 2>/dev/null)"
        echo "init.svc.adbd=$(getprop init.svc.adbd 2>/dev/null) rndis0_operstate=$(cat /sys/class/net/rndis0/operstate 2>/dev/null)"
        echo "--- Display (K160) ---"
        for bl in /sys/class/backlight/*; do
            if [ -d "$bl" ]; then
                echo "backlight $bl: brightness=$(cat $bl/brightness 2>/dev/null) max=$(cat $bl/max_brightness 2>/dev/null) bl_power=$(cat $bl/bl_power 2>/dev/null)"
            fi
        done
        echo "fb0_blank=$(cat /sys/class/graphics/fb0/blank 2>/dev/null)"
        echo "--- UI (K163) ---"
        echo "boot_completed=$(getprop sys.boot_completed 2>/dev/null)"
        echo "launcher_pids=$(ps -A 2>/dev/null | grep -iE 'trebuchet|launcher' | grep -v grep | awk '{print $2}' | tr '\n' ' ')"
        echo "systemui_pids=$(ps -A 2>/dev/null | grep -i 'com.android.systemui' | grep -v grep | awk '{print $2}' | tr '\n' ' ')"
        echo ""
    } >> $OUT 2>/dev/null

    N=$((N+1))
    sleep 2
done
echo "mocha K140: captura completada" > /dev/kmsg 2>/dev/null
