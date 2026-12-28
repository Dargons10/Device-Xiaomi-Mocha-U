#!/system/bin/sh
# MOCHA-A14 (K147): post-mortem del boot. La tablet entra en crash-loop de SF
# (~13 s por ciclo), no hay adb (solo RNDIS, sin root en el host) y K146 no
# dejo tombstones. Este servicio espera ~75 s tras post-fs-data (a mitad de
# ciclo, con ~5 muertes de SF ya registradas) y vuelca a
# /data/local/tmp/mocha_diag/ (glprobe demostras que es escribible en este
# punto del boot y TWRP lo lee sin adb/sudo):
#   - logcat -d -b all: VOLCADO PUNTUAL (lección K132: logcat continuo =
#     1.2 GB de RAM anonima = OOM que mataba system_server; nunca continuo).
#   - dmesg: ciclo de vida de servicios de init (quien mata/arranca SF,
#     composer, zygote durante el loop).
#   - ps/getprop: estado vivo de servicios en el momento del volcado.
#   - sf.err: stderr de SF, donde main_surfaceflinger.cpp redirige los
#     mensajes de los blobs NVIDIA (NvOsDebugPrintf escribe a stderr).
#   - log del shim atomic + listado de tombstones (seguir el 0-byte _38).
#
# MOCHA-A14 (K157): en vez de un unico volcado a T+75 s, 4 snapshots
# puntuales en subdirectorios snap_1..snap_4 (T+75 s / ~+6 min / ~+15 min /
# ~+23 min — dentro de la ventana de ~30 min del ciclo de bateria), cada uno
# con meta.txt (fecha + uptime), copia de los 3 tombstones mas recientes
# (ademas del listado) y boot_marker.txt en la raiz. Motivo: con un solo
# volcado se pierde la evolucion del crash-loop a lo largo del arranque y el
# snapshot de cada boot pisa al del anterior. Sigue siendo 100% puntuales
# (leccion K132: nunca logcat continuo).
snap() {
	N=$1
	S="$D/snap_$N"
	mkdir -p "$S" 2>/dev/null
	{
		echo "snap=$N"
		echo "fecha=$(date)"
		echo "uptime=$(cat /proc/uptime 2>/dev/null)"
	} > "$S/meta.txt" 2>/dev/null
	logcat -d -b all > "$S/logcat.txt" 2>&1
	dmesg > "$S/dmesg.txt" 2>&1
	ps -A > "$S/ps.txt" 2>&1
	getprop > "$S/props.txt" 2>&1
	for f in /data/misc/sf.err /data/system/sf.err /data/local/tmp/sf.err; do
		if [ -f "$f" ]; then
			cp "$f" "$S/sf_err.txt" 2>/dev/null
			break
		fi
	done
	cat /cache/mocha_k141_shim.log > "$S/shim.log" 2>/dev/null
	ls -laZ /data/tombstones/ > "$S/tombstones.txt" 2>&1
	mkdir -p "$S/tombstones" 2>/dev/null
	for t in $(ls -t /data/tombstones/tombstone_* 2>/dev/null | head -3); do
		cp "$t" "$S/tombstones/" 2>/dev/null
	done
	# K158 (pantalla negra / contenido negro): ¿SF composa la UI o no?
	#  - dumpsys SurfaceFlinger: estado de composición, capas, estrategia HWC.
	#  - screencap: captura de lo que SF puede renderizar. Si el screencap muestra
	#    la UI pero el panel va negro => el HWC no la muestra; si sale negro => SF
	#    no composa. (round-18d: el DC scannea negro opaco 0xff000000).
	dumpsys SurfaceFlinger > "$S/sf_dump.txt" 2>&1
	screencap "$S/screenshot.png" 2>&1
	sync
}

# MOCHA-A14 (round-11 Blocker-A diag): el primer volcado baja de T+75 a T+15 y
# el segundo de +300 a +25, para capturar el segment-map del DC y el dma_mask
# del SMMU (printk de util.c / tegra-smmu.c) ANTES de que el usuario reinicie a
# TWRP. Los diagnostics de kernel ocurren en el arranque; el ring buffer los
# conserva, así que basta con volcar dmesg temprano.
sleep 15
D=/data/local/tmp/mocha_diag
mkdir -p "$D" 2>/dev/null
{
	echo "boot_marker K157"
	echo "fecha_inicio=$(date)"
} > "$D/boot_marker.txt" 2>/dev/null
snap 1
sleep 25
snap 2
# K158: snapshot en la fase de launcher (~T+130 s; boot_completed ~T+104) para
# capturar la composición cuando debería verse el launcher, sin esperar a snap_3.
sleep 90
snap 5
sleep 450
snap 3
sleep 480
snap 4
sync