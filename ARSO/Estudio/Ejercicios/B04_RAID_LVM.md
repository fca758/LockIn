---
title: B04 — RAID y LVM
tags: [arso, ejercicio, linux, raid, lvm]
dificultad: 🔴
tiempo: 2 h
coste: ~0,20 €
evaluador: storage
updated: 2026-12-04
---

# B04 — RAID y LVM

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Montar RAID 1 y RAID 5 persistentes, simular fallos y usar LVM |
| Requisitos | B03 (sabes montar por UUID) |
| Coste | ~0,20 € (5 discos de 10 GB `pd-standard`) |
| Evaluador | `./evaluar.sh storage` |

## Enunciado (tipo producción)

1. Crea y adjunta 5 discos de 10 GB: `raid1-a`, `raid1-b`, `raid5-a`, `raid5-b`, `raid5-c`.
2. Monta un **RAID 1** con los dos primeros en `/mnt/raid1`. Verifica el tamaño útil.
3. Monta un **RAID 5** con los tres restantes en `/mnt/raid5`. Verifica el tamaño útil.
4. Haz ambos persistentes (`mdadm.conf` + `update-initramfs` + `fstab` por UUID).
5. Reinicia y comprueba que los dos arrays se ensamblan y montan solos.
6. Simula el fallo de un disco del RAID 5, muestra el estado degradado, retíralo y añade uno nuevo hasta `[UUU]`.
7. Crea un LVM con un disco extra: PV → VG → LV de 5 GB, formatea, monta y amplía 5 GB en caliente.

## Pistas

- RAID 1: `mdadm --create /dev/md1 --level=1 --raid-devices=2 /dev/sdb /dev/sdc`.
- RAID 5: `mdadm --create /dev/md5 --level=5 --raid-devices=3 /dev/sdd /dev/sde /dev/sdf`.
- Persistencia: `mdadm --detail --scan | sudo tee -a /etc/mdadm/mdadm.conf` + `update-initramfs -u`.
- `cat /proc/mdstat` es la verdad.
- LVM: `pvcreate`, `vgcreate`, `lvcreate`, `lvextend -r`.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| RAID 1 activo | `mdadm --detail /dev/md1` | `State: clean`, 2/2 |
| RAID 5 activo | `mdadm --detail /dev/md5` | `clean`, 3/3 |
| Tamaño RAID 1 | `df -h /mnt/raid1` | ~10 GB |
| Tamaño RAID 5 | `df -h /mnt/raid5` | ~20 GB |
| Persistencia | reboot + `cat /proc/mdstat` | arrays ensamblados |
| Montaje | `findmnt /mnt/raid5` | montado |
| Fallo simulado | `mdadm --fail`, `--remove` | `degraded` / `[U_U]` |
| Rebuild | `--add` + `cat /proc/mdstat` | vuelve a `[UUU]` |
| LVM | `lvs`, `df -h` | LV de 10 GB tras extend |

## Preguntas de examen

**1. Con 3 discos de 10 GB en RAID 5, ¿cuánto espacio útil hay?**
20 GB: un disco se dedica a paridad. Tolera el fallo de **un** disco.

**2. ¿Qué pasa si quitas un disco del RAID 5 en caliente?**
El array queda degradado y sigue funcionando (más lento). Si quitas dos, se pierde.

**3. RAID 1 vs RAID 5.**
RAID 1 es espejo (50 % útil, tolera 1 fallo, escritura más simple). RAID 5 usa paridad distribuida (n−1 discos útiles, tolera 1 fallo, mejor lectura).

**4. ¿Por qué no monta tras reiniciar si el RAID está bien?**
Falta `mdadm.conf` o `update-initramfs`; el UUID de `fstab` no coincide; o el array se llama distinto (`/dev/md/0`).

**5. ¿Ventaja de LVM frente a partición?**
Redimensionar en caliente, agregar discos al VG, snapshots LVM.

**6. ¿Qué pasa si un disco del RAID 5 es más pequeño?**
El array toma el tamaño del menor; hay que usar discos iguales.

## Trampa

Hacer `mdadm --create` sobre discos que ya tienen firma (`mdadm: /dev/sdb appears to contain an ext2fs file system`). Solución: `wipefs -a` o `--force`. **Nunca** en un disco con datos.

## Limpieza

```sh
sudo umount /mnt/raid1 /mnt/raid5 2>/dev/null
sudo mdadm --stop /dev/md1 /dev/md5
# quitar líneas de fstab y mdadm.conf
gcloud compute instances detach-disk servidor-$LOGIN --disk=raid1-a --zone=$ZONE
gcloud compute disks delete raid1-a raid1-b raid5-a raid5-b raid5-c --zone=$ZONE
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `Device or resource busy` | `umount` y `mdadm --stop` |
| Array no aparece | `mdadm --assemble --scan` |
| `fstab` bloquea el arranque | Añadir `nofail` o corregir por consola serie |
| Rebuild no termina | Es normal; `cat /proc/mdstat` muestra el progreso |
