---
title: Guía Práctica 6 ARSO — Redes personalizadas y autoescalado en GCP
tags:
  - arso
  - gcp
  - practica
  - guia
tipo: procedimiento
created: 2026-11-06
updated: 2026-11-06
---

# Práctica 6 — Redes personalizadas y autoescalado en GCP

Guía de ejecución **desde la consola web** de Google Cloud, con los pasos de terminal
indicados aparte. No ejecutes nada hasta haber leído el apartado de costes: la práctica se
hace en **4 bloques** y cada bloque se termina y se limpia o se apaga.

> **Convenio de nombres.** El enunciado exige sustituir `login` por tu login de la UAL.
> Aquí `login = ga110`, así que todo recurso acaba en `-ga110`. Los **tags** de red
> (`allow-defaults`, `http-server`, `https-server`) se dejan **literales**, porque el
> enunciado los nombra así.

## Índice

- [0. Cómo usar esta guía](#0-cómo-usar-esta-guía)
- [1. Datos del entorno](#1-datos-del-entorno)
- [2. Coste: qué cuesta y cómo minimizarlo](#2-coste-qué-cuesta-y-cómo-minimizarlo)
- [3. Bloque 0 — Preparación](#3-bloque-0--preparación)
- [4. Bloque 1 — Redes por defecto, automáticas y personalizadas](#4-bloque-1--redes-por-defecto-automáticas-y-personalizadas)
- [5. Bloque 2 — Seguridad y conectividad entre redes](#5-bloque-2--seguridad-y-conectividad-entre-redes)
- [6. Bloque 3 — Servidor web, imagen, clúster y autoescalado](#6-bloque-3--servidor-web-imagen-clúster-y-autoescalado)
- [7. Bloque 4 — Limpieza manual y verificación](#7-bloque-4--limpieza-manual-y-verificación)
- [8. Guiones de vídeo](#8-guiones-de-vídeo)
- [9. Anexo A — Gotchas](#9-anexo-a--gotchas)
- [10. Anexo B — Respuestas cortas a las preguntas](#10-anexo-b--respuestas-cortas-a-las-preguntas)
- [11. Anexo C — Checklist de recursos](#11-anexo-c--checklist-de-recursos)

---

## 0. Cómo usar esta guía

1. **Lee entero el bloque antes de tocar la consola.** Casi todos los fallos vienen de
   hacer los pasos en otro orden (sobre todo en el Bloque 3).
2. **Un bloque = una sesión.** Al terminar el bloque 1 y el 2, apaga las MVs; al terminar
   el 3, bórralo todo (Bloque 4).
3. **Graba el vídeo del bloque mientras lo haces** (es más creíble y te ahorra repetir).
   Los guiones están en el [apartado 8](#8-guiones-de-vídeo).
4. Los comandos de terminal van marcados con 💻. Todo lo demás es consola web.

---

## 1. Datos del entorno

| Dato | Valor |
|---|---|
| Cuenta | `ga110@inlumine.ual.es` |
| Proyecto | `stunning-hull-435611-a1` |
| `login` | `ga110` |
| Región/zona por defecto en `gcloud` | `us-central1` / la que uses (`-a`, `-c`…) — **apunta la real** |
| Zona del bloque web (elección libre) | `us-central1` (cualquier zona) |
| Regiones fijadas por el enunciado | `us-east1` y `us-west1` |
| Profesor (compartir proyecto) | `jsanjuan@ual.es` — rol **Propietario** |

### 1.1. Nombres de recursos

| Recurso | Nombre |
|---|---|
| Clave asimétrica | `ga110-ssh-key` (`~/.ssh/ga110-ssh-key`) |
| MV servidor web seguro (red por defecto) | `servidor-ga110` |
| Red automática | `net-ga110` |
| Red personalizada | `net2-ga110` |
| Subredes de `net2-ga110` | `subnet2-1a-ga110` (192.168.5.0/24, us-east1), `subnet2-1b-ga110` (192.168.3.0/24, us-east1), `subnet2-2-ga110` (192.168.7.0/24, us-west1) |
| MVs de pruebas | `mv1-ga110` … `mv5-ga110` |
| Regla de firewall | `permitir-ssh-icmp-ga110` (tag destino `allow-defaults`) |
| Regla temporal de administración | `admin-ssh-ga110` (tag `admin-ssh`) |
| MV servidor web (bloque 3) | `servidorweb-ga110` |
| Imagen | `imagen-servidorweb-ga110` |
| Plantilla de instancia | `plantilla-servidorweb-ga110` |
| Grupo de instancias | `clusterweb-ga110` |
| Balanceador | `balanceador-ga110`, frontend `servidorweb-ga110-frontend`, backend `servidorweb-ga110-backend` |
| Comprobación de estado | `webserver-comp-estado-ga110` |
| IP estática del LB | `ip-lb-ga110` |
| MV de pruebas de carga | `prueba-carga-ga110` |

### 1.2. Mapa de red que vas a construir

```
                        Internet
                            │
        ┌───────────────────┼────────────────────┐
        │                   │                    │
   [default VPC]      [net-ga110]         [net2-ga110]
   10.128.0.0/9       auto (10.142/20     192.168.5.0/24  (us-east1)
   servidor-ga110      en us-east1)        192.168.3.0/24  (us-east1)
   mv1-ga110          mv2-ga110            192.168.7.0/24  (us-west1)
   servidorweb-ga110                        mv3-ga110 (us-east1-b)
   clusterweb-ga110                         mv4-ga110 (us-east1-c)
   prueba-carga-ga110                       mv5-ga110 (us-west1-a)
```

**Idea clave del apartado:** son **tres VPC independientes**. En GCP **no hay
conectividad entre VPCs** si no configuras *VPC peering* o un router/NAT. Por eso todas
las pruebas entre redes distintas se hacen **por IP externa**; el DNS interno y las IP
internas solo funcionan **dentro de la misma VPC**.

---

## 2. Coste: qué cuesta y cómo minimizarlo

### 2.1. Precios de referencia (aproximados, verifica en la calculadora de GCP)

| Recurso | Precio | Nota |
|---|---|---|
| `e2-micro` | ≈ 0,0084 $/h (≈ 6,1 $/mes) | Igual en `us-central1`, `us-east1`, `us-west1` |
| `e2-micro` *spot* | ≈ 0,0025 $/h | **No lo usamos**: puede ser arrebatada en mitad de la demo |
| Disco `pd-standard` | 0,04 $/GB-mes | Elige **estándar**, no "equilibrado" (0,10 $/GB) |
| Disco `pd-balanced` | 0,10 $/GB-mes | Evítalo |
| IP externa efímera | 0 $ mientras está asignada | Se pierde al apagar la MV |
| IP estática **sin usar** | 0,004 $/h | Bórrala si no está atada |
| **Forwarding rule del LB** | **0,025 $/h (≈ 18 $/mes)** | Lo más caro: se crea y se borra el mismo día |
| Egreso inter-región (US) | 0,01 $/GB | Los `ping` y el `ab` no llegan ni a 1 GB |
| VPC y subredes | 0 $ | Crear redes no cuesta nada |

### 2.2. Free Tier (lo que realmente te ahorra dinero)

- **744 h/mes de `e2-micro` en total**, sumando las tres regiones
  (`us-central1`, `us-east1`, `us-west1`). No es "una MV gratis por región": es un
  **banco de horas**. Con 5 MVs encendidas 24/7 se agota en ~6 días.
- **30 GB-mes de disco estándar**. Cinco discos de 10 GB = 50 GB → 20 GB de exceso
  (≈ 0,80 $/mes si los dejas un mes entero).
- **1 GB/mes de egreso** desde Norteamérica.
- Durante el *Free Trial* de 300 $/90 días **no se pueden pedir aumentos de cuota**.

### 2.3. Reglas de oro (aplícalas en cada bloque)

1. `e2-micro` **siempre**; disco **estándar de 10 GB**.
2. IP **efímera** en todas las MVs. No reserves estáticas salvo la del balanceador.
3. **Cero snapshots**, cero Cloud NAT, cero backups automáticos.
4. **Apaga las MVs** al terminar cada sesión (`Compute Engine → Instancias → Detener`).
   Ojo: al apagar, la IP efímera cambia → si estás a mitad del bloque 2, no apagues.
5. El **balanceador se crea y se borra en la misma sesión** (es lo único caro por hora).
6. En cuanto exista `imagen-servidorweb-ga110`, **borra el disco** del que salió.
7. Al acabar: **borrado total** (Bloque 4) y revisa Facturación al día siguiente.
8. Crea una **alerta de presupuesto** de 1 € y otra de 5 € (no corta el gasto, pero avisa).

### 2.4. Presupuesto estimado de la práctica

| Bloque | Consumo | Coste |
|---|---|---|
| 1 + 2 (redes y seguridad) | 5 MVs × ~4 h = 20 VM-h + 50 GB disco | ~0 € (cabe en las 744 h) |
| 3 (web, LB, autoscaling) | ~3 VM-h + LB 2 h | ~0,06 € |
| Discos olvidados un mes | 20 GB de exceso | ~0,80 € |
| **Total si limpias bien** | | **< 1 €** |

---

## 3. Bloque 0 — Preparación

**Duración:** 15-20 min. **Coste:** 0 €.

### 3.1. Comprobar crédito y facturación

1. Consola → menú ☰ → **Facturación** → *Información general*.
2. Verifica: cuenta **Free Trial** (o de pago), **crédito restante** y **días**.
   - Si el trial ha caducado, **todo se cobra a la tarjeta**: tenlo en cuenta.
3. **Presupuestos y alertas** → *Crear presupuesto*:
   - Nombre: `presupuesto-arso`
   - Ámbito: proyecto `stunning-hull-435611-a1`
   - Importe: **1 €** → alerta al 50 %, 90 % y 100 %.
   - Repite con **5 €** si quieres un segundo aviso.

### 3.2. Compartir el proyecto con el profesor

1. **IAM y administración** → *IAM* → **Conceder acceso**.
2. Principal: `jsanjuan@ual.es` → rol **Propietario** (*Owner*) → *Guardar*.

### 3.3. Revisar cuotas (importante)

1. **IAM y administración** → *Cuotas y límites del sistema*.
2. Filtra por:
   - `CPUs (all regions)` → debe haber ≥ 10.
   - `CPUs` en `us-east1` → necesitas 4 MVs (≈ 1 vCPU con e2-micro) + margen.
   - `CPUs` en `us-west1` → 1 MV.
3. Si falta cuota: **durante el Free Trial no se puede pedir aumento**. Soluciones:
   repartir MVs entre zonas/regiones no sirve (la cuota es por región), así que
   reduce el número de MVs simultáneas o espera a tener cuenta de pago.

### 3.4. Inventario y borrado de restos de P4/P5

El proyecto viene de prácticas anteriores y **cualquier recurso vivo sigue facturando**.
Revisa **todas** estas páginas y borra lo que no necesites (en este orden):

| # | Página de la consola | Qué buscar |
|---|---|---|
| 1 | Compute Engine → **Instancias de VM** (sin filtro de zona) | MVs de P4/P5 encendidas |
| 2 | Compute Engine → **Grupos de instancias** | MIGs huérfanos |
| 3 | Compute Engine → **Plantillas de instancias** | Plantillas viejas |
| 4 | Compute Engine → **Discos** | Discos sueltos (¡facturan aunque la MV esté borrada!) |
| 5 | Compute Engine → **Imágenes** | Imágenes viejas |
| 6 | Compute Engine → **Snapshots** | Snapshots (0,026 $/GB-mes cada uno) |
| 7 | Red de VPC → **Direcciones IP** | IPs estáticas **sin usar** |
| 8 | Red de VPC → **Reglas de firewall** | Reglas sueltas |
| 9 | Red de VPC → **Redes VPC** | Redes personalizadas viejas |
| 10 | Servicios de red → **Balanceo de cargas** | Forwarding rules (¡0,025 $/h!) |
| 11 | Servicios de red → **Cloud NAT** | NATs (cuestan por hora) |
| 12 | Servicios de red → **Routers** | Routers de P5 |

> **No borres la red `default`**: la necesitas en el bloque 1 y no cuesta dinero.
> **No borres** nada que sepas que el profesor aún tiene que corregir de P5.

💻 *Opcional (solo lectura)*: si prefieres una lista rápida, en tu terminal:

```bash
gcloud auth login
gcloud config set project stunning-hull-435611-a1
gcloud compute instances list
gcloud compute disks list --filter="-users:*"
gcloud compute addresses list --filter="status=RESERVED"
```

### 3.5. Clave SSH `ga110-ssh-key` (💻 terminal)

El enunciado pide una MV con *"acceso por SSH utilizando un fichero de clave asimétrica
denominado `login-ssh-key`"*, y las normas generales obligan a sustituir `login` por tu
login → el fichero se llama **`ga110-ssh-key`**.

> **No uses el botón SSH de la consola para esto.** Ese botón genera sus propias claves
> gestionadas por Google y no cumple el requisito de "fichero de clave denominado…".
> Úsalo solo como comprobación rápida, nunca como entrega.

#### 3.5.1. Comprobar que tienes OpenSSH

```bash
ssh -V
which ssh-keygen
```

Esperado: `OpenSSH_9.x` o superior en Arch. Si no aparece, `sudo pacman -S openssh`.

#### 3.5.2. Generar el par de claves

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -C "ga110@ual" -f ~/.ssh/ga110-ssh-key -N ""
```

Qué hace **cada** parámetro:

| Parámetro | Significado | Por qué ese valor |
|---|---|---|
| `-t ed25519` | Tipo de clave: curva Ed25519 | Moderna, corta y rápida; GCP la soporta (`ssh-ed25519`) |
| `-C "ga110@ual"` | **Comentario** que se añade al final de la clave pública | Sirve para identificarla en tu `~/.ssh`. **No crea ningún usuario** |
| `-f ~/.ssh/ga110-ssh-key` | Ruta del fichero | Cumple la norma de nombres con tu login |
| `-N ""` | Passphrase vacía | Evita que te pida contraseña en cada conexión (laboratorio) |

Salida esperada (los valores son aleatorios):

```text
Generating public/private ed25519 key pair.
Your identification has been saved in /home/laflame/.ssh/ga110-ssh-key
Your public key has been saved in /home/laflame/.ssh/ga110-ssh-key.pub
The key fingerprint is:
SHA256:9xY...  ga110@ual
The key's randomart image is:
+--[ED25519 256]--+
...
```

Se crean **dos** ficheros:

```bash
ls -l ~/.ssh/ga110-ssh-key*
# -rw-------  1 laflame laflame  411 ... ga110-ssh-key      ← PRIVADA (nunca sale de aquí)
# -rw-r--r--  1 laflame laflame  103 ... ga110-ssh-key.pub  ← PÚBLICA (esta se pega en GCP)
```

> **¿Y si prefieres RSA?** También vale (el enunciado no impone algoritmo). En ese caso,
> el mismo comando con `-t rsa -b 3072`. Usa **una u otra**, no generes las dos: si tienes
> las dos claves en `~/.ssh` acabarás conectando con la que no es.

#### 3.5.3. Ver la clave pública (lo que vas a pegar)

```bash
cat ~/.ssh/ga110-ssh-key.pub
```

Salida (una sola línea):

```text
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILg6UtHDNyMNAh0GjaytsJdrUxjtLy3APXqZfNZhvCeT ga110@ual
└────┬────┘ └──────────────────────────┬─────────────────────────────────────┘ └───┬───┘
   tipo                        clave (base64, ~68 caracteres)                  comentario
```

- **Tipo + clave** = lo que GCP necesita.
- **Comentario** (`ga110@ual`) = decorativo. **En GCP lo vas a sustituir por el usuario.**

Comprueba la huella (útil para verificar que has pegado la clave correcta):

```bash
ssh-keygen -lf ~/.ssh/ga110-ssh-key.pub
# 256 SHA256:9xY... ga110@ual (ED25519)
```

#### 3.5.4. Reglas de seguridad de la clave

1. **La privada no se sube a ningún sitio**: ni a GCP, ni al vault, ni a git, ni al chat.
   Solo se pega la `.pub`.
2. Permisos: `chmod 600 ~/.ssh/ga110-ssh-key` (OpenSSH ignora claves privadas con permisos
   laxos → `WARNING: UNPROTECTED PRIVATE KEY FILE`).
3. No reutilices tu clave de GitHub: esta es desechable y solo para la práctica.
4. La clave privada **se puede perder** sin problema: se genera otra y se sustituye la
   pública en GCP. Lo que no se puede es recuperarla.

#### 3.5.5. Opcional: no tener que escribir `-i` cada vez

**Opción A — `ssh-agent`** (una vez por sesión de terminal; después vale `ssh ga110@IP`):

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/ga110-ssh-key
ssh-add -l          # debe listar la huella de tu clave
```

**Opción B — un alias de shell** (útil porque las IPs cambian y un `HostName` fijo en
`~/.ssh/config` te dejaría apuntando a una IP muerta). Añade a tu `~/.zshrc`:

```bash
alias ssh-ga110='ssh -i ~/.ssh/ga110-ssh-key -o IdentitiesOnly=yes ga110@'
```

Y luego: `ssh-ga110 34.123.4.5`.

> **No uses `~/.ssh/config` con `HostName`**: las IPs externas son efímeras y cambian al
> apagar/encender las MVs.

En la práctica, lo más simple es `ssh -i ~/.ssh/ga110-ssh-key ga110@IP`, que es lo que se
usa en toda esta guía.

---

## 4. Bloque 1 — Redes por defecto, automáticas y personalizadas

**Apartados 1-4 del enunciado.** **Duración:** 60-75 min. **Coste:** ~0 €
(1 MV encendida ~1 h).

### 4.1. Paso 1 — `servidor-ga110` en la red por defecto

**Consola → Compute Engine → Instancias de VM → Crear instancia.**

| Campo | Valor |
|---|---|
| Nombre | `servidor-ga110` |
| Región / zona | `us-central1` / la que te proponga la consola (p. ej. `us-central1-a` o `us-central1-c`) |
| Serie / tipo | **E2** / **e2-micro** |
| Disco de arranque | **Ubuntu 24.04 LTS**, tipo **Disco persistente estándar**, tamaño **10 GB** |
| Identidad | Cuenta de servicio predeterminada de Compute Engine (vale) |
| Firewall | **Permitir tráfico HTTP** ✅ y **HTTPS** ✅ (crea las reglas `default-allow-http/https`) |
| Red | `default` |
| Subred | `default` |
| IP externa | **Efímera** |

> ⚠️ **Apunta la zona real.** La consola recuerda la última zona que usaste y puede crearte
> la MV en `us-central1-c` aunque tú pensaras en `-a`. Cualquiera de las dos vale (misma
> tarifa, elegible para el Free Tier), pero **todas** las órdenes `gcloud` deben usar la zona
> real o fallarán con `The resource ... was not found`:
>
> ```bash
> gcloud compute instances list --format="table(name,zone,machineType,status)"
> ```
>
> Si te sale `us-central1-c`, usa `--zone=us-central1-c` en los comandos de esta guía (o fija
> el valor por defecto con `gcloud config set compute/zone us-central1-c`). No borres ni
> recrees la MV solo por la zona.

#### 4.1.1. Antes de crear la MV: OS Login debe estar desactivado

En el formulario de creación, abre **Seguridad → Gestionar acceso** y comprueba:

| Casilla | Estado | Por qué |
|---|---|---|
| **Controlar el acceso a la VM mediante permisos de IAM** (OS Login) | **DESMARCADA** | Si está marcada, el *guest agent* **ignora las claves de los metadatos** y tu `ssh -i` fallará siempre |
| **Bloquear claves SSH de todo el proyecto** | **DESMARCADA** | Si está marcada, la MV ignora la clave que vamos a poner a nivel de proyecto |

> Si el proyecto tiene OS Login forzado por política de la organización, no podrás
> desmarcarlo: en ese caso tendrías que usar OS Login (`gcloud compute ssh`) y el usuario
> sería tu identidad de Google (`ext_...`), no `ga110`. En un proyecto personal de prácticas
> no suele estar forzado.

**Comprobación posterior (importante): los metadatos de la instancia pisan a los del proyecto.**

Si ya has creado la MV y quieres asegurarte, no basta con mirar el proyecto: mira la
instancia. Si aparece `enable-oslogin=TRUE`, el agente **ignora tu clave** aunque el proyecto
diga `FALSE`.

```bash
# ¿Qué dice la instancia? (sustituye <ZONA> por la real, p. ej. us-central1-c)
gcloud compute instances describe servidor-ga110 --zone=<ZONA> \
  --format='value(metadata.items)'
```

- No aparece `enable-oslogin` → nada que hacer.
- Aparece `{'key': 'enable-oslogin', 'value': 'TRUE'}` → desactívalo **en la instancia**
  (esto tiene prioridad sobre el proyecto y no requiere reiniciar):

```bash
gcloud compute instances add-metadata servidor-ga110 --zone=<ZONA> \
  --metadata enable-oslogin=FALSE
```

> `add-metadata` **fusiona** las claves del mapa de metadatos; `set-metadata` lo
> **reemplaza**. Usa siempre `add-metadata` en la instancia para no borrar otras entradas.

#### 4.1.2. Añadir la clave pública al proyecto (una sola vez)

La clave se guarda en los **metadatos del proyecto**, así que sirve para **todas** las MVs
del proyecto (incluidas las de `net-ga110` y `net2-ga110`); lo que cambia entre redes es el
**firewall**, no la clave.

**Formato: OJO, cambia según dónde la pegues.**

| Dónde | Formato | Ejemplo |
|---|---|---|
| **Consola web** (Metadatos → Claves SSH) | `CLAVE USUARIO` (usuario **al final**) | `ssh-ed25519 AAAAC3Nza... ga110` |
| `gcloud` / API (`ssh-keys`) | `USUARIO:CLAVE` (usuario **delante y con dos puntos**) | `ga110:ssh-ed25519 AAAAC3Nza...` |

**Pasos en la consola:**

1. **Compute Engine → Metadatos** → pestaña **Claves SSH**.
2. **Editar** → **Añadir elemento**.
3. En el campo de la clave, pega la línea **cambiando el final**:

   ```text
   ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILg6UtHDNyMNAh0GjaytsJdrUxjtLy3APXqZfNZhvCeT ga110
   ```

   - Se pega el **tipo + la clave** de `ga110-ssh-key.pub`.
   - Se **quita** el comentario `ga110@ual` y se pone **`ga110`** al final.
   - **No** pongas `ga110:ssh-ed25519...` en la consola: ese es el formato de `gcloud`, y
     la consola puede rechazarlo o crear un usuario inválido.
4. **Guardar**.
5. Espera **1-2 minutos**: el *guest agent* de cada MV lee los metadatos periódicamente y
   crea el usuario `ga110` con la clave en `~/.ssh/authorized_keys` y permisos de `sudo`.

**Alternativa por terminal (equivalente):**

```bash
printf 'ga110:%s\n' "$(cat ~/.ssh/ga110-ssh-key.pub)" > /tmp/ga110-ssh-keys.txt
gcloud compute project-info add-metadata \
  --metadata-from-file=ssh-keys=/tmp/ga110-ssh-keys.txt
```

> ⚠️ `add-metadata` **sustituye** el valor completo de `ssh-keys`. Si el proyecto ya tenía
> claves, inclúyelas también en el fichero (una por línea, formato `usuario:clave`).

**Desactivar OS Login a nivel de proyecto** (si lo tienes activo):

```bash
gcloud compute project-info add-metadata --metadata enable-oslogin=FALSE
```

> El aviso `WARNING: Your project is using global DNS...` es **inocuo**: no afecta a la
> práctica y no hay que hacer nada.
>
> Este valor es el **del proyecto**. Si la instancia tiene `enable-oslogin=TRUE` en sus
> propios metadatos, **gana la instancia** y tu clave se ignora → compruébalo en 4.1.1.

#### 4.1.3. Comprobar el firewall antes de conectar (el error nº 1)

La red `default` **trae** una regla `default-allow-ssh`, pero **su origen puede no ser
`0.0.0.0/0`**: si en una práctica anterior la restringiste a tu IP de entonces, hoy no
entrarás y verás `Connection timed out` (ni siquiera se llega a negociar la clave).

**Compruébalo siempre antes de culpar a la clave:**

```bash
gcloud compute firewall-rules describe default-allow-ssh --format="value(sourceRanges)"
```

| Salida | Qué significa | Qué hacer |
|---|---|---|
| `0.0.0.0/0` | Abierta a todo Internet | Nada, pasa al 4.1.4 |
| Una IP suelta tipo `34.169.192.124/32` | Restringida a una IP antigua | Actualízala a tu IP actual |

**Arreglo (solo tu IP actual):**

```bash
curl -s ifconfig.me; echo        # tu IP pública
gcloud compute firewall-rules update default-allow-ssh \
  --source-ranges="$(curl -s ifconfig.me)/32"
```

**Arreglo en consola:** Red de VPC → Reglas de firewall → `default-allow-ssh` → **Editar** →
*Rangos de IPv4 de origen* → `0.0.0.0/0` (laboratorio) o tu IP `/32` → **Guardar**.

**Comprobar que el puerto responde** (no hace falta `nc`, que en Arch no viene instalado):

```bash
timeout 5 bash -c 'exec 3<>/dev/tcp/<IP_EXTERNA>/22 && echo "22/TCP ABIERTO"'
```

- `22/TCP ABIERTO` → adelante.
- Silencio hasta el timeout → la regla no se aplicó, la IP externa cambió o hay otra regla
  de denegación con menos prioridad.

> Si quieres `nc`: `sudo pacman -S openbsd-netcat`.
> Si tu IP pública cambia a menudo (móvil, residencia), repite el `update` cada vez.
> Esta misma regla `/32` te volverá a bloquear en `net-ga110`, `net2-ga110` y
> `admin-ssh-ga110`: revisa siempre el **origen** antes de concluir "el SSH no funciona".

#### 4.1.4. Conectar y verificar

```bash
ssh -o ConnectTimeout=8 -i ~/.ssh/ga110-ssh-key ga110@<IP_EXTERNA_servidor-ga110>
```

- La primera vez pregunta por la huella del host: escribe `yes`.
- Si tu `gcloud` está caducado (`Reauthentication failed`), ejecuta `gcloud auth login`
  antes de usar cualquier comando `gcloud`.

Dentro de la MV, comprueba que eres **tú** y que tienes `sudo`:

```bash
whoami                  # ga110
id                      # incluye el grupo google-sudoers
sudo -n true && echo "sudo OK"
hostname                # servidor-ga110
ip -4 a                 # IP interna de la subred default
```

> **Por qué funciona el SSH aquí:** la red `default` trae `default-allow-ssh` aplicada a
> **todas** las instancias. Pero comprueba su origen (4.1.3): por defecto es `0.0.0.0/0`,
> y en un proyecto reutilizado puede estar restringido.

#### 4.1.5. Si no entra: diagnóstico en 10 segundos

Primero, mira **qué** está pasando:

```bash
ssh -v -i ~/.ssh/ga110-ssh-key ga110@<IP> 2>&1 | grep -iE "offering|authenticated|denied|timed out"
```

| Síntoma | Causa | Solución |
|---|---|---|
| `Permission denied (publickey)` | La clave no está en la MV, el usuario no coincide o OS Login está activo | Revisa el formato (`... ga110` al final), espera 2 min, comprueba OS Login |
| `Connection timed out` | Firewall: el 22 no está abierto para **tu IP** actual | `gcloud compute firewall-rules describe default-allow-ssh --format="value(sourceRanges)"` → actualízalo (4.1.3) |
| `WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED` | La IP efímera se ha reutilizado en otra MV | `ssh-keygen -R <IP>` y vuelve a conectar |
| `Too many authentication failures` | El agente ofrece muchas claves antes de la buena | Añade `-o IdentitiesOnly=yes` |
| `WARNING: UNPROTECTED PRIVATE KEY FILE` | Permisos del fichero | `chmod 600 ~/.ssh/ga110-ssh-key` |
| `Connection refused` | `sshd` caído (raro en imágenes de Google) | Reinicia la MV o usa el botón SSH de la consola |
| Entra pero soy otro usuario (`ext_...`) | OS Login activo | Desactívalo en el proyecto **y en la instancia** (4.1.1) |
| `gcloud compute ssh` dice `The resource ... was not found` | Zona equivocada o nombre mal escrito | `gcloud compute instances list` y usa `--zone=<la real>`; el nombre es `servidor-ga110`, no `servidor-login` |

> **Truco:** el botón **SSH** de la fila de la instancia siempre funciona (usa claves
> gestionadas por Google). Úsalo para entrar y comprobar `~/.ssh/authorized_keys` y
> `/var/log/auth.log` si la clave propia no entra.

### 4.2. Paso 2 — Rutas de la red por defecto

**Consola → Red de VPC → Rutas.**

1. Filtra por red `default`.
2. Verás dos familias de rutas:
   - **Ruta por defecto**: destino `0.0.0.0/0`, siguiente salto
     `default-internet-gateway`, prioridad 1000. Es **global** (no por subred).
   - **Rutas de subred**: una por cada subred de la red (en modo automático hay una
     por región, ~40). Su siguiente salto es la propia VPC / puerta de enlace de la red.
3. Abre la ruta `0.0.0.0/0` y mira los detalles: *prioridad*, *siguiente salto*,
   *estado* (`Aplicada`).

**Experimento (hazlo en el vídeo, es la pregunta del enunciado):** no borres la ruta
todavía; primero explica qué pasaría y, si quieres demostrarlo, hazlo así:

```bash
# desde servidor-ga110, con la ruta en su sitio
ping -c 3 8.8.8.8
curl -s -o /dev/null -w "%{http_code}\n" http://example.com
```

Si la borras desde *Rutas → Borrar*: `ping 8.8.8.8` y `apt update` **fallan** (no hay
salida a Internet), pero **el SSH entrante sigue funcionando** (la IP externa es 1:1 NAT y
el tráfico de retorno usa el mismo camino). GCP puede **recrear** la ruta tras
reiniciar la instancia; si no, se vuelve a crear a mano (destino `0.0.0.0/0`,
siguiente salto `default-internet-gateway`).

**`ping` y `traceroute` (💻 desde la MV):**

```bash
sudo apt update && sudo apt install -y traceroute
ping -c 4 8.8.8.8
sudo traceroute -I 8.8.8.8
ip route
```

- `ip route` muestra `default via 10.x.x.1 dev ens4` → **primer salto: la puerta de
  enlace de la subred**.
- `traceroute` muestra ese primer salto y luego direcciones de Google (borde/backbone).
  **No verás tu ISP**: sales por la red de Google, no por tu casa.

### 4.3. Paso 3 — Red automática `net-ga110` (con las 4 reglas)

**Consola → Red de VPC → Redes VPC → Crear red de VPC.**

| Campo | Valor |
|---|---|
| Nombre | `net-ga110` |
| Modo de subred | **Automático** |
| Reglas de firewall | Marca las **4 por defecto**: `default-allow-icmp`, `default-allow-internal`, `default-allow-ssh`, `default-allow-rdp` |
| Rango dinámico | Déjalo por defecto (`10.128.0.0/9`) |

Al aceptar, GCP crea **una subred por región** (se llama `net-ga110` en todas) y sus
rutas asociadas. Comprueba en **Red de VPC → Rutas**, filtro `net-ga110`: verás ~40 rutas
de subred **+ 1 ruta 0.0.0.0/0**.

> Si tu consola no ofrece marcar las 4 reglas al crear la red, créala y luego ve a
> **Reglas de firewall → Crear** replicando las de `default`, cambiando la red.
>
> Las reglas que crees aquí nacen con origen `0.0.0.0/0`. **Comprueba el origen** igual que
> en `default` (4.1.3): una regla `default-allow-ssh` restringida a una IP antigua es la
> causa más común de `Connection timed out`.

### 4.4. Paso 4 — Red personalizada `net2-ga110` (3 subredes)

**Red de VPC → Crear red de VPC.**

| Campo | Valor |
|---|---|
| Nombre | `net2-ga110` |
| Modo de subred | **Personalizado** |
| Reglas de firewall | **Ninguna** (la crearemos en el bloque 2) |

Añade las tres subredes (**Añadir subred**):

| Nombre | Región | Rango IPv4 | Notas |
|---|---|---|---|
| `subnet2-1a-ga110` | `us-east1` | `192.168.5.0/24` | |
| `subnet2-1b-ga110` | `us-east1` | `192.168.3.0/24` | Dos subredes en la misma región es válido |
| `subnet2-2-ga110` | `us-west1` | `192.168.7.0/24` | Región distinta: así se ve el alcance global de la VPC |

> **Comprobación:** los rangos no pueden solaparse entre sí ni con `10.128.0.0/9` de
> `default`. `192.168.x.0/24` cumple.

**Rutas:** en *Rutas*, filtro `net2-ga110`, verás **3 rutas de subred + 1 ruta 0.0.0.0/0**.
GCP crea automáticamente la ruta a Internet de cada subred: **no hay que añadir nada**.

### 4.5. Cierre del bloque 1

- Anota las IPs externas (las necesitarás en el bloque 2).
- **Apaga** `servidor-ga110` (`Detener`) o déjala si vas a seguir con el bloque 2 seguido.
- Ya tienes lo necesario para el **vídeo 1**.

---

## 5. Bloque 2 — Seguridad y conectividad entre redes

**Apartados 5-8.** **Duración:** 90-120 min. **Coste:** ~0 € (5 MVs × ~3 h = 15 VM-h,
dentro del banco de 744 h).

### 5.1. Paso 5 — Regla `permitir-ssh-icmp-ga110`

**Red de VPC → Reglas de firewall → Crear regla.**

| Campo | Valor |
|---|---|
| Nombre | `permitir-ssh-icmp-ga110` |
| Red | `net2-ga110` |
| Dirección | **Entrada** (ingress) |
| Destinos | **Tags de destino especificados** → `allow-defaults` |
| Rangos IPv4 de origen | `0.0.0.0/0` |
| Protocolos y puertos | **TCP** `22,3389` + **ICMP** (marca la casilla *Otros protocolos* → `icmp`) |
| Prioridad | 1000 |

> La regla **solo se aplica a las instancias que tengan el tag `allow-defaults`**.
> Ese es el mecanismo que se demuestra en el vídeo 2.

### 5.2. Regla temporal `admin-ssh-ga110` (para poder entrar a `mv3`)

Si no la creas, **no podrás hacer SSH a ninguna MV de `net2-ga110`** y no podrás ejecutar
las pruebas del apartado 7 desde `mv3`.

| Campo | Valor |
|---|---|
| Nombre | `admin-ssh-ga110` |
| Red | `net2-ga110` |
| Dirección | Entrada |
| Destinos | Tags de destino → `admin-ssh` |
| Origen | `0.0.0.0/0` (entorno de laboratorio) |
| Protocolos | `tcp:22` |

> **Por qué con tag y no `0.0.0.0/0` a toda la red:** si abres el 22 a todas las
> instancias, el vídeo 2 no puede demostrar que **`mv4` no admite SSH**. Con el tag
> `admin-ssh` puesto solo en `mv3`, la demostración sigue siendo válida.
>
> **Si prefieres mínimo privilegio** (solo tu IP, `curl -s ifconfig.me` → `X/32`), hazlo
> sabiendo que el **botón SSH de la consola** puede fallar: la ventana del navegador
> conecta desde un proxy de Google, no desde tu IP. En ese caso, entra siempre con
> `ssh -i ~/.ssh/ga110-ssh-key ga110@IP_EXTERNA`.
>
> **Si eliges `/32`, la regla caduca en la práctica**: cuando cambie tu IP pública (otra
> red, otro día, móvil), el 22 dejará de responder. Actualízala con
> `gcloud compute firewall-rules update admin-ssh-ga110 --source-ranges="$(curl -s ifconfig.me)/32"`.
> Si el SSH "dejó de funcionar de repente", sospecha primero de esto y no de la clave.

### 5.3. Paso 6 — Las 5 MVs

**Compute Engine → Crear instancia** (una a una). Base común:

| Campo | Valor |
|---|---|
| Tipo | **e2-micro** |
| Disco de arranque | **Ubuntu 24.04 LTS**, **estándar 10 GB** |
| IP externa | **Efímera** (imprescindible para las pruebas entre VPCs) |
| Firewall | **No** marques HTTP/HTTPS |

Particularidades:

| MV          | Red          | Subred             | Zona         | Tags de red |
| ----------- | ------------ | ------------------ | ------------ | ----------- |
| `mv1-ga110` | `default`    | `default`          | `us-east1-b` | *(ninguno)* |
| `mv2-ga110` | `net-ga110`  | `net-ga110`        | `us-east1-b` | *(ninguno)* |
| `mv3-ga110` | `net2-ga110` | `subnet2-1a-ga110` | `us-east1-b` | `admin-ssh` |
| `mv4-ga110` | `net2-ga110` | `subnet2-1b-ga110` | `us-east1-c` | *(ninguno)* |
| `mv5-ga110` | `net2-ga110` | `subnet2-2-ga110`  | `us-west1-a` | *(ninguno)* |

> **Tags al crear:** en *Opciones avanzadas → Redes → Etiquetas de red*.

Prepara las MVs (💻 por SSH a cada una, o solo a las que vayas a usar):

```bash
sudo apt update && sudo apt install -y traceroute iputils-ping
```

Anota en una tabla las **IP internas** y **externas** de las 5 (las vas a citar en el vídeo).

### 5.4. Paso 7a — Pruebas desde `mv1-ga110`

```bash
# 1) por nombre de host
ping -c 3 mv2-ga110
ping -c 3 mv3-ga110

# 2) por IP interna
ping -c 3 <IP_INTERNA_mv2>
ping -c 3 <IP_INTERNA_mv3>

# 3) por IP externa
ping -c 3 <IP_EXTERNA_mv2>
ping -c 3 <IP_EXTERNA_mv3>
```

**Resultado esperado y por qué:**

| Prueba | Resultado | Motivo |
|---|---|---|
| `ping mv2-ga110` | ❌ *Name or service not known* | El DNS interno es **por VPC**: `mv2` está en `net-ga110` |
| `ping mv3-ga110` | ❌ idem | `mv3` está en `net2-ga110` |
| `ping IP_interna_mv2` | ❌ 100 % pérdida | VPC distintas **sin peering** |
| `ping IP_interna_mv3` | ❌ 100 % pérdida | idem |
| `ping IP_externa_mv2` | ✅ | `net-ga110` trae `default-allow-icmp` (0.0.0.0/0) |
| `ping IP_externa_mv3` | ❌ | `net2-ga110` no tiene regla ICMP y `mv3` **no** tiene el tag `allow-defaults` |

**Habilitar la regla en `mv3`** (lo que pide el enunciado): añade el tag
`allow-defaults` a `mv3-ga110` (*Instancia → Editar → Etiquetas de red*), guarda, espera
1-2 min y repite:

```bash
ping -c 3 <IP_EXTERNA_mv3>   # ✅ ahora sí
```

> `mv3` queda con **dos tags**: `admin-ssh` y `allow-defaults`.

### 5.5. Paso 7b — Pruebas desde `mv3-ga110`

```bash
ping -c 3 mv4-ga110
ping -c 3 <IP_INTERNA_mv4>
ping -c 3 <IP_EXTERNA_mv4>

ping -c 3 mv5-ga110
ping -c 3 <IP_INTERNA_mv5>
ping -c 3 <IP_EXTERNA_mv5>
```

**Resultado esperado:**

| Prueba | Resultado | Motivo |
|---|---|---|
| `ping mv4-ga110` | ⚠️ El nombre **resuelve** (misma VPC) pero **100 % pérdida** | El DNS funciona; el ICMP está bloqueado: `mv4` no tiene `allow-defaults` |
| `ping IP_interna_mv4` | ❌ 100 % pérdida | Sin regla que cubra a `mv4` |
| `ping IP_externa_mv4` | ❌ 100 % pérdida | idem |
| `ping mv5-ga110` | ⚠️ Resuelve, 100 % pérdida | `mv5` tampoco tiene el tag |
| `ping IP_interna/externa_mv5` | ❌ 100 % pérdida | idem |

**SSH a `mv4`:**

```bash
ssh -i ~/.ssh/ga110-ssh-key ga110@<IP_EXTERNA_mv4>   # ❌ timeout
```

Ahora edita `permitir-ssh-icmp-ga110` → **Destinos: *Todas las instancias de la red*** →
Guardar → espera 1-2 min. Repite:

```bash
ssh -i ~/.ssh/ga110-ssh-key ga110@<IP_EXTERNA_mv4>   # ✅ entra
ping -c 3 <IP_INTERNA_mv5>                            # ✅ desde mv4
```

> Guarda una captura mental del cambio: es el argumento del vídeo (una regla, dos
> alcances distintos: *tags* vs *toda la red*).

### 5.6. Paso 8 — Aislamiento selectivo (mv1 ↔ mv2 y mv5, pero no mv3/mv4)

Requisito: desde `mv1-ga110` debe haber ping a `mv2` y a `mv5`, y **no** a `mv3` ni `mv4`.

**Configuración:**

1. Edita `permitir-ssh-icmp-ga110`:
   - Destinos: **Tags de destino especificados** → `allow-defaults`
   - Origen: **`IP_EXTERNA_mv1/32`** (una sola IP, la de `mv1`)
   - Protocolos: `icmp` (puedes dejar tcp 22/3389, no afecta)
2. Tags:
   - `mv5-ga110` → añade `allow-defaults` (para que `mv1` pueda hacer ping).
   - `mv3-ga110` → **quita** `allow-defaults` (déjale solo `admin-ssh` si quieres seguir
     entrando; si no, quítale los dos).
   - `mv4-ga110` → sin tags.
3. `mv2` no necesita nada: `net-ga110` ya tiene `default-allow-icmp` desde 0.0.0.0/0.

**Verificación desde `mv1`:**

```bash
ping -c 3 <IP_EXTERNA_mv2>   # ✅
ping -c 3 <IP_EXTERNA_mv5>   # ✅
ping -c 3 <IP_EXTERNA_mv3>   # ❌
ping -c 3 <IP_EXTERNA_mv4>   # ❌
```

> **Ojo:** por **nombre** e **IP interna** no funcionará nunca entre VPCs distintas
> (sin peering). El enunciado pide "conectividad vía ping": se hace por IP externa y se
> **justifica** en el vídeo.

### 5.7. Cierre del bloque 2

- **Apaga las 5 MVs** (o bórralas si no vas a grabar ya). Recuerda: al apagarlas cambian
  las IPs efímeras y las reglas del paso 8 dejarán de valer → **haz el vídeo antes de
  apagar**.
- Ya tienes material para los **vídeos 2 y 3**.

---

## 6. Bloque 3 — Servidor web, imagen, clúster y autoescalado

**Apartados 9-15.** **Duración:** 90-120 min. **Coste:** ~0,10 € (LB 2 h + 3 VM-h).
**Todo en `us-central1`** (cualquier zona vale: `-a`, `-b`, `-c` o `-f`; elección libre y
gratis en el Free Tier). En los comandos, usa **la zona en la que creaste cada MV**.

> **El orden importa.** El autoescalado por "uso del equilibrio de carga HTTP(S)" **no se
> puede configurar antes de que exista el backend**. Por eso: MV → imagen → plantilla →
> MIG *sin* autoescalado → LB → activar autoescalado.

### 6.1. Paso 9 — `servidorweb-ga110` (disco que se conserva)

**Compute Engine → Crear instancia.**

| Campo | Valor |
|---|---|
| Nombre | `servidorweb-ga110` |
| Zona | `us-central1-a` |
| Tipo | **e2-micro** |
| Disco de arranque | Ubuntu 24.04 LTS, **estándar 10 GB** |
| Firewall | **Permitir HTTP** ✅ y **HTTPS** ✅ |
| Red | `default` |
| IP externa | **Efímera** |

**Lo crítico:** en *Opciones avanzadas → Administración, seguridad, discos, redes, único
propietario* → **desmarca "Eliminar el disco de arranque cuando se elimine la
instancia"**. Si no lo desmarcas, al borrar la MV desaparece el disco y **no podrás crear
la imagen**.

### 6.2. Paso 10 — Apache2 + SSL autofirmado (💻 por SSH)

```bash
sudo apt update && sudo apt install -y apache2
sudo a2enmod ssl

# Certificado autofirmado (no hay dominio, así que no puede ser de una CA)
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/apache-selfsigned.key \
  -out /etc/ssl/certs/apache-selfsigned.crt \
  -subj "/C=ES/ST=Almeria/L=Almeria/O=UAL/OU=ARSO/CN=servidorweb-ga110"

sudo sed -i \
 -e 's|^\(\s*SSLCertificateFile\s*\).*|\1/etc/ssl/certs/apache-selfsigned.crt|' \
 -e 's|^\(\s*SSLCertificateKeyFile\s*\).*|\1/etc/ssl/private/apache-selfsigned.key|' \
 /etc/apache2/sites-available/default-ssl.conf

sudo a2ensite default-ssl
sudo apache2ctl configtest
sudo systemctl reload apache2
```

Verifica **dentro** y **fuera**:

```bash
curl -k -I https://localhost          # HTTP/1.1 200 OK
curl -I http://localhost              # HTTP/1.1 200 OK
```

Desde tu navegador: `http://<IP_EXTERNA_servidorweb>` y
`https://<IP_EXTERNA_servidorweb>` (aviso de certificado → *Avanzado → Continuar*).
Es lo esperado con un certificado autofirmado.

> **Si el navegador no conecta:** revisa que marcaste HTTP/HTTPS al crear la MV
> (crea `default-allow-http` y `default-allow-https` en la red `default`).

### 6.3. Paso 11 — Borrar la MV conservando el disco → crear la imagen

1. `Compute Engine → Instancias → servidorweb-ga110 → Eliminar`.
   Como desmarcaste la opción, el disco **`servidorweb-ga110`** sigue en *Discos*.
2. Comprueba en **Compute Engine → Discos**: el disco aparece **sin usuario** (no
   adjunto) y estado `Listo`.
3. **Compute Engine → Imágenes → Crear imagen**:
   - Nombre: `imagen-servidorweb-ga110`
   - Origen: **Disco** → `servidorweb-ga110`
   - Familia: déjalo vacío
4. Espera a que la imagen esté `Lista` (2-5 min).
5. **Borra el disco** `servidorweb-ga110` (ya no hace falta: la imagen es independiente).
   Ahorras ~0,40 $/mes.

### 6.4. Paso 12 — Plantilla `plantilla-servidorweb-ga110`

**Compute Engine → Plantillas de instancias → Crear plantilla.**

| Campo             | Valor                                                                     |
| ----------------- | ------------------------------------------------------------------------- |
| Nombre            | `plantilla-servidorweb-ga110`                                             |
| Tipo              | **e2-micro**                                                              |
| Disco de arranque | **Imagen personalizada** → `imagen-servidorweb-ga110`, **estándar 10 GB** |
| Red               | `default`                                                                 |
| IP externa        | **Efímera** (el enunciado pide acceder por IP externa)                    |
| Etiquetas de red  | `http-server,https-server`                                                |
| Firewall          | No hace falta marcar nada si pones los tags                               |

> Los tags son los que activan las reglas `default-allow-http`/`default-allow-https`
> (creadas en el paso 9). Verifícalo en *Reglas de firewall*: sus destinos son esos tags.

### 6.5. Paso 13 — MIG `clusterweb-ga110` (primero SIN autoescalado)

**Compute Engine → Grupos de instancias → Crear grupo de instancias.**

| Campo                   | Valor                                                                                                        |
| ----------------------- | ------------------------------------------------------------------------------------------------------------ |
| Nombre                  | `clusterweb-ga110`                                                                                           |
| Tipo                    | **Zonal** (no regional: así te aseguras una sola zona)                                                       |
| Zona                    | `us-central1-a`                                                                                              |
| Plantilla               | `plantilla-servidorweb-ga110`                                                                                |
| Nº de instancias        | **1** (mínimo 1, máximo 5)                                                                                   |
| Autoescalado            | **Desactivado** (lo activamos en 6.7)                                                                        |
| Reparación automática   | **Desactivada por ahora**: necesita la comprobación de estado, que se crea con el LB (6.6). Se activa en 6.7 |
| Política de sustitución | *Sustituir* (por defecto)                                                                                    |

> **Por qué zonal y no regional:** el enunciado exige limitar el clúster a una única zona
> para no pagar instancias mínimas en cada zona. Un MIG regional con mínimo 1 crearía
> 1 instancia **por zona** (3 en `us-central1`).

Comprueba que la instancia del MIG responde: *Instancias de VM* → copia su IP externa →
`http://IP` en el navegador.

### 6.6. Paso 14 — Balanceador `balanceador-ga110`

**Servicios de red → Balanceo de cargas → Crear balanceador de carga →
Application Load Balancer (HTTP/S) → Público (externo) → Configuración avanzada.**

El asistente pide los datos en este orden: nombre y tipo → frontend → backend (con la
comprobación de estado) → revisar.

1. **Nombre y tipo**: `balanceador-ga110`; *Application Load Balancer (HTTP/S)*,
   **público (externo)**, **global**, nivel **Premium**.
2. **Frontend**:
   - Nombre: `servidorweb-ga110-frontend`
   - Protocolo **HTTP**, puerto **80**
   - IP: **Crear dirección IP** → nombre `ip-lb-ga110`, tipo **global**
   - (Sin HTTPS: el certificado autofirmado se demuestra en la MV; un cert gestionado
     exigiría un dominio propio.)
3. **Backend**:
   - Nombre: `servidorweb-ga110-backend`
   - Tipo: **Grupo de instancias** → `clusterweb-ga110`
   - Modo de equilibrio: **Utilización** → **0,6** (CPU)
   - Puerto: `80`, con nombre `http` (crea el *named port* del grupo)
   - Comprobación de estado: **Crear** una nueva desde el propio asistente:
     - Nombre: `webserver-comp-estado-ga110`
     - Protocolo **HTTP**, puerto **80**, ruta `/`
     - Intervalo 10 s, timeout 5 s, umbrales por defecto (2 correctos / 2 incorrectos).
4. **Revisar y crear** (2-5 min).

> **No borres la comprobación de estado después**: el backend la referencia y el grupo la
> necesita para la reparación automática.

> **Decisión de coste:** el frontend HTTP mantiene el LB en ~0,025 $/h. Se crea y se
> borra en esta misma sesión (Bloque 4).

**Verifica** con la IP del balanceador:

```bash
curl -I http://<IP_LB>
```

Si da **502/503**: la comprobación de estado falla. Causas típicas: el firewall no deja
llegar a los rangos del LB (`130.211.0.0/22`, `35.191.0.0/16`) o Apache no responde en 80.
Con `default-allow-http` (0.0.0.0/0) está cubierto.

### 6.7. Activar el autoescalado por uso del LB

**Compute Engine → Grupos de instancias → `clusterweb-ga110` → Editar.**

| Campo | Valor |
|---|---|
| Modo de escalado automático | **Activado** |
| Métrica | **Uso del equilibrio de carga HTTP(S)** |
| Objetivo de uso | **0,6** |
| Instancias mínimas | **1** |
| Instancias máximas | **5** |
| Retraso inicial | **60 s** |
| Reparación automática | **Activada**, con `webserver-comp-estado-ga110` |
| Controles de reducción (opcional) | Ventana de estabilización **1-2 min** (para que el vídeo muestre el *scale-in*) |

> **Si la métrica no aparece o no escala:** es la parte más frágil. Alternativa
> justificada: cambiar la métrica a **CPU 60 %**. Es un cambio de configuración, no un
> incumplimiento: explícalo en el vídeo y anótalo en el informe.

### 6.8. Paso 15 — `prueba-carga-ga110` y Apache Bench

**Crear la MV desde la imagen:**

| Campo | Valor |
|---|---|
| Nombre | `prueba-carga-ga110` |
| Zona | `us-central1-a` |
| Tipo | e2-micro |
| Disco de arranque | `imagen-servidorweb-ga110`, estándar 10 GB |
| Red | `default` |
| IP externa | Efímera |

💻 **Por SSH:**

```bash
sudo apt update && sudo apt install -y apache2-utils
export LB_IP=<IP_EXTERNA_DEL_BALANCEADOR>
echo $LB_IP
ulimit -n 65535          # evita "Cannot assign requested address" con -c 1000

# Prueba del enunciado
ab -k -n 50000 -c 1000 http://$LB_IP/
```

- `-k` (keep-alive) reduce el agotamiento de puertos efímeros. Sigue siendo la prueba del
  enunciado (`-n 50000 -c 1000`).
- Verás `Failed requests` y algún `Connection reset`: es normal en un e2-micro con 1000
  conexiones simultáneas. **No invalida la prueba**; lo que importa es la carga sostenida.
- Un solo `ab` puede terminar antes de que el autoscaler reaccione. Para el vídeo,
  **repite en bucle** mientras miras el MIG:

```bash
for i in {1..10}; do
  echo "== Ronda $i =="
  ab -k -n 20000 -c 500 http://$LB_IP/ | tail -n 6
done
```

**Observa en paralelo:** *Compute Engine → Grupos de instancias → `clusterweb-ga110` →
Supervisión* (nº de instancias) o *Instancias de VM* (aparecen `clusterweb-ga110-xxxx`).

**Demostraciones del vídeo 4:**

| Acción | Qué debe pasar |
|---|---|
| `ab` en bucle | Se crean instancias nuevas hasta el máximo de 5 |
| **Borrar** una instancia del MIG | El MIG la recrea (reparación automática) |
| **Detener** una instancia del MIG | El MIG la sustituye (deja de pasar la comprobación de estado) |
| Parar el `ab` y esperar | *Scale-in*: el clúster vuelve a 1 instancia |

> El *scale-in* tarda varios minutos: por eso bajamos la ventana de estabilización a 1-2
> min. Si aun así no baja, espera 10 min y graba solo el descenso final.

### 6.9. Cierre del bloque 3

**No dejes el balanceador encendido.** Antes de cerrar la sesión, ejecuta el Bloque 4
(al menos la parte del LB: frontend → backend → IP estática).

---

## 7. Bloque 4 — Limpieza manual y verificación

**Duración:** 15 min. **Objetivo:** dejar el proyecto sin recursos facturables.

> Orden **inverso a las dependencias**: no puedes borrar un disco con una MV adjunta, ni
> una IP estática con un forwarding rule, ni una red con subredes.

### 7.1. Balanceador y red (lo más caro primero)

| # | Página | Acción |
|---|---|---|
| 1 | Servicios de red → **Balanceo de cargas** | Borrar `balanceador-ga110` (borra frontend y backend) |
| 2 | Servicios de red → **Comprobaciones de estado** | Borrar `webserver-comp-estado-ga110` |
| 3 | Red de VPC → **Direcciones IP** | Liberar `ip-lb-ga110` (solo cuando ya no la use el LB) |

### 7.2. Clúster y web

| # | Página | Acción |
|---|---|---|
| 4 | Compute Engine → **Grupos de instancias** | Borrar `clusterweb-ga110` (y sus instancias) |
| 5 | Compute Engine → **Plantillas de instancias** | Borrar `plantilla-servidorweb-ga110` |
| 6 | Compute Engine → **Imágenes** | Borrar `imagen-servidorweb-ga110` |
| 7 | Compute Engine → **Instancias** | Borrar `prueba-carga-ga110` |
| 8 | Compute Engine → **Instancias** | Borrar `servidorweb-ga110` si aún existe |
| 9 | Compute Engine → **Discos** | Borrar discos sueltos (`servidorweb-ga110`, `prueba-carga-ga110`) |

### 7.3. Redes y MVs del bloque 1-2

| # | Página | Acción |
|---|---|---|
| 10 | Compute Engine → **Instancias** | Borrar `mv1-ga110` … `mv5-ga110` y `servidor-ga110` |
| 11 | Compute Engine → **Discos** | Borrar discos huérfanos de esas MVs |
| 12 | Red de VPC → **Reglas de firewall** | Borrar `permitir-ssh-icmp-ga110`, `admin-ssh-ga110`, `allow-http-ga110`, `allow-https-ga110` (y las `default-allow-*` de `net-ga110`) |
| 13 | Red de VPC → **Redes VPC** | Borrar `net2-ga110` y `net-ga110` (las subredes se borran con la red) |
| 14 | Compute Engine → **Metadatos** | Borrar la clave SSH `ga110` si quieres dejar el proyecto limpio |

> **No borres la red `default`**: no cuesta nada y evita romper el proyecto.
> **No borres** las reglas `default-allow-*` de la red `default` si el profesor aún tiene
> que corregir.

### 7.4. Verificación final

Revisa que estas páginas estén **vacías** (o solo con lo que decidas conservar):

- Instancias de VM · Discos · Imágenes · Snapshots · Plantillas · Grupos de instancias
- Direcciones IP (sin `ip-lb-ga110`) · Reglas de firewall · Redes VPC (solo `default`)
- Balanceo de cargas · Cloud NAT · Routers

💻 *Opcional:*

```bash
gcloud compute instances list
gcloud compute disks list
gcloud compute images list --no-standard-images
gcloud compute addresses list
gcloud compute forwarding-rules list
gcloud compute networks list
```

### 7.5. Facturación

Al día siguiente, en **Facturación → Informes**, comprueba que no hay cargos. Los
recursos borrados pueden seguir apareciendo **hasta el cierre del día**; no te alarmes si
ves céntimos.

---

## 8. Guiones de vídeo

### 8.0. Requisitos y trucos de grabación

El enunciado exige, **en todos los vídeos**:

- Tu **imagen** y el **escritorio** con **fecha y hora visibles**.
- Demostración **en tiempo real** (nada de capturas ni diapositivas).
- Responder a las preguntas de cada apartado.

Trucos:

- Graba con **OBS** a 1080p, mostrando el reloj del escritorio (Hyprland: waybar) y, si no
  se ve bien, abre una terminal y ejecuta `date` al principio y al final.
- Ten **dos ventanas**: consola web a la izquierda, terminal SSH a la derecha.
- **Prepara las IPs en un fichero de texto** antes de grabar (`ips.txt`) para no perder
  tiempo buscándolas.
- Un vídeo por bloque, sin cortes, y **súbelo sin editar** (o con cortes solo de esperas).
- Habla mientras haces clic: el vídeo debe **explicar**, no solo mostrar.

---

### 8.1. Vídeo 1 — Redes por defecto, automáticas y personalizadas

**Duración objetivo:** 5-6 min. **Apartados 1-4.**

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` en terminal | "Buenos días. Soy [tu nombre], login `ga110`, y esta es la práctica 6 de ARSO en Google Cloud. Hoy es [fecha] y son las [hora]. Voy a empezar por las redes: por defecto, automática y personalizada." |
| 0:20 | Consola → Compute Engine → Instancias | Muestra `servidor-ga110` | "Esta es `servidor-ga110`, una e2-micro en `us-central1-a` (o la zona que uses), con Ubuntu 24.04, disco estándar de 10 GB e IP externa efímera. Está conectada a la red por defecto y tiene acceso SSH con la clave `ga110-ssh-key`." |
| 0:45 | Detalle de la instancia → *Herramientas de redes* | Muestra red, subred, IP interna y externa | "La IP interna es `10.142.x.x`, del rango de la subred `default` en `us-central1`; la externa es efímera y se usa para SSH." |
| 1:00 | Red de VPC → Rutas, filtro `default` | Ordena por destino | "Aquí están las rutas de la red por defecto. Hay dos tipos: las rutas de subred, una por cada subred que Google crea automáticamente en cada región, y una única ruta global con destino `0.0.0.0/0`." |
| 1:20 | Abre la ruta `0.0.0.0/0` | Lee siguiente salto y prioridad | "Su siguiente salto es `default-internet-gateway` y su prioridad es 1000. Esa ruta es la que permite que la MV salga a Internet: es la ruta por defecto, y es global, no por subred." |
| 1:40 | Pregunta del enunciado | — | "¿Qué ocurriría si se elimina? La MV perdería la salida a Internet: no podría hacer `apt update` ni `ping 8.8.8.8`, porque no tendría puerta de enlace por defecto. En cambio, el SSH entrante seguiría funcionando, porque la IP externa es una traducción 1:1 y el tráfico de retorno vuelve por el mismo camino. Además, Google puede recrear la ruta al reiniciar la instancia." |
| 2:00 | Terminal SSH a `servidor-ga110` | `ip route`, `ping -c 3 8.8.8.8`, `sudo traceroute -I 8.8.8.8` | "Desde la MV, `ip route` me confirma el `default via 10.x.x.1`, que es la puerta de enlace de mi subred. Hago ping a 8.8.8.8 y funciona. El traceroute muestra como primer salto esa puerta de enlace y después direcciones del backbone de Google: no veo mi operador, porque salgo por la red de Google." |
| 2:40 | Red de VPC → Redes VPC | Muestra las tres redes | "Ahora comparo las tres redes: `default`, que ya existía; `net-ga110`, en modo automático; y `net2-ga110`, personalizada." |
| 2:50 | `net-ga110` → Subredes | Cambia de región en el selector | "`net-ga110` es automática: Google me ha creado una subred en cada región, con rangos dentro de 10.128.0.0/9, y ha seleccionado las cuatro reglas de cortafuegos por defecto: ICMP, interno, SSH y RDP." |
| 3:15 | Rutas, filtro `net-ga110` | Busca 0.0.0.0/0 | "En rutas veo lo mismo: una ruta por subred, unas cuarenta, más la ruta 0.0.0.0/0. Y esa ruta también se crea sola." |
| 3:35 | `net2-ga110` → Subredes | Muestra las tres | "`net2-ga110` es personalizada y tiene exactamente tres subredes: `subnet2-1a` con 192.168.5.0/24 y `subnet2-1b` con 192.168.3.0/24, ambas en `us-east1`, y `subnet2-2` con 192.168.7.0/24 en `us-west1`. Dos subredes en la misma región son válidas, y tener una en otra región demuestra que la VPC es global." |
| 4:05 | Rutas, filtro `net2-ga110` | Compara | "Fíjate en la diferencia: aquí solo hay tres rutas de subred, una por subred, y la misma ruta 0.0.0.0/0. Google crea automáticamente la ruta a Internet de cada subred, también en la red personalizada: no hay que añadir nada a mano." |
| 4:30 | Reglas de firewall, filtro por red | Muestra las 4 de default, las 4 de net-ga110 y ninguna de net2 | "En cortafuegos: `default` y `net-ga110` tienen las cuatro reglas por defecto; `net2-ga110` no tiene ninguna. Eso significa que, de entrada, todo se deniega y solo se permite la salida. Lo veremos en el siguiente vídeo." |
| 4:50 | Pregunta del enunciado | — | "¿Qué conectividad quedaría si elimino todas las reglas? En GCP hay una denegación implícita de entrada y un permiso implícito de salida, con seguimiento de estado. La MV podría seguir navegando hacia fuera, pero nadie podría iniciar conexiones hacia ella, y dos MVs del mismo segmento tampoco se verían entre sí. El servidor de metadatos 169.254.169.254 seguiría accesible porque es link-local." |
| 5:10 | Pregunta del enunciado | — | "¿Qué coste tienen las redes en distintas zonas? La VPC y las subredes son gratuitas. Lo que cambia es el precio de las MVs por región y el tráfico entre regiones, que en Estados Unidos cuesta unos 0,01 $/GB. Por eso esta práctica se hace en las tres regiones US más baratas: `us-central1`, `us-east1` y `us-west1`." |
| 5:30 | Cierre | — | "Con esto termina el primer bloque. Las tres redes están creadas, las rutas y las reglas revisadas. Paso al bloque de seguridad y conectividad." |

---

### 8.2. Vídeo 2 — Seguridad en redes virtuales (parte 1: alcance de las reglas)

**Duración objetivo:** 6-7 min. **Apartado 7a.**

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` | "Sigo con la práctica 6 de ARSO. Hoy es [fecha], son las [hora], y estoy en el bloque de seguridad en redes virtuales. Tengo cinco MVs en tres redes distintas, todas e2-micro y con IP externa efímera." |
| 0:20 | Instancias de VM | Muestra la tabla de las 5 | "`mv1` está en la red por defecto, en `us-east1-b`; `mv2` en `net-ga110`, también en `us-east1-b`; `mv3` en la subred `subnet2-1a` de `net2-ga110`; `mv4` en `subnet2-1b`, en otra zona; y `mv5` en `subnet2-2`, en `us-west1`." |
| 0:40 | Reglas de firewall | Abre `permitir-ssh-icmp-ga110` | "Esta es la regla clave: permite TCP 22 y 3389 e ICMP desde cualquier origen, pero **solo** se aplica a las instancias con el tag `allow-defaults`. Ahora mismo ninguna MV de `net2-ga110` lo tiene." |
| 1:00 | Terminal SSH a `mv1` | `ping -c 3 mv2-ga110` | "Desde `mv1` intento hacer ping a `mv2` por su nombre de host. Falla con 'Name or service not known'. La razón es que el DNS interno de GCP es por red: cada VPC tiene su propia zona, así que desde la red por defecto no puedo resolver nombres de `net-ga110`." |
| 1:25 | Terminal | `ping -c 3 <IP_INTERNA_mv2>` | "Pruebo por IP interna: tampoco. Son dos VPC distintas y en GCP no hay conectividad entre VPCs si no configuras peering. La IP interna solo tiene sentido dentro de la misma red." |
| 1:45 | Terminal | `ping -c 3 <IP_EXTERNA_mv2>` | "Por IP externa sí funciona. ¿Por qué? Porque `net-ga110` se creó en modo automático con las reglas por defecto, y una de ellas es `default-allow-icmp` desde 0.0.0.0/0. La regla ya existía; no he tenido que hacer nada." |
| 2:10 | Terminal | `ping -c 3 <IP_EXTERNA_mv3>` | "Ahora `mv3`, que está en `net2-ga110`. Por IP externa tampoco responde: esa red no tiene ninguna regla de cortafuegos, así que la denegación implícita de entrada bloquea el ICMP. Además, `mv3` no tiene el tag `allow-defaults`, con lo que la regla que sí existe tampoco le aplica." |
| 2:40 | Instancia `mv3` → Editar | Añade tag `allow-defaults` | "Voy a habilitar la regla en la configuración de red de `mv3`: le añado el tag `allow-defaults`. Guardo y espero un par de minutos, porque los cambios de firewall no son instantáneos." |
| 3:10 | Terminal | `ping -c 3 <IP_EXTERNA_mv3>` | "Y ahora sí funciona. La conclusión es que una regla de firewall no basta: hace falta que la instancia esté etiquetada con el tag de destino. Ese es el mecanismo de segmentación de GCP." |
| 3:30 | Cierre parcial | — | "Resumen: entre VPCs distintas solo hay conectividad por IP externa y si el cortafuegos lo permite; el DNS interno y las IP internas no cruzan de red." |
| 3:45 | Pregunta del enunciado | — | "¿Es posible localizar a `mv2`? Por nombre, no: el DNS interno está limitado a la VPC. Se localiza por su IP externa, que es la que usa GCP para el tráfico entre redes." |

---

### 8.3. Vídeo 3 — Seguridad en redes virtuales (parte 2: dentro de la VPC y aislamiento)

**Duración objetivo:** 6-7 min. **Apartado 7b + apartado 8.**

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` | "Continúo el bloque de seguridad. Hoy es [fecha], son las [hora]. Ahora las pruebas son **dentro** de `net2-ga110`, entre `mv3`, `mv4` y `mv5`." |
| 0:20 | Terminal SSH a `mv3` | `ping -c 3 mv4-ga110` | "Desde `mv3`, el nombre `mv4` **sí resuelve**, porque estamos en la misma VPC: el DNS interno es común a toda la red, incluso entre regiones. Pero el ping da 100 % de pérdida: `mv4` no tiene el tag `allow-defaults`, así que la regla de ICMP no le aplica." |
| 0:50 | Terminal | `ping` a IP interna y externa de `mv4` | "Lo mismo por IP interna y por IP externa: el nombre resuelve, pero el cortafuegos bloquea el ICMP. Y no es un problema de rutas: es la denegación implícita de entrada." |
| 1:20 | Terminal | Repite con `mv5` | "Con `mv5` igual: resuelve, pero no responde, porque tampoco tiene el tag." |
| 1:45 | Terminal | `ssh` a `mv4` | "Intento abrir una terminal SSH en `mv4` y falla por timeout. Es coherente: la regla de SSH tiene como destino el tag `allow-defaults`, y `mv4` no lo tiene; y `net2-ga110` no tiene ninguna otra regla de SSH." |
| 2:10 | Regla `permitir-ssh-icmp-ga110` → Editar | Cambia destinos a **Todas las instancias de la red** | "Cambio el alcance de la regla: en vez de un tag, la aplico a **todas las instancias de la red**. Guardo y espero." |
| 2:40 | Terminal | `ssh` a `mv4` | "Ahora el SSH a `mv4` sí entra. La única diferencia es el alcance de la regla." |
| 3:00 | Terminal `mv4` | `ping -c 3 <IP_INTERNA_mv5>` | "Y desde `mv4` ya hay conectividad con `mv5` por IP interna, porque estamos en la misma VPC y la regla cubre a las dos." |
| 3:20 | Pregunta del enunciado | — | "Respondo a la pregunta: al cambiar el destino de *tags* a *toda la red*, la regla pasa de proteger solo las instancias etiquetadas a proteger todas. Es el patrón de GCP: la regla define **qué** se permite y el destino define **a quién** se aplica." |
| 3:35 | Regla → Editar | Vuelve a tags, origen `IP_mv1/32`, protocolo `icmp` | "Ahora el último requisito: desde `mv1` debe haber ping a `mv2` y a `mv5`, pero no a `mv3` ni a `mv4`. Para eso vuelvo a limitar la regla por tags y, además, limito el origen a la IP externa de `mv1`." |
| 4:05 | Instancia `mv5` → Editar | Añade tag `allow-defaults` | "Etiqueto solo `mv5`." |
| 4:15 | Instancia `mv3` → Editar | Quita `allow-defaults` | "Y se lo quito a `mv3`, que era el que había añadido antes. `mv4` nunca lo tuvo." |
| 4:30 | Terminal `mv1` | 4 pings | "Verifico desde `mv1`: ping a la IP externa de `mv2` correcto, porque `net-ga110` tiene ICMP abierto; ping a `mv5` correcto, porque lleva el tag y la regla permite el origen de `mv1`; ping a `mv3` falla; y ping a `mv4` falla. Exactamente lo que pedía el enunciado." |
| 5:00 | Consola: reglas | Muestra el resumen | "El resultado se consigue combinando dos cosas: el tag de destino y el rango de origen. Con eso se pasa de 'todo abierto' a una política de mínimo privilegio, que es el objetivo del apartado." |
| 5:20 | Cierre | — | "Con esto cierro el bloque de seguridad. A continuación, el servidor web, la imagen, el clúster y el autoescalado." |

---

### 8.4. Vídeo 4 — Clúster de MVs, balanceo y autoescalado

**Duración objetivo:** 8-10 min. **Apartados 9-15.**

| Tiempo | Plano | Acción | Qué dices (literal) |
|---|---|---|---|
| 0:00 | Escritorio + reloj | `date` | "Último bloque de la práctica 6 de ARSO: servidor web seguro, imagen, clúster y autoescalado. Hoy es [fecha] y son las [hora]." |
| 0:15 | Instancia `servidorweb-ga110` (o su imagen) | — | "Creé `servidorweb-ga110` en `us-central1-a`, una e2-micro con Ubuntu 24.04 y disco estándar de 10 GB, marcando 'permitir HTTP y HTTPS'. Lo importante es que **desmarqué** 'Eliminar el disco de arranque al borrar la instancia'." |
| 0:40 | Navegador | `http://IP_EXTERNA` y `https://IP_EXTERNA` | "Apache responde por HTTP y por HTTPS. El certificado es autofirmado, así que el navegador avisa; es lo esperado, porque no tengo un dominio para pedir un certificado a una CA." |
| 1:10 | Discos | Muestra `servidorweb-ga110` sin usuario | "Borré la instancia y el disco sobrevivió, como se ve: está sin adjuntar. A partir de ese disco creé la imagen `imagen-servidorweb-ga110`, y después borré el disco para no pagar almacenamiento." |
| 1:35 | Plantillas | Abre `plantilla-servidorweb-ga110` | "La plantilla usa esa imagen, e2-micro, disco estándar de 10 GB, IP externa efímera y los tags `http-server` y `https-server`, que son los que activan las reglas de firewall de los puertos 80 y 443." |
| 2:00 | Grupo de instancias | Muestra `clusterweb-ga110` | "El grupo es **zonal**, en `us-central1-a`, para no pagar una instancia mínima por zona. Empezó con una instancia y sin autoescalado, porque la métrica que pide el enunciado necesita que el backend del balanceador ya exista." |
| 2:30 | Balanceo de cargas | Abre `balanceador-ga110` | "El balanceador es un Application Load Balancer externo. Tiene una IP estática global, `ip-lb-ga110`, un frontend HTTP en el puerto 80 llamado `servidorweb-ga110-frontend`, y un backend `servidorweb-ga110-backend` que apunta al grupo." |
| 3:00 | Comprobación de estado | Abre `webserver-comp-estado-ga110` | "La comprobación de estado es HTTP en el puerto 80, ruta raíz, 10 segundos de intervalo. Si una instancia deja de responder, el grupo la sustituye." |
| 3:20 | Backend | Muestra el modo de equilibrio | "El backend está en modo *utilización* con objetivo 0,6. Ese valor es el que usa el autoescalador para decidir si hay que añadir instancias." |
| 3:40 | Grupo → Editar | Muestra autoescalado activo | "Ya con el backend creado, activé el autoescalado con la métrica 'uso del equilibrio de carga HTTP(S)', objetivo 0,6, mínimo 1 y máximo 5, con 60 segundos de retraso inicial. También bajé la ventana de estabilización de reducción para que se vea el descenso en el vídeo." |
| 4:10 | Navegador | `http://IP_LB` | "Accedo por la IP del balanceador y responde. Ahora mismo hay una sola instancia detrás." |
| 4:25 | Terminal SSH `prueba-carga-ga110` | `export LB_IP=...`, `ulimit -n 65535` | "Esta MV de pruebas se creó a partir de la misma imagen. Instalé `apache2-utils` para tener `ab`. Exporto la IP del balanceador y subo el límite de descriptores para soportar 1000 conexiones concurrentes." |
| 4:50 | Terminal | `ab -k -n 50000 -c 1000 http://$LB_IP/` | "Lanzo la prueba del enunciado: 50.000 peticiones con 1.000 concurrentes. Veréis algunos errores de conexión: es normal, la instancia es una e2-micro y la carga es muy alta; lo que buscamos es saturar para que el autoescalador reaccione." |
| 5:30 | Consola + terminal | Muestra el MIG mientras corre el bucle | "Repito la prueba en bucle y, mientras tanto, miro el grupo de instancias. El autoescalador ha creado **N instancias nuevas**, hasta el máximo de 5. El balanceador reparte las peticiones entre todas." |
| 6:10 | Pregunta del enunciado | — | "El enunciado pregunta cuántas instancias nuevas se han creado: en mi caso, [N], porque el máximo está limitado a 5 y el mínimo es 1." |
| 6:25 | Instancias de VM | Borra una instancia del clúster | "Borro una de las instancias creadas automáticamente. El grupo la recrea: la reparación automática detecta que falta y la vuelve a crear a partir de la plantilla." |
| 6:55 | Instancias de VM | Detiene otra instancia | "Si en vez de borrarla la detengo, pasa lo mismo: deja de responder a la comprobación de estado y el grupo la sustituye. La diferencia es que la detenida sigue existiendo y factura su disco hasta que se borra." |
| 7:25 | Terminal | `Ctrl+C` y espera | "Paro la carga y espero. El autoescalador reduce el número de instancias hasta el mínimo de 1. Este descenso es más lento que el ascenso, por la ventana de estabilización." |
| 8:00 | Grupo de instancias | Muestra 1 instancia | "Confirmado: el clúster ha liberado las instancias automáticamente. Eso es elasticidad: crece con la demanda y vuelve al mínimo cuando la demanda desaparece." |
| 8:20 | Pregunta del enunciado | — | "Y respondo a la última pregunta: al reducir la carga, el clúster libera instancias solo, sin intervención manual." |
| 8:35 | Cierre | — | "Y hasta aquí la práctica 6. Ahora borro todos los recursos: balanceador, IP estática, grupo, plantilla, imagen, MVs y redes, para no dejar nada facturando." |

---

## 9. Anexo A — Gotchas

| Síntoma | Causa | Solución |
|---|---|---|
| `gcloud` dice `Reauthentication failed` | Token caducado | `gcloud auth login` |
| `Permission denied (publickey)` | Clave mal pegada, usuario distinto u OS Login activo | En la consola: `... ga110` (usuario al final). En `gcloud`: `ga110:...`. OS Login desmarcado |
| Entro en la MV como `ext_...` o con otro usuario | OS Login activado | Desmarca "Controlar el acceso mediante IAM" al crear la MV |
| La clave no aparece en la MV | El *guest agent* aún no ha leído los metadatos | Espera 1-2 min; comprueba en la MV `~/.ssh/authorized_keys` |
| `WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED` | IP efímera reutilizada por otra MV | `ssh-keygen -R <IP>` |
| `Too many authentication failures` | El agente ofrece demasiadas claves | `ssh -o IdentitiesOnly=yes -i ~/.ssh/ga110-ssh-key ...` |
| `UNPROTECTED PRIVATE KEY FILE` | Permisos laxos | `chmod 600 ~/.ssh/ga110-ssh-key` |
| `ssh` da `Connection timed out` | `default-allow-ssh` está restringida a otra IP (típico `/32` de una práctica anterior) | `gcloud compute firewall-rules describe default-allow-ssh --format="value(sourceRanges)"` y actualízala a tu IP (4.1.3) |
| `gcloud compute ssh` → `The resource ... was not found` | Zona equivocada (la MV está en `us-central1-c`, no en `-a`) o nombre mal escrito | `gcloud compute instances list` y usa `--zone=<la real>`; el nombre es `servidor-ga110` |
| Sigo entrando como `ext_...` aunque el proyecto tenga `enable-oslogin=FALSE` | El metadato de **instancia** pisa al de proyecto | `gcloud compute instances describe <mv> --zone=<z> --format='value(metadata.items)'` y `add-metadata ... --metadata enable-oslogin=FALSE` |
| `nc: command not found` | Arch no instala netcat por defecto | `timeout 5 bash -c 'exec 3<>/dev/tcp/<IP>/22'` o `sudo pacman -S openbsd-netcat` |
| `WARNING: Your project is using global DNS...` | Aviso informativo de GCP | Ignóralo: no afecta a la práctica |
| `ping mv2-ga110` → `Name or service not known` | DNS interno por VPC | Usa la IP externa entre VPCs |
| `ping` a IP interna entre VPCs falla | Sin peering no hay ruta | IP externa |
| `mv4` no acepta SSH | No tiene el tag de la regla | Cambia el destino a *toda la red* |
| No puedo crear la imagen | El disco está adjunto a una MV o la MV se borró con el disco | Desmarca "Eliminar el disco de arranque" **al crear** |
| La imagen no aparece como origen de la plantilla | Aún se está creando | Espera a estado `Lista` |
| El LB devuelve 502/503 | Health check falla o firewall bloquea los rangos del LB | Revisa la ruta `/` en el puerto 80 y las reglas `130.211.0.0/22`, `35.191.0.0/16` |
| La métrica "uso del LB" no aparece | El grupo aún no es backend del LB | Crea el LB antes de activar el autoescalado |
| El autoescalado no reacciona al `ab` | Prueba demasiado corta | `ab` en bucle 5-10 min |
| `ab` da `Cannot assign requested address` | Puertos efímeros agotados con `-c 1000` | `ulimit -n 65535` y `-k` |
| `ab` da `Connection reset` | e2-micro saturada | Es esperado; no invalida la prueba |
| Al apagar una MV cambia su IP | La IP efímera se libera | Haz las pruebas del bloque 2 en la misma sesión |
| La cuota de CPU no llega | Free Trial no permite ampliar cuota | Reduce MVs simultáneas |
| Al borrar la red falla | Tiene subredes o reglas | Borra primero reglas y subredes (o borra la red entera) |
| Al borrar la IP estática falla | La usa el forwarding rule | Borra el LB primero |
| Se cobra algo tras borrar | Los cargos se cierran a fin de día | Revisa al día siguiente |

---

## 10. Anexo B — Respuestas cortas a las preguntas

| Pregunta | Respuesta |
|---|---|
| ¿Función de la ruta 0.0.0.0/0? | Es la ruta por defecto: todo destino sin ruta más específica va a `default-internet-gateway`. Es **global**, no por subred. |
| ¿Qué pasa si se elimina? | La MV pierde la salida a Internet (no `apt`, no `ping` externo); el SSH entrante sigue funcionando. GCP puede recrearla al reiniciar. |
| ¿Qué rutas usa el `traceroute`? | La ruta por defecto de la VPC → puerta de enlace de la subred → red de Google → destino. Primer salto: `10.x.x.1`. |
| Rutas de `default` vs `net-ga110` vs `net2-ga110` | Las tres tienen 1 ruta `0.0.0.0/0`; cambian las rutas de subred: ~40 (automáticas) vs 3 (personalizada). |
| ¿Qué conectividad queda sin reglas? | Denegación implícita de entrada + permiso implícito de salida (con estado). Sin comunicación entrante, ni siquiera dentro de la misma subred. |
| ¿Qué reglas tiene cada red? | `default` y `net-ga110`: las 4 por defecto (icmp, internal, ssh, rdp). `net2-ga110`: ninguna al crearse. |
| ¿Coste de redes en zonas distintas? | La VPC y las subredes son gratis; cambia el precio de las MVs por región y el egreso inter-región (≈0,01 $/GB en US). |
| ¿Por qué no hay ping por nombre entre VPCs? | El DNS interno es por VPC. |
| ¿Por qué no hay ping por IP interna entre VPCs? | Sin VPC peering, no hay rutas entre redes. |
| ¿Por qué `mv2` responde y `mv3` no? | `net-ga110` trae `default-allow-icmp` (0.0.0.0/0); `net2-ga110` no tiene reglas y `mv3` no lleva el tag. |
| ¿Por qué SSH a `mv4` falla? | La regla SSH solo alcanza al tag `allow-defaults`, que `mv4` no tiene. |
| ¿Qué cambia al poner "todas las instancias de la red"? | La regla deja de filtrar por tag y se aplica a toda la instancia de la red. |
| ¿Cuántas instancias crea el autoescalado? | Hasta el máximo configurado (5), partiendo de 1. |
| ¿Qué pasa si borro/apago una instancia del MIG? | El MIG la recrea/sustituye (reparación automática + health check). |
| ¿Y al reducir la carga? | *Scale-in* hasta el mínimo (1), tras la ventana de estabilización. |

---

## 11. Anexo C — Checklist de recursos

### Bloque 1
- [ ] Clave `~/.ssh/ga110-ssh-key` creada (privada `600`, pública copiada)
- [ ] OS Login **desmarcado** en la MV y "Bloquear claves del proyecto" **desmarcado**
- [ ] Clave pública en Metadatos → Claves SSH con formato `... ga110` (usuario al final)
- [ ] `enable-oslogin` comprobado **en la instancia** (no solo en el proyecto)
- [ ] Origen de `default-allow-ssh` comprobado y abierto a tu IP actual
- [ ] SSH verificado: `whoami` = `ga110` y `sudo -n true` funciona
- [ ] `servidor-ga110` (zona real anotada, e2-micro, red `default`, IP efímera)
- [ ] Rutas de `default` revisadas (0.0.0.0/0 + rutas de subred)
- [ ] `ping` y `traceroute` desde `servidor-ga110`
- [ ] `net-ga110` automática + 4 reglas por defecto
- [ ] `net2-ga110` personalizada + 3 subredes (5.0/24, 3.0/24 en us-east1; 7.0/24 en us-west1)
- [ ] Rutas de `net-ga110` y `net2-ga110` comparadas

### Bloque 2
- [ ] `permitir-ssh-icmp-ga110` (net2, tag `allow-defaults`, 22/3389/icmp, 0.0.0.0/0)
- [ ] `admin-ssh-ga110` (net2, tag `admin-ssh`, `0.0.0.0/0` o tu IP/32, tcp:22)
- [ ] `mv1`…`mv5` creadas con red/subred/zona/tags de la tabla
- [ ] IPs internas y externas anotadas
- [ ] Pruebas 7a (nombre/IP interna/IP externa) hechas y entendidas
- [ ] Tag `allow-defaults` añadido a `mv3` → ICMP funciona
- [ ] Pruebas 7b desde `mv3` (nombre resuelve, ICMP bloqueado)
- [ ] Destino cambiado a "toda la red" → SSH a `mv4` funciona
- [ ] Aislamiento final: mv1→mv2 ✅, mv1→mv5 ✅, mv1→mv3 ❌, mv1→mv4 ❌

### Bloque 3
- [ ] `servidorweb-ga110` con disco **conservado**
- [ ] Apache2 + SSL autofirmado, HTTP y HTTPS OK
- [ ] Instancia borrada + disco huérfano verificado
- [ ] `imagen-servidorweb-ga110` creada + disco borrado
- [ ] `plantilla-servidorweb-ga110` (e2-micro, imagen, tags http/https)
- [ ] `clusterweb-ga110` zonal (1 instancia, sin autoescalado)
- [ ] `ip-lb-ga110` reservada
- [ ] `webserver-comp-estado-ga110` (HTTP / 80)
- [ ] `servidorweb-ga110-backend` (utilización 0,6) + `servidorweb-ga110-frontend` (HTTP 80)
- [ ] `http://IP_LB` responde
- [ ] Autoescalado activado (métrica LB, 0,6, mín 1, máx 5, retraso 60 s)
- [ ] Reparación automática activada con `webserver-comp-estado-ga110`
- [ ] `prueba-carga-ga110` creada + `apache2-utils`
- [ ] `ab` ejecutado y nuevas instancias observadas
- [ ] Instancia borrada/detenida → recreada
- [ ] Carga parada → *scale-in* a 1

### Bloque 4
- [ ] Balanceador, comprobación de estado e IP estática borrados
- [ ] MIG, plantilla e imagen borrados
- [ ] `prueba-carga-ga110` y `servidorweb-ga110` borrados
- [ ] `mv1`…`mv5` y `servidor-ga110` borrados
- [ ] Discos huérfanos borrados
- [ ] Reglas de firewall borradas
- [ ] `net-ga110` y `net2-ga110` borradas
- [ ] Páginas de verificación vacías
- [ ] Facturación revisada al día siguiente
