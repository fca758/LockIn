---
title: Guía Práctica 10 ARSO — Pila ELK con Terraform, Ansible y GKE
tags:
  - arso
  - gcp
  - practica
  - guia
  - elk
  - elasticsearch
  - logstash
  - kibana
  - filebeat
  - terraform
  - ansible
  - kubernetes
  - gke
tipo: procedimiento
created: 2026-12-11
updated: 2026-12-11
---

# Práctica 10 — Despliegue, automatización y análisis de logs con la pila ELK

Guía de ejecución **manual**. Tú haces todos los pasos; aquí está el qué, el cómo,
el por qué y cómo verificar que ha funcionado.

> [!important] Regla de oro
> No se borra nada hasta haber grabado la demostración del bloque. Y en cuanto
> termina un bloque que ya no se necesita, se apaga o se destruye. Todo lo que
> se quede encendido «por si acaso» se paga.

---

## Índice

1. [Escenario, nombres y arquitectura](#1-escenario-nombres-y-arquitectura)
2. [Coste y política de ahorro](#2-coste-y-política-de-ahorro)
3. [Antes de empezar: cuenta y comprobaciones](#3-antes-de-empezar-cuenta-y-comprobaciones)
4. [Sesión A — apartados 1-2: Elastic Cloud (Vídeo 1)](#4-sesión-a--apartados-1-2-elastic-cloud-vídeo-1)
5. [Sesión B — apartados 3-4: MV y Terraform](#5-sesión-b--apartados-3-4-mv-y-terraform)
6. [Sesión C — apartados 5-7: Ansible, Filebeat y Apache (Vídeo 2)](#6-sesión-c--apartados-5-7-ansible-filebeat-y-apache-vídeo-2)
7. [Sesión D — apartados 8-10: Logstash e integraciones (Vídeo 3)](#7-sesión-d--apartados-8-10-logstash-e-integraciones-vídeo-3)
8. [Sesión E — apartado 11: alerta DoS por correo (Vídeo 4)](#8-sesión-e--apartado-11-alerta-dos-por-correo-vídeo-4)
9. [Limpieza final](#9-limpieza-final)
10. [Problemas frecuentes](#10-problemas-frecuentes)
11. [Desviaciones del enunciado (y por qué)](#11-desviaciones-del-enunciado-y-por-qué)
12. [Chuleta de respuestas para el vídeo](#12-chuleta-de-respuestas-para-el-vídeo)

---

## 1. Escenario, nombres y arquitectura

### 1.1 Convenio de nombres

El enunciado dice «sustituir **login** por tu login en la UAL». Tu login es
**`ga110`**. Por tanto:

| En el enunciado | Valor real |
|---|---|
| `Elastic_Cloud-login` | `Elastic_Cloud-ga110` |
| `terraform-login` | `terraform-ga110` |
| `/home/login/terraform` | `/home/ga110/terraform` |
| `/home/login/ansible` | `/home/ga110/ansible` |
| `login-cluster` | `ga110-cluster` |

### 1.2 Arquitectura

```text
                    ┌────────────────────────────────────────────┐
                    │  Elastic Cloud (GCP · us-central1 · trial) │
                    │  Elasticsearch + Kibana + Fleet            │
                    └───────────────▲────────────────────────────┘
                                    │ HTTPS 443
        ┌───────────────────────────┼────────────────────────────┐
        │                           │                            │
┌───────┴────────┐        ┌─────────┴──────────┐      ┌──────────┴─────────┐
│ terraform-ga110│        │ Nodo GKE (1 de 5)  │      │ terraform-ga110    │
│  e2-micro      │        │  Pod Apache        │      │  Elastic Agent     │
│  Terraform +   │        │  Pod Logstash      │      │  (System logs)     │
│  Ansible + ab  │        │  hostPath          │      │  apartado 10       │
└───────┬────────┘        │  /var/log/apache2  │      └────────────────────┘
        │                 │        ▲           │
        │ NodePort 30080  │        │ Filebeat  │
        └────────────────►│  (Ansible en los   │
                          │   5 nodos)         │
                          └────────────────────┘
```

### 1.3 Piezas y para qué sirve cada una

| Pieza | Dónde | Apartado | Papel |
|---|---|---|---|
| Elastic Cloud (Observability) | SaaS | 1-2 | Elasticsearch (almacén) + Kibana (análisis) + Fleet |
| `terraform-ga110` | GCP VM | 3 | Origen de Terraform y Ansible; también lanza el ataque `ab` y lleva el Elastic Agent |
| `ga110-cluster` | GKE Standard zonal | 4 | 5 nodos `e2-small` donde viven Apache y Logstash |
| Filebeat | 5 nodos GKE | 5-7 | Lee `/var/log/apache2/access.log` y escribe en `filebeat-*` |
| Apache httpd | 1 pod del clúster | 7-9 | Genera el `access.log` real |
| Logstash | sidecar del pod Apache | 8-9 | Parsea con grok y escribe en `logstash-YYYY.MM.dd` |
| Elastic Agent (System) | `terraform-ga110` | 10 | Envía logs del sistema a Elastic |
| Alerta + `ab` | Kibana + VM | 11 | Detecta el DoS y manda correo |

### 1.4 Decisiones que conviene saber defender

- **GKE Standard zonal**, no Autopilot: el enunciado pide un clúster con 5 MVs y
  disco propio; en Autopilot no gestionas nodos ni discos.
- **`e2-small` (2 GB) en lugar de `e2-micro` (1 GB)**: el enunciado permite
  «e2-micro **o similar**». Con 1 GB los DaemonSets del sistema de GKE dejan el
  nodo en `MemoryPressure` y los pods no arrancan. `e2-small` es el mínimo real.
- **Disco de 16 GB y no 10 GB**: la API de GKE rechaza discos menores
  (`Disk_size_gb must be greater than 15`). 16 GB es el mínimo que acepta.
- **NodePort 30080 en vez de `LoadBalancer`**: un `LoadBalancer` crea una IP
  pública y una regla de forwarding que se facturan. El NodePort se prueba desde
  la propia MV (misma VPC) y cuesta 0 €.
- **Logstash como sidecar del pod Apache**: así los dos ven el **mismo**
  `hostPath` y no hay que compartir volúmenes entre pods ni fijar nodos.
- **Filebeat en los 5 nodos**: el `access.log` está en el nodo donde cae el pod;
  instalar Filebeat en todos cumple «instrumentar los nodos» y funciona caiga
  donde caiga el pod.

---

## 2. Coste y política de ahorro

### 2.1 Precios de referencia (us-central1)

| Recurso | Precio aprox. | Se factura mientras… |
|---|---|---|
| Elastic Cloud trial 14 días | **0 $** | siempre (trial) |
| MV `e2-micro` | **free tier** (us-central1) | 744 h/mes gratis |
| Clúster GKE (gestión) | 0,10 $/h → **cubierto** por el crédito free tier de un clúster zonal | clúster existe |
| Nodo `e2-small` | ~0,0167 $/h ≈ 0,40 $/día | nodo existe |
| Disco `pd-standard` 16 GB | ~0,000054 $/GB·h | disco existe |
| IP externa efímera de la VM | free tier (1 IP) | VM encendida |

**Estimación real:** 5 nodos × ~2 h por sesión × 3 sesiones ≈ **0,55 $** +
discos ≈ **0,10 $**. Total **< 1 €**. El trial de Elastic es gratuito.

### 2.2 Qué se hace al terminar cada sesión

| Sesión | Al terminar |
|---|---|
| A (1-2) | Nada que apagar en GCP. El deployment de Elastic se queda: lo necesitan B, C, D y E. |
| B (3-4) | `terraform destroy` (borra el clúster) + `gcloud compute instances stop terraform-ga110` |
| C (5-7) | Ídem |
| D (8-10) | Ídem + `sudo systemctl stop elastic-agent` (o dejar la VM apagada, que ya lo apaga todo) |
| E (11) | `scripts/cleanup.sh` + borrar deployment de Elastic Cloud (+ cancelar la suscripción de Marketplace solo si la hubiera) |

> [!tip] Recrear el clúster tarda 5-8 minutos
> Es el precio de no tenerlo encendido 24/7. Si vas a grabar dos sesiones el
> mismo día, puedes encadenarlas sin destruir; pero no lo dejes toda la noche.

---

## 3. Antes de empezar: cuenta y comprobaciones

El enunciado da por hecha la preparación del proyecto (registro con el correo
institucional, cupones, compartir con `jsanjuan@ual.es`). En tu caso ya está:
facturación activa, profesor como `owner` y las APIs principales habilitadas.

Esta guía **no** hace toda la preparación de golpe: cada cosa se hace en el
momento en que se necesita, para que el orden sea el del trabajo real.

| Qué | Cuándo | Dónde |
|---|---|---|
| Habilitar `cloudresourcemanager.googleapis.com` | justo antes de usar Terraform | §5.1 |
| Service accounts `tf-ga110` y `gke-ga110` | justo antes de crear la MV | §5.1 |
| Clave SSH de `ga110` (MV) | justo antes de conectarte a la MV | §5.2 |
| Clave SSH de `ansible` (nodos GKE) | justo antes de generar el inventario | §6.2 |

### 3.1 Autenticación

```bash
gcloud auth login ga110@inlumine.ual.es
gcloud config set project stunning-hull-435611-a1
gcloud config set compute/region us-central1
gcloud config set compute/zone us-central1-a
gcloud config list
```

Comprobación de facturación (solo lectura):

```bash
gcloud billing projects describe stunning-hull-435611-a1
```

Debe salir `billingEnabled: true`.

### 3.2 Estado inicial

Para saber de dónde partimos. Debe estar todo vacío (salvo la red `default` y
sus reglas de cortafuegos):

```bash
gcloud compute instances list
gcloud container clusters list
gcloud compute addresses list
gcloud iam service-accounts list --filter="email~ga110"
```

Si aparece algo de prácticas anteriores, bórralo antes de empezar.

---

## 4. Sesión A — apartados 1-2: Elastic Cloud (Vídeo 1)

**Duración:** 30-40 min. **Coste:** 0 €. **Al terminar:** no se apaga nada.

> [!important] Ventana del trial
> El trial de Elastic Cloud dura **14 días**. Haz los bloques B, C, D y E dentro
> de esa ventana o tendrás que recrear el deployment (y repetir los índices).

### 4.1 Apartado 1 — suscribirse a Elastic Cloud desde GCP

> [!warning] Marketplace te lo puede bloquear (cuenta «solo crédito»)
> Google Cloud Marketplace **no permite comprar productos de terceros con una
> cuenta de facturación que no tiene un método de pago registrado**, y los
> créditos no se pueden usar en compras de Marketplace. El error exacto es:
> *«No se puede comprar este producto con una cuenta de crédito. Selecciona una
> cuenta de facturación con una forma de pago registrada…»*.
>
> Si te pasa esto, **salta a «4.1-bis»**: el trial directo de Elastic Cloud es
> igual de válido para la práctica, cuesta 0 € y no pide tarjeta. Es la vía que
> se ha usado aquí (con captura del error como justificación).

**🖥️ Consola web (vía del enunciado, si tu cuenta tiene método de pago):**

1. Entra en <https://console.cloud.google.com> con `ga110@inlumine.ual.es`.
2. Menú ☰ → **Marketplace**.
3. Busca **«Elastic Cloud (Elasticsearch Service)»** y ábrelo.
4. Pulsa **Suscribirse / Subscribe**.
5. Selecciona la cuenta de facturación **«Cuenta de facturación para educación»**.
6. Acepta los términos y confirma.

Tras la suscripción, Google te lleva a la página del proveedor. Pulsa
**«Gestionar en el proveedor»** o **«Registrarse»**.

**4.1-bis. Registro directo (vía alternativa, sin Marketplace):**

1. Ve a <https://cloud.elastic.co/registration>.
2. Regístrate con **`ga110@inlumine.ual.es`** (mismo correo institucional) y
   verifica el correo en el buzón de la UAL.
3. El trial de 14 días se activa solo, **sin tarjeta**. En **Account → Billing**
   debe aparecer el trial con 0 $ a pagar.

**Verificación:**

- En <https://cloud.elastic.co> ves la organización y el trial activo.
- Si te suscribiste por Marketplace, además aparece en **GCP → Facturación →
  Suscripciones** (o Marketplace → Gestionar). Si te registraste directo, **no
  habrá nada en GCP**: es normal, el deployment lo gestiona Elastic en su
  infraestructura de Google Cloud.

**💻 Vía `gcloud` (opcional, solo comprobación):** la suscripción a Marketplace
es un acto comercial y no tiene un comando estable en `gcloud`; se hace en la
consola. Lo que sí puedes comprobar es la cuenta de facturación:

```bash
gcloud billing accounts list
gcloud billing projects describe stunning-hull-435611-a1
```

### 4.2 Apartado 2 — crear el deployment `Elastic_Cloud-ga110`

En <https://cloud.elastic.co>:

1. Pulsa **Create hosted deployment** (hosted, **no** serverless: serverless no
   da endpoints de Elasticsearch/Kibana ni `_cat/indices`).
2. Tipo: **Elastic Observability** (el enunciado lo pide explícitamente).
3. Proveedor Cloud: **Google Cloud**.
4. Región: **US Central (Iowa) — `us-central1`**. Es la misma región que el
   clúster GKE: menos latencia y ningún coste extra (el trial es plano).
5. Versión: **8.19.26** (la última 8.19.x). Es la que usan Filebeat
   (`group_vars/web.yml`), el playbook inicial y la imagen de Logstash.
   - Anota la versión: Filebeat y Logstash deben usar la **misma major**.
   - Si solo te ofrece 9.x, usa 9.x en todo (la guía indica dónde cambiarlo).
6. Nombre del deployment: **`Elastic_Cloud-ga110`**.
7. Pulsa **Create deployment** (o *Create hosted deployment*) y espera 3-5
   minutos.

**Guarda la contraseña** del usuario `elastic` que muestra el asistente. Si la
pierdes: Deployment → **Security** → *Reset password*.

**Datos que necesitarás más adelante** (Deployment → *Manage* / *Copy endpoint*):

| Dato                   | Dónde                                        | Ejemplo                                             |
| ---------------------- | -------------------------------------------- | --------------------------------------------------- |
| Elasticsearch endpoint | Deployment → Elasticsearch → *Copy endpoint* | `https://abc123.us-central1.gcp.cloud.es.io:443`    |
| Kibana endpoint        | Deployment → Kibana → *Copy endpoint*        | `https://abc123.kb.us-central1.gcp.cloud.es.io:443` |
| Usuario                | fijo                                         | `elastic`                                           |
| Contraseña             | la que guardaste                             | `.........`                                         |

Abre Kibana con **Open Kibana** (o el endpoint de Kibana) y entra con
`elastic` + contraseña.

**Comprobar que está operativo** (desde tu equipo; tarda unos segundos en
arrancar tras crearlo):

```bash
# Identidad del clúster
curl -s -u 'elastic:TU_CONTRASENA' \
  'https://TU-ID.us-central1.gcp.cloud.es.io:443'

# Salud: debe salir "status": "green" (o "yellow" al principio)
curl -s -u 'elastic:TU_CONTRASENA' \
  'https://TU-ID.us-central1.gcp.cloud.es.io:443/_cluster/health?pretty'
```

> [!note] No aparecerá en tu proyecto de GCP
> El deployment lo gestiona Elastic en su infraestructura de Google Cloud: **no
> crea VMs ni aparece en `gcloud compute instances list`**. Eso no es un fallo.
> Lo que demuestra que está en GCP es la ficha *Manage* del deployment (Provider
> **Google Cloud**, región **us-central1**).

### 4.3 Lo que pide el vídeo: `Discover` y `Sample Data`

**a) `Discover` sin datos → qué configuración adicional hace falta.**

En Kibana, menú ☰ → **Analytics → Discover**. La primera vez te pide un
**data view** (antiguo *index pattern*): sin data view, Discover no sabe qué
índices consultar. Eso es exactamente la «configuración adicional».

Ruta: **Stack Management → Data Views → Create data view**.

- Name: `filebeat-*`
- Index pattern: `filebeat-*`
- Time field: `@timestamp`

(La crearás de verdad en el apartado 7, cuando existan datos. Aquí basta con
explicarlo y, si quieres, crearla vacía.)

**b) `Infrastructure → Sample Data → Sample web logs`.**

Menú ☰ → **Observability → Infrastructure** (o **Infrastructure** en el menú
izquierdo) → pestaña/opción **Sample Data** → tarjeta **Sample web logs** →
**Add data** / **Install data**.

> En algunas versiones el acceso está en **Home → Try sample data** o en
> **Integrations → Sample data**. Es el mismo paquete: `kibana_sample_data_logs`.

Después pulsa **View data** y observa en Discover.

**Qué muestra:** 14.074 documentos de logs de acceso web simulados con campos
`@timestamp`, `clientip`, `url`, `response` (código HTTP), `bytes`,
`user_agent`, `geo.src`, `machine.os`, etc. Es el formato típico de un Apache.

**Qué servidor se monitoriza:** el **sitio web de Elastic** (`www.elastic.co`);
el dataset simula sus logs de servidor web, no un servidor tuyo.

### 4.4 Cierre de la sesión A

- No borres el deployment: lo usan las sesiones B-E.
- Sí puedes cerrar la consola de GCP.

---

## 5. Sesión B — apartados 3-4: MV y Terraform

**Duración:** 60-90 min (incluye la espera de creación del clúster).
**Al terminar:** `terraform destroy` + `stop` de la VM.

### 5.1 Preparar el proyecto: API que falta y service accounts

Es lo único de «preparación» que necesitan Terraform y la MV, así que se hace
aquí, justo antes de usarlo.

**a) API de Cloud Resource Manager.** Estaba apagada y Terraform la usa para
leer el proyecto:

```bash
gcloud services enable cloudresourcemanager.googleapis.com
gcloud services list --enabled \
  --filter="config.name:(container.googleapis.com OR compute.googleapis.com OR iam.googleapis.com OR cloudresourcemanager.googleapis.com)"
```

**b) Service accounts.** No usamos la `default`: creamos dos con permisos
mínimos.

```bash
gcloud iam service-accounts create tf-ga110 \
  --display-name="Terraform Practica 10"

gcloud iam service-accounts create gke-ga110 \
  --display-name="Nodos GKE Practica 10"
```

> Si ya existen de una ejecución anterior, el comando falla con `ALREADY_EXISTS`:
> ignóralo y sigue con los roles (los `add-iam-policy-binding` son idempotentes).

Roles:

```bash
for ROL in roles/container.admin roles/compute.admin roles/iam.serviceAccountUser; do
  gcloud projects add-iam-policy-binding stunning-hull-435611-a1 \
    --member="serviceAccount:tf-ga110@stunning-hull-435611-a1.iam.gserviceaccount.com" \
    --role="${ROL}" --quiet
done

gcloud projects add-iam-policy-binding stunning-hull-435611-a1 \
  --member="serviceAccount:gke-ga110@stunning-hull-435611-a1.iam.gserviceaccount.com" \
  --role="roles/container.defaultNodeServiceAccount" --quiet
```

Por qué:

- `tf-ga110` la usa la MV para crear el clúster. `container.admin` +
  `compute.admin` cubren clúster, node pool y rangos secundarios de red.
- `iam.serviceAccountUser` es imprescindible: el clúster se crea **como**
  `gke-ga110` y Terraform necesita «actuar como» ella.
- `gke-ga110` es la identidad de los nodos; `container.defaultNodeServiceAccount`
  es el rol que Google documenta para nodos GKE.

Comprobación:

```bash
gcloud iam service-accounts list --filter="email~ga110"
```

### 5.2 Apartado 3 — crear `terraform-ga110`

**🖥️ Consola web:**

*Compute Engine → Instancias de VM → Crear instancia*:

| Campo | Valor |
|---|---|
| Nombre | `terraform-ga110` |
| Región / Zona | `us-central1` / `us-central1-a` |
| Tipo de máquina | `e2-micro` (2 vCPU compartidas, 1 GB) |
| Disco de arranque | **Ubuntu 24.04 LTS**, `pd-standard`, **10 GB** |
| Identidad | Service account `tf-ga110@...`, **permitir acceso completo a las API Cloud** |
| Cortafuegos | nada que marcar: `default-allow-ssh` ya permite el puerto 22 |

> **La opción «permitir acceso completo a las API Cloud» es obligatoria.** Sin
> el scope `cloud-platform`, la MV no puede usar los roles de su service account
> y Terraform falla con `403`.

**💻 Equivalente con `gcloud` (más rápido y reproducible):**

```bash
gcloud compute instances create terraform-ga110 \
  --zone=us-central1-a \
  --machine-type=e2-micro \
  --image-family=ubuntu-2404-lts-amd64 \
  --image-project=ubuntu-os-cloud \
  --boot-disk-size=10GB \
  --boot-disk-type=pd-standard \
  --service-account=tf-ga110@stunning-hull-435611-a1.iam.gserviceaccount.com \
  --scopes=cloud-platform \
  --quiet
```

**Crear la clave SSH asimétrica** (la que pide el apartado 3; si ya la tienes
de otra práctica, se reutiliza):

```bash
ls ~/.ssh/ga110-ssh-key >/dev/null 2>&1 || \
  ssh-keygen -t ed25519 -f ~/.ssh/ga110-ssh-key -N "" -C "ga110@p10"
```

**Publicarla en los metadatos del proyecto**, que es lo que hace que el agente
invitado de Google cree el usuario `ga110` en la MV:

```bash
printf 'ga110:%s\n' "$(cat ~/.ssh/ga110-ssh-key.pub)" > /tmp/p10-keys.txt
gcloud compute project-info add-metadata --metadata-from-file ssh-keys=/tmp/p10-keys.txt
gcloud compute project-info describe --format="yaml(commonInstanceMetadata)"
```

> [!note] Por qué metadatos y no OS Login
> OS Login no está forzado en el proyecto, así que no interfiere. Las claves en
> metadatos las recoge el agente invitado en todas las instancias. En §6.2 se
> añadirá al mismo metadato la clave del usuario `ansible` de los nodos.
> Si acabas de crear la MV, el agente tarda ~1 minuto en crear el usuario.

**Conectar por SSH con la clave** (lo que pide el apartado 3):

```bash
IP_VM=$(gcloud compute instances describe terraform-ga110 \
  --zone=us-central1-a \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)')
echo "IP pública: ${IP_VM}"

ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM}
```

> La primera vez te preguntará por la huella del host: escribe `yes`.
> Si sale `Permission denied (publickey)` justo después de crear la MV (o de
> publicar la clave), espera un minuto: el agente invitado aún no la ha leído.

Comprobación de que la MV «es» `tf-ga110`:

```bash
gcloud compute instances describe terraform-ga110 --zone=us-central1-a \
  --format='value(serviceAccounts[0].email,serviceAccounts[0].scopes)'
curl -s -H "Metadata-Flavor: Google" \
  http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/email
```

### 5.3 Instalar Terraform, Ansible, gcloud y Apache Bench

Desde tu equipo, copia el script y ejecútalo dentro de la MV:

```bash
scp -i ~/.ssh/ga110-ssh-key \
  ~/ARSO/Practica_10/scripts/instalar-herramientas.sh \
  ga110@${IP_VM}:/home/ga110/

ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} \
  'chmod +x ~/instalar-herramientas.sh && ~/instalar-herramientas.sh'
```

Tarda 3-5 minutos. Al final imprime las versiones de `terraform`, `gcloud`,
`ansible`, `ab` y `jq`.

> `gcloud` también se instala en la MV: así puedes listar las IPs internas de los
> nodos desde dentro (lo usan los comandos de tráfico y el inventario). No hace
> falta autenticarlo: usa la service account de la propia MV.

### 5.4 Copiar la receta Terraform a la MV

```bash
scp -i ~/.ssh/ga110-ssh-key -r \
  ~/ARSO/Practica_10/terraform \
  ~/ARSO/Practica_10/ansible \
  ~/ARSO/Practica_10/scripts \
  ga110@${IP_VM}:/home/ga110/
```

### 5.5 Apartado 4 — la receta Terraform

Los ficheros ya están en `terraform/`. En la MV:

```bash
cd ~/terraform
ls -l
cp terraform.tfvars.example terraform.tfvars
cat terraform.tfvars
```

Contenido esperado de `terraform.tfvars`:

```hcl
project_id = "stunning-hull-435611-a1"

node_service_account = "gke-ga110@stunning-hull-435611-a1.iam.gserviceaccount.com"
```

**Qué hace cada fichero:**

| Fichero | Contenido |
|---|---|
| `providers.tf` | Versión del provider `google` y configuración (sin credenciales: usa la SA de la MV). |
| `variables.tf` | Proyecto, región, zona, nombre, nodos, tipo, disco, SA. |
| `main.tf` | `google_container_cluster` zonal + `google_container_node_pool`. |
| `outputs.tf` | Nombre, endpoint y comando para listar los nodos. |

**Puntos clave de `main.tf` (para poder explicarlo):**

```hcl
remove_default_node_pool = true     # el pool por defecto se sustituye por el nuestro
initial_node_count       = 1
networking_mode          = "VPC_NATIVE"
ip_allocation_policy {}             # rangos secundarios automáticos

initial_node_count = var.node_count    # 5 MVs al crear el pool
autoscaling { min_node_count = 1, max_node_count = 5 }

machine_type = "e2-small"
disk_size_gb = 16
disk_type    = "pd-standard"
image_type   = "UBUNTU_CONTAINERD"  # Ubuntu: Ansible puede usar apt (COS no)
```

**Ejecutar Terraform:**

```bash
cd ~/terraform
terraform init
terraform validate
terraform plan -out=p10.tfplan
terraform apply p10.tfplan
```

`terraform apply` tarda **5-8 minutos** (crea el clúster y 5 nodos).
Si algo falla, `terraform destroy -auto-approve` y vuelve a empezar.

> [!warning] El autoscaler y los 5 nodos
> `initial_node_count = 5` con `min = 1` significa que GKE puede reducir a 1 nodo si
> detecta infrautilización (tarda ~10 minutos). Para la demo del apartado 4
> (mostrar 5 nodos) hazlo justo después del `apply`. Si necesitas fijarlos
> durante la grabación:
> ```bash
> terraform apply -var 'min_nodes=5' -var 'max_nodes=5'
> ```
> y al terminar la sesión, `terraform destroy` (no queda nada).

### 5.6 Verificación del apartado 4

Desde tu equipo (tiene `kubectl` y `gcloud`):

```bash
gcloud container clusters list --zone=us-central1-a
gcloud compute instances list --filter="name~^gke-ga110-cluster-" \
  --format="table(name,status,machineType.basename(),networkInterfaces[0].networkIP)"

gcloud container clusters get-credentials ga110-cluster \
  --zone=us-central1-a --project=stunning-hull-435611-a1

kubectl get nodes -o wide
kubectl get nodes --no-headers | wc -l    # debe imprimir 5
```

Salida esperada: **5 nodos `Ready`**, tipo `e2-small`, imagen Ubuntu.

### 5.7 Cierre de la sesión B (ahorro)

```bash
# Desde la MV
cd ~/terraform && terraform destroy -auto-approve

# Desde tu equipo
gcloud compute instances stop terraform-ga110 --zone=us-central1-a
```

> El `tfstate` se queda en el disco de la MV. **No borres la MV** hasta el final.

---

## 6. Sesión C — apartados 5-7: Ansible, Filebeat y Apache (Vídeo 2)

**Duración:** 90-120 min. **Al terminar:** `terraform destroy` + `stop` VM.

### 6.1 Arrancar la infraestructura

```bash
gcloud compute instances start terraform-ga110 --zone=us-central1-a

IP_VM=$(gcloud compute instances describe terraform-ga110 \
  --zone=us-central1-a \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)')

ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM}
```

Dentro de la MV:

```bash
cd ~/terraform
terraform apply -auto-approve
```

### 6.2 Apartado 5 — ficheros de Ansible

Directorio `/home/ga110/ansible`. Estructura:

```text
ansible/
├── ansible.cfg
├── inventory.ini              # se genera con scripts/generar-inventory.sh
├── secrets.yml                # contraseña de elastic (NO se versiona)
├── group_vars/
│   ├── all.yml                # endpoints de Elastic Cloud
│   └── web.yml                # versión de Filebeat, ruta del log, nivel
├── templates/
│   └── filebeat.yml.j2        # plantilla Jinja2 (versión final)
├── filebeat.yml               # playbook FINAL (v2)
└── legacy/
    ├── filebeat-v1.yml        # playbook INICIAL (para el vídeo)
    └── files/filebeat.yml     # config estática de la v1
```

**Rellenar los datos de Elastic Cloud** (`group_vars/all.yml`):

```bash
cd ~/ansible
nano group_vars/all.yml
```

```yaml

```

**Contraseña** (`secrets.yml`, permisos 600):

```bash
cp secrets.yml.example secrets.yml
chmod 600 secrets.yml
nano secrets.yml
```

```yaml
elastic_password: "LA_CONTRASENA_QUE_GUARDASTE"
```

**Clave SSH del usuario `ansible` de los nodos.** Se crea ahora, cuando ya hay
nodos a los que entrar (no antes):

```bash
ls ~/.ssh/ansible-p10 >/dev/null 2>&1 || \
  ssh-keygen -t ed25519 -f ~/.ssh/ansible-p10 -N "" -C "ansible@p10"
```

Y se publica en los metadatos **junto con la de `ga110`** (el metadato
`ssh-keys` se reemplaza entero, no se suma):

```bash
printf 'ga110:%s\nansible:%s\n' \
  "$(cat ~/.ssh/ga110-ssh-key.pub)" \
  "$(cat ~/.ssh/ansible-p10.pub)" \
  > /tmp/p10-keys.txt

gcloud compute project-info add-metadata --metadata-from-file ssh-keys=/tmp/p10-keys.txt
gcloud compute project-info describe --format="yaml(commonInstanceMetadata)"
```

> El agente de los nodos recoge la clave en ~1 minuto. Si `ansible -m ping`
> falla justo después, espera un minuto y reintenta antes de tocar nada más.

**Inventario** — se genera desde tu equipo con los nodos reales:

```bash
# En tu equipo local
cd ~/ARSO/Practica_10
./scripts/generar-inventory.sh > /tmp/inventory.ini
cat /tmp/inventory.ini

scp -i ~/.ssh/ga110-ssh-key /tmp/inventory.ini ga110@${IP_VM}:/home/ga110/ansible/inventory.ini
```

Contenido típico:

```ini
[web]
gke-ga110-cluster-default-pool-abc12345-aaaa ansible_host=10.128.0.5
gke-ga110-cluster-default-pool-abc12345-bbbb ansible_host=10.128.0.6
gke-ga110-cluster-default-pool-abc12345-cccc ansible_host=10.128.0.7
gke-ga110-cluster-default-pool-abc12345-dddd ansible_host=10.128.0.8
gke-ga110-cluster-default-pool-abc12345-eeee ansible_host=10.128.0.9

[web:vars]
ansible_user=ansible
ansible_ssh_private_key_file=/home/ga110/.ssh/ansible-p10
ansible_python_interpreter=/usr/bin/python3
ansible_ssh_common_args=-o StrictHostKeyChecking=no
```

**Copiar la clave privada** de Ansible a la MV:

```bash
scp -i ~/.ssh/ga110-ssh-key ~/.ssh/ansible-p10 ga110@${IP_VM}:/home/ga110/.ssh/
ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} 'chmod 600 ~/.ssh/ansible-p10'
```

**Probar la conectividad** (esto es clave: si falla, el playbook no corre):

```bash
cd ~/ansible
ansible -i inventory.ini web -m ping
```

Esperado: 5 × `"ping": "pong"`. Si falla, ve a [Problemas frecuentes](#10-problemas-frecuentes).

**Opcional, para tener `ansible.cfg` activo:** el fichero se copia solo; con él,
puedes escribir `ansible web -m ping` sin `-i`.

### 6.3 Apartado 6 — playbook v1 (versión inicial)

Para el vídeo hay que **partir de una versión simple y luego modificarla**.
La versión inicial está en `legacy/`:

```bash
cd ~/ansible
cp legacy/filebeat-v1.yml filebeat-v1.yml
cat filebeat-v1.yml
```

Y su configuración estática (hay que rellenar 3 valores):

```bash
mkdir -p files
cp legacy/files/filebeat.yml files/filebeat.yml
nano files/filebeat.yml
```

Rellena `REEMPLAZA-ES`, `REEMPLAZA-KB` y `REEMPLAZA-CONTRASENA`.

**Ejecutar la v1:**

```bash
ansible-playbook -i inventory.ini filebeat-v1.yml
```

> No sobrescribas `filebeat.yml` (la v2): así puedes enseñar el `diff` entre
> ambas versiones y volver a la final sin reconstruirla.

Qué hace: instala dependencias, añade el repositorio de Elastic, instala
`filebeat=8.19.26`, copia la configuración estática, reinicia el servicio y
valida la salida contra Elasticsearch.

**Verificar Filebeat en los nodos** (desde la MV):

```bash
ansible -i inventory.ini web -a 'systemctl is-active filebeat'
ansible -i inventory.ini web -a 'filebeat test output'
```

Esperado: `active` en los 5 nodos y `talk to server... OK` / `version: 8.19.26`.

> [!note] Versión
> Si tu deployment es 9.x, cambia `8.x` → `9.x` y `8.19.26` → la versión real en
> `legacy/filebeat-v1.yml`, y `filebeat_major`/`filebeat_version` en
> `group_vars/web.yml`. Para comprobar la versión: Kibana → **Stack Management →
> About** (o la página del deployment).

### 6.4 Desplegar Apache (necesario para generar logs)

Desde tu equipo local (tiene `kubectl` configurado):

```bash
cd ~/ARSO/Practica_10
kubectl apply -f k8s/apache-ga110.yaml
kubectl get pods -l app=apache-ga110 -o wide
kubectl get svc apache-ga110
```

Espera a `1/1 Running`. Comprueba que el `access.log` existe en el nodo donde
cayó el pod:

```bash
kubectl exec deploy/apache-ga110 -- ls -l /var/log/apache2/
kubectl exec deploy/apache-ga110 -- head -3 /var/log/apache2/access.log
```

**Generar tráfico**: hazlo **dentro de la MV** (por SSH), no en tu equipo. El
NodePort solo es alcanzable desde la VPC (`default-allow-internal`) y la MV ya
tiene `gcloud` instalado:

```bash
IP_NODO=$(gcloud compute instances list \
  --filter="name~^gke-ga110-cluster-" \
  --format="value(networkInterfaces[0].networkIP)" | head -1)


```

También puedes abrir `http://<IP_PÚBLICA_DE_UN_NODO>:30080/` en el navegador,
pero **no** hace falta abrir el firewall: usa la IP interna desde la MV.

### 6.5 Apartado 7 — comprobar en Kibana que llegan los logs

1. Kibana → **Stack Management → Data Views → Create data view**:
   - Name: `filebeat-*`
   - Index pattern: `filebeat-*`
   - Time field: `@timestamp`
2. **Analytics → Discover** → selecciona el data view `filebeat-*`.
3. Rango temporal: **Last 15 minutes**.
4. Deben aparecer documentos con el campo `message` = línea de Apache
   (`10.128.0.5 - - [11/Dec/2026:...] "GET / HTTP/1.1" 200 512 ...`).

Comprobación alternativa por CLI (desde tu equipo):

```bash
curl -s -u elastic:'CONTRASEÑA' \
  'https://<ID>.us-central1.gcp.cloud.es.io:443/_cat/indices/filebeat*?v'
```

Debe existir un índice o data stream `filebeat-8.19.26` (o `.ds-filebeat-...`).

### 6.6 La modificación que exige el apartado 7 (v1 → v2)

Hay que cambiar tres cosas:

1. **La versión de Filebeat, definida en `group_vars/web.yml`** (no hardcodeada).
2. **`/etc/filebeat/filebeat.yml` generado con una plantilla Jinja2**.
3. **Un handler que valide con `filebeat test config`**.

**Fichero `group_vars/web.yml` (v2):**

```yaml
filebeat_major: "8"
filebeat_version: "8.19.26"
filebeat_input_path: "/var/log/apache2/access.log"
filebeat_log_level: "info"
```

**Plantilla `templates/filebeat.yml.j2` (v2):**

```jinja
filebeat.inputs:
  - type: filestream
    id: apache-access-ga110
    enabled: true
    paths:
      - {{ filebeat_input_path }}

output.elasticsearch:
  hosts: ["{{ elasticsearch_url }}"]
  username: "{{ elastic_user }}"
  password: "{{ elastic_password }}"
  ssl.enabled: true

setup.kibana:
  host: "{{ kibana_url }}"
  username: "{{ elastic_user }}"
  password: "{{ elastic_password }}"

logging.level: {{ filebeat_log_level }}
```

**Playbook `filebeat.yml` (v2):** el del repositorio. Lo importante:

```yaml
- name: Instalar Filebeat en la versión fijada
  ansible.builtin.apt:
    name: "filebeat={{ filebeat_version }}"

- name: Generar /etc/filebeat/filebeat.yml desde la plantilla Jinja2
  ansible.builtin.template:
    src: templates/filebeat.yml.j2
    dest: /etc/filebeat/filebeat.yml
  notify: Validar y reiniciar Filebeat

handlers:
  - name: Validar y reiniciar Filebeat
    ansible.builtin.command: filebeat test config
    notify: Reiniciar Filebeat

  - name: Reiniciar Filebeat
    ansible.builtin.systemd:
      name: filebeat
      state: restarted
```

**En el vídeo, enseña el diff** (es la forma más clara y sin erratas):

```bash
cd ~/ansible
diff -u filebeat-v1.yml filebeat.yml || true
```

**Aplicar la v2:**

```bash
# filebeat.yml ya es la versión final (nunca se sobrescribió)
ansible-playbook -i inventory.ini filebeat.yml
```

Para que el **handler se dispare en cámara**, cambia el nivel de log:

```bash
sed -i 's/^filebeat_log_level:.*/filebeat_log_level: "warning"/' group_vars/web.yml
ansible-playbook -i inventory.ini filebeat.yml
```

Verás la tarea de la plantilla en `changed` y después:

```text
RUNNING HANDLER [Validar y reiniciar Filebeat]
changed: [nodo...] => {"changed": true, ...}
RUNNING HANDLER [Reiniciar Filebeat]
changed: [nodo...]
```

`filebeat test config` imprime `Config OK`. Si imprimiera un error, el handler
falla y **no reinicia** el servicio (que es justo lo que queremos).

**Verificar otra vez en Kibana** que siguen llegando logs tras la modificación.

### 6.7 Cierre de la sesión C

```bash
# En la MV
cd ~/terraform && terraform destroy -auto-approve

# En tu equipo
gcloud compute instances stop terraform-ga110 --zone=us-central1-a
```

---

## 7. Sesión D — apartados 8-10: Logstash e integraciones (Vídeo 3)

**Duración:** 90-120 min. **Al terminar:** `terraform destroy` + `stop` VM.

### 7.1 Arrancar de nuevo

```bash
gcloud compute instances start terraform-ga110 --zone=us-central1-a
IP_VM=$(gcloud compute instances describe terraform-ga110 --zone=us-central1-a \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)')
ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} 'cd ~/terraform && terraform apply -auto-approve'
```

Los nodos son nuevos: **regenera el inventario** y vuelve a instalar Filebeat
(la sesión C ya demostró el playbook; ahora solo hace falta que haya datos):

```bash
# En tu equipo
cd ~/ARSO/Practica_10
./scripts/generar-inventory.sh > /tmp/inventory.ini
scp -i ~/.ssh/ga110-ssh-key /tmp/inventory.ini ga110@${IP_VM}:/home/ga110/ansible/inventory.ini

ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} \
  'cd ~/ansible && ansible-playbook -i inventory.ini filebeat.yml'
```

> Si el autoscaler dejó menos de 5 nodos, el inventario tendrá menos hosts y el
> playbook funcionará igual. Para la demo de «5 nodos» usa la sesión B.

### 7.2 Apartado 8 — desplegar Apache y localizar el `access.log`

**a) Desplegar Apache** (si no está ya):

```bash
cd ~/ARSO/Practica_10
kubectl apply -f k8s/apache-ga110.yaml
kubectl get pods -l app=apache-ga110 -o wide
```

**b) Entrar al pod y localizar el fichero** (esto es lo que sugiere el pie de
página del enunciado):

```bash
kubectl exec -it deploy/apache-ga110 -c apache -- bash
# dentro del contenedor:
grep -n "CustomLog" /usr/local/apache2/conf/httpd.conf
grep -n "DocumentRoot" /usr/local/apache2/conf/httpd.conf
ls -l /var/log/apache2/
head -5 /var/log/apache2/access.log
exit
```

Salida esperada de `grep`:

```text
CustomLog /var/log/apache2/access.log combined
```

> Esa línea es la respuesta a la primera pregunta del vídeo 3:
> **`/var/log/apache2/access.log`**.

> [!note] El manifiesto crea el fichero por adelantado
> Un `initContainer` (`preparar-directorio-logs`) hace `mkdir`, `touch` del
> `access.log` y deja el directorio en `0777` y el fichero en `0666`. Así el
> input `file` de Logstash encuentra siempre el fichero (aunque arranque antes
> que Apache) y puede escribir su `sincedb` sin problemas de permisos.

**c) Crear el fichero `/etc/logstash/conf.d/apache.conf`.**

El manifiesto `k8s/apache-logstash-ga110.yaml` ya lo define literalmente en un
ConfigMap y lo monta en esa ruta exacta. El contenido (idéntico al enunciado,
con la ruta resuelta y la autenticación añadida) es:

```ruby
input {
  file {
    path => "/var/log/apache2/access.log"
    start_position => "beginning"
    sincedb_path => "/var/log/apache2/.sincedb_logstash"
  }
}
filter {
  grok {
    match => { "message" => "%{COMBINEDAPACHELOG}" }
  }
  date {
    match => [ "timestamp", "dd/MMM/yyyy:HH:mm:ss Z" ]
  }
}
output {
  elasticsearch {
    hosts => ["${ES_URL}"]
    user => "${ES_USER}"
    password => "${ES_PASSWORD}"
    ssl_enabled => true
    data_stream => false
    index => "logstash-%{+yyyy.MM.dd}"
  }
}
```

Diferencias con el enunciado (y por qué):

| Enunciado | Aquí | Motivo |
|---|---|---|
| `elasticsearch { host => [URL] }` | `hosts`, `user`, `password`, `ssl_enabled` | Elastic Cloud exige HTTPS + autenticación; `host` en singular no existe. |
| — | `sincedb_path` en el hostPath | Evita reingerir todo el fichero si el pod se reinicia. |
| — | `data_stream => false` + `index` | Fuerza el índice clásico `logstash-YYYY.MM.dd` que pide el apartado 9. |

Las credenciales no van en el fichero: se inyectan como variables de entorno
desde un ConfigMap y un Secret.

**d) Crear el ConfigMap y el Secret con los datos de Elastic:**

```bash
kubectl create configmap elastic-config-ga110 \
  --from-literal=ES_URL='https://<ID>.us-central1.gcp.cloud.es.io:443' \
  --from-literal=ES_USER='elastic'

kubectl create secret generic elastic-credentials-ga110 \
  --from-literal=ES_PASSWORD='LA_CONTRASENA'
```

**e) Aplicar el pod con Logstash:**

```bash
kubectl apply -f k8s/apache-logstash-ga110.yaml
kubectl get pods -l app=apache-ga110 -w
```

Espera `2/2 Running` (Apache + Logstash). La primera vez tarda en arrancar
Logstash (30-60 s) porque descarga la imagen.

**f) Ver los logs de Logstash** si algo no va:

```bash
kubectl logs deploy/apache-ga110 -c logstash --tail=50
```

Debe terminar en algo como `Pipeline started {"pipeline.id"=>"main"}`.

### 7.3 Apartado 9 — grok, `_cat/indices` y Kibana

**a) Genera tráfico** (en la MV, por SSH) para que Logstash tenga algo que parsear:

```bash
IP_NODO=$(gcloud compute instances list \
  --filter="name~^gke-ga110-cluster-" \
  --format="value(networkInterfaces[0].networkIP)" | head -1)

for i in $(seq 1 30); do curl -s -o /dev/null "http://${IP_NODO}:30080/"; done
```

**b) Elasticsearch `_cat/indices`** (Kibana → **Management → Dev Tools**):

```http
GET _cat/indices?v
```

Busca la línea del índice nuevo:

```text
green open logstash-2026.12.11  xxxxxxxx  1 1  120  0  45kb  22kb
```

**Formato del índice: `logstash-YYYY.MM.dd`** (fecha del día en que escribe).
Esa es la respuesta a la segunda pregunta del vídeo 3.

**c) Kibana → Discover** con un data view `logstash-*`:

1. Stack Management → Data Views → Create data view:
   `logstash-*`, time field `@timestamp`.
2. Discover → data view `logstash-*` → Last 15 minutes.
3. Abre un documento y comprueba los campos que ha extraído el grok:
   `clientip`, `ident`, `auth`, `timestamp`, `verb`, `request`, `httpversion`,
   `response`, `bytes`, `referrer`, `agent`, `geoip` (si añades el filtro).

**d) Por qué `COMBINEDAPACHELOG`:** es un patrón grok predefinido que reconoce
la línea «combined» de Apache:

```text
%{IPORHOST:clientip} %{HTTPDUSER:ident} %{USER:auth} \[%{HTTPDATE:timestamp}\] \
"%{WORD:verb} %{NOTSPACE:request}(?: HTTP/%{NUMBER:httpversion})?" \
%{NUMBER:response} (?:%{NUMBER:bytes}|-) "%{NOTSPACE:referrer}" "%{DATA:agent}"
```

El filtro `date` convierte `timestamp` (`11/Dec/2026:12:34:56 +0100`) en el
`@timestamp` real del evento.

### 7.4 Apartado 10 — System logs con Elastic Agent

Se elige **Logging → System logs** en la ficha **Infrastructure** de Kibana y se
instala un **Elastic Agent** en `terraform-ga110`.

**a) Crear la política de agente:**

1. Kibana → menú ☰ → **Fleet** (en *Management*).
2. **Agent policies → Create agent policy**.
3. Nombre: `ga110-system`. Pulsa **Create agent policy**.

**b) Añadir la integración System:**

1. Abre la política `ga110-system` → **Add integration**.
2. Busca **System** → **System** (de Elastic) → **Add System**.
3. Configura:
   - **Collect logs from**: System (journald/ficheros del sistema).
   - **Collect metrics from**: System (opcional, pero deja los valores por defecto).
4. **Save integration**.

**c) Instalar el agente en la MV:**

1. Fleet → **Agents** → **Add agent**.
2. Elige la política `ga110-system`.
3. Selecciona **Linux → DEB** y copia el comando que te da, que es del estilo:

```bash
curl -L -O https://artifacts.elastic.co/downloads/beats/elastic-agent/elastic-agent-8.19.26-amd64.deb
sudo dpkg -i elastic-agent-8.19.26-amd64.deb
sudo elastic-agent enroll --url='https://<ID>.us-central1.gcp.cloud.es.io:443' \
  --enrollment-token='<TOKEN>' --insecure=false
sudo systemctl enable elastic-agent
sudo systemctl start elastic-agent
```

> Usa **literalmente** el comando que muestra Kibana: el token y la URL son
> únicos de tu deployment. `--insecure=false` es válido porque Elastic Cloud
> tiene certificado público.

4. Vuelve a Fleet → Agents: el agente `terraform-ga110` debe aparecer **Healthy**.

**d) Verificar los datos:**

- Kibana → **Observability → Logs → Stream** (o **Discover** con data view
  `logs-*`) → filtro `data_stream.dataset: system.syslog`.
- Deben verse logs del sistema de la MV (systemd, kernel, ssh...).

**e) Respuesta a la pregunta del vídeo:** el servicio probado es **System logs**
(integración «System» de Elastic Agent). La configuración fue: crear una
política en Fleet, añadir la integración System en modo *logs*, instalar el
agente en `terraform-ga110` con el comando de enrolamiento y comprobar en
**Logs/Discover** que llegan eventos `system.syslog`.

> **Ahorro:** al terminar, `sudo systemctl stop elastic-agent` (o simplemente
> apaga la VM). El agente no consume nada si la MV está parada.

### 7.5 Cierre de la sesión D

```bash
# En la MV
sudo systemctl stop elastic-agent
cd ~/terraform && terraform destroy -auto-approve

# En tu equipo
gcloud compute instances stop terraform-ga110 --zone=us-central1-a
```

---

## 8. Sesión E — apartado 11: alerta DoS por correo (Vídeo 4)

**Duración:** 45-60 min. **Al terminar:** limpieza total ([sección 9](#9-limpieza-final)).

### 8.1 Preparar la infraestructura

```bash
gcloud compute instances start terraform-ga110 --zone=us-central1-a
IP_VM=$(gcloud compute instances describe terraform-ga110 --zone=us-central1-a \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)')
ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} 'cd ~/terraform && terraform apply -auto-approve'
```

Desde tu equipo, vuelve a desplegar Apache + Logstash (la alerta se basa en
`logstash-*`, así que Logstash es obligatorio):

```bash
cd ~/ARSO/Practica_10
kubectl apply -f k8s/apache-ga110.yaml
kubectl apply -f k8s/apache-logstash-ga110.yaml
kubectl get pods -l app=apache-ga110
```

> Si el Secret/ConfigMap ya no existen (clúster nuevo), vuelve a crearlos como en
> el apartado 7.2 d). Son objetos del clúster y se borran con él.

Genera unas peticiones (en la MV, por SSH) y confirma que hay índice `logstash-*`:

```bash
IP_NODO=$(gcloud compute instances list --filter="name~^gke-ga110-cluster-" \
  --format="value(networkInterfaces[0].networkIP)" | head -1)
for i in $(seq 1 10); do curl -s -o /dev/null "http://${IP_NODO}:30080/"; done
```

### 8.2 Crear la regla de alerta en Kibana

1. **Stack Management → Rules and Connectors → Create rule**.
2. Tipo: **Elasticsearch query**.
3. Nombre: `DoS-ga110`.
4. **Index**: `logstash-*`.
5. **Condition**: `WHEN count() IS ABOVE 1000 OVER last 5 minutes`.
   - Grupo: `GROUP BY top 5 clientip` (así el aviso identifica la IP atacante).
   - **Check every**: `1 minute`.
6. **Action**: **Email**.
   - Connector: **`Elastic-Cloud-SMTP`** (preconfigurado por Elastic Cloud; no
     hay que configurar servidor SMTP).
   - **To**: `ga110@inlumine.ual.es`.
   - **Subject**: `[ARSO P10] Posible ataque DoS en ga110`.
   - **Message** (Mustache):

```text
Se ha detectado un volumen anómalo de peticiones en {{context.rule.name}}.

Valor: {{context.value}} (condición: {{context.conditions}})
Instancia / grupo: {{context.alertInstanceName}}
Fecha: {{context.date}}

Revisa el servicio Apache del clúster ga110-cluster.
```

7. **Save**.

> **Por qué 1000 en 5 minutos:** `ab -n 10000 -c 500` genera 10.000 líneas en
> menos de un minuto. Logstash las indexa con un pequeño retraso; una ventana de
> 5 minutos captura el pico con seguridad y evita falsos positivos con el tráfico
> normal de la práctica.

**Probar el correo antes del ataque (recomendado):**

- Si el conector `Elastic-Cloud-SMTP` tiene pestaña **Test**, úsala.
- Si no, crea una regla temporal `count() > 0 OVER last 5 minutes` sobre
  `logstash-*`, guarda, pulsa **Run** y comprueba el buzón. Luego bórrala.
- Revisa **spam**: el remitente es del dominio de Elastic y algunos filtros
  universitarios lo mueven a la carpeta de correo no deseado.

### 8.3 Simular el ataque con Apache Bench

Desde la MV (usa el script incluido):

```bash
# Copia el script si no lo tienes
scp -i ~/.ssh/ga110-ssh-key ~/ARSO/Practica_10/scripts/probar-dos.sh \
  ga110@${IP_VM}:/home/ga110/
ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} \
  'chmod +x ~/probar-dos.sh'

# Identifica la IP interna de un nodo y lanza el ataque
ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM}
IP_NODO=$(gcloud compute instances list --filter="name~^gke-ga110-cluster-" \
  --format="value(networkInterfaces[0].networkIP)" | head -1)
./probar-dos.sh "${IP_NODO}" 10000 500
```

Equivalente literal del enunciado:

```bash
ulimit -n 8192
ab -n 10000 -c 500 http://10.128.0.X:30080/
```

Salida esperada (resumen):

```text
Concurrency Level:      500
Time taken for tests:   xx.xxx seconds
Complete requests:      10000
Failed requests:        0
Requests per second:    xxx.xx [#/sec] (mean)
```

> Si `ab` falla con `socket: Too many open files`, ejecuta `ulimit -n 8192` en la
> misma shell antes de lanzarlo.

### 8.4 Verificar la alerta y el correo

1. Kibana → **Stack Management → Rules and Connectors → Rules**.
2. La regla `DoS-ga110` debe pasar a estado **Active** (en 1-2 minutos).
3. Abre la regla → pestaña **Alerts** / **Execution history**: verás los ciclos
   `succeeded` y el valor por encima del umbral.
4. Revisa el correo en `ga110@inlumine.ual.es` (y spam).
5. Adjunta en el vídeo: regla + alerta + correo + el `ab` ejecutándose.

### 8.5 Respuestas para el vídeo

- **Cómo configuraste la alerta:** regla *Elasticsearch query* sobre
  `logstash-*`, condición `count() > 1000` en 5 minutos agrupada por `clientip`,
  comprobación cada minuto, acción Email con el conector preconfigurado
  `Elastic-Cloud-SMTP` a `ga110@inlumine.ual.es`.
- **Pasos de la prueba:** instalar `apache2-utils`, subir `ulimit -n`, lanzar
  `ab -n 10000 -c 500` contra el NodePort desde `terraform-ga110`, esperar 1-3
  minutos y comprobar en Kibana que la regla se activa y que llega el correo.

---

## 9. Limpieza final

El enunciado exige eliminar **todos** los recursos al terminar.

### 9.1 Script automático

Con la VM **encendida** (el tfstate está dentro):

```bash
cd ~/ARSO/Practica_10
./scripts/cleanup.sh
```

Hace, en orden: objetos de Kubernetes → `terraform destroy` → MV → service
accounts → metadatos SSH. Al final imprime el estado de la zona.

### 9.2 A mano, si prefieres control total

```bash
# 1. Kubernetes
kubectl delete -f k8s/apache-logstash-ga110.yaml --ignore-not-found
kubectl delete -f k8s/apache-ga110.yaml --ignore-not-found

# 2. Clúster (desde la MV)
ssh -i ~/.ssh/ga110-ssh-key ga110@${IP_VM} 'cd ~/terraform && terraform destroy -auto-approve'

# 3. VM y discos
gcloud compute instances delete terraform-ga110 --zone=us-central1-a --quiet

# 4. Service accounts
gcloud iam service-accounts delete tf-ga110@stunning-hull-435611-a1.iam.gserviceaccount.com --quiet
gcloud iam service-accounts delete gke-ga110@stunning-hull-435611-a1.iam.gserviceaccount.com --quiet

# 5. Metadatos SSH
gcloud compute project-info remove-metadata --keys=ssh-keys
```

### 9.3 Elastic Cloud y Marketplace (a mano)

1. <https://cloud.elastic.co> → deployment `Elastic_Cloud-ga110` →
   **Manage → Delete deployment**. Si no vas a usar más la organización, bórrala
   (**Account → Organization → Delete organization**).
2. **Solo si te suscribiste por Marketplace:** **GCP → Facturación →
   Suscripciones** (o **Marketplace → Gestionar**) → cancela la suscripción de
   **Elastic Cloud**. Si no se cancela, al acabar el trial podría empezar a
   facturarse.
   Si te registraste directo (<https://cloud.elastic.co/registration>) **no hay
   nada que cancelar en GCP**: al borrar el deployment/organización termina todo.
3. Opcional: en Fleet, elimina la política `ga110-system` y el agente obsoleto.

### 9.4 Verificación de coste cero

```bash
gcloud compute instances list
gcloud container clusters list
gcloud compute disks list
gcloud compute addresses list
gcloud iam service-accounts list --filter="email~ga110"
gcloud compute project-info describe --format="yaml(commonInstanceMetadata)"
```

Todo debe estar vacío (salvo la red `default` y las reglas por defecto).

---

## 10. Problemas frecuentes

### `terraform apply` falla con 403 / permission denied

- La MV no tiene el scope `cloud-platform`. Compruébalo:
  ```bash
  curl -s -H "Metadata-Flavor: Google" \
    http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/scopes
  ```
  Debe incluir `https://www.googleapis.com/auth/cloud-platform`. Si no, recrea la
  MV con `--scopes=cloud-platform`.
- Falta `roles/iam.serviceAccountUser` para `tf-ga110`.

### `Disk_size_gb must be greater than 15`

GKE no acepta 10 GB. Deja `disk_size_gb = 16` (ya está así).

### `terraform apply` se queda creando el clúster

Normal: 5-8 minutos. Comprueba el progreso en **Kubernetes Engine → Clústeres**.

### El clúster se queda con 1 nodo

El autoscaler redujo nodos por infrautilización. Para fijar 5 durante la
grabación: `terraform apply -var 'min_nodes=5' -var 'max_nodes=5'`.

### `ansible ... -m ping` falla con `Permission denied (publickey)`

1. Comprueba que la clave pública está en los metadatos del proyecto:
   ```bash
   gcloud compute project-info describe --format="yaml(commonInstanceMetadata)"
   ```
   Debe aparecer `ansible:ssh-ed25519 ...`.
2. Comprueba que la clave privada está en la MV y con permisos 600.
3. Entra a un nodo a mano:
   ```bash
   ssh -i ~/.ssh/ansible-p10 ansible@<IP_INTERNA_NODO>
   ```
4. Si el usuario `ansible` no existe, prueba con `ansible_user=ga110` y la otra
   clave. Como último recurso, revisa `block-project-ssh-keys` en los nodos.

### `apt` falla instalando Filebeat (`Unable to locate package filebeat=...`)

La versión exacta no está en el repositorio. Consulta las disponibles:

```bash
apt-cache madison filebeat | head
```

y ajusta `filebeat_version` en `group_vars/web.yml` (o en
`legacy/filebeat-v1.yml`) a una que exista, manteniendo la major del deployment.

### El handler no se dispara

Solo se ejecuta si la tarea que lo notifica cambia. Cambia algo en la plantilla
o en `group_vars/web.yml` (por ejemplo `filebeat_log_level`) y vuelve a ejecutar.

### El pod se queda `Pending`

No hay nodo con recursos suficientes (el autoscaler dejó 1 nodo y Logstash pide
384 Mi). Soluciones:

```bash
# Ver el motivo
kubectl describe pod -l app=apache-ga110 | tail -30

# Subir a 2 nodos temporalmente
gcloud container clusters resize ga110-cluster --zone=us-central1-a --num-nodes=2
```

### `OOMKilled` en Logstash

Baja el heap (`LS_JAVA_OPTS: "-Xms128m -Xmx256m"`) o usa `machine_type =
"e2-medium"` en `terraform.tfvars` (4 GB). Documenta el cambio.

### Logstash arranca pero no escribe `logstash-*`

```bash
kubectl logs deploy/apache-ga110 -c logstash --tail=100
```

- Si hay `Unknown setting 'ssl'`, usa `ssl_enabled => true` (ya está).
- Si hay error de autenticación, revisa el Secret `elastic-credentials-ga110`.
- Si el pipeline no ve el fichero, comprueba que el pod está en el nodo donde se
  escribió el log (`kubectl get pod -o wide`) y que el `hostPath` tiene líneas.

### La alerta no se activa

- ¿La regla consulta `logstash-*` y hay documentos? Compruébalo en Dev Tools:
  ```http
  GET logstash-*/_count
  ```
- ¿El umbral es alcanzable? Con `ab -n 10000` sí, pero Logstash puede tardar.
  Espera 2-3 minutos o baja el umbral a 500.
- ¿La regla está **Enabled** y el intervalo es 1 minuto?

### El correo no llega

- Prueba el conector `Elastic-Cloud-SMTP` (o una regla temporal `count() > 0`).
- Mira spam / correo no deseado.
- El servicio de correo de Elastic Cloud permite 500 correos/15 min y no
  personaliza el remitente; algunos dominios lo filtran. Alternativa: cambia el
  destinatario a otro buzón (Gmail) solo para la demo.

### El `access.log` está vacío en el nodo

- El pod debe estar `Running` y haber recibido peticiones.
- Comprueba dentro del pod: `kubectl exec deploy/apache-ga110 -c apache -- tail -5 /var/log/apache2/access.log`.
- Si el pod se movió de nodo, el fichero del nodo antiguo ya no se actualiza;
  genera tráfico otra vez y mira el nodo actual (`kubectl get pod -o wide`).

---

## 11. Desviaciones del enunciado (y por qué)

| Enunciado | Implementado | Motivo |
|---|---|---|
| Suscripción a Elastic Cloud desde **GCP Marketplace** | Registro directo en <https://cloud.elastic.co> (trial 14 días) | Marketplace rechaza las cuentas de facturación «solo crédito» (sin método de pago) y los créditos no cubren Marketplace. El trial directo es 0 €, sin tarjeta, y el deployment es idéntico. |
| 5 MVs `e2-micro` o similar, 10 GB | 5 × `e2-small`, 16 GB | `e2-micro` (1 GB) no soporta los DaemonSets de GKE; GKE rechaza discos < 16 GB. La propia frase «o similar» lo ampara. |
| `LoadBalancer` implícito para el servicio web | `NodePort` 30080 | Evita IP pública y reglas de forwarding facturables; se prueba desde la VPC. |
| `output { elasticsearch { host => [URL] } }` | `hosts` + `user`/`password` + TLS | Elastic Cloud exige autenticación y HTTPS; `host` no existe en el plugin. |
| Logstash «en el clúster» | Sidecar del pod Apache | Garantiza acceso al mismo `hostPath` sin volúmenes compartidos entre pods. |
| Versión de la pila | 8.19.26 (Elasticsearch, Filebeat y Logstash) | Debe coincidir en los tres; es la última 8.19.x. |
| Servicio del apartado 10 | System logs con Elastic Agent | Es una de las opciones que el enunciado permite («por ejemplo … System logs»). |
| Región «más barata» | `us-central1` | Es una de las tres regiones con `e2-micro` en free tier y la misma que Elastic Cloud. |

---

## 12. Chuleta de respuestas para el vídeo

| Vídeo | Pregunta | Respuesta corta |
|---|---|---|
| **V1** | ¿Qué configuración adicional si no hay datos en Discover? | Crear un **data view** (index pattern) que apunte a los índices; sin él Discover no consulta nada. |
| **V1** | ¿Qué muestra Sample web logs y qué servidor monitoriza? | 14.074 logs de acceso web simulados (IP, URL, código HTTP, bytes, user-agent, geo…). Monitoriza el **sitio web de Elastic** (`www.elastic.co`). |
| **V2** | Mostrar inventario, variables y playbook | `cat inventory.ini`, `cat group_vars/*.yml`, `cat filebeat.yml`; `systemctl status filebeat` en los nodos. |
| **V2** | Peticiones y aparición en Kibana | `curl`/`ab` al NodePort; Discover con `filebeat-*`. |
| **V2** | Modificación del playbook | Versión en `group_vars/web.yml`, plantilla Jinja2 y handler con `filebeat test config`. |
| **V2** | Ejecución tras la modificación | `ansible-playbook` → handler `Config OK` → reinicio → logs siguen llegando. |
| **V3** | Ruta del `access.log` | **`/var/log/apache2/access.log`** |
| **V3** | Formato del índice nuevo en `_cat/indices` | **`logstash-YYYY.MM.dd`** (p. ej. `logstash-2026.12.11`) |
| **V3** | ¿Referencias a los logs del servidor web en Kibana? | Sí: data view `logstash-*`, documentos con `clientip`, `request`, `response`, `agent`; también `filebeat-*`. |
| **V3** | ¿Qué servicio probaste en el 10 y qué configuración? | **System logs** con Elastic Agent: política en Fleet + integración System + enrolamiento del agente en `terraform-ga110`. |
| **V4** | ¿Cómo configuraste la alerta DoS? | Regla *Elasticsearch query* sobre `logstash-*`, `count() > 1000` en 5 min agrupado por `clientip`, cada minuto, acción Email con `Elastic-Cloud-SMTP`. |
| **V4** | ¿Pasos de la prueba DoS? | `ulimit -n 8192`, `ab -n 10000 -c 500 http://<nodo>:30080/` desde `terraform-ga110`, esperar 1-3 min, ver regla *Active* y correo en `ga110@inlumine.ual.es`. |
