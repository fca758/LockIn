---
title: Simulacro S1 — Redes y Mikrotik
tags: [arso, simulacro, examen, redes, mikrotik]
tiempo: 2 h 30 min
coste: ~0,30 €
updated: 2026-12-04
---

# Simulacro S1 — Redes y Mikrotik

> Cronómetro en marcha. Proyecto **nuevo**. Sin mirar apuntes salvo `01_Chuleta_Examen.md`.

## Contexto

Una empresa tiene dos redes: la de oficina (`net`) con salida a Internet y la de servidores (`net2`), que debe quedar **aislada** y salir solo a través de un router Mikrotik. Hay que publicar un servidor web interno y demostrar que todo sobrevive a un reinicio.

## Tareas (90 puntos)

| # | Tarea | Puntos |
|---|---|---|
| 1 | Proyecto nuevo, facturación adjunta, profesor Owner, APIs | 10 |
| 2 | `net` custom + `subnet` 10.0.0.0/24; `net2` custom + `subnet2` 192.168.2.0/24 | 10 |
| 3 | Firewall: SSH solo desde tu IP, ICMP interno, HTTP/HTTPS a tag `web` | 10 |
| 4 | `mikrotik` con 2 NICs, IP forwarding, IP pública en `ether1` | 15 |
| 5 | `cliente` en `net` y `servidor` en `net2` (sin IP pública) | 10 |
| 6 | Mikrotik: IP, ruta por defecto, masquerade, DNS | 10 |
| 7 | `servidor` sale a Internet y resuelve `google.com` | 5 |
| 8 | `dst-nat` 80 → `servidor:80`; accesible desde fuera | 10 |
| 9 | Ruta en GCP para que `cliente` llegue a `net2` | 5 |
| 10 | Todo persiste tras reiniciar las 3 VMs | 5 |

## Entregables

- `entorno.env` con proyecto, IPs y nombres.
- Captura de `curl http://IP_PUBLICA_MIKROTIK` (página del servidor).
- Captura de `ping` y `traceroute` desde `cliente` a `servidor`.
- `export` de Mikrotik.
- `./Evaluador/evaluar.sh red` en verde.

## Rúbrica de evaluación automática

| Comprobación | Comando | Puntos |
|---|---|---|
| Proyecto/facturación/IAM | `evaluar.sh proyecto` | 10 |
| Redes y subredes | `gcloud compute networks subnets list` | 10 |
| Firewall por tags | `firewall-rules describe` | 10 |
| Mikrotik 2 NICs + forwarding | `instances describe` | 15 |
| Salida a Internet | `curl ifconfig.me` desde `servidor` | 15 |
| Port-forward | `curl http://IP_MIKROTIK` | 10 |
| Persistencia | reboot + repetir | 20 |

## Criterios de fallo automático

- El servidor tiene IP pública en `net2`.
- El firewall deja SSH abierto a `0.0.0.0/0`.
- Mikrotik sin `masquerade` o sin `--can-ip-forward`.
- Tras reiniciar, el servidor no sale a Internet o el port-forward no responde.
- El profesor no es Owner o la facturación no está adjunta.

## Tiempo orientativo

| Fase | Minutos |
|---|---|
| Proyecto | 5 |
| Redes + firewall | 20 |
| Mikrotik | 45 |
| VMs y rutas | 30 |
| Servicios y pruebas | 25 |
| Reboot test | 15 |

## Limpieza

```sh
gcloud compute instances delete mikrotik-$LOGIN cliente-$LOGIN servidor-$LOGIN --zone=$ZONE
gcloud compute firewall-rules delete ...
gcloud compute networks delete net-$LOGIN net2-$LOGIN
```
