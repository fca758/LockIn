---
title: Guía Práctica 9 ARSO — Web, correo y autenticación con persistencia en serverless y Kubernetes
tags:
  - arso
  - gcp
  - practica
  - guia
  - kubernetes
  - gke
  - cloud-run
  - ldap
  - correo
tipo: procedimiento
created: 2026-11-28
updated: 2026-11-28
---

# Práctica 9 — Despliegue de servicios web, correo y autenticación

Guía de ejecución **desde Cloud Shell** (tal como pide el enunciado), con los pasos de
consola web indicados cuando hace falta. Sigue el mismo patrón que la guía de la
práctica 8: **un bloque = una sesión de grabación**, y al terminar cada bloque se borra
lo que ya no se necesita.

> **Bloque 0 omitido a petición del usuario.** Proyecto, cuenta, IAM del profesor,
> APIs, presupuestos y cuotas ya están configurados desde prácticas anteriores.
> Aquí empezamos directamente en el **apartado 1**.

> **Convenio de nombres (literal).** **Todo** `login` que aparece en el enunciado se
> sustituye por `ga110`. Ejemplos: `login-cluster` → `ga110-cluster`,
> `login-cluster-estandar` → `ga110-cluster-estandar`,
> `login-cluster-kubernetes` → `ga110-cluster-kubernetes`, `nginx-login` →
> **`nginx-ga110`**, `Hola, soy login` → `Hola, soy ga110`, y la cuenta `login` →
> `ga110`. El resto de nombres ya incluyen el sufijo: `blogserver-ga110`,
> `mailserver-ga110`, `openldap-ga110`, `phpldapadmin-ga110`.

## Índice

- [0. Cómo usar esta guía](#0-cómo-usar-esta-guía)
- [1. Datos del entorno](#1-datos-del-entorno)
- [2. Coste y reglas de ahorro](#2-coste-y-reglas-de-ahorro)
- [3. Bloque 1 — apartados 1-9: Nginx y PVC en GKE Standard](#3-bloque-1--apartados-1-9-nginx-y-pvc-en-gke-standard)
- [4. Bloque 2 — apartados 10-11: Ghost en Cloud Run](#4-bloque-2--apartados-10-11-ghost-en-cloud-run)
- [5. Bloque 3 — apartados 12-17: Axigen en GKE Autopilot](#5-bloque-3--apartados-12-17-axigen-en-gke-autopilot)
- [6. Bloque 4 — apartados 18-21: LDAP en GKE Standard](#6-bloque-4--apartados-18-21-ldap-en-gke-standard)
- [7. Limpieza final y verificación](#7-limpieza-final-y-verificación)
- [8. Guiones de vídeo](#8-guiones-de-vídeo)
- [9. Anexo A — Gotchas](#9-anexo-a--gotchas)
- [10. Anexo B — Respuestas cortas](#10-anexo-b--respuestas-cortas)
- [11. Anexo C — Checklist de recursos](#11-anexo-c--checklist-de-recursos)

---

## 0. Cómo usar esta guía

1. **Lee el bloque entero antes de tocar la consola.** El orden importa: en el bloque 1
   primero el pod suelto, luego el Deployment, luego el PVC.
2. **Graba mientras haces el bloque**, no después. El enunciado exige imagen del
   estudiante + escritorio con fecha/hora visibles y demostración en tiempo real.
   Empieza cada vídeo con `date` en Cloud Shell.
3. Cada punto **🎙️** es texto literal para decir. Los pasos de pantalla que lo
   acompañan están en `Guion_Demo_Practica_9.md`, sincronizados con el comando.
4. **Orden de preferencia: 🖥️ consola web primero, 💻 Cloud Shell después.** Los
   bloques 🖥️ indican la ruta de menús en la plataforma de Google; los bloques 💻
   conservan **todos** los comandos originales como respaldo y verificación. Cloud
   Shell es la vía principal solo donde el enunciado lo pide literalmente
   (**apartados 2, 12a y 18**) o donde la UI no llega (`df`, `lsblk`, `docker`,
   `kubectl exec`, `curl`, `telnet`). Tu `gcloud` local tiene el token caducado; no
   lo uses.
5. **Un solo clúster vivo a la vez.** El crédito *free tier* de GKE (74,40 $/mes)
   cubre la cuota de gestión de **un** clúster, no de dos. Por eso se borra y se
   recrea entre bloques.
6. Los manifiestos están en `manifiestos/`. Cópialos a Cloud Shell con el Editor
   (*Upload*) o con `nano`. No contienen secretos reales salvo la contraseña `Admin`
   que el propio enunciado pide para LDAP.

---

## 1. Datos del entorno

| Dato | Valor |
|---|---|
| Cuenta | `ga110@inlumine.ual.es` |
| Proyecto | `stunning-hull-435611-a1` |
| `login` | `ga110` |
| Región / zona | `us-central1` / `us-central1-a` |
| Registro de imágenes | Artifact Registry `us-central1-docker.pkg.dev` |
| Profesor | `jsanjuan@ual.es` (Propietario, ya configurado) |
| Dominio de correo y LDAP | `prueba.org` (elegido para que Ana/Pepe/María sean iguales en ambos servicios) |
| Contraseña LDAP | `Admin` (la pide literalmente el enunciado) |

### Nombres de recursos por bloque

| Bloque | Recurso | Nombre |
|---|---|---|
| 1 | Clúster Standard | `ga110-cluster-estandar` |
| 1 | PVC | `nginx-disk` (30 Gi) |
| 1 | Deployment / Service | `nginx-ga110` |
| 2 | Repo AR | `blogserver-ga110` |
| 2 | Cloud Run | `blogserver-ga110` |
| 2 | Cloud SQL | `blogdb-ga110` |
| 3 | Repo AR | `mailserver-ga110` |
| 3 | Clúster Autopilot | `ga110-cluster-kubernetes` |
| 3 | Deployment / Service / PVC | `mailserver-ga110` / `axigen-disk` (10 Gi) |
| 4 | Repo AR | `ldap-ga110` |
| 4 | Clúster Standard recreado | `ga110-cluster` (nombre literal del apartado 20) |
| 4 | PVCs | `ldap-data`, `ldap-config` (2 Gi c/u) |
| 4 | Deployment / Service | `ga110-openldap`, `ga110-phpldapadmin` |

---

## 2. Coste y reglas de ahorro

### 2.1 Precios de referencia (us-central1, listado orientativo)

| Recurso | Precio | Comentario |
|---|---|---|
| GKE management fee | 0,10 $/h por clúster | Lo cubre el crédito de 74,40 $/mes **para un solo clúster**. |
| Nodo `e2-small` | ~0,0167 $/h | 1 vCPU / 2 GB. Mínimo viable con los DaemonSets de GKE. |
| Disco `pd-standard` 20 GB | ~0,04 $/GB-mes | GKE exige **≥16 GB**; usamos 20 GB. |
| GKE Autopilot pod | ~0,0445 $/h por vCPU + ~0,0049 $/GiB-h | **Pides tú los resources**; ahí está la factura. |
| Service `LoadBalancer` | ~0,025 $/h por regla | Lo más caro por hora. **Uno a la vez.** |
| Cloud Run sin peticiones | 0 € | Free tier: 2 M peticiones/mes. |
| Cloud SQL `db-f1-micro` MySQL 8 | ~0,0105 $/h + ~0,0023 $/h de 10 GB SSD | **Sin free tier.** Parado sigue cobrando la IP: borrar, no parar. |
| Artifact Registry | ~0,10 $/GB-mes | Céntimos; se borra al final. |

### 2.2 Reglas de oro

1. **Borrar el clúster antes de pasar al siguiente bloque.** Un clúster vacío sigue
   cobrando management fee; bajar nodos a 0 no basta.
2. **Un solo LoadBalancer vivo.** Cada `expose --type=LoadBalancer` abre una regla
   que factura desde que se crea, aunque nadie la use.
3. **Cloud SQL se crea solo para el apartado 11** y se borra en cuanto se grabe la
   comprobación de persistencia.
4. **Sin IPs estáticas.** Las IPs de los LoadBalancer son efímeras y se liberan al
   borrar el Service.
5. **Sin MVs auxiliares.** Todo se hace en Cloud Shell / GKE / Cloud Run.
6. Al finalizar, **coste cero**: solo quedan la red `default` y los metadatos.

### 2.3 Presupuesto estimado de la sesión

| Bloque | Consumo | Coste aprox. |
|---|---|---|
| 1 (Standard 1 nodo + LB + PVC 30 Gi, ~1,5 h) | nodo + LB + disco | ~0,05 € |
| 2 (Cloud Run + Cloud SQL ~1 h) | sobre todo Cloud SQL | ~0,02 € |
| 3 (Autopilot 1 vCPU/2 Gi + LB, ~1,5 h) | pod requests + LB | ~0,13 € |
| 4 (Standard 1 nodo + LB, ~1,5 h) | nodo + LB + 2 PVC | ~0,06 € |
| **Total grabación** | | **≈ 0,25 €** |

---

## 3. Bloque 1 — apartados 1-9: Nginx y PVC en GKE Standard

**Vídeo 1.** Duración estimada: 40-50 min. Termina con el clúster borrado.

### 3.1 Apartado 1 — crear `ga110-cluster-estandar`
> **🖥️ Vía consola web (preferida).** *Kubernetes Engine → Clústeres → Crear* → **Standard**.
> Nombre `ga110-cluster-estandar`; zona `us-central1-a`; **1 nodo** `e2-small`; disco
> `pd-standard` de 20 GB; autoscaler desactivado y 1 nodo inicial. Pulsa *Crear*.
> En *Clústeres → ga110-cluster-estandar → Conectar* la consola te da el comando
> `get-credentials` (equivalente al que aparece abajo).
>
> **💻 La vía Cloud Shell original se conserva justo debajo** para verificar con `kubectl get nodes`.


💻 Cloud Shell:

```bash
gcloud container clusters create ga110-cluster-estandar \
  --zone=us-central1-a \
  --num-nodes=1 \
  --machine-type=e2-small \
  --disk-size=20 --disk-type=pd-standard \
  --no-enable-autoscaling \
  --quiet
```

**Por qué así:**
- **Standard**, no Autopilot: el apartado 1 pide "clúster estándar" y que cada nodo
  tenga disco persistente. En Autopilot no gestionas tú los nodos.
- **1 nodo**: basta para la demo y es la configuración más barata. No hay HA, pero
  el enunciado no la pide.
- **`e2-small` (2 GB)**: `e2-micro` tiene solo 1 GB y los DaemonSets del sistema
  (`kube-proxy`, `gke-metrics-agent`, `netd`…) se lo comen todo → `MemoryPressure`.
  Si aun así ves pods `Pending`, sube a `e2-medium` y dilo en el vídeo.
- **20 GB**: `--disk-size=10` falla con `Disk_size_gb must be greater than 15`.
- Sin autoscaler: queremos que el nodo no desaparezca a mitad de grabación.

Mientras arranca, en *Compute Engine → Instancias* aparece
`gke-ga110-cluster-estandar-default-pool-...`. Ese disco es el "disco persistente
por nodo" que pide el enunciado.

```bash
gcloud container clusters get-credentials ga110-cluster-estandar --zone=us-central1-a
kubectl version
kubectl get nodes -o wide
```

🎙️ *"Creo un clúster GKE Standard zonal, con un único nodo e2-small y disco estándar de 20 GB. Lo hago zonal porque es la modalidad cubierta por el crédito gratuito, y un solo nodo porque la demo no necesita alta disponibilidad. Aquí veo el nodo en Ready."*

---

### 3.2 Apartado 2 — pod de prueba `nginx-ga110` SIN servicio
> **⚠️ El enunciado pide literalmente Cloud Shell aquí.** Crea el pod con el comando de abajo.
> Alternativa UI parcial: *Kubernetes Engine → Cargas de trabajo → Pods → + Implementar* →
> imagen `nginx`, nombre `nginx-ga110`. Pero el `kubectl describe` que exige el apartado
> solo se obtiene desde terminal.
>
> **💻 Vía principal (por el enunciado): la que sigue.**


```bash
kubectl run nginx-ga110 --image=nginx --restart=Never
kubectl get pod nginx-ga110 -w
kubectl describe pod nginx-ga110
```

**Por qué `--restart=Never`:** crea un **Pod** directamente, que es lo que pide el
apartado ("crea un pod de prueba... sin realizar el despliegue del servicio"). Un
`kubectl create deployment` crearía un ReplicaSet, que es otra cosa; aquí queremos
mostrar que el pod es la unidad mínima y que no tiene IP pública.

En `kubectl describe` fíjate en `IP:` (interna del clúster), `Node:` y en la sección
`Volumes` → disco persistente del nodo.

🎙️ *"Este es el pod suelto, no hay Deployment ni Service. Su IP es interna del clúster, así que desde fuera no se puede acceder. En la descripción veo en qué nodo está y el volumen que le da el clúster."*

---

### 3.3 Apartado 3 — revisar sistema de ficheros y particiones
> **🖥️ Consola web:** *Cargas de trabajo → Pods → nginx-ga110 → Ver detalles* para ver el
> nodo y los volúmenes. **No hay botón para `lsblk`/`df`**, así que la comprobación de
> particiones se hace en Cloud Shell (bloque 💻 de abajo).


```bash
kubectl exec nginx-ga110 -- df -h
kubectl exec nginx-ga110 -- sh -c 'cat /proc/partitions'
# Si quieres ejecutar lsblk literalmente (la imagen no lo trae):
kubectl exec nginx-ga110 -- sh -c 'apt-get update -qq && apt-get install -y -qq util-linux >/dev/null && lsblk'
```

**Por qué:** `df -h` muestra los montajes (`/`, `/etc/hosts`, `/var/lib/kubelet`…)
y `/proc/partitions` o `lsblk` muestra los discos del nodo que el contenedor ve.
Es la comprobación física de que el pod está usando el disco persistente del nodo.

🎙️ *"Dentro del contenedor veo los montajes y las particiones. El disco que aparece aquí es el disco persistente del nodo GKE, no un tmpfs: por eso los ficheros sobreviven a un reinicio del nodo."*

---

### 3.4 Apartado 4 — borrar el pod, desplegar el servicio y personalizar
> **🖥️ Vía consola web (preferida).** *Cargas de trabajo → + Implementar* → imagen `nginx`,
> nombre `nginx-ga110`. Luego *Servicios e ingress → Crear servicio* → tipo **LoadBalancer**,
> puerto 80, nombre `nginx-ga110`. Copia la IP externa que muestra la consola.
> La personalización del `index.html` no tiene botón: se hace con el `kubectl exec` de abajo.
>
> **💻 La vía Cloud Shell original se conserva justo debajo.**


```bash
kubectl delete pod nginx-ga110 --ignore-not-found

kubectl create deployment nginx-ga110 --image=nginx
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
# Copia la EXTERNAL-IP cuando aparezca (tarda 1-2 min)
```

Abrir `http://EXTERNAL-IP` (con `http://`, nunca `https://`). Debe salir la página
de bienvenida de Nginx.

```bash
POD=$(kubectl get pod -l app=nginx-ga110 -o jsonpath='{.items[0].metadata.name}')
kubectl exec "$POD" -- sh -c 'echo "<h1>Hola, soy ga110</h1>" > /usr/share/nginx/html/index.html'
curl http://$(kubectl get svc nginx-ga110 -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
```

**Por qué escribimos en `/usr/share/nginx/html`:** es el *document root* real de la
imagen oficial `nginx`. En el apartado 8 usaremos `/var/www/html` porque lo pide el
enunciado; allí montaremos el PVC en **ambas** rutas para que funcione y sea literal.

---

### 3.5 🎙️ Demo 1 — justo al terminar el apartado 4

> Guion completo y pasos de pantalla: `Guion_Demo_Practica_9.md` → Vídeo 1 → Demo 1.

**a) Borrar solo el Service y volver a crearlo:**

```bash
kubectl delete svc nginx-ga110
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
curl http://NUEVA_IP
```

🎙️ *"Borro únicamente el Service y lo vuelvo a crear. La página **sigue personalizada**, porque el fichero está en el filesystem del pod y el Service solo es una regla de red: no toca los datos."*

**b) Borrar solo el Deployment y volver a desplegarlo:**

```bash
kubectl delete deploy nginx-ga110
kubectl get pods -l app=nginx-ga110 -w        # los pods se terminan
kubectl create deployment nginx-ga110 --image=nginx
kubectl get pods -l app=nginx-ga110 -w        # aparecen pods nuevos
curl http://IP_DEL_SERVICE
```

🎙️ *"Ahora borro solo el Deployment. Al borrarlo, Kubernetes elimina su ReplicaSet y con él los pods. Al desplegarlo otra vez se crean pods nuevos desde la imagen original, así que **se pierde** la personalización. El Service sigue vivo, pero apunta a los pods nuevos."*

**c) Borrar pod + Service + Deployment y volver a crearlos:**

```bash
kubectl delete deploy nginx-ga110
kubectl delete svc nginx-ga110
kubectl delete pod -l app=nginx-ga110 --ignore-not-found
kubectl create deployment nginx-ga110 --image=nginx
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
curl http://NUEVA_IP
```

🎙️ *"Si borro las tres cosas, al recrearlas obtengo la página de bienvenida sin personalizar. Resumen: sin volumen persistente, el dato vive y muere con el pod; el Service y el Deployment son solo control."*

---

### 3.6 Apartados 5-6 — crear el disco dinámico `nginx-disk`
> **🖥️ Vía consola web (preferida).** *Kubernetes Engine → Almacenamiento →
> PersistentVolumeClaims → Crear* → nombre `nginx-disk`, modo `ReadWriteOnce`, 30 Gi.
> Si tu versión de la consola no muestra ese formulario, aplica el YAML de abajo.


💻 Crea `pvol-claim.yaml` (está en `manifiestos/`):

```bash
cat > pvol-claim.yaml <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: nginx-disk
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 30Gi
EOF

kubectl apply -f pvol-claim.yaml
kubectl get pv,pvc
gcloud compute disks list --filter='zone:us-central1-a' \
  --format='table(name,sizeGb,type,zone)'
```

**Por qué:** un `PersistentVolumeClaim` es una *petición* de almacenamiento; GKE
aprovisiona automáticamente un `PersistentVolume` (un disco real de Compute Engine)
y lo enlaza. `ReadWriteOnce` es el modo más barato y suficiente para un solo nodo.

Busca en `gcloud compute disks list` un disco `pvc-...` de **30 GB** en
`us-central1-a`: esa es la comprobación en la plataforma que pide el apartado 6.

🎙️ *"El PVC pide 30 gigas. Kubernetes crea automáticamente un PersistentVolume y, debajo, Google crea un disco de 30 GB que veo aquí en Compute Engine. No he tenido que crear el disco a mano: eso es aprovisionamiento dinámico."*

---

### 3.7 Apartados 7-8 — obtener y editar el manifiesto del Deployment
> **🖥️ Vía consola web (preferida).** *Cargas de trabajo → nginx-ga110 → Ver YAML*; copia el
> manifiesto, quita los campos que indica el apartado y pega el resultado en el *Editor*
> de Cloud Shell. El `kubectl get -o yaml` de abajo es el respaldo literal.


```bash
kubectl get deployment nginx-ga110 -o yaml > nginx-ga110.yaml
nano nginx-ga110.yaml
```

**Eliminar del YAML:** `creationTimestamp:`, `resourceVersion:`, `uid:`,
`progressDeadlineSeconds:`, `revisionHistoryLimit:` y **todo el bloque `status:`**.
Si dejas esos campos, `kubectl create` puede rechazar el objeto o arrastrar estado
del Deployment anterior.

**Añadir** dentro de `spec.template.spec`:

```yaml
      containers:
        - image: nginx
          imagePullPolicy: Always
          name: my-nginx
          resources: {}
          terminationMessagePath: /dev/termination-log
          terminationMessagePolicy: File
          volumeMounts:
            - mountPath: "/var/www/html"
              name: www
            - mountPath: "/usr/share/nginx/html"
              name: www
      volumes:
        - name: www
          persistentVolumeClaim:
            claimName: nginx-disk
```

**Por qué el doble `mountPath`:** el enunciado pide literalmente `/var/www/html`,
pero la imagen `nginx` sirve desde `/usr/share/nginx/html`. Montando el **mismo PVC**
en las dos rutas cumplimos el guion y la web funciona sin cambiar la configuración
de Nginx. Es un detalle que suele romper la práctica si solo montas `/var/www/html`.

> El fichero ya resuelto está en `manifiestos/nginx-ga110.yaml`.

---

### 3.8 Apartado 9 — borrar y desplegar desde el fichero
> **🖥️ Vía consola web (preferida).** Borra el Deployment y el Service desde *Cargas de
> trabajo* y *Servicios e ingress*. Para recrear: *Crear desde YAML* con `nginx-ga110.yaml`
> y después *Crear servicio → LoadBalancer :80*. El `exec df -h` sigue en Cloud Shell.


```bash
kubectl delete service nginx-ga110
kubectl delete deployment nginx-ga110

kubectl create -f nginx-ga110.yaml
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get po,deploy,svc

POD=$(kubectl get pod -l app=nginx-ga110 -o jsonpath='{.items[0].metadata.name}')
kubectl exec "$POD" -- lsblk || kubectl exec "$POD" -- sh -c 'cat /proc/partitions'
kubectl exec "$POD" -- df -h
```

Personaliza otra vez:

```bash
kubectl exec "$POD" -- sh -c 'echo "<h1>Hola, soy ga110</h1>" > /var/www/html/index.html'
curl http://$(kubectl get svc nginx-ga110 -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
```

🎙️ *"El mismo PVC está montado en las dos rutas; escribo en `/var/www/html`, como pide el enunciado, y Nginx lo sirve desde `/usr/share/nginx/html`. El `df -h` ya muestra el disco de 30 gigas dentro del pod."*

---

### 3.9 🎙️ Demo 2 — justo al terminar el apartado 9

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 1 → Demo 2.

**a) Configuración adicional necesaria:** el `PersistentVolumeClaim` + el
`persistentVolumeClaim.claimName` en `volumes` + el `volumeMounts` en el contenedor.
Sin esas tres piezas Nginx sigue escribiendo en el filesystem efímero del pod.

**b) Incrementar réplicas:**

```bash
kubectl scale deployment nginx-ga110 --replicas=2
kubectl get pods -l app=nginx-ga110 -o wide -w
```

🎙️ *"Con un solo nodo, las dos réplicas arrancan y comparten el mismo disco: `ReadWriteOnce` permite varios pods **en el mismo nodo**. Si el clúster tuviera más nodos, la segunda réplica se quedaría en `Pending` porque el disco no se puede montar en otro nodo. Para escalar de verdad haría falta `ReadWriteMany`."*

**c) Borrar el servicio y recrearlo desde el YAML:**

```bash
kubectl delete svc nginx-ga110
kubectl delete deploy nginx-ga110
kubectl create -f nginx-ga110.yaml
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
curl http://NUEVA_IP
```

🎙️ *"El fichero contiene el Deployment; lo aplico y vuelvo a exponer el Service. La página **sigue personalizada**: el dato está en el PVC, que sobrevive al borrado del Deployment y del Service.Esta es la diferencia clave respecto al Demo 1."*

---

### 3.10 💰 Ahorro al terminar el bloque 1

```bash
gcloud container clusters delete ga110-cluster-estandar --zone=us-central1-a --quiet
```

Con esta orden desaparecen a la vez: el nodo, su disco, el PVC de 30 Gi, el
LoadBalancer y su IP efímera. **No hace falta borrar nada más.**

🎙️ *"Borro el clúster completo. Así libero el management fee, el nodo, el disco de 30 gigas y la regla del balanceador de una sola vez."*

---

## 4. Bloque 2 — apartados 10-11: Ghost en Cloud Run

**Vídeo 2.** No hay clúster: Cloud Run es serverless. Duración estimada: 30 min.

### 4.1 Apartado 10 — imagen, registro y despliegue serverless
> **🖥️ Vía consola web (preferida).** *Artifact Registry → Repositorios → Crear* →
> `blogserver-ga110`, formato Docker, `us-central1`. Subir la imagen exige Docker (no hay
> botón *push*), así que esa parte va en Cloud Shell. *Cloud Run → Crear servicio* → imagen
> del repo, **puerto 2368**, sin autenticación y, en *Variables y secretos*, `url` y
> `NODE_ENV=production`. La URL pública sale en la consola.
>
> **💻 La vía Cloud Shell original se conserva justo debajo.**


**1️⃣ Descargar y publicar la imagen:**

```bash
docker pull ghost:5

gcloud artifacts repositories create blogserver-ga110 \
  --repository-format=docker --location=us-central1 \
  --description="Ghost para la Practica 9"

gcloud auth configure-docker us-central1-docker.pkg.dev

docker tag ghost:5 us-central1-docker.pkg.dev/stunning-hull-435611-a1/blogserver-ga110/ghost:ga110
docker push us-central1-docker.pkg.dev/stunning-hull-435611-a1/blogserver-ga110/ghost:ga110
```

**Por qué `ghost:5` y no `latest`:** fijamos una major estable para que la demo sea
reproducible. Ghost 6.x exige MySQL 8 y servicios adicionales; con 5.x basta MySQL
para el apartado 11. De todos modos usaremos MySQL, no PostgreSQL.

**2️⃣ Desplegar en Cloud Run:**

```bash
gcloud run deploy blogserver-ga110 \
  --image=us-central1-docker.pkg.dev/stunning-hull-435611-a1/blogserver-ga110/ghost:ga110 \
  --region=us-central1 --platform=managed \
  --port=2368 --allow-unauthenticated --quiet

URL=$(gcloud run services describe blogserver-ga110 --region=us-central1 --format='value(status.url)')
gcloud run services update blogserver-ga110 --region=us-central1 \
  --set-env-vars="url=$URL,NODE_ENV=production,database__client=sqlite3,database__connection__filename=/var/lib/ghost/content/data/ghost.db" \
  --quiet
echo "$URL"
```

**Por qué el puerto 2368:** es el puerto por defecto de Ghost. Cloud Run escucha en
el puerto que le indicas con `--port` y lo expone en 443. Si dejas el 8080 de
Cloud Run sin decirle a Ghost que escuche ahí, verás el mensaje
**"We'll be right back"**. Aquí decidimos el 2368 y se lo pasamos a Cloud Run.

**Por qué la variable `url`:** Ghost genera los enlaces absolutos del blog con ese
valor. Sin ella, los enlaces apuntan a `localhost:2368` y el panel `/ghost` no
termina de funcionar.

⚠️ **Gotcha real con `ghost:5.130.6`:** esta imagen **no usa SQLite por defecto**;
si solo pones `url` y `NODE_ENV`, intenta conectar con MySQL en
`127.0.0.1:3306` y el servicio devuelve 503. Hay que forzar
`database__client=sqlite3` **y** `database__connection__filename=...`. El primer
arranque tarda ~2 min en crear las tablas (503 con "We'll be right back" mientras
tanto); espera a ver `HTTP 200` antes de grabar. En el apartado 11 estas dos
variables se sustituyen por las de Cloud SQL.

🎙️ *"Publico la imagen en Artifact Registry y la despliego en Cloud Run sin crear ninguna máquina virtual. Configuro el puerto 2368, que es el que espera Ghost, y la variable url con la URL pública para evitar el mensaje 'We'll be right back'."*

---

### 4.2 🎙️ Demo 3 — justo al terminar el apartado 10

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 2 → Demo 3.

**Pasos:**

```bash
echo "$URL"                 # abre en el navegador
# Añade /ghost al final: crea la cuenta de administrador
# Escribe un post y publícalo
# Fuerza una revisión nueva (reinicio lógico):
gcloud run services update blogserver-ga110 --region=us-central1 \
  --set-env-vars="url=$URL,NODE_ENV=production" --quiet
# Vuelve a abrir /ghost
```

🎙️ *"Abro la URL pública: el blog funciona. Añado `/ghost`, creo la cuenta de administrador y publico un contenido. Ahora despliego una revisión nueva, que es el equivalente a reiniciar el servicio: el asistente de configuración vuelve a aparecer. El contenido se ha perdido porque Ghost estaba usando SQLite dentro del contenedor, y el filesystem de Cloud Run es efímero."*

**Preguntas respondidas en el vídeo:**
- **Puerto:** 2368 (declarado con `--port=2368`).
- **Coste:** Cloud Run con 0 peticiones cuesta 0 €; una MV `e2-micro` sería ~0,0084 $/h (≈6 $/mes) y un GKE con nodo ~0,0167 $/h + cuota de clúster. Aquí solo pagas cuando hay peticiones.

---

### 4.3 Apartado 11 — redeploy con base de datos persistente
> **🖥️ Vía consola web (preferida).** *SQL → Crear instancia* → MySQL 8.0, Enterprise,
> `db-f1-micro`, zonal, 10 GB SSD, IP pública y redes autorizadas `0.0.0.0/0` (solo
> laboratorio). Pega ahí la contraseña generada en local. Luego *SQL → Bases de datos →
> Crear* → `ghostdb`. En *Cloud Run → blogserver-ga110 → Editar y desplegar nueva revisión
> → Variables y secretos* añade las seis variables del enunciado.


**1️⃣ Crear Cloud SQL (solo para este apartado):**

```bash
DB_PASS=$(openssl rand -hex 12)   # 24 caracteres hexadecimales, sin símbolos raros

gcloud sql instances create blogdb-ga110 \
  --database-version=MYSQL_8_0 \
  --edition=ENTERPRISE \
  --tier=db-f1-micro \
  --availability-type=zonal \
  --storage-size=10GB --storage-type=SSD \
  --region=us-central1 \
  --assign-ip \
  --authorized-networks=0.0.0.0/0 \
  --root-password="$DB_PASS" \
  --quiet

gcloud sql databases create ghostdb --instance=blogdb-ga110
DB_IP=$(gcloud sql instances describe blogdb-ga110 \
  --format='value(ipAddresses[0].ipAddress)')
echo "$DB_IP"
```

**Por qué estas elecciones:**
- **`db-f1-micro`, Enterprise, zonal**: es la instancia más barata (~0,0105 $/h).
  No tiene SLA, pero es un laboratorio.
- **MySQL 8.0**: es lo que soporta Ghost en producción; el enunciado admite
  `mysql` o `postgres`, pero elegimos `mysql` por compatibilidad real.
- **IP pública con red autorizada `0.0.0.0/0`**: evita un conector de VPC
  (otro recurso facturable). Es una decisión **solo de laboratorio**; en producción
  se usaría IP privada + Cloud SQL Auth Proxy. Lo dice el vídeo.
- Contraseña generada en local y guardada en variable: no se escribe en ningún
  fichero del vault.

**2️⃣ Borrar y volver a desplegar Cloud Run con las variables del enunciado:**

```bash
gcloud run services delete blogserver-ga110 --region=us-central1 --quiet

gcloud run deploy blogserver-ga110 \
  --image=us-central1-docker.pkg.dev/stunning-hull-435611-a1/blogserver-ga110/ghost:ga110 \
  --region=us-central1 --platform=managed \
  --port=2368 --allow-unauthenticated --quiet

URL2=$(gcloud run services describe blogserver-ga110 --region=us-central1 --format='value(status.url)')

gcloud run services update blogserver-ga110 --region=us-central1 \
  --set-env-vars="url=$URL2,NODE_ENV=production,database__client=mysql,database__connection__host=$DB_IP,database__connection__user=root,database__connection__password=$DB_PASS,database__connection__database=ghostdb" \
  --quiet
echo "$URL2"
```

Variables exigidas por el enunciado, todas presentes: `url`,
`database__client`, `database__connection__host`, `__user`, `__password`,
`__database`.

---

### 4.4 🎙️ Demo 4 — justo al terminar el apartado 11

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 2 → Demo 4.

**Paso previo imprescindible:** la BD `ghostdb` acaba de crearse y está vacía. Entra
en `URL2/ghost`, crea la cuenta de administrador y publica un post **ahora**, en la
instancia MySQL. Sin ese paso no habría nada que persistiera.

Luego sí:

```bash
echo "$URL2"
# 1) Abrir /ghost y crear cuenta + post en MySQL (paso previo)
# 2) Borrar y volver a desplegar el servicio apuntando a la MISMA instancia:
URL2=$(gcloud run services describe blogserver-ga110 --region=us-central1 --format='value(status.url)')
gcloud run services delete blogserver-ga110 --region=us-central1 --quiet
# ... volver a desplegar con las mismas 6 variables (bloque del apartado 11) ...
# 3) Abrir /ghost otra vez → la cuenta YA existe; el post sigue publicado
gcloud sql instances describe blogdb-ga110 --format='value(state)'   # RUNNABLE
```

🎙️ *"La base de datos MySQL estaba vacía, así que primero he creado la cuenta de administrador y publicado un contenido apuntando a Cloud SQL. Ahora borro el servicio y lo vuelvo a desplegar contra la misma instancia: la cuenta y el post siguen ahí, están en MySQL, no en el contenedor. El coste sí ha subido: Cloud Run sigue costando cero sin peticiones, pero Cloud SQL cuesta unas decenas de céntimos por hora. Un matiz importante: los posts y los usuarios persisten; los archivos que subas al blog seguirían siendo efímeros sin un bucket GCS."*

---

### 4.5 💰 Ahorro al terminar el bloque 2

**Borrar Cloud SQL primero** (es lo que factura):

```bash
gcloud sql instances delete blogdb-ga110 --quiet
gcloud run services delete blogserver-ga110 --region=us-central1 --quiet
gcloud artifacts repositories delete blogserver-ga110 --location=us-central1 --quiet
```

> No intentes "parar" la instancia: parada sigue cobrando la IP (~0,01 $/h).
> **Borrar es más barato.**

---

## 5. Bloque 3 — apartados 12-17: Axigen en GKE Autopilot

**Vídeo 3.** Duración estimada: 60 min. Termina con el clúster Autopilot borrado.

### 5.0 ✅ Vía realmente ejecutada (terminal local)

La imagen `axigen/axigen:10.4.3` trae un **CLI de provisioning** (`/prov-cli.py`
+ fichero YAML) que crea el dominio y las cuentas sin abrir el WebAdmin. Es
equivalente al asistente `/install` y evita depender de la vista previa web:

1. Contenedor de trabajo con volumen en host para poder tocar los ficheros:

   ```bash
   docker run -dt --name axigen-build --hostname axigen-ga110 \
     -e ADMIN_PASSWORD='Ga110Admin2026' \
     -v /tmp/p9_final_var:/axigen/var \
     -p 9000:9000 -p 443:443 -p 25:25 axigen/axigen:10.4.3
   docker exec axigen-build sh -c 'touch /axigen/var/filters/wmfilter.sieve && \
     chown axigen:axigen /axigen/var/filters/wmfilter.sieve'
   ```

   ⚠️ El fichero sieve **debe existir y estar vacío**: si `wmFilterTemplatePath`
   apunta a un `.txt`, `create domain` falla y la BD queda a medias (el dominio
   no se registra en `axigen.cfg` y luego aparece `Directory not empty`).

2. Provisioning (guardado en `~/p9_axigen/provisioning.yaml`):

   ```yaml
   create domain name prueba.org domainLocation /axigen/var/domains/prueba.org wmFilterTemplatePath /axigen/var/filters/wmfilter.sieve postmasterPassword Ga110Post2026:
   update domain name prueba.org:
     add account name ana password Ga110Ana2026:
     add account name pepe password Ga110Pepe2026:
     add account name maria password Ga110Maria2026:
     set showWebmailLogin yes:
   config server:
     config smtp-incoming:
       add listener address 0.0.0.0:25:
     config webmail:
       add listener address 0.0.0.0:443:
         set sslEnable yes:
         config sslcontrol:
           set certFile /axigen/var/axigen_cert.pem:
           set dhParamFile /axigen/var/axigen_dh.pem:
       set showDomainList yes:
   save config:
   ```

   ```bash
   docker exec axigen-build python3 /prov-cli.py -P Ga110Admin2026 /provisioning.yaml
   ```

3. ⚠️ **Gotcha crítico 2:** el `axigen.cfg` recién creado solo trae
   `services = (log processing cli webadmin)`. Sin SMTP/WebMail no hay listeners
   aunque los hayas añadido. Hay que editar la línea 2:

   ```bash
   docker exec axigen-build sh -c "sed -i '2s/.*/    services = (log processing smtpIncoming smtpOutgoing pop3 imap webmail cli webadmin)/' /axigen/var/run/axigen.cfg"
   docker restart axigen-build
   ```

4. Verificación local antes de publicar:

   ```bash
   # WebMail HTTPS y WebAdmin HTTP
   curl -ks -o /dev/null -w '%{http_code}\n' https://localhost:443/
   curl -s  -o /dev/null -w '%{http_code}\n' http://localhost:9000/
   ```

5. Imagen definitiva (`~/p9_axigen/Dockerfile`): copia `/axigen/var` configurado
   y una semilla en `/axigen/var-seed`, y corrige el propietario de `/axigen/var`
   porque es un VOLUME y Docker lo resetea a `root` (Axigen no puede escribir en
   `/axigen/var/queue` → `451 Internal queue access error`). El wrapper
   `entrypoint-ga110.sh` hace `chown -R axigen:axigen /axigen/var` y llama al
   entrypoint original.

   ```bash
   docker build -t mailserver-ga110 ~/p9_axigen
   docker tag mailserver-ga110 \
     us-central1-docker.pkg.dev/stunning-hull-435611-a1/mailserver-ga110/mailserver-ga110:ga110
   docker push \
     us-central1-docker.pkg.dev/stunning-hull-435611-a1/mailserver-ga110/mailserver-ga110:ga110
   ```

Credenciales de la demo: admin `Ga110Admin2026` (WebAdmin) y
`ana@prueba.org` / `Ga110Ana2026` (WebMail).

### 5.1 Apartado 12a — contenedor Axigen y WebAdmin (vía alternativa del enunciado)
> **⚠️ El enunciado pide literalmente Cloud Shell y la vista previa web es exclusiva de
> Cloud Shell.** No hay equivalente en la consola para el `docker run` ni para
> *Web Preview → puerto 9000*.
>
> **💻 Vía principal (por el enunciado): la que sigue.**


```bash
docker pull axigen/axigen:10.4.3
docker volume create axigen_data_ga110

docker run -dt --name axigen-ga110 --hostname axigen-ga110 \
  -v axigen_data_ga110:/axigen/var \
  -p 9000:9000 -p 443:443 -p 25:25 \
  axigen/axigen:10.4.3

docker ps -f name=axigen-ga110
```

Acceso: **Cloud Shell → Web Preview → Preview on port 9000**. Se abre el WebAdmin
en `http://localhost:9000/` y redirige a `/install`. Completa el asistente:
contraseña de administrador, dominio `prueba.org`, y crea las cuentas
**ana@prueba.org**, **pepe@prueba.org**, **maria@prueba.org**.

**Por qué `/axigen/var` y no `/var/opt/axigen`:** el PDF cita la ruta de las
versiones X2/X3 (CentOS). La imagen actual `axigen/axigen:10.4.3` (X4, Ubuntu)
usa `/axigen/var`. Lo comprobamos con `docker inspect` y se dice en el vídeo.

🎙️ *"La imagen oficial de Axigen guarda configuración y buzones en `/axigen/var`. Uso la vista previa de Cloud Shell en el puerto 9000, que es el WebAdmin, y creo las tres cuentas: Ana, Pepe y María, todas en el dominio prueba.org para que luego coincidan con el LDAP."*

---

### 5.2 Apartado 12b-c — `docker commit` y verificación (con el matiz del volumen)

El enunciado pide literalmente:

```bash
docker ps -f name=axigen-ga110
CID=$(docker ps -q -f name=axigen-ga110)
docker commit "$CID" mailserver-ga110-commit
docker images | grep mailserver
```

⚠️ **Gotcha crítico (nota 17 del PDF):** `docker commit` **no incluye** los datos
del volumen `/axigen/var`. Si publicaras esa imagen tal cual, las cuentas creadas
desaparecerían. Copiamos los datos al contexto de build y creamos la imagen
definitiva con un Dockerfile:

```bash
mkdir -p ~/p9_axigen/axigen-var
docker cp axigen-ga110:/axigen/var/. ~/p9_axigen/axigen-var/

cat > ~/p9_axigen/Dockerfile <<'EOF'
FROM axigen/axigen:10.4.3
# Copia para que el contenedor suelto del apartado 12c ya tenga las cuentas...
COPY axigen-var/ /axigen/var/
# ...y copia semilla para iniciar el PVC vacío del apartado 17.
COPY axigen-var/ /axigen/var-seed/
EOF

docker build -t mailserver-ga110 ~/p9_axigen
docker images | grep mailserver-ga110
```

**Por qué la doble copia:** `/axigen/var` sirve para el apartado 12c (contenedor
nuevo sin volumen); `/axigen/var-seed` sirve para que el `initContainer` del
apartado 17 llene el PVC la primera vez. Sin la semilla, montar un PVC vacío en
`/axigen/var` **ocultaría** las cuentas.

Verificación:

```bash
docker rm -f axigen-ga110
docker run -dt --name axigen-test -p 9000:9000 -p 25:25 mailserver-ga110
telnet localhost 9000
# Debe responder con el WebAdmin (NO el asistente /install)
```

🎙️ *"He ejecutado el `docker commit` que pide el enunciado, pero ese commit no guarda el volumen donde Axigen tiene las cuentas. Por eso he copiado los datos y he construido la imagen definitiva con un Dockerfile: así el contenedor nuevo sí reconoce a Ana, Pepe y María, como demuestra el telnet al puerto 9000."*

---

### 5.3 Apartado 13 — publicar en Artifact Registry
> **🖥️ Vía consola web (preferida).** *Artifact Registry → Repositorios → Crear* →
> `mailserver-ga110`, Docker, `us-central1`. El `docker tag/push` sigue en Cloud Shell
> porque una imagen local no se puede subir desde la UI.


```bash
gcloud artifacts repositories create mailserver-ga110 \
  --repository-format=docker --location=us-central1 \
  --description="Servidor de correo Axigen para la Practica 9"

gcloud auth configure-docker us-central1-docker.pkg.dev

docker tag mailserver-ga110 \
  us-central1-docker.pkg.dev/stunning-hull-435611-a1/mailserver-ga110/mailserver-ga110:ga110
docker push \
  us-central1-docker.pkg.dev/stunning-hull-435611-a1/mailserver-ga110/mailserver-ga110:ga110
```

---

### 5.4 Apartados 14-15 — clúster Autopilot y despliegue
> **🖥️ Vía consola web (preferida).** *Kubernetes Engine → Clústeres → Crear* →
> **Autopilot**, región `us-central1`. Para el apartado 15 la consola es justo la vía que
> pide el enunciado: *Cargas de trabajo → + Implementar* → imagen `mailserver-ga110:ga110`
> → nombre `mailserver-ga110`.
>
> **💻 La vía Cloud Shell original se conserva justo debajo** como alternativa reproducible.


```bash
gcloud container clusters create-auto ga110-cluster-kubernetes \
  --region=us-central1 --quiet

gcloud container clusters get-credentials ga110-cluster-kubernetes --region=us-central1
kubectl get nodes -o wide
```

**Por qué `us-central1` y no otra región "más barata":** el precio de GKE es el
mismo en todas las zonas de una región, y Autopilot es regional. Elegimos
`us-central1` porque es de las regiones más baratas y ya tenemos allí el registro.
Lo argumentamos en el vídeo, que es lo que pregunta el enunciado.

**Despliegue literal por consola:** *Kubernetes Engine → Workloads → + Implementar*
→ seleccionar la imagen `mailserver-ga110:ga110` del repositorio → nombre
`mailserver-ga110` → desplegar.

**Equivalente reproducible por YAML** (recomendado para que los puertos y los
`requests` queden exactos; el fichero está en `manifiestos/mailserver-ga110.yaml`):

```bash
kubectl apply -f mailserver-ga110.yaml
kubectl get pods -w
```

**Por qué 1 vCPU / 2 Gi en Autopilot:** en Autopilot pagas por lo que pides, no por
nodos. Axigen necesita alrededor de 2 GB para arrancar; bajar a 1 Gi produce
`CrashLoopBackOff`. `requests == limits` porque Autopilot no admite `limits`
superiores a `requests`.

---

### 5.5 Apartado 16 — exponer 25, 443 y 9000 + puerto alternativo
> **🖥️ Vía consola web (preferida).** *Servicios e ingress → Crear servicio* →
> **LoadBalancer**, selector `app=mailserver-ga110` y cuatro puertos: 25, 2525→25, 443 y
> 9000. La IP y los puertos se leen en la sección *Ingress y Servicios*.


💻 Manifiesto del Service (guárdalo como `mail-svc.yaml`):

```bash
cat > mail-svc.yaml <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: mailserver-ga110
spec:
  type: LoadBalancer
  selector:
    app: mailserver-ga110
  ports:
    - name: smtp
      port: 25
      targetPort: 25
    - name: smtp-alt
      port: 2525
      targetPort: 25
    - name: webmail
      port: 443
      targetPort: 443
    - name: webadmin
      port: 9000
      targetPort: 9000
EOF

kubectl apply -f mail-svc.yaml
kubectl get svc mailserver-ga110 -w
```

**Por qué el 2525:** GCP bloquea el puerto 25 para conexiones salientes; el
enunciado pide "configurar un puerto alternativo al 25 para telnet desde equipos
remotos". Mapeamos `2525 → 25` en el balanceador. En la sección
*Ingress y Servicios* de la consola verás los cuatro puertos con su IP.

---

### 5.6 🎙️ Demo 5 — justo al terminar el apartado 16

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 3 → Demo 5.

```bash
IP=$(kubectl get svc mailserver-ga110 -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "$IP"
telnet "$IP" 2525
```

Dentro de telnet (usa `HELO` para evitar la espera del `EHLO` multilinea):

```text
HELO prueba.org
MAIL FROM:<ga110@prueba.org>
RCPT TO:<ana@prueba.org>
DATA
Subject: Prueba Practica 9

Hola Ana, este correo sale por telnet.
.
QUIT
```

⚠️ **Greylisting:** el primer `DATA` puede devolver
`451 Temporary rejected by greylisting`. Es normal: repite la misma secuencia
(`MAIL FROM` + `RCPT TO` + `DATA`) a los pocos segundos y el correo entra con
`250 Mail queued for delivery`.

🎙️ *"Creo la cuenta ga110 y desde Cloud Shell hago telnet a la IP del balanceador en el puerto 2525, que redirige al 25 del contenedor. Escribo MAIL FROM y RCPT TO hacia Ana. Para verificar que ha llegado, entro en WebMail en el puerto 443 con la cuenta de Ana y actualizo la bandeja: el mensaje aparece ahí."*

---

### 5.7 Apartado 17 — persistencia del correo
> **🖥️ Vía consola web (preferida).** *Almacenamiento → PVC → Crear* → `axigen-disk`,
> 10 Gi; luego *Cargas de trabajo → mailserver-ga110 → Ver/Editar YAML* y añade `volumes`,
> el `initContainer` y los `volumeMounts`. La verificación `df -h` se hace en Cloud Shell.


```bash
kubectl apply -f manifiestos/pvol-claim-mail.yaml
kubectl apply -f manifiestos/mailserver-ga110-pvc.yaml
kubectl get pods -w
kubectl exec -it $(kubectl get pod -l app=mailserver-ga110 -o name | cut -d/ -f2) -- df -h
```

** Qué pasa aquí:** el `initContainer` copia `/axigen/var-seed` al PVC **solo si
el PVC está vacío**; el contenedor principal monta ese mismo PVC en `/axigen/var`.
Por tanto las cuentas Ana/Pepe/María siguen existiendo y los correos nuevos se
escriben en el disco.

> ⚠️ **Gotcha real:** copiar la semilla *en cada arranque* (`cp -a ...` sin
> condición) sobrescribe `messages/00.hsf` y borra el correo recibido al
> reiniciar: `grep -rl ... | wc -l` pasa de `4` a `0`. La orden correcta del
> `initContainer` es:
>
> ```yaml
> command: ["sh", "-c", "if [ ! -d /axigen/var/domains/prueba.org ]; then cp -a /axigen/var-seed/. /axigen/var/; fi; chown -R 220:220 /axigen/var"]
> ```
>
> Además, con `ReadWriteOnce` y Autopilot, si el pod antiguo está en otro nodo el
> nuevo puede quedarse en `Init:0/1` hasta que el disco se desconecta: hay que
> esperar (no es un error de la imagen).

Comprobación (resultado real: `4` ficheros antes y `4` después):

```bash
# Envía un correo NUEVO ya con el PVC montado, asunto p9-persistente-ga110
POD=$(kubectl get pods -l app=mailserver-ga110 -o json | \
  jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase=="Running") | .metadata.name' | head -1)
kubectl exec "$POD" -- sh -c 'grep -rl "p9-persistente-ga110" /axigen/var/domains/prueba.org 2>/dev/null | wc -l'
kubectl delete pod "$POD"
kubectl rollout status deployment/mailserver-ga110 --timeout=300s
POD=$(kubectl get pods -l app=mailserver-ga110 -o json | \
  jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase=="Running") | .metadata.name' | head -1)
kubectl exec "$POD" -- sh -c 'grep -rl "p9-persistente-ga110" /axigen/var/domains/prueba.org 2>/dev/null | wc -l'
# Vuelve a abrir WebMail con ana@prueba.org → el correo sigue ahí
```

---

### 5.8 🎙️ Demo 6 — justo al terminar el apartado 17

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 3 → Demo 6.

🎙️ *"Sí se puede acceder desde mi equipo local: el Service es de tipo LoadBalancer y tiene IP pública; si fuera ClusterIP, o si una regla de firewall bloqueara mi IP, solo funcionaría desde Cloud Shell. La persistencia la he conseguido con un PVC de 10 GB montado en `/axigen/var`, más un initContainer que siembra las cuentas solo la primera vez —ojo, si copiara la semilla en cada arranque sobrescribiría el buzón—. Reinicio el pod y el correo `p9-persistente-ga110` sigue ahí: 4 ficheros antes y 4 después. Para una copia de seguridad bastaría un snapshot del disco del PVC o un `kubectl cp` de `/axigen/var` a Cloud Storage."*

---

### 5.9 💰 Ahorro al terminar el bloque 3

```bash
gcloud container clusters delete ga110-cluster-kubernetes --region=us-central1 --quiet
gcloud artifacts repositories delete mailserver-ga110 --location=us-central1 --quiet
docker rm -f axigen-test 2>/dev/null || true
```

🎙️ *"Borro el clúster Autopilot y su balanceador. En Autopilot la factura son los recursos que he pedido para el pod; al borrar el clúster dejo de pagarlos y el crédito gratuito queda libre para el siguiente clúster."*

---

## 6. Bloque 4 — apartados 18-21: LDAP en GKE Standard

**Vídeo 4.** Duración estimada: 50 min. Termina con coste cero.

### 6.1 Apartado 18 — probar OpenLDAP y phpLDAPadmin en Cloud Shell
> **⚠️ El enunciado pide literalmente Cloud Shell** para los `docker run` locales de
> OpenLDAP y phpLDAPadmin. No hay botón en la consola para esos contenedores; se mantiene
> como vía principal. En esta sesión se han ejecutado **en el terminal local** con los
> mismos comandos (preferencia del usuario); `https://localhost:9000/` responde `200`.
>
> **Gotcha real:** si quedan contenedores de Axigen de bloques anteriores, el puerto
> `8443` está ocupado y `docker run` falla con *"Bind for 0.0.0.0:8443 failed: port is
> already allocated"*. Limpiar antes con
> `for c in $(docker ps -a --format '{{.Names}}' | grep '^axigen-'); do docker rm -f "$c"; done`.


```bash
docker pull osixia/openldap
docker pull osixia/phpldapadmin

docker run --name openldap-ga110-local \
  --env LDAP_ORGANISATION="CloudAdmins" \
  --env LDAP_DOMAIN="prueba.org" \
  --env LDAP_ADMIN_PASSWORD="Admin" \
  --detach osixia/openldap

IP_LDAP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' openldap-ga110-local)
echo "$IP_LDAP"

# El enunciado pone -p 8443:443; añado además 9000:443 porque
# Web Preview de Cloud Shell solo ofrece ciertos puertos (9000 sí).
docker run -p 8443:443 -p 9000:443 \
  -e PHPLDAPADMIN_LDAP_HOSTS="$IP_LDAP" \
  -d --name phpldapadmin-ga110-local osixia/phpldapadmin
```

Abrir **Web Preview → puerto 9000** y entrar con:

- Login: `cn=admin,dc=prueba,dc=org`
- Password: `Admin`

🎙️ *"Primero lo pruebo en Cloud Shell con los contenedores sueltos. El dominio es prueba.org, la organización CloudAdmins y la contraseña de administrador es Admin, tal como pide el enunciado. Mapeo también el 9000 porque la vista previa de Cloud Shell no ofrece el 8443."*

---

> Nota: se han fijado las tags de `osixia/openldap:1.5.0` y
> `osixia/phpldapadmin:latest` para que coincidan con la imagen usada por
> `ldapsearch` en el apartado 21. El `docker push` avisa de
> *"Not all multiplatform-content is present"*: es normal, solo se sube la capa
> amd64 y la imagen funciona correctamente en GKE.

### 6.2 Apartado 19 — publicar las imágenes
> **🖥️ Vía consola web (preferida).** *Artifact Registry → Repositorios → Crear* →
> `ldap-ga110`, Docker, `us-central1`. Los `docker tag/push` siguen en Cloud Shell.


```bash
gcloud artifacts repositories create ldap-ga110 \
  --repository-format=docker --location=us-central1 \
  --description="OpenLDAP y phpLDAPadmin para la Practica 9"

gcloud auth configure-docker us-central1-docker.pkg.dev

docker tag osixia/openldap \
  us-central1-docker.pkg.dev/stunning-hull-435611-a1/ldap-ga110/openldap-ga110:ga110
docker tag osixia/phpldapadmin \
  us-central1-docker.pkg.dev/stunning-hull-435611-a1/ldap-ga110/phpldapadmin-ga110:ga110

docker push us-central1-docker.pkg.dev/stunning-hull-435611-a1/ldap-ga110/openldap-ga110:ga110
docker push us-central1-docker.pkg.dev/stunning-hull-435611-a1/ldap-ga110/phpldapadmin-ga110:ga110
```

---

### 6.3 Apartado 20 — recrear `ga110-cluster` y desplegar LDAP
> **🖥️ Vía consola web (preferida).** *Kubernetes Engine → Clústeres → Crear* →
> **Standard**, `ga110-cluster`, `us-central1-a`, 1 nodo `e2-small`, 20 GB. Después
> *Crear desde YAML* para los tres manifiestos y *Servicios e ingress → Crear servicio →
> LoadBalancer :443* para phpLDAPadmin.


```bash
gcloud container clusters create ga110-cluster \
  --zone=us-central1-a \
  --num-nodes=1 \
  --machine-type=e2-small \
  --disk-size=20 --disk-type=pd-standard \
  --no-enable-autoscaling --quiet

gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl get nodes -o wide
```

**Por qué el nombre `ga110-cluster`:** el apartado 20 dice desplegar en
`login-cluster`. Como el apartado 1 pidió `login-cluster-estandar` y el 14
`login-cluster-kubernetes`, recreamos el estándar con el nombre literal del
apartado 20. Así las tres denominaciones del enunciado aparecen en el vídeo.

```bash
kubectl apply -f manifiestos/pvol-claim-ldap.yaml
kubectl apply -f manifiestos/openldap-ga110.yaml
kubectl apply -f manifiestos/phpldapadmin-ga110.yaml

kubectl get pods -w
kubectl get svc -w
```

**Configuración adicional crítica:** `PHPLDAPADMIN_LDAP_HOSTS=ga110-openldap`.
Dentro del clúster, el DNS de Kubernetes resuelve el nombre corto del Service en
el mismo namespace (`default`). Si pusieras la IP del pod de Cloud Shell, al
reiniciarse cambiaría y phpLDAPadmin dejaría de conectar.

Acceso: `https://IP_DEL_LB` (acepta el certificado autofirmado) con
`cn=admin,dc=prueba,dc=org` / `Admin`.

---

### 6.4 🎙️ Demo 7 — justo al terminar el apartado 20

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 4 → Demo 7.

🎙️ *"Sí he podido desplegarlo en el clúster `ga110-cluster`, que es el estándar que he recreado después de borrar el Autopilot; no ha hecho falta crear uno distinto. Lo que sí ha sido imprescindible es decirle a phpLDAPadmin dónde está OpenLDAP mediante el DNS interno del Service `ga110-openldap`; sin esa variable, ambos pods están corriendo pero la web no conecta."*

---

### 6.5 Apartado 21 — crear Ana, Pepe y María
> **🖥️ Vía consola web (preferida).** Aquí ya estás dentro de phpLDAPadmin, que es una
> interfaz web: *Create new entry → User Account*. Es el apartado más "consola" de toda
> la práctica.


En phpLDAPadmin: *Create new entry* → **User Account** en la raíz
`dc=prueba,dc=org`, tres veces, con nombres Ana, Pepe y María. Anota los DN
resultantes (`cn=ana,dc=prueba,dc=org`, etc.).

---

### 6.6 🎙️ Demo 8 — justo al terminar el apartado 21

> Guion completo: `Guion_Demo_Practica_9.md` → Vídeo 4 → Demo 8.

```bash
kubectl delete pod -l app=ga110-openldap
kubectl get pods -w

# El administrador ve los tres DNs
kubectl run ldap-list --rm -it --restart=Never \
  --image=osixia/openldap:1.5.0 -- \
  ldapsearch -x -H ldap://ga110-openldap -b "dc=prueba,dc=org" \
  -D "cn=admin,dc=prueba,dc=org" -w Admin dn

# Usuario REGISTRADO con su contraseña correcta → dn:cn=ana,dc=prueba,dc=org
kubectl run ldap-check --rm -it --restart=Never \
  --image=osixia/openldap:1.5.0 -- \
  ldapwhoami -x -H ldap://ga110-openldap \
  -D "cn=ana,dc=prueba,dc=org" -w Ga110Ana2026

# Usuario REGISTRADO con contraseña equivocada → Invalid credentials (49)
kubectl run ldap-bad --rm -it --restart=Never \
  --image=osixia/openldap:1.5.0 -- \
  ldapwhoami -x -H ldap://ga110-openldap \
  -D "cn=ana,dc=prueba,dc=org" -w Equivocada
```

🎙️ *"La persistencia son dos PVC: uno para `/var/lib/ldap` y otro para `/etc/ldap/slapd.d`. Reinicio el pod de OpenLDAP y las tres cuentas siguen ahí. Con `ldapsearch` como administrador veo los tres DN; con `ldapwhoami`, Ana se autentica con su contraseña correcta y devuelve `dn:cn=ana,dc=prueba,dc=org`, mientras que con una contraseña equivocada recibe `Invalid credentials` (código 49). Así verifico tanto el éxito como el rechazo."*

> **Gotcha:** un `ldapsearch` con base `dc=prueba,dc=org` hecho **como Ana** puede
> devolver `result: 32 No such object` por las ACL por defecto de `osixia/openldap`,
> aunque el bind haya funcionado. Para probar autenticación usa `ldapwhoami`; para
> listar el árbol usa `ldapsearch` con el administrador.

---

### 6.7 💰 Ahorro al terminar el bloque 4

> En esta sesión **no se borra este último bloque** (petición del usuario): quedan
> el clúster `ga110-cluster`, los dos PVC, el balanceador y el repositorio
> `ldap-ga110`. Sí se borró previamente el clúster Autopilot del apartado 17.
> Para dejar coste cero más adelante:

```bash
gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet
gcloud artifacts repositories delete ldap-ga110 --location=us-central1 --quiet
docker rm -f openldap-ga110-local phpldapadmin-ga110-local 2>/dev/null || true
```

---

## 7. Limpieza final y verificación

```bash
gcloud container clusters list
gcloud compute disks list --filter='zone:us-central1-a'
gcloud compute addresses list
gcloud compute firewall-rules list --filter='name~ga110'
gcloud sql instances list
gcloud run services list --platform=managed
gcloud artifacts repositories list
```

Resultado esperado: **nada** de lo anterior. Solo se conservan la red `default`,
las reglas `default-*` y el IAM del profesor. Revisa además *Facturación →
Informes* para confirmar que no hay cargos pendientes.

---

## 8. Guiones de vídeo

El guion completo, con el texto literal 🎙️ y los pasos de pantalla sincronizados,
está en **`Guion_Demo_Practica_9.md`**. Resumen:

| Vídeo | Apartados | Bloques 🎙️ |
|---|---|---|
| 1 | 1-9 | Demo 1 (Service / Deployment /todo), Demo 2 (PVC, réplicas, recrear) |
| 2 | 10-11 | Demo 3 (URL, /ghost, puerto, coste), Demo 4 (BD persistente) |
| 3 | 12-17 | Demo 5 (telnet → Ana), Demo 6 (acceso, persistencia, backup) |
| 4 | 18-21 | Demo 7 (cluster + DNS), Demo 8 (persistencia + ldapwhoami) |

---

## 9. Anexo A — Gotchas

| Síntoma | Causa | Solución |
|---|---|---|
| `--disk-size=10` al crear GKE | Mínimo real 16 GB | Usar 20 GB |
| Pods `Pending` / `MemoryPressure` | `e2-micro` (1 GB) no basta para DaemonSets | `e2-small` como mínimo |
| "We'll be right back" en Ghost | Falta `url` / puerto mal declarado | `--port=2368` + `url=<URL pública>` |
| Ghost 503 con `ECONNREFUSED 127.0.0.1:3306` | `ghost:5.130.6` intenta MySQL por defecto | `database__client=sqlite3` + `database__connection__filename=...` (y esperar ~2 min al primer arranque) |
| Ghost pierde la cuenta al reiniciar | SQLite dentro del contenedor | Cloud SQL + `database__client=mysql` |
| `docker commit` no conserva a Ana/Pepe/María | Datos en volumen `/axigen/var` | `docker cp` + Dockerfile con `/axigen/var` y `/axigen/var-seed` |
| `create domain` falla y aparece `Directory not empty` | `wmFilterTemplatePath` apunta a un `.txt` que no es sieve | Crear un `wmfilter.sieve` vacío y usar esa ruta |
| Dominio desaparece al reiniciar | Falta `save config` tras el provisioning | Ejecutar `save config` en la CLI |
| WebMail/SMTP no abren puertos aunque haya listeners | `services = (log processing cli webadmin)` por defecto | Añadir `smtpIncoming smtpOutgoing pop3 imap webmail` en `axigen.cfg` |
| `451 Internal queue access error` al enviar correo | `/axigen/var` es VOLUME y Docker lo resetea a `root` | Entrypoint wrapper con `chown -R axigen:axigen /axigen/var` |
| `DATA` devuelve `451 Temporary rejected by greylisting` | Greylisting de Axigen en el primer intento | Repetir `MAIL FROM` + `RCPT TO` + `DATA` a los segundos |
| PVC vacío oculta las cuentas de Axigen | Montar sobre `/axigen/var` | `initContainer` que copia desde `/axigen/var-seed` |
| El correo desaparece al reiniciar el pod | Seed copiado en cada arranque | Copiar solo si no existe `/axigen/var/domains/prueba.org` |
| telnet al puerto 25 desde fuera falla | GCP restringe el 25 | Service expone `2525 → 25` |
| `ReadWriteOnce` con 2 réplicas en 1 nodo | Sí funciona (mismo nodo) | Con varios nodos haría falta `ReadWriteMany` |
| `docker run -p 8443:443` falla | Contenedores Axigen de bloques anteriores ocupan el puerto | Borrar los contenedores `axigen-*` antes |
| phpLDAPadmin no conecta en K8s | IP del contenedor local cambia | `PHPLDAPADMIN_LDAP_HOSTS=ga110-openldap` |
| `ldapsearch` como Ana da `32 No such object` | ACL por defecto de `osixia/openldap` | Usar `ldapwhoami` para autenticar; `ldapsearch` con el admin para listar |
| Cloud SQL "parada" sigue cobrando | La IP sigue asignada | Borrar la instancia |
| Segundo clúster cobra management fee | El crédito cubre solo uno | Borrar antes de crear el siguiente |

---

## 10. Anexo B — Respuestas cortas

**¿Por qué se mantiene la personalización al borrar solo el Service?** Porque el
Service solo enruta; el fichero está en el pod/PVC.

**¿Qué efecto tiene borrar el Deployment?** Elimina ReplicaSet y pods; se crean
pods nuevos desde la imagen. Sin PVC se pierde el dato; con PVC se mantiene.

**¿Configuración adicional para nginx-disk?** PVC + `volumes.persistentVolumeClaim`
+ `volumeMounts`.

**¿Qué pasa al incrementar réplicas?** En 1 nodo arrancan las dos compartiendo el
PVC; en varios nodos la segunda queda `Pending` (RWO).

**¿Puerto de Ghost?** 2368, declarado con `--port=2368`.

**¿Coste de Cloud Run frente a MV/GKE?** 0 € sin peticiones; MV ~0,0084 $/h;
GKE ~0,0167 $/h de nodo + management fee.

**¿Sube el coste con Cloud SQL?** Sí: ~0,0105 $/h + almacenamiento; es la partida
más cara del bloque 2.

**¿Cómo verificar que el correo llegó a Ana?** WebMail en el puerto 443 con su
cuenta, o `kubectl exec` y revisar el maildir en `/axigen/var`.

**¿Acceso local o solo Cloud Shell?** Local: el Service es `LoadBalancer` con IP
pública. Con `ClusterIP` o firewall restrictivo, solo Cloud Shell.

**¿Copia de seguridad de los correos?** Snapshot del PVC o `kubectl cp` de
`/axigen/var` a Cloud Storage.

**¿LDAP en `ga110-cluster`?** Sí, recreado como `ga110-cluster`; no hizo falta uno
distinto.

**¿Cómo verificar usuarios LDAP?** `ldapsearch` con el DN correcto → éxito; con
credenciales equivocadas → `Invalid credentials`.

---

## 11. Anexo C — Checklist de recursos

| Bloque | Crear | Borrar al terminar |
|---|---|---|
| 1 | `ga110-cluster-estandar`, PVC `nginx-disk`, LB `nginx-ga110` | Clúster (arrastra todo) |
| 2 | Repo `blogserver-ga110`, Cloud Run, Cloud SQL `blogdb-ga110` | Cloud SQL → Cloud Run → repo |
| 3 | Repo `mailserver-ga110`, clúster `ga110-cluster-kubernetes`, PVC `axigen-disk`, LB correo | Clúster → repo → contenedores locales |
| 4 | Repo `ldap-ga110`, clúster `ga110-cluster`, PVC `ldap-data`/`ldap-config`, LB `ga110-phpldapadmin` | Clúster → repo → contenedores locales |

**No borrar nunca:** red `default`, reglas `default-*`, IAM de `jsanjuan@ual.es`.

---

## Enlaces

- `Guion_Demo_Practica_9.md`
- `README.md`
- `manifiestos/`
- Práctica 8: `~/ARSO/Practica_8/Guia_Practica_8_ARSO.md`
