#!/system/bin/sh
# MOCHA-A14 (K-110, entrada 64): IP estatica en rndis0 (gadget RNDIS =
# USB-Ethernet) para que el canal de acceso adb por USB funcione AUN SIN UI:
# adbd es solo-TCP desde MOCHA-A13 (el f_fs de kernel 3.10 no tiene .aio_read/
# .aio_write y el adbd de A12+ solo sabe moverse por AIO: io_submit -> EINVAL
# medido, ver packages/modules/adb/daemon/main.cpp:239), de modo que el
# transporte util por USB es rndis0 + TCP:5555 (service.adb.tcp.port lo pone
# init.tn8.rc en on boot y en boot_completed; adbd escucha en todas las
# interfaces). Lado host, cuando enumere 0955:CF08:
#   sudo ip addr add 192.168.99.1/24 dev <usbX> && sudo ip link set <usbX> up
#   adb connect 192.168.99.2:5555
# rndis0: nombre determinista -- gether_setup_name(..., "rndis") en
# kernel/xiaomi/mocha/drivers/usb/gadget/android.c:637 (gether anade indice).
# ifconfig/sleep son symlinks a toybox (toolbox_exec, mismo patrón que
# screen_log.sh). Dominio propio mocha_rndis_ip (PERMISSIVE en fase de
# depuracion): sepolicy/mocha/rndis_ip.te + file_contexts; copia a system/bin
# por mocha.mk; servicio lanzado por init.tn8.usb.rc al llegar
# sys.usb.state=rndis{,adb}. El bucle cubre el orden: el netdev aparece al
# escribir functions (antes del enable), la IP se puede poner sin portadora.
N=0
while [ $N -lt 20 ]; do
	if ifconfig rndis0 192.168.99.2 netmask 255.255.255.0 up 2>/dev/null; then
		echo "mocha K-110: rndis0 = 192.168.99.2/24 (adb USB-Ethernet listo, host: 192.168.99.1)" > /dev/kmsg
		exit 0
	fi
	N=$((N+1))
	sleep 1
done
echo "mocha K-110: rndis0 no disponible en 20s (gadget rndis no habilitado?)" > /dev/kmsg
exit 1
