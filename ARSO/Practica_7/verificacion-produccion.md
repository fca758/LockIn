# Acta de verificación — Fase de producción Práctica 7 (ARSO)

- **Fecha:** 2026-11-17
- **Proyecto GCP:** `stunning-hull-435611-a1` · cuenta `ga110@inlumine.ual.es`
- **Enunciado:** `~/Descargas/Pratica_7_2026-27.pdf`
- **Guía de referencia:** `Guia_Practica_7_ARSO.md` / `Guion_Demo_Practica_7.md`
- **Logs crudos:** `/tmp/opencode/p7-gcp.txt`, `p7-docker.txt`, `p7-nodo1.txt`, `p7-nodos-http.txt`, `p7-cleanup.txt`

## 1. Resultado global

**TODO VERIFICADO.** Los 10 apartados del enunciado están desplegados y funcionaban
correctamente con las 5 MVs encendidas. No se ha tenido que corregir nada del trabajo
realizado. No se ha hecho ciclo stop→start (las MVs ya estaban encendidas).

## 2. Comprobación por apartado

| Apartado PDF | Estado | Evidencia |
|---|---|---|
| 1 · MV `docker-ga110`, `ubuntu` único admin, cloud-init, Docker + docker-compose, SSH/22 con contraseña | ✅ | `cloud-init status: done`; `sudo:x:27:ubuntu`; `docker:x:113:ubuntu`; `sshd -T` → `port 22`, `passwordauthentication yes`, `permitrootlogin without-password` |
| 2 · Volumen `voldocker-ga110` de 10 GB montado en `/home/ubuntu/ga110` | ✅ | `findmnt` → `/dev/sdb ext4 rw`; `fstab` con `UUID=2ddafa54-… /home/ubuntu/ga110 ext4 defaults,nofail 0 2` |
| 3 · Script y página web | ✅ | `script-ga110.sh` (5144 B) y `html/index.html` con `Hola desde la MV docker-ga110!` |
| 4 · Terraform + `usuario-ubuntu-ga110.pem` | ✅ | `main.tf`, `providers.tf`, `variables.tf`, `outputs.tf`, `terraform.tfstate` en `/home/ubuntu/ga110/Terraform`; `.pem` RSA 3072 `SHA256:al/zgpefzIZUpAadT3kC6lOTP07/HbC5ogPhumWUhbk`, permisos `600`, en `~/.ssh` de `docker-ga110` |
| 5 · Plugin SSHFS + volumen `sshvolumen-ga110` | ✅ | `vieux/sshfs:latest` habilitado en los 4 nodos; `sshcmd ubuntu@10.128.0.28:/home/ubuntu/ga110` |
| 6 · `app-nodo1-ga110` (nginx, página compartida) | ✅ | Contenedor `Up`, publicado en `0.0.0.0:80`; `http://136.65.79.215/` → 200 |
| 7 · Swarm: 1 manager + 3 workers | ✅ | `nodo1` Leader; `nodo2`, `nodo3`, `nodo4` Ready/Active (workers) |
| 8 · `app-cluster-ga110` con 5 réplicas | ✅ | `5/5 nginx:latest`, `*://8080->80`; 200 desde las 4 IPs públicas (puerto reasignado según nota 10 del PDF) |
| 9 · Subdominios central/sucursal en `docker-ga110` | ✅ | 4 contenedores activos; `/etc/hosts` con ambos nombres; `curl` por nombre, por ruta y por `Host:` en `:8080` devuelve las dos páginas; `http://35.184.66.188/central` y `/sucursal` → 200 desde el portátil |
| 10 · Stack `servweb` en Swarm (Tomcat + WordPress + MariaDB + router) | ✅ | `docker stack services servweb` → 4 servicios `1/1`; volumen compartido externo montado en central/sucursal/app-cluster; `servweb_router` fijado a `manager`, resto a `worker`; `config servweb_router_conf_v2`; `/central` → 200, `/sucursal` → 302 al instalador (correcto) |

### Infraestructura

- 5 instancias `e2-micro` en `us-central1-a` con tags `ssh-ga110` + `web-ga110`.
- 5 direcciones estáticas `IN_USE`, cada una con la misma IP de su MV.
- 6 discos de 10 GB: 5 de arranque + `voldocker-ga110` (datos).
- Firewall `allow-web-ga110` (80/8080/8081, tag `web-ga110`) + las 4 reglas `default`.
- `jsanjuan@ual.es` figura como `roles/owner` en el proyecto (requisito del enunciado).
- No hay snapshots ni imágenes personalizadas de la práctica; no hay LB/MIG/plantillas sobrantes.

### Desviaciones documentadas (no son errores)

- `nodo4-ga110` existe para poder cumplir literalmente “1 manager + 3 workers” (el PDF pide
  3 MVs en el apartado 4 y 3 workers en el 7); guía §5.2 y guion 2:15.
- `app-cluster-ga110` usa el puerto 8080 porque el 80 lo ocupa `app-nodo1-ga110`; permitido
  por la nota 10 del PDF.
- Apartado 9 añade un `router` propio: `nginx-proxy` solo enruta por `Host`, no por ruta;
  guía §7.2-7.3.
- `servidorWeb2` y el `docker config` viven en el volumen compartido y se inyectan en el
  Swarm por `ssh`/`stdin` porque en los nodos no está montado en el filesystem; guía §8.1-8.4.

## 3. Limpieza realizada

Único sobrante confirmado: el `docker config servweb_router_conf` (v1), sustituido por
`servweb_router_conf_v2`. Se comprobó que **ningún servicio** lo referenciaba y se eliminó
en el manager. Tras la eliminación, los 5 servicios siguen en `1/1` / `5/5`.

No se borró nada más: ni MVs, ni discos, ni IPs, ni reglas de firewall, ni el segundo
volumen local `servweb_dbdata`, ni contenedores, ni ficheros locales.

## 4. Claves

No se copiaron claves al portátil ni al vault. Permanecen donde el guion las define:

- `~/.ssh/usuario-ubuntu-ga110.pem` (privada, `600`) y `.pub` dentro de `docker-ga110`;
  la pública está autorizada en los 4 nodos.
- La clave de acceso por contraseña de `docker-ga110` sigue activa (`ubuntu` / PasswordAuthentication yes).
- `authorized_keys` de `docker-ga110` con 5 claves (nodos SSHFS + acceso).

## 5. Estado final

- MVs: `docker-ga110`, `nodo1-ga110`, `nodo2-ga110`, `nodo3-ga110`, `nodo4-ga110` → **TERMINATED**.
- IPs estáticas: las 5 siguen **IN_USE** con las mismas direcciones.
- Discos: los 6 intactos.

> Coste: una IP estática reservada sin VM factura ~0,01 $/h (5 ≈ 1,2 $/día). Se conservan
> expresamente por petición del usuario para la entrega del formulario.
