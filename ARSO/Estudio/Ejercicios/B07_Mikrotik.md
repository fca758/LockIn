---
title: B07 — Mikrotik RouterOS
tags: [arso, ejercicio, mikrotik, redes, nat]
dificultad: 🔴
tiempo: 2,5 h
coste: ~0,25 €
evaluador: red
updated: 2026-12-04
---

# B07 — Mikrotik RouterOS

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Router propio entre dos redes, NAT, port-forward, firewall y QoS |
| Requisitos | B06 |
| Coste | ~0,25 € (CHR free 60 días, 1 Mbps/interfaz) |
| Evaluador | `./evaluar.sh red` |

## Enunciado (tipo producción)

1. Importa la imagen CHR de Mikrotik y crea `mikrotik-$LOGIN` con **dos interfaces**:
   - `ether1` en `net-$LOGIN` (con IP pública).
   - `ether2` en `net2-$LOGIN` (sin IP pública).
2. Activa **IP forwarding** en la MV de GCP.
3. Asigna contraseña al usuario `admin` y comprueba SSH y WebFig.
4. Configura `ether2` con `192.168.2.1/24` y ruta por defecto hacia la gateway de GCP.
5. Activa **masquerade** para que `servidor-$LOGIN` (en `net2`) salga a Internet.
6. Publica el Apache del servidor: `dst-nat` del puerto 80 de `ether1` al `192.168.2.10:80`.
7. Añade firewall: permitir `established,related`, bloquear `net2 → net3`, permitir HTTP/HTTPS desde `net3` al exterior.
8. Configura DHCP en `net2` y una cola que limite YouTube a 500 kb/s desde `net3`.
9. Exporta la configuración (`/export` y `/system backup save`) y demuestra que sobrevive a un reinicio.

## Pistas

- GCP: `--can-ip-forward` en la MV (equivale a desactivar anti-spoofing).
- La gateway de una subred es la primera IP del rango (p. ej. `10.0.0.1`).
- WebFig no se habilita hasta que `admin` tiene contraseña.
- Si no puedes entrar por web desde fuera: `/ip service set www address=0.0.0.0/0`.
- Para persistencia, exportar a fichero y descargarlo, o usar el disco de la MV.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Router | `gcloud compute instances describe` | 2 NICs, IP forwarding |
| IPs | `/ip address print` | `ether1` y `ether2` |
| Ruta | `/ip route print` | `0.0.0.0/0` activa |
| NAT | `/ip firewall nat print` | `masquerade` |
| Port-forward | `/ip firewall nat print` | `dst-nat` 80 → `.10:80` |
| Salida del servidor | `curl ifconfig.me` desde `servidor` | IP del router |
| Acceso web externo | `curl http://IP_PUBLICA_MIKROTIK` | página del servidor |
| Fragmentación | `ping -M do -s 1472` | ajustar MTU 1450/1460 |
| Persistencia | reboot + `/export` | configuración intacta |

## Preguntas de examen

**1. `masquerade` vs `dst-nat`.**
`masquerade` (srcnat) permite salir a Internet a la red privada; `dst-nat` publica un servicio interno hacia fuera.

**2. ¿Qué pasa si apagas el Mikrotik?**
`servidor-$LOGIN` pierde la salida a Internet (la ruta por defecto apunta al router), pero sigue accesible desde `net2`.

**3. ¿Por qué no funciona la web de Mikrotik desde fuera?**
Porque RouterOS restringe el acceso web a la misma subred o el servicio está deshabilitado; se ajusta en `/ip service`.

**4. ¿Cómo se que el MTU es el problema?**
`ping -M do -s 1472 IP` falla; con `-s 1400` funciona. Bajar MTU de las interfaces a 1450 (GCP recomienda 1460).

**5. ¿El firewall de GCP sustituye al de Mikrotik?**
No: GCP filtra en el borde de la VPC; Mikrotik filtra entre redes internas y hace NAT.

## Trampa

- Poner IP pública a `ether2`: rompe el aislamiento y el examen suele prohibirlo.
- Olvidar `--can-ip-forward`: el router recibe paquetes pero no los reenvía.
- No guardar el export: tras reiniciar, RouterOS vuelve a la configuración inicial si no se persistió.

## Limpieza

```sh
gcloud compute instances delete mikrotik-$LOGIN --zone=$ZONE
gcloud compute addresses delete ip-mikrotik-$LOGIN --region=$REGION
```

## Si algo falla

| Error | Arreglo |
|---|---|
| No hay salida a Internet | Revisar `masquerade` y ruta por defecto |
| No se accede a la web del servidor | Revisar `dst-nat` y firewall de GCP |
| Ping entre redes falla | Reglas de firewall de Mikrotik |
| WebFig no abre | Asignar contraseña a admin, habilitar www |
