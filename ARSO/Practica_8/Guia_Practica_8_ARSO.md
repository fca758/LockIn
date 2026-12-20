---
title: Guía Práctica 8 ARSO — Contenedores serverless y microservicios en GCP
tags:
  - arso
  - gcp
  - practica
  - guia
  - kubernetes
  - cloud-run
tipo: procedimiento
created: 2026-11-20
updated: 2026-11-21
---

# Práctica 8 — De contenedores serverless a microservicios en Kubernetes

Guía de ejecución **desde la consola web de Google Cloud**, con los pasos de terminal
indicados aparte con 💻. Está escrita para el proyecto real del usuario
`stunning-hull-435611-a1` (`login = ga110`) y sigue el mismo patrón que la guía de la
práctica 6: **un bloque = una sesión de grabación**, y al terminar cada bloque se apaga
o se borra lo que ya no se necesita.

> **Convenio de nombres.** El enunciado exige sustituir `login` por tu login de la UAL.
> Aquí `login = ga110`, así que: `helloapp-ga110`, `nginx-ga110`, `ejemplo-ga110`,
> `ga110-cluster`, etc. El usuario de todas las MVs es `ubuntu` (imágenes de Google).

## Índice

- [0. Cómo usar esta guía](#0-cómo-usar-esta-guía)
- [1. Datos del entorno](#1-datos-del-entorno)
- [2. Coste: qué cuesta y cómo minimizarlo](#2-coste-qué-cuesta-y-cómo-minimizarlo)
- [3. Bloque 0 — Preparación](#3-bloque-0--preparación)
- [4. Bloque 1 — Registro y contenedores serverless (apartados 1-7)](#4-bloque-1--registro-y-contenedores-serverless-apartados-1-7)
- [5. Bloque 2 — Clúster GKE (apartados 8-13)](#5-bloque-2--clúster-gke-apartados-8-13)
- [6. Bloque 3 — Microservicios (apartados 14-18)](#6-bloque-3--microservicios-apartados-14-18)
  - [6.0. Estrategia de dos fases (lee esto antes)](#60-estrategia-de-dos-fases-lee-esto-antes)
  - [6.6. Fase A — Demo secuencial (una app a la vez)](#66-fase-a--demo-secuencial-una-app-a-la-vez)
  - [6.7. Fase B — Script del profesor (todas las apps a la vez)](#67-fase-b--script-del-profesor-todas-las-apps-a-la-vez)
- [7. Bloque 4 — Limpieza y verificación](#7-bloque-4--limpieza-y-verificación)
- [8. Guiones de vídeo](#8-guiones-de-vídeo)
- [9. Anexo A — Gotchas](#9-anexo-a--gotchas)
- [10. Anexo B — Respuestas cortas a las preguntas](#10-anexo-b--respuestas-cortas-a-las-preguntas)
- [11. Anexo C — Checklist de recursos](#11-anexo-c--checklist-de-recursos)

---

## 0. Cómo usar esta guía

1. **Lee entero el bloque antes de tocar la consola.** El orden importa sobre todo en el
   bloque 2 (GKE): primero clúster, luego `kubectl`, luego Services, luego autoscaler.
2. **Graba el vídeo mientras haces el bloque**, no después: el enunciado exige demostración
   en tiempo real con tu imagen, el escritorio y fecha/hora visibles. Los guiones están en
   el [apartado 8](#8-guiones-de-vídeo) y en `Guion_Demo_Practica_8.md`.
3. **Las IP de LoadBalancer cambian**: anótalas en un `ips.txt` antes de grabar.
4. **Cero recursos ociosos**: GKE y los LoadBalancer se cobran por hora, no por uso. Se
   crean, se demuestran y se borran en la misma sesión. Cloud Run no factura sin
   peticiones, pero aun así se borra al final para dejar coste cero.
5. Todo lo que va en 💻 se hace en **Cloud Shell** (botón arriba a la derecha de la
   consola) salvo que se indique "terminal local".
6. Para la **sesión de hoy (vídeos 1 y 2, apartados 1-13 + borrado)**, sigue
   `Paso_a_paso_Bloque_2_con_guion.md`: lleva la frase que tienes que decir (🎙️) justo
   debajo de cada paso, con las preguntas agrupadas al final del apartado 7 y después de
   los apartados 11 y 13, tal como las pide el enunciado.

---

## 1. Datos del entorno

| Dato                                           | Valor                                                                  |
| ---------------------------------------------- | ---------------------------------------------------------------------- |
| Cuenta                                         | `ga110@inlumine.ual.es`                                                |
| Proyecto                                       | `stunning-hull-435611-a1`                                              |
| `login`                                        | `ga110`                                                                |
| Región del registro (exigida por el enunciado) | `europe-west1` (Bélgica)                                               |
| Región/zona del clúster (elección libre)       | `us-central1` / `us-central1-a`                                        |
| Profesor (compartir proyecto)                  | `jsanjuan@ual.es` — rol **Propietario**                                |
| Clave local                                    | `~/.ssh/ga110-ssh-key` (la de la P6/P7, sirve para la MV de Mosquitto) |

### 1.1. Nombres de recursos

| Recurso | Nombre |
|---|---|
| Repositorio Artifact Registry (imagen ejemplo) | `helloapp-ga110` |
| Repositorio Artifact Registry (Nginx) | `nginx-ga110` |
| Imagen ejemplo en el repo | `ejemplo-ga110:ga110` |
| Imagen Nginx en el repo | `nginx-ga110:ga110` |
| Servicios Cloud Run | `hello-ga110`, `nginx-ga110`, `mosquitto-ga110` (si aplica) |
| Clúster GKE | `ga110-cluster` |
| Namespace de votación | `vote` |
| Namespace Sock Shop | `sock-shop` |
| Namespace Online Boutique | `online-boutique` |
| MV auxiliar MQTT (si hace falta) | `mosquitto-ga110` |
| Regla de firewall MQTT | `allow-mqtt-ga110` |

### 1.2. Mapa mental de la práctica

```
                    ┌─── Cloud Run (serverless): hello, nginx, [mosquitto]
   Artifact Registry │        ↑ imágenes europe-west1
   helloapp-ga110 ───┤        └── 0 peticiones = 0 €
   nginx-ga110 ──────┘
                              ┌── ga110-cluster (1 control plane gestionado)
   GKE Standard ──────────────┼── 3 nodos e2-medium (2 vCPU / 4 GB c/u)
                              │    ├── Fase A: una app a la vez → borro el namespace
                              │    ├── Fase B: 3 apps juntas + 4 LoadBalancer
                              │    ├── Deployment hello-server (sin Service → no web)
                              │    ├── Deployment nginx + Service LoadBalancer :80
                              │    ├── namespace vote (5 pods + 4 services)
                              │    ├── namespace sock-shop (microservicios + RabbitMQ)
                              │    └── namespace online-boutique (11 servicios gRPC)
                              └── Cluster Autoscaler 0 ↔ 5 nodos
```

**Idea clave:** Cloud Run es *serverless de contenedores* (Google gestiona todo el
sistema operativo y solo pagas cuando hay peticiones); GKE es *orquestación* (tú gestionas
nodos, pods y servicios, y pagas por los nodos aunque estén vacíos). Esa diferencia es el
corazón de las preguntas de coste del enunciado.

---

## 2. Coste: qué cuesta y cómo minimizarlo

### 2.1. Precios de referencia (aproximados, verifica en la calculadora de GCP)

| Recurso | Precio | Nota |
|---|---|---|
| Cloud Run, sin peticiones | **0 €** | Free tier: 2 M peticiones/mes, 180.000 CPU-s y 360.000 GiB-s gratis |
| Artifact Registry | ~0,10 $/GB-mes | Unas pocas imágenes ≈ céntimos; se borra al final |
| GKE Standard, management fee | **0,10 $/h (≈ 73 $/mes)** | Se factura, pero el crédito free tier (≈ 74,40 $/mes) cubre la cuota de **un** clúster zonal; por eso el primero sale a 0 € |
| Nodo `e2-medium` | **≈ 0,0334 $/h por nodo** | 2 vCPU / 4 GB. Tres nodos ≈ 0,10 $/h. El management fee del clúster (0,10 $/h) lo cubre el crédito free tier de un clúster zonal, así que el coste marginal real son los nodos |
| Disco `pd-standard` 10 GB | 0,04 $/GB-mes | Usa estándar, nunca `pd-balanced` |
| Service `type: LoadBalancer` | **0,025 $/h por regla ≈ 18 $/mes** | Lo más caro: uno por nginx, otro por votación, otro por Boutique… |
| IP externa efímera | 0 € mientras esté asignada | Se libera al borrar el Service/MV |
| Reglas de firewall / VPC | 0 € | Crearlas es gratis |

### 2.1.1. Por qué `e2-medium` (y por qué NO `e2-micro`)

Corrección importante: **`e2-micro` tiene 1 GB de RAM, no 0,6 GB**. El 0,6 GB es del
`f1-micro` (generación anterior). Con GKE 1.29+ los DaemonSets del sistema (`kube-proxy`,
`fluentbit-gke`, `gke-metrics-agent`, `netd`…) se comen casi toda la memoria *allocable* de
un nodo de 1 GB: aparecen `MemoryPressure` y pods en `Pending`. Las guías antiguas que
recomiendan `e2-micro` para GKE ya no son válidas.

| Tipo | vCPU | RAM | Precio aprox./h | Veredicto |
|---|---|---|---|---|
| `f1-micro` | 1 compartida | 0,6 GB | ~0,007 $ | Descartado: peor que e2-micro y más antiguo |
| `e2-micro` | 1 compartida | 1 GB | ~0,0084 $ | Descartado: sistema operativo + DaemonSets lo saturan |
| `e2-small` | 1 compartida | 2 GB | ~0,0167 $ | Vale para la demo secuencial, pero justo para la Fase B con 3 apps |
| **`e2-medium`** | **2** | **4 GB** | **~0,0334 $** | **Elegido:** 12 GB entre 3 nodos, margen holgado para todo |
| `e2-custom-2-4096` | 2 | 4 GB | ~0,0334 $ | Sin ventaja: el mínimo de e2-custom ya es 2 vCPU / 4 GB |

La diferencia entre `e2-small` y `e2-medium` es **menos de 1 € en 48 h**. Para un script
nocturno del profesor con IPs externas y cero sorpresas, la tranquilidad gana. El error
frecuente es sumar `0,10 $/h` de management fee + `0,10 $/h` de nodos y creer que `e2-medium`
cuesta 0,20 $/h **por nodo**: el management fee lo paga una vez por clúster y lo cubre el
free tier.

### 2.2. Reglas de oro (aplícalas en cada bloque)

1. **Un solo bloque vivo a la vez.** Termina el serverless antes de crear el clúster.
2. Cloud Run se puede dejar desplegado (0 peticiones = 0 €), pero **bórralo en la
   limpieza final** para no arrastrar imágenes ni repositorios.
3. El clúster se crea **zonal** en `us-central1-a` con **`e2-medium`** y `pd-standard` de
   10 GB. Todas las zonas de una misma región tienen el **mismo precio**; "la zona más
   barata" es cualquier zona de `us-central1`, `us-east1` o `us-west1`. La elección del tipo
   de máquina se justifica en el [apartado 5.1](#51-apartado-8-9--crear-el-clúster-ga110-cluster).
4. **Autoscaler de nodos 0-5**: se activa en el apartado 13 y se aprovecha en la Fase B.
   Durante la Fase A (demo secuencial) conviene dejar los 3 nodos fijos para que el pool no
   se vacíe a mitad de grabación.
5. Cada `kubectl expose ... --type=LoadBalancer` abre una regla de reenvío que factura.
   En la **Fase A** úsalo solo para la demo y bórralo enseguida (NodePort + firewall para
   votación y Sock Shop). En la **Fase B** el profesor necesita IPs externas, así que se dejan
   **cuatro** LoadBalancer (ver [6.7](#67-fase-b--script-del-profesor-todas-las-apps-a-la-vez)).
6. La MV auxiliar de Mosquitto (si se usa) se **apaga** al terminar el bloque 1 y se
   **borra** en la limpieza final. Nada de dejar MVs encendidas "por si acaso".
7. Crea una alerta de presupuesto de 1 € y otra de 5 € (no cortan el gasto, pero avisan).

### 2.3. Presupuesto estimado

| Bloque / fase | Consumo | Coste aproximado |
|---|---|---|
| 1 (Artifact Registry + Cloud Run) | imágenes < 1 GB, peticiones de prueba | **< 0,05 €** |
| 2 (GKE 3 nodos `e2-medium` + 1 LB, ~2 h) | 3 nodos ≈ 0,10 $/h + 1 LB + management fee (cubierto) | **≈ 0,25 €** |
| 3, Fase A (demo secuencial, ~2 h) | una app a la vez, NodePort + LB temporal | **≈ 0,10 €** |
| 3, Fase B (script del profesor, ~48 h) | 3 nodos + 4 LoadBalancer | **≈ 10 €** |
| **Total grabación (todo lo anterior salvo Fase B)** | | **< 1 €** |
| **Total si se cuenta la Fase B** | | **≈ 10-11 €** (dentro del bono de 50 $) |

---

## 3. Bloque 0 — Preparación

**Duración:** 15-20 min. **Coste:** 0 €.

### 3.1. Refrescar la autenticación (💻 terminal local)

El entorno tiene el token caducado (`Reauthentication failed`). Antes de cualquier comando:

```bash
gcloud auth login
gcloud config set account ga110@inlumine.ual.es
gcloud config set project stunning-hull-435611-a1
gcloud config set compute/zone us-central1-a
gcloud auth list                 # debe aparecer ga110@inlumine.ual.es como ACTIVE
```

> `gcloud auth login` abre el navegador; es interactivo, por eso no se puede hacer desde
> la sesión no interactiva. **Cloud Shell ya viene autenticada**, así que dentro de la
> consola web puedes saltarte este paso.

### 3.2. Presupuesto, IAM y cuotas (consola web)

1. **Facturación → Presupuestos y alertas → Crear presupuesto**: nombre `presupuesto-arso`,
   ámbito el proyecto, importe **1 €**, avisos al 50/90/100 %. Repite con 5 €.
2. **IAM y administración → IAM → Conceder acceso**: principal `jsanjuan@ual.es`, rol
   **Propietario**. (Si ya está de la P6/P7, no lo toques.)
3. **IAM y administración → Cuotas y límites del sistema**: filtra `CPUs (all regions)`.
   Necesitas al menos **12 CPU**: 3 nodos × 2 vCPU = 6, más margen para Cloud Run, la MV
   MQTT y el crecimiento del autoscaler hasta 5 nodos (10 vCPU).
4. **Inventario**: revisa *Compute Engine → Instancias/Discos*, *Red de VPC → Direcciones
   IP*, *Kubernetes Engine → Clústeres* y *Artifact Registry*. No debe quedar nada vivo de
   la P7 (se dio de baja el 2026-11-20). **No borres** la red `default`, las reglas
   `default-*` ni el rol del profesor.

### 3.3. Habilitar las APIs (consola web)

**APIs y servicios → Biblioteca** y habilita estas cinco (busca cada nombre y pulsa
*Habilitar*):

| API | Para qué |
|---|---|
| **Artifact Registry API** (`artifactregistry.googleapis.com`) | Apartados 1-6: repositorios de imágenes |
| **Cloud Run API** (`run.googleapis.com`) | Apartados 5-7: despliegue serverless |
| **Cloud Build API** (`cloudbuild.googleapis.com`) | Lo usa Cloud Run al construir/desplegar |
| **Google Kubernetes Engine API** (`container.googleapis.com`) | Apartados 8-18: clúster |
| **Binary Authorization API** (`binaryauthorization.googleapis.com`) | La pide explícitamente el enunciado (nota 14) |
| **Google Container Registry API** (`containerregistry.googleapis.com`) | La pide el enunciado (nota 14). Con las rutas `*.pkg.dev` ya no hace falta, pero habilítala para cumplir literalmente el apartado |
| **Binary Authorization** | Ojo: **no está deprecada**; solo se retiró su *continuous validation* legacy en 2025. La API sigue vigente |

Comprobación 💻 (en Cloud Shell):

```bash
gcloud services list --enabled \
  --filter='config.name:(artifactregistry.googleapis.com OR run.googleapis.com OR container.googleapis.com OR binaryauthorization.googleapis.com OR containerregistry.googleapis.com)' \
  --format='value(config.name)'
```

---

## 4. Bloque 1 — Registro y contenedores serverless (apartados 1-7)

**Duración:** 60-75 min. **Coste:** < 0,05 €. **Todo desde Cloud Shell salvo la consola de
Artifact Registry y Cloud Run.**

### 4.1. Apartado 1 — Crear el repositorio `helloapp-ga110`

**Consola → Artifact Registry → Repositorios → Crear repositorio.**

| Campo | Valor |
|---|---|
| Nombre | `helloapp-ga110` |
| Formato | **Docker** |
| Ubicación (región) | **`europe-west1` (Bélgica)** — la pide el enunciado |
| Cifrado | **Clave gestionada por Google** (opción por defecto) |
| Etiquetas | déjalas vacías |

> **¿Por qué europe-west1 y no us-central1?** Porque la nota 5 del enunciado fija una
> región europea para el registro. El registro no da derecho a free tier de cómputo, así
> que elegir Bélgica no encarece nada: solo guardas imágenes. Aun así, despliega Cloud Run
> en la **misma región** para no pagar egreso entre regiones.

Repite el paso creando también el repositorio **`nginx-ga110`** (lo pide el apartado 6).

💻 Equivalente (si prefieres terminal):

```bash
gcloud artifacts repositories create helloapp-ga110 \
  --repository-format=docker --location=europe-west1 \
  --description="Repo ARSO imagen ejemplo ga110"

gcloud artifacts repositories create nginx-ga110 \
  --repository-format=docker --location=europe-west1 \
  --description="Repo ARSO nginx personalizada ga110"
```

### 4.2. Apartado 2 — Verificar en Cloud Shell

Abre el botón **Cloud Shell** (arriba a la derecha, icono `>_`). Es un contenedor Debian con
`gcloud`, `docker` y `git` ya instalados y autenticados con tu cuenta. Ejecuta:

```bash
gcloud artifacts repositories list --location=europe-west1 \
  --format='table(name,format,location)'
gcloud auth list
gcloud config list project
```

Salida esperada: los dos repositorios en `europe-west1`, tu cuenta como `ACTIVE` y
`project = stunning-hull-435611-a1`.

> Si te sale `Reauthentication failed` en la terminal local pero no en Cloud Shell, es
> normal: Cloud Shell usa una credencial gestionada por el navegador.

### 4.3. Apartado 3 — Descargar la imagen de ejemplo (💻)

```bash
docker pull us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0
docker images
```

`docker images` debe mostrar `us-docker.pkg.dev/google-samples/containers/gke/hello-app`
con tag `1.0` y un `IMAGE ID`. Es la imagen oficial de Google que responde
`Hello, world! Version: 1.0.0` en el puerto 8080.

> **Nota de versión:** el enunciado sugiere `docker pull hello-app` (nombre corto), que ya
> no se resuelve en Docker Hub. La ruta larga `us-docker.pkg.dev/google-samples/...` es la
> oficial hoy. El alias `gcr.io/google-samples/hello-app` sigue funcionando como redirección,
> pero la ruta nueva es la que hay que usar también en GKE (apartado 10).

### 4.4. Apartado 4 — Etiquetar, autenticar y subir la imagen (💻)

```bash
export PROJECT=$(gcloud config get-value project)

# 1) Etiquetar con el formato de Artifact Registry
docker tag us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0 \
  europe-west1-docker.pkg.dev/$PROJECT/helloapp-ga110/ejemplo-ga110:ga110

# 2) Configurar docker para que sepa autenticarse en ese registro
gcloud auth configure-docker europe-west1-docker.pkg.dev --quiet

# 3) Subir
docker push europe-west1-docker.pkg.dev/$PROJECT/helloapp-ga110/ejemplo-ga110:ga110
```

**Qué hace cada cosa y por qué:**

| Comando | Para qué |
|---|---|
| `docker tag ORIGEN DESTINO` | No copia nada: crea un **alias** local con la ruta completa del registro. Sin esto, `docker push` no sabría dónde subirlo. |
| `gcloud auth configure-docker europe-west1-docker.pkg.dev` | Escribe en `~/.docker/config.json` el *credential helper* de Google para ese host. Sin esto: `unauthorized: authentication required`. |
| `docker push ...:ga110` | Sube la capa de imagen al repositorio. El `:ga110` es el tag exigido por la norma de nombres. |

> **Gotcha real 1 — `docker push` da `connection refused` en 443.** Desde Cloud Shell el
> *data plane* `europe-west1-docker.pkg.dev` puede rechazar la conexión
> (`dial tcp 64.233.184.82:443: connect: connection refused`) aunque `docker pull` de
> `us-docker.pkg.dev` funcione. No es IAM ni la imagen: es el endpoint regional. **No
> reintentarlo**; publica con Cloud Build, que corre dentro de la red de Google:
>
> ```bash
> gcloud projects add-iam-policy-binding stunning-hull-435611-a1 \
>   --member="user:ga110@inlumine.ual.es" \
>   --role="roles/serviceusage.serviceUsageConsumer"
>
> mkdir -p ~/p8-build && cd ~/p8-build
> cat > cloudbuild.yaml <<'EOF'
> steps:
>   - name: gcr.io/cloud-builders/docker
>     args: ['pull', 'us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0']
>   - name: gcr.io/cloud-builders/docker
>     args: ['tag', 'us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0',
>            'europe-west1-docker.pkg.dev/$PROJECT_ID/helloapp-ga110/ejemplo-ga110:ga110']
> images:
>   - europe-west1-docker.pkg.dev/$PROJECT_ID/helloapp-ga110/ejemplo-ga110:ga110
> EOF
> gcloud builds submit --config=cloudbuild.yaml .
> gcloud artifacts docker images list europe-west1-docker.pkg.dev/$PROJECT/helloapp-ga110
> ```
>
> **Gotcha real 2 — `PERMISSION_DENIED` al usar Cloud Build.** Si es la primera vez,
> `gcloud builds submit` habilita la API y luego pide `roles/serviceusage.serviceUsageConsumer`.
> El comando `add-iam-policy-binding` de arriba lo concede; es **aditivo**, no quita el rol
> de `jsanjuan@ual.es` y no choca con ser Owner (Owner ya incluye ese permiso; lo más probable
> es que `ga110` tenga Editor). Si no puedes concederlo tú, hazlo en **IAM → Conceder acceso**
> → `ga110@inlumine.ual.es` → rol **Service Usage Consumer** → Guardar → espera 2-5 min.
>
> La prueba definitiva no es `docker images` (local), sino **Artifact Registry →
> `helloapp-ga110` → `ejemplo-ga110:ga110` con tamaño > 0 MB**. `docker images` en tu Arch
> es solo el `docker tag` cosmético del enunciado.

### 4.5. Apartado 5 — Verificar y desplegar en Cloud Run

**Verificar en la consola:** Artifact Registry → Repositorios → `helloapp-ga110` →
debe aparecer `ejemplo-ga110` con el tag `ga110` y su tamaño (~2 MB).

**Desplegar (💻):**

```bash
gcloud run deploy hello-ga110 \
  --image=europe-west1-docker.pkg.dev/$PROJECT/helloapp-ga110/ejemplo-ga110:ga110 \
  --platform=managed \
  --region=europe-west1 \
  --port=8080 \
  --allow-unauthenticated \
  --no-cpu-throttling
```

| Opción | Por qué |
|---|---|
| `--platform=managed` | Cloud Run totalmente gestionado (no Cloud Run for Anthos). |
| `--region=europe-west1` | Misma región que el registro: evita egreso entre regiones. |
| `--port=8080` | `hello-app` escucha en 8080; además Cloud Run inyecta la variable `PORT=8080`. |
| `--allow-unauthenticated` | Necesario para abrir la URL desde el navegador sin token. |
| `--no-cpu-throttling` | Mantiene la CPU disponible fuera de peticiones; para la demo responde más rápido. **Ojo:** con esta opción la CPU se factura mientras el contenedor esté arriba; si quieres coste estrictamente cero, quítala (la CPU se limita a las peticiones). Para la práctica, con 1-2 min de demo, el coste es insignificante. |

La salida imprime la URL, p. ej. `https://hello-ga110-xxxxxxxx-ez.a.run.app`. Ábrela:
debe poner **Hello, world! Version: 1.0.0**.

> **Consola alternativa:** Cloud Run → Crear servicio → *Seleccionar imagen existente* →
> elegir `ejemplo-ga110:ga110` → nombre `hello-ga110` → región `europe-west1` →
> *Permitir invocaciones no autenticadas* → Crear. Es equivalente y queda mejor en el vídeo.

### 4.6. Apartado 6 — Nginx personalizada (💻)

En Cloud Shell, dentro de un directorio de trabajo:

```bash
mkdir -p ~/p8-nginx && cd ~/p8-nginx

cat > Dockerfile <<'EOF'
FROM nginx:latest
RUN echo '<h1>Welcome to nginx by ga110!</h1>' > /usr/share/nginx/html/index.html
EOF

docker build -t europe-west1-docker.pkg.dev/$PROJECT/nginx-ga110/nginx-ga110:ga110 .
gcloud auth configure-docker europe-west1-docker.pkg.dev --quiet   # ya estaba, no estorba
docker push europe-west1-docker.pkg.dev/$PROJECT/nginx-ga110/nginx-ga110:ga110
```

> **Gotcha: aquí también falla el push directo** con `connection refused` en 443, por el
> mismo motivo que en 4.4. Como ya tienes el Dockerfile en `~/p8-nginx`, deja que Cloud
> Build reconstruya y publique la imagen por ti:
>
> ```bash
> cd ~/p8-nginx
> gcloud builds submit \
>   --tag europe-west1-docker.pkg.dev/$PROJECT/nginx-ga110/nginx-ga110:ga110 \
>   .
> gcloud artifacts docker images list europe-west1-docker.pkg.dev/$PROJECT/nginx-ga110
> ```
>
> `gcloud builds submit .` **reconstruye** desde el Dockerfile (no usa la imagen local); es
> correcto y entra en los 120 min/mes gratis de Cloud Build. Verifica en la consola que
> `nginx-ga110:ga110` aparece con tamaño > 0 MB.

> ¿Por qué `RUN echo ... > index.html` y no `COPY`? Porque es una sola línea y no necesitas
> crear un fichero adicional. Si prefieres `COPY index.html /usr/share/nginx/html/`, crea
> el fichero antes; es exactamente igual de válido.
>
> Si Docker Hub te limita (pull anónimo ~100 cada 6 h por IP), tira de
> `FROM mirror.gcr.io/library/nginx:latest` en vez de `FROM nginx:latest`: es el mismo
> espejo oficial de Google y no consume la cuota de Docker Hub.

Despliega:

```bash
gcloud run deploy nginx-ga110 \
  --image=europe-west1-docker.pkg.dev/$PROJECT/nginx-ga110/nginx-ga110:ga110 \
  --platform=managed --region=europe-west1 \
  --port=80 \
  --allow-unauthenticated
```

> **Gotcha del puerto:** la imagen oficial de Nginx escucha en **80 fijo** y no lee la
> variable `PORT`. Por eso aquí hay que pasar `--port=80`; si dejas el 8080 por defecto,
> Cloud Run enviará el tráfico a un puerto donde nobody está escuchando y dará **502**.

Verifica en la URL que aparece `Welcome to nginx by ga110!`.

### 4.7. Apartado 7 — Broker MQTT Eclipse Mosquitto

**Qué pide el enunciado:** desplegar el broker contenerizado, suscribirse a `test/topic` y
publicar `Hola desde ga110!`.

**El problema que hay que explicar en el vídeo:** Mosquitto habla **MQTT sobre TCP en el
puerto 1883**, no HTTP. Cloud Run (en su modalidad estándar) expone un endpoint **HTTP**
y no acepta una conexión TCP larga de un cliente `mosquitto_sub`. Por tanto, **no basta con
hacer `gcloud run deploy` con la imagen de Mosquitto**: el contenedor arrancaría, pero no
podrías conectarte con el cliente MQTT.

**Solución elegida (barata y fiable): una MV `e2-micro` efímera con Docker**, encendida
solo durante la demostración. Alternativas y por qué se descartan:

| Opción | Por qué no / cuándo sí |
|---|---|
| Cloud Run con MQTT-over-WebSockets (puerto 9001) | Los clientes `mosquitto_sub`/`mosquitto_pub` **no hablan WebSockets**; necesitarías un cliente web. No sirve para el comando del enunciado. |
| GKE + Service `LoadBalancer` | Vale, pero cuesta 0,025 $/h y obliga a tener el clúster encendido antes de tiempo. |
| **MV e2-micro con Docker + firewall tcp:1883** | **Elegida:** 0,0084 $/h mientras está encendida, se apaga al terminar y se borra al final. Permite los comandos literales del enunciado. |

#### 4.7.1. Crear la MV (consola web)

**Compute Engine → Instancias de VM → Crear instancia:**

| Campo | Valor |
|---|---|
| Nombre | `mosquitto-ga110` |
| Región / zona | `us-central1` / `us-central1-a` |
| Tipo | **e2-micro** |
| Disco de arranque | Ubuntu 24.04 LTS, **estándar 10 GB** |
| Firewall | **No** marques HTTP/HTTPS |
| Red | `default`, IP externa **efímera** |
| Etiquetas de red | `mqtt-ga110` |

Anota la **IP externa** (la llamaremos `<IP_MQTT>` en los comandos; sustituye el marcador
por la IP real, no escribas el literal).

#### 4.7.2. Regla de firewall (consola web)

**Red de VPC → Reglas de firewall → Crear regla:**

| Campo | Valor |
|---|---|
| Nombre | `allow-mqtt-ga110` |
| Red | `default` |
| Dirección | Entrada |
| Destinos | **Etiquetas de destino especificadas** → `mqtt-ga110` |
| Rangos IPv4 de origen | `0.0.0.0/0` (laboratorio; mejor tu IP `/32` si la tienes fija) |
| Protocolos y puertos | **TCP 1883** |

#### 4.7.3. Configurar y arrancar el broker (💻 por SSH a la MV)

```bash
# 1) Instalar Docker y los clientes MQTT en la MV
sudo apt update && sudo apt install -y docker.io mosquitto-clients

# 2) Escribir la configuración mínima del broker
mkdir -p ~/mosquitto
cat > ~/mosquitto/mosquitto.conf <<'EOF'
listener 1883
allow_anonymous true
per_listener_settings false
EOF

# 3) Arrancar el contenedor con el puerto publicado y la config montada
sudo docker run -d --name mosquitto-ga110 --restart unless-stopped \
  -p 1883:1883 \
  -v $HOME/mosquitto/mosquitto.conf:/mosquitto/config/mosquitto.conf:ro \
  eclipse-mosquitto:2

sudo docker ps                 # debe estar Up, puerto 0.0.0.0:1883->1883/tcp
sudo docker logs mosquitto-ga110
```

**Por qué esas tres líneas en `mosquitto.conf`:** `listener 1883` abre el puerto TCP en
todas las interfaces (por defecto Mosquitto 2.x solo escucha en `127.0.0.1`, que desde
fuera no se ve); `allow_anonymous true` permite publicar/suscribirse sin usuario (en
Mosquitto 2.x el acceso anónimo viene desactivado y daría `Connection refused: not authorised`);
y `per_listener_settings false` hace que `allow_anonymous` se aplique a **todos** los
listeners (con `true`, cada listener necesita su propia configuración y el default puede
seguir cerrado). Estas líneas son **la configuración concreta que pide la pregunta del vídeo**.

#### 4.7.4. Probar (💻 terminal local)

Instala los clientes en tu máquina si no los tienes: `sudo pacman -S mosquitto` (Arch).

**Terminal A (suscripción, déjala abierta):**

```bash
mosquitto_sub -h <IP_MQTT> -p 1883 -t test/topic -v -d
```

**Terminal B (publicación):**

```bash
mosquitto_pub -h <IP_MQTT> -p 1883 -t test/topic -m 'Hola desde ga110!'
```

Sustituye `<IP_MQTT>` por la IP externa **real** de la MV (no dejes el literal `IP_MQTT`:
daría `Unable to connect (Lookup error)`). En la terminal A debe aparecer:

```text
Client null received PUBLISH (..., 'test/topic', ... (17 bytes))
test/topic Hola desde ga110!
```

> **Gotchas de comandos (todos reales):**
> - `-m` es de **`mosquitto_pub`**, no de `mosquitto_sub`. `mosquitto_sub -m ...` dará
>   *Unknown option '-m'*.
> - En zsh, el `!` dentro de comillas dobles dispara la expansión de historial y te deja con
>   `dquote>` colgado. Usa **comillas simples** en el mensaje (o `setopt NO_BANG_HIST`).
> - `mosquitto_sub` se queda **callado a la espera** hasta que alguien publica: no es un
>   fallo, y Ctrl+C no significa que el broker esté mal. El `-d` te muestra el `CONNACK`
>   para confirmar que sí conectó.
> - El `PINGREQ / PINGRESP` que sale después es el *keepalive* normal de MQTT.

Si no aparece nada: comprueba (1) el firewall `allow-mqtt-ga110` y su tag en la MV,
(2) `sudo docker logs mosquitto-ga110`, (3) que el `listener` no esté limitado a localhost.
El aviso `per_listener_settings is now deprecated` es inofensivo (se retira en Mosquitto 3.0);
como el valor por defecto ya es `false`, puedes quitar esa línea del `mosquitto.conf`.

#### 4.7.5. Cierre del bloque 1

- **Detén** `mosquitto-ga110` (*Instancias → Detener*): deja de facturar CPU. (Si lo
  apagas, la IP efímera cambiará al volver a encenderlo; para la demo conviene dejarlo
  encendido hasta grabar y apagarlo justo después.)
- Cloud Run no se apaga: **no factura sin peticiones**. Déjalo hasta la limpieza final.
- Ya tienes material para el **vídeo 1**.

---

## 5. Bloque 2 — Clúster GKE (apartados 8-13)

**Duración:** 90 min. **Coste:** ≈ 0,25 € (3 nodos + 1 LoadBalancer ~2 h).

### 5.1. Apartado 8-9 — Crear el clúster `ga110-cluster`

**Consola → Kubernetes Engine → Clústeres → Crear clúster** (modalidad **Standard**,
no Autopilot: Autopilot no deja configurar el grupo de nodos como pide el apartado 13).

**Antes de crear, verifica las APIs del bloque 2** (en Cloud Shell):

```bash
gcloud services enable container.googleapis.com binaryauthorization.googleapis.com \
  containerregistry.googleapis.com
gcloud services list --enabled \
  --filter='config.name:(container.googleapis.com OR binaryauthorization.googleapis.com OR containerregistry.googleapis.com)' \
  --format='value(config.name)'
```

| Campo | Valor |
|---|---|
| Nombre | `ga110-cluster` |
| Modalidad | **Standard (GKE Standard)** |
| Ubicación | **Zonal**, zona `us-central1-a` |
| Versión | La que proponga por defecto (anótala para el apartado 10) |
| Nº de nodos | **3** |
| Tipo de máquina | **e2-medium** (2 vCPU, 4 GB) |
| Disco de arranque | **10 GB, Disco persistente estándar** |
| Escalado automático de nodos | **Desactivado ahora** (se activa en el apartado 13) |
| Red | `default` |

> **¿Por qué us-central1-a y no europe-west1?** El enunciado pide "la zona geográfica más
> barata" para el clúster, y eso es la **zona**, no el tipo de máquina. En GCP **todas las
> zonas de una región tienen el mismo precio**; `us-central1`, `us-east1` y `us-west1` son
> regiones free tier. `us-central1-a` es la que ya usa el proyecto y evita egress entre
> regiones. Europe-west1 se reserva para el registro, que es lo que exige la nota 5.
>
> **¿Por qué `e2-medium` y no `e2-micro`/`e2-small`?** `e2-micro` tiene 1 GB (el 0,6 GB es de
> `f1-micro`) y los DaemonSets del sistema de GKE lo saturan; `e2-small` (2 GB) aguanta la
> demo secuencial pero va justo cuando en la Fase B conviven votación + Sock Shop +
> Boutique. Con `e2-medium` tienes **4 GB por nodo, 12 GB entre 3**, y no verás pods
> `Pending` delante de la cámara. Son ~0,033 $/h por nodo, y el management fee lo cubre el
> free tier: la diferencia de coste frente a `e2-small` es < 1 € en 48 h. Ver tabla completa
> en [2.1.1](#211-por-qué-e2-medium-y-por-qué-no-e2-micro).

💻 Equivalente por terminal (en Cloud Shell):

```bash
gcloud container clusters create ga110-cluster \
  --zone=us-central1-a \
  --num-nodes=3 \
  --machine-type=e2-medium \
  --disk-size=10 \
  --disk-type=pd-standard \
  --no-enable-autoscaling
```

Tarda 3-5 min. Mientras arranca, en **Compute Engine → Instancias de VM** verás aparecer
tres VMs `gke-ga110-cluster-default-pool-xxxxx-xxxx`. Eso responde a la nota 17 del
enunciado ("revisar nodos en Compute Engine").

### 5.2. Apartado 10 — Credenciales, versión y nodos (💻)

```bash
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl version                 # cliente y servidor: anota la del servidor (p. ej. v1.31.x)
kubectl get nodes -o wide       # 3 nodos, estado Ready
kubectl describe node <NOMBRE_NODO> | head -30
```

> La nota 27 del PDF dice get-credentials con `--region europe-west1` y nombre
> `login-cluster-GKE`. Es un texto genérico de la plantilla del enunciado; con **nuestro**
> clúster (`ga110-cluster`, zonal en `us-central1-a`) el comando correcto es el de arriba.
> Lo comentas en el vídeo y no hay problema.

**Desplegar hello-server:**

```bash
kubectl create deployment hello-server \
  --image=us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0
kubectl get pods -w
kubectl get deployment hello-server
```

### 5.3. Apartado 11 — Nginx con LoadBalancer (💻)

```bash
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer --name=nginx
kubectl get services nginx -w        # espera a que EXTERNAL-IP deje de ser <pending>
```

Copia la `EXTERNAL-IP` y ábrela en el navegador: debe aparecer la página **Welcome to
nginx!** (la imagen oficial, todavía sin personalizar; la personalizada está en Cloud Run).

> **Matiz importante sobre el firewall.** Para un Service `type: LoadBalancer`, el
> controlador de GKE crea **automáticamente** su regla (`k8s-fw-...`) y abre el puerto hacia
> los nodos; normalmente no tienes que crear nada. Si no conecta, comprueba en **Red de VPC
> → Reglas de firewall** que esa regla automática exista. Ojo: el tag de los nodos GKE **no**
> es `http-server`, sino algo como `gke-ga110-cluster-xxxxxxxx-node`. Sácalo con:
>
> ```bash
> gcloud compute instances describe <NOMBRE_NODO> --zone=us-central1-a \
>   --format='value(tags.items)'
> ```
>
> Ese tag real es el que necesitarás más adelante para `allow-nodeport-ga110`: los
> **NodePort no abren firewall automáticamente**, los LoadBalancer sí.

**Borrar el Service en cuanto termines la demo del apartado 11-12** (el Deployment se
queda, por si lo necesitas en el apartado 13):

```bash
kubectl delete service nginx
```

### 5.4. Apartado 12 — Escalar los pods a 10 (💻)

```bash
kubectl scale deployment nginx --replicas=10
kubectl get pods -l app=nginx -o wide
kubectl get nodes
```

Fíjate en la columna **NODE**: los 10 pods se reparten entre los 3 nodos. Eso es el
programador de Kubernetes haciendo su trabajo.

### 5.5. Apartado 13 — Autoescalado de nodos de 0 a 5 (consola web)

**Kubernetes Engine → Clústeres → `ga110-cluster` → pestaña Nodos → grupo
`default-pool` → Editar → Escalado automático:**

| Campo | Valor |
|---|---|
| Habilitar escalado automático | ✅ |
| Número mínimo de nodos | **0** |
| Número máximo de nodos | **5** |

Guardar. 💻 Equivalente:

```bash
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5
```

> **Ojo con el comando del enunciado:** tal como está escrito en la nota 23 le falta
> `--node-pool=default-pool`. Sin ese flag, `gcloud` no sabe qué grupo escalar y falla.

Comprueba:

```bash
gcloud container clusters describe ga110-cluster --zone=us-central1-a \
  --format='value(nodePoolConfig.autoscaling)'
kubectl get nodes        # siguen 3 mientras haya carga
```

> **Gotchas del mínimo 0:** (1) activar el autoscaler puede **reiniciar el control plane**
> y dejar la API indisponible unos minutos — espera antes de dar nada por roto; (2) con
> `min-nodes=0` el pool puede quedarse sin capacidad para los *system pods* (kube-proxy,
> DNS…). En GKE 1.37+ existe el *scale-to-zero* explícito, que conserva una huella mínima:
>
> ```bash
> gcloud container clusters update ga110-cluster --location=us-central1-a \
>   --enable-cluster-scale-to-zero --cluster-scale-to-zero-delay=1h
> ```
>
> Es exactamente el comportamiento que pide el enunciado ("ampliar desde 0 hasta 5") y
> el que ahorra dinero. Para la demo, deja los 10 pods de Nginx corriendo para que no se
> vacíen a mitad de grabación.

### 5.6. Cierre del bloque 2

- Borra el Service `nginx` (Forwarding rule 0,025 $/h) si ya verificaste su IP.
- Si vas directo al bloque 3, deja el clúster encendido: lo reutilizas.
- Si vas a grabar el vídeo 2 más tarde, **borra el clúster** y créalo de nuevo en la
  sesión de grabación; 3 nodos apagados siguen teniendo discos que facturan.

---

## 6. Bloque 3 — Microservicios (apartados 14-18)

**Duración:** 90-120 min de grabación + preparación de la Fase B. **Coste de grabación:**
≈ 0,10 €. **Coste de la Fase B (profesor, 48 h): ≈ 10 €.** Reutiliza `ga110-cluster`.

### 6.0. Estrategia de dos fases (lee esto antes)

Hay **dos momentos con objetivos distintos** y conviene no mezclarlos:

| | **Fase A — demo secuencial** | **Fase B — script del profesor** |
|---|---|---|
| Cuándo | Mientras grabas los vídeos 3 y 4 | Desde la medianoche anterior al miércoles hasta el día siguiente (jueves) |
| Apps desplegadas | **Una cada vez**: votación → borras → Sock Shop → borras → Boutique | **Las tres a la vez**, sin borrar nada |
| Votación | 25 réplicas solo para demostrar el escalado | **5 réplicas** (nunca 25: no tiene sentido pagarlas toda la noche) |
| Exposición | NodePort + firewall; un LB temporal solo para la foto | **4 LoadBalancer** con IP externa (lo exige el script) |
| Autoscaler | Se ha configurado en el apartado 13, se deja con 3 nodos | 0-5 activo; con `e2-medium` se quedará en 3, pero la config está |
| Al terminar | Borras el namespace y pasas a la siguiente | **No borres nada hasta que el profesor haya ejecutado el script**; luego limpieza total |

¿Por qué esta estrategia? Porque grabar con una sola app a la vez es limpio, rápido y
cero `Pending`, y porque no tiene sentido pagar 4 balanceadores y 25 réplicas durante las
semanas de preparación. La Fase B se monta **justo antes** de que el profesor la necesite.

### 6.1. Apartado 14 — Descargar la aplicación de votación (💻)

Desde Cloud Shell:

```bash
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
git clone https://github.com/abhishek-kumar-code/kubernetes-example-voting-app
cd kubernetes-example-voting-app
ls -l        # verás 5 ficheros *-pod.yml y 4 *-service.yml
```

> El repo trae **Pods sueltos, no Deployments**. Eso importa para el apartado 16: un Pod
> desnudo no se autorrecrea ni se puede escalar con `kubectl scale`; tendremos que crear un
> Deployment. Se explica en el vídeo.

### 6.2. Apartado 15 — Desplegar en el namespace `vote`

**¿Por qué un namespace?** El enunciado lo pide (nota 26): separa los recursos de esta
app de los de Nginx/Boutique, permite aplicar cuotas/permisos por equipo y evita colisiones
de nombres (`db`, `redis`, etc. son nombres genéricos).

```bash
kubectl create namespace vote

# Pods
kubectl apply -f postgres-pod.yml -n vote
kubectl apply -f redis-pod.yml -n vote
kubectl apply -f worker-app-pod.yml -n vote
kubectl apply -f voting-app-pod.yml -n vote
kubectl apply -f result-app-pod.yml -n vote

# Services
kubectl apply -f postgres-service.yml -n vote   # nombre: db
kubectl apply -f redis-service.yml -n vote      # nombre: redis
kubectl apply -f result-app-service.yml -n vote # nombre: result-service (LoadBalancer)
kubectl apply -f voting-app-service.yml -n vote # nombre: voting-service (LoadBalancer)

kubectl get all -n vote -o wide
```

**Arquitectura que se está desplegando:**

| Componente | Imagen | Papel |
|---|---|---|
| `voting-app-pod` | `dockersamples/examplevotingapp_vote` | Frontend web: elige A/B o perro/gato |
| `redis-pod` | `redis` | Cola de votos pendientes |
| `worker-app-pod` | `dockersamples/examplevotingapp_worker` | Consume de Redis y escribe en Postgres |
| `postgres-pod` | `postgres:9.4` | Base de datos de resultados |
| `result-app-pod` | `dockersamples/examplevotingapp_result` | Muestra los resultados en tiempo real |

Services: `voting-service` (entrada a la web), `result-service` (resultados), `redis` y
`db` (comunicación interna entre pods).

> **Ahorro en Fase A:** los dos Services del repo son `type: LoadBalancer` → **dos**
> forwarding rules (≈ 0,05 $/h). Cámbialos a `NodePort` mientras demuestras y expón solo uno
> con LoadBalancer si quieres la URL pública. **En Fase B se dejan los dos como
> LoadBalancer**, porque el script del profesor necesita IP externa para `voting-service` y
> `result-service`:
>
> ```bash
> kubectl patch service voting-service -n vote -p '{"spec":{"type":"NodePort"}}'
> kubectl patch service result-service -n vote -p '{"spec":{"type":"NodePort"}}'
> kubectl get services -n vote     # anota los NODE PORT (30xxx)
> ```
>
> Para acceder desde fuera necesitas una regla de firewall `allow-nodeport-ga110`
> (tcp:30000-32767, red `default`, destino el **tag real de los nodos**, que sacas con
> `gcloud compute instances describe <NOMBRE_NODO> --zone=us-central1-a --format='value(tags.items)'`;
> **no** es `http-server`). Es gratis. Si ya tienes el LoadBalancer de Nginx, también puedes
> usar `kubectl port-forward service/voting-service 8080:80 -n vote` desde Cloud Shell para
> la demo sin abrir nada.

### 6.3. Apartado 16 — Arreglar `postgres-pod` y escalar a 25

**Ver el error:**

```bash
kubectl get pods -n vote
kubectl logs postgres-pod -n vote -p     # -p = contenedor anterior (crash)
```

Salida típica:

```text
Error: Database is uninitialized and password option is not specified
You need to specify one of POSTGRES_PASSWORD, POSTGRES_HOST_AUTH_METHOD and POSTGRES_USER
```

**Causa:** la imagen `postgres:9.4` del repo no recibe ninguna variable de entorno, y las
imágenes oficiales de PostgreSQL se niegan a arrancar sin autenticación definida. Además
`9.4` es una versión fuera de soporte.

**Modificación en `postgres-pod.yml` (añade el bloque `env` y sube de versión):**

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: postgres-pod
  labels:
    name: postgres-pod
    app: demo-voting-app
spec:
  containers:
  - name: postgres
    image: postgres:15
    ports:
    - containerPort: 5432
    env:
    - name: POSTGRES_PASSWORD
      value: "postgres"
    - name: POSTGRES_USER
      value: "postgres"
    - name: POSTGRES_DB
      value: "postgres"
```

> **¿Por qué `POSTGRES_PASSWORD: postgres` y no `POSTGRES_HOST_AUTH_METHOD: trust`?**
> `trust` también evitaría el error, pero abre la base sin contraseña. El worker de
> `dockersamples/examplevotingapp_worker` se conecta con usuario/password `postgres`, así
> que definir la contraseña es la opción que **coincide con la aplicación** y es más
> segura. `9.4` → `13` evita problemas de imagen antigua en nodos nuevos.

**Aplicar (los Pods no permiten cambiar `env` "en caliente" de forma fiable, así que se
recrea):**

```bash
kubectl delete pod postgres-pod -n vote
kubectl apply -f postgres-pod.yml -n vote
kubectl get pods -n vote -w        # postgres-pod debe quedar Running 1/1
```

Comprueba la app: abre la IP/puerto de `voting-service`, emite un voto y abre
`result-service`: el recuento debe cambiar. Eso demuestra que Redis → worker → Postgres →
resultados funciona.

**Escalar a 25 pods:** como `voting-app-pod.yml` es un **Pod suelto**, primero lo convertimos
en Deployment (así se puede escalar y se autorrepara):

```bash
cat > voting-deployment.yml <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: voting-app
  namespace: vote
spec:
  replicas: 1
  selector:
    matchLabels:
      name: voting-app-pod
      app: demo-voting-app
  template:
    metadata:
      labels:
        name: voting-app-pod
        app: demo-voting-app
    spec:
      containers:
      - name: voting-app
        image: dockersamples/examplevotingapp_vote
        ports:
        - containerPort: 80
EOF

kubectl delete pod voting-app-pod -n vote      # el Deployment ocupa su lugar
kubectl apply -f voting-deployment.yml -n vote
kubectl scale deployment voting-app -n vote --replicas=25
kubectl get pods -n vote | grep voting | wc -l
kubectl get pods -n vote -o wide | grep voting
```

**Respuesta a la pregunta:** se escala el **servicio de votación (`voting-app`)**, que es
el que atiende las peticiones HTTP de los usuarios; escalar Redis, Postgres o el worker no
añade capacidad de entrada.

> **Realismo y coste (dilo en el vídeo):** con 3 nodos `e2-medium` (4 GB cada uno, 12 GB en
> total) 25 réplicas del frontend **caben**, pero son 25 pods innecesarios: el scheduler los
> reparte y el **Cluster Autoscaler** (apartado 13) podría crear nodos hasta 5. Baja a un
> número razonable justo después de mostrar el escalado:
> `kubectl scale deployment voting-app -n vote --replicas=5`. En la **Fase B** se deja
> directamente en 5: el enunciado pide demostrar el escalado, no pagar 25 réplicas desde el
> miércoles por la noche. Explica que escalar pods solo sube el coste si obliga a crear
> nodos nuevos.

### 6.4. Apartado 17 — Sock Shop (Weaveworks)

```bash
kubectl create namespace sock-shop
kubectl apply -f https://raw.githubusercontent.com/microservices-demo/microservices-demo/master/deploy/kubernetes/complete-demo.yaml -n sock-shop
kubectl get pods -n sock-shop -w          # espera a que todos estén Running
kubectl get services -n sock-shop
```

El manifiesto crea un Service `front-end` de tipo **NodePort** en el puerto `30001`.
Para verlo desde fuera:

1. Anota una IP interna de cualquiera de los nodos (`kubectl get nodes -o wide`).
2. Crea la regla de firewall `allow-nodeport-ga110` si aún no existe (tcp `30000-32767`,
   **tag real de los nodos GKE**, origen `0.0.0.0/0` o tu IP `/32`). El tag *no* es
   `http-server`; sácalo con `gcloud compute instances describe <NOMBRE_NODO> --zone=us-central1-a --format='value(tags.items)'`.
3. Abre `http://IP_NODO:30001`.

> **En Fase B**, en vez de NodePort, publica el front-end con IP externa (lo pide el
> script del profesor):
>
> ```bash
> kubectl patch service front-end -n sock-shop -p '{"spec":{"type":"LoadBalancer"}}'
> kubectl get service front-end -n sock-shop -w   # espera la EXTERNAL-IP
> ```

**Cómo se comunican (pregunta del vídeo):**

- **Síncrono (HTTP/REST)** entre `front-end` y `catalogue`, `carts`, `orders`, `payment`,
  `shipping`, `user` y `cards`. Cada uno se resuelve por el **DNS interno de Kubernetes**:
  `http://carts.sock-shop.svc.cluster.local` (o simplemente `http://carts`). El Service
  selecciona los pods por etiqueta y balancea entre sus réplicas; el cliente no conoce IPs.
- **Asíncrono (RabbitMQ)**: `orders` publica eventos en la cola `orders`, y `shipping`
  (y otros) los consumen. Así se desacopla el pedido del envío.
- **Persistencia**: MongoDB (`carts`, `cards`), MySQL (`catalogue`, `user`), Redis (`carts`
  como caché), todo desplegado como pods dentro del mismo namespace.

**Configuración que hay que realizar:** crear el namespace, aplicar el manifiesto completo,
abrir el puerto 30001 en el firewall y (si la versión de GKE es muy reciente) revisar que
los pods con `securityContext.privileged` cumplan la política Pod Security; si algunos
quedan en `CreateContainerConfigError`, usa `kubectl describe pod <nombre> -n sock-shop`.

### 6.5. Apartado 18 — Online Boutique

```bash
kubectl create namespace online-boutique
kubectl apply -f https://raw.githubusercontent.com/GoogleCloudPlatform/microservices-demo/main/release/kubernetes-manifests.yaml -n online-boutique
kubectl get pods -n online-boutique -w
kubectl get services -n online-boutique
```

El manifiesto incluye `frontend-external` de tipo **LoadBalancer**. En **Fase A**, para no
pagar otra regla, lo cambias a NodePort:

```bash
kubectl patch service frontend-external -n online-boutique -p '{"spec":{"type":"NodePort"}}'
kubectl get service frontend-external -n online-boutique
```

Abre `http://IP_NODO:NODEPORT` (con la misma regla `allow-nodeport-ga110`). Verás la
tienda Online Boutique.

> **En Fase B no hagas ese patch**: deja `frontend-external` como LoadBalancer, que ya trae
> el manifiesto, y copia su `EXTERNAL-IP`. Es la cuarta y última IP externa de la fase.

**Configuración necesaria (pregunta del vídeo):** aplicar el manifiesto `release/
kubernetes-manifests.yaml` en su propio namespace, esperar a que los 11 servicios estén
`Running`, y exponer el `frontend` (LoadBalancer o NodePort + firewall). Los 11 microservicios
se comunican por **gRPC** usando los Services de Kubernetes (`adservice:9555`,
`cartservice:7070`, …); no necesitas configurar nada más porque el manifiesto trae los
nombres y puertos declarados.

**Preguntas finales sobre nodos (en GKE):**

- **¿Qué nodo funciona solo como manager?** Ninguno de los que ves. En GKE el *control
  plane* (el "manager": API server, scheduler, controller manager) lo gestiona Google y
  **no aparece en `kubectl get nodes`**.
- **¿Solo worker?** Los 3 nodos del `default-pool` son todos workers; ejecutan los pods de
  tus aplicaciones.
- **¿Manager y worker a la vez?** En GKE gestionado no hay un nodo con ambos roles (a
  diferencia de Docker Swarm en la P7). En un clúster *self-managed* sí podría existir un
  nodo con el rol de control plane sin *taint*, que aceptara también carga de usuario.
- **¿Qué pasa si apagas el nodo manager?** No puedes apagarlo: no es tuyo. Si eliminas un
  **worker**, el control plane reprograma sus pods en los otros dos (por eso los
  Deployments y ReplicaSets son importantes; los Pods sueltos de la app de votación **no**
  se reprograman). Si removes todos los workers, los nuevos pods quedan en `Pending`, pero
  el clúster y su API siguen vivos y facturando.

### 6.6. Fase A — Demo secuencial (una app a la vez)

Regla: **despliegas → verificas → grabas → borras el namespace → pasas a la siguiente**.
Así siempre hay como máximo una app cargada en los 3 nodos y la grabación va fluida.

| Orden | App | Despliegue | Verificación mínima | Borrado al terminar |
|---|---|---|---|---|
| 1 | Votación (14-16) | [6.1](#61-apartado-14--descargar-la-aplicación-de-votación-) + [6.2](#62-apartado-15--desplegar-en-el-namespace-vote) + [6.3](#63-apartado-16--arreglar-postgres-pod-y-escalar-a-25) | `kubectl get pods -n vote -w` → todos Running; voto y resultado cambia | `kubectl delete namespace vote` |
| 2 | Sock Shop (17) | [6.4](#64-apartado-17--sock-shop-weaveworks) | `kubectl get pods -n sock-shop -w` → Running; abre `IP_NODO:30001` | `kubectl delete namespace sock-shop` |
| 3 | Online Boutique (18) | [6.5](#65-apartado-18--online-boutique) | `kubectl get pods -n online-boutique -w` → Running; abre la tienda | `kubectl delete namespace online-boutique` |

```bash
# Después de cada verificación, ANTES de pasar a la siguiente:
kubectl get all -n vote           # o sock-shop / online-boutique
kubectl delete namespace vote     # espera a que desaparezca del todo
kubectl get namespaces            # comprobación
```

Si durante la demo salió un Service `LoadBalancer`, bórralo junto con el namespace (el
borrado del namespace ya elimina el Service y su forwarding rule, pero tarda un par de
minutos en liberarse; verifica en **Red de VPC → Reglas de reenvío**). Si escalaste la
votación a 25, **baja a 5 antes de borrar** para no dejar nodos expansivos colgando.

Con `e2-medium` las tres apps cabrían juntas de entrada, pero seguimos la estrategia
secuencial porque es más fácil de explicar y de grabar: nunca hay que esperar a que
arranquen 35 pods a la vez delante de la cámara.

### 6.7. Fase B — Script del profesor (todas las apps a la vez)

**Cuándo:** desde la **medianoche del miércoles** (justo antes de que ejecute el script)
hasta el **día siguiente, jueves** (≈ 48 h). **No borres nada en ese intervalo.** El script
necesita **IPs externas**, así que los servicios se publican con LoadBalancer, no con
NodePort.

**Precondición:** clúster `ga110-cluster` encendido con 3 nodos `e2-medium`, autoscaler
0-5 configurado (apartado 13) y las reglas de firewall de `default` intactas. No hace falta
`allow-nodeport-ga110` porque todo se expone por LoadBalancer (el controlador crea su
propia regla `k8s-fw-...`).

**1) Votación, con 5 réplicas y sus dos IPs externas:**

```bash
cd ~/kubernetes-example-voting-app
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a

kubectl create namespace vote
# Aplica el postgres-pod.yml YA CORREGIDO (env + postgres:15), como en 6.3
kubectl apply -f postgres-pod.yml -n vote
kubectl apply -f redis-pod.yml -n vote
kubectl apply -f worker-app-pod.yml -n vote
kubectl apply -f result-app-pod.yml -n vote
# En vez del Pod suelto, usa directamente el Deployment de 6.3 con replicas: 5
kubectl apply -f voting-deployment.yml -n vote
kubectl scale deployment voting-app -n vote --replicas=5

# Los dos Services del repo se dejan como LoadBalancer (no los hagas NodePort)
kubectl apply -f postgres-service.yml -n vote
kubectl apply -f redis-service.yml -n vote
kubectl apply -f result-app-service.yml -n vote    # result-service
kubectl apply -f voting-app-service.yml -n vote    # voting-service
kubectl get svc -n vote -w                         # anota las 2 EXTERNAL-IP
```

**2) Sock Shop, con IP externa:**

```bash
kubectl create namespace sock-shop
kubectl apply -f https://raw.githubusercontent.com/microservices-demo/microservices-demo/master/deploy/kubernetes/complete-demo.yaml -n sock-shop
kubectl patch service front-end -n sock-shop -p '{"spec":{"type":"LoadBalancer"}}'
kubectl get svc front-end -n sock-shop -w             # anota la 3ª EXTERNAL-IP
```

**3) Online Boutique, con IP externa:**

```bash
kubectl create namespace online-boutique
kubectl apply -f https://raw.githubusercontent.com/GoogleCloudPlatform/microservices-demo/main/release/kubernetes-manifests.yaml -n online-boutique
# NO patch a NodePort: frontend-external ya es LoadBalancer
kubectl get svc frontend-external -n online-boutique -w   # anota la 4ª EXTERNAL-IP
```

**4) Verificación final antes de dejarlo dormir:**

```bash
kubectl get pods -A                     # todos Running/Completed, sin Pending ni CrashLoop
kubectl get svc -A | grep -E 'voting-service|result-service|front-end|frontend-external'
kubectl get nodes                       # 3 nodos Ready
for ip in IP_VOTING IP_RESULT IP_SOCK IP_BOUTIQUE; do echo "== $ip"; curl -sI --max-time 5 http://$ip | head -1; done
```

Guarda las cuatro IP en `~/ARSO/Practica_8/ips.txt` y pásaselas al profesor con el proyecto
compartido (`jsanjuan@ual.es` ya es Owner). Ten en cuenta el aviso de presupuesto de 5 €:
con 4 LoadBalancer el gasto ronda los 10 € en 48 h, así que avisa al profesor de antemano
o sube temporalmente el umbral a 15 €.

| Concepto | Cálculo | Coste aprox. (48 h) |
|---|---|---|
| 3 nodos `e2-medium` | 3 × 0,0334 $/h × 48 | ≈ 4,80 $ (~4,40 €) |
| 4 LoadBalancer | 4 × 0,025 $/h × 48 | ≈ 4,80 $ (~4,40 €) |
| Management fee del clúster | 0,10 $/h × 48 | **0 €** (lo cubre el free tier) |
| Discos `pd-standard` 10 GB | 3 × 0,04 $/GB-mes × 1,6 mes | ≈ 0,20 $ |
| **Total Fase B** | | **≈ 10 €** |

**Después de que el profesor ejecute el script:** ejecuta la [limpieza completa](#7-bloque-4--limpieza-y-verificación)
el mismo jueves. No dejes los LoadBalancer colgando "por si acaso": cada uno cuesta
0,025 $/h.

### 6.8. Cierre del bloque 3 (solo al terminar la Fase A)

Borra el namespace de la última app, los Services LoadBalancer que hayas dejado y apaga la
MV Mosquitto. **No borres el clúster** si vas a montar la Fase B: lo necesitas. Si no vas a
grabar el vídeo 4 seguido, borra el clúster y créalo otra vez en la sesión de grabación
(3 nodos parados siguen teniendo discos que facturan).

---

## 7. Bloque 4 — Limpieza y verificación

**Duración:** 20 min. **Objetivo:** dejar el proyecto con coste cero.

> **⚠️ Si estás en la Fase B, no ejecutes esta limpieza** hasta que el profesor haya
> ejecutado su script (día siguiente del miércoles). Las cuatro IP externas deben seguir
> vivas hasta entonces. Borra **justo después**: cada LoadBalancer cuesta 0,025 $/h.

> Orden inverso a las dependencias: no puedes borrar un repo con imágenes referenciadas
> por un servicio activo, ni un clúster con Services LoadBalancer colgando, ni una regla
> de firewall que aún use una MV.

### 7.1. Consola web

| # | Página | Acción |
|---|---|---|
| 1 | Kubernetes Engine → Clústeres | Borrar `ga110-cluster` (borra nodos, discos, namespaces y los 4 Services de la Fase B) |
| 2 | Compute Engine → Instancias | Borrar `mosquitto-ga110` si sigue existiendo |
| 3 | Red de VPC → Reglas de firewall | Borrar `allow-mqtt-ga110` y `allow-nodeport-ga110` |
| 4 | Cloud Run → Servicios | Borrar `hello-ga110`, `nginx-ga110` y `mosquitto-ga110` si existe |
| 5 | Artifact Registry → Repositorios | Borrar `nginx-ga110` y `helloapp-ga110` (con sus imágenes) |
| 6 | Compute Engine → Discos | Borrar cualquier disco huérfano `gke-...` o de la MV MQTT |
| 7 | Red de VPC → Direcciones IP | Liberar IPs estáticas si se reservaron |
| 8 | Red de VPC → Reglas de reenvío | Confirmar que ya no queda ninguna regla `k8s-fw-...` de los 4 LoadBalancer |

**No tocar:** red `default`, reglas `default-*`, rol `roles/owner` de `jsanjuan@ual.es`.

### 7.2. Verificación 💻

```bash
gcloud container clusters list --format='table(name,location,status)'
gcloud run services list --platform=managed --format='table(name,region,url)'
gcloud artifacts repositories list --format='table(name,location)'
gcloud compute instances list --format='table(name,zone,status)'
gcloud compute disks list --format='table(name,sizeGb,users)'
gcloud compute firewall-rules list --format='table(name)'
gcloud compute addresses list --format='table(name,status)'
gcloud compute forwarding-rules list --format='table(name,region)'
```

Estado esperado: **vacío** en clústeres, Cloud Run, repositorios, instancias, discos sueltos,
IPs y forwarding rules; en firewall solo `default-allow-icmp`, `default-allow-internal` y
`default-allow-ssh` (y las que ya hubiera en `default`).

### 7.3. Facturación

Al día siguiente, **Facturación → Informes**: no debe aparecer ningún cargo nuevo. Los
recursos borrados pueden tardar hasta el cierre del día en desaparecer del informe.

---

## 8. Guiones de vídeo

Los tienes desarrollados palabra por palabra en **`Guion_Demo_Practica_8.md`**. Resumen:

| Vídeo | Apartados | Qué se graba |
|---|---|---|
| 1 | 1-7 | Repositorios en Artifact Registry → `docker push` → URL de Cloud Run (hello + Nginx) → Mosquitto pub/sub |
| 2 | 8-13 | Crear clúster → `kubectl get nodes` → hello-server sin web → Nginx + LoadBalancer → borrar pod → escalar a 10 → autoscaler 0-5 |
| 3 | 14-16 | Namespace `vote` → Pods/Services → error de Postgres → fix → votar y ver resultado → escalar a 25 → **borrar `vote`** |
| 4 | 17-18 | Sock Shop y Online Boutique → comunicación entre microservicios → preguntas de nodos y costes → **borrar ambos namespaces** |

En los vídeos 3 y 4 se aplica la **Fase A** (una app a la vez, ver
[6.6](#66-fase-a--demo-secuencial-una-app-a-la-vez)). La **Fase B**
([6.7](#67-fase-b--script-del-profesor-todas-las-apps-a-la-vez)) no hace falta grabarla:
se prepara en silencio justo antes de que el profesor ejecute su script, y se deja viva
hasta el jueves. Si la grabas, muestra el `kubectl get svc -A` con las cuatro IP externas.

Requisitos en **todos**: tu imagen, escritorio con fecha y hora, tiempo real, y decir las
respuestas en voz alta mientras haces clic.

---

## 9. Anexo A — Gotchas

| Síntoma | Causa | Arreglo |
|---|---|---|
| `Reauthentication failed` en terminal local | Token de `gcloud` caducado | `gcloud auth login` (o usa Cloud Shell) |
| `docker push` → `unauthorized` | Falta el credential helper | `gcloud auth configure-docker europe-west1-docker.pkg.dev` |
| Cloud Run Nginx da **502** | La imagen oficial escucha en 80, no en 8080 | `--port=80` en el deploy |
| Cloud Run hello-app da 502 | Tag/ruta de imagen equivocada | Usar `us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0` |
| `mosquitto_sub` da `Connection refused` | Mosquitto 2.x escucha solo en localhost o prohíbe anónimo | `listener 1883` + `allow_anonymous true` |
| `mosquitto_sub` hace *timeout* | Falta el firewall tcp:1883 o el tag en la MV | Regla `allow-mqtt-ga110` con destino tag `mqtt-ga110` |
| `kubectl get svc nginx` se queda en `<pending>` | El LB tarda en aprovisionarse | Espera 1-2 min; si persiste, revisa quota de forwarding rules |
| `postgres-pod` en `CrashLoopBackOff` | Sin `POSTGRES_PASSWORD` / imagen 9.4 antigua | Añadir `env` con password y subir a `postgres:15` |
| `kubectl scale` dice "not found" en la app de votación | Es un Pod, no un Deployment | Crear `Deployment/voting-app` como en 6.3 |
| `docker push` → `connection refused :443` | Endpoint `europe-west1-docker.pkg.dev` inalcanzable desde Cloud Shell | Publicar con `gcloud builds submit --tag ...` (Cloud Build) |
| Cloud Build → `PERMISSION_DENIED` | Falta `serviceusage.services.use` | `gcloud projects add-iam-policy-binding ... --role=roles/serviceusage.serviceUsageConsumer`, espera 2-5 min |
| `mosquitto_sub` → `Lookup error` | Has dejado el literal `IP_MQTT` | Sustituye por la IP externa real de la MV |
| `mosquitto_sub` → `Unknown option '-m'` | `-m` es de `pub`, no de `sub` | Usa `mosquitto_pub ... -m 'Hola desde ga110!'` |
| Prompt `dquote>` en zsh | El `!` dentro de comillas dobles | Usa comillas simples en el mensaje o `setopt NO_BANG_HIST` |
| Pods de sistema en `Pending` / `MemoryPressure` | `e2-micro` (1 GB) o `f1-micro` (0,6 GB) se quedan cortos con GKE actual | Usa **`e2-medium`** (4 GB por nodo) |
| Pods en `Pending` al escalar a 25 | Muchas réplicas + autoscaler al máximo | Baja a 5; en Fase B deja directamente 5 |
| `http://IP_NODO:30001` no responde | Falta abrir el rango de NodePort o el tag es incorrecto | Regla tcp `30000-32767` con el **tag real** del nodo (no `http-server`) |
| Service `<pending>` para siempre | Cuota de forwarding rules agotada (4 LB en Fase B) | Revisa la cuota o reduce a 3 LB temporalmente |
| `gcloud container clusters update` falla | Falta indicar el pool | Añade `--node-pool=default-pool` |
| Factura sorpresa por LB | Cada `--type=LoadBalancer` cuesta 0,025 $/h | Patch a NodePort en Fase A; en Fase B bórralos justo después del jueves |

---

## 10. Anexo B — Respuestas cortas a las preguntas

1. **¿Muestra que funcionan los tres servicios y qué configuración necesita Mosquitto?**
   Hello y Nginx responden por HTTPS de Cloud Run; Mosquitto responde por TCP:1883 en la
   MV. Configuración: `listener 1883` + `allow_anonymous true`, puerto abierto en el
   firewall y contenedor con `-p 1883:1883`.

2. **¿Coste de un servicio serverless sin peticiones (Cloud Run)?** **Cero.** No hay VM
   asignada: se factura por peticiones, CPU-tiempo y memoria-tiempo, con free tier generoso.
   Por eso es la opción más barata para tráfico intermitente.

3. **¿Por qué no se puede acceder vía web a hello-app como a nginx en GKE?** Porque
   `kubectl create deployment` solo crea Pods con IP **interna del clúster**. Nginx tiene un
   **Service LoadBalancer** que le da IP pública; hello-server no tiene Service, así que
   no es alcanzable desde Internet (solo desde dentro con la IP del pod).

4. **¿Qué pasa con `kubectl delete pod hello-server`?** El ReplicaSet del Deployment detecta
   que faltan réplicas y crea otro pod con nuevo nombre/UID. La aplicación sigue disponible.
   (Con un Pod suelto sí desaparecería definitivamente.)

5. **¿Qué pasa al eliminar un pod de nginx?** Igual: se recrea automáticamente porque está
   gestionado por un Deployment. Es la diferencia entrePod y Deployment.

6. **¿Escalar pods incrementa el coste?** No directamente: los pods comparten las VM de los
   nodos. Solo sube el coste si por falta de capacidad obliga a crear más nodos.
   **¿Y escalar nodos?** Sí: cada nodo es una VM facturable (aunque esté vacío).

7. **Comparativa GKE vs Cloud Run:** Cloud Run ≈ 0 € sin tráfico, sin gestionar SO, escala
   a 0 automáticamente, pero menos control (sin estado, arranques en frío, límite de
   puerto/protocolo). GKE ≈ 0,10 $/h de *management fee* (cubierto por el free tier para un
   clúster zonal) + 3 nodos `e2-medium` a ≈ 0,033 $/h cada uno ≈ 0,10 $/h, más complejo,
   pero da control total, soporta TCP/MQTT, gRPC y arquitecturas de muchos microservicios,
   y escala tanto pods (HPA) como nodos (Cluster Autoscaler).

8. **Modificación en `postgres-pod.yml`:** añadir `env` con `POSTGRES_PASSWORD=postgres`
   (y `POSTGRES_USER`/`POSTGRES_DB`) y usar `postgres:15` en vez de `9.4`.

9. **Servicio escalado en la votación:** `voting-app` (frontend), de 1 a 25 réplicas para
   la demostración; se baja a 5 para dejar la app sana y para la Fase B del profesor.

10. **Comunicación en Sock Shop:** HTTP/REST vía Services DNS + RabbitMQ asíncrono;
    MongoDB/MySQL/Redis para persistencia.

11. **Manager/worker en GKE:** los 3 nodos son workers; el manager es el control plane
    gestionado por Google y no aparece como nodo. Si se elimina un worker, los pods se
    reprograman; si se eliminan todos, quedan `Pending`.

12. **¿Por qué `e2-medium` y no la máquina más barata?** Porque `e2-micro` tiene 1 GB (el
    0,6 GB es de `f1-micro`) y los DaemonSets del sistema de GKE lo saturan; `e2-small`
    (2 GB) es suficiente para una app cada vez pero justo para tres a la vez. `e2-medium`
    da 4 GB por nodo, 12 GB en total, por ≈ 0,033 $/h por nodo. El management fee lo cubre
    el free tier, así que la diferencia de coste es < 1 € en 48 h y evita pods `Pending`.

13. **¿Cómo haces que quepan las tres aplicaciones?** En dos fases: en la grabación
    despliego una, la verifico y borro su namespace antes de pasar a la siguiente; para el
    script del profesor las redeployo todas juntas, con la votación a 5 réplicas y el
    autoscaler 0-5 configurado.

14. **¿Qué dejas desplegado para el profesor?** Votación, Sock Shop y Online Boutique con
    **cuatro LoadBalancer** (`voting-service`, `result-service`, `front-end` y
    `frontend-external`) y sus IP externas, vivas desde la medianoche del miércoles hasta
    el jueves. Se borra todo justo después.

---

## 11. Anexo C — Checklist de recursos

| Recurso | Nombre | Creado en | Borrado en |
|---|---|---|---|
| Repo Artifact Registry | `helloapp-ga110` | 4.1 | 7.1 |
| Repo Artifact Registry | `nginx-ga110` | 4.1 | 7.1 |
| Imagen | `ejemplo-ga110:ga110` | 4.4 | 7.1 |
| Imagen | `nginx-ga110:ga110` | 4.6 | 7.1 |
| Cloud Run | `hello-ga110` | 4.5 | 7.1 |
| Cloud Run | `nginx-ga110` | 4.6 | 7.1 |
| VM MQTT | `mosquitto-ga110` | 4.7.1 | 7.1 |
| Firewall | `allow-mqtt-ga110` | 4.7.2 | 7.1 |
| Firewall | `allow-nodeport-ga110` (solo Fase A) | 6.2 | 7.1 |
| Clúster GKE | `ga110-cluster` (3 nodos `e2-medium`) | 5.1 | 7.1 |
| Namespace | `vote`, `sock-shop`, `online-boutique` | 6.2/6.4/6.5 | Fase A: uno a uno (6.6); Fase B: 7.1 tras el jueves |
| LB (Fase B) | `voting-service` | 6.7 | 7.1 (tras el script del profesor) |
| LB (Fase B) | `result-service` | 6.7 | 7.1 (tras el script del profesor) |
| LB (Fase B) | `front-end` (Sock Shop) | 6.7 | 7.1 (tras el script del profesor) |
| LB (Fase B) | `frontend-external` (Boutique) | 6.7 | 7.1 (tras el script del profesor) |

## Enlaces

- Guía P6: `~/ARSO/Practica_6/Guia_Practica_6_ARSO.md`
- Guía P7: `~/ARSO/Practica_7/Guia_Practica_7_ARSO.md`
- Guion de esta práctica: `Guion_Demo_Practica_8.md`
- Enunciado: `~/Descargas/Practica8_ARSO.pdf`
- Relacionado: [[Informe - ARSO y Google Cloud]], [[Procedimiento - Limpieza de recursos en Google Cloud]]
