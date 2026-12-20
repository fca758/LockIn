---
title: B05 — Backup, cron y cuotas
tags: [arso, ejercicio, linux, backup, cuotas]
dificultad: 🟡
tiempo: 60 min
coste: 0 €
evaluador: storage
updated: 2026-12-04
---
 
# B05 — Backup, cron y cuotas

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Copia automática con rotación y límites de disco por grupo |
| Requisitos | B03 o B04 |
| Coste | 0 € |
| Evaluador | `./evaluar.sh storage` |

## Enunciado (tipo producción)

1. Crea el grupo `estudiantes` y el usuario `estudiante-A`.
2. Aplica una cuota de **500 MB** al grupo `estudiantes`, con aviso al llegar a **450 MB**.
3. Crea `/home/ubuntu/copia_seguridad.sh` que:
   - comprima `/home` en `copia-$LOGIN-dd_mm_aaaa.tar.gz`;
   - lo guarde en el volumen montado (no en subdirectorio);
   - borre las copias más antiguas cuando falte espacio, conservando al menos las 5 más recientes.
4. Programa el script a las **01:00** todos los días con `cron`.
5. Demuestra que se ejecuta (forzando una ejecución o mirando el log).
6. Verifica que la cuota funciona: `estudiante-A` no puede pasar de 500 MB.

## Pistas

- Quota: `apt install quota`, añadir `usrquota,grpquota` en `fstab`, `mount -o remount`, `quotacheck -cugm /`, `quotaon -v /`.
- Aviso = límite **soft**; corte = límite **hard**.
- `setquota -g estudiantes 460800 512000 0 0 /` (bloques de 1 KB).
- Cron: rutas absolutas y log; `cron` no hereda tu entorno.
- Rotación: `ls -1t copia-*.tar.gz | tail -n +6 | xargs -r rm -f`.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Grupo y usuario | `id estudiante-A` | grupo `estudiantes` |
| Cuota activa | `repquota -g /` | límites 450/500 MB |
| Prueba de cuota | `dd` como estudiante-A | falla al pasar de 500 MB |
| Script | `test -x /home/ubuntu/copia_seguridad.sh` | ejecutable |
| Copia | `ls -lh /mnt/.../copia-*.tar.gz` | fichero del día |
| Rotación | `ls copia-* | wc -l` | ≤ 5 (o las que quepan) |
| Cron | `crontab -l` | línea `0 1 * * *` |
| Log | `grep CRON /var/log/syslog` | ejecución registrada |

## Preguntas de examen

**1. ¿Soft vs hard limit?**
Soft: se puede superar durante un periodo de gracia (aviso). Hard: no se puede superar nunca.

**2. ¿Por qué el script funciona a mano pero no en cron?**
Entorno distinto (PATH), rutas relativas, permisos, o `cron` no instalado. Usa rutas absolutas y `>> log 2>&1`.

**3. ¿Cómo garantizas que quede la copia más reciente?**
Borrando primero las más antiguas (`ls -1t | tail -n +N`) y calculando el espacio libre antes (`df`), no después.

**4. ¿Qué pasa si el volumen está lleno?**
`tar` falla a medias y deja un fichero corrupto; hay que borrar antes de comprimir y comprobar el código de salida.

## Trampa

Hacer la copia en `/home` (se copia a sí misma) o dentro de un subdirectorio del volumen. El enunciado suele exigir **directamente en la raíz del volumen**.

## Limpieza

```sh
crontab -r
sudo groupdel estudiantes
sudo userdel -r estudiante-A
sudo rm -f /home/ubuntu/copia_seguridad.sh
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `quotaon: Cannot find quota file` | `quotacheck -cugm /` antes |
| `setquota: Mountpoint not mounted` | Añadir opciones de quota y remontar |
| Cron no ejecuta | `systemctl status cron`, revisar log |
| Copia vacía | `tar` sin permisos: ejecutar con `sudo` o revisar rutas |
