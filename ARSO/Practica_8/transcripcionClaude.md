Chat pero en la creacion de ga110-cluster, e2-medium no se si seleccionarlo- Por que en el enunciado me dice escoja la zona geografica mas barata. o es que no he terminado de configurar, por que me estoy asustando que diga que cobra el coste estimado en 176 euros el mes (0.24 la hora)

Tranquilo, ese número no te va a costar 176 € a ti. Es la **estimación mensual si dejaras el clúster encendido 24/7 durante 730 horas**. Tú lo vas a tener unas 4-5 horas y lo vas a borrar. Hagamos la cuenta real:

- 0,24 $/h × 5 h ≈ **1,2 $** de tu bono de 50 $.
- Y esos 0,24 $/h incluyen la cuota de gestión de GKE (0,10 $/h), que en tu caso la cubre el crédito del free tier para un clúster zonal. Lo normal es que pagues menos todavía.

Lo que sí importa es **borrar el clúster al terminar cada sesión**. Si te lo dejas encendido un mes, ahí sí llegas a esa cifra.

**Sobre "la zona más barata":** no tiene nada que ver con elegir e2-medium o e2-micro. La zona es la ubicación (`us-central1-a`). En GCP, todas las zonas de una misma región cuestan lo mismo, y `us-central1` es de las regiones más baratas junto con `us-east1` y `us-west1`. Con `us-central1-a` ya cumples el enunciado. El tipo de máquina es una decisión aparte, y el enunciado no dice nada de él.

**Sobre e2-medium vs e2-micro:** mi recomendación se mantiene, pero tienes margen para decidir:

|Opción|Coste/h aprox. (3 nodos)|Riesgo|
|---|---|---|
|e2-micro|≈ 0,03 $|GKE normalmente ni lo deja crear con 0,6 GB, o los pods del sistema lo saturan. Sock Shop y Boutique no caben.|
|e2-small|≈ 0,06 $|2 GB. Justo para Nginx, hello y votación; Sock Shop y Boutique irán muy apretados o en `Pending`.|
|**e2-medium**|≈ 0,10 $|4 GB. Aguanta las tres apps sin dramas.|

La diferencia entre micro y medium son unos **0,07 $ por hora**. En 5 horas, 35 céntimos. No merece la pena arriesgarte a que la práctica falle y tengas que rehacer el clúster (y regrabar el vídeo).

**Qué hacer ahora:**

1. Si en la pantalla de creación ves ese precio, es solo la estimación; puedes pulsar **Crear** tranquilamente.
2. Pon **e2-medium** en el grupo de nodos, disco **estándar de 10 GB**, 3 nodos, zona `us-central1-a`.
3. Si te preocupa el gasto, la estimación bajará un poco con el disco estándar en vez de balanceado.
4. Cuando termines la demo, **borra el clúster** (Kubernetes Engine → Clústeres → seleccionar → Eliminar).

Si quieres ir a lo seguro, ponte una alerta de presupuesto de 5 € en Facturación antes de crear nada; te avisa por correo si algo se desmadra.

Paso_a_paso_Bloque_2_con_guion.md

MD

Vale chat, este es el guion final que me ha pasado la otra ia con lo que debo de hacer para crear el cluster y todos los apartados hasta el 13 inclusive. Como lo ves? lo ves bien? dime los pasos de manera detallada y argumentada de como lo tengo que hacer para que funcione y ademas darme el guion de manera simultanea con la demostracion de lo que tengo que hacer mientras hago la explicacion(la cual me vas a proporcionar un guion con lo que tengo que decir mientras hago la demostracion).

El guion está bien montado: el orden de las preguntas coincide con el PDF (dos tras el apartado 11, tres tras el 13), el coste es realista y el borrado final es correcto. Antes de grabar, corrijo cinco cosas.

### Correcciones al guion

1. **RAM de e2-micro.** Tiene 1 GB, no 0,6 GB como dije antes (eso es el f1-micro). El argumento sigue valiendo: con 1 GB los pods del sistema de GKE se comen casi todo.
2. **Autoescalado a 0.** El guion afirma "sí es posible" sin matices. La documentación de GKE indica que el autoscaler no suele vaciar el clúster entero, porque hace falta algún nodo para los pods de `kube-system`. Dilo así: el campo permite mínimo 0, pero con pods de sistema o carga activa el clúster no baja de 1 nodo; para coste cero real habría que borrar el clúster.
3. **Comando de comprobación.** `describe cluster --format='value(nodePoolConfig.autoscaling)'` probablemente salga vacío. Usa:
    
    bash
    
    ```bash
    gcloud container node-pools describe default-pool --cluster=ga110-cluster \
      --zone=us-central1-a --format='value(autoscaling)'
    ```
    
4. **Falta la monitorización del apartado 12.** El PDF pide monitorizar la carga en la consola (Kubernetes Engine → Cargas de trabajo) y comprobar que los pods se reparten entre los 3 nodos. Lo añado abajo.
5. **Crear el clúster por consola.** Tú preferías la interfaz web y el guion lo hace por terminal. Te dejo la consola, con el comando como alternativa.

### Antes de grabar

- Ten abierto Cloud Shell, la consola y el escritorio con fecha y hora visibles.
- No crees el clúster hasta que empieces a grabar. Si ya lo creaste, sigue desde el paso 3.

### Paso 1. Apertura y APIs (apartado 8)

Consola → **APIs y servicios → Servicios habilitados**, y muestra que están **Kubernetes Engine API**, **Binary Authorization API** y **Container Registry API**. Si falta alguna, entra en Biblioteca y pulsa Habilitar.

🎙️ _"Buenas, soy ga110, hoy es [fecha] y voy a demostrar la segunda parte de la práctica 8: Kubernetes. El apartado 8 pide habilitar las APIs necesarias. Aquí tenéis Kubernetes Engine, Binary Authorization y Container Registry habilitadas. Habilitar APIs no tiene coste."_

### Paso 2. Crear el clúster (apartado 9)

**Kubernetes Engine → Clústeres → Crear → Standard → Configurar.**

1. **Aspectos básicos:** nombre `ga110-cluster`, tipo de ubicación **Zonal**, zona `us-central1-a`.
2. **Grupos de nodos → default-pool:** 3 nodos, escalado automático **desmarcado**.
3. **Nodos:** serie E2, tipo **e2-medium**, disco **estándar de 10 GB**.
4. Resto por defecto → **Crear**. Tarda 3-5 min.

🎙️ _"Creo un clúster GKE Standard llamado ga110-cluster. El enunciado pide la zona más barata: en GCP todas las zonas de una región cuestan lo mismo, y us-central1 es de las más baratas, así que elijo us-central1-a. Pongo tres nodos. El tipo es e2-medium: descarto e2-micro porque con 1 GB los pods del sistema consumen casi toda la memoria. Disco estándar de 10 GB y autoscaler apagado por ahora; lo activo en el apartado 13."_

Mientras crea, abre **Compute Engine → Instancias de VM**.

🎙️ _"Aquí aparecen las tres máquinas virtuales `gke-ga110-cluster-default-pool-...`: son los nodos del clúster."_

### Paso 3. Credenciales, versión y nodos (apartado 10)

bash

```bash
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl version
kubectl get nodes -o wide
```

🎙️ _"Con get-credentials configuro kubectl. Aquí está la versión del servidor y los tres nodos en estado Ready. Son todos workers; el control plane lo gestiona Google y no aparece en esta lista."_

bash

```bash
kubectl create deployment hello-server \
  --image=us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0
kubectl get pods -w
```

Para con Ctrl+C cuando esté `Running`.

🎙️ _"Despliego hello-server desde la imagen pública de Google. El pod ya está Running."_

### Paso 4. Nginx con LoadBalancer (apartado 11)

bash

```bash
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer
kubectl get services -w
```

Cuando salga la `EXTERNAL-IP`, ábrela en el navegador. Si quieres, enséñala también en **Kubernetes Engine → Servicios e Ingress**.

🎙️ _"Despliego Nginx en su última versión y lo expongo en el puerto 80 con un Service tipo LoadBalancer. Espero a que la IP deje de estar en pending... ya está. La abro en el navegador y aparece 'Welcome to nginx!'. GKE crea solo la regla de firewall del balanceador."_

### Preguntas tras el apartado 11

bash

```bash
kubectl get services
```

🎙️ _"¿Por qué no puedo acceder a hello-app como a Nginx? Porque kubectl create deployment solo crea pods con IP interna. Nginx tiene un Service LoadBalancer con IP pública; hello-server no tiene ningún Service, así que desde Internet no es alcanzable aunque el pod esté Running."_

bash

```bash
kubectl get pods
kubectl delete pod hello-server-<ID>
kubectl get pods -w
```

Usa el nombre completo del pod (`hello-server-<hash>`); con `hello-server` a secas daría "not found".

🎙️ _"¿Qué sucede si borro el pod de hello-server? Lo borro... y aparece otro con distinto nombre. El ReplicaSet del Deployment detecta que falta una réplica y la recrea, así que el servicio no cae. Un pod suelto, en cambio, desaparecería para siempre."_

### Paso 5. Escalar a 10 y monitorizar (apartado 12)

bash

```bash
kubectl scale deployment nginx --replicas=10
kubectl get pods -l app=nginx -o wide
```

Luego en consola: **Kubernetes Engine → Cargas de trabajo → nginx**.

🎙️ _"Escalo Nginx a 10 réplicas. En la columna NODE se ve que los pods se reparten entre los tres nodos. En Cargas de trabajo de la consola monitorizo el servicio: pods, CPU y memoria."_

### Paso 6. Autoescalado de 0 a 5 (apartado 13)

**Kubernetes Engine → `ga110-cluster` → Nodos → `default-pool` → Editar → Habilitar escalado automático**, mínimo **0**, máximo **5**, y Guardar. Alternativa por terminal:

bash

```bash
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5
```

Espera a que termine, porque la API puede tardar unos minutos en responder. Después comprueba con el comando `node-pools describe` de la corrección 3.

🎙️ _"Habilito el escalado automático del default-pool de 0 a 5 nodos. Respondiendo a la nota b: la plataforma permite configurar mínimo 0, aunque en la práctica GKE mantiene al menos un nodo para los pods del sistema mientras haya carga. Para coste cero real habría que borrar el clúster."_

### Preguntas tras el apartado 13

bash

```bash
kubectl get services
kubectl get pods
kubectl delete pod nginx-<ID>
kubectl get pods -w
```

🎙️ _"¿Qué ocurre al eliminar un pod de Nginx? Con get services y get pods detecto el servicio y el identificador, y ejecuto delete pod. Se recrea al instante porque pertenece a un Deployment y siempre mantiene 10 réplicas."_

🎙️ _"¿Se incrementa el coste al escalar pods? No directamente: comparten las mismas máquinas, y solo sube si hay que crear nodos. ¿Y al escalar nodos? Sí: cada nodo es una VM facturable, aunque esté vacía."_

🎙️ _"Comparación de costes. En Kubernetes pago los nodos, unos 0,10 dólares por hora los tres e2-medium, más la cuota de gestión del clúster, que aquí cubre el free tier zonal, y 0,025 dólares por hora el balanceador, haya tráfico o no. El mismo servicio en Cloud Run cuesta cero sin peticiones, porque se factura por peticiones y tiempo de CPU y memoria. La contrapartida es menos control: arranques en frío, solo HTTP y sin estado."_

Borra el balanceador en la misma toma:

bash

```bash
kubectl delete service nginx
```

🎙️ _"Borro el Service de Nginx para dejar de pagar la regla de reenvío."_

### Paso 7. Cierre y limpieza

- **Si mañana grabas el vídeo 3**, borra el clúster ahora y recréalo mañana. Con nodos apagados los discos siguen facturando.

bash

```bash
gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet
gcloud compute instances delete mosquitto-ga110 --zone=us-central1-a --quiet
gcloud compute firewall-rules delete allow-mqtt-ga110 --quiet
```

- **Verifica:**

bash

```bash
gcloud container clusters list
gcloud compute instances list
gcloud compute disks list
gcloud compute forwarding-rules list
```

🎙️ _"He borrado el clúster, la máquina de Mosquitto y la regla de firewall. No queda ningún recurso facturable. Fin del vídeo 2, [hora]."_

Deja Cloud Run y Artifact Registry si aún no has terminado la práctica, porque cuestan prácticamente 0 €. Cuando termines todo, bórralos, ya que el PDF exige eliminar todos los recursos.

¿Preparo el mismo formato (pasos más guion) para los apartados 14-18 de mañana?

Chat te falto decirme que tengo que poner al momento de crear el cluster, si en autopilot o grupo de nodos administrado por el usuario

Elige **Standard**, es decir, **"grupo de nodos administrado por el usuario"** (GKE Standard), no Autopilot.

**Por qué Standard:**

- **Autopilot no te deja elegir el tipo de máquina** (e2-medium) ni gestionar un `default-pool` propio. El apartado 13 pide editar el grupo de nodos `default-pool` y activar su escalado automático de 0 a 5, y eso solo existe en Standard.
- **El PDF habla de "3 nodos"**, de revisarlos en Compute Engine y de que los nodos se facturan como VMs. En Autopilot no ves nodos como VMs tuyas ni pagas por ellas: pagas por los recursos que piden tus pods.
- **Las preguntas de coste y de manager/worker** del vídeo tienen sentido con nodos visibles y gestionados por ti.

**Cómo se ve en la pantalla:**

1. Kubernetes Engine → Clústeres → **Crear**.
2. Te saldrá un selector con dos opciones: **Autopilot** (el clúster lo gestiona Google por completo) y **Standard** (tú gestionas los grupos de nodos). Pulsa **Configurar** en **Standard**.
3. Si la interfaz te muestra una pantalla de "Crear clúster" con pestañas a la izquierda (Aspectos básicos del clúster, Grupos de nodos, Redes...), ya estás en Standard.

**Si te aparece un asistente que te sugiere Autopilot por defecto,** ignóralo y cambia a Standard. Fíjate también en que el modo de lanzamiento (release channel) puedes dejarlo en el valor por defecto; no afecta a la práctica.

Una vez dentro, sigue los pasos que te di: nombre `ga110-cluster`, zonal `us-central1-a`, `default-pool` con 3 nodos, e2-medium, disco estándar de 10 GB y autoescalado desmarcado.

Chat en el momento d ela creacion :  
@laflame  gcloud container clusters create ga110-cluster --zone=us-central1-a --num-nodes=3 --machine-type=e2-medium --disk-size=10 --disk-type=pd-standard --no-enable-autoscaling  
WARNING: Accessing a Kubernetes Engine cluster requires the kubernetes commandline  
client [kubectl]. To install, run  
$ gcloud components install kubectl

Note: Your Pod address range (`--cluster-ipv4-cidr`) can accommodate at most 1008 node(s).  
ERROR: (gcloud.container.clusters.create) ResponseError: code=400, message=Disk_size_gb must be greater than 15.

✘  dom 22 nov - 00:17  ~   
@laflame  gcloud components install kubectl  
ERROR: (gcloud.components.install) You cannot perform this action because this Google Cloud CLI installation is managed by an external package manager.  
Please consider using a separate installation of the Google Cloud CLI created through the default mechanism described at: [https://cloud.google.com/sdk/](https://cloud.google.com/sdk/)

Son dos errores independientes y los dos tienen arreglo fácil.

### Error 1: `Disk_size_gb must be greater than 15`

GKE exige un disco de arranque de **al menos 16 GB** (la imagen del nodo ocupa casi 10 GB). Mi 10 GB y el de la guía no valen. Usa **20 GB estándar**, que es lo mínimo cómodo y sigue costando céntimos (≈ 0,04 $/GB-mes).

bash

```bash
gcloud container clusters create ga110-cluster \
  --zone=us-central1-a \
  --num-nodes=3 \
  --machine-type=e2-medium \
  --disk-size=20 \
  --disk-type=pd-standard \
  --no-enable-autoscaling
```

Si lo haces por consola: **Grupos de nodos → Nodos → Tamaño del disco de arranque: 20 GB**, tipo **Disco persistente estándar**.

El mismo aviso te servirá en el vídeo: di "20 GB, el mínimo que admite GKE".

### Error 2: `kubectl` no instalado

El mensaje dice que tu `gcloud` lo gestiona un gestor de paquetes (en Arch, pacman/AUR), así que `gcloud components install` está bloqueado. Instala `kubectl` desde ese mismo gestor:

bash

```bash
sudo pacman -S kubectl
```

Y como GKE necesita el plugin de autenticación para `kubectl`:

bash

```bash
sudo pacman -S --needed kubectl
yay -S google-cloud-cli-component-gke-gcloud-auth-plugin   # si usas AUR
kubectl version --client
```

Si el paquete del plugin no existe en tu repositorio, no te bloquees: **usa Cloud Shell** (icono `>_` en la consola web). Ya trae `gcloud`, `kubectl` y el plugin instalados y autenticados, y para la grabación queda bien porque se ve todo en el navegador. De hecho, para esta práctica es la opción más cómoda.

### Orden recomendado ahora

1. Instala `kubectl` (o abre Cloud Shell).
2. Lanza el `create` con `--disk-size=20`.
3. Cuando termine, ejecuta `gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a` y `kubectl get nodes`.

El clúster no llegó a crearse, así que de momento no estás gastando nada. Si al relanzar te da otro error, pégamelo y lo vemos.

Chat como habro en el navegador lo del apartado 11 cuando me de la ip

Cuando `kubectl get services` te muestre la IP en la columna `EXTERNAL-IP` (deja de poner `<pending>`), ábrela así:

1. **Copia solo la IP**, por ejemplo `34.123.45.67`.
2. En el navegador, escribe en la barra de direcciones **`http://`** seguido de la IP:
    
    ```
    http://34.123.45.67
    ```
    
3. Pulsa Enter. Debe salir **"Welcome to nginx!"**.

**Detalles importantes:**

- **Usa `http://`, no `https://`.** El LoadBalancer expone el puerto 80 sin cifrar. Si el navegador intenta HTTPS (muchos lo hacen solos al pegar solo la IP), te dará error de conexión. Escribe `http://` a mano.
- **No hace falta poner el puerto**: el 80 es el predeterminado de HTTP.
- Desde el terminal puedes abrirlo directamente (estás en Arch):

bash

```bash
xdg-open http://34.123.45.67
```

O comprobarlo sin navegador:

bash

```bash
curl http://34.123.45.67
```

Si ves el HTML de "Welcome to nginx!", funciona.

- Si estás en **Cloud Shell**, el botón "Vista previa en web" no sirve para esto; abre la IP en una pestaña normal de tu navegador.

**Si no carga:**

- Espera 1-2 minutos más: aunque ya aparezca la IP, el balanceador a veces tarda en estar listo.
- Comprueba que el pod esté `Running` con `kubectl get pods`.
- Revisa que no hayas copiado la IP con espacios o con `:80` duplicado.

Para el vídeo, puedes decir: _"Abro la IP externa con http en el navegador y aparece la página de bienvenida de Nginx, lo que confirma que el balanceador de carga expone el servicio a Internet."_

Chat, creo que lo que voy a hacer es borrar solo el cluster que es lo que realmente me cuesta el dinero, por que lo demas, la mv de mosquitto y las reglas de firewall apenas me gastan dinero, por no decir nada, asi que lo dicho, mañana sigo con la practica, tendre que montar de nuevo el cluster supongo

Sí, es una decisión razonable, pero con un matiz sobre la MV de Mosquitto.

**Lo que sí te cuesta dinero**

- **El clúster:** borrarlo es lo correcto. Con él se van los nodos, los discos y los balanceadores.
- **La MV de Mosquitto:** no es "nada" mientras esté **encendida**. Una e2-micro corriendo cuesta unos 0,0084 $/h, y en 24 h son ~0,20 $. Si está **apagada**, solo pagas el disco (céntimos al mes). Comprueba que esté en estado `TERMINATED`:

bash

```bash
gcloud compute instances list --format='table(name,zone,status)'
```

Si sale `RUNNING`, páala:

bash

```bash
gcloud compute instances stop mosquitto-ga110 --zone=us-central1-a --quiet
```

- **Reglas de firewall:** gratis. Déjalas.
- **Cloud Run y Artifact Registry:** prácticamente 0 €. Déjalos.

**Borrar el clúster**

Por consola: Kubernetes Engine → Clústeres → marca `ga110-cluster` → **Eliminar**. O por terminal:

bash

```bash
gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet
```

Si te queda el Service de Nginx, no hace falta borrarlo aparte: al eliminar el clúster, GKE elimina también el balanceador y su regla de reenvío. Aun así, compruébalo después:

bash

```bash
gcloud container clusters list
gcloud compute forwarding-rules list
gcloud compute disks list
```

Los tres deben salir vacíos, salvo el disco de la MV de Mosquitto si la dejas.

**Mañana**

Sí, tendrás que recrear el clúster. Es solo lanzar de nuevo el `create` con `--disk-size=20` (3-5 min) y el `get-credentials`. Los repos, las imágenes y Cloud Run siguen ahí. Para los apartados 14-18 no necesitas rehacer nada de lo anterior (Nginx ni hello-server), solo el clúster vacío.

Una cosa más: la práctica exige borrar **todo** al terminar, así que cuando acabes los apartados 14-18, bórrala también la MV, las reglas, Cloud Run y los repos.

¿Quieres que mañana te prepare el paso a paso con guion de los apartados 14-18?

Vale chat perfecto, vamos a ello. Ahora mismo tengo borrado lo que hice desde el apartado 9 con la creacion del cluster, hasta el apartado 13 con el autoescalado. asi que lo dicho, supongo que para el ultimo bloque que comprende del apartado 14 al 19 de despliegue de aplicaciones con microservicios en kubernetes, habra que montar de nuevo el cluster que hicimos antes, supongo no? en caso que si se deba de hacer, dime solo los pasos que tengo que hacer de manera detallada para volver a montarlo todo hasta el punto 13 y luego seguimos con el ultimo bloque.

Sí, hay que recrearlo: las apps de los apartados 14-18 se despliegan sobre el clúster, así que sin clúster no hay dónde ponerlas. Para el bloque final basta con el clúster vacío. Los apartados 10-12 (hello-server, Nginx, escalado) ya los grabaste y no hace falta repetirlos, salvo que quieras regrabarlos.

### Paso 1. Crear el clúster

**Opción A: consola web**

1. **Kubernetes Engine → Clústeres → Crear → Standard → Configurar.**
2. **Aspectos básicos:** nombre `ga110-cluster`, tipo de ubicación **Zonal**, zona `us-central1-a`.
3. **Grupos de nodos → default-pool:** número de nodos **3**.
4. **Grupos de nodos → Nodos:** serie E2, tipo **e2-medium**, tipo de disco **Disco persistente estándar**, tamaño **20 GB**.
5. Deja el resto por defecto y pulsa **Crear** (3-5 min).

**Opción B: terminal**

bash

```bash
gcloud container clusters create ga110-cluster \
  --zone=us-central1-a \
  --num-nodes=3 \
  --machine-type=e2-medium \
  --disk-size=20 \
  --disk-type=pd-standard \
  --no-enable-autoscaling
```

### Paso 2. Conectar kubectl

bash

```bash
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl get nodes -o wide
```

Deben salir 3 nodos en estado `Ready`. Si falla por el plugin de autenticación, usa Cloud Shell, que ya lo trae.

### Paso 3. Autoescalado de 0 a 5 (apartado 13)

Lo activo ahora para que el clúster ya esté como lo dejaste al final del apartado 13.

**Consola:** Kubernetes Engine → Clústeres → `ga110-cluster` → pestaña **Nodos** → `default-pool` → **Editar** → marca **Habilitar escalado automático** → mínimo **0**, máximo **5** → **Guardar**.

**Terminal:**

bash

```bash
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5
```

Espera a que termine; la API puede tardar unos minutos en responder.

Comprueba:

bash

```bash
gcloud container node-pools describe default-pool --cluster=ga110-cluster \
  --zone=us-central1-a --format='value(autoscaling)'
kubectl get nodes
```

Debe mostrar el autoscaling habilitado con mínimo 0 y máximo 5, y los nodos siguen en 3.

### Antes de seguir

- **Tienes el reloj corriendo:** desde que termina el `create`, los 3 nodos facturan unos 0,10 $/h. Ve directo al bloque 14-18.
- **Mínimo 0 y apps con muchos pods:** con el autoescalado activo, el clúster puede reducir nodos si ve poca carga. Mientras grabas las apps, esto no debería afectarte, porque las apps mantienen los nodos ocupados.

Cuando tengas los 3 nodos `Ready` y el autoescalado confirmado, dímelo y te preparo el paso a paso con guion para los apartados 14-18.

Ya esta hecho chat, vamos a ello

Perfecto. Recuerda que el PDF llega hasta el **apartado 18** (no hay 19). Antes de empezar, dos correcciones a lo que te dije antes:

- **Los 25 pods de votación probablemente sí caben.** Los pods del repo no declaran `requests` de CPU/RAM, así que el scheduler los reparte sin problema entre los 3 nodos (el frontend de votación pesa poco). No esperes `Pending` ni que el autoscaler cree nodos. Si no lo ves, no te sorprendas, y si lo ves, lo explicas.
- **Qué pasa si "se apaga el manager":** en GKE no puedes apagarlo, pero si el control plane cae, la API (`kubectl`) deja de responder y los pods que ya corren siguen funcionando. Es más preciso que lo que puse antes.

Abre **Cloud Shell** (`>_`) o tu terminal si ya tienes `kubectl`. Tu clúster ya está creado y con autoescalado.

### Paso 1. Preparación (apartado 14)

bash

```bash
gcloud config set project stunning-hull-435611-a1
gcloud config set compute/zone us-central1-a
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl get nodes
git clone https://github.com/abhishek-kumar-code/kubernetes-example-voting-app
cd kubernetes-example-voting-app
ls
```

🎙️ _"Empiezo el último bloque: microservicios en Kubernetes. Hoy es [fecha]. Abro la terminal, establezco la zona por defecto, autentico las credenciales del clúster con get-credentials y descargo la aplicación de votación con git clone. Aquí veo los ficheros: cinco pods y cuatro servicios."_

### Paso 2. Desplegar la app de votación (apartado 15)

Antes de aplicar, comprueba que los nombres de `ls` coinciden con estos.

bash

```bash
kubectl create namespace vote
kubectl apply -n vote -f postgres-pod.yml
kubectl apply -n vote -f redis-pod.yml
kubectl apply -n vote -f worker-app-pod.yml
kubectl apply -n vote -f voting-app-pod.yml
kubectl apply -n vote -f result-app-pod.yml
kubectl apply -n vote -f postgres-service.yml
kubectl apply -n vote -f redis-service.yml
kubectl apply -n vote -f voting-app-service.yml
kubectl apply -n vote -f result-app-service.yml
kubectl get pods,svc -n vote
```

🎙️ _"Creo un namespace llamado vote: así aíslo los recursos de esta aplicación, puedo aplicar permisos y cuotas por separado y evito colisiones de nombres con las otras apps del clúster. Despliego los cinco pods: worker, voting, result, redis y postgres, y los cuatro servicios: db, redis, voting-service y result-service. Fijaos en que postgres-pod no está Running."_

### Paso 3. Arreglar postgres (apartado 16)

bash

```bash
kubectl logs postgres-pod -n vote -p
```

Si el pod aún no ha reiniciado y `-p` da error, usa `kubectl logs postgres-pod -n vote`. Verás que falta `POSTGRES_PASSWORD`.

bash

```bash
nano postgres-pod.yml
```

En el contenedor deja:

yaml

```yaml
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

No toques `metadata.name` ni las `labels`: el Service `db` selecciona el pod por su etiqueta.

bash

```bash
kubectl delete pod postgres-pod -n vote
kubectl apply -n vote -f postgres-pod.yml
kubectl get pods -n vote -w
```

🎙️ _"El log dice que la base de datos no está inicializada y falta POSTGRES_PASSWORD: las imágenes oficiales de Postgres se niegan a arrancar sin autenticación. Modifico el fichero: añado un bloque env con POSTGRES_PASSWORD, POSTGRES_USER y POSTGRES_DB, y actualizo la imagen de 9.4, que está fuera de soporte, a la 15. Uso contraseña y no el modo trust porque coincide con lo que el worker espera y no deja la base abierta. Recreo el pod y ya está Running."_

**Probar la app:**

bash

```bash
kubectl get svc -n vote
```

Espera a que `voting-service` y `result-service` tengan `EXTERNAL-IP`. Abre `http://IP_voting` en una pestaña y vota; abre `http://IP_result` en otra y verás cambiar el recuento.

Si en el archivo del Service no pone `LoadBalancer` y no hay IP externa, cámbialo:

bash

```bash
kubectl patch svc voting-service -n vote -p '{"spec":{"type":"LoadBalancer"}}'
kubectl patch svc result-service -n vote -p '{"spec":{"type":"LoadBalancer"}}'
```

🎙️ _"Abro el servicio de votación con http y la IP externa, voto, y abro el de resultados: el recuento cambia. Eso demuestra toda la cadena: la web mete el voto en Redis, el worker lo lee y lo guarda en Postgres, y la app de resultados lo muestra."_

### Paso 4. Escalar a 25 (apartado 16)

`voting-app-pod` es un Pod suelto y no se puede escalar. Primero mira qué etiquetas usa el Service:

bash

```bash
kubectl get svc voting-service -n vote -o yaml | grep -A4 selector
```

Crea un Deployment con **esas mismas etiquetas** (ajusta `labels` y `matchLabels` si el selector es distinto):

bash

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
kubectl delete pod voting-app-pod -n vote
kubectl apply -f voting-deployment.yml
kubectl scale deployment voting-app -n vote --replicas=25
kubectl get pods -n vote -o wide
kubectl get pods -n vote --no-headers | grep -c voting-app
```

Comprueba que `http://IP_voting` sigue funcionando.

Consola: **Kubernetes Engine → Cargas de trabajo**, filtra por namespace `vote` y enseña `voting-app` con 25 pods.

🎙️ _"Para escalar a 25 pods, el voting-app-pod es un pod suelto y no se puede escalar, así que lo convierto en un Deployment con las mismas etiquetas para que el Service siga encontrándolo. Escalo a 25 réplicas. El servicio que escalo es el de votación, el frontend, porque es el que recibe las peticiones de los usuarios; escalar Redis, Postgres o el worker no añade capacidad de entrada. Aquí veo los 25 pods repartidos entre los nodos."_

Al terminar, baja para ahorrar recursos antes de la siguiente app:

bash

```bash
kubectl scale deployment voting-app -n vote --replicas=3
```

### Paso 5. Sock Shop (apartado 17)

bash

```bash
kubectl apply -f https://raw.githubusercontent.com/microservices-demo/microservices-demo/master/deploy/kubernetes/complete-demo.yaml
kubectl get pods -n sock-shop -w
kubectl get svc -n sock-shop
```

Ese manifiesto crea él mismo el namespace `sock-shop`. Tardan varios minutos en estar todos `Running` (alguno puede reiniciarse al principio, es normal).

**Abrir el acceso (consola):** **Red de VPC → Reglas de firewall → Crear regla:**

|Campo|Valor|
|---|---|
|Nombre|`allow-nodeport-ga110`|
|Red|`default`|
|Dirección|Entrada|
|Destinos|**Todas las instancias de la red**|
|Origen IPv4|`0.0.0.0/0`|
|Protocolos|**TCP 30001**|

Después obtén la IP externa de un nodo (**Compute Engine → Instancias**, o `kubectl get nodes -o wide`) y abre `http://IP_NODO:30001`.

🎙️ _"Despliego Sock Shop con un único manifiesto, que crea su namespace sock-shop. El front-end se expone como NodePort en el 30001, así que creo una regla de firewall para ese puerto y abro la tienda con la IP de un nodo. Esta es la configuración que he necesitado: aplicar el manifiesto, esperar a que los pods estén Running y abrir el puerto."_

**Cómo se comunican (pregunta del PDF):**

bash

```bash
kubectl get svc -n sock-shop
```

🎙️ _"¿Cómo se comunican? El front-end habla por HTTP con catalogue, carts, orders, user y payment, y cada uno es un Service de Kubernetes que se resuelve por DNS interno, por ejemplo [http://carts](http://carts), balanceando entre sus pods. Orders publica el pedido en una cola de RabbitMQ y shipping lo consume, de forma asíncrona. Y cada servicio tiene su persistencia: MongoDB para carrito y catálogo, MySQL para catálogo y usuarios."_

Antes de Boutique, libera recursos:

bash

```bash
kubectl delete namespace sock-shop
```

(Hazlo solo después de mostrarlo en el vídeo.)

### Paso 6. Online Boutique (apartado 18)

bash

```bash
kubectl create namespace online-boutique
kubectl apply -n online-boutique -f https://raw.githubusercontent.com/GoogleCloudPlatform/microservices-demo/main/release/kubernetes-manifests.yaml
kubectl get pods -n online-boutique -w
kubectl get svc -n online-boutique
```

`frontend-external` ya es LoadBalancer: abre `http://EXTERNAL-IP`. Si algún pod se queda `Pending`, el autoescalado (0-5) añadirá un nodo; puede tardar unos minutos y es una buena demostración.

🎙️ _"Para Online Boutique creo un namespace propio y aplico el manifiesto oficial. Son 11 microservicios más Redis y un generador de carga. La configuración necesaria es solo esa: el manifiesto trae los puertos y nombres de los Services, y los microservicios se hablan por gRPC. Para verlo, el frontend-external es un LoadBalancer; abro su IP y aparece la tienda. Si algún pod queda Pending, el Cluster Autoscaler añade nodos hasta cinco."_

### Paso 7. Preguntas de nodos

bash

```bash
kubectl get nodes -o wide
```

🎙️ _"¿Qué nodo funciona solo como manager? Ninguno de los visibles: en GKE el control plane lo gestiona Google y no aparece en kubectl get nodes. ¿Solo como worker? Los tres nodos del default-pool. ¿Manager y worker a la vez? Ninguno, a diferencia de un clúster autogestionado. ¿Y si apagas el manager? No puedo, pero si el control plane cae, kubectl deja de responder y no se pueden crear ni escalar pods, aunque los que ya corren siguen sirviendo tráfico. Si apago un worker, sus pods se reprograman en los otros, siempre que los gestione un Deployment."_

### Paso 8. Limpieza total

Como esta es la última sesión, el PDF exige borrar todo:

bash

```bash
gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet
gcloud compute instances delete mosquitto-ga110 --zone=us-central1-a --quiet
gcloud compute firewall-rules delete allow-nodeport-ga110 allow-mqtt-ga110 --quiet
gcloud run services delete hello-ga110 --region=europe-west1 --quiet
gcloud run services delete nginx-ga110 --region=europe-west1 --quiet
gcloud artifacts repositories delete helloapp-ga110 --location=europe-west1 --quiet
gcloud artifacts repositories delete nginx-ga110 --location=europe-west1 --quiet
```

Verifica que todo salga vacío:

bash

```bash
gcloud container clusters list
gcloud compute instances list
gcloud compute disks list
gcloud compute forwarding-rules list
gcloud compute addresses list
gcloud run services list
gcloud artifacts repositories list
```

🎙️ _"Termino borrando el clúster, la máquina de Mosquitto, las reglas de firewall, los servicios de Cloud Run y los repositorios. No queda ningún recurso facturable. Fin del vídeo, [hora]."_

Si algo falla (por ejemplo, postgres sigue en `CrashLoopBackOff` o Sock Shop se queda a medias), pégame la salida de `kubectl get pods -n <namespace>` y `kubectl describe pod <nombre> -n <namespace>`.

Chat mientras hago los pasos de 14 a 18 puedo tener apagado las maquinas? para ahorrar recursos, es decir, los nodos que se encuentran en instancias de mv

No. Si apagas los nodos mientras haces los apartados 14-18, **la práctica no funciona** y además **no ahorras nada de forma fiable**.

**Por qué no funciona**

- Los pods de votación, Sock Shop y Boutique se ejecutan _dentro_ de esas VMs. Sin nodos encendidos, los pods quedan en `Pending` y no hay nada que demostrar.
- Los nodos de GKE los gestiona el clúster. Si paras una VM a mano desde Compute Engine, GKE la detecta como nodo caído y puede **recrearla** (autorreparación del pool), así que acabas con el mismo gasto y con un clúster inestable.
- Además, `kubectl` solo puede crear pods si hay nodos `Ready` para programarlos.

**Cómo ahorras de verdad**

1. **Trabaja sin pausas:** crea el clúster justo antes de grabar (ya lo tienes) y bórralo en cuanto acabes. Cada hora son unos 0,10 $, así que 2-3 h son ~0,30 $.
2. **Borra lo que ya no uses entre apps:** `kubectl delete namespace sock-shop` antes de lanzar Boutique, y baja `voting-app` a 3 réplicas, como te puse.
3. **Si tienes que parar un rato largo** (cenar, descansar), no apagues las VMs: **borra el clúster** y recréalo luego (3-5 min). Con nodos apagados los discos siguen facturando y GKE puede rearrancarlos.
4. **Escalar a 0 con el autoscaler** tampoco es fiable aquí: el clúster mantiene al menos un nodo para los pods del sistema, y el autoscaler no baja de golpe en mitad de tu grabación.

Resumen: durante el bloque 14-18 los 3 nodos deben estar **encendidos y en uso**. El ahorro viene de ser rápido y de borrar el clúster al terminar. ¿Seguimos con el paso 1?

Chat me sale esto en el apartado 6:

@laflame  kubectl logs postgres-pod -n vote -p  
unable to retrieve container logs for containerd://30b693836434b38ba41dcdab8a67056938fac93f14d191277a2959dc576916d4%  
dom 22 nov - 20:22  ~/kubernetes-example-voting-app   origin ☊ master ✔   
@laflame  nano postgres-pod.yml

dom 22 nov - 20:24  ~/kubernetes-example-voting-app   origin ☊ master 1●   
@laflame  kubectl delete pod postgres-pod -n vote

pod "postgres-pod" deleted from vote namespace

dom 22 nov - 20:25  ~/kubernetes-example-voting-app   origin ☊ master 1●   
@laflame  kubectl apply -n vote -f postgres-pod.yml

error: error parsing postgres-pod.yml: error converting YAML to JSON: yaml: line 14: did not find expected key

en el nano esta este archivo cat:  
 cat postgres-pod.yml  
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
image: postgres:9.4  
ports:  
- containerPort: 5432  
env:  
- name: POSTGRES_PASSWORD  
value: "postgres"  
- name: POSTGRES_USER  
value: "postgres"  
- name: POSTGRES_DB  
value: "postgres"

Es un error de **indentación** en el YAML, no de Kubernetes. Tienes dos fallos:

1. **`env:` tiene un espacio de más** (línea 14). Debe estar alineado con `image:` y `ports:`, es decir, con 4 espacios. Con 5 espacios YAML cree que es una continuación de `containerPort` y da el "did not find expected key".
2. **La imagen sigue en `postgres:9.4`**. Cámbiala a `postgres:15`.

También sobran espacios al final de algunas líneas (`metadata:` , `containers:` , `ports:` ). No rompen nada, pero mejor limpiarlas.

### Archivo corregido

Bórralo entero y pega esto (en nano: `Ctrl+K` repetido para borrar líneas, o más rápido, reescríbelo con `cat`):

bash

```bash
cat > postgres-pod.yml <<'EOF'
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
EOF
```

Para el vídeo, prefiero que lo edites con `nano` y se vea la modificación. En ese caso, solo cambia estas dos cosas: quita el espacio sobrante delante de `env:` y cambia `9.4` por `15`.

### Aplicar

El pod ya lo borraste, así que solo falta crearlo:

bash

```bash
kubectl apply -n vote -f postgres-pod.yml
kubectl get pods -n vote -w
```

Debe pasar a `Running 1/1` en unos segundos.

### Sobre el error de los logs

El `unable to retrieve container logs` con `-p` ocurre cuando el contenedor anterior ya fue limpiado o el pod se estaba reiniciando. No es un fallo tuyo. Para el vídeo, si te vuelve a pasar, usa esto en su lugar **antes de borrar el pod**:

bash

```bash
kubectl logs postgres-pod -n vote
```

o, si sigue sin dar logs, `kubectl describe pod postgres-pod -n vote` y muestra la sección **Events** y el estado `CrashLoopBackOff`. Como ya lo has borrado, para grabar la parte del error tendrías que reproducirlo: aplica primero el fichero original (`git checkout postgres-pod.yml` lo restaura), espera a que falle, enseña el log, y entonces aplicas tu versión corregida.

Dime cuando el pod esté `Running` y pasamos a probar la votación.

Texto pegado.txt

TXT

Chat creo que no se me crearon los 25 pods. me sale esto:

Sí se han creado: el último comando (`grep -c voting-app`) devuelve **25**, así que el Deployment tiene sus 25 pods. Lo que ves es una captura tomada a los 0-1 segundos de escalar: casi todos están en `Pending` o `ContainerCreating` porque todavía no han arrancado, y además la salida solo mostraba 18 filas de voting-app porque algunos pods aún se estaban registrando.

Lo normal es que en 1-2 minutos pasen a `Running`. Compruébalo:

bash

```bash
kubectl get pods -n vote -o wide
kubectl get deployment voting-app -n vote
```

En el Deployment debes ver `READY 25/25`.

**Qué mirar en la salida**

- Verás los pods repartidos entre los nodos (columna NODE). En tu captura solo salen dos nodos (`wf23` y `89nf`) porque el tercero aún no había recibido pods; con los 25 se repartirán.
- Si tras 2-3 minutos alguno sigue `Pending`, revisa por qué:

bash

```bash
kubectl describe pod <nombre> -n vote | tail -15
```

Si pone `Insufficient cpu` o `Insufficient memory`, es que el nodo está lleno. En ese caso el autoscaler (0-5) añadirá un nodo, tarda 2-4 min, y es una buena cosa que contar en el vídeo.

- También puedes ver el avance en directo con `kubectl get pods -n vote -w`.

**Tu fix de Postgres funcionó:** `postgres-pod` está `Running 1/1`, así que la parte de "arreglar y demostrar" está lista. Cuando los 25 estén `Running`, comprueba que la web sigue respondiendo en la IP de `voting-service`.

Dos detalles para el vídeo:

1. El Service sigue encontrando los pods nuevos porque el selector (`app: demo-voting-app`, `name: voting-app-pod`) coincide con las etiquetas del Deployment. Puedes enseñarlo con la salida que ya tienes.
2. Cuando termines de grabar el escalado, baja las réplicas para liberar recursos antes de Sock Shop:
    
    bash
    
    ```bash
    kubectl scale deployment voting-app -n vote --replicas=3
    ```
    

Cuando veas `25/25`, dime y seguimos con Sock Shop.

Vale es correcto si se dio, pero no se han repartido entre los nodos, los 25 estan en voting-app

Que los 25 pods sean de `voting-app` es lo esperado: has escalado ese único Deployment, así que todos son réplicas del mismo servicio. Si lo que ves es que se concentran en uno o dos nodos, comprueba primero cuántos hay en cada uno:

bash

```bash
kubectl get pods -n vote -o wide --no-headers | grep voting-app | awk '{print $7}' | sort | uniq -c
kubectl get nodes
```

**Por qué puede pasar**

- En tu captura anterior solo salían dos nodos (`wf23` y `89nf`) y los pods de sistema, Redis, Postgres, worker y result estaban todos en `wf23`. Puede que el tercer nodo no esté `Ready` o que estuviera recibiendo pods más tarde.
- El scheduler reparte de forma "blanda": prefiere equilibrar, pero no garantiza un reparto exacto. Como estos pods no declaran `requests` de CPU/memoria, para él todos los nodos parecen igual de vacíos y puede apilar más en uno.

**Qué hacer**

1. Mira el resultado del comando de arriba. Si hay pods en los tres nodos, aunque sea desigual, ya está bien.
2. Si el tercer nodo aparece `NotReady` o sin pods, pégame la salida de `kubectl get nodes` y de `kubectl describe node <nodo> | tail -20`.
3. Si quieres forzar un reparto equilibrado, añade esto a `spec.template.spec` del Deployment con `kubectl edit deployment voting-app -n vote`:

yaml

```yaml
      topologySpreadConstraints:
      - maxSkew: 1
        topologyKey: kubernetes.io/hostname
        whenUnsatisfiable: ScheduleAnyway
        labelSelector:
          matchLabels:
            name: voting-app-pod
```

Después reinicia los pods para que se recoloquen:

bash

```bash
kubectl rollout restart deployment voting-app -n vote
```

El PDF solo exige comprobar el reparto entre los 3 nodos en el apartado 12 (Nginx). En el apartado 16 solo pide escalar a 25 y decir qué servicio escalaste. Así que para el vídeo basta con enseñar los 25 pods `Running` y explicar que el reparto lo decide el scheduler.

gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet

chat solo he hecho el borrado del cluster con este comando que es lo de los apartados del 9 al 18, por que lo anterior realmente no lo voy a borrar, por que apenas consumen recursos. confirmame si eso es todo lo que tengo que borrar de los apartados 9 al 18. Ya luego el martes tendre que hacer el mismo proceso y tenerlas operativas para cuando toque dejarlas toda la noche para el script del profesor

Sí, el clúster es lo único de los apartados 9-18 que genera gasto de verdad. Al borrarlo se van los nodos, los discos de arranque y los balanceadores con sus reglas de reenvío (el de votación, el de result y el de Boutique). Quedan dos cosas pendientes de comprobar y un par de matices.

### Comprobaciones tras el borrado

bash

```bash
gcloud container clusters list
gcloud compute instances list --format='table(name,zone,status)'
gcloud compute forwarding-rules list
gcloud compute disks list
gcloud compute addresses list
```

- **Clústeres:** vacío.
- **Instancias:** solo debería salir `mosquitto-ga110`, y en `TERMINATED`. Si está `RUNNING`, páralo.
- **Forwarding rules:** vacío. Si queda alguna, es un balanceador huérfano que sí factura; bórrala con `gcloud compute forwarding-rules delete <nombre> --region=us-central1`.
- **Discos:** solo el de la MV de Mosquitto. Si aparece alguno `gke-...` o `pvc-...`, bórralo.
- **IPs:** vacío.

### Lo que queda vivo (aceptable)

- **Regla de firewall `allow-nodeport-ga110`** (la de Sock Shop): gratis. Puedes dejarla, pero si el martes no usas Sock Shop, bórrala; no tiene sentido tenerla abierta sin nada detrás.
- **`allow-mqtt-ga110`, Cloud Run y Artifact Registry:** prácticamente 0 €.
- **Disco de la MV de Mosquitto:** céntimos al mes.

### Sobre el martes y "dejarlas toda la noche"

No sé cuál es el script del profesor ni qué espera encontrar, así que no te doy por hecho qué tienes que dejar encendido. Por lo que dices, lo que quede operativo esa noche se facturará durante todo ese tiempo: un clúster de 3 e2-medium son unos 0,10 $/h, es decir, entre 1 y 1,5 $ en una noche, más ~0,025 $/h por cada LoadBalancer. Es asumible con tu bono de 50 $, pero conviene que sepas qué recursos concretos va a comprobar el script (por ejemplo, si necesita la MV de Mosquitto encendida, Cloud Run, el clúster con Nginx expuesto) y dejar solo esos. Revisa el enunciado o pregúntaselo al profesor.

Cuando llegue el martes, el proceso es el mismo: recrear el clúster con `--disk-size=20`, autoescalado 0-5 y los despliegues que haga falta. Si quieres, te preparo una lista con comandos para reconstruirlo todo de golpe y que no tengas que repetir pasos.