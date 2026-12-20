---
title: Guion de demostración — Práctica 10 ARSO (4 vídeos)
tags:
  - arso
  - gcp
  - practica
  - guion
  - video
  - elk
tipo: procedimiento
created: 2026-12-11
updated: 2026-12-11
---

# Guion de demostración — Práctica 10 ARSO

Cuatro vídeos, uno por cada bloque «**Demostrar y explicar en el vídeo**» del
enunciado:

| Vídeo | Se graba al terminar | Apartados | Duración orientativa |
|---|---|---|---|
| **V1** | Apartado 2 | 1-2 | 12-18 min |
| **V2** | Apartado 7 | 5-7 | 20-30 min |
| **V3** | Apartado 10 (dos bloques de preguntas) | 8-10 | 15-20 min |
| **V4** | Apartado 11 | 11 | 10-15 min |

> [!important] Normas que evalúa el profesor
> - Se te ve **a ti** (webcam) y el **escritorio**, con **fecha y hora visibles**.
> - Demostraciones **en tiempo real**: nada de capturas ni diapositivas.
> - Se responden **todas** las preguntas de cada bloque.
> - Se ve el **correo** de la alerta en el vídeo 4.

## Preparación común (5 minutos antes de cada grabación)

1. **Reloj visible.** Deja una ventana con `date` refrescándose, o el reloj del
   escritorio, o la barra del sistema. Al empezar cada vídeo ejecuta `date` en el
   terminal y deja la salida en pantalla.
2. **Webcam** en una esquina (OBS: escena «Pantalla + cámara»).
3. **Resolución** 1080p, fuente legible (zoom del terminal al 110-120 %).
4. **Pestañas preparadas** (en este orden):
   - GCP Console (proyecto `stunning-hull-435611-a1`).
   - Kibana del deployment.
   - Terminal local en `~/ARSO/Practica_10`.
   - Terminal SSH a `terraform-ga110`.
5. **Sin secretos en pantalla:** la contraseña de `elastic` no se teclea en
   vivo; si hay que escribirla, tápala o usa un fichero ya creado.
6. **Cierra notificaciones** (modo No molestar) y silencia el móvil.
7. Graba **una sola toma por bloque** si puedes; si cortas, avisa: «corto y
   continúo en el mismo estado».

---

# VÍDEO 1 — Elastic Cloud: suscripción, deployment y primeros datos

**Se graba después del apartado 2.** No requiere nada encendido en GCP más allá
de la consola.

## Escena 1.1 — Apertura (1 min)

**🖥️ En pantalla:** escritorio limpio, terminal, webcam. Ejecuta:

```bash
date
```

**🎙️ Narración:**

> «Hola, soy [tu nombre], alumno de ARSO. Estamos a [fecha y hora que muestra el
> terminal]. Este es el primer vídeo de la Práctica 10, la pila ELK. En este
> bloque voy a hacer los apartados 1 y 2: dar de alta Elastic Cloud, crear el
> deployment de Elastic Observability en Google Cloud y probar Kibana. Después
> responderé a las dos preguntas que pide el enunciado.»

## Escena 1.2 — Apartado 1: alta en Elastic Cloud (4 min)

**🖥️ En pantalla:**

1. Consola de GCP con la cuenta `ga110@inlumine.ual.es` (enseña el avatar).
2. Menú ☰ → **Marketplace**.
3. Busca `Elastic Cloud`, abre **Elastic Cloud (Elasticsearch Service)**.
4. Pulsa **Suscribirse** y selecciona la cuenta **«Cuenta de facturación para
   educación»**.
5. Al confirmar, **enseña el error en pantalla** unos segundos:
   *«No se puede comprar este producto con una cuenta de crédito…»*.
6. Cambia a <https://cloud.elastic.co> y enseña la cuenta ya registrada con
   `ga110@inlumine.ual.es` y el **trial de 14 días** activo.

**🎙️ Narración:**

> «Entro en la consola de Google Cloud con mi cuenta institucional. El enunciado
> pide suscribirse a Elastic Cloud desde el Marketplace, así que voy a
> Marketplace, abro la ficha de Elastic Cloud y pulso Suscribirse. Al elegir la
> cuenta de facturación de educación, Google me bloquea la compra: dice que no
> se puede comprar con una cuenta de crédito y que hace falta una cuenta con
> forma de pago registrada. Es una restricción de Marketplace: las cuentas que
> solo tienen crédito no pueden comprar productos de terceros, y los créditos de
> Google tampoco se pueden usar para eso. Como el trial de Elastic Cloud es
> gratuito y no requiere tarjeta, uso la vía directa: me he registrado en
> cloud.elastic.co con el mismo correo institucional. Aquí está mi cuenta y el
> trial de catorce días activo, con cero euros a pagar. El deployment que voy a
> crear es exactamente el mismo que pide el enunciado; lo único que cambia es
> que la suscripción no pasa por Marketplace.»

## Escena 1.3 — Deployment `Elastic_Cloud-ga110` (5 min)

**🖥️ En pantalla:**

1. En <https://cloud.elastic.co> pulsa **Create hosted deployment**.
2. Elige **Elastic Observability**.
3. Proveedor **Google Cloud**, región **US Central (Iowa) / us-central1**.
4. Versión: **8.19.26** (enseña el número).
5. Nombre: **`Elastic_Cloud-ga110`**.
6. Crea y espera. Mientras carga, explica.
7. Al terminar, enseña la ventana con la **contraseña de `elastic`** (sin
   revelarla entera: tápala con la mano o el cursor) y el estado **Healthy**.

**🎙️ Narración:**

> «Creo un deployment de tipo hosted, no serverless, porque hosted es el Elastic
> Cloud clásico: me da mi propio Elasticsearch y mi propio Kibana, con endpoints
> y con el comando _cat/indices que necesito en el apartado 9. Elijo Elastic
> Observability, que es el tipo que pide el enunciado. Proveedor Google Cloud y
> región US Central, Iowa, que es us-central1: la misma región que usaré luego
> para el clúster de Kubernetes, así reduzco latencia. Selecciono la versión
> 8.19.26, la última 8.19, y le pongo el nombre Elastic_Cloud-ga110,
> sustituyendo login por mi login, tal como exige el enunciado. Pulso crear y
> espero unos minutos. Aquí aparece la contraseña del usuario elastic: la guardo
> porque la necesitaré para Filebeat, Logstash y las alertas. El deployment queda
> en estado Healthy.»

## Escena 1.4 — Discover y la pregunta del data view (3 min)

**🖥️ En pantalla:**

1. **Open Kibana**.
2. Menú ☰ → **Analytics → Discover**.
3. Enseña el aviso de que no hay data view / datos.
4. **Stack Management → Data Views → Create data view**.
5. Rellena `filebeat-*` / `filebeat-*` / `@timestamp` y guarda (puedes crearla
   vacía; se llenará en el apartado 7).
6. Vuelve a Discover y enseña que ya aparece el selector de data view.

**🎙️ Narración:**

> «Abro Kibana y entro en Discover, dentro de Analytics. La primera vez no hay
> datos, y eso es justo lo que pregunta el enunciado. La configuración adicional
> que hay que hacer es crear un data view, lo que antes se llamaba index pattern.
> Discover no consulta Elasticsearch por nombre de índice: necesita un data view
> que le diga qué índices entran y cuál es el campo de tiempo. Voy a Stack
> Management, Data Views, Create data view, y creo uno llamado filebeat-* con el
> patrón filebeat-* y campo temporal @timestamp. Ahora Discover ya tiene un
> origen de datos seleccionable. Respondiendo a la pregunta: sin data view no se
> puede visualizar nada; esa es la configuración adicional.»

## Escena 1.5 — Sample web logs y la segunda pregunta (4 min)

**🖥️ En pantalla:**

1. Menú ☰ → **Observability → Infrastructure** (o **Infrastructure**).
2. Pestaña **Sample Data**.
3. Tarjeta **Sample web logs** → **Add data**.
4. **View data** → enseña Discover con los documentos.
5. Abre un documento y enseña `clientip`, `url`, `response`, `bytes`,
   `user_agent`, `geo`.
6. Enseña el rango temporal y el número de documentos (~14.074).

**🎙️ Narración:**

> «Ahora voy a la sección Infrastructure del menú izquierdo y abro la ficha
> Sample Data. Añado el conjunto Sample web logs. Kibana lo instala en el índice
> kibana_sample_data_logs y me lleva a verlo. Lo que muestra son logs de acceso de
> un servidor web: la fecha y hora de cada petición, la IP del cliente, la URL
> solicitada, el código de respuesta HTTP, los bytes transferidos, el navegador o
> user-agent y datos geográficos del origen. Es exactamente el formato de un
> access.log de Apache. Y respondiendo a la segunda pregunta: el servidor que se
> está monitorizando en este ejemplo es el sitio web de Elastic, www.elastic.co;
> son logs simulados de su web, no de mi servidor. Con esto termino el apartado 2
> y el primer vídeo.»

## Escena 1.6 — Cierre

**🎙️ Narración:**

> «Resumen del bloque: alta en Elastic Cloud con el trial de catorce días, el
> deployment Elastic Observability llamado Elastic_Cloud-ga110 en Google Cloud,
> US Central, y primeras pruebas en Kibana con Discover y los datos de ejemplo.
> El Marketplace no me dejó suscribirme porque mi cuenta de facturación es de
> crédito sin forma de pago; por eso usé el registro directo, que es gratuito y
> crea el mismo deployment. En el siguiente vídeo crearé la máquina
> terraform-ga110 y el clúster de Kubernetes con Terraform.»

---

# VÍDEO 2 — Ansible, Filebeat y Apache

**Se graba al terminar el apartado 7.** Requisitos: VM encendida, clúster con
nodos, inventario generado, Apache desplegado y `filebeat-*` con datos.

## Escena 2.1 — Apertura y contexto (2 min)

**🖥️ En pantalla:** terminal SSH a la MV + segunda pestaña con Kibana.

```bash
date
hostname
terraform version | head -1
ansible --version | head -1
```

**🎙️ Narración:**

> «Hola otra vez. Estamos a [fecha y hora]. Este es el vídeo del bloque de
> Ansible y Filebeat, apartados 5, 6 y 7. Estoy dentro de la máquina virtual
> terraform-ga110, que es donde viven Terraform y Ansible. Voy a enseñar el
> inventario, las variables y el playbook, a demostrar que Filebeat funciona, a
> generar peticiones al servidor web y a ver los logs en Kibana. Después haré la
> modificación que pide el enunciado: versión en group_vars, plantilla Jinja2 y
> un handler con filebeat test config.»

## Escena 2.2 — Inventario (3 min)

**🖥️ En pantalla:**

```bash
cd ~/ansible
cat inventory.ini
```

Señala con el ratón: 5 hosts, `ansible_host`, usuario `ansible`, clave.

```bash
ansible -i inventory.ini web -m ping
```

**🎙️ Narración:**

> «Este es el inventario que he generado con el script a partir de las máquinas
> reales del clúster. Como veis, hay cinco hosts, que son los cinco nodos del
> clúster ga110-cluster, cada uno con su IP interna, el usuario ansible y la
> clave privada. No están escritos a mano: los saca de gcloud, así que si el
> clúster se recrea, el inventario se regenera y sigue siendo correcto. Compruebo
> la conectividad con el módulo ping de Ansible: cinco respuestas pong, una por
> nodo. La automatización llega a los cinco.»

## Escena 2.3 — Variables (3 min)

**🖥️ En pantalla:**

```bash
cat group_vars/all.yml
cat group_vars/web.yml
ls -l secrets.yml
```

(Sin mostrar la contraseña: `grep -v password secrets.yml` o tapa la pantalla.)

**🎙️ Narración:**

> «Las variables están separadas en dos ficheros. En group_vars/all.yml tengo los
> endpoints de Elastic Cloud: la URL de Elasticsearch, la de Kibana y el usuario
> elastic. En group_vars/web.yml tengo lo específico de los nodos web: la versión
> de Filebeat, la ruta del access.log que quiero leer y el nivel de log. La
> contraseña no está en estos ficheros: está en secrets.yml, con permisos 600 y
> fuera de cualquier repositorio. Esta separación es importante porque el mismo
> playbook sirve para cualquier deployment cambiando solo las variables.»

## Escena 2.4 — Playbook y Filebeat funcionando (5 min)

**🖥️ En pantalla:**

```bash
cat filebeat.yml
```

Recorre las tareas y los handlers.

```bash
ansible -i inventory.ini web -a 'systemctl is-active filebeat'
ansible -i inventory.ini web -a 'filebeat test output'
```

**🎙️ Narración:**

> «Este es el playbook. Primero instala las dependencias del repositorio, añade la
> clave GPG y el repositorio de Elastic, instala Filebeat en la versión fijada,
> genera el fichero de configuración, arranca el servicio y valida la salida
> contra Elasticsearch. Al final están los handlers: uno valida la configuración
> con filebeat test config y otro reinicia el servicio. Ahora demuestro que
> Filebeat está vivo en los cinco nodos: systemctl is-active devuelve active en
> todos, y filebeat test output confirma que cada nodo habla con Elastic Cloud y
> que la versión coincide con la del deployment.»

## Escena 2.5 — Generar logs y verlos en Kibana (5 min)

**🖥️ En pantalla:**

```bash
IP_NODO=$(gcloud compute instances list \
  --filter="name~^gke-ga110-cluster-" \
  --format="value(networkInterfaces[0].networkIP)" | head -1)
echo "${IP_NODO}"

curl -s "http://${IP_NODO}:30080/" | head
for i in $(seq 1 20); do curl -s -o /dev/null "http://${IP_NODO}:30080/"; done
```

Luego, en Kibana: **Discover** con data view `filebeat-*`, **Last 15 minutes**.

**🎙️ Narración:**

> «Ahora genero tráfico contra el servidor Apache. El servicio está expuesto como
> NodePort en el puerto 30080, y desde la propia máquina virtual, que está en la
> misma red, puedo llamar a la IP interna de cualquier nodo. Hago una petición
> normal para enseñar la página y luego veinte más para generar líneas en el
> access.log. Cada petición deja una línea. Me voy a Kibana, a Discover, con el
> data view filebeat-*, y filtro los últimos quince minutos. Aquí están los
> documentos: el campo message contiene exactamente la línea de Apache, con la IP
> del cliente, la fecha, la petición GET, el código 200 y el user-agent. Filebeat
> los ha leído del hostPath del nodo y los ha enviado a Elastic Cloud. El
> apartado 6 y la primera parte del 7 están demostrados.»

## Escena 2.6 — La modificación que pide el apartado 7 (6 min)

**🖥️ En pantalla:**

```bash
cd ~/ansible
diff -u filebeat-v1.yml filebeat.yml || true
```

Señala las tres diferencias. Después:

```bash
cat group_vars/web.yml
cat templates/filebeat.yml.j2
```

**🎙️ Narración:**

> «Ahora la modificación que exige el enunciado. Partía de una versión inicial,
> la v1, que tenía la versión de Filebeat escrita directamente en el playbook y
> copiaba un fichero de configuración estático. La versión final, la v2, cambia
> tres cosas. Primera: la versión de Filebeat ya no está en el playbook, está en
> group_vars/web.yml, junto con la ruta del log y el nivel. Segunda: el fichero
> /etc/filebeat/filebeat.yml ya no se copia, se genera con una plantilla Jinja2
> que usa esas variables. Tercera: he añadido un handler que ejecuta filebeat
> test config antes de reiniciar; si la configuración es inválida, el handler
> falla y no reinicia el servicio, con lo que nunca dejo Filebeat roto. Aquí está
> el diff: se ve cómo desaparece la versión hardcodeada y aparece el template y
> los handlers.»

## Escena 2.7 — Ejecutar la v2 y ver el handler (4 min)

**🖥️ En pantalla:**

```bash
sed -i 's/^filebeat_log_level:.*/filebeat_log_level: "warning"/' group_vars/web.yml
ansible-playbook -i inventory.ini filebeat.yml
```

Enseña la tarea del template en `changed` y los handlers:

```text
RUNNING HANDLER [Validar y reiniciar Filebeat]
RUNNING HANDLER [Reiniciar Filebeat]
```

Después:

```bash
ansible -i inventory.ini web -a 'systemctl is-active filebeat'
ansible -i inventory.ini web -a 'filebeat test config'
```

Y vuelve a Kibana para enseñar que siguen llegando logs.

**🎙️ Narración:**

> «Para que el handler se dispare en directo, cambio el nivel de log en
> group_vars/web.yml de info a warning. Eso hace que la plantilla genere un
> fichero distinto. Ejecuto el playbook. Aquí se ve la tarea de la plantilla en
> estado changed, y justo después se ejecuta el handler Validar y reiniciar
> Filebeat, que llama a filebeat test config y confirma que la configuración es
> correcta. Solo entonces se ejecuta el segundo handler, que reinicia el
> servicio. Si el test hubiera fallado, el reinicio no se habría producido.
> Compruebo que Filebeat sigue activo en los cinco nodos y que la configuración
> pasa el test. Vuelvo a Kibana y los logs siguen llegando. La modificación está
> demostrada y validada.»

## Escena 2.8 — Cierre

**🎙️ Narración:**

> «Resumen: inventario generado desde gcloud con los cinco nodos, variables
> separadas por grupo, playbook que instala y configura Filebeat, verificación con
> filebeat test config, logs de Apache llegando a Kibana y la modificación con
> group_vars, plantilla Jinja2 y handler. En el siguiente vídeo desplegaré
> Logstash para parsear el access.log y configuraré la integración del apartado
> 10.»

---

# VÍDEO 3 — Logstash, `_cat/indices` e integración (dos bloques de preguntas)

**Se graba al terminar el apartado 10.** Requisitos: pod `2/2 Running`, índice
`logstash-*` con datos, Elastic Agent *Healthy* en `terraform-ga110`.

> El enunciado tiene **dos** bloques «Demostrar y explicar» seguidos: uno tras el
> apartado 10 (ruta del `access.log` y formato del índice) y otro con las
> preguntas de referencias en Kibana y del servicio del apartado 10. Este vídeo
> cubre los dos.

## Escena 3.1 — Apertura (1 min)

**🖥️ En pantalla:**

```bash
date
kubectl get pods -l app=apache-ga110 -o wide
```

**🎙️ Narración:**

> «Hola. Estamos a [fecha y hora]. Este es el vídeo de los apartados 8, 9 y 10:
> Logstash, el índice de Logstash, y la integración de infraestructura. Voy a
> enseñar la ruta real del access.log, el formato del índice nuevo en
> Elasticsearch, las referencias a los logs del servidor web en Kibana y el
> servicio que he configurado en el apartado 10. El pod de Apache y Logstash está
> en dos de dos contenedores, así que los dos ven el mismo fichero.»

## Escena 3.2 — Ruta del `access.log` (4 min)

**🖥️ En pantalla:**

```bash
kubectl exec -it deploy/apache-ga110 -c apache -- bash
grep -n "CustomLog" /usr/local/apache2/conf/httpd.conf
ls -l /var/log/apache2/
head -3 /var/log/apache2/access.log
exit
```

Señala la línea `CustomLog /var/log/apache2/access.log combined`.

**🎙️ Narración:**

> «Entro al contenedor de Apache y busco la directiva CustomLog en httpd.conf,
> que es justo lo que recomienda el enunciado. La línea dice CustomLog
> /var/log/apache2/access.log combined. Por tanto, la respuesta a la primera
> pregunta es: la ruta del fichero access.log del servicio Apache es
> /var/log/apache2/access.log. Ese directorio es un hostPath del nodo, no un
> directorio interno del contenedor; por eso Filebeat, que corre en el nodo, y
> Logstash, que es el sidecar, pueden leer exactamente el mismo fichero. Aquí se
> ven las líneas que ha generado el tráfico de la demo anterior.»

## Escena 3.3 — `_cat/indices` y formato del índice (4 min)

**🖥️ En pantalla:** Kibana → **Management → Dev Tools**.

```http
GET _cat/indices?v
```

Señala la línea:

```text
green open logstash-2026.12.11 ...
```

**🎙️ Narración:**

> «Ahora voy a Dev Tools, que es la consola de Elasticsearch en Kibana, y ejecuto
> GET _cat/indices para listar todos los índices. Busco el que ha creado
> Logstash. Aquí está: logstash-2026.12.11. Es decir, el formato del índice nuevo
> es logstash-AAAA.MM.DD, con la fecha del día. Eso responde a la segunda
> pregunta. Al lado se ven los documentos y el tamaño: Logstash ha leído el
> access.log, lo ha parseado con el grok COMBINEDAPACHELOG y lo ha indexado con
> ese nombre.»

## Escena 3.4 — Referencias a los logs web en Kibana (4 min)

**🖥️ En pantalla:**

1. **Stack Management → Data Views** (enseña `filebeat-*` y `logstash-*`).
2. **Discover** con `logstash-*`, Last 15 minutes.
3. Abre un documento y enseña `clientip`, `request`, `response`, `bytes`,
   `agent`, `@timestamp`.
4. Filtra `response: 200` o busca `ga110` en la página.

**🎙️ Narración:**

> «En Kibana tengo dos data views: filebeat-* y logstash-*. Abro logstash-* en
> Discover. Sí, hay referencias claras a los registros de nuestro servidor web:
> cada documento tiene la IP del cliente, la petición HTTP, el código de
> respuesta, los bytes, el user-agent y la marca de tiempo. Además, el campo
> message conserva la línea original y el grok ha extraído los campos. Puedo
> filtrar por response 200 y ver solo las peticiones correctas, o buscar la IP de
> la máquina virtual. Es el mismo tráfico que antes veía Filebeat, pero ahora
> procesado y estructurado por Logstash.»

## Escena 3.5 — Apartado 10: System logs con Elastic Agent (5 min)

**🖥️ En pantalla:**

1. Kibana → **Fleet → Agent policies** → enseña `ga110-system`.
2. Abre la política → enseña la integración **System**.
3. **Fleet → Agents** → enseña `terraform-ga110` en **Healthy**.
4. **Observability → Logs → Stream** (o Discover `logs-*`), filtro
   `data_stream.dataset: system.syslog`.
5. Enseña eventos del sistema (systemd, kernel, ssh).

**🎙️ Narración:**

> «Para el apartado 10 he elegido la ficha de Logging, el servicio System logs,
> que es una de las opciones que permite el enunciado. La configuración ha sido
> esta: en Fleet he creado una política de agente llamada ga110-system y le he
> añadido la integración System, en modo logs, que recoge los registros del
> sistema operativo. Después, desde la propia política, Kibana me dio el comando
> de enrolamiento y lo ejecuté en la máquina terraform-ga110. Aquí se ve el
> agente en estado Healthy. Y aquí están los datos: en Logs, Stream, filtro por
> el dataset system.syslog, aparecen los eventos del sistema de la máquina. Con
> esto respondo a la segunda pregunta de este bloque: el servicio probado es
> System logs, y la configuración ha sido política en Fleet, integración System,
> enrolamiento del agente y verificación en Logs.»

## Escena 3.6 — Cierre

**🎙️ Narración:**

> «Resumen del vídeo: el access.log está en /var/log/apache2/access.log, el
> índice de Logstash tiene el formato logstash-AAAA.MM.DD, en Kibana se ven
> perfectamente los registros del servidor web con los campos extraídos por el
> grok, y en el apartado 10 he configurado System logs con Elastic Agent. En el
> último vídeo configuraré la alerta de denegación de servicio y la probaré con
> Apache Bench hasta recibir el correo.»

---

# VÍDEO 4 — Alerta DoS y notificación por correo

**Se graba al terminar el apartado 11.** Requisitos: `logstash-*` con datos,
regla creada, `ab` instalado en la MV, correo accesible en otra pestaña.

## Escena 4.1 — Apertura (1 min)

**🖥️ En pantalla:**

```bash
date
kubectl get pods -l app=apache-ga110
```

**🎙️ Narración:**

> «Hola. Estamos a [fecha y hora]. Este es el último vídeo, el del apartado 11:
> configurar una alerta que detecte un ataque de denegación de servicio y que
> notifique por correo, y probarla con Apache Bench. Voy a enseñar la regla en
> Kibana, el conector de correo, el ataque en tiempo real y el correo recibido.»

## Escena 4.2 — La regla en Kibana (5 min)

**🖥️ En pantalla:**

1. **Stack Management → Rules and Connectors → Rules** → abre `DoS-ga110`.
2. Enseña: índice `logstash-*`, condición `count() > 1000` en 5 minutos,
   agrupación por `clientip`, intervalo 1 minuto, estado Enabled.
3. Pestaña **Actions** → Email, conector `Elastic-Cloud-SMTP`, destinatario
   `ga110@inlumine.ual.es`, asunto y cuerpo.
4. Enseña (sin editar) el conector en **Connectors**.

**🎙️ Narración:**

> «Esta es la regla que he creado, se llama DoS-ga110. Es una regla de tipo
> Elasticsearch query sobre el índice logstash-*. La condición es que el número
> de documentos supere mil en una ventana de cinco minutos, agrupado por la IP de
> origen, clientip, para que el aviso identifique al atacante. Se comprueba cada
> minuto. He elegido mil en cinco minutos porque un ataque con Apache Bench genera
> diez mil peticiones en menos de un minuto, pero Logstash las indexa con algo de
> retraso; así la ventana captura el pico sin falsos positivos. La acción es un
> correo electrónico. No he tenido que configurar ningún servidor SMTP: uso el
> conector preconfigurado que Elastic Cloud ofrece, que se llama
> Elastic-Cloud-SMTP. El destinatario es mi correo institucional,
> ga110@inlumine.ual.es, y el asunto avisa de un posible DoS. La regla está
> habilitada.»

## Escena 4.3 — Prueba del ataque con `ab` (5 min)

**🖥️ En pantalla:** terminal SSH a la MV.

```bash
ulimit -n 8192
IP_NODO=$(gcloud compute instances list \
  --filter="name~^gke-ga110-cluster-" \
  --format="value(networkInterfaces[0].networkIP)" | head -1)
echo "${IP_NODO}"

ab -n 10000 -c 500 "http://${IP_NODO}:30080/"
```

Deja que termine (30-90 s). Enseña el resumen: `Complete requests: 10000`,
`Requests per second`.

**🎙️ Narración:**

> «Ahora la prueba. Estoy en la máquina terraform-ga110. Primero subo el límite de
> ficheros abiertos, porque Apache Bench con concurrencia quinientos abre muchas
> conexiones y si no falla con too many open files. Obtengo la IP interna de un
> nodo del clúster y lanzo el ataque: ab, diez mil peticiones, concurrencia
> quinientos, contra el puerto 30080, que es el NodePort del Apache. Es
> exactamente el ejemplo del enunciado, adaptado a la IP interna porque el
> servicio no está publicado en Internet. Mientras corre, cada petición escribe
> una línea en el access.log; Logstash las lee, las parsea y las indexa en
> logstash-*. Aquí está el resumen: diez mil peticiones completadas y el ritmo de
> peticiones por segundo.»

## Escena 4.4 — Alerta activa y correo recibido (3 min)

**🖥️ En pantalla:**

1. Vuelve a Kibana → Rules → `DoS-ga110` → estado **Active** /
   **Execution history** con `succeeded` y el valor del contador.
2. Pestaña **Alerts** → enseña la alerta con `clientip` y el valor.
3. Cambia a la pestaña del **correo** (webmail de la UAL) → enseña el mensaje
   recibido: asunto, remitente, cuerpo con el valor y la IP.
4. Enseña la hora del correo (coincide con el ataque).

**🎙️ Narración:**

> «Espero uno o dos minutos y vuelvo a Kibana. La regla ha pasado de OK a Active.
> En el historial de ejecuciones se ve que los ciclos han ido funcionando y que el
> contador ha superado el umbral. En la pestaña de alertas aparece la alerta con
> la IP de origen agrupada y el valor que ha disparado la condición. Y aquí está
> lo importante: el correo. En mi buzón de la UAL ha llegado el mensaje de la
> alerta, con el asunto que configuré, el valor del contador y la IP de origen.
> La hora coincide con el ataque. Por tanto, la alerta detecta el DoS y notifica
> correctamente.»

## Escena 4.5 — Respuestas y cierre (2 min)

**🎙️ Narración:**

> «Respondo a las dos preguntas del enunciado. ¿Cómo configuré la alerta? Con una
> regla de Elasticsearch query sobre logstash-*, condición de más de mil
> documentos en cinco minutos agrupada por clientip, comprobación cada minuto y
> acción de correo con el conector preconfigurado Elastic-Cloud-SMTP a mi correo
> institucional. ¿Qué pasos seguí para probarla? Instalar apache2-utils, subir el
> límite de ficheros abiertos, lanzar ab con diez mil peticiones y concurrencia
> quinientos contra el NodePort desde la máquina terraform-ga110, esperar a que
> Logstash indexara y comprobar en Kibana que la regla se activaba y que el correo
> llegaba al buzón. Con esto termino la práctica. Ahora borraré todos los recursos
> para no dejar nada facturable.»

---

## Anexo — Plan de grabación y montaje

### Orden real de grabación

| Día | Grabas | Sesión de la guía |
|---|---|---|
| 1 | V1 | A (apartados 1-2) |
| 2 | Sesión B sin vídeo | B (apartados 3-4) |
| 2-3 | V2 | C (apartados 5-7) |
| 3-4 | V3 | D (apartados 8-10) |
| 4 | V4 | E (apartado 11) + limpieza |

### Consejos de montaje

- **Corta las esperas** (creación del clúster, descarga de imágenes) con un
  rótulo «acelerado ×8» y dilo en voz alta: «acelero la espera».
- No cortes dentro de una misma comprobación: si el `ab` tarda, se ve el
  progreso.
- Repite en voz alta cada respuesta antes de pasar a la siguiente pregunta.
- Al final de cada vídeo, un rótulo con el apartado cubierto y el estado
  («recursos borrados» o «recursos en pausa»).
- Exporta a 1080p, H.264. Nombra los ficheros
  `P10_ga110_V1_apartados_1-2.mp4`, etc.
