---
title: Guion de demo — Práctica 8 ARSO (serverless y microservicios en GCP)
tags:
  - arso
  - gcp
  - practica
  - guion
  - demo
tipo: procedimiento
created: 2026-11-20
updated: 2026-11-21
---

# Guion de grabación — Práctica 8 ARSO

Compañero de la guía `Guia_Practica_8_ARSO.md`. Aquí tienes **qué haces** y **qué dices**
en cada segundo. Lee el bloque completo antes de darle a *grabar*.

## 0. Requisitos y preparación (antes de grabar)

El enunciado exige en **todos** los vídeos:

- Tu **imagen** y el **escritorio** con **fecha y hora visibles** (en Hyprland, waybar; si
  no se lee, abre una terminal y ejecuta `date` al principio y al final).
- **Demostración en tiempo real**: nada de capturas, nada de diapositivas.
- **Responder en voz alta** a cada pregunta del enunciado.

Preparación:

1. OBS a 1080p, capturando pantalla + cámara + micrófono.
2. Dos ventanas: **consola web de GCP a la izquierda**, **Cloud Shell/terminal a la derecha**.
3. Crea `~/ARSO/Practica_8/ips.txt` con: IP de la MV Mosquitto, IP externa del Service
   nginx, IP de los nodos y los NodePort. Así no pierdes tiempo buscándolas.
4. Ten los cuatro vídeos planeados; **graba cada bloque mientras lo ejecutas**.
5. **Estrategia de dos fases** (dila en voz alta en el vídeo 3): en la grabación despliegas
   **una app a la vez** y borras su namespace antes de pasar a la siguiente; para el script
   del profesor dejarás las tres juntas con 4 IP externas desde la medianoche del miércoles
   hasta el jueves. Detalle en `Guia_Practica_8_ARSO.md`, apartados 6.6 y 6.7.

| Vídeo | Apartados | Duración objetivo |
|---|---|---|
| 1 | 1-7 (Artifact Registry, Cloud Run, Mosquitto) | 6-8 min |
| 2 | 8-13 (GKE, hello-server, nginx, escalado, autoscaler) | 7-9 min |
| 3 | 14-16 (votación, fix de Postgres, escalado a 25) | 6-8 min |
| 4 | 17-18 (Sock Shop, Boutique, preguntas finales) | 6-8 min |

---

## Vídeo 1 — Contenedores serverless (apartados 1-7)

**Estado previo:** APIs habilitadas, repositorios creados, MV Mosquitto apagada (la
encenderás durante el vídeo) y Cloud Shell abierta.

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 1 | Muestra la fecha (`date`) y la cámara. Abre **Artifact Registry → Repositorios**. | *"Buenas, soy ga110. Hoy es [fecha] y voy a demostrar la práctica 8 de ARSO. Empezamos por la parte serverless: aquí tenéis los dos repositorios en Artifact Registry, `helloapp-ga110` y `nginx-ga110`, creados en europe-west1 con clave gestionada por Google, tal como pide el enunciado."* |
| 2 | Cloud Shell: `gcloud artifacts repositories list --location=europe-west1`, `gcloud auth list`, `gcloud config list project`. | *"Verifico desde Cloud Shell que los repositorios existen, que mi cuenta ga110 está activa y que estoy en el proyecto correcto. Todo correcto."* |
| 3 | `docker pull us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0` y `docker images`. | *"Descargo la imagen de ejemplo oficial de Google. Con `docker images` compruebo que está disponible localmente antes de etiquetarla."* |
| 4 | `docker tag ... europe-west1-docker.pkg.dev/$PROJECT/helloapp-ga110/ejemplo-ga110:ga110`, `gcloud auth configure-docker europe-west1-docker.pkg.dev`, `docker push ...`. | *"Etiqueto la imagen con la ruta completa de Artifact Registry y el tag ga110. El `auth configure-docker` es necesario para que Docker se autentique con Google; si lo omito, el push daría unauthorized. Ahora subo la imagen."* |
| 5 | Consola: abre `helloapp-ga110` y muestra `ejemplo-ga110:ga110`. | *"Aquí la tenéis en la consola: aparece la imagen con su tag. Hasta aquí, ciclo completo de registro."* |
| 6 | `gcloud run deploy hello-ga110 ...` y abre la URL al terminar. | *"Despliego esa imagen en Cloud Run, en europe-west1, con puerto 8080 porque hello-app escucha ahí, y permito invocaciones no autenticadas para poder abrirla desde el navegador. Como veis, responde 'Hello, world! Version 1.0.0'."* |
| 7 | Muestra `Dockerfile`, ejecuta `docker build` y `docker push` a `nginx-ga110`. Despliega con `--port=80`. | *"Para Nginx personalizo la página por defecto. Fijaos en el detalle importante: la imagen oficial de Nginx escucha en el puerto 80 y no lee la variable PORT, así que en Cloud Run tengo que pasar `--port=80`. Si dejara el 8080 por defecto, tendría un 502."* |
| 8 | Abre la URL de `nginx-ga110`. | *"Aquí está el mensaje: 'Welcome to nginx by ga110!'. La personalización funciona."* |
| 9 | Consola: enciende `mosquitto-ga110`. Muestra por SSH el `docker run` y `sudo docker ps`. | *"Ahora el broker MQTT. Mosquitto habla TCP en el puerto 1883 y Cloud Run solo expone HTTP, así que lo despliego en una máquina e2-micro con Docker, encendida solo durante la demostración. La configuración concreta la explico al final del vídeo, como pide el enunciado."* |
| 10 | Terminal A: `mosquitto_sub -h <IP_REAL> -p 1883 -t test/topic -v -d`. Terminal B: `mosquitto_pub ... -m 'Hola desde ga110!'` (comillas simples). | *"Me suscribo al tema test/topic y, desde otra terminal, publico el mensaje que pide el enunciado. Como veis en la terminal de la izquierda, el mensaje llega en tiempo real. Uso comillas simples porque en zsh el signo de exclamación dentro de comillas dobles cuelga el prompt."* |
| 11 | Muestra `date` para cerrar la parte de demostración. | *"Hasta aquí la demostración de los tres servicios. Ahora respondo a las preguntas que el enunciado pide al finalizar el apartado 7."* |

**Si algo falla:** si `mosquitto_sub` da timeout, revisa en directo la regla
`allow-mqtt-ga110` y el tag `mqtt-ga110` de la MV; di en voz alta *"compruebo el firewall,
que es lo que suele fallar"*. Eso convierte el fallo en parte de la demostración.

### 🎙️ Bloque de preguntas — finalizando el apartado 7

Estas dos respuestas van **aquí**, al cerrar el apartado 7: primero se muestran los tres
servicios funcionando y luego se responde. No las adelantes al paso 9.

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 12 | Muestra de nuevo las URLs de `hello-ga110` y `nginx-ga110` y la terminal A con el mensaje MQTT recibido. | *"Muestro que funcionan los tres servicios desplegados: la aplicación ejemplo, Nginx y Mosquitto, con el mensaje llegando en directo."* |
| 13 | Por SSH: `cat ~/mosquitto/mosquitto.conf`, `sudo docker ps`, `sudo docker logs mosquitto-ga110`. En Cloud Shell: `gcloud compute firewall-rules describe allow-mqtt-ga110 --format='table(name,allowed,sourceRanges,targetTags)'`. | *"Primera pregunta: ¿qué configuración se debe realizar para desplegar Mosquitto correctamente? Son cuatro piezas. Uno, el `mosquitto.conf` con `listener 1883` —Mosquitto 2.x escucha solo en localhost por defecto—, `allow_anonymous true` —el acceso anónimo viene desactivado— y `per_listener_settings false` para que ese permiso aplique a todos los listeners; el aviso de 'deprecated' es inofensivo. Dos, arrancar el contenedor con `-p 1883:1883` y montar ese fichero en `/mosquitto/config`. Tres, la regla de firewall `allow-mqtt-ga110`, tcp 1883, origen `0.0.0.0/0` y etiqueta de destino `mqtt-ga110` puesta en la MV. Y cuatro, usar `mosquitto_sub` y `mosquitto_pub`, que hablan TCP puro; por eso no sirve Cloud Run, que solo expone HTTP."* |
| 14 | Responde a la pregunta de coste. | *"Segunda pregunta: ¿qué coste tiene desplegar la aplicación en un servicio serverless cuando no se reciben peticiones? Cero. En GCP usamos Cloud Run: no hay ninguna máquina asignada; se factura por peticiones, CPU-tiempo y memoria-tiempo, con un free tier muy generoso. Lo mismo en Azure con Container Apps y en Huawei Cloud con CCI: sin peticiones, no hay coste de cómputo. Esa es la gran diferencia con Kubernetes, que veremos en el vídeo 2."* |
| 15 | `gcloud compute instances stop mosquitto-ga110 --zone=us-central1-a --quiet` y `date`. | *"Apago la máquina de Mosquitto para no seguir pagando el disco; la borro en la limpieza final. Fin del vídeo 1, [hora]."* |

---

## Vídeo 2 — Clúster de Kubernetes (apartados 8-13)

**Estado previo:** bloque 1 cerrado, MV MQTT apagada, Cloud Run desplegado (no factura).

### Apartados 8-11 — crear, verificar y desplegar (todavía sin responder)

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 1 | `date`, cámara, **GKE → Clústeres → Crear**. | *"Voy a demostrar ahora la parte de orquestación con Kubernetes. Creo un clúster GKE Standard, llamado `ga110-cluster`, zonal en us-central1-a."* |
| 2 | Configura 3 nodos e2-medium, disco estándar 10 GB, sin autoscaler. Pulsa Crear. | *"Tres nodos e2-medium, con 2 vCPU y 4 GB cada uno, y disco persistente estándar de 10 GB. Aquí hay una decisión importante: e2-micro tiene solo 1 GB —el 0,6 GB es del f1-micro— y los pods del sistema de GKE lo saturan; e2-small se queda justo cuando luego tenga que convivir con tres aplicaciones. Con e2-medium tengo 12 GB entre los tres nodos por unos 3 céntimos de dólar por nodo y hora. El management fee del clúster lo cubre el free tier, así que el coste real son los nodos. He elegido us-central1 porque es región free tier, y dentro de una región todas las zonas tienen el mismo precio. El autoscaler lo activaré más tarde, como veréis."* |
| 3 | Mientras arranca, muestra **Compute Engine → Instancias**. Luego `gcloud container clusters get-credentials ...`, `kubectl version`, `kubectl get nodes -o wide`. | *"Mientras se crea, aparecen las tres máquinas virtuales del grupo de nodos. Con `get-credentials` descargo el kubeconfig. Aquí tenéis la versión de Kubernetes del servidor y los tres nodos en estado Ready. Estos tres nodos son exclusivamente workers; el manager, el control plane, lo gestiona Google y no aparece en esta lista."* |
| 4 | `kubectl create deployment hello-server --image=us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0`, `kubectl get pods`. | *"Despliego hello-server desde la imagen pública de Google. El pod está Running."* |
| 5 | `kubectl create deployment nginx --image=nginx`, `kubectl expose deployment nginx --port=80 --type=LoadBalancer`, `kubectl get svc nginx -w`. Abre la IP en el navegador. | *"En cambio, para Nginx sí creo un Service de tipo LoadBalancer. Eso le da una IP externa. Esperamos a que deje de estar pending… Ya está. Abro la IP y aparece la página de Nginx."* |

### 🎙️ Bloque de preguntas 1 — justo al terminar el apartado 11

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 6 | `kubectl get services`. | *"Aquí está la respuesta a la primera pregunta del enunciado: ¿por qué no se puede acceder vía web a hello-app de forma similar a nginx? Con `kubectl get services` vemos que Nginx tiene un Service de tipo LoadBalancer con IP externa, pero hello-server no tiene ningún Service: `kubectl create deployment` solo crea Pods con IP interna del clúster. Sin Service no hay IP pública ni balanceador, así que desde Internet no se puede llegar a hello-app, aunque el pod esté Running. Podría verlo desde dentro con la IP del pod, pero no desde el navegador."* |
| 7 | `kubectl get pods`, `kubectl delete pod <IDENTIFICADOR_POD_HELLO_SERVER>`, `kubectl get pods -w`. | *"Segunda pregunta: ¿qué sucede si se ejecuta `kubectl delete pod hello-server`? Lo elimino… y observad cómo aparece otro inmediatamente con otro nombre. El ReplicaSet del Deployment detecta que faltan réplicas y las recrea, así que la aplicación no cae. Esto es exactamente lo que le pasará al pod de Nginx al final del vídeo."* |

### Apartados 12-13 — escalado y autoescalado (todavía sin responder sobre coste)

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 8 | `kubectl scale deployment nginx --replicas=10`, `kubectl get pods -l app=nginx -o wide`. | *"Escalo Nginx a 10 pods. Fijaos en la columna NODE: el scheduler los reparte entre los tres nodos. Esto responde al apartado 12: los pods se distribuyen automáticamente."* |
| 9 | Consola: edita `default-pool` → activa escalado automático, mínimo 0, máximo 5. Muestra el comando `gcloud container clusters update ... --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5`. | *"Activo el escalado automático de 0 a 5 nodos. Fijaos en el flag `--node-pool=default-pool`: sin él, el comando del enunciado no sabría qué grupo escalar. Con mínimo 0, cuando no haya carga los nodos desaparecen y dejan de facturarse; con máximo 5, el clúster crece ante picos. Esto responde a la nota b del enunciado: sí se puede configurar el autoescalado hasta 0 nodos. Aviso de un detalle real: activar esto puede reiniciar el control plane unos minutos."* |

### 🎙️ Bloque de preguntas 2 — justo al terminar el apartado 13

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 10 | `kubectl get services`, `kubectl get pods`, `kubectl delete pod nginx-[Identificador]`, `kubectl get pods -w`. | *"Primera pregunta de este bloque: ¿qué ocurre al eliminar un pod del servicio de nginx? Sigo literalmente la nota a del enunciado: con `kubectl get services` detecto los servicios en ejecución y con `kubectl get pods` obtengo el identificador del contenedor. Ejecuto `kubectl delete pod nginx-[Identificador]`… y el pod se autorrecrea al instante, porque pertenece a un Deployment. Es la misma autoreparación que vimos con hello-server: un pod suelto, en cambio, desaparecería para siempre."* |
| 11 | Responde al coste de escalar pods y nodos. | *"Segunda pregunta: ¿se incrementa el coste al escalar pods? ¿Y al escalar nodos? Al escalar pods, no directamente: los 10 comparten las mismas tres máquinas virtuales, así que el coste no sube mientras quepan. Al escalar nodos, sí: cada nodo es una VM facturable, unos 3 céntimos de dólar por hora con e2-medium. Por eso el autoescalado a 0 que acabo de configurar es la clave del ahorro."* |
| 12 | Responde a la comparativa (nota c: Cloud Run). | *"Tercera pregunta: compara el coste aproximado de desplegar un servicio en Kubernetes con el mismo servicio en una plataforma serverless de contenedores. En Kubernetes pago el management fee del clúster —0,10 dólares por hora, cubierto aquí por el free tier para un clúster zonal— más los nodos, unos 0,10 dólares por hora entre los tres e2-medium, estén o no sirviendo peticiones; y además un LoadBalancer son 0,025 dólares por hora. En cambio, el mismo servicio desplegado en Cloud Run —la opción de GCP que cita la nota c; en Azure sería Container Apps y en Huawei Cloud, CCI— cuesta cero cuando no hay peticiones: no hay ninguna máquina asignada, se factura por peticiones, CPU-tiempo y memoria-tiempo, con un free tier muy generoso. La contrapartida es menos control: arranques en frío, límite de protocolo HTTP y sin estado. Por eso para microservicios complejos uso GKE y para tráfico intermitente, Cloud Run."* |
| 13 | `kubectl delete service nginx` y `date`. | *"Y ya que estoy hablando de coste, borro el Service de Nginx ahora mismo: el Deployment queda, pero la regla de reenvío desaparece y deja de costar 0,025 dólares por hora. Fin del vídeo 2, [hora]."* |

---

## Vídeo 3 — Aplicación de votación (apartados 14-16)

**Estado previo:** clúster `ga110-cluster` encendido, al menos 2 nodos.

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 1 | `date`, `git clone` del repo, `ls`, `kubectl create namespace vote`. | *"Para la aplicación de votación trabajo en un namespace propio, `vote`, para aislar sus recursos del resto y poder aplicar políticas o cuotas solo a esta app. El repo trae cinco pods y cuatro services."* |
| 2 | Aplica los cinco pods y los cuatro services. `kubectl get all -n vote -o wide`. | *"Despliego los cinco pods: voting, worker, redis, postgres y result; y sus servicios db, redis, voting-service y result-service. Fijaos en lo importante para luego: son Pods sueltos, no Deployments, así que no se autorreparan ni se pueden escalar directamente."* |
| 3 | `kubectl get pods -n vote`, `kubectl logs postgres-pod -n vote -p`. | *"Como anticipa el enunciado, postgres no funciona. Aquí está el error: 'Database is uninitialized and password option is not specified'. La imagen `postgres:9.4` del repo no recibe ninguna variable de entorno de autenticación, y las imágenes oficiales se niegan a arrancar así."* |
| 4 | Muestra el `postgres-pod.yml` modificado con `env` y `postgres:15`. Recrea el pod. | *"La modificación es añadir un bloque `env` con `POSTGRES_PASSWORD`, `POSTGRES_USER` y `POSTGRES_DB` en 'postgres', y subir de la 9.4, que está fuera de soporte, a la 15. ¿Por qué password y no `POSTGRES_HOST_AUTH_METHOD=trust`? Porque 'trust' abre la base sin contraseña, y el worker se conecta con usuario y password 'postgres'; así la configuración coincide con lo que espera la aplicación y es más segura. Borro y vuelvo a aplicar el pod, porque unPod no cambia de `env` en caliente de forma fiable."* |
| 5 | `kubectl get pods -n vote -w` → Running. Abre voting-service, emite un voto, abre result-service. | *"Ahora postgres está Running. Voto desde el frontend y… en el servicio de resultados se actualiza el recuento. Eso demuestra que el flujo completo funciona: voting → Redis → worker → Postgres → result."* |
| 6 | Crea `voting-deployment.yml`, borra el pod suelto, aplica, `kubectl scale deployment voting-app -n vote --replicas=25`. | *"La pregunta es qué servicio escalaría para mejorar el comportamiento: el de votación, que es el que recibe las peticiones de los usuarios, no Redis ni la base de datos. Como el repo traía un Pod suelto, lo convierto primero en Deployment para poder escalarlo. Ahora sí: escalo a 25."* |
| 7 | `kubectl get pods -n vote -o wide | grep voting`. Baja a 5 y borra el namespace. | *"Escalo a 25 para demostrar el apartado: con tres nodos e2-medium, 12 GB en total, caben, pero son muchos pods para lo que necesito. El Cluster Autoscaler del vídeo anterior podría crear nodos hasta el máximo de 5, y eso ya sería coste extra. Bajo a 5 para dejar la app sana. Y aquí viene la frase clave de la grabación: despliego una aplicación, la verifico, borro su namespace y paso a la siguiente. Así siempre tengo una sola app cargada y no hay pods Pending delante de la cámara. Borro `vote` y cierro el vídeo 3. Fin del vídeo 3, [hora]."* |

---

## Vídeo 4 — Sock Shop, Online Boutique y conclusiones (apartados 17-18)

**Estado previo:** clúster con capacidad libre; regla `allow-nodeport-ga110` creada.

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 1 | `date`, `kubectl create namespace sock-shop`, aplica `complete-demo.yaml`, `kubectl get pods -n sock-shop -w`. | *"Desplegamos Sock Shop, la tienda de microservicios de Weaveworks, en su propio namespace. Esperamos a que todos los pods estén Running: front-end, catalogue, carts, orders, payment, shipping, user, cards, RabbitMQ, MongoDB y MySQL."* |
| 2 | `kubectl get services -n sock-shop`, anota el NodePort 30001, abre `http://IP_NODO:30001`. | *"El servicio front-end está publicado como NodePort en el puerto 30001. Abro la IP de un nodo con ese puerto —recordad que antes he abierto el rango 30000-32767 en el firewall con el tag real de los nodos, no con el genérico http-server— y aparece la tienda. Estoy usando NodePort en vez de LoadBalancer porque en la grabación no quiero pagar una regla de reenvío por hora; para el script del profesor sí le daré IP externa."* |
| 3 | Responde a la comunicación entre microservicios. | *"¿Cómo se comunican? Dos vías. Síncrona, por HTTP REST: el front-end llama a `carts`, `catalogue`, `orders`, `payment`, `shipping`, `user` y `cards` usando el DNS interno de Kubernetes, por ejemplo `http://carts.sock-shop.svc.cluster.local`. El Service resuelve ese nombre y balancea entre sus pods, así que nadie conoce IPs. Y asíncrona, por RabbitMQ: `orders` publica eventos en la cola y `shipping` los consume, desacoplando el pedido del envío. La persistencia está en MongoDB, MySQL y Redis, también dentro del clúster."* |
| 4 | `kubectl create namespace online-boutique`, aplica `kubernetes-manifests.yaml`, espera pods, muestra `kubectl get services -n online-boutique`. | *"Y la tercera aplicación, Online Boutique de Google: 11 microservicios. Aplico su manifiesto oficial en otro namespace y espero a que todo esté Running. La configuración que he tenido que hacer es exactamente esta: crear el namespace, aplicar el manifiesto y publicar el frontend."* |
| 5 | Patch a NodePort, abre la tienda. | *"El manifiesto trae el frontend como LoadBalancer; durante la grabación lo cambio a NodePort para no pagar otro balanceador, y se lo dejo como LoadBalancer al preparar el script del profesor. Aquí está la tienda funcionando. Internamente, estos 11 servicios se hablan por gRPC a través de sus Services de Kubernetes: `cartservice:7070`, `adservice:9555`, y así sucesivamente."* |
| 6 | `kubectl get nodes`. Responde a las preguntas de nodos. | *"Últimas preguntas. ¿Qué nodo es solo manager? Ninguno de los tres que veis: el manager es el control plane gestionado por Google y no aparece en `kubectl get nodes`. ¿Solo worker? Los tres nodos del default-pool. ¿Manager y worker a la vez? En GKE gestionado no existe ese nodo, a diferencia de Docker Swarm en la práctica 7. ¿Qué pasa si apago el nodo manager? No puedo: no es mío. Si elimino un worker, el control plane reprograma sus pods en los otros dos; si elimino todos, los pods quedan Pending, pero la API del clúster sigue viva y facturando."* |
| 7 | Borra los dos namespaces, muestra la consola de facturación/presupuesto y cierra con `date`. | *"Y el resumen de coste: serverless cero sin peticiones; Kubernetes, management fee de 0,10 dólares por hora —cubierto por el free tier para un clúster zonal— más tres nodos e2-medium a unos 0,03 dólares por hora cada uno. Sigo la estrategia de una app a la vez: borro `sock-shop` y `online-boutique`. Más tarde, para el script del profesor, redeployo las tres juntas, dejo la votación en 5 réplicas y publico cuatro LoadBalancer con IP externa desde la medianoche del miércoles hasta el jueves; se borra todo justo después. Fin del vídeo 4 y de la práctica 8, [hora]."* |

---

## Fase B — Preparación para el script del profesor

No es obligatorio grabarla, pero **sí dejarla hecha**. Se monta justo antes de la medianoche
del miércoles y se mantiene viva hasta el jueves. Si decides grabarla, muestra el
`kubectl get svc -A` con las cuatro IP externas y di:

| Paso | Acción en pantalla | Lo que dices |
|---|---|---|
| 1 | `kubectl create namespace vote` + aplicar votación con el postgres corregido y `replicas: 5`. | *"Para el script del profesor redeployo la votación, pero con 5 réplicas: no tiene sentido dejar 25 pods facturando toda la noche. El postgres va con la corrección del vídeo 3."* |
| 2 | `kubectl get svc -n vote -w` → `voting-service` y `result-service` con EXTERNAL-IP. | *"Dejo los dos Services del repo como LoadBalancer, sin patrones de NodePort, porque el script necesita IPs externas. Primera y segunda IP."* |
| 3 | Aplica Sock Shop y `kubectl patch service front-end ... -p '{"spec":{"type":"LoadBalancer"}}'`. | *"Sock Shop venía como NodePort en la grabación; ahora lo publico con LoadBalancer. Tercera IP."* |
| 4 | Aplica Online Boutique **sin** hacer el patch a NodePort. | *"El manifiesto de Boutique ya trae `frontend-external` como LoadBalancer, así que no toco nada. Cuarta IP."* |
| 5 | `kubectl get pods -A`, `kubectl get svc -A`, `curl -sI` a las cuatro IP, y guarda `ips.txt`. | *"Compruebo que no hay pods Pending y que las cuatro IP responden. El clúster tiene 3 nodos e2-medium y el autoscaler 0-5 configurado. Lo dejo así hasta el día siguiente del miércoles y borro todo justo después: los cuatro balanceadores cuestan 0,025 dólares por hora cada uno."* |

---

## Anexo — Frases de rescate si algo falla mientras grabas

No cortes la grabación; di en voz alta qué está pasando:

- *"El Service sigue en pending; el balanceador de Google tarda uno o dos minutos en
  aprovisionarse. Esperamos."*
- *"Este pod está en CrashLoopBackOff; voy a mirar los logs con `kubectl logs -p`, como
  pide el enunciado."*
- *"El autoscaler ha reiniciado el control plane; espero a que vuelva la API antes de
  continuar."*
- *"Hay pods Pending al escalar a 25: no hay capacidad en los nodos actuales, justo el
  caso que estábamos analizando. Bajo a 5 y sigo."*
- *"El `docker push` al registro europeo da connection refused en el puerto 443; publico
  con Cloud Build, que corre dentro de la red de Google, y lo verifico en Artifact Registry."*
- *"Cloud Build pide el rol Service Usage Consumer; se lo concedo a mi usuario `ga110`. Es
  aditivo y no toca el rol del profesor."*
- *"El suscriptor no imprime nada porque nadie ha publicado todavía; ahora publico desde la
  otra terminal con comillas simples para que zsh no expanda el signo de exclamación."*
- *"He elegido e2-medium en lugar de e2-micro porque los pods del sistema de GKE se comen
  la memoria de 1 GB; con 4 GB por nodo evito MemoryPressure."*
- *"El comando del enunciado para el autoscaler necesita `--node-pool=default-pool`; sin ese
  flag gcloud no sabe qué grupo escalar."*

Con eso, cualquier incidencia se convierte en evidencia de que sabes diagnosticar.
