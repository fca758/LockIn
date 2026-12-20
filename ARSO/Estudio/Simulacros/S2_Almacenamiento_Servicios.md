---
title: Simulacro S2 — Almacenamiento y servicios
tags: [arso, simulacro, examen, raid, docker]
tiempo: 2 h 30 min
coste: ~0,35 €
updated: 2026-12-04
---

# Simulacro S2 — Almacenamiento y servicios

> Cronómetro en marcha. Proyecto **nuevo**. Sin mirar apuntes salvo `01_Chuleta_Examen.md`.

## Contexto

Un servidor LAMP guarda sus datos en un RAID 5. Hay que hacer copias automáticas, publicar la web y demostrar que los datos sobreviven a fallos y reinicios. Después, el mismo contenido se sirve desde contenedores.

## Tareas (100 puntos)

| # | Tarea | Puntos |
|---|---|---|
| 1 | Proyecto nuevo, facturación, profesor Owner | 10 |
| 2 | VM `servidor` (e2-micro, Debian) con SSH por clave | 10 |
| 3 | 3 discos de 10 GB + RAID 5 en `/mnt/raid` | 20 |
| 4 | RAID persistente (`mdadm.conf`, `fstab` UUID) y reboot test | 15 |
| 5 | Script de copia con rotación + cron a la 01:00 | 15 |
| 6 | LAMP + `phpinfo.php` + HTTPS autofirmado | 10 |
| 7 | Docker + Nginx sirviendo el mismo `index.html` | 10 |
| 8 | El contenedor sobrevive a reinicio (`--restart always`) | 5 |
| 9 | Cuota de 500 MB al grupo `estudiantes` | 5 |

## Entregables

- `lsblk`, `df -h`, `cat /proc/mdstat` (raid limpio).
- `crontab -l` y una copia generada.
- `curl -I http://IP` y `curl -k https://IP`.
- `docker ps` con el contenedor `Up`.
- `./Evaluador/evaluar.sh storage servicios` en verde.

## Rúbrica de evaluación automática

| Comprobación | Comando | Puntos |
|---|---|---|
| Proyecto | `evaluar.sh proyecto` | 10 |
| SSH | `ssh -i ... whoami` | 10 |
| RAID activo | `mdadm --detail /dev/md0` | 20 |
| Montaje persistente | `findmnt` tras reboot | 15 |
| Cron y copia | `crontab -l`, `ls copia-*` | 15 |
| Web HTTP/HTTPS | `curl` | 15 |
| Docker | `docker ps` | 10 |
| Cuota | `repquota -g` | 5 |

## Criterios de fallo automático

- RAID sin `mdadm.conf` (no ensambla tras reboot).
- `fstab` sin UUID o sin `nofail`.
- Copia guardada en subdirectorio o fuera del volumen.
- El contenedor no se recrea tras reiniciar.
- HTTPS no responde por firewall.

## Tiempo orientativo

| Fase | Minutos |
|---|---|
| Proyecto y VM | 15 |
| Discos y RAID | 45 |
| Persistencia y reboot | 20 |
| Backup y cron | 20 |
| LAMP y TLS | 25 |
| Docker | 15 |
| Verificación | 10 |

## Limpieza

```sh
gcloud compute instances delete servidor-$LOGIN --zone=$ZONE
gcloud compute disks delete raid-a raid-b raid-c --zone=$ZONE
```
