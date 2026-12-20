---
title: B03 — Discos, fstab y copias
tags: [arso, ejercicio, gcp, storage]
dificultad: 🟡
tiempo: 90 min
coste: ~0,10 €
evaluador: storage
updated: 2026-12-04
---

# B03 — Discos, fstab y copias

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Disco persistente, montaje por UUID, resize y restore |
| Requisitos | B02 (VM `servidor-$LOGIN`) |
| Coste | ~0,10 € (20 GB `pd-standard` unas horas) |
| Evaluador | `./evaluar.sh storage` |

## Enunciado (tipo producción)

1. Crea `vol-$LOGIN` de 20 GB `pd-standard` y adjúntalo a `servidor-$LOGIN`.
2. Formatea en `ext4`, monta en `/mnt/disks/mnt_dir` y da permisos de escritura a tu usuario.
3. Configura el montaje automático **por UUID**.
4. Crea `prueba.txt`, reinicia y demuestra que sigue ahí.
5. Redimensiona el disco a 40 GB y amplía el sistema de ficheros **sin reiniciar**.
6. Crea un snapshot `vol-$LOGIN-snap`, una imagen desde el snapshot y una imagen directa del disco.
7. Restaura el snapshot en un disco nuevo y comprueba el contenido.

## Pistas

- `sudo blkid -s UUID -o value /dev/sdb`.
- `echo "UUID=... /mnt/disks/mnt_dir ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab`.
- `sudo mount -a` antes de reiniciar (si falla, no reinicies).
- Resize: `gcloud compute disks resize` → `sudo resize2fs /dev/sdb`.
- `df -h` vs `sudo lsblk` tras el resize.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Disco adjunto | `gcloud compute disks describe` | `users` incluye la VM |
| Montaje | `findmnt /mnt/disks/mnt_dir` | `ext4`, `rw` |
| fstab | `grep mnt_dir /etc/fstab` | línea con `UUID=` y `nofail` |
| Persistencia | reboot + `cat prueba.txt` | contenido intacto |
| Resize | `df -h` y `lsblk` | 40 GB visibles |
| Snapshot | `gcloud compute snapshots list` | existe |
| Imágenes | `gcloud compute images list --no-standard-images` | 2 imágenes |
| Restore | disco nuevo montado | `prueba.txt` presente |

## Preguntas de examen

**1. ¿Por qué UUID y no `/dev/sdb`?**
El orden de los dispositivos puede cambiar entre arranques; el UUID identifica el sistema de ficheros.

**2. ¿Sin reiniciar coinciden `df` y `lsblk`?**
`lsblk` ve el disco nuevo; `df` sigue mostrando el tamaño del FS hasta `resize2fs` (o reinicio si hay tabla de particiones).

**3. ¿Se puede reducir el volumen a 10 GB?**
En GCP no se puede reducir un disco persistente; habría que crear uno nuevo y copiar.

**4. Snapshot vs imagen.**
Snapshot = copia incremental de un disco (backup/restore). Imagen = artefacto global para crear instancias (plantilla/MIG).

**5. ¿Qué coste tiene el volumen?**
`pd-standard` ≈ 0,04 $/GB/mes → 40 GB ≈ 1,6 $/mes. Apagado no factura menos: el disco factura mientras exista.

## Trampa

Añadir la línea a `fstab` con un UUID mal copiado y reiniciar. **Siempre** `sudo mount -a` y `findmnt --verify` antes del reboot.

## Limpieza

```sh
gcloud compute instances detach-disk servidor-$LOGIN --disk=vol-$LOGIN --zone=$ZONE
gcloud compute disks delete vol-$LOGIN --zone=$ZONE
gcloud compute snapshots delete vol-$LOGIN-snap
gcloud compute images delete img-vol-$LOGIN img2-vol-$LOGIN
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `mount: wrong fs type` | `mkfs.ext4` antes de montar |
| No monta tras reboot | Revisar `fstab` y `nofail` |
| `resize2fs: nothing to do` | El FS ya tenía el tamaño o el device es otro |
| Restore sin datos | Montaste el disco equivocado; comprobar `lsblk -f` |
