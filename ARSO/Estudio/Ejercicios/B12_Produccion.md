---
title: B12 — Producción: MIG+LB, correo y LDAP
tags: [arso, ejercicio, gcp, ha, correo, ldap]
dificultad: 🔴
tiempo: 3 h
coste: ~0,60 €
evaluador: todo
updated: 2026-12-04
---

# B12 — Producción: MIG+LB, correo y LDAP

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Alta disponibilidad, autoescalado y servicios de red con persistencia |
| Requisitos | B08, B09, B10 |
| Coste | ~0,60 € (MIG + GKE + Cloud SQL si se usa) |
| Evaluador | `./evaluar.sh todo` |

## Enunciado (tipo producción)

### Parte A — MIG + balanceador + autoescalado

1. Crea `servidorweb-$LOGIN`, instala Apache y personaliza la página.
2. Crea una imagen `img-servidorweb-$LOGIN` y una plantilla `plantilla-web-$LOGIN`.
3. Crea un MIG `clusterweb-$LOGIN` zonal, tamaño 1, autoscaling 1–5 por utilización del LB.
4. Crea health check, backend service, URL map, target proxy y forwarding rule.
5. Verifica la IP del LB y ejecuta `ab -n 5000 -c 100` para provocar el escalado.
6. Comprueba que se crean instancias y que al bajar la carga se reducen.

### Parte B — Correo (Axigen)

7. Ejecuta Axigen en Docker, configura la cuenta de Ana y crea una imagen `mailserver-$LOGIN`.
8. Publícala en Artifact Registry y despliégala en GKE.
9. Expón los puertos 25 (o alternativo), 443 y 9000 por el balanceador.
10. Monta un PVC en `/var/opt/axigen` y demuestra que los correos sobreviven a un reinicio.

### Parte C — LDAP

11. Despliega `osixia/openldap` con dominio `prueba.org`, organización `CloudAdmins` y contraseña `Admin`.
12. Despliega `phpldapadmin` conectado al servicio LDAP y expón por 443.
13. Crea los usuarios Ana, Pepe y María; comprueba autenticación correcta y rechazo de un usuario inexistente.
14. Añade PVC a `/var/lib/ldap` y `/etc/ldap/slapd.d` y demuestra persistencia tras reiniciar.

### Parte D — Auditoría

15. Ejecuta `nmap -sT` y `nmap -sU` desde dentro y desde fuera sobre las IPs públicas y privadas.
16. Aplica una DMZ: solo HTTP a `net2`, sin acceso de `net2` a `net3`, salida HTTP/HTTPS desde `net3`.

## Pistas

- MIG: `instance-groups managed create --template --size --zone`.
- LB: health check → backend → url-map → target-proxy → forwarding-rule.
- `ab` está en `apache2-utils`.
- Axigen: el contenedor guarda datos en `/var/opt/axigen`; sin PVC se pierden.
- LDAP: las variables `LDAP_ORGANISATION`, `LDAP_DOMAIN`, `LDAP_ADMIN_PASSWORD`.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| MIG | `instance-groups managed list` | 1–5 instancias |
| LB | `forwarding-rules list` | IP global |
| Web | `curl http://IP_LB` | página personalizada |
| Escalado | `ab` + `instances list` | aparecen instancias |
| Correo | `telnet IP 25` | banner SMTP |
| Persistencia correo | reinicio + login | correos intactos |
| LDAP | `ldapsearch -x` | usuarios Ana/Pepe/María |
| phpLDAPadmin | `curl -k https://IP` | login |
| Persistencia LDAP | reinicio | usuarios intactos |
| DMZ | `nmap`/`nc` | permitido/denegado según política |

## Preguntas de examen

**1. ¿Qué pasa si apagas una instancia del MIG?**
El MIG la recrea (o reduce el count si es gestionado); el LB deja de enviarle tráfico.

**2. ¿Por qué el health check es crítico?**
El LB solo envía tráfico a instancias que responden al health check; si falla, la instancia se marca unhealthy.

**3. ¿Cómo demuestras persistencia en el correo?**
PVC montado, envías un correo, reinicias el pod/servicio y vuelves a leer el buzón.

**4. ¿Cómo se comunican phpLDAPadmin y openldap?**
Por el nombre del Service de Kubernetes (DNS interno) y el puerto 389.

**5. ¿Por qué el puerto 25 puede no funcionar?**
Muchos proveedores lo bloquean; se usa un puerto alternativo (2525) y se documenta.

**6. ¿Qué diferencia hay entre abrir un puerto en GCP y en Mikrotik?**
GCP filtra en el borde; Mikrotik filtra y hace NAT entre redes internas.

## Trampa

- MIG con plantilla **regional**: `instance-templates delete` necesita `--region`, no `--global`.
- Health check en uso: no se puede borrar antes que el MIG/backend.
- GKE + PVC: si borras el clúster, el disco puede quedar huérfano y facturando.

## Limpieza

```sh
# LB
gcloud compute forwarding-rules delete web-frontend --global
gcloud compute target-http-proxies delete web-proxy
gcloud compute url-maps delete web-map
gcloud compute backend-services delete web-backend --global
gcloud compute health-checks delete webcheck
# MIG y plantilla
gcloud compute instance-groups managed delete clusterweb-$LOGIN --zone=$ZONE
gcloud compute instance-templates delete plantilla-web-$LOGIN --region=$REGION
# K8s
kubectl delete pvc --all && gcloud container clusters delete ...
```

## Si algo falla

| Error | Arreglo |
|---|---|
| LB sin IP | Esperar 1–2 min; revisar forwarding rule |
| 502 | Health check o backend mal |
| Autoscaling no actúa | Métrica del LB sin tráfico suficiente |
| LDAP rechaza admin | DN `cn=admin,dc=prueba,dc=org` |
| Correo no persiste | Falta PVC en `/var/opt/axigen` |
