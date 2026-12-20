---
title: Guion de grabación — Práctica 9 ARSO (web, correo y autenticación)
tags:
  - arso
  - gcp
  - practica
  - guion
  - demo
tipo: procedimiento
created: 2026-11-28
updated: 2026-11-28
---

# Guion de grabación — Práctica 9 ARSO

Compañero de la [[Guia_Practica_9_ARSO.md|guía]]: aquí está **qué decir (🎙️)** y
**qué hacer mientras lo dices**. Cada bloque se graba justo al terminar el apartado
que se indica, sin cortes ni capturas.

## 0. Requisitos antes de grabar

1. Cámara/imagen del estudiante + escritorio visibles, con **fecha y hora**.
   Empieza **cada vídeo** con esto en Cloud Shell:

   ```bash
   date
   gcloud config list --format='value(core.project),value(core.account)'
   ```

   🎙️ *"Es [leer fecha y hora]. Estoy en el proyecto `stunning-hull-435611-a1` con la cuenta `ga110@inlumine.ual.es` y la práctica 9 de ARSO."*

2. Demostraciones **en tiempo real**: crear, borrar y recrear delante de la cámara.
3. Ten abiertas las pestañas: el terminal local con `gcloud`/`kubectl`/`docker`,
   el WebAdmin de Axigen, el WebMail, phpLDAPadmin y el navegador.
4. Ten a mano los manifiestos de `manifiestos/` para `kubectl apply -f`.

### 0.1 Regla de pantalla (terminal local primero)

- **💻 Preferida:** muestra el **terminal local** ejecutando `gcloud`, `docker` y
  `kubectl`. Di *"desde mi terminal creo/compruebo…"* mientras se ve el comando y
  su salida. Es la vía principal de toda la práctica.
- **🖥️ Consola web:** solo como alternativa documentada; si la usas, di *"en la
  consola veo…"*. No es obligatoria.
- **⚠️ Navegador:** úsalo para lo que no tiene equivalente en terminal (WebAdmin
  y WebMail de Axigen, phpLDAPadmin) y para enseñar el resultado de la demo.
- Los bloques 🎙️ no cambian en su contenido técnico; solo cambia **dónde está la
  pantalla** cuando los dices.

---

# Vídeo 1 — Apartados 1-9: Nginx y persistencia

> Arranca mostrando **en la consola web** el clúster `ga110-cluster-estandar` ya
> creado y el nodo en `Ready` (💻 `kubectl get nodes -o wide` solo como verificación).

## 🎙️ Demo 1 — tras el apartado 4

**Preguntas del enunciado:** borrar solo el Service y recrearlo; borrar solo el
Deployment y volver a desplegarlo; borrar los tres y recrearlos.

### Paso 1 — estado inicial (página personalizada)

```bash
curl http://IP_DEL_LB
```

🎙️ *"Tenemos el Nginx desplegado con su balanceador — aquí lo veo en la consola, en Servicios e ingress — y ya he personalizado la página con el texto 'Hola, soy ga110'. Esta es la imagen de partida para las tres pruebas."*

### Paso 2 — borrar SOLO el Service

```bash
kubectl delete svc nginx-ga110
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
curl http://NUEVA_IP
```

🎙️ *"Borro únicamente el Service desde la consola y lo vuelvo a crear, con una IP pública nueva que veo en Servicios e ingress. La página **sigue personalizada**. ¿Por qué? Porque el Service es solo una regla de red: no guarda ficheros. El pod no se ha tocado, así que su `/usr/share/nginx/html/index.html` sigue ahí."*

**Respuesta corta:** se mantiene la personalización; el Service no contiene datos.

### Paso 3 — borrar SOLO el Deployment

```bash
kubectl delete deploy nginx-ga110
kubectl get pods -l app=nginx-ga110 -w
kubectl create deployment nginx-ga110 --image=nginx
kubectl get pods -l app=nginx-ga110 -w
curl http://IP_DEL_SERVICE
```

🎙️ *"Ahora borro solo el Deployment desde la consola. Fíjate en cómo se terminan los pods: el Deployment es el dueño del ReplicaSet, y el ReplicaSet es el dueño de los pods. Al desplegarlo otra vez, Kubernetes crea pods nuevos desde la imagen original. Resultado: **se pierde** la personalización y vuelve la página de bienvenida. El Service permanece, pero ahora apunta a los pods nuevos."*

**Respuesta corta:** borrar el Deployment elimina los pods existentes; los nuevos
nacen de la imagen, sin los cambios manuales.

### Paso 4 — borrar pod + Service + Deployment

```bash
kubectl delete deploy nginx-ga110
kubectl delete svc nginx-ga110
kubectl delete pod -l app=nginx-ga110 --ignore-not-found
kubectl create deployment nginx-ga110 --image=nginx
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
curl http://NUEVA_IP
```

🎙️ *"Por último borro las tres cosas y las vuelvo a crear. La página vuelve a la bienvenida de Nginx. Conclusión de la demo: sin un volumen persistente, el contenido vive y muere con el pod. Service y Deployment son solo control; el dato está en el filesystem del contenedor. Por eso en los siguientes apartados metemos un PVC."*

**Respuesta corta:** se pierde la personalización; hace falta persistencia.

---

## 🎙️ Demo 2 — tras el apartado 9

**Preguntas del enunciado:** configuración adicional para usar `nginx-disk`;
qué pasa al incrementar réplicas; borrar el servicio y recrearlo desde el YAML.

### Paso 1 — mostrar la configuración adicional

```bash
kubectl get pvc nginx-disk
kubectl get deployment nginx-ga110 -o yaml | grep -A8 -E 'volumeMounts|volumes'
kubectl exec POD -- df -h
kubectl exec POD -- sh -c 'echo "<h1>Hola, soy ga110</h1>" > /var/www/html/index.html'
curl http://IP_DEL_LB
```

🎙️ *"En la consola, en Almacenamiento, veo el PVC `nginx-disk`. Para que Nginx lo use he tenido que añadir tres cosas: el PersistentVolumeClaim de 30 gigas, la sección `volumes` con `claimName: nginx-disk`, y el `volumeMounts` dentro del contenedor. Fíjate en el `df -h`: ahí está el disco dentro del pod. Escribo en `/var/www/html`, que es lo que pide el enunciado, y como el mismo PVC está montado también en `/usr/share/nginx/html`, Nginx lo sirve correctamente."*

**Respuesta corta:** PVC + `volumes.persistentVolumeClaim` + `volumeMounts`.

### Paso 2 — incrementar réplicas

```bash
kubectl scale deployment nginx-ga110 --replicas=2
kubectl get pods -l app=nginx-ga110 -o wide -w
```

🎙️ *"Escalo a dos réplicas desde la consola. En este clúster hay un solo nodo, y las dos arrancan y comparten el mismo disco: el modo `ReadWriteOnce` permite varios pods **en el mismo nodo**. Ojo con el matiz: si el clúster tuviera varios nodos, la segunda réplica se quedaría en `Pending`, porque un disco RWO no se puede montar en dos nodos a la vez. Para escalar de verdad necesitaría `ReadWriteMany`."*

**Respuesta corta:** con 1 nodo funcionan las dos; con varios nodos, la segunda
queda `Pending` (RWO).

### Paso 3 — borrar y recrear desde el fichero

```bash
kubectl delete svc nginx-ga110
kubectl delete deploy nginx-ga110
kubectl create -f nginx-ga110.yaml
kubectl expose deployment nginx-ga110 --name=nginx-ga110 --port=80 --type=LoadBalancer
kubectl get svc nginx-ga110 -w
curl http://NUEVA_IP
```

🎙️ *"Borro el Service y el Deployment y aplico el manifiesto `nginx-ga110.yaml`, que recrea el Deployment, y vuelvo a exponer el Service. La página **sigue personalizada**. La justificación es la misma de antes pero con persistencia real: el fichero está en el PVC, y el PVC no se borra cuando borras el Deployment ni cuando borras el Service. Esta es la diferencia frente al Demo 1."*

**Respuesta corta:** sí sigue personalizado; el PVC sobrevive a ambos borrados.

### Cierre del vídeo 1 — ahorro

```bash
gcloud container clusters delete ga110-cluster-estandar --zone=us-central1-a --quiet
```

🎙️ *"Borro el clúster entero. Con una orden elimino el nodo, el disco de 30 gigas, el PVC y la regla del balanceador. No dejo nada facturándose mientras preparo el bloque siguiente."*

---

# Vídeo 2 — Apartados 10-11: Ghost serverless

## 🎙️ Demo 3 — tras el apartado 10

**Preguntas:** verificar URL y `/ghost`, publicar contenido, qué pasa al reiniciar,
qué puerto se configuró, coste frente a MV/GKE.

### Paso 1 — URL pública y panel

```bash
echo "$URL"
# Navegador: URL  →  blog funcionando
# Navegador: URL/ghost  →  crear cuenta de administrador
# Publicar un post desde el panel
```

🎙️ *"Esta es la URL pública que me da Cloud Run. El blog carga correctamente y, si añado `/ghost`, accedo al panel donde creo la cuenta de administrador. Aquí publico un contenido de prueba. El puerto que he configurado es el **2368**, porque es el que espera Ghost; se lo indico a Cloud Run con `--port=2368`. Sin la variable `url` y sin ese puerto aparecería el mensaje 'We'll be right back'."*

### Paso 2 — reinicio lógico

```bash
gcloud run services update blogserver-ga110 --region=us-central1 \
  --set-env-vars="url=$URL,NODE_ENV=production" --quiet
# Navegador: URL/ghost otra vez
```

🎙️ *"Despliego una revisión nueva, que es como reiniciar el servicio. Vuelve el asistente de configuración: la cuenta y el post han desaparecido. El motivo es que Ghost estaba usando SQLite dentro del contenedor y Cloud Run no conserva el filesystem entre revisiones: es efímero por diseño."*

### Paso 3 — coste

🎙️ *"En coste, Cloud Run con cero peticiones es 0 euros: solo pagas cuando llegan peticiones. Una máquina virtual `e2-micro` costaría unos 0,0084 dólares por hora aunque estuviera parada, y un clúster GKE con un nodo unos 0,0167 dólares por hora más la cuota de gestión. Por eso para un blog con tráfico intermitente serverless sale más barato."*

**Respuestas cortas:**
- Puerto: **2368**.
- Reinicio: se pierde todo sin BD externa.
- Coste: 0 € sin peticiones vs ~6 $/mes de MV.

---

## 🎙️ Demo 4 — tras el apartado 11

**Preguntas:** comprobar que la información queda en la BD persistente;
¿ha subido el coste?

### Paso 1 — crear Cloud SQL, cuenta en MySQL y redeploy

```bash
gcloud sql instances list --format='table(name,state,databaseVersion,tier)'
echo "$URL2"
# Navegador: URL2/ghost → CREAR cuenta de administrador y publicar un post AQUÍ (BD vacía)
```

🎙️ *"Aquí está la instancia Cloud SQL MySQL 8, la más pequeña, `db-f1-micro`. La base de datos está recién creada y vacía, así que primero creo la cuenta de administrador y publico un contenido apuntando a MySQL. Con las variables de entorno: `url`, `database__client=mysql` y las cuatro de conexión `host`, `user`, `password` y `database`."*

Ahora sí, borrar y volver a desplegar contra la **misma** instancia:

```bash
gcloud run services delete blogserver-ga110 --region=us-central1 --quiet
# volver a desplegar con las mismas 6 variables del apartado 11
URL2=$(gcloud run services describe blogserver-ga110 --region=us-central1 --format='value(status.url)')
# Navegador: URL2/ghost → la cuenta YA existe, el post sigue publicado
```

🎙️ *"Ahora borro el servicio Cloud Run y lo vuelvo a desplegar apuntando a la misma instancia. Al abrir `/ghost`, la cuenta de administrador sigue existiendo y el post sigue publicado: están en MySQL, no en el contenedor."*

### Paso 2 — verificar en la base de datos

```bash
gcloud sql instances describe blogdb-ga110 --format='value(state)'
# Navegador: recargar el blog → el contenido sigue ahí
```

🎙️ *"La prueba de que está en la base de datos es que, aunque el contenedor es nuevo, el contenido aparece tras recargar. Antes, con SQLite, desaparecía. Eso demuestra la persistencia."*

### Paso 3 — coste

🎙️ *"¿Ha subido el coste? Sí. Cloud Run sigue costando cero sin peticiones, pero Cloud SQL factura unas decenas de céntimos por hora: unos 0,0105 dólares por hora de instancia más el almacenamiento. Es la partida más cara de este bloque, y por eso la borro en cuanto termino la demo. Un aviso honesto: los posts y usuarios persisten en MySQL; los archivos subidos al blog seguirían siendo efímeros si no añadiéramos un bucket de Cloud Storage."*

**Respuestas cortas:**
- Sí persiste: está en Cloud SQL.
- Sí sube el coste por Cloud SQL (~0,013 $/h con disco).

### Cierre del vídeo 2 — ahorro

```bash
gcloud sql instances delete blogdb-ga110 --quiet
gcloud run services delete blogserver-ga110 --region=us-central1 --quiet
```

🎙️ *"Borro primero la base de datos, que es lo que factura, y luego el servicio. No la 'paro': parada seguiría cobrando la dirección IP."*

---

# Vídeo 3 — Apartados 12-17: Correo Axigen en Autopilot

## 🎙️ Demo 5 — tras el apartado 16

**Pregunta:** crear cuenta `ga110`, enviar correo a Ana por telnet y verificar recepción.

> Datos reales de esta sesión: IP del balanceador **`35.232.137.42`**.
> WebAdmin: `http://35.232.137.42:9000/` → usuario `admin`, password
> `Ga110Admin2026`. WebMail: `https://35.232.137.42/` →
> `ana@prueba.org` / `Ga110Ana2026` (`pepe@prueba.org` / `Ga110Pepe2026`,
> `maria@prueba.org` / `Ga110Maria2026`).

### Paso 1 — mostrar el balanceador y el WebAdmin

```bash
IP=$(kubectl get svc mailserver-ga110 -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "$IP"
kubectl get svc mailserver-ga110
kubectl get pods -l app=mailserver-ga110
```

**En pantalla:** abre `http://$IP:9000/`, entra con `admin` / `Ga110Admin2026` y
muestra el dominio `prueba.org` y las cuentas Ana, Pepe y María.

🎙️ *"Aquí está la IP externa del balanceador y los cuatro puertos: 25, 2525, 443 y 9000. El 25 saliente está restringido por Google, así que he añadido el puerto alternativo 2525 que apunta al 25 del contenedor, tal como pide el enunciado. En el WebAdmin, puerto 9000, se ve el dominio prueba.org con las tres cuentas: Ana, Pepe y María. Las he creado con el CLI de provisioning que trae la imagen, que es exactamente lo mismo que el asistente de instalación, y así queda todo reproducible desde terminal."*

### Paso 2 — telnet y envío

```bash
telnet "$IP" 2525
```

Dentro de la sesión telnet (usa `HELO`, no `EHLO`, para que no se cuelgue):

```text
HELO prueba.org
MAIL FROM:<ga110@prueba.org>
RCPT TO:<ana@prueba.org>
DATA
Subject: Prueba Practica 9

Hola Ana, este correo sale por telnet desde Cloud Shell.
.
QUIT
```

⚠️ Si `DATA` responde `451 Temporary rejected by greylisting`, repite desde
`MAIL FROM` a los pocos segundos: la segunda vez responde `250 Mail queued for delivery`.

🎙️ *"Me conecto por telnet a la IP del balanceador en el puerto 2525. Con `MAIL FROM` indico el remitente y con `RCPT TO` la destinataria, Ana. Después `DATA`, el asunto, el cuerpo, un punto solo para terminar y `QUIT`. La primera vez el servidor aplica greylisting y rechaza temporalmente; al repetirlo acepta el mensaje."*

### Paso 3 — verificar en Ana

```bash
# Navegador: https://$IP  (puerto 443, WebMail)
# Usuario: ana@prueba.org / Ga110Ana2026
```

**En pantalla:** actualiza la bandeja de entrada de Ana; aparece el mensaje con
asunto *Prueba Practica 9*.

🎙️ *"Para verificar que ha llegado a Ana entro en el WebMail por el puerto 443 con su cuenta y actualizo la bandeja. Aquí está el mensaje. Esa es la comprobación de extremo a extremo: telnet → SMTP → buzón."*

### Paso 4 — coste

🎙️ *"En Autopilot no pago nodos, pago los recursos que pide el pod: 1 vCPU y 2 GB, que es el mínimo con el que Axigen arranca estable. El LoadBalancer añade su propio coste por hora. Por eso al terminar el bloque borro el clúster y con él el balanceador."*

**Respuesta corta:** se verifica entrando en el buzón de Ana por WebMail (o
revisando el maildir dentro del pod).

---

## 🎙️ Demo 6 — tras el apartado 17

**Preguntas:** acceso desde equipo local o solo Cloud Shell y por qué; explicar y
demostrar persistencia tras reiniciar; copia de seguridad.

> Datos reales de esta sesión: IP **`35.232.137.42`**; buzón de Ana
> `ana@prueba.org` / `Ga110Ana2026`; correo de prueba con asunto
> **`p9-persistente-ga110`** enviado ya con el PVC montado.

### Paso 1 — acceso local

```bash
IP=$(kubectl get svc mailserver-ga110 -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "$IP"                       # 35.232.137.42
kubectl get svc mailserver-ga110 -o wide
# Navegador local: https://35.232.137.42/  y  http://35.232.137.42:9000/
```

🎙️ *"Sí se puede acceder desde mi equipo local, no solo desde Cloud Shell. La razón es que el Service es de tipo `LoadBalancer`: crea una IP pública y una regla de reenvío en el balanceador de Google. Si en cambio fuera `ClusterIP`, solo sería alcanzable desde dentro del clúster, y desde fuera tendría que usar `kubectl port-forward` o el Cloud Shell. También podría restringirlo con una regla de firewall si no quiero que sea público."*

### Paso 2 — persistencia

```bash
kubectl get pvc axigen-disk
POD=$(kubectl get pods -l app=mailserver-ga110 -o json | \
  jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase=="Running") | .metadata.name' | head -1)
kubectl exec "$POD" -- df -h /axigen/var
# Comprobar ANTES del reinicio (da 4 ficheros: messages/00.hsf + índices)
kubectl exec "$POD" -- sh -c 'grep -rl "p9-persistente-ga110" /axigen/var/domains/prueba.org 2>/dev/null | wc -l'

# Enviar el correo con el PVC ya montado (greylisting: repetir el mismo sobre)
python3 - <<'PY'
import smtplib, time
from email.message import EmailMessage
for i in range(1, 15):
    try:
        with smtplib.SMTP("35.232.137.42", 2525, timeout=40) as s:
            s.ehlo("prueba.org")
            m = EmailMessage()
            m["From"] = "pepe@prueba.org"
            m["To"] = "ana@prueba.org"
            m["Subject"] = "p9-persistente-ga110"
            m.set_content("Mensaje de persistencia Practica 9 GKE.")
            s.send_message(m)
            print("ENVIADO"); break
    except Exception as e:
        print(i, type(e).__name__, e); time.sleep(30)
PY

kubectl delete pod "$POD"
# Esperar al pod nuevo (RWO puede tardar si el anterior estaba en otro nodo)
kubectl rollout status deployment/mailserver-ga110 --timeout=300s
POD=$(kubectl get pods -l app=mailserver-ga110 -o json | \
  jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase=="Running") | .metadata.name' | head -1)
kubectl exec "$POD" -- sh -c 'grep -rl "p9-persistente-ga110" /axigen/var/domains/prueba.org 2>/dev/null | wc -l'
# Navegador: WebMail de Ana → el correo sigue ahí
```

**Resultado real:** `4` ficheros antes del `delete pod` y `4` después; WebMail
`HTTP 200` y WebAdmin `HTTP 200` con la misma IP.

🎙️ *"La persistencia la he montado en `/axigen/var`, que es donde esta imagen guarda configuración y buzones. Uso un PVC de 10 gigas y un `initContainer` que copia la semilla con las cuentas la primera vez, porque un PVC recién creado está vacío y taparía los datos de la imagen. Ahora borro el pod: Kubernetes crea uno nuevo, y al entrar en el WebMail de Ana sigue el correo `p9-persistente-ga110`. No se pierden ni los enviados ni los recibidos."*

⚠️ **Gotcha real descubierto y corregido:** si el `initContainer` hace
`cp -a /axigen/var-seed/. /axigen/var/` **en cada arranque**, sobrescribe
`messages/00.hsf` con la versión semilla y el correo recibido desaparece al
reiniciar (viene `0` ficheros). La orden definitiva es condicional:

```yaml
command: ["sh", "-c", "if [ ! -d /axigen/var/domains/prueba.org ]; then cp -a /axigen/var-seed/. /axigen/var/; fi; chown -R 220:220 /axigen/var"]
```

**Respuesta corta:** PVC de 10 Gi en `/axigen/var` + `initContainer` de semilla
**solo si el PVC está vacío** + `fsGroup: 220`.

### Paso 3 — copia de seguridad

🎙️ *"Para hacer una copia de seguridad tengo dos opciones: un snapshot del disco que hay detrás del PVC, o un `kubectl cp` de `/axigen/var` a un bucket de Cloud Storage. La primera es más rápida; la segunda me permite guardar versiones fuera del clúster."*

### Cierre del vídeo 3 — ahorro

```bash
gcloud container clusters delete ga110-cluster-kubernetes --region=us-central1 --quiet
```

🎙️ *"Borro el clúster Autopilot. Aquí no pagaba por nodos sino por los recursos que pedí para el pod, un vCPU y dos gigas; al borrarlo dejo de pagarlos y además el crédito gratuito queda disponible para el último clúster."*

---

# Vídeo 4 — Apartados 18-21: LDAP

## 🎙️ Demo 7 — tras el apartado 20

**Preguntas:** ¿desplegado en `login-cluster` o hubo que crear otro?;
configuración adicional para que openldap y phpldapadmin se comuniquen.

### Paso 1 — mostrar el clúster y los pods

```bash
gcloud container clusters list
kubectl get pods
kubectl get svc
```

🎙️ *"Sí he podido desplegarlo en el clúster `ga110-cluster`, que es el clúster estándar que he recreado después de borrar el Autopilot. No ha hecho falta crear uno diferente: el apartado 20 pide `login-cluster`, y con `login = ga110` ese es `ga110-cluster`. Están los dos pods en `Running`: OpenLDAP y phpLDAPadmin."*

### Paso 2 — la configuración adicional

```bash
kubectl get deployment ga110-phpldapadmin -o yaml | grep -A2 PHPLDAPADMIN_LDAP_HOSTS
kubectl get svc ga110-openldap
```

🎙️ *"La configuración adicional imprescindible es `PHPLDAPADMIN_LDAP_HOSTS=ga110-openldap`. phpLDAPadmin necesita saber dónde está el servidor LDAP. Dentro del clúster no uso la IP del contenedor de la prueba local, porque cambiaría al reiniciar: uso el nombre DNS interno del Service de Kubernetes, que resuelve al pod de OpenLDAP. También he expuesto phpLDAPadmin con un LoadBalancer en el puerto 443 para poder entrar desde la URL pública."*

### Paso 3 — acceso

```bash
# Navegador: https://IP_DEL_LB
# Login: cn=admin,dc=prueba,dc=org
# Password: Admin
```

🎙️ *"Aquí estoy en la URL pública del balanceador, y entro con el DN de administrador `cn=admin,dc=prueba,dc=org` y la contraseña `Admin`, que son las que exige el enunciado."*

**Respuesta corta:** sí, en `ga110-cluster`; la clave es el DNS interno del
Service `ga110-openldap`.

---

## 🎙️ Demo 8 — tras el apartado 21

**Preguntas:** persistencia de las cuentas tras reiniciar; verificar usuarios
registrados aceptados y no registrados rechazados.

### Paso 1 — mostrar las tres cuentas

```bash
# En phpLDAPadmin: desplegar dc=prueba,dc=org → Ana, Pepe, María
```

🎙️ *"He creado las tres cuentas de usuario, Ana, Pepe y María, como pide el apartado 21. Ahí están en el árbol LDAP."*

### Paso 2 — reiniciar OpenLDAP

```bash
kubectl get pvc
kubectl delete pod -l app=ga110-openldap
kubectl get pods -w
```

🎙️ *"Antes de reiniciar enseño los dos PVC: uno para `/var/lib/ldap`, que es la base de datos, y otro para `/etc/ldap/slapd.d`, que es la configuración. Ahora borro el pod de OpenLDAP. Se crea uno nuevo y, al recargar phpLDAPadmin, las tres cuentas siguen ahí: están en los PVC, no en el contenedor."*

### Paso 3 — verificación positiva y negativa

```bash
# El administrador ve los tres DNs del árbol
kubectl run ldap-list --rm -it --restart=Never \
  --image=osixia/openldap:1.5.0 -- \
  ldapsearch -x -H ldap://ga110-openldap -b "dc=prueba,dc=org" \
  -D "cn=admin,dc=prueba,dc=org" -w Admin dn

# Usuario REGISTRADO con su contraseña → dn:cn=ana,dc=prueba,dc=org
kubectl run ldap-check --rm -it --restart=Never \
  --image=osixia/openldap:1.5.0 -- \
  ldapwhoami -x -H ldap://ga110-openldap \
  -D "cn=ana,dc=prueba,dc=org" -w Ga110Ana2026

# Mismo usuario con contraseña equivocada → Invalid credentials (49)
kubectl run ldap-bad --rm -it --restart=Never \
  --image=osixia/openldap:1.5.0 -- \
  ldapwhoami -x -H ldap://ga110-openldap \
  -D "cn=ana,dc=prueba,dc=org" -w Equivocada
```

🎙️ *"La prueba objetiva tiene tres partes. Con `ldapsearch` como administrador veo los tres DN del árbol: Ana, Pepe y María. Con `ldapwhoami`, Ana —que sí está registrada— se autentica con su contraseña correcta y devuelve su DN. Repito exactamente con una contraseña equivocada y el servidor devuelve `Invalid credentials`, código 49. Así demuestro tanto que los usuarios registrados se autentican como que los que no lo están son rechazados."*

> ⚠️ No uses `ldapsearch` con base `dc=prueba,dc=org` siendo Ana: las ACL por
> defecto de `osixia/openldap` devuelven `result: 32 No such object` aunque el
> bind sea correcto. Para autenticación, `ldapwhoami`.

**Respuesta corta:** `ldapsearch` con credenciales correctas → éxito; con
credenciales incorrectas → `Invalid credentials`.

### Cierre del vídeo 4 — estado final

```bash
gcloud container clusters list
gcloud artifacts repositories list --location=us-central1
kubectl get pods,pvc,svc
```

🎙️ *"He borrado el clúster Autopilot del bloque anterior porque ya no hacía falta, pero en este último bloque dejo el clúster `ga110-cluster`, sus dos PVC y su balanceador desplegados para que el resultado sea comprobable. Aviso del coste: mientras esté vivo cobra la cuota de gestión del clúster, el nodo `e2-small` y el LoadBalancer; se puede borrar al terminar la grabación si se quiere coste cero."*

---

# Anexo — Frases de rescate si algo falla mientras grabas

| Situación | Di esto |
|---|---|
| La IP del LoadBalancer tarda en aparecer | *"La regla de reenvío se está aprovisionando; en cuanto aparezca la IP repito la comprobación."* |
| Pod `Pending` por recursos | *"Autopilot ajusta los requests a sus mínimos; reviso el evento y, si hace falta, subo memoria y lo justifico."* |
| Ghost muestra "We'll be right back" | *"Ese mensaje significa que Ghost no ha podido arrancar: compruebo la variable `url` y el puerto 2368."* |
| Axigen en `CrashLoopBackOff` | *"Axigen necesita alrededor de 2 GB; con 1 Gi no arranca, por eso dejé requests y limits en 2 Gi."* |
| WebAdmin pide otra vez `/install` | *"El `docker commit` no incluye el volumen; por eso reconstruí la imagen con el Dockerfile y la copia semilla."* |
| phpLDAPadmin no conecta | *"Compruebo `PHPLDAPADMIN_LDAP_HOSTS`: debe ser el nombre del Service `ga110-openldap`, no una IP suelta."* |
| `ldapsearch` da `Invalid credentials` | *"Ese es precisamente el resultado esperado para el usuario no registrado; lo comento en voz alta."* |
| Duda de coste | *"Un clúster vacío sigue cobrando management fee; por eso lo borro en cuanto termino el bloque."* |
