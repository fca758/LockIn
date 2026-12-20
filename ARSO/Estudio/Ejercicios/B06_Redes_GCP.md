---
title: B06 — Redes GCP
tags: [arso, ejercicio, gcp, redes]
dificultad: 🟡
tiempo: 90 min
coste: ~0,05 €
evaluador: red
updated: 2026-12-04
---

# B06 — Redes GCP

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | VPC custom, subredes, rutas, firewall por tags y conectividad real |
| Requisitos | B02 |
| Coste | ~0,05 € |
| Evaluador | `./evaluar.sh red` |

## Enunciado (tipo producción)

1. Crea `net-$LOGIN` en modo **custom** con dos subredes: `subnet-a` (`10.0.0.0/24`) y `subnet-b` (`10.0.1.0/24`).
2. Crea `net2-$LOGIN` aislada, con `subnet2` (`192.168.2.0/24`).
3. Reglas:
   - SSH solo desde tu IP a las MVs con tag `ssh`.
   - ICMP interno en cada red.
   - HTTP/HTTPS desde cualquier origen a las MVs con tag `web`.
4. Crea `mv-a` en `subnet-a` y `mv-b` en `subnet-b`; comprueba ping por IP interna y por nombre DNS.
5. Crea Cloud NAT en `net-$LOGIN` y comprueba que una MV **sin IP pública** sale a Internet.
6. Reserva una IP estática para `mv-a` y comprueba que sobrevive a stop/start.
7. Documenta el flujo con `traceroute` y `tcpdump`.

## Pistas

- Ping por nombre: GCP resuelve nombres internos dentro de la misma VPC.
- Sin IP pública: la MV necesita Cloud NAT para actualizar paquetes.
- `--target-tags` es lo que aplica la regla; sin tag, no se aplica.
- IP estática: `addresses create --addresses=<IP actual>`.
- DNS interno: nombre de la instancia, no FQDN.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Redes | `gcloud compute networks list` | custom y aislada |
| Subredes | `subnets list --filter=network:net-$LOGIN` | 2 con rangos correctos |
| Firewall | `firewall-rules list` | 3 reglas con tags correctos |
| Ping interno | `ping mv-b` desde `mv-a` | responde |
| Ping DNS | `getent hosts mv-b` | IP interna |
| NAT | `routers nats list` | activo |
| Salida sin IP pública | `curl ifconfig.me` | IP del NAT |
| IP estática | stop/start + `addresses list` | misma IP |

## Preguntas de examen

**1. ¿Qué diferencia hay entre red auto y custom?**
Auto crea una subred por región y rutas automáticas; custom exige definir subredes y rutas.

**2. ¿Por qué no hay ping entre dos redes distintas?**
Porque no hay ruta entre ellas y/o el firewall no permite ICMP. Hace falta router (Mikrotik) o VPC peering.

**3. ¿Qué hace `targetTags`?**
Limita la regla a instancias con esa etiqueta de red. Sin tag, la regla no se aplica a nadie.

**4. ¿Por qué una MV sin IP pública no actualiza paquetes?**
Porque no tiene salida a Internet; se resuelve con Cloud NAT o un router propio.

**5. ¿Cómo se limita SSH a una sola IP?**
`--source-ranges=IP/32` y `--target-tags=ssh`; verificar con `gcloud compute firewall-rules describe`.

## Trampa

Crear la regla con `--source-ranges=0.0.0.0/0` y olvidar el tag: la regla existe pero no se aplica (o se aplica a todo si no hay tag). Comprueba siempre `targetTags`.

## Limpieza

```sh
gcloud compute instances delete mv-a mv-b --zone=$ZONE
gcloud compute routers nats delete nat-$LOGIN --router=r-$LOGIN --region=$REGION
gcloud compute routers delete r-$LOGIN --region=$REGION
gcloud compute firewall-rules delete allow-ssh-$LOGIN allow-internal-$LOGIN allow-web-$LOGIN
gcloud compute networks subnets delete subnet-a subnet-b --region=$REGION
gcloud compute networks delete net-$LOGIN net2-$LOGIN
gcloud compute addresses delete ip-mv-a-$LOGIN --region=$REGION
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `network not found` | `--network=net-$LOGIN` exacto |
| Ping falla entre subredes | Crear ruta o usar la misma VPC |
| NAT no da salida | `--nat-all-subnet-ip-ranges` |
| IP cambia tras stop | No era estática |
