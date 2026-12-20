---
title: Paso a paso — Vídeos 1 y 2 con guion integrado y borrado final
tags:
  - arso
  - gcp
  - practica
  - guion
  - gke
  - coste
tipo: procedimiento
created: 2026-11-21
updated: 2026-11-21
---

# Sesión de hoy — Apartados 1-13, guion integrado y borrado final

Documento de **ejecución en caliente**. Cada paso lleva debajo la frase exacta que tienes
que decir (🎙️), **justo cuando termina la parte correspondiente**. No hace falta ir al final
del archivo ni cambiar de documento.

Las preguntas están agrupadas en los **dos bloques que exige el enunciado**:

1. **Finalizando el apartado 7** (vídeo 1): los tres servicios funcionando + configuración
   de Mosquitto + coste serverless sin peticiones.
2. **Después del apartado 11** y **después del apartado 13** (vídeo 2): las seis preguntas
   del bloque de Kubernetes.

**Coste objetivo de toda la sesión:** ≈ **0,20-0,35 $ (0,20-0,32 €)**.

---

# VÍDEO 1 — Apartados 1-7

## Estado previo

Apartados 1-6 ya ejecutados: repositorios `helloapp-ga110` y `nginx-ga110` en Artifact
Registry, imágenes publicadas con Cloud Build, `hello-ga110` y `nginx-ga110` desplegados en
Cloud Run (europe-west1), MV `mosquitto-ga110` encendida con el contenedor corriendo.

> No repitas el `docker push` directo: el endpoint `europe-west1-docker.pkg.dev` da
> `connection refused` desde Cloud Shell. Ya está resuelto con Cloud Build.

🎙️ **Di al empezar a grabar:**
*"Buenas, soy ga110. Hoy es [fecha] y voy a demostrar la práctica 8 de ARSO. Empezamos por
la parte serverless: Artifact Registry, Cloud Run y el broker MQTT. Después pasaremos a
Kubernetes."*

## Demo 1 — Aplicación ejemplo en Cloud Run

Consola → **Cloud Run → Servicios** → abre la URL de `hello-ga110`.

🎙️ **Di:**
*"Aquí está el primero de los tres servicios: la aplicación ejemplo desplegada en Cloud Run
en europe-west1, con la imagen `ejemplo-ga110:ga110` que subimos a Artifact Registry. Como
veis, responde 'Hello, world! Version 1.0.0'. El ciclo completo de registro e imagen
funciona."*

## Demo 2 — Nginx en Cloud Run

Abre la URL de `nginx-ga110`.

🎙️ **Di:**
*"Segundo, Nginx personalizado: aparece 'Welcome to nginx by ga110!'. Dos detalles: la imagen
se publicó con Cloud Build porque el push directo al endpoint europeo daba connection
refused, y aquí he pasado `--port=80` porque la imagen oficial de Nginx no lee la variable
PORT; con 8080 daría un 502."*

## Demo 3 — Mosquitto en tiempo real

**Terminal A (déjala abierta):**
```bash
mosquitto_sub -h <IP_REAL> -p 1883 -t test/topic -v -d
```

**Terminal B:**
```bash
mosquitto_pub -h <IP_REAL> -p 1883 -t test/topic -m 'Hola desde ga110!'
```

En la terminal A debe salir `Client null received PUBLISH ... 'test/topic'` y
`test/topic Hola desde ga110!`.

🎙️ **Di:**
*"Tercero, Mosquitto. Me suscribo al tema `test/topic` en una terminal y publico desde otra;
aquí veis llegar el mensaje en tiempo real. El broker corre en un contenedor dentro de la
máquina e2-micro. Uso comillas simples para el mensaje: en zsh, el signo de exclamación
dentro de comillas dobles deja el prompt colgado en `dquote>`. Y recuerda que `-m` es de
`mosquitto_pub`, no de `mosquitto_sub`."*

---

## 🎙️ BLOQUE DE PREGUNTAS — finalizando el apartado 7

### Pregunta 1 — ¿Qué configuración se debe realizar para desplegar Mosquitto correctamente?

Por SSH a la MV:
```bash
cat ~/mosquitto/mosquitto.conf
sudo docker ps
sudo docker logs mosquitto-ga110
```

Desde Cloud Shell:
```bash
gcloud compute firewall-rules describe allow-mqtt-ga110 \
  --format='table(name,allowed,sourceRanges,targetTags)'
```

🎙️ **Di (después de mostrar los tres servicios y la configuración):**
*"Muestro que funcionan los tres servicios: la aplicación ejemplo, Nginx y Mosquitto, con el
mensaje llegando en directo. Y respondo a la pregunta: ¿qué configuración hay que hacer para
desplegar Mosquitto correctamente? Son cuatro piezas. Uno, el `mosquitto.conf` con
`listener 1883` —Mosquitto 2.x escucha solo en localhost por defecto—, `allow_anonymous true`
—el acceso anónimo viene desactivado— y `per_listener_settings false` para que ese permiso
aplique a todos los listeners; el aviso de 'deprecated' es inofensivo. Dos, arrancar el
contenedor con `-p 1883:1883` y montar ese fichero en `/mosquitto/config`. Tres, la regla de
firewall `allow-mqtt-ga110`, tcp 1883, origen `0.0.0.0/0` y etiqueta de destino `mqtt-ga110`
en la MV. Y cuatro, usar `mosquitto_sub` y `mosquitto_pub`, que hablan TCP puro; por eso no
sirve Cloud Run, que solo expone HTTP."*

### Pregunta 2 — ¿Qué coste tiene desplegar la aplicación en serverless sin peticiones?

🎙️ **Di:**
*"Y la segunda pregunta: ¿qué cuesta un servicio serverless de contenedores cuando no recibe
peticiones? Cero. En GCP usamos Cloud Run: no hay ninguna máquina asignada; se factura por
peticiones, CPU-tiempo y memoria-tiempo, con un free tier muy generoso. Lo mismo en Azure con
Container Apps y en Huawei Cloud con CCI: sin peticiones, no hay coste de cómputo. Esa es la
gran diferencia con Kubernetes, que veremos ahora y que paga los nodos aunque estén vacíos."*

### Cierre del vídeo 1

```bash
gcloud compute instances stop mosquitto-ga110 --zone=us-central1-a --quiet
```

🎙️ **Di:**
*"Apago la máquina de Mosquitto para no seguir pagando el disco; la borro en la limpieza
final. Fin de la demostración del apartado 7 y del vídeo 1, [hora]."*

---

# VÍDEO 2 — Apartados 8-13

## Bloque A — Apartados 8, 9, 10 y 11 (todavía sin responder preguntas)

### A1. Antes de grabar y APIs

No crees el clúster hasta haber leído hasta el apartado de borrado final: cada minuto que
existe cuesta 0,10 $/h en nodos.

```bash
gcloud services enable container.googleapis.com binaryauthorization.googleapis.com \
  containerregistry.googleapis.com
```

🎙️ **Di:**
*"Voy a demostrar la parte de orquestación con Kubernetes. Primero verifico que las APIs
están habilitadas: Kubernetes Engine, Binary Authorization —que el enunciado pide y sigue
vigente— y Container Registry. Habilitar APIs no cuesta nada."*

### A2. Crear el clúster (apartados 8-9)

```bash
gcloud container clusters create ga110-cluster \
  --zone=us-central1-a --num-nodes=3 --machine-type=e2-medium \
  --disk-size=10 --disk-type=pd-standard --no-enable-autoscaling
```

Mientras arranca, muestra **Compute Engine → Instancias**: tres
`gke-ga110-cluster-default-pool-xxxx`.

🎙️ **Di:**
*"Creo el clúster GKE Standard, llamado `ga110-cluster`, zonal en us-central1-a, con tres
nodos. Fijaos en el tipo: e2-medium, 2 vCPU y 4 GB. El enunciado pide la zona más barata, y
dentro de una región todas valen lo mismo; us-central1 es región free tier. He descartado
e2-micro porque con 1 GB los pods del sistema de GKE se comen la memoria, y e2-small se queda
justo. Disco estándar de 10 GB, no balanceado. Dejo el autoscaler apagado y lo activo al
final. Aquí veo aparecer las tres máquinas virtuales."*

### A3. Credenciales y nodos (apartado 10)

```bash
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl version
kubectl get nodes -o wide
```

🎙️ **Di:**
*"Con get-credentials descargo el kubeconfig. Aquí tenéis la versión del servidor y los tres
nodos Ready con su IP interna. Estos tres son exclusivamente workers; el manager —control
plane, API server y scheduler— lo gestiona Google y no aparece en esta lista."*

### A4. Desplegar hello-server (apartado 10)

```bash
kubectl create deployment hello-server \
  --image=us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0
kubectl get pods -w
```

*(Aquí todavía no respondo a la pregunta: el enunciado la pide después del apartado 11,
cuando ya podamos comparar con Nginx.)*

### A5. Nginx con LoadBalancer (apartado 11)

```bash
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer --name=nginx
kubectl get services -w     # espera la EXTERNAL-IP
```

Abre la IP en el navegador: *Welcome to nginx!*. El controlador de GKE crea su regla
`k8s-fw-...` automáticamente; el tag de los nodos **no** es `http-server`.

🎙️ **Di:**
*"Para Nginx sí creo un Service de tipo LoadBalancer. Eso le da una IP externa. Esperamos a
que deje de estar pending… ya está; abro la IP y aparece la página de Nginx. El balanceador
crea su propia regla de firewall automáticamente, así que no tengo que abrir nada a mano."*

---

## 🎙️ BLOQUE DE PREGUNTAS 1 — justo al terminar el apartado 11

### Pregunta 1 — ¿Por qué no se puede acceder vía web a hello-app de forma similar a nginx?

```bash
kubectl get services
```

🎙️ **Di:**
*"Aquí está la respuesta a la primera pregunta del enunciado. Con `kubectl get services` vemos
que Nginx tiene un Service de tipo LoadBalancer con IP externa, pero hello-server no tiene
ningún Service: `kubectl create deployment` solo crea Pods con IP interna del clúster. Sin
Service no hay IP pública ni balanceador, así que desde Internet no se puede llegar a
hello-app, aunque el pod esté Running. Podría verlo desde dentro con la IP del pod, pero no
desde el navegador."*

### Pregunta 2 — ¿Qué sucede si se ejecuta `kubectl delete pod hello-server`?

```bash
kubectl get pods
kubectl delete pod <IDENTIFICADOR_POD_HELLO_SERVER>
kubectl get pods -w
```

🎙️ **Di:**
*"Segunda pregunta: ¿qué pasa si borro el pod de hello-server? Lo elimino… y observad cómo
aparece otro inmediatamente con otro nombre. El ReplicaSet del Deployment detecta que faltan
réplicas y las recrea, así que la aplicación no cae. Esto es exactamente lo que le pasará al
pod de Nginx que veremos al final."*

---

## Bloque B — Apartados 12 y 13

### B1. Escalar a 10 pods (apartado 12)

```bash
kubectl scale deployment nginx --replicas=10
kubectl get pods -o wide
```

*(Todavía no respondo sobre el coste: esa pregunta va después del apartado 13.)*

### B2. Autoescalado 0-5 (apartado 13)

Consola → `ga110-cluster` → Nodos → `default-pool` → Editar → Escalado automático →
mínimo **0**, máximo **5**. O:

```bash
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5
gcloud container clusters describe ga110-cluster --zone=us-central1-a \
  --format='value(nodePoolConfig.autoscaling)'
```

🎙️ **Di (nota b del enunciado):**
*"Aquí respondo a la nota b: sí, en GKE es posible configurar el autoescalado hasta 0 nodos
cuando no hay peticiones; se hace en este campo, 'Número mínimo de nodos = 0'. Fijaos en que
el comando necesita `--node-pool=default-pool`; sin ese flag no sabría qué grupo escalar.
Aviso de un detalle real: activar esto puede reiniciar el control plane unos minutos."*

---

## 🎙️ BLOQUE DE PREGUNTAS 2 — justo al terminar el apartado 13

### Pregunta 1 — ¿Qué ocurre al eliminar un pod del servicio de nginx?

Nota a del enunciado: usar `kubectl get services` y `kubectl get pods` para detectar los
servicios y obtener el identificador del contenedor.

```bash
kubectl get services
kubectl get pods
kubectl delete pod nginx-[Identificador]
kubectl get pods -w
```

🎙️ **Di:**
*"Primera pregunta de este bloque. Sigo literalmente la nota del enunciado: con
`kubectl get services` detecto los servicios en ejecución y con `kubectl get pods` obtengo el
identificador del contenedor. Ejecuto `kubectl delete pod nginx-[Identificador]`… y el pod se
autorrecrea al instante, porque pertenece a un Deployment. Es la misma autoreparación que
vimos con hello-server: un pod suelto, en cambio, desaparecería para siempre."*

### Pregunta 2 — ¿Se incrementa el coste al escalar pods? ¿Y al escalar nodos?

🎙️ **Di:**
*"Segunda pregunta. Al escalar pods, no directamente: los 10 pods comparten las mismas tres
máquinas virtuales, así que el coste no sube mientras quepan. Al escalar nodos, sí: cada nodo
es una VM facturable, unos 3 céntimos de dólar por hora con e2-medium. Por eso el autoescalado
a 0 que acabo de configurar es la clave del ahorro."*

### Pregunta 3 — Comparativa de coste: Kubernetes vs plataforma serverless (nota c: Cloud Run)

🎙️ **Di:**
*"Tercera pregunta. En Kubernetes pago el management fee del clúster —0,10 dólares por hora,
cubierto aquí por el free tier para un clúster zonal— más los nodos, unos 0,10 dólares por
hora entre los tres e2-medium, estén o no sirviendo peticiones; y además un LoadBalancer son
0,025 dólares por hora. En cambio, el mismo servicio desplegado en Cloud Run cuesta cero
cuando no hay peticiones: no hay ninguna máquina asignada, se factura por peticiones,
CPU-tiempo y memoria-tiempo, con un free tier muy generoso. La contrapartida es menos
control: arranques en frío, límite de protocolo HTTP y sin estado. Por eso para microservicios
complejos uso GKE y para tráfico intermitente, Cloud Run."*

### Borrar el balanceador en la misma toma

```bash
kubectl delete service nginx
```

🎙️ **Di:**
*"Y ya que estoy hablando de coste, borro el Service de Nginx ahora mismo: el Deployment
queda, pero la regla de reenvío desaparece y deja de costar 0,025 dólares por hora."*

---

## Borrado final (después de la explicación del vídeo)

```bash
gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet
gcloud compute instances delete mosquitto-ga110 --zone=us-central1-a --quiet
gcloud compute firewall-rules delete allow-mqtt-ga110 --quiet
gcloud compute firewall-rules delete allow-nodeport-ga110 --quiet 2>/dev/null || true
```

🎙️ **Di:**
*"Ahora borro el clúster entero: nodos, discos y reglas de balanceador en un paso. Borro
también la máquina de Mosquitto, que aunque estuviera apagada seguía costeando el disco. No
toco la red default ni las reglas default-*, que son del proyecto, ni el rol del profesor."*

**Opcional — borrar "absolutamente todo"** (no lo recomiendo: Cloud Run y los repos cuestan
0 € y evitan repetir mañana el Cloud Build):

```bash
gcloud run services delete hello-ga110 --platform=managed --region=europe-west1 --quiet
gcloud run services delete nginx-ga110 --platform=managed --region=europe-west1 --quiet
gcloud artifacts repositories delete nginx-ga110 --location=europe-west1 --quiet
gcloud artifacts repositories delete helloapp-ga110 --location=europe-west1 --quiet
```

### Verificación final

```bash
gcloud container clusters list --format='table(name,location,status)'
gcloud compute instances list --format='table(name,zone,status)'
gcloud compute forwarding-rules list --format='table(name,region)'
gcloud compute disks list --format='table(name,sizeGb,users)'
```

🎙️ **Di para cerrar:**
*"Comprobación final: no queda ningún clúster, instancia, disco huérfano ni regla de reenvío.
El coste de toda la sesión ha sido de unos treinta céntimos: tres nodos e2-medium durante dos
o tres horas y un balanceador que borré al momento. Mañana recreo el clúster y sigo con los
microservicios. Fin del vídeo 2, [hora]."*

### Desglose de coste de hoy

| Concepto | Tiempo | Coste |
|---|---|---|
| 3 nodos `e2-medium` (0,0334 $/h c/u) | 2-3 h | 0,20-0,30 $ |
| Service Nginx LoadBalancer | hasta el bloque 2 | ≈ 0,005 $ |
| GKE management fee | 2-3 h | 0 € (free tier) |
| Cloud Run + Artifact Registry | conservados | 0 € |
| MV Mosquitto | borrada | 0 € |
| **Total sesión** | | **≈ 0,20-0,35 $ (0,20-0,32 €)** |

---

## Reglas de oro para no gastar de más

- No dejes el clúster creado mientras lees el guion o piensas: créalo justo antes del paso A3.
- No reintentes el `docker push`: usa Cloud Build; el endpoint europeo rechaza la conexión.
- Borra el LoadBalancer en la misma toma, no "al final de la práctica".
- No apagues los nodos con el autoscaler a 0 en mitad de la grabación: los pods quedan `Pending`.
- Una sola toma: si algo falla, reintenta sobre el mismo clúster.
- No toques la red `default`, las reglas `default-*`, el presupuesto ni el rol de `jsanjuan@ual.es`.
- El aviso de presupuesto de 5 € solo se disparará en la Fase B del profesor (≈ 10 € en 48 h).
