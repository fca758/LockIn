---
title: Guía Práctica 7 ARSO — Almacenamiento compartido con contenedores en GCP
tags:
  - arso
  - gcp
  - practica
  - guia
  - docker
  - swarm
tipo: procedimiento
created: 2026-11-14
updated: 2026-11-14
---

# Práctica 7 — Almacenamiento compartido con contenedores (GCP)

Guía de ejecución **desde la consola web** de Google Cloud, con los pasos de terminal
marcados aparte (💻). La práctica se hace en **6 bloques**: cada bloque se termina y se
**apaga o se destruye** antes de pasar al siguiente.

> **Convenio de nombres.** El enunciado exige sustituir `login` por tu login de la UAL.
> Aquí `login = ga110`, así que todo recurso acaba en `-ga110` o `ga110`.

> **Regla de oro de esta práctica:** hay **5 MVs** (1 principal + 4 del clúster) y
> **3 contenedores por nodo** en algunos momentos. Gasta lo mínimo: misma zona, IPs
> efímeras, discos estándar y, al acabar cada sesión, **detener** o `terraform destroy`
> según lo que guarde cada nodo (§2.5 y §2.6).

## Índice

- [0. Cómo usar esta guía](#0-cómo-usar-esta-guía)
- [1. Datos del entorno](#1-datos-del-entorno)
- [2. Coste: qué cuesta y cómo minimizarlo](#2-coste-qué-cuesta-y-cómo-minimizarlo)
- [3. Bloque 0 — Preparación](#3-bloque-0--preparación)
- [4. Bloque 1 — `docker-ga110`, cloud-init y volumen (apartados 1-3)](#4-bloque-1--docker-ga110-cloud-init-y-volumen-apartados-1-3)
- [5. Bloque 2 — Terraform y el clúster (apartado 4)](#5-bloque-2--terraform-y-el-clúster-apartado-4)
- [6. Bloque 3 — SSHFS, Swarm y 5 réplicas (apartados 5-8)](#6-bloque-3--sshfs-swarm-y-5-réplicas-apartados-5-8)
- [7. Bloque 4 — Subdominios en `docker-ga110` (apartado 9)](#7-bloque-4--subdominios-en-docker-ga110-apartado-9)
- [8. Bloque 5 — Stack en Swarm con Tomcat y WordPress (apartado 10)](#8-bloque-5--stack-en-swarm-con-tomcat-y-wordpress-apartado-10)
- [9. Bloque 6 — Limpieza total](#9-bloque-6--limpieza-total)
- [10. Guiones de vídeo](#10-guiones-de-vídeo)
- [11. Anexo A — Gotchas](#11-anexo-a--gotchas)
- [12. Anexo B — Respuestas a las preguntas del enunciado](#12-anexo-b--respuestas-a-las-preguntas-del-enunciado)
- [13. Anexo C — Checklist de recursos](#13-anexo-c--checklist-de-recursos)

---

## 0. Cómo usar esta guía

1. **Lee el bloque entero antes de tocar la consola.** El orden importa: el volumen antes
   que los ficheros, los nodos antes que el plugin SSHFS, el 80 libre antes de publicar.
2. **Un bloque = una sesión.** Entre bloques: apaga `docker-ga110` y destruye los nodos.
3. **Graba el vídeo mientras haces el bloque**, no después. Los guiones están en el
   [apartado 10](#10-guiones-de-vídeo) y son 3 vídeos (los 3 momentos "Demostrar y
   explicar en el vídeo" del enunciado).
4. 💻 = terminal. La terminal que uses **casi siempre** es una sesión SSH a `docker-ga110`.
   La terminal local solo se usa en el bloque 0 y para crear la MV.

### 0.1. Ficheros que acompañan a esta guía

```text
~/ARSO/Practica_7/
├── Guia_Practica_7_ARSO.md              ← este documento
├── cloud-init-docker-ga110.yaml         ← script de configuración de la MV principal
├── Terraform/
│   ├── providers.tf
│   ├── variables.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── startup-nodos.sh                 ← instala Docker en cada nodo (lo usa Terraform)
│   └── terraform.tfvars.example
├── servidorWeb/                         ← apartado 9 (docker-compose en la MV)
│   ├── docker-compose.yml
│   ├── router.conf
│   ├── central/Dockerfile
│   └── sucursal/Dockerfile
├── servidorWeb2/                        ← apartado 10 (stack Swarm)
│   ├── docker-compose.yml
│   └── 00-paths.conf
└── scripts/
    ├── preparar-sshfs.sh                ← instala el plugin SSHFS en los 4 nodos
    ├── arreglar-alias-voldocker.sh      ← crea el alias by-id del volumen (si GCP no lo genera)
    └── verificar-volumen.sh             ← comprueba formateo, montaje, fstab y permisos
```

Cópialos a la MV con `scp` (el comando exacto está en cada bloque). Los dos directorios
`servidorWeb/` y `servidorWeb2/` **van al volumen compartido** (`/home/ubuntu/ga110`), así
que los nodos del clúster también los ven por SSHFS.

---

## 1. Datos del entorno

| Dato | Valor |
|---|---|
| Cuenta | `ga110@inlumine.ual.es` |
| Proyecto | `stunning-hull-435611-a1` |
| `login` | `ga110` |
| Región / zona | `us-central1` / `us-central1-a` (**todo en la misma zona**) |
| Red | `default` (la que ya existe) |
| Tipo de MV | `e2-micro` (Free Tier) |
| Disco de arranque | `pd-standard` de **10 GB** |
| Imagen | `ubuntu-2404-lts-amd64` (familia `ubuntu-os-cloud`) |
| Contraseña de `ubuntu` en `docker-ga110` | `ArsoP7.2026` (cámbiala si quieres; apúntala) |
| Profesor (compartir proyecto) | `jsanjuan@ual.es` — rol **Propietario** |

### 1.1. Inventario de recursos

| Recurso | Nombre | Dónde |
|---|---|---|
| MV principal | `docker-ga110` | `us-central1-a`, red `default` |
| Volumen de la MV principal | `voldocker-ga110` (10 GB) | `us-central1-a` |
| Punto de montaje | `/home/ubuntu/ga110` | dentro de `docker-ga110` |
| Script de configuración | `cloud-init-docker-ga110.yaml` | local → metadato `user-data` |
| Script copiado en la MV | `/home/ubuntu/ga110/script-ga110.sh` | dentro del volumen |
| Página web | `/home/ubuntu/ga110/html/index.html` | dentro del volumen |
| Clave de los nodos | `usuario-ubuntu-ga110.pem` | `~/.ssh/` de `docker-ga110` |
| Nodos del clúster | `nodo1-ga110` … `nodo4-ga110` | Terraform, misma zona |
| Volumen Docker SSHFS | `sshvolumen-ga110` (driver `vieux/sshfs`) | en los 4 nodos |
| Contenedor apartado 6 | `app-nodo1-ga110` | `nodo1`, puerto **80** |
| Servicio apartado 8 | `app-cluster-ga110` (5 réplicas) | Swarm, puerto **8080** |
| Webs apartado 9 | `servidorWeb/` → `central`, `sucursal`, `nginx-proxy` | `docker-ga110`, puerto **80** |
| Stack apartado 10 | `servidorWeb2/` → stack `servweb` | Swarm, puerto **8081** (el 8080 lo ocupa `app-cluster-ga110`) |
| Tag de firewall web | `web-ga110` | `nodo1`…`nodo4` + `docker-ga110` |
| Regla de firewall web | `allow-web-ga110` (tcp 80, 8080, 8081) | red `default` |

### 1.2. Mapa de lo que vas a construir

```text
                          Internet
                              │
        ┌─────────────────────┴──────────────────────┐
        │                                            │
 ┌──────┴───────────────┐                  ┌─────────┴──────────────────────┐
 │  docker-ga110        │                  │  nodo1-ga110 … nodo4-ga110     │
 │  e2-micro             │                  │  e2-micro ×4 (Terraform)       │
 │  10 GB + voldocker   │                  │  Docker + Swarm                │
 │  /home/ubuntu/ga110  │◄── SSHFS :22 ────│  sshvolumen-ga110 en cada nodo │
 │                      │                  │                                │
 │  · Terraform         │                  │  nodo1: app-nodo1-ga110 :80    │
 │  · nginx-proxy :80   │                  │  swarm: app-cluster-ga110 :8080│
 │    central/sucursal  │                  │  stack servweb :8081           │
 └──────────────────────┘                  └────────────────────────────────┘
        ▲                                              ▲
        └────────────── tú, por SSH (contraseña) ───────┘
                        y por navegador (HTTP)
```

**Idea clave:** el "almacenamiento compartido" **no** es un NAS: es un volumen Docker
(`vieux/sshfs`) que monta por SSH el directorio `/home/ubuntu/ga110` de `docker-ga110`.
Todo lo que escribas ahí se ve al instante desde cualquier nodo y desde cualquier
contenedor que monte el volumen. Esa es la respuesta a la mitad de las preguntas del vídeo.

---

## 2. Coste: qué cuesta y cómo minimizarlo

### 2.1. Precios de referencia (aproximados — verifica en la calculadora de GCP)

| Recurso | Precio | Nota |
|---|---|---|
| `e2-micro` | ≈ 0,0084 $/h (≈ 6 $/mes) | Mismo precio en `us-central1`, `us-east1`, `us-west1` |
| `e2-micro` *spot* | ≈ 0,0025 $/h | **No lo usamos**: te la pueden arrebatar en mitad de la demo |
| Disco `pd-standard` | ≈ 0,04 $/GB-mes | 10 GB por MV |
| Disco `pd-balanced` | ≈ 0,10 $/GB-mes | Evítalo |
| IP externa efímera | ≈ 0 $ mientras está asignada | Se pierde al apagar (la **interna** NO) |
| IP externa reservada sin usar | ≈ 0,004 $/h | No reserves ninguna |
| Red, subredes, reglas de firewall | 0 $ | Gratis |
| Snapshot | ≈ 0,026 $/GB-mes | **Cero snapshots** |
| Cloud NAT / balanceador | 0,025-0,045 $/h | **No se usan en esta práctica** |

### 2.2. Free Tier (lo que te ahorra el dinero)

- **744 h/mes de `e2-micro`** en total, sumando `us-central1`, `us-east1` y `us-west1`.
  Es un **banco de horas**, no "una MV gratis por región". Con 5 MVs, cada hora de
  práctica consume 5 h del banco → **148 h de práctica al mes** si las tuvieras encendidas
  siempre. Como las apagas, te sobra.
- **30 GB-mes de disco estándar.** Aquí hay 6 discos de 10 GB = **60 GB** → 30 GB de
  exceso (≈ 1,20 $/mes si los dejas un mes entero). Borrando al final: céntimos.
- **1 GB/mes de egreso** desde Norteamérica. Los `curl`, `lynx` y `scp` no llegan ni de lejos.

### 2.3. Reglas de oro (aplícalas en cada bloque)

1. **Todo en `us-central1-a`.** Una sola zona = cero tráfico inter-zona y cero sorpresas.
2. `e2-micro` **siempre**; disco **estándar de 10 GB** siempre.
3. **IP efímera** en las 5 MVs. La interna no cambia al apagar/encender (por eso el
   `sshcmd` de SSHFS se escribe con IP interna).
4. **Los 4 nodos se destruyen con `terraform destroy`** al acabar una sesión **si no has
   hecho nada dentro de ellos** (bloque 2). A partir del bloque 3 los nodos guardan estado
   propio (plugin SSHFS, volumen, Swarm, servicios): ahí se **detienen** las instancias y se
   reanudan, no se destruyen (ver §2.6). El state vive en el volumen, así que recrearlos
   cuesta un `terraform apply` de 2 minutos.
5. `docker-ga110` **se detiene**, no se borra (su volumen guarda el state de Terraform,
   los docker-compose y las claves).
6. **Cero** snapshots, imágenes, plantillas, IPs reservadas, balanceadores y Cloud NAT.
7. Al acabar: **borrado total** (bloque 6) y revisa Facturación al día siguiente.
8. Crea **alertas de presupuesto** de 1 € y 5 € (no cortan el gasto, avisan).

### 2.4. Presupuesto estimado

| Bloque | Consumo | Coste |
|---|---|---|
| 1 (MV + volumen) | 1 MV × 3 h + 20 GB disco | **0 €** |
| 2-3 (Terraform + Swarm) | 5 MVs × 4 h + 60 GB disco | **0 €** (cabe en las 744 h) |
| 4-5 (webs + stack) | 5 MVs × 4 h | **0 €** |
| Discos olvidados un mes | 30 GB de exceso | ≈ 1,20 € |
| **Total si limpias bien** | | **< 0,50 €** |

### 2.5. Cuándo apagar y cuándo destruir

| Momento | Acción | Por qué |
|---|---|---|
| Terminas el bloque 1 | **Detener** `docker-ga110` | Conservas volumen y configuración; pagas solo el disco |
| Terminas el bloque 2 (nodos aún "vacíos") | **Detener** `docker-ga110` + `terraform destroy` | Los nodos no guardan nada que no esté en Terraform |
| Pausa a mitad del bloque 3, 4 o 5 | **Detener** `docker-ga110` **y** los 4 nodos (**no** `destroy`) | Conservas plugin SSHFS, volumen, Swarm y servicios; solo cambian las IPs externas (§2.6) |
| Antes de grabar cualquier vídeo | **Encender** `docker-ga110` + arrancar/recrear nodos | Necesitas todo vivo |
| Terminas la práctica | **Bloque 6 completo** (`terraform destroy` + borrar todo) | No dejar nada facturando |

> **Aviso:** al **detener** una MV se libera su IP externa y cambia al arrancar. Las IPs
> internas se conservan. Por eso: el `sshcmd` de SSHFS usa la **interna**, y el
> `/etc/hosts` del apartado 9 usa `127.0.0.1`.

### 2.6. Pausar y reanudar sin perder el trabajo

A partir del bloque 3 los nodos **sí** guardan estado que no está en Terraform: el plugin
`vieux/sshfs`, el volumen `sshvolumen-ga110`, `known_hosts`, el clúster Swarm y los
servicios. Un `terraform destroy` los borra y obliga a repetir `preparar-sshfs.sh` +
`swarm init`/`join` + crear servicios (~10-15 min).

**Para una pausa corta, detén las instancias; no destruyas.**

```bash
# 💻 local — parar (y también docker-ga110, para no dejarla facturando)
gcloud compute instances stop nodo1-ga110 nodo2-ga110 nodo3-ga110 nodo4-ga110 \
  --zone=us-central1-a
gcloud compute instances stop docker-ga110 --zone=us-central1-a
```

| Qué se conserva al detener | Qué se pierde |
|---|---|
| Disco de cada MV, IP **interna**, plugin SSHFS, volumen, `known_hosts`, Swarm, contenedores y servicios | Solo la IP **externa** (es efímera): cambia al arrancar |

Coste mientras están paradas: únicamente los discos (10 GB × 5 ≈ 0,05 €/día, dentro del
Free Tier si no acumulas).

**Reanudar:**

```bash
# 1) 💻 local — arrancar
gcloud compute instances start docker-ga110 --zone=us-central1-a
gcloud compute instances start nodo1-ga110 nodo2-ga110 nodo3-ga110 nodo4-ga110 \
  --zone=us-central1-a

# 2) 💻 en docker-ga110 — refrescar state y regenerar el fichero de IPs
cd ~/ga110/Terraform
terraform apply -refresh-only -auto-approve
terraform output -json nodos > ~/ga110-ips.json
jq -r 'to_entries[] | "\(.key)\t\(.value.externa)"' ~/ga110-ips.json

# 3) comprobar que los 4 nodos responden y mantienen el plugin
for ip in $(jq -r 'to_entries[].value.externa' ~/ga110-ips.json); do
  echo "=========== $ip ==========="
  timeout 25 ssh -n -i ~/.ssh/usuario-ubuntu-ga110.pem \
    -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 ubuntu@"$ip" \
    'hostname; sudo docker plugin ls; sudo docker volume ls' \
    || echo "  -> sin respuesta: espera 60 s y repite"
done
```

> `Connection refused` en el 22 significa que la MV aún está arrancando, no que el firewall
> bloquee: un firewall descarta los paquetes y `ssh` se queda esperando (timeout).

**Los dos achaques típicos de la vuelta:**

| Síntoma | Causa | Arreglo |
|---|---|---|
| `ls /datos` vacío, `Transport endpoint is not connected` o el contenedor no arranca | El montaje SSHFS se quedó colgado al parar `docker-ga110` con los nodos encendidos | En el nodo afectado: `sudo systemctl restart docker`; si ya existe el Swarm (§6.5), en `nodo1`: `sudo docker service update --force app-cluster-ga110` |
| El servicio no levanta y `docker volume inspect sshvolumen-ga110` da error | El volumen quedó en mal estado | Recrearlo: `sudo docker volume rm sshvolumen-ga110` (con los contenedores parados) y repetir el paso 6 de §6.2 |

Tras un reinicio de Docker, `app-nodo1-ga110` vuelve solo (`--restart always`) y las
réplicas del Swarm se recolocan sin intervención.

---

## 3. Bloque 0 — Preparación

**Duración:** 20-30 min. **Coste:** 0 €.

### 3.1. Autenticar `gcloud` (💻 local)

La sesión de `gcloud` que tienes en el portátil está **caducada** (`Reauthentication
failed`). Esto solo afecta a la terminal local, no a la consola web.

```bash
gcloud auth login
gcloud config set project stunning-hull-435611-a1
gcloud config set compute/region us-central1
gcloud config set compute/zone us-central1-a
gcloud config list
```

Comprobación rápida:

```bash
gcloud compute instances list
gcloud compute disks list
gcloud compute addresses list
```

> Si `gcloud auth login` abre el navegador y no vuelve, usa
> `gcloud auth login --no-launch-browser` y pega el código en el navegador.

### 3.2. Facturación, crédito y presupuesto

1. Consola → ☰ → **Facturación** → *Información general*: comprueba **crédito restante**
   y **días** de trial. Si el trial ha caducado, todo se cobra a la tarjeta.
2. **Presupuestos y alertas** → *Crear presupuesto*:
   - Nombre: `presupuesto-arso-p7`
   - Ámbito: proyecto `stunning-hull-435611-a1`
   - Importe: **1 €** → alertas al 50 %, 90 % y 100 %.
3. Repite con **5 €** si quieres un segundo aviso.

### 3.3. Compartir el proyecto con el profesor

**IAM y administración** → *IAM* → **Conceder acceso** → principal `jsanjuan@ual.es` →
rol **Propietario** → *Guardar*.

### 3.4. Inventario: borrar restos de prácticas anteriores

Cualquier recurso vivo **sigue facturando**. Revisa estas páginas en este orden y borra
lo que no sea de la P7:

| # | Página de la consola | Qué buscar |
|---|---|---|
| 1 | Compute Engine → **Instancias de VM** (sin filtro de zona) | MVs encendidas de P6 |
| 2 | Compute Engine → **Grupos de instancias** | MIGs huérfanos |
| 3 | Compute Engine → **Plantillas de instancias** | Plantillas viejas |
| 4 | Compute Engine → **Discos** | Discos sueltos (¡facturan aunque la MV no exista!) |
| 5 | Compute Engine → **Imágenes** | Imágenes viejas |
| 6 | Compute Engine → **Snapshots** | Snapshots |
| 7 | Red de VPC → **Direcciones IP** | IPs estáticas **sin usar** |
| 8 | Red de VPC → **Reglas de firewall** | Reglas sueltas de P6 |
| 9 | Red de VPC → **Redes VPC** | `net-ga110`, `net2-ga110` |
| 10 | Servicios de red → **Balanceo de cargas** | Forwarding rules |
| 11 | Servicios de red → **Cloud NAT** | NATs |
| 12 | Servicios de red → **Routers** | Routers |

💻 Atajo de solo lectura:

```bash
gcloud compute instances list
gcloud compute disks list --filter="-users:*"
gcloud compute images list --no-standard-images
gcloud compute addresses list --filter="status=RESERVED"
gcloud compute firewall-rules list
```

> **No borres la red `default`** ni `default-allow-ssh`: las necesitas. Tampoco borres
> nada que el profesor aún tenga que corregir.

### 3.5. Cuotas (importante con 5 MVs)

**IAM y administración** → *Cuotas y límites del sistema* → filtra por `CPUs` en
`us-central1` y por `In-use IP addresses` en `us-central1`.

Necesitas margen para **5 MVs** en `us-central1-a`. Si no hay cuota:

- **Durante el Free Trial no se pueden pedir aumentos.**
- Solución: usa **3 nodos** en vez de 4 (`node_count = 3` en Terraform) → 4 MVs.
  En ese caso el Swarm queda 1 manager + 2 workers y hay que justificarlo en el vídeo.

### 3.6. Firewall: dejar "exclusivamente SSH"

La red `default` trae cuatro reglas que se aplican a **todas** las instancias:

| Regla | Qué abre | Acción en la P7 |
|---|---|---|
| `default-allow-ssh` | tcp:22 desde `0.0.0.0/0` | **Se mantiene** (se comprueba el origen) |
| `default-allow-icmp` | ICMP desde `0.0.0.0/0` | Se mantiene (no es un puerto; útil para diagnosticar) |
| `default-allow-internal` | todo entre `10.128.0.0/9` | Se mantiene (necesario para el Swarm y SSHFS) |
| `default-allow-rdp` | **tcp:3389** | **SE BORRA**: el enunciado pide "exclusivamente el puerto SSH" |

**Consola:** Red de VPC → *Firewall* → marca `default-allow-rdp` → **Eliminar**.

💻 Equivalente:

```bash
gcloud compute firewall-rules describe default-allow-ssh --format="value(sourceRanges[])"
gcloud compute firewall-rules delete default-allow-rdp
```

Si `default-allow-ssh` tuviera un origen raro (un `/32` de una práctica anterior), se
corrige así:

```bash
gcloud compute firewall-rules update default-allow-ssh --source-ranges=0.0.0.0/0
```

> **Opción más segura** (y la que se explica en el vídeo): restringir el SSH a tu IP
> pública y a la red interna. Ojo: si lo restringes **solo** a tu IP, el SSHFS de los
> nodos (que va por IP interna) deja de funcionar. Hay que crear **dos** reglas:
>
> ```bash
> # 1) SSH desde tu IP pública (sustituye por la tuya: curl -s ifconfig.me)
> gcloud compute firewall-rules update default-allow-ssh --source-ranges=<TU_IP>/32
> # 2) SSH desde dentro de la VPC (nodos -> docker-ga110, para SSHFS y Swarm)
> gcloud compute firewall-rules create allow-ssh-internal-ga110 \
>   --network=default --direction=INGRESS --action=ALLOW \
>   --rules=tcp:22 --source-ranges=10.128.0.0/9
> ```
>
> En la guía se asume la opción simple (`0.0.0.0/0`), porque el acceso es por contraseña
> y la MV se borra al terminar. Elige una y **sé coherente** en el vídeo.

> **El puerto 80 NO se abre aquí.** Se abre en el bloque 3 con la regla `allow-web-ga110`
> y el tag `web-ga110`, y así se justifica: "solo las instancias etiquetadas exponen web".

---

## 4. Bloque 1 — `docker-ga110`, cloud-init y volumen (apartados 1-3)

**Duración:** 40-50 min (10 de ellos esperando al `apt upgrade`). **Coste:** ~0 €.

Esto cubre los apartados 1, 2 y 3 del enunciado:

1. MV `docker-ga110` en la red `default`, `ubuntu` como único administrador, SSH por
   contraseña, y un script de configuración (cloud-init) que actualiza, instala Docker y
   añade `ubuntu` al grupo `docker`.
2. Volumen `voldocker-ga110` de 10 GB montado **permanentemente** en `/home/ubuntu/ga110`.
3. `script-ga110.sh` y `html/index.html` dentro de ese directorio.

### 4.1. Qué hace el cloud-init (y por qué)

Abre `cloud-init-docker-ga110.yaml`. Resumen de decisiones:

| Bloque del YAML | Qué hace | Por qué así |
|---|---|---|
| `users:` | Crea `ubuntu` con `sudo: ALL=(ALL) NOPASSWD:ALL` y `plain_text_passwd` | En GCP **no existe** el usuario `ubuntu` por defecto: los usuarios salen de los metadatos `ssh-keys`. Si no lo creas, no hay con quién entrar. `plain_text_passwd` + `lock_passwd: false` fija la contraseña sin usar el módulo `chpasswd`, que está deprecado |
| `ssh_pwauth: true` + `00-password-auth.conf` | Activa contraseña en sshd | `/etc/ssh/sshd_config.d/50-cloud-init.conf` la desactiva, y en `sshd_config` **gana la primera aparición** → el fichero tiene que llamarse `00-…` para ir antes |
| `write_files:` | Crea el override de sshd y el wrapper `docker-compose` | El enunciado pide `docker-compose` **ejecutable**; Ubuntu 24.04 solo trae el plugin `docker compose` |
| `runcmd` pasos 0-1 | Espera los locks de apt y ejecuta `dpkg --configure -a` | Evita el fallo más común: coincidir con `unattended-upgrades` y dejar dpkg a medias |
| `runcmd` paso 2 | `apt-get update` + `apt-get upgrade` con `--force-confold` | Apartado 1 del enunciado ("actualiza el sistema") sin preguntas interactivas |
| `runcmd` paso 3 | Instala `docker.io`, `fuse3`, `curl`, `jq`, `lynx`, `docker-compose-v2`… | Docker + herramientas de la demo, con fallback al `docker-compose` clásico |
| `runcmd` paso 4 | `usermod -aG docker ubuntu` + `systemctl enable --now docker` | Apartado 1: `ubuntu` en el grupo `docker`. El grupo solo se aplica a sesiones SSH **nuevas** |
| swap de 2 GB | `fallocate` + `fstab` | El bloque 5 mete Tomcat + WordPress + MariaDB en 1 GB de RAM. Sin swap, OOM |
| `runcmd` paso 7 | Instala Terraform | Lo usa el bloque 2 |

> **Historial de una decisión.** La primera versión de este YAML usaba `package_update`,
> `package_upgrade` y `packages:`. En la primera ejecución real, el `apt upgrade` se
> interrumpió y dejó `dpkg` a medias: a partir de ahí fallaron `docker.io`, el grupo
> `docker` y Terraform en cascada (`E: dpkg was interrupted`). Ahora **toda la
> instalación va en `runcmd`**, en orden, esperando el lock y reparando dpkg antes de
> empezar. Es más fácil de depurar y de repetir.

> **cloud-init ≠ startup-script.** cloud-init se ejecuta **una vez** (primer arranque);
> un *startup script* se ejecuta en **cada** arranque y repetiría el `apt upgrade`. Por eso
> usamos el metadato `user-data` y no `startup-script`. Esto se dice en el vídeo.

### 4.2. Crear la MV (consola web)

Compute Engine → **Crear instancia**:

| Campo | Valor |
|---|---|
| Nombre | `docker-ga110` |
| Región / Zona | `us-central1` / `us-central1-a` |
| Serie / Tipo de máquina | **E2** / `e2-micro` (2 vCPU compartidas, 1 GB) |
| Disco de arranque | **Cambiar** → SO `Ubuntu`, versión `Ubuntu 24.04 LTS`, tipo **Disco persistente estándar**, tamaño **10 GB** |
| Firewall | **Desmarcar** "Permitir tráfico HTTP" y "HTTPS" |
| Identidad y acceso a API | Cuenta de servicio: **cuenta de servicio predeterminada de Compute Engine** · Acceso: **Permitir el acceso completo a todas las Cloud APIs** |
| Opciones avanzadas → Administración → Metadatos | Añadir clave `enable-oslogin` = `FALSE` |
| Opciones avanzadas → Administración → Metadatos | Añadir clave `user-data` = **contenido completo** de `cloud-init-docker-ga110.yaml` |

> **El metadato `user-data` es la pieza crítica.** Si lo pegas mal (le falta la primera
> línea `#cloud-config`), la MV arranca sin Docker y sin usuario `ubuntu`.
> El acceso "completo a Cloud APIs" es lo que permite que **Terraform** cree instancias
> desde dentro de la MV usando su cuenta de servicio.

#### 4.2.1. Alternativa recomendada (💻 local): `gcloud` en una línea

Pegar 80 líneas de YAML en el campo de metadatos de la consola es propenso a errores.
Esta opción hace lo mismo y es la que se muestra en el vídeo:

```bash
cd ~/ARSO/Practica_7

gcloud compute instances create docker-ga110 \
  --zone=us-central1-a \
  --machine-type=e2-micro \
  --image-family=ubuntu-2404-lts-amd64 \
  --image-project=ubuntu-os-cloud \
  --boot-disk-size=10GB \
  --boot-disk-type=pd-standard \
  --network=default \
  --tags=ssh-ga110 \
  --scopes=cloud-platform \
  --metadata=enable-oslogin=FALSE \
  --metadata-from-file=user-data=cloud-init-docker-ga110.yaml
```

Qué hace cada opción:

| Opción | Por qué |
|---|---|
| `--image-family=ubuntu-2404-lts-amd64` | Siempre la última 24.04 LTS (parcheada) |
| `--boot-disk-size=10GB --boot-disk-type=pd-standard` | Lo más barato |
| `--network=default` | Lo pide el enunciado |
| `--tags=ssh-ga110` | Etiqueta para reglas futuras (el 80 se añade luego) |
| `--scopes=cloud-platform` | Terraform necesita crear instancias desde dentro |
| `--metadata=enable-oslogin=FALSE` | OS Login pisaría el usuario `ubuntu` por contraseña |
| `--metadata-from-file=user-data=…` | cloud-init |

**Espera 8-12 minutos** (el `apt upgrade` en una e2-micro es lento). Puedes seguir
mientras preparas el volumen (4.4) o ensayar el guion del vídeo.

### 4.3. Verificar el cloud-init y el acceso por contraseña

Espera a que cloud-init termine y conecta **con contraseña** (no con clave):

```bash
# desde tu portátil: fuerza autenticación por contraseña
ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password ubuntu@<IP_EXTERNA_DOCKER>
# contraseña: ArsoP7.2026
```

Dentro de la MV:

```bash
# 1) cloud-init terminó bien (busca "status: done")
cloud-init status --long

# 2) el usuario es ubuntu
whoami                      # ubuntu

# 3) administrador ÚNICO: solo ubuntu está en sudo
getent group sudo
getent group google-sudoers  # debe estar vacío o no existir

# 4) sudo sin contraseña (requisito del enunciado, nota 7)
sudo -n true && echo "sudo sin contraseña: OK"
sudo ls /                    # debe listar sin pedir nada

# 5) sshd acepta contraseña y solo el 22 está escuchando
sudo sshd -T | grep -iE 'passwordauthentication|permitrootlogin|pubkeyauthentication'
ss -tlnp | grep -E ':(22|80|8080)\b'

# 6) Docker y docker-compose
docker --version
docker compose version
docker-compose version      # wrapper -> "docker compose"

# 7) swap activa (para el bloque 5)
free -h
swapon --show

# 8) Terraform disponible
terraform version
```

Resultado esperado:

| Comprobación | Esperado |
|---|---|
| `whoami` | `ubuntu` |
| `getent group sudo` | `sudo:x:27:ubuntu` |
| `sudo ls /` | lista sin pedir contraseña |
| `passwordauthentication` | `yes` |
| `docker-compose version` | `Docker Compose version v2.x` |
| `swapon --show` | `/swapfile` de 2G |

> **Si `passwordauthentication` sale `no`**: el fichero `00-password-auth.conf` no se
> creó o sshd no se reinició. Arréglalo a mano:
> `sudo sh -c 'printf "PasswordAuthentication yes\n" > /etc/ssh/sshd_config.d/00-password-auth.conf' && sudo systemctl restart ssh`

#### 4.3.1. Si el `cloud-init` quedó a medias (`dpkg was interrupted`)

Síntomas típicos, todos juntos:

```text
cloud-init status --long   -> status: done / extended_status: degraded done / errors: []
docker --version           -> Command 'docker' not found
terraform version          -> command not found
tail /var/log/cloud-init-output.log
                           -> E: dpkg was interrupted, you must manually run 'dpkg --configure -a'
                           -> usermod: group 'docker' does not exist
                           -> Failed to enable unit: Unit file docker.service does not exist.
```

Causa: el `apt upgrade` se interrumpió (la MV se reinició o se detuvo a mitad, o coincidió
con `unattended-upgrades`) y `dpkg` quedó bloqueado a medias. **No es un fallo del disco ni
del usuario `ubuntu`**: los módulos que van antes (usuarios, contraseña, `write_files`) sí
se aplicaron; los de después (`apt`, `usermod`, `systemctl`) fallaron en cascada.

Reparación, en este orden:

```bash
# 1) comprobar que no hay otro apt trabajando y que hay disco
sudo lsof /var/lib/dpkg/lock-frontend 2>/dev/null || echo "apt libre"
df -h /

# 2) terminar lo que quedó a medias (puede tardar varios minutos: initramfs)
sudo dpkg --configure -a
sudo apt-get -y --fix-broken install

# 3) instalar lo que faltó (terraform ya encuentra el repo de HashiCorp)
sudo apt-get update -y
sudo apt-get install -y docker.io docker-compose-v2 fuse3 curl jq lynx unzip ca-certificates gnupg terraform

# 4) grupo y servicio
sudo usermod -aG docker ubuntu
sudo systemctl enable --now docker
```

Después, **cierra la sesión SSH y vuelve a entrar** (el grupo `docker` solo se aplica a
sesiones nuevas) y repite la verificación de 4.3.

> `extended_status: degraded done` con `errors: []` solo significa que cloud-init emitió un
> aviso, no que fallara. En la versión antigua del YAML ese aviso era
> `chpasswd.list: Deprecated`; el YAML actual ya no lo genera.

> **No hace falta recrear la MV** si ya está creada con la versión anterior: repara y sigue.
> El YAML nuevo solo se usa si algún día vuelves a crear la máquina desde cero.

### 4.4. Crear y adjuntar el volumen (apartado 2)

**Consola:** Compute Engine → **Discos** → *Crear disco*:

| Campo | Valor |
|---|---|
| Nombre | `voldocker-ga110` |
| Zona | `us-central1-a` (**tiene que ser la misma que la MV**) |
| Tipo | **Disco persistente estándar** |
| Tamaño | **10 GB** |

Luego, en la lista de discos: `voldocker-ga110` → **Adjuntar a instancia** →
`docker-ga110` → modo **Lectura y escritura** → *Adjuntar*.

💻 Equivalente:

```bash
gcloud compute disks create voldocker-ga110 \
  --size=10GB --type=pd-standard --zone=us-central1-a

gcloud compute instances attach-disk docker-ga110 \
  --disk=voldocker-ga110 --zone=us-central1-a
```

> **El disco no aparece "montado" por artefacto:** GCP solo lo conecta como bloque. El
> formateo y el montaje son tuyos. Esto es justo lo que se demuestra en el vídeo.

> **Si adjuntas el disco con la MV ya arrancada**, es normal que no aparezca al instante
> el alias `/dev/disk/by-id/google-voldocker-ga110`: lo genera udev a partir de los
> metadatos y a veces no se refresca solo. El disco **sí está conectado** (se ve como
> `sdb` en `lsblk`). El paso 4.5.1 lo resuelve; no es un fallo del disco.

### 4.5. Formatear y montar permanentemente en `/home/ubuntu/ga110` (💻 en la MV)

Esta sección tiene 6 pasos. **El orden importa:** se monta el volumen *antes* de crear
cualquier fichero dentro de `ga110`.

#### 4.5.1. Comprobar que el disco ha llegado y localizar su ruta estable

```bash
lsblk
```

Esperado: `sda` con las particiones de arranque (`/`, `/boot`, `/boot/efi`) y **`sdb` de
10G sin punto de montaje**. Ese `sdb` es `voldocker-ga110`.

```bash
lsblk -f /dev/sdb        # sin FSTYPE ni UUID -> disco vacío
sudo file -s /dev/sdb    # debe decir: /dev/sdb: data
```

Si `lsblk -f` mostrara un sistema de ficheros, **para**: sería un disco con datos y no hay
que formatearlo.

Ahora busca el alias estable:

```bash
ls -l /dev/disk/by-id/ | grep -i voldocker
```

Esperado:

```text
google-voldocker-ga110 -> ../../sdb
```

Puede aparecer también como `scsi-0Google_PersistentDisk_voldocker-ga110`: vale cualquiera
que contenga `voldocker`.

**Si no aparece nada**, no es un fallo del disco. Fuerza a udev y al agente de GCP a
regenerar los alias:

```bash
sudo systemctl status google-guest-agent --no-pager | head -5   # debe estar active (running)
sudo udevadm trigger --subsystem-match=block
sudo systemctl restart google-guest-agent
sleep 2
ls -l /dev/disk/by-id/ | grep -i voldocker
ls -l /dev/disk/by-path/  | grep -i voldocker
```

Si el agente estaba parado:

```bash
sudo systemctl enable --now google-guest-agent
sudo udevadm trigger --subsystem-match=block
```

**Si sigue sin aparecer**, tienes tres opciones:

1. Desadjuntar y volver a adjuntar el disco desde la consola (Compute Engine → Discos →
   `voldocker-ga110` → *Desadjuntar* → *Adjuntar a instancia*). El alias se crea entonces
   en el arranque del dispositivo.
2. Garantizarlo con una regla udev local (plan C, más abajo). Es determinista.
3. Continuar directamente con `/dev/sdb`, que en esta MV es inequívoco: es el único disco
   adicional y está vacío (verificado con `file -s`). **No pasa nada por usarlo aquí**,
   porque el `fstab` final va por `UUID` y deja de depender del nombre del dispositivo.

#### 4.5.1.1. Plan C — garantizar el alias con una regla udev (siempre funciona)

Si ni el agente ni el reattach lo crean, el disco no tiene nada malo: lo que falla es que
udev no ha asociado el número de serie del disco con su nombre en los metadatos. Se
resuelve creando **el mismo enlace que crearía GCP**, con una regla udev local. Es
persistente (sobrevive a reinicios), no toca el disco y no cambia nada del montaje.

**Opción rápida** (script incluido en el entregable, 💻 local):

```bash
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  ~/ARSO/Practica_7/scripts/arreglar-alias-voldocker.sh ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/
```

En la MV:

```bash
sudo bash /home/ubuntu/arreglar-alias-voldocker.sh
```

El script solo diagnostica y crea el alias: **no formatea ni monta nada**. Si prefieres
hacerlo a mano (es lo mismo, y así se ve en el vídeo), son 4 comandos:

```bash
# 1) ¿este disco expone número de serie?
udevadm info --query=property --name=/dev/sdb | grep -E 'ID_SERIAL|ID_PATH'

# 2) regla udev (si el paso 1 mostró ID_SERIAL_SHORT, usa la línea comentada)
sudo tee /etc/udev/rules.d/99-voldocker-ga110.rules >/dev/null <<'EOF'
SUBSYSTEM=="block", KERNEL=="sdb", ENV{DEVTYPE}=="disk", SYMLINK+="disk/by-id/google-voldocker-ga110"
# SUBSYSTEM=="block", ENV{ID_SERIAL_SHORT}=="voldocker-ga110", ENV{DEVTYPE}=="disk", SYMLINK+="disk/by-id/google-voldocker-ga110"
EOF

# 3) recargar reglas y recrear el enlace
sudo udevadm control --reload-rules
sudo udevadm trigger --action=add --sysname-match=sdb
sudo udevadm settle

# 4) comprobar que existe Y que apunta al disco correcto
ls -l /dev/disk/by-id/google-voldocker-ga110
```

Esperado:

```text
lrwxrwxrwx 1 root root 9 ... google-voldocker-ga110 -> ../../sdb
```

| Detalle | Por qué |
|---|---|
| `DEVTYPE=="disk"` | Crea el enlace solo para el disco entero, no para futuras particiones (`sdb1`) |
| `SYMLINK+="disk/by-id/…"` | udev crea el enlace dentro de `/dev`, con el mismo nombre que usa GCP |
| Regla por `ID_SERIAL_SHORT` (si existe) | Sobrevive aunque el disco cambie de `sdX` |
| Regla por `KERNEL=="sdb"` | Aquí es estable: `sda` es siempre el disco de arranque y este es el único adicional |

> **Qué decir en el vídeo (sin adornos):** "GCP no me generó el alias `by-id` de este
> disco, así que comprobé con `file -s` que `/dev/sdb` era el disco de 10 GB vacío y añadí
> una regla udev que crea el alias. El montaje final no depende del nombre: va en `/etc/fstab`
> por `UUID`." Es una solución legítima y demuestra que entiendes cómo se nombran los discos
> en Linux.

Comprueba en la plataforma que el disco está adjunto (💻 local):

```bash
gcloud compute instances describe docker-ga110 \
  --zone=us-central1-a --format='yaml(disks)'
```

Debe aparecer `deviceName: voldocker-ga110` y `mode: READ_WRITE`.

#### 4.5.2. Formatear (solo la primera vez en la vida del disco)

```bash
# ajusta la ruta a la que hayas confirmado en 4.5.1
DISCO=/dev/disk/by-id/google-voldocker-ga110     # o bien: DISCO=/dev/sdb

sudo file -s "$DISCO"                            # última comprobación: debe decir "data"
sudo mkfs.ext4 -m 0 -L voldocker "$DISCO"
```

- `-m 0`: 0 % de bloques reservados a root. En un disco de datos de 10 GB, el 5 % por
  defecto son 500 MB desperdiciados.
- `-L voldocker`: etiqueta, visible con `lsblk -f`.

> `DISCO` solo vive en esa sesión de shell. Si cierras y vuelves a entrar, vuelve a
> definirlo o escribe la ruta completa en cada comando.

> Formatear borra. Solo la primera vez. Si vuelves a este bloque con el disco ya montado,
> sáltate este paso.

#### 4.5.3. Montar

```bash
sudo mkdir -p /home/ubuntu/ga110
sudo mount "$DISCO" /home/ubuntu/ga110

findmnt /home/ubuntu/ga110
df -h /home/ubuntu/ga110
```

Esperado: `~10G` disponibles y `ext4` con la etiqueta `voldocker`.

#### 4.5.4. Hacerlo permanente (`fstab` por UUID)

```bash
UUID=$(sudo blkid -s UUID -o value "$DISCO")
echo "UUID detectado: $UUID"

sudo cp /etc/fstab /etc/fstab.bak
printf 'UUID=%s /home/ubuntu/ga110 ext4 defaults,nofail 0 2\n' "$UUID" | sudo tee -a /etc/fstab

cat /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
findmnt /home/ubuntu/ga110
```

| Elemento | Por qué |
|---|---|
| `UUID=` | Único identificador estable entre arranques; `/dev/sdb` y el alias `by-id` pueden cambiar |
| `nofail` | Si el disco no está adjunto, la MV **arranca igual** en vez de quedarse colgada |
| `0 2` | Sin `dump`; `fsck` en el arranque |
| `cp /etc/fstab /etc/fstab.bak` | Si te equivocas, `sudo cp /etc/fstab.bak /etc/fstab` y arreglado |

#### 4.5.5. Dar el directorio a `ubuntu` y comprobar escritura

```bash
sudo chown ubuntu:ubuntu /home/ubuntu/ga110
touch /home/ubuntu/ga110/prueba.txt && rm /home/ubuntu/ga110/prueba.txt && echo "escritura OK"
```

El punto de montaje lo crea root: sin el `chown`, `ubuntu` no puede escribir y el bloque 3
fallaría al crear ficheros.

#### 4.5.6. Probar que es permanente (esto va en el vídeo)

```bash
sudo reboot
```

Espera ~40 s y vuelve a entrar:

```bash
findmnt /home/ubuntu/ga110     # debe seguir montado
df -h /home/ubuntu/ga110
```

Si tras reiniciar no está montado, el problema está en `/etc/fstab` (UUID incorrecto o
falta `nofail`): `sudo mount -a` imprime el error literal.

#### 4.5.7. Verificación automática (antes y después del reinicio)

En vez de revisar 6 cosas a mano, hay un script que las comprueba todas y marca en rojo lo
que falla (solo lee, no monta ni formatea):

```bash
# 💻 local
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  ~/ARSO/Practica_7/scripts/verificar-volumen.sh ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/

# 💻 en la MV
sudo bash /home/ubuntu/verificar-volumen.sh
```

| Comprueba | Criterio de aprobado |
|---|---|
| Alias `by-id` | existe y apunta al disco de 10 GB (si no, solo es un aviso) |
| Sistema de ficheros | `ext4` y etiqueta `voldocker` |
| Montaje | `/home/ubuntu/ga110` montado desde el disco correcto |
| `/etc/fstab` | **exactamente una** línea, con `UUID=`, `ext4` y `nofail`, y UUID coincidente |
| Dueño y escritura | `ubuntu:ubuntu` y `touch` real como `ubuntu` |
| Swap | `swapfile` de 2 GB activo |

Aprobado = `Fallos: 0`. **Repítelo después del `reboot`**: ahí es donde se demuestra que es
permanente.

#### 4.5.8. Si algo salió mal: qué mirar y cómo rehacerlo

| Síntoma | Causa | Arreglo |
|---|---|---|
| `findmnt` no devuelve nada pero el `fstab` está bien | Se montó, pero se desmontó o no se aplicó | `sudo mount -a`; si da error, es el literal que hay que leer |
| `mount -a`: `already mounted` | El volumen ya estaba montado | Nada: `mount -a` es idempotente y ese aviso es inofensivo |
| Hay **2 líneas** para `/home/ubuntu/ga110` en `fstab` | Se ejecutó el `printf \| tee -a` dos veces | `sudo sed -i.bak '/[[:space:]]\/home\/ubuntu\/ga110[[:space:]]/d' /etc/fstab` y volver a añadir **una** línea |
| La línea usa `/dev/sdb` o el alias `by-id` | Se copió la ruta en vez del `UUID` | Ver tabla de abajo: sustituir por `UUID=<el del disco>` |
| Falta `nofail` | Se escribió `defaults` a secas | Añadirlo: `UUID=… /home/ubuntu/ga110 ext4 defaults,nofail 0 2` |
| La línea del `fstab` solo tiene 3 campos (`UUID=… /home/ubuntu/ga110 ext4` y nada más) | Se cortó el `printf` o se escribió a mano y se quedó a medias | Reescribirla completa: `UUID=… /home/ubuntu/ga110 ext4 defaults,nofail 0 2`. Sin opciones monta igual, pero **sin `nofail`** la MV puede no arrancar si el disco no está adjunto |
| `ubuntu` no puede escribir | Falta el `chown` o se hizo **antes** de montar | `sudo chown ubuntu:ubuntu /home/ubuntu/ga110` (después de montar) |
| "Los ficheros que creé en `ga110` desaparecieron" | Se crearon **antes** de montar: están en el disco de arranque, tapados | Desmontar, mover, volver a montar (abajo) |
| La MV arranca en *emergency mode* | `fstab` con UUID malo y sin `nofail` | Consola serie de GCP; comentar la línea y arrancar |

Sustituir una línea mala por la buena, sin duplicar:

```bash
DISCO=/dev/disk/by-id/google-voldocker-ga110
UUID=$(sudo blkid -s UUID -o value "$DISCO")
sudo cp /etc/fstab /etc/fstab.bak
sudo sed -i.bak '/[[:space:]]\/home\/ubuntu\/ga110[[:space:]]/d' /etc/fstab
printf 'UUID=%s /home/ubuntu/ga110 ext4 defaults,nofail 0 2\n' "$UUID" | sudo tee -a /etc/fstab
cat /etc/fstab
sudo mount -a && findmnt /home/ubuntu/ga110
```

Recuperar ficheros creados **antes** de montar (quedaron tapados):

```bash
sudo umount /home/ubuntu/ga110

# ahora se ve lo que hay en el disco de arranque
ls -la /home/ubuntu/ga110

# muévelo fuera y vuelve a montar
sudo mkdir -p /home/ubuntu/rescate
sudo mv /home/ubuntu/ga110/* /home/ubuntu/rescate/ 2>/dev/null || true

sudo mount "$DISCO" /home/ubuntu/ga110
sudo mv /home/ubuntu/rescate/* /home/ubuntu/ga110/ 2>/dev/null || true
rmdir /home/ubuntu/rescate 2>/dev/null || true
```

> **Orden que nunca falla:** montar → `chown` → crear ficheros. Si lo haces al revés, los
> ficheros no se pierden, pero quedan invisibles y el apartado 3 parece "roto".

### 4.6. Copiar el script y crear la página web (apartado 3)

Desde tu portátil (💻 local), **con contraseña** y sin crear usuarios extra en la MV:

```bash
cd ~/ARSO/Practica_7

# el script de configuración, tal como lo pide el enunciado (renombrado con tu login)
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  cloud-init-docker-ga110.yaml ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/ga110/script-ga110.sh
```

> **Alternativa más honesta si la MV se creó con una versión anterior del YAML**: el
> fichero que de verdad configuró esta máquina está guardado por cloud-init. Cópialo tú
> mismo dentro de la MV, así el entregable documenta **lo que realmente se ejecutó**:
>
> ```bash
> sudo cp /var/lib/cloud/instance/user-data.txt /home/ubuntu/ga110/script-ga110.sh
> sudo chown ubuntu:ubuntu /home/ubuntu/ga110/script-ga110.sh
> head -3 /home/ubuntu/ga110/script-ga110.sh   # debe empezar por #cloud-config
> ```
>
> Si no existe `/var/lib/cloud/instance/user-data.txt`, usa el `scp` de arriba.

En la MV (💻 SSH):

```bash
chmod 644 /home/ubuntu/ga110/script-ga110.sh
mkdir -p /home/ubuntu/ga110/html

cat > /home/ubuntu/ga110/html/index.html <<'EOF'
<!DOCTYPE html>
<html lang="es">
<head><meta charset="utf-8"><title>docker-ga110</title></head>
<body>
  <h1>Hola desde la MV docker-ga110!</h1>
  <p>Almacenamiento compartido con contenedores - ARSO Practica 7</p>
</body>
</html>
EOF

# comprobación
ls -l /home/ubuntu/ga110
cat /home/ubuntu/ga110/html/index.html
```

> **Nada de esto se hace antes de montar el volumen**: si creas los ficheros en
> `/home/ubuntu/ga110` y luego montas encima, quedan "tapados" (siguen en el disco de
> arranque, invisibles). Ese es el error clásico del apartado 2.

### 4.7. Cierre del bloque 1

- Verifica que el volumen se remonta tras reiniciar.
- **Detén la MV** (consola → Instancias → `docker-ga110` → *Detener*) o `gcloud compute
  instances stop docker-ga110 --zone=us-central1-a`.
- Anota la **IP interna** de `docker-ga110` (`10.128.0.x`): la necesitas para el `sshcmd`
  de SSHFS y **no cambia** al apagar/encender.

---

## 5. Bloque 2 — Terraform y el clúster (apartado 4)

**Duración:** 25-35 min (2 de ellos esperando el arranque). **Coste:** 4 MVs × 1 h ≈ 0 €.

Objetivo: desplegar **desde dentro de `docker-ga110`** un clúster de MVs Linux con
autenticación por pareja de claves `usuario-ubuntu-ga110.pem`.

> **Decisión: 4 nodos, no 3.** El apartado 4 pide 3 MVs (`nodo1..nodo3`) y el apartado 7
> pide "un único nodo Manager y **tres** nodos Workers". Con 3 MVs eso es imposible. Se
> despliegan 4 (`nodo1` manager + `nodo2..nodo4` workers): se cumple el apartado 4 (existen
> los tres nodos pedidos) y el 7 al pie de la letra. Coste extra: ≈ 0 € dentro del Free
> Tier. **Dilo en el vídeo**, es una decisión, no un descuido.

### 5.1. Cómo se autentica Terraform (sin ficheros de credenciales)

Terraform corre **dentro** de `docker-ga110` y usa la **cuenta de servicio** de la MV a
través del servidor de metadatos. No hay que descargar ninguna clave JSON: por eso la MV
se creó con `--scopes=cloud-platform`. La llamada es transparente:

```bash
curl -s -H "Metadata-Flavor: Google" \
	  http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/email
# -> xxxx-compute@developer.gserviceaccount.com
```

### 5.2. Crear la clave `usuario-ubuntu-ga110.pem` (💻 en `docker-ga110`)

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh

ssh-keygen -t rsa -b 3072 -m PEM -f ~/.ssh/usuario-ubuntu-ga110.pem -N ""

chmod 600 ~/.ssh/usuario-ubuntu-ga110.pem
ls -l ~/.ssh/usuario-ubuntu-ga110.pem*
```

| Parámetro | Por qué |
|---|---|
| `-t rsa -b 3072` | RSA de 3072 bits: es el formato que espera un fichero `.pem` clásico |
| `-m PEM` | Fuerza el formato **PEM** (el moderno es OpenSSH). Sin `-m PEM`, OpenSSH 9 puede generar formato nuevo y algunas herramientas no lo leen |
| `-f …` | El nombre que exige el enunciado, con tu login |
| `-N ""` | Sin passphrase: las conexiones automáticas (Terraform no, pero tú sí) no piden nada |

La clave **pública** (`.pub`) se queda en formato OpenSSH (`ssh-rsa AAAA…`), que es lo que
GCP espera en el metadato `ssh-keys`.

### 5.3. Copiar los ficheros de Terraform (💻 local)

```bash
cd ~/ARSO/Practica_7
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  -r Terraform ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/ga110/
```

En la MV, revisa el contenido:

```bash
cd /home/ubuntu/ga110/Terraform
ls -l
```

> **Mayúscula y minúscula importan.** El enunciado llama al directorio `Terraform`, con T
> mayúscula, y Linux distingue: `ga110/terraform` y `ga110/Terraform` son dos directorios
> distintos. Si `cd` dice `No such file or directory`, comprueba el nombre real con
> `ls -l /home/ubuntu/ga110/` y usa exactamente ese.

### 5.4. Los cuatro ficheros, explicados

| Fichero | Contenido | Por qué |
|---|---|---|
| `providers.tf` | `required_providers` (google `~> 6.0`) + `provider "google"` con proyecto/región/zona | Fija la versión del proveedor (reproducible) y de dónde salen las credenciales |
| `variables.tf` | `project_id`, `region`, `zone`, `node_count=4`, `machine_type=e2-micro`, `ssh_public_key_path`… | Todo parametrizado: cambiar a 3 nodos = cambiar una variable |
| `main.tf` | `google_compute_instance` con `count = var.node_count` | Los 4 nodos son **el mismo recurso repetido**: menos código y menos errores |
| `outputs.tf` | Nombre, IP interna y IP externa de cada nodo + comando SSH listo | Evita copiar IPs a mano (y se ve en el vídeo) |

Lo importante de `main.tf`:

| Línea | Qué hace | Por qué |
|---|---|---|
| `name = "nodo${count.index + 1}-ga110"` | `nodo1-ga110` … `nodo4-ga110` | Nombres del enunciado + login |
| `boot_disk.initialize_params.type = "pd-standard"` | Disco barato | Free Tier |
| `access_config {}` | Asigna IP **externa efímera** | 0 € y permite SSH desde tu portátil |
| `metadata = { ssh-keys = "ubuntu:<clave>" }` | Autoriza la clave pública | Es el mecanismo de GCP; el *guest agent* crea el usuario `ubuntu` con sudo |
| `tags = ["ssh-ga110","web-ga110"]` | Etiquetas | La regla `allow-web-ga110` solo afecta a estas MVs |
| `metadata_startup_script` | `startup-nodos.sh` | Instala Docker en cada nodo al arrancar (idempotente) |
| `deletion_protection = false` | Permite `terraform destroy` | Sin esto, hay que quitar la protección a mano |

### 5.5. Aplicar (💻 en `docker-ga110`)

```bash
cd /home/ubuntu/ga110/Terraform

cp terraform.tfvars.example terraform.tfvars
# rellena el proyecto real (o déjalo como está: ya viene el correcto)
nano terraform.tfvars

terraform init          # descarga el proveedor (~100 MB, 1 min)
terraform fmt           # formatea
terraform validate      # comprueba sintaxis y tipos
terraform plan          # 4 instancias a crear
terraform apply -auto-approve
```

Salida esperada (resumen):

```text
Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

comandos_ssh = [
  "ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@34.x.x.x",
  ...
]
nodos = {
  "nodo1-ga110" = { externa = "34.x.x.x", interna = "10.128.0.y" }
  ...
}
```

Guarda las IPs en un fichero (te hará falta en todos los bloques siguientes y en el vídeo).
Usa **`-json nodos`** (un solo output): el fichero queda como un mapa limpio y todos los
`jq` de la guía funcionan igual:

```bash
terraform output -json nodos > ~/ga110-ips.json
jq -r 'to_entries[] | "\(.key)\t\(.value.interna)\t\(.value.externa)"' ~/ga110-ips.json
```

> **Ojo con `terraform output -json` sin nombre.** Ese comando guarda *todos* los outputs y
> envuelve cada uno en `{"sensitive":…, "type":…, "value":…}`, así que el mapa real queda en
> `.nodos.value`. Si tienes un fichero así, conviértelo o usa
> `jq -r '.nodos.value | to_entries[].value.externa' ~/ga110-ips.json`.
> Con el `-json nodos` de arriba no hay envoltorio: `jq -r 'to_entries[].value.externa'`.

> **El state (`terraform.tfstate`) queda en el volumen.** Si apagas y enciendes
> `docker-ga110`, `terraform plan` sigue sabiendo qué existe. Si lo pierdes, Terraform
> intentará crear nodos duplicados.

### 5.6. Verificar el clúster

En la consola: Compute Engine → Instancias → deberías ver `nodo1-ga110` … `nodo4-ga110`
en `us-central1-a`, todas `e2-micro` y con IP externa.

💻 desde `docker-ga110`:

```bash
# SSH con la clave .pem (el guest agent tarda ~1 min en crear el usuario ubuntu)
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@<IP_EXTERNA_NODO1> 'hostname; whoami; sudo -n true && echo sudo-ok'

# Docker instalado por el startup script (2-3 min tras el arranque)
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@<IP_EXTERNA_NODO1> 'docker --version; systemctl is-active docker'

# repetir en nodo2, nodo3 y nodo4
```

Atajo con las IPs del output:

```bash
for ip in $(jq -r 'to_entries[].value.externa' ~/ga110-ips.json); do
  echo "=== $ip ==="
  ssh -i ~/.ssh/usuario-ubuntu-ga110.pem -o StrictHostKeyChecking=accept-new \
      ubuntu@$ip 'hostname; docker --version'
done
```

> Si algún nodo dice `docker: command not found`, espera 1-2 minutos: el startup script
> sigue instalando. Si sigue sin estar, `sudo tail -n 50 /var/log/cloud-init-output.log`.

### 5.7. Cierre del bloque 2

No hace falta destruir todavía si vas a encadenar el bloque 3 en la misma sesión. Si
paras aquí:

```bash
cd /home/ubuntu/ga110/Terraform
terraform destroy -auto-approve     # borra los 4 nodos; el state se actualiza
```

Y detén `docker-ga110` desde la consola.

---

## 6. Bloque 3 — SSHFS, Swarm y 5 réplicas (apartados 5-8)

**Duración:** 60-75 min. **Coste:** 5 MVs × 2 h ≈ 0 €.

Resumen de lo que se construye:

| Apartado | Qué | Dónde |
|---|---|---|
| 5 | Plugin `vieux/sshfs` + volumen `sshvolumen-ga110` que monta `/home/ubuntu/ga110` de `docker-ga110` | En los **4** nodos |
| 6 | `app-nodo1-ga110` (nginx) sirviendo la página compartida en el **80** | `nodo1` |
| 7 | Docker Swarm: **1 manager** (`nodo1`) + **3 workers** (`nodo2..4`) | Clúster |
| 8 | `app-cluster-ga110` con **5 réplicas** en el **8080** | Swarm |

### 6.1. Por qué el volumen hay que crearlo en TODOS los nodos

Un volumen con driver `vieux/sshfs` **no es global**: se crea en el nodo donde ejecutas
`docker volume create` y solo existe ahí. Si despliegas 5 réplicas y solo `nodo1` tiene el
volumen, las réplicas de `nodo2`, `nodo3` y `nodo4` arrancan con un volumen local **vacío**
y nginx sirve su página por defecto ("Welcome to nginx!"). El servicio parece funcionar y
no comparte nada.

La solución: **mismo plugin + mismo nombre de volumen en cada nodo**. Cada nodo monta por
SSH el mismo directorio remoto, así que todas las réplicas ven exactamente los mismos
ficheros. Eso es lo que permite responder "¿cómo compruebas que el volumen comparte datos
entre contenedores en hosts distintos?".

### 6.2. Preparar el acceso SSH de los nodos a `docker-ga110`

El plugin SSHFS **no soporta contraseña** (no es interactivo): necesita clave. Y la clave
tiene que ser de **cada nodo**, no la `.pem` que usas tú.

Se hace con el script `scripts/preparar-sshfs.sh`, que se ejecuta **en `docker-ga110`**:
por cada nodo genera un par `id_rsa`, autoriza la pública en
`~/.ssh/authorized_keys` de `ubuntu@docker-ga110`, instala el plugin y crea el volumen.

💻 local:

```bash
cd ~/ARSO/Practica_7
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  -r scripts ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/ga110/
```

💻 en `docker-ga110`:

```bash
chmod +x ~/ga110/scripts/preparar-sshfs.sh
~/ga110/scripts/preparar-sshfs.sh
```

> El script lee las IPs de `~/ga110/Terraform` (con T mayúscula, como el enunciado). Si tu
> directorio tiene otro nombre, pásalo: `TF_DIR=$HOME/ga110/mi_directorio ~/ga110/scripts/preparar-sshfs.sh`.

El script hace, para cada nodo, exactamente esto (por si lo quieres hacer a mano):

```bash
NODO_IP=<IP_EXTERNA_NODO>
IP_DOCKER=<IP_INTERNA_DOCKER>

# 1) clave propia del nodo (nombre id_rsa: el plugin lo espera así)
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$NODO_IP \
  'test -f ~/.ssh/id_rsa || ssh-keygen -t rsa -b 3072 -f ~/.ssh/id_rsa -N "" -q'

# 2) autorizar la pública en docker-ga110
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$NODO_IP 'cat ~/.ssh/id_rsa.pub' \
  >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys

# 3) el nodo entra sin contraseña en docker-ga110 (imprescindible para SSHFS)
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$NODO_IP \
  "ssh -o StrictHostKeyChecking=accept-new ubuntu@$IP_DOCKER hostname"

# 4) plugin SSHFS
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$NODO_IP \
  'sudo docker plugin install --grant-all-permissions vieux/sshfs sshkey.source=/home/ubuntu/.ssh'

# 5) pre-sembrar known_hosts de root (el plugin corre como root)
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$NODO_IP \
  "sudo ssh -o StrictHostKeyChecking=accept-new -i /home/ubuntu/.ssh/id_rsa ubuntu@$IP_DOCKER true"

# 6) el volumen
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$NODO_IP \
  "sudo docker volume create -d vieux/sshfs \
     -o sshcmd=ubuntu@$IP_DOCKER:/home/ubuntu/ga110 \
     -o sshkey.source=/home/ubuntu/.ssh \
     -o allow_other \
     sshvolumen-ga110"
```

Comprobación **en `nodo1`** (y luego repetir en los demás):

```bash
sudo docker plugin ls
# ID  NAME                DESCRIPTION               ENABLED
# x   vieux/sshfs:latest  sshFS plugin for Docker   true

sudo docker volume ls
sudo docker volume inspect sshvolumen-ga110

# la prueba de fuego: un contenedor desechable que lee el volumen
sudo docker run --rm -v sshvolumen-ga110:/datos alpine ls -l /datos
# deben aparecer: html  script-ga110.sh  Terraform  scripts ...
```

| Comprobación | Esperado |
|---|---|
| `docker plugin ls` | `vieux/sshfs` con `ENABLED true` |
| `docker volume inspect` | `"Driver": "vieux/sshfs"` |
| `docker run … ls /datos` | Lista `html`, `script-ga110.sh`, `Terraform`… |
| Si sale la lista | El almacenamiento compartido **funciona** |

### 6.3. Abrir el 80, el 8080 y el 8081 solo a las MVs etiquetadas

**Consola:** Red de VPC → *Firewall* → **Crear regla**:

| Campo | Valor |
|---|---|
| Nombre | `allow-web-ga110` |
| Red | `default` |
| Dirección | Entrada |
| Destinos | **Etiquetas de destino** → `web-ga110` |
| Rangos de IP de origen | `0.0.0.0/0` |
| Protocolos y puertos | `tcp:80,8080,8081` |

💻 Equivalente:

```bash
gcloud compute firewall-rules create allow-web-ga110 \
  --network=default --direction=INGRESS --action=ALLOW \
  --rules=tcp:80,tcp:8080,tcp:8081 \
  --source-ranges=0.0.0.0/0 \
  --target-tags=web-ga110
```

> Los 4 nodos ya llevan el tag `web-ga110` desde Terraform. `docker-ga110` **no** lo lleva
> todavía: se le añade en el bloque 4, cuando toque servir el `servidorWeb`. Así el
> apartado 1 sigue cumpliendo "exclusivamente SSH" mientras dura.

### 6.4. Apartado 6 — `app-nodo1-ga110` en el puerto 80

💻 en `nodo1`:

```bash
sudo docker run -d \
  --name app-nodo1-ga110 \
  --restart always \
  -p 80:80 \
  -v sshvolumen-ga110:/usr/share/nginx/html \
  nginx:latest

sudo docker ps
curl -s localhost | head -5
```

El `-v` es la clave: nginx sirve `/usr/share/nginx/html`, que es el volumen SSHFS, que es
`/home/ubuntu/ga110/html` de `docker-ga110`. Verás:

```html
<h1>Hola desde la MV docker-ga110!</h1>
```

Y desde tu portátil: `http://<IP_EXTERNA_NODO1>`.

| Pieza | Por qué |
|---|---|
| `-p 80:80` | El enunciado pide navegar al puerto 80 de `nodo1` |
| `--restart always` | Si se reinicia la MV, el contenedor vuelve |
| `-v sshvolumen-ga110:/usr/share/nginx/html` | Sirve el contenido compartido, no una copia |

### 6.5. Apartado 7 — Docker Swarm (1 manager + 3 workers)

💻 en `nodo1`:

```bash
# IP interna de nodo1 (la del output de Terraform)
sudo docker swarm init --advertise-addr <IP_INTERNA_NODO1>
```

La salida trae el comando de unión. Para verlo otra vez:

```bash
sudo docker swarm join-token worker
# docker swarm join --token SWMTKN-1-xxxx <IP_INTERNA_NODO1>:2377
```

💻 en `nodo2`, `nodo3` y `nodo4` (el mismo comando en los tres):

```bash
sudo docker swarm join --token SWMTKN-1-xxxx <IP_INTERNA_NODO1>:2377
```

💻 de vuelta en `nodo1`:

```bash
sudo docker node ls
```

Resultado esperado:

```text
ID                            HOSTNAME       STATUS    AVAILABILITY   MANAGER STATUS   ENGINE VERSION
abc123 *                      nodo1-ga110    Ready     Active         Leader           2x.x
def456                        nodo2-ga110    Ready     Active                          2x.x
ghi789                        nodo3-ga110    Ready     Active                          2x.x
jkl012                        nodo4-ga110    Ready     Active                          2x.x
```

| Dato | Por qué |
|---|---|
| `--advertise-addr` con IP **interna** | Los nodos se ven por la red `default` (10.128.0.0/9). Con la externa, el tráfico saldría y volvería |
| Puertos 2377/tcp, 7946 tcp+udp, 4789/udp | Los cubre `default-allow-internal`; no hay que crear reglas |
| Solo `nodo1` manager | Requisito del enunciado. Los managers son impares por el consenso Raft: 1 es válido para un laboratorio (no tolera caídas, pero no las habrá) |

### 6.6. Apartado 8 — `app-cluster-ga110` con 5 réplicas

💻 en `nodo1`:

```bash
sudo docker service create \
  --name app-cluster-ga110 \
  --replicas 5 \
  --publish published=8080,target=80 \
  --mount type=volume,source=sshvolumen-ga110,target=/usr/share/nginx/html \
  nginx:latest
```

Comprobación:

```bash
sudo docker service ls
# ID  NAME                MODE        REPLICAS  IMAGE         PORTS
# xx  app-cluster-ga110   replicated  5/5       nginx:latest  *:8080->80/tcp

sudo docker service ps app-cluster-ga110      # en qué nodo está cada réplica
sudo docker service logs --tail 20 app-cluster-ga110
```

Desde el portátil: `http://<IP_EXTERNA_NODO2>:8080` → "Hola desde la MV docker-ga110!".
Y también `http://<IP_EXTERNA_NODO3>:8080` y `http://<IP_EXTERNA_NODO4>:8080`.

> **El puerto 8080, no el 80.** El *routing mesh* de Swarm publica el puerto en **todos**
> los nodos, y `nodo1` ya tiene el 80 ocupado por `app-nodo1-ga110`. El enunciado permite
> reasignar a 8080 (notas al pie 10 y 13). En el vídeo se justifica en una frase.

#### 6.6.1. Prueba de que el volumen es compartido entre hosts diferentes

Esta es **la demostración** del primer bloque de preguntas:

```bash
# 1) en docker-ga110: cambiar la página
cat > /home/ubuntu/ga110/html/index.html <<'EOF'
<!DOCTYPE html><html><body>
<h1>Hola desde la MV docker-ga110!</h1>
<p>Cambiado a las $(date) — prueba de volumen compartido</p>
</body></html>
EOF

# 2) en nodo2: sin reiniciar nada, la página ya es la nueva
curl -s http://<IP_EXTERNA_NODO2>:8080 | grep -i cambia

# 3) en nodo3 y nodo4: idem
curl -s http://<IP_EXTERNA_NODO3>:8080 | grep -i cambia

# 4) dentro de una réplica concreta, en cualquier nodo
sudo docker ps --filter name=app-cluster-ga110 -q | head -1 | xargs -r sudo docker exec -i sh -c 'ls -l /usr/share/nginx/html; head -3 /usr/share/nginx/html/html/index.html'
```

Si el volumen **no** fuera compartido, las réplicas de `nodo2`/`nodo3`/`nodo4` mostrarían
"Welcome to nginx!" y el cambio no aparecería. La diferencia es la prueba.

#### 6.6.2. Escalar (segunda pregunta del bloque)

```bash
sudo docker service scale app-cluster-ga110=12
sudo docker service ps app-cluster-ga110 | head -20
# reparto: 3 por nodo, aproximadamente
sudo docker service scale app-cluster-ga110=5
```

Con 12 réplicas se ve el reparto real por nodos, y con `scale` a 5 vuelve al estado del
enunciado. Cada réplica nueva monta el mismo volumen: mismo contenido, hosts distintos.

### 6.7. Cierre del bloque 3

- Si grabas ahora, no apagues nada hasta terminar el vídeo 2.
- Al acabar la sesión, **detén** las 5 MVs (no `destroy`): te llevas el plugin SSHFS, el
  volumen y el Swarm intactos. Ver §2.6 para parar y reanudar sin perder nada.
- `terraform destroy` solo si renuncias a lo hecho dentro de los nodos (habría que repetir
  `preparar-sshfs.sh` + `swarm init`/`join` + servicios).

---

## 7. Bloque 4 — Subdominios en `docker-ga110` (apartado 9)

**Duración:** 30-40 min. **Coste:** 0 € (la MV ya está encendida).

Objetivo: dos webs de la empresa `ejemplo.com` (`central` y `sucursal`) servidas desde
`docker-ga110`, accesibles:
- **desde dentro** por nombre: `curl http://central.ejemplo.com`
- **desde fuera** por ruta: `lynx http://<IP_EXTERNA_DOCKER>/central` y `/sucursal` ← lo que pide la demo

### 7.1. Copiar los ficheros (💻 local)

```bash
cd ~/ARSO/Practica_7
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  -r servidorWeb ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/ga110/
```

La estructura que queda:

```text
/home/ubuntu/ga110/servidorWeb/
├── docker-compose.yml
├── router.conf
├── central/Dockerfile
└── sucursal/Dockerfile
```

### 7.2. Qué contiene cada fichero y por qué

**`docker-compose.yml`** (versión del enunciado + un servicio extra):

| Servicio | Imagen | Puerto | Para qué |
|---|---|---|---|
| `central` | `build: ./central` (`httpd:latest`) | — | Web de la central |
| `sucursal` | `build: ./sucursal` (`httpd:latest`) | — | Web de la sucursal |
| `nginx-proxy` | `jwilder/nginx-proxy` | **8080** | Enrutado **por nombre** (`VIRTUAL_HOST`), tal como pide el enunciado |
| `router` | `nginx:alpine` | **80** | Enrutado **por ruta** (`/central`, `/sucursal`) para el acceso desde fuera |

**`central/Dockerfile`**:

```dockerfile
FROM httpd:latest
RUN echo "<html><head><meta charset=\"utf-8\"><title>Central</title></head><body><h1>Central</h1><p>Esta es la central de la empresa ga110.</p></body></html>" \
    > /usr/local/apache2/htdocs/index.html
```

**`sucursal/Dockerfile`**: idéntico con `Esta es la sucursal de la empresa ga110.`.

**`router.conf`** (el fichero que hace posible el apartado):

```nginx
# nginx arranca ANTES que central/sucursal -> si se resuelve el nombre al
# cargar la config, nginx muere con "host not found in upstream".
# Solución: resolver de Docker + proxy_pass con variable (resuelve en caliente).
resolver 127.0.0.11 valid=10s ipv6=off;

# --- por nombre -------------------------------------------------------
server {
    listen 80;
    server_name central.ejemplo.com;
    location / {
        set $up_central central;
        proxy_pass http://$up_central:80;
        proxy_set_header Host $host;
    }
}
server {
    listen 80;
    server_name sucursal.ejemplo.com;
    location / {
        set $up_sucursal sucursal;
        proxy_pass http://$up_sucursal:80;
        proxy_set_header Host $host;
    }
}

# --- por ruta (host desconocido = nos llaman por IP) -------------------
server {
    listen 80 default_server;
    server_name _;

    location = / { return 302 /central; }

    location /central {
        set $up_central central;
        rewrite ^/central/?$     / break;
        rewrite ^/central/(.*)$  /$1 break;
        proxy_pass http://$up_central:80;
        proxy_set_header Host central.ejemplo.com;
    }
    location /sucursal {
        set $up_sucursal sucursal;
        rewrite ^/sucursal/?$     / break;
        rewrite ^/sucursal/(.*)$  /$1 break;
        proxy_pass http://$up_sucursal:80;
        proxy_set_header Host sucursal.ejemplo.com;
    }
}
```

Dos detalles que **no** son cosméticos:

| Detalle | Por qué |
|---|---|
| `resolver 127.0.0.11` + `proxy_pass http://$variable` | Con la IP fija (`proxy_pass http://central:80`) nginx resuelve el nombre **al cargar** y, si `central` aún no está arriba, aborta. Con variable resuelve **en cada petición**, y además no se queda con una IP vieja si el contenedor se recrea |
| `rewrite ^/central/(.*)$ /$1 break` | Sin esto, nginx reenvía `/central/` tal cual y Apache contesta 404, porque en el contenedor la ruta es `/`. Se ha verificado con `nginx -t` y con contenedores reales |

### 7.3. Por qué hacen falta modificaciones (esta es la respuesta del vídeo)

| Problema | Detalle | Solución |
|---|---|---|
| `jwilder/nginx-proxy` enruta **solo por nombre de host** | Usa `VIRTUAL_HOST` y compara el `Host:`. Desde fuera no hay DNS para `ejemplo.com`, así que el navegador manda `Host: <IP>` y el proxy contesta 503 | Un `server` propio (`router`) que enruta por **ruta** además de por nombre |
| `nginx-proxy` no puede compartir el 80 con otro `server` sin dueño | Su bloque por defecto (`default_server`) devuelve 503 a hosts desconocidos y no se puede sobrescribir sin duplicar `default_server` | Se le da el **8080** a `nginx-proxy` (demuestra `VIRTUAL_HOST`) y el **80** al `router` (atiende hosts desconocidos) |
| No hay DNS para `central.ejemplo.com` | `/etc/hosts` del enunciado resuelve solo **dentro** de la MV | `/etc/hosts` para el acceso por nombre desde dentro; `/central` y `/sucursal` para el acceso por IP desde fuera |
| El firewall solo abre el 22 | La MV no tiene el tag `web-ga110` | Añadir el tag → la regla `allow-web-ga110` (80/8080) ya existe desde el bloque 3 |
| El 80 está publicado en la MV, no en los nodos | No hay conflicto: el Swarm usa 8080 | — |

> **Alternativa válida** si prefieres ceñirte al compose literal: deja `nginx-proxy` en
> `80:80` y añade al final del `docker-compose.yml` un `DEFAULT_HOST`... **no funciona
> para rutas**: `nginx-proxy` no soporta `VIRTUAL_PATH`. Por eso el `router` es la
> modificación mínima que cumple el requisito.

### 7.4. Levantar las webs (💻 en `docker-ga110`)

```bash
cd /home/ubuntu/ga110/servidorWeb

# 1) /etc/hosts: los nombres apuntan a la propia MV (no hay DNS real)
sudo tee -a /etc/hosts >/dev/null <<'EOF'
127.0.0.1 central.ejemplo.com
127.0.0.1 sucursal.ejemplo.com
EOF
getent hosts central.ejemplo.com sucursal.ejemplo.com

# 2) construir y arrancar (el enunciado dice docker-compose build / up)
sudo docker-compose build
sudo docker-compose up -d
# "up -d" para no quedarte con la terminal secuestrada; sin "-d" hace lo mismo pero en primer plano

# 3) estado
sudo docker-compose ps
sudo docker ps --format 'table {{.Names}}\t{{.Ports}}\t{{.Status}}'
```

Comprobación **desde dentro** (por nombre, como pide el enunciado):

```bash
curl -s http://central.ejemplo.com
curl -s http://sucursal.ejemplo.com
```

Comprobación **por ruta** (desde dentro también):

```bash
curl -s http://127.0.0.1/central
curl -s http://127.0.0.1/sucursal
curl -I http://127.0.0.1/          # 302 -> /central
```

Comprobación del `nginx-proxy` por nombre en el 8080:

```bash
curl -s -H 'Host: central.ejemplo.com'  http://127.0.0.1:8080
curl -s -H 'Host: sucursal.ejemplo.com' http://127.0.0.1:8080
```

### 7.5. Abrir el 80 de la MV y navegar desde fuera

La MV todavía solo tiene el tag `ssh-ga110`. Se le añade el tag web:

**Consola:** Compute Engine → Instancias → `docker-ga110` → *Editar* → *Herramientas de
redes* → Etiquetas de red → añadir `web-ga110` → *Guardar*.

💻 Equivalente:

```bash
gcloud compute instances add-tags docker-ga110 --zone=us-central1-a --tags=web-ga110
```

Desde tu portátil (💻 local):

```bash
# con navegador
#   http://<IP_EXTERNA_DOCKER>/central
#   http://<IP_EXTERNA_DOCKER>/sucursal

# o con lynx (el enunciado lo pide así)
lynx -dump http://<IP_EXTERNA_DOCKER>/central
lynx -dump http://<IP_EXTERNA_DOCKER>/sucursal
```

Resultado esperado:

```text
Esta es la central de la empresa ga110.
Esta es la sucursal de la empresa ga110.
```

> Si `lynx` no está en tu portátil: `curl -s http://IP/central` (Arch: `sudo pacman -S lynx`).

### 7.6. Cierre del bloque 4

```bash
# opcional: bajar las webs antes de apagar (los contenedores tienen restart: always)
cd /home/ubuntu/ga110/servidorWeb && sudo docker-compose down
```

---

## 8. Bloque 5 — Stack en Swarm con Tomcat y WordPress (apartado 10)

**Duración:** 45-60 min. **Coste:** 5 MVs × 2 h ≈ 0 €.

Objetivo: llevar el mismo servicio web al **clúster Swarm**, con **Tomcat** en la central,
**WordPress** en la sucursal, el **volumen compartido** de `docker-ga110`, y que todo
sobreviva a un reinicio de las MVs.

### 8.1. Qué hay que cambiar respecto al apartado 9

| Apartado | Enunciado | Cambio y por qué |
|---|---|---|
| a) | Directorio `servidorWeb2` en `nodo1` | Se crea en `docker-ga110` (`/home/ubuntu/ga110/servidorWeb2`), es decir en el **volumen compartido**, y desde ahí se inyecta en el Swarm. Ojo: el volumen es visible **dentro de los contenedores**, no en el shell de los nodos, así que el `docker stack deploy` se hace enviando el compose por `ssh` (ver 8.4) |
| b) | Copiar el `docker-compose.yml` | Se copia y se adapta (`deploy:`, `configs:`, `external` volumes) |
| c) | Modificar para los subdominios | Se sustituye `nginx-proxy` por un **router** propio: en Swarm no hay bind-mounts, y necesitamos rutas. Su configuración se inyecta con **`docker config`** |
| d) | Usar el volumen `/home/ubuntu/login` | `sshvolumen-ga110` como volumen **externo** en el stack (ya existe en los 4 nodos) |
| e) | Tomcat + WordPress | `tomcat:9-jdk17-temurin` y `wordpress:6.6-php8.2-apache` + `mariadb:11` |
| f) | Que sobreviva reinicios | `systemctl enable docker` (ya), `restart_policy: any`, proxy **fijado al manager**, y el estado del Swarm en `/var/lib/docker/swarm` |

> **Por qué no `jwilder/nginx-proxy` en el stack:** su enrutado es solo por nombre y su
> `default_server` devuelve 503 a hosts desconocidos. En Swarm, además, no se pueden
> montar ficheros con bind-mount desde un `docker-compose.yml` (`docker stack deploy` no
> resuelve rutas relativas). Un `nginx` con `docker config` resuelve las dos cosas.

### 8.2. Preparar el contenido compartido (💻 en `docker-ga110`)

Tomcat sirve su aplicación `ROOT` desde `webapps/ROOT`. El compose monta el volumen en
`/usr/local/tomcat/webapps` (el **directorio de aplicaciones**), no dentro de `ROOT`: así la
carpeta `ROOT/` del volumen —la que creamos aquí— *es* la aplicación que Tomcat publica en
`/`. Si se montara en `webapps/ROOT`, dentro del contenedor quedaría
`webapps/ROOT/ROOT/index.html` y Tomcat devolvería **404**. La página tiene que estar **en
el volumen**:

```bash
mkdir -p /home/ubuntu/ga110/ROOT

cat > /home/ubuntu/ga110/ROOT/index.html <<'EOF'
<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><title>Central</title></head>
<body><h1>Central (Tomcat)</h1>
<p>Esta es la central de la empresa ga110.</p>
<p>Servida desde el stack Swarm con el volumen compartido de docker-ga110.</p>
</body></html>
EOF

# WordPress necesita poder escribir en uploads (uid 33 dentro del contenedor)
mkdir -p /home/ubuntu/ga110/wp-content/uploads
chmod -R 777 /home/ubuntu/ga110/wp-content

ls -l /home/ubuntu/ga110
```

### 8.3. Crear el `docker config` del router (💻 desde `docker-ga110`)

`docker config` **solo existe en un manager del Swarm**: si lo ejecutas en `docker-ga110`
(que no es miembro) responde `This node is not a swarm manager`. Y el fichero
`00-paths.conf` está en el volumen de `docker-ga110`, que en `nodo1` **no** está montado en
el sistema de ficheros del host. La solución es enviarlo por `ssh` y leerlo por `stdin`
(`docker config create` admite `-`).

💻 local → primero copia el directorio del stack:

```bash
cd ~/ARSO/Practica_7
scp -o PubkeyAuthentication=no -o PreferredAuthentications=password \
  -r servidorWeb2 ubuntu@<IP_EXTERNA_DOCKER>:/home/ubuntu/ga110/
```

💻 en `docker-ga110`:

```bash
IP_NODO1=<IP_EXTERNA_NODO1>          # IP del manager

ls -l /home/ubuntu/ga110/servidorWeb2   # docker-compose.yml + 00-paths.conf

# crear el config EN EL MANAGER, alimentándolo por stdin
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  'sudo -n docker config create servweb_router_conf_v2 -' \
  < /home/ubuntu/ga110/servidorWeb2/00-paths.conf

# comprobar
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  'sudo -n docker config ls; sudo -n docker config inspect servweb_router_conf_v2 --pretty | head -20'
```

> `sudo -n` evita que `sudo` pida contraseña y se coma el `stdin`. Es un detalle pequeño
> que rompe el comando si lo olvidas.

> `docker config` es el equivalente a un *secret* pero para datos **no sensibles** y
> legibles: Swarm los monta como fichero dentro del contenedor, sin bind-mounts y sin
> copiarlos a cada nodo. Es la pieza que permite que el router tenga su configuración
> en cualquier nodo donde caiga.

### 8.4. Desplegar el stack (💻 desde `docker-ga110`, contra el manager)

> **El stack publica en el 8081, no en el 8080.** El 8080 ya lo publica
> `app-cluster-ga110` (apartado 8) en el *routing mesh*, y Swarm no permite dos servicios
> escuchando el mismo puerto publicado. El 80 tampoco: en `nodo1` lo ocupa `app-nodo1-ga110`.
> Por eso el router del stack va en **8081** y la regla de firewall abre `tcp:80,8080,8081`.

```bash
IP_NODO1=<IP_EXTERNA_NODO1>

ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  'sudo -n docker stack deploy -c - servweb' \
  < /home/ubuntu/ga110/servidorWeb2/docker-compose.yml
```

> `-c -` lee el compose de `stdin`. Es lo que permite desplegar el stack sin copiar el
> fichero a `nodo1`: el original vive en el volumen compartido de `docker-ga110`.
>
> Alternativa más pedestre (también válida): copiar `servidorWeb2/` a `nodo1` con
> `scp` y ejecutar allí `sudo docker stack deploy --compose-file docker-compose.yml servweb`.
> El resultado es idéntico; se pierde la gracia de tener un único origen de verdad.

> El enunciado escribe `--compose-file` (forma antigua). En Docker moderno también vale
> `-c`. La salida correcta es `Creating service servweb_central`, `servweb_sucursal`,
> `servweb_db`, `servweb_router`.

Comprobación (espera 1-2 min: Tomcat y WordPress arrancan lento). Puedes hacerlo desde el
propio `docker-ga110` con el mismo `ssh`:

```bash
SSH_MGR="ssh -i $HOME/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1"

$SSH_MGR 'sudo -n docker stack services servweb'
# NAME              MODE        REPLICAS  IMAGE                          PORTS
# servweb_central   replicated  1/1       tomcat:9-jdk17-temurin
# servweb_db        replicated  1/1       mariadb:11
# servweb_router    replicated  1/1       nginx:alpine                   *:8081->80/tcp
# servweb_sucursal  replicated  1/1       wordpress:6.6-php8.2-apache

$SSH_MGR 'sudo -n docker stack ps servweb'          # en qué nodo está cada tarea
$SSH_MGR 'sudo -n docker service logs servweb_router --tail 30'
```

El router usa `resolver` + variable, así que **no** entra en bucle si Tomcat aún no está
arriba: arranca igualmente y devuelve 502 hasta que el upstream responde. Si aun así ves
`Restarting`, entonces el problema es la configuración del config, no el orden de arranque:
`docker service logs servweb_router` lo dice (`nginx: [emerg] ...`).

#### 8.4.1. Los dos ajustes que hacen falta para que `/sucursal` funcione

Ninguno es cosmético; sin ellos la demo del apartado 10 se queda en un 302 roto:

| Ajuste | Síntoma si falta | Por qué |
|---|---|---|
| En el router, `proxy_set_header Host $http_host` (y **no** `central.ejemplo.com`) | WordPress genera enlaces a `http://sucursal.ejemplo.com/...`, que desde el portátil no resuelve | El navegador externo llega por `IP:8081`; hay que propagar ese `Host` completo (con puerto) para que las URLs generadas sean alcanzables |
| `WORDPRESS_CONFIG_EXTRA` con `WP_HOME`/`WP_SITEURL` = `http://<Host>/sucursal` | WordPress redirige a `/wp-admin/install.php` **sin** el prefijo `/sucursal`, y el router lo manda a `/central` | WordPress no sabe que vive en un subdirectorio: hay que decírselo |

> **Gotcha de Compose:** dentro de `WORDPRESS_CONFIG_EXTRA` hay que escribir `$$_SERVER`,
> con dos `$`. Compose trata un `$` suelto como interpolación de variable: con `$_SERVER`
> llega al contenedor como `['HTTP_HOST']` y PHP concatena `Array` → `http://Array/sucursal/...`.

### 8.5. Probar los servicios (💻 desde `docker-ga110`)

```bash
IP_LEADER_PRIV=<IP_INTERNA_NODO1>
IP_LEADER_PUB=<IP_EXTERNA_NODO1>
IP_WORKER_PUB=<IP_EXTERNA_NODO2>

# rutas por el líder, IP privada
curl -s http://$IP_LEADER_PRIV:8081/central   | head -5
curl -s http://$IP_LEADER_PRIV:8081/sucursal  | head -5

# rutas por el líder, IP pública
curl -s http://$IP_LEADER_PUB:8081/central    | head -5
curl -s http://$IP_LEADER_PUB:8081/sucursal   | head -5

# rutas por un worker (routing mesh)
curl -s http://$IP_WORKER_PUB:8081/central    | head -5
```

Lectura de resultados:

| Petición | Qué debe salir | Por qué |
|---|---|---|
| `/central` | HTML de Tomcat con "Esta es la central de la empresa ga110." | El router reescribe `/central` → `/` contra `central:8080` |
| `/sucursal` | WordPress (instalador o portada) | El router reescribe `/sucursal` → `/` contra `sucursal:80` |
| IP privada del líder | Lo mismo | Estás dentro de la VPC (la MV `docker-ga110` es de la misma red) |
| IP pública del líder | Lo mismo | El firewall `allow-web-ga110` abre el 8081 |
| IP pública de un worker | **Lo mismo** | *Routing mesh*: cualquier nodo acepta y reenvía a una tarea |

La primera vez, `/sucursal` muestra el **instalador de WordPress** ("¡Bienvenido a
WordPress!"). Es correcto: WordPress está funcionando y aún no está instalado. Si quieres
terminar la instalación en el vídeo, rellena el formulario (BD: `db`, usuario `wp`,
contraseña `wp-ga110`, nombre `wordpress`).

### 8.6. Apartado f) — que sobreviva a un reinicio de las MVs

Comprueba que el stack está "enganchado" al arranque. Los comandos `docker node` y
`docker stack` **solo funcionan en el manager**, así que este bloque se lanza **desde
`docker-ga110`** y los dos últimos van por `ssh` a `nodo1` (o los ejecutas dentro de una
sesión SSH a `nodo1`).

```bash
IP_NODO1=<IP_EXTERNA_NODO1>

# 1) Docker arranca solo en todos los nodos
for ip in $(jq -r 'to_entries[].value.externa' ~/ga110-ips.json); do
  ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$ip 'systemctl is-enabled docker'
done

# 2) el estado del swarm está en disco y persiste
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  "sudo -n docker info --format '{{.Swarm.LocalNodeState}} {{.Swarm.ControlAvailable}}'; \
   sudo -n ls /var/lib/docker/swarm | head"

# 3) reinicia un WORKER (no el manager) y observa
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@<IP_EXTERNA_NODO3> 'sudo reboot'
sleep 60
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  'sudo -n docker node ls; sudo -n docker stack services servweb'
```

Qué debe pasar: `nodo3` vuelve a `Ready` solo, sus tareas se recrean (o se reasignan) y
`servweb` sigue con todas las réplicas. El **router está en el manager** (constraint), así
que el 8081 nunca se queda sin dueño aunque un worker se reinicie.

Ficheros que hacen esto posible (`servidorWeb2/docker-compose.yml`):

| Directiva | Función |
|---|---|
| `deploy.restart_policy.condition: any` | Recrea la tarea si el contenedor o el nodo caen |
| `deploy.placement.constraints: [node.role == manager]` (router) | El proxy vive en el manager: IP estable para la demo |
| `deploy.placement.constraints: [node.role == worker]` (resto) | El manager no se llena: sigue siendo solo orquestador |
| `volumes: sshvolumen-ga110: external: true` | Swarm no crea volúmenes locales por nodo; usa el que ya existe en cada uno |

> **Gotcha importante:** si reinicias `docker-ga110` (la fuente del SSHFS), los montajes
> quedan colgados hasta que se recrean los contenedores. Solución:
> `sudo docker service update --force servweb_central` (y lo mismo con `sucursal`), o
> `docker service update --force` sobre cada servicio que monte el volumen.

### 8.7. Cierre del bloque 5

Si has terminado las demos (en el **manager**, o por `ssh` como en 8.4):

```bash
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  'sudo -n docker stack rm servweb'
# espera a que desaparezcan (unos segundos) y limpia el config
sleep 20
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$IP_NODO1 \
  'sudo -n docker config rm servweb_router_conf_v2'
```

---

## 9. Bloque 6 — Limpieza total

**Duración:** 20 min. **Coste:** 0 €. El enunciado lo exige expresamente.

### 9.1. Orden correcto (primero lo que depende de lo demás)

Todo lo de Swarm se ejecuta **en el manager (`nodo1`)**; `terraform` se ejecuta en
`docker-ga110`.

```bash
# ── 1) EN nodo1 (manager): servicios, stack y config ─────────────────
sudo docker stack rm servweb        # si no lo hiciste en 8.7
sleep 20
sudo docker service rm app-cluster-ga110   # si aún existe
sudo docker config rm servweb_router_conf_v2

# ── 2) EN docker-ga110: los 4 nodos ──────────────────────────────────
# se borran de golpe y con su disco de arranque; el state se actualiza
cd /home/ubuntu/ga110/Terraform
terraform destroy -auto-approve
```

### 9.2. Borrar `docker-ga110` y su volumen

```bash
# desde tu portátil
gcloud compute instances delete docker-ga110 --zone=us-central1-a
gcloud compute disks delete voldocker-ga110 --zone=us-central1-a
```

> **Ojo con el orden:** primero la instancia (suelta el disco) y después el disco. Si
> borras el disco con la MV encendida, GCP te lo impide.

### 9.3. Firewall y resto de recursos

```bash
gcloud compute firewall-rules delete allow-web-ga110
gcloud compute firewall-rules delete allow-ssh-internal-ga110   # si la creaste
gcloud compute addresses list --filter="status=RESERVED"        # debe estar vacío
gcloud compute instances list                                   # debe estar vacío
gcloud compute disks list                                       # debe estar vacío
gcloud compute images list --no-standard-images                 # sin imágenes propias
gcloud compute snapshots list                                   # vacío
```

### 9.4. Verificación final

| Página de la consola | Debe estar… |
|---|---|
| Compute Engine → Instancias | **vacía** |
| Compute Engine → Discos | **vacía** (salvo discos de otros proyectos) |
| Compute Engine → Imágenes / Snapshots | **vacías** |
| Red de VPC → Direcciones IP | sin IPs estáticas reservadas |
| Red de VPC → Reglas de firewall | solo las 3 de `default` menos RDP |
| Servicios de red → Balanceo de cargas | **vacío** |
| Servicios de red → Cloud NAT / Routers | **vacío** |
| Facturación → Informes | revisar **al día siguiente** (los cargos se cierran a fin de día) |

---

## 10. Guiones de vídeo

### 10.0. Requisitos y trucos de grabación

El enunciado exige, **en todos los vídeos**:

- Tu **imagen** y el **escritorio** con **fecha y hora visibles**.
- Demostración **en tiempo real** (nada de capturas ni diapositivas).
- Responder a las preguntas de cada apartado.

Trucos:

- Graba con **OBS** a 1080p mostrando el reloj del escritorio (Hyprland: waybar) y, si no
  se ve bien, abre una terminal y ejecuta `date` al principio y al final de cada vídeo.
- **Tres ventanas**: consola de GCP a la izquierda, terminal SSH a `docker-ga110` en el
  centro, navegador/dashboard de Swarm a la derecha.
- **Prepara un `ips.txt`** con todas las IPs antes de grabar:

  ```bash
  # en docker-ga110
  jq -r 'to_entries[] | "\(.key)\t\(.value.interna)\t\(.value.externa)"' ~/ga110-ips.json
  ip -4 addr show ens4 | awk '/inet /{print "docker(priv):",$2}'
  curl -s ifconfig.me; echo " <- docker(pub)"
  ```

- **Tres vídeos**, uno por cada bloque "Demostrar y explicar". Sin cortes de contenido
  (solo de esperas).
- Habla mientras haces clic. El vídeo **explica**, no solo muestra.

---

### 10.1. Vídeo 1 — MV, administración, cloud-init y volumen (apartados 1-3)

**Duración objetivo:** 6-7 min.

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` en terminal | "Buenos días. Soy [tu nombre], login `ga110`, y esta es la práctica 7 de ARSO, almacenamiento compartido con contenedores, en Google Cloud. Hoy es [fecha] y son las [hora]. Empiezo por la máquina virtual principal y su volumen persistente." |
| 0:20 | Consola → Compute Engine → Instancias | Muestra `docker-ga110` | "Esta es `docker-ga110`: una `e2-micro` en `us-central1-a`, imagen Ubuntu 24.04 LTS, disco estándar de 10 GB y red `default`. Tiene IP externa efímera para poder administrarla por SSH." |
| 0:35 | Detalle → *Herramientas de redes* | Muestra red, subred e IPs | "La IP interna es `10.128.0.x`, de la subred por defecto, y la externa es efímera: cambia si apago la máquina. Por eso todo lo que configuro dentro usa la IP interna." |
| 0:50 | Detalle → *Metadatos* | Muestra `enable-oslogin=FALSE` y `user-data` | "Aquí están las dos claves. `enable-oslogin` a `FALSE` para que Google no gestione los usuarios: quiero que el único administrador sea `ubuntu`, con contraseña. Y `user-data`: el script de configuración que se ejecuta una sola vez al crear la máquina." |
| 1:15 | Terminal local | `ssh -o PubkeyAuthentication=no ubuntu@IP` y escribe la contraseña | "Entro como `ubuntu` con contraseña, no con clave: es lo que pide el enunciado. Fíjate en que no me pide ningún fichero de clave." |
| 1:35 | Terminal SSH | `whoami`, `getent group sudo`, `getent group google-sudoers` | "`whoami` dice `ubuntu`. Y el grupo `sudo` solo contiene a `ubuntu`: no hay otros administradores, porque no he añadido claves SSH al proyecto ni he activado OS Login. `google-sudoers` está vacío." |
| 2:00 | Terminal SSH | `sudo ls /` | "Y `sudo ls /` funciona **sin contraseña**, que es exactamente la comprobación de la nota al pie del enunciado." |
| 2:15 | Terminal SSH | `sudo sshd -T \| grep -i passwordauth`, `ss -tlnp \| grep 22` | "En el servidor SSH, `PasswordAuthentication` está en `yes`. Y solo el puerto 22 está escuchando: el firewall, además, solo tiene abierta la regla de SSH. He borrado la regla por defecto de RDP, que si no dejaría el 3389 accesible a todo el mundo." |
| 2:40 | Terminal SSH | `docker --version`, `docker compose version`, `docker-compose version`, `id` | "El script ha instalado Docker y me ha metido en el grupo `docker`, así que puedo usar contenedores sin `sudo`. `docker-compose` también funciona: es un envoltorio que llama al plugin moderno `docker compose`, porque en Ubuntu 24.04 el binario clásico está obsoleto." |
| 3:05 | Terminal SSH | `less /home/ubuntu/ga110/script-ga110.sh` (unas líneas) | "Y este es el script que ha ejecutado cloud-init, copiado al volumen como `script-ga110.sh` con mi login, tal como pide el apartado 3. Actualiza la lista de paquetes, actualiza el sistema, instala Docker y Compose y añade `ubuntu` al grupo `docker`." |
| 3:30 | Consola → Discos | Muestra `voldocker-ga110` adjunto | "Ahora el volumen. Creé un disco de 10 GB, `voldocker-ga110`, en la misma zona, y lo adjunté a la máquina. GCP solo lo conecta: el formateo y el montaje son míos." |
| 3:50 | Terminal SSH | `lsblk`, `findmnt /home/ubuntu/ga110`, `df -h` | "Aquí está: `sdb`, formateado en ext4 con etiqueta `voldocker`, montado en `/home/ubuntu/ga110`. Diez gigas disponibles." |
| 4:10 | Terminal SSH | `grep ga110 /etc/fstab`, `cat /etc/fstab` | "Y el montaje es **permanente**: está en `/etc/fstab` por UUID, no por `/dev/sdb`, que puede cambiar. Con `nofail` para que un fallo del disco no impida arrancar." |
| 4:30 | Terminal SSH | `sudo reboot`, espera, vuelve a entrar | "Reinicio la máquina para demostrar que no es un montaje manual de sesión. ... Vuelvo a entrar y `findmnt` sigue mostrando el volumen montado. Es persistente." |
| 5:00 | Terminal SSH | `ls -l /home/ubuntu/ga110`, `cat html/index.html` | "Dentro del volumen tengo `script-ga110.sh`, el directorio `html` con `index.html` —que dice 'Hola desde la MV docker-ga110'— y después el proyecto de Terraform. Todo esto vive en el volumen, así que sobrevive a la máquina." |
| 5:30 | Consola | Detener la MV (si toca) | "Con esto termina el primero de los tres bloques. La máquina la dejo apagada hasta el siguiente bloque, para no gastar." |

> **Si tuviste que reparar el cloud-init (§4.3.1)**, no hace falta mentir ni repetir la
> MV. En el plano de 2:40 di, en lugar de la frase de arriba: *"El script instaló todo lo
> del sistema; el `apt upgrade` se interrumpió a mitad, `dpkg` quedó a medias, lo reparé
> con `dpkg --configure -a` y completé la instalación de Docker y Terraform. El estado
> final es el que pide el enunciado."* Queda mejor que un corte raro, y demuestra que
> sabes diagnosticar.

---

### 10.2. Vídeo 2 — Terraform, SSHFS y Swarm (apartados 4-8)

**Duración objetivo:** 10-12 min. Incluye el **primer bloque de preguntas**.

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` | "Sigo con la práctica 7 de ARSO. Hoy es [fecha], son las [hora]. En este bloque despliego el clúster con Terraform, monto el almacenamiento compartido con SSHFS y configuro Docker Swarm." |
| 0:15 | Terminal SSH a `docker-ga110` | `ls -l ~/.ssh/usuario-ubuntu-ga110.pem*` | "La clave del clúster es `usuario-ubuntu-ga110.pem`, en formato PEM y RSA de 3072 bits. La privada se queda aquí y la pública es la que Terraform mete en los metadatos de cada nodo." |
| 0:35 | Terminal SSH | `cd ~/ga110/Terraform && ls`, `cat main.tf \| head -40` | "El despliegue son cuatro ficheros: proveedor, variables, recursos y salidas. Los nodos se crean con un `count`: es el mismo recurso repetido cuatro veces. Cada nodo lleva la clave pública en el metadato `ssh-keys`, el tag `web-ga110` y un script de arranque que instala Docker." |
| 1:00 | Terminal SSH | `terraform init`, `terraform plan` | "Terraform se autentica con la cuenta de servicio de la propia máquina, a través del servidor de metadatos: no hay ficheros de credenciales. El plan dice cuatro instancias a crear." |
| 1:20 | Terminal SSH | `terraform apply -auto-approve` | "Aplico. Crea `nodo1-ga110` a `nodo4-ga110`, todas `e2-micro`, con disco estándar de 10 GB y IP externa efímera." |
| 1:45 | Consola → Instancias | Muestra los 4 nodos | "Aquí están los cuatro nodos en la consola. Uso cuatro y no tres porque el apartado 4 pide tres máquinas y el apartado 7 pide un manager y **tres** workers: con tres nodos no se puede cumplir el 7, así que despliego `nodo1` como manager y `nodo2`, `nodo3` y `nodo4` como workers. Las tres del enunciado existen; hay una más para el requisito del Swarm." |
| 2:15 | Terminal SSH | `terraform output`, SSH a nodo1 con `.pem` | "Terraform me da las IPs y entro en `nodo1` con la clave `.pem`, sin contraseña. `docker --version` confirma que el script de arranque ha instalado Docker." |
| 2:40 | Terminal nodo1 | `sudo docker plugin ls` (vacío), `sudo docker plugin install --grant-all-permissions vieux/sshfs sshkey.source=/home/ubuntu/.ssh` | "Ahora el almacenamiento. Instalo el plugin SSHFS en el nodo. Le indico el directorio donde está la clave con la que se conectará a `docker-ga110`." |
| 3:05 | Terminal nodo1 | `sudo docker plugin ls` | "El plugin está habilitado. Este es el requisito del enunciado: `docker plugin ls` debe mostrar el plugin activo." |
| 3:25 | Terminal nodo1 | `sudo docker volume inspect sshvolumen-ga110`, `docker run --rm -v sshvolumen-ga110:/datos alpine ls /datos` | "Y el volumen `sshvolumen-ga110` monta por SSH el directorio `/home/ubuntu/ga110` de la máquina principal. Lo pruebo con un contenedor desechable: veo el script, el html y el proyecto de Terraform. Son los mismos ficheros, no una copia." |
| 3:55 | Terminal nodo1 | `sudo docker run -d --name app-nodo1-ga110 -p 80:80 -v sshvolumen-ga110:/usr/share/nginx/html nginx` | "El contenedor del apartado 6: nginx publica el 80 y sirve como raíz web el volumen. No copio la página dentro del contenedor: la lee del almacenamiento compartido." |
| 4:20 | Navegador | `http://IP_NODO1` | "Y navegando al puerto 80 de `nodo1` aparece 'Hola desde la MV docker-ga110!'. El contenedor corre en `nodo1`, pero el contenido está en `docker-ga110`. Eso es almacenamiento compartido." |
| 4:40 | Terminal nodo1 | `sudo docker swarm init --advertise-addr IP_INTERNA_NODO1`, `docker swarm join-token worker` | "Para el Swarm inicializo el manager con la IP interna, no la externa: los nodos se hablan por la red `default` de Google, que ya permite todo el tráfico interno. El puerto 2377 y los de gossip no necesitan reglas nuevas." |
| 5:10 | Terminal nodo2/3/4 | `docker swarm join --token ... IP_INTERNA_NODO1:2377` (en los tres) | "Uno los tres workers con el token. Mismo comando en los tres." |
| 5:35 | Terminal nodo1 | `sudo docker node ls` | "Y aquí está el clúster: un único manager, que es el líder, y tres workers. Exactamente lo que pide el apartado 7." |
| 6:00 | Terminal nodo1 | `docker service create --name app-cluster-ga110 --replicas 5 --publish published=8080,target=80 --mount type=volume,source=sshvolumen-ga110,target=/usr/share/nginx/html nginx` | "El servicio del apartado 8: cinco réplicas de nginx con el volumen montado. Lo publico en el **8080** y no en el 80 porque el 80 de `nodo1` ya lo ocupa `app-nodo1`, y el routing mesh de Swarm necesita el puerto en **todos** los nodos. El enunciado permite reasignar a 8080." |
| 6:30 | Terminal nodo1 | `docker service ls`, `docker service ps app-cluster-ga110` | "Cinco de cinco réplicas, repartidas entre los nodos. En la columna NODE se ve en qué máquina corre cada contenedor." |
| 6:50 | Navegador | `http://IP_NODO2:8080` y `http://IP_NODO3:8080` | "Navego al puerto 8080 de `nodo2` y sale la misma página. Y desde `nodo3` también. Aunque la réplica que responde esté en otro nodo, el routing mesh la alcanza." |
| 7:15 | **Pregunta 1** | — | "Respondo a la primera pregunta: ¿en qué host se ejecutan los contenedores? `app-nodo1-ga110` corriendo **solo en nodo1**, porque es un `docker run` con puerto publicado en esa máquina. `app-cluster-ga110` está **repartido** entre los cuatro nodos: lo dice `docker service ps`." |
| 7:35 | **Pregunta 1b** | `docker node ls` y navegador a nodo3 | "¿Se puede navegar desde `nodo3`? Sí. El servicio está publicado con el routing mesh, así que cualquier nodo del Swarm acepta la conexión en el 8080 y la reenvía a una réplica viva, esté donde esté. Si el puerto estuviera publicado sin mesh, solo respondería el nodo con la tarea." |
| 8:00 | **Pregunta 2** | En `docker-ga110`: editar `html/index.html`; luego `curl` en nodo2 y nodo3 | "Y la segunda pregunta: ¿cómo compruebo que el volumen comparte datos entre contenedores de hosts distintos? Cambio el `index.html` **solo** en `docker-ga110`... y sin reiniciar nada, `nodo2` y `nodo3` ya sirven la página nueva. Es la misma carpeta remota montada por SSH en los cuatro nodos." |
| 8:25 | Terminal nodo1 | `docker service scale app-cluster-ga110=12`, `docker service ps \| head` | "Escalo el servicio a doce réplicas, como pide el enunciado. Se reparten tres por nodo, y todas sirven el mismo contenido. Con `scale` a cinco vuelvo al estado original." |
| 8:50 | Terminal nodo1 | `docker service scale app-cluster-ga110=5` | "Vuelvo a cinco. El reparto y el contenido compartido son la prueba de que el volumen es independiente del host." |
| 9:10 | Cierre | — | "Con esto termino el bloque de Terraform, almacenamiento compartido y Swarm. Paso a las páginas web con subdominios." |

---

### 10.3. Vídeo 3 — Subdominios, stack Swarm y persistencia (apartados 9-10)

**Duración objetivo:** 12-14 min. Incluye **todas las preguntas restantes**.

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` | "Último bloque de la práctica 7 de ARSO. Hoy es [fecha], son las [hora]. Vamos a montar dos webs de la empresa `ejemplo.com`, la central y la sucursal, primero con Docker Compose y después en el clúster Swarm." |
| 0:20 | Terminal SSH a `docker-ga110` | `cd ~/ga110/servidorWeb && ls -R` | "El proyecto está en el volumen compartido: un `docker-compose.yml`, un router nginx y dos Dockerfiles, uno para la central y otro para la sucursal." |
| 0:40 | Terminal | `cat docker-compose.yml` | "El compose del enunciado: `central` y `sucursal` construidas desde imagen `httpd`, con `VIRTUAL_HOST`, y un `nginx-proxy` que lee el socket de Docker. He cambiado dos cosas: el `nginx-proxy` va al 8080 y añado un `router` en el 80. Ahora explico por qué." |
| 1:10 | Terminal | `cat router.conf` | "`jwilder/nginx-proxy` enruta **solo por nombre de host**: compara el `Host:`. Desde fuera, el navegador manda la IP como host, y su servidor por defecto devuelve 503. No soporta enrutado por ruta. Así que pongo delante un nginx propio que enruta por **ruta**: `/central` y `/sucursal`, y también por nombre para los dos subdominios." |
| 1:40 | Terminal | `sudo tee -a /etc/hosts`, `getent hosts central.ejemplo.com` | "Añado los dos nombres a `/etc/hosts` apuntando a `127.0.0.1`, como pide el apartado 9. No hay DNS real para `ejemplo.com`, así que la resolución es local a la máquina." |
| 2:00 | Terminal | `sudo docker-compose build`, `sudo docker-compose up -d`, `docker-compose ps` | "Construyo las dos imágenes y arranco. Cuatro contenedores: central, sucursal, el proxy por nombre y el router por ruta." |
| 2:30 | Terminal | `curl -s http://central.ejemplo.com`, `curl -s http://sucursal.ejemplo.com` | "Desde dentro, por nombre, la central y la sucursal responden cada una con su texto: 'Esta es la central de la empresa ga110' y 'Esta es la sucursal de la empresa ga110'." |
| 2:55 | Terminal | `curl -s http://127.0.0.1/central`, `curl -s http://127.0.0.1/sucursal` | "Y por ruta, contra la IP, también: `/central` y `/sucursal`. El router reescribe la ruta y la manda al contenedor correspondiente." |
| 3:20 | Consola → instancia `docker-ga110` | Añadir tag `web-ga110` | "Para que desde fuera se pueda entrar, la máquina necesita el tag `web-ga110`, que es el destino de la regla de firewall que abre el 80 y el 8080. El 22 sigue siendo el único puerto abierto al crear la máquina; el 80 se abre aquí, de forma explícita y solo para esta instancia." |
| 3:45 | Navegador / lynx local | `lynx -dump http://<IP_EXTERNA_DOCKER>/central` y `/sucursal` | "Y desde mi portátil, con `lynx` a la IP de la máquina: `/central` muestra la central y `/sucursal` la sucursal." |
| 4:10 | **Pregunta** | — | "Respondo: ¿qué modificaciones he hecho para navegar desde el exterior a `IP/central` y `IP/sucursal`? Tres. Primero, `/etc/hosts` para resolver los nombres dentro de la máquina, porque `ejemplo.com` no tiene DNS. Segundo, un proxy inverso que enruta por ruta, porque el `nginx-proxy` del enunciado solo enruta por nombre. Y tercero, abrir el 80 en el firewall mediante tag, solo a esta instancia. La justificación es que el enunciado pide rutas por IP, y por IP no hay nombre de host que comparar." |
| 4:45 | Terminal nodo1 | `cd ~/ga110/servidorWeb2`, `cat docker-compose.yml` | "Ahora lo mismo, pero en el clúster. El compose cambia: `deploy` con réplicas y restricciones, el volumen compartido como volumen externo, y Tomcat y WordPress en lugar de Apache." |
| 5:15 | Terminal | `cat 00-paths.conf` | "La configuración del router es equivalente, pero como en Swarm no se pueden montar ficheros por bind-mount desde el compose, la inyecto con `docker config`." |
| 5:35 | Terminal | `ssh … 'sudo -n docker config create servweb_router_conf_v2 -' < 00-paths.conf`, `docker config ls` | "Creo el config en el manager, pasándole el fichero por la entrada estándar. Lo hago así porque el fichero está en el volumen de `docker-ga110`, y `docker config` solo existe en un manager. A partir de aquí, cualquier nodo puede montarlo como fichero de solo lectura sin tenerlo en disco." |
| 5:55 | Terminal | `ssh … 'sudo -n docker stack deploy -c - servweb' < docker-compose.yml` | "Despliego el stack `servweb` enviando el compose al manager por `stdin`." |
| 6:20 | Terminal | `docker stack services servweb`, `docker stack ps servweb` | "Cuatro servicios: central con Tomcat, sucursal con WordPress, la base de datos MariaDB y el router en el manager, publicado en el 8081 (el 8080 ya lo ocupa `app-cluster-ga110`). El router va fijado al manager para que su IP sea estable." |
| 6:50 | Terminal docker-ga110 | `curl -s http://IP_PRIV_LEADER:8081/central`, `curl -s http://IP_PRIV_LEADER:8081/sucursal` | "Desde la máquina principal, por la **IP privada** del líder: `/central` devuelve la página de Tomcat y `/sucursal` el instalador de WordPress." |
| 7:20 | Terminal | `curl -s http://IP_PUB_LEADER:8081/central`, `curl -s http://IP_PUB_LEADER:8081/sucursal` | "Por la **IP pública** del líder, exactamente lo mismo. La diferencia no es el contenido: es que la privada solo es alcanzable desde dentro de la VPC y la pública desde cualquier sitio, porque el firewall abre el 8081." |
| 7:50 | **Pregunta** | — | "Y respondo: por IP privada y por IP pública del líder veo los mismos servicios, porque las dos apuntan al mismo nodo y el router está allí. Si el puerto no estuviera abierto en el firewall, la pública no respondería; la privada sí, porque el tráfico interno está permitido." |
| 8:15 | Terminal | `curl -s http://IP_PUB_WORKER:8081/central` | "¿Y con la IP de un worker? También responde, y con el mismo contenido. Es el routing mesh: el puerto está publicado en todos los nodos del Swarm y cualquiera reenvía la petición a la tarea correcta. Si el servicio no usara mesh, el worker no tendría el puerto y la conexión se rechazaría." |
| 8:45 | **Pregunta** | — | "Sobre los puertos: como el 80 de `nodo1` ya lo ocupa `app-nodo1-ga110`, el stack publica en el **8080**, que es uno de los que el enunciado permite. Si hubiera usado otro puerto, el comportamiento sería idéntico: el router atiende igual y el firewall tendría que abrir ese puerto en lugar del 8080." |
| 9:10 | **Pregunta** | Muestra `docker stack services` | "¿Qué modificaciones he hecho para que funcionen los servicios? Cuatro: usar el volumen compartido como volumen externo, que ya existe en los cuatro nodos; inyectar la configuración del router con `docker config` en lugar de un bind-mount, que Swarm no admite en stacks; fijar el router al manager y el resto a los workers; y añadir una base de datos MariaDB para WordPress con su propio volumen local, porque MySQL sobre un sistema de ficheros por red es frágil." |
| 9:45 | Terminal | `ssh nodo3 'sudo reboot'`, `sleep 60`, `ssh nodo1 'docker node ls; docker stack services servweb'` | "Y el apartado f: reinicio un worker. Docker arranca solo, el nodo vuelve al Swarm y las tareas se recrean. El router está en el manager, así que el 8081 no se cae. El estado del Swarm vive en disco, en `/var/lib/docker/swarm`, así que los servicios sobreviven al reinicio sin volver a desplegar el stack." |
| 10:20 | Cierre | — | "Y con esto termino la práctica 7. Ahora borro todo: el stack, los servicios, los nodos con Terraform, el volumen y la máquina principal, para no dejar nada facturando." |

---

## 11. Anexo A — Gotchas

| Síntoma | Causa | Solución |
|---|---|---|
| La MV no tiene usuario `ubuntu` | En GCP el usuario sale de los metadatos `ssh-keys`, no existe por defecto | El cloud-init lo crea; comprueba `getent passwd ubuntu` y `cloud-init status` |
| Pido contraseña y me la rechaza | `PasswordAuthentication no` (lo pone `50-cloud-init.conf`) | El override debe llamarse `00-password-auth.conf` (sshd usa **la primera** aparición). `sudo sshd -T \| grep passwordauth` |
| `Permission denied (publickey,password)` | OS Login activo | `enable-oslogin=FALSE` en la instancia (el metadato de instancia pisa al de proyecto) |
| `ubuntu` no está en `sudo` / no puede hacer sudo | Otro usuario o cloud-init incompleto | `getent group sudo`, `sudo tail -100 /var/log/cloud-init-output.log` |
| Cloud-init no ejecuta nada | Falta `#cloud-config` en la primera línea del `user-data` | Revisa `/var/lib/cloud/instance/user-data.txt` |
| `docker: command not found` tras entrar | El `apt upgrade` aún no ha terminado | `cloud-init status --wait`; espera 8-12 min en una e2-micro |
| `E: dpkg was interrupted, you must manually run 'dpkg --configure -a'` (y detrás fallan `docker.io`, el grupo `docker` y `terraform`) | El `apt upgrade` se interrumpió (reinicio/detención a mitad, o choque con `unattended-upgrades`) | `sudo dpkg --configure -a` + `sudo apt-get -y --fix-broken install`, luego instalar lo que falte (§4.3.1). **No** recrear la MV |
| `cloud-init status` dice `done` pero faltan paquetes | cloud-init no marca como error los comandos internos que fallan | Mira `/var/log/cloud-init-output.log`: el estado `done` solo dice que terminó de ejecutar, no que todo saliera bien |
| `ls: cannot access '/dev/disk/by-id/google-voldocker-ga110'` pero `lsblk` muestra `sdb` de 10G | udev no regeneró el alias (típico al adjuntar el disco con la MV ya arrancada) | `sudo udevadm trigger --subsystem-match=block` + `sudo systemctl restart google-guest-agent`; si sigue sin salir, regla udev propia (§4.5.1.1, `scripts/arreglar-alias-voldocker.sh`) o usar `/dev/sdb` tras `sudo file -s /dev/sdb` → `data` |
| `docker-compose: command not found` | Ubuntu 24.04 no trae el binario clásico | El wrapper `/usr/local/bin/docker-compose` lo resuelve; si no, `sudo apt install docker-compose-v2` |
| `permission denied` al montar el disco | El punto de montaje es de root | `sudo chown ubuntu:ubuntu /home/ubuntu/ga110` **después** de montar |
| Los ficheros desaparecen tras montar | Se crearon antes del montaje y quedaron tapados | Monta primero; los viejos siguen en el disco de arranque (bórralos) |
| La MV no arranca tras reiniciar | `fstab` sin `nofail` y disco desadjunto | Edita `fstab` añadiendo `nofail` |
| `terraform: command not found` | El cloud-init no llegó a instalarlo | `sudo apt install terraform` o repite el bloque `runcmd` |
| Terraform: `google: could not find default credentials` | La MV no tiene scope `cloud-platform` | Recrea con `--scopes=cloud-platform` |
| Terraform: `Required 'compute.instances.create' permission` | La cuenta de servicio no tiene rol | IAM → cuenta `…-compute@developer.gserviceaccount.com` → `Compute Admin` |
| Terraform crea nodos duplicados | Se perdió el `terraform.tfstate` | El state está en `/home/ubuntu/ga110/Terraform`; no lo borres |
| `This node is not a swarm manager` al hacer `docker service …` | El clúster Swarm todavía no existe (no has hecho §6.5) o no estás en `nodo1` | Normal si aún no has llegado a §6.5; si ya lo hiciste, ejecútalo **en `nodo1`**, el manager |
| `jq: error … Cannot iterate over null` o `Cannot index boolean with string "externa"` sobre `ga110-ips.json` | El fichero se generó con `terraform output -json` (sin nombre) y envuelve cada output en `{sensitive,type,value}` | Regenera con `terraform output -json nodos > ~/ga110-ips.json` y usa `jq -r 'to_entries[].value.externa'`; o con el fichero actual, `jq -r '.nodos.value \| to_entries[].value.externa'` |
| El bucle `for` solo procesa el primer nodo | `ssh` lee de `stdin` y se come el resto de la tubería en `… \| while read ip` | Usa `for ip in $(…)` y `ssh -n` |
| `ssh -i …pem`: `UNPROTECTED PRIVATE KEY FILE` | Permisos | `chmod 600 ~/.ssh/usuario-ubuntu-ga110.pem` |
| `ssh -i …pem`: `Permission denied (publickey)` | Metadato `ssh-keys` mal formado | Debe ser `ubuntu:ssh-rsa AAAA…` (usuario, dos puntos, clave, **todo en una línea**) |
| `docker plugin install` cuelga | Sin salida a Internet o Docker sin permisos | `sudo docker plugin install --grant-all-permissions vieux/sshfs` |
| `docker volume create -d vieux/sshfs` cuelga | Pide host key o contraseña | Pre-siembra `known_hosts` **como root** (paso 5 de 6.2) y usa clave, no contraseña |
| El volumen SSHFS existe pero está vacío | `sshcmd` mal (ruta o usuario) o la clave no está en `authorized_keys` | Prueba `ssh -i ~/.ssh/id_rsa ubuntu@IP_DOCKER ls /home/ubuntu/ga110` desde el nodo |
| El volumen deja de funcionar al reiniciar `docker-ga110` | El montaje FUSE quedó colgado | `docker service update --force` de los servicios que lo usan, o recrea el volumen |
| Algunas réplicas muestran "Welcome to nginx!" | El volumen SSHFS solo existe en `nodo1` | Crea plugin + volumen **en todos los nodos** (6.2) |
| `docker service create` con `-p 80:80` falla | El 80 de `nodo1` lo ocupa `app-nodo1` y el mesh lo pide en todos | Publica en **8080** |
| `Bind for 0.0.0.0:8080 failed: port is already allocated` al desplegar `servweb` | El 8080 ya lo publica `app-cluster-ga110`; Swarm no permite dos servicios en el mismo puerto del *routing mesh* | Publica el router del stack en **8081** y abre `tcp:8081` en `allow-web-ga110` |
| `/central` devuelve **404** de Tomcat (`The requested resource [/] is not available`) | El volumen se montó en `webapps/ROOT`, así que dentro queda `webapps/ROOT/ROOT/index.html` | Monta el volumen en `/usr/local/tomcat/webapps` (la carpeta `ROOT/` del volumen es la aplicación) |
| `/sucursal` redirige a `http://Array/sucursal/...` | En `WORDPRESS_CONFIG_EXTRA` escribiste `$_SERVER` y Compose lo interpretó como variable vacía | Escríbelo `$$_SERVER` (doble `$`) en el `docker-compose.yml` |
| `/sucursal` redirige a `http://sucursal.ejemplo.com/...` y no carga desde el portátil | El router manda `Host: sucursal.ejemplo.com` | `proxy_set_header Host $http_host` en los `location /central` y `/sucursal` |
| `/sucursal` acaba mostrando la central | WordPress redirige a `/wp-admin/install.php` sin el prefijo `/sucursal` | `WP_HOME` y `WP_SITEURL` = `http://<Host>/sucursal` vía `WORDPRESS_CONFIG_EXTRA` |
| `no suitable node` en el stack | Constraints sin workers disponibles | `docker node ls`; `docker node update --availability active <nodo>` |
| `servweb_router` en bucle `Restarting` | Config del router inválida (no el orden de arranque: lleva `resolver` + variable) | `docker service logs servweb_router`; revisa que el `docker config` tiene el `00-paths.conf` bueno |
| `/central` da 404 | `proxy_pass` sin reescribir la ruta | Revisa `rewrite`/`proxy_pass http://central:80/` (con barra final) |
| `/central` da 503 | Estás pegando al `nginx-proxy` (8080) con `Host: <IP>` | Usa el `router` del 80, o manda `Host: central.ejemplo.com` |
| Desde fuera no responde el 80 | Falta el tag `web-ga110` o la regla | `gcloud compute instances add-tags … --tags=web-ga110`; revisa `allow-web-ga110` |
| El SSHFS de los nodos falla tras restringir el firewall | `default-allow-ssh` limitada a tu IP pública | Añade `allow-ssh-internal-ga110` desde `10.128.0.0/9` |
| WordPress: `Error establishing a database connection` | MariaDB aún arrancando o nombre de servicio mal | Espera 1 min; `docker service logs servweb_db` |
| WordPress no deja subir archivos | `uploads` sin permisos para uid 33 | `chmod -R 777 /home/ubuntu/ga110/wp-content` |
| La e2-micro se queda sin memoria | Tomcat + WordPress + MariaDB en 1 GB | Swap de 2 GB (ya en cloud-init); o reduce a Tomcat **o** WordPress durante la demo |
| `terraform destroy` falla por `deletion_protection` | Nodos protegidos | Ya está a `false` en `main.tf` |
| Se cobra algo tras borrar | Los cargos se cierran a fin de día | Revisa Facturación al día siguiente |

---

## 12. Anexo B — Respuestas a las preguntas del enunciado

### 12.1. Bloque de preguntas 1 (apartados 5-8)

| Pregunta | Respuesta |
|---|---|
| ¿Se navega desde `docker-ga110` y desde `nodo1`? | Sí: `docker-ga110` sirve las webs del apartado 9 en su propio 80; `nodo1` sirve `app-nodo1-ga110` (nginx) en el 80 desde el volumen compartido |
| ¿En qué host corren `app-nodo1-ga110` y `app-cluster-ga110`? | `app-nodo1`: **solo en `nodo1`** (`docker run` con puerto publicado ahí). `app-cluster`: **repartido** entre los cuatro nodos (lo muestra `docker service ps`); el tráfico entra por el routing mesh |
| ¿Se puede navegar desde `nodo3`? | Sí: el routing mesh publica el 8080 en todos los nodos y reenvía a una réplica viva, aunque no haya ninguna en `nodo3` |
| ¿Cómo se comprueba que el volumen comparte datos entre contenedores de hosts distintos? | Se modifica `html/index.html` en `docker-ga110` y se hace `curl` a `nodo2`/`nodo3` sin redesplegar: el cambio aparece. También con `docker exec` sobre réplicas de nodos distintos y `ls`/`cat` del volumen |
| ¿Qué pasa al escalar? | `docker service scale` crea réplicas nuevas en otros nodos; todas montan el mismo volumen SSHFS, así que todas sirven el mismo contenido |

### 12.2. Bloque de preguntas 2 (apartados 9-10)

| Pregunta | Respuesta |
|---|---|
| ¿Qué modificaciones para navegar a `IP/central` y `IP/sucursal`? | 1) `/etc/hosts` con los dos nombres → `127.0.0.1` (no hay DNS); 2) proxy inverso propio que enruta por **ruta** (el `nginx-proxy` del enunciado solo enruta por `Host`); 3) el 80 abierto en el firewall por tag. Justificación: desde fuera el `Host` es la IP, así que el enrutado por nombre no puede funcionar |
| ¿Qué modificaciones para que funcione el stack? | Volumen compartido como `external`; configuración del router por `docker config` (no bind-mounts en stacks); router fijado al manager y servicios a los workers; MariaDB con volumen local; `--publish 8081` por el conflicto del 8080 y del 80 |
| Líder por IP privada vs pública, `/central` y `/sucursal` | El **mismo** contenido en ambas: mismo nodo, mismo router. La privada solo funciona desde dentro de la VPC; la pública exige la regla de firewall abierta |
| ¿Y con la IP de un worker? | También responde y con el mismo contenido: *routing mesh* publica el puerto en todos los nodos y reenvía a la tarea que corresponda |
| ¿Y si uso otros puertos? | El mismo servicio en ese puerto; solo cambia la regla de firewall. Se usa 8081 porque el 8080 ya lo publica `app-cluster-ga110` y el 80 de `nodo1` lo ocupa `app-nodo1-ga110` |
| ¿Se mantienen los servicios tras reiniciar las MVs? | Sí: `docker` habilitado en el arranque, estado del Swarm en `/var/lib/docker/swarm`, `restart_policy: any`, y el proxy fijado al manager. Los servicios se recrean solos; **no** hay que volver a hacer `stack deploy` |

---

## 13. Anexo C — Checklist de recursos

### Bloque 0
- [ ] `gcloud auth login` hecho y proyecto activo
- [ ] Presupuesto de 1 € (y 5 €) con alertas
- [ ] Proyecto compartido con `jsanjuan@ual.es` como Propietario
- [ ] Inventario revisado y restos de P6 borrados
- [ ] Cuota de CPU suficiente para 5 MVs en `us-central1`
- [ ] `default-allow-rdp` **borrada** y `default-allow-ssh` con origen correcto

### Bloque 1 (apartados 1-3)
- [ ] `docker-ga110` e2-micro, Ubuntu 24.04, 10 GB `pd-standard`, red `default`, IP efímera
- [ ] Metadatos: `enable-oslogin=FALSE` y `user-data`
- [ ] Login **por contraseña** como `ubuntu`
- [ ] `getent group sudo` → solo `ubuntu`
- [ ] `sudo ls /` sin contraseña
- [ ] `sshd -T` → `passwordauthentication yes`
- [ ] Solo el 22 escuchando y abierto
- [ ] Docker + `docker-compose` (wrapper) instalados; `ubuntu` en el grupo `docker`
- [ ] `cloud-init status --long` → `status: done` (y `docker --version` funciona: si no, §4.3.1)
- [ ] `voldocker-ga110` de 10 GB adjunto
- [ ] Disco identificado (`/dev/disk/by-id/google-voldocker-ga110`; si udev no lo creó, §4.5.1.1 o `/dev/sdb` verificado con `file -s` → `data`)
- [ ] ext4 + montaje en `/home/ubuntu/ga110` + `fstab` por UUID con `nofail`
- [ ] Montaje verificado tras `reboot` (`scripts/verificar-volumen.sh` → `Fallos: 0`)
- [ ] `script-ga110.sh` y `html/index.html` dentro del volumen

### Bloque 2 (apartado 4)
- [ ] `usuario-ubuntu-ga110.pem` generada (`-m PEM`) y `chmod 600`
- [ ] `providers.tf`, `variables.tf`, `main.tf`, `outputs.tf` en `/home/ubuntu/ga110/Terraform`
- [ ] `terraform init/validate/plan/apply` sin errores
- [ ] `nodo1`…`nodo4-ga110` creadas, `e2-micro`, misma zona, tags `ssh-ga110` y `web-ga110`
- [ ] SSH con la `.pem` a los 4 nodos
- [ ] Docker instalado en los 4 nodos

### Bloque 3 (apartados 5-8)
- [ ] Plugin `vieux/sshfs` habilitado en los **4** nodos
- [ ] `sshvolumen-ga110` creado en los **4** nodos (`sshcmd` con IP interna)
- [ ] `docker run --rm -v sshvolumen-ga110:/d alpine ls /d` lista el contenido
- [ ] Regla `allow-web-ga110` (tcp 80,8080,8081, tag `web-ga110`)
- [ ] `app-nodo1-ga110` en el 80 y navegable
- [ ] Swarm: 1 manager (`nodo1`, Leader) + 3 workers
- [ ] `app-cluster-ga110` con 5/5 réplicas en el 8080
- [ ] Navegable por `nodo2`, `nodo3` y `nodo4`
- [ ] Cambio en `index.html` visible desde otros nodos sin redesplegar
- [ ] Escalado a 12 y vuelta a 5

### Bloque 4 (apartado 9)
- [ ] `servidorWeb/` con compose, `router.conf` y los dos Dockerfiles
- [ ] `/etc/hosts` con `central.ejemplo.com` y `sucursal.ejemplo.com`
- [ ] `docker-compose build` y `up -d` OK
- [ ] `curl http://central.ejemplo.com` y `…sucursal…` correctos
- [ ] `curl http://127.0.0.1/central` y `/sucursal` correctos
- [ ] Tag `web-ga110` en `docker-ga110`
- [ ] `lynx http://<IP_EXTERNA_DOCKER>/central` y `/sucursal` desde el portátil

### Bloque 5 (apartado 10)
- [ ] `servidorWeb2/` en el volumen compartido
- [ ] `ROOT/index.html` (Tomcat) y `wp-content/uploads` (WordPress) creados
- [ ] `docker config servweb_router_conf_v2` creado en el manager (por `stdin`)
- [ ] `docker stack deploy -c - servweb` desde `docker-ga110` por `ssh` al manager
- [ ] 4 servicios con réplicas 1/1
- [ ] `/central` (Tomcat) y `/sucursal` (WordPress) por IP privada del líder
- [ ] Idem por IP pública del líder
- [ ] Idem por IP pública de un worker
- [ ] Reinicio de un worker: nodo vuelve `Ready` y servicios intactos

### Bloque 6 (limpieza)
- [ ] Stack y servicios borrados
- [ ] `servweb_router_conf_v2` borrado
- [ ] `terraform destroy` ejecutado (4 nodos y sus discos)
- [ ] `docker-ga110` borrada y `voldocker-ga110` borrado
- [ ] `allow-web-ga110` (y `allow-ssh-internal-ga110`) borradas
- [ ] Sin IPs estáticas reservadas, imágenes ni snapshots
- [ ] Facturación revisada al día siguiente

