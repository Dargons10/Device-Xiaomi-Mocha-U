#!/system/bin/sh
# MOCHA (29-dic-2026): fix del governor devfreq de la GPU — enfoque CORRECTO.
#
# BASE: commit 45e9d49 del repo de referencia 380583067/Device-Xiaomi-Mocha-
# Nexus9EGL-U ("initfiles: keep the podgov governor instead of switching it at
# boot"). Probado en dispositivo de referencia: GPU a 756 MHz estables, sin
# panic, sin parpadeo.
#
# POR QUÉ ASÍ (leccionesmedidas 28-29-dic en nuestra tablet):
#  1) nvhost_podgov es el governor de esta placa. CAMBIARLO (a performance o
#     simple_ondemand) racea con nvhost_pod_exit(): este solo llama a
#     cancel_delayed_work() (asincrono) y libera el estado del governor, tras lo
#     cual un callback de idle_timer puede correr con puntero NULL y PANICAR el
#     kernel. Esto explica los bloqueos aleatorios que teniamos.
#  2) simple_ondemand NO escala en esta placa: min_freq se ignora (medido:
#     min_freq=396000000 con cur_freq=72000000). Mismo comportamiento que
#     podgov sin el request de usuario.
#  3) La forma SEGURA de subir la GPU es el control de USUARIO de podgov:
#     user=1 + freq_request=852000000 en el dispositivo padre
#     (/sys/devices/platform/host1x/gk20a.0/). Esto clava la GPU a ~756 MHz
#     sin deshacer el governor.
#
# El nodo /sys/class/devfreq/gk20a.0 no existe cuando init dispara "on boot"
# (~T+110 s): el probe del GPU va detras. Por eso este script ESPERA al nodo
# (bucle con timeout) antes de tocar nada. Idempotente.

DEV=/sys/class/devfreq/gk20a.0
GOV=$DEV/governor
POD=/sys/devices/platform/host1x/gk20a.0

# Esperar (hasta ~60 s) a que exista el nodo devfreq del GPU.
i=0
while [ ! -d "$DEV" ] && [ $i -lt 120 ]; do
    sleep 0.5
    i=$((i + 1))
done
[ -d "$DEV" ] || { echo "mocha_gpu_devfreq: $DEV no aparece tras 60 s" > /dev/kmsg; exit 1; }

# Opt-out explicito para depuracion.
[ "$(getprop persist.mocha.gpu.governor)" = "off" ] && exit 0

# 1) MANTENER nvhost_podgov. Entrar en podgov es seguro; salir de el NO.
#    Escribir el governor actual es un no-op.
if [ -w "$GOV" ]; then
    echo nvhost_podgov > "$GOV" 2>/dev/null
fi

# 2) Esperar a los atributos de control de usuario de podgov (dispositivo padre).
j=0
while { [ ! -w "$POD/user" ] || [ ! -w "$POD/freq_request" ]; } && [ $j -lt 10 ]; do
    sleep 1
    j=$((j + 1))
done

# 3) Activar el control de usuario y pedir 852 MHz -> se clava a ~756 MHz.
if [ -w "$POD/user" ]; then
    echo 1 > "$POD/user" 2>/dev/null
fi
if [ -w "$POD/freq_request" ]; then
    echo 852000000 > "$POD/freq_request" 2>/dev/null
fi

# Log del estado alcanzado (visible en dmesg / logcat).
if [ -r "$DEV/cur_freq" ]; then
    echo "mocha_gpu_devfreq: gov=$(cat "$GOV" 2>/dev/null) user=$(cat "$POD/user" 2>/dev/null) freq_request=$(cat "$POD/freq_request" 2>/dev/null) cur=$(cat "$DEV/cur_freq" 2>/dev/null)" > /dev/kmsg
fi

exit 0