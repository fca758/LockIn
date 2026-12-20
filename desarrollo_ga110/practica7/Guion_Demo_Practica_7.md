---
title: Guion de demo — Práctica 7 ARSO (ga110)
tags:
  - arso
  - gcp
  - practica
  - guion
  - demo
tipo: procedimiento
created: 2026-11-16
updated: 2026-11-16
---

# Guion de demo — Práctica 7 (almacenamiento compartido con contenedores)

Este es el guion para enseñar la práctica al profesor: qué se abre, qué se teclea, qué debe
salir y qué se dice. Está pensado para tres vídeos (los tres momentos "Demostrar y explicar
en el vídeo" del enunciado), pero también sirve para una demo en directo de 15-20 minutos.

**Todo lo que aparece aquí está ya montado y comprobado.** No hay que crear nada nuevo
antes de grabar: solo comprobar que sigue vivo (§0).

> Recordatorio: las **IPs externas son efímeras**. Cambian cada vez que se paran las
> instancias. Por eso el bloque §0 exporta variables; no escribas IPs a mano en el vídeo.

---

## 0. Diez minutos antes de grabar

### 0.1. Preflight (💻 en `docker-ga110`, por SSH)

```bash
cd ~/ga110/Terraform
terraform output -json nodos > ~/ga110-ips.json

export DOCKER_EXT=$(curl -s -H "Metadata-Flavor: Google" \
  http://metadata.google.internal/computeMetadata/v1/instance/network-interfaces/0/access-configs/0/external-ip)
export N1=$(jq -r '.["nodo1-ga110"].externa' ~/ga110-ips.json)
export N2=$(jq -r '.["nodo2-ga110"].externa' ~/ga110-ips.json)
export N3=$(jq -r '.["nodo3-ga110"].externa' ~/ga110-ips.json)
export N4=$(jq -r '.["nodo4-ga110"].externa' ~/ga110-ips.json)
export N1_INT=$(jq -r '.["nodo1-ga110"].interna' ~/ga110-ips.json)
export SSH_MGR="ssh -i $HOME/.ssh/usuario-ubuntu-ga110.pem ubuntu@$N1"

echo "docker=$DOCKER_EXT  n1=$N1  n1_int=$N1_INT  n2=$N2  n3=$N3  n4=$N4"

# /etc/hosts: cloud-init lo reescribe en cada arranque, así que se repone aquí.
# Sin estas dos líneas, `curl http://central.ejemplo.com` falla tras reiniciar.
grep -q central.ejemplo.com /etc/hosts || \
  printf "127.0.0.1 central.ejemplo.com\n127.0.0.1 sucursal.ejemplo.com\n" | sudo tee -a /etc/hosts >/dev/null
getent hosts central.ejemplo.com sucursal.ejemplo.com

# known_hosts: las IPs externas se reciclan entre máquinas, así que la clave
# guardada para una IP puede ser la de OTRA MV → "REMOTE HOST IDENTIFICATION
# HAS CHANGED". Se limpia y se vuelve a tomar la huella actual de cada nodo.
for ip in $(jq -r 'to_entries[].value.externa' ~/ga110-ips.json); do
  ssh-keygen -f "$HOME/.ssh/known_hosts" -R "$ip" >/dev/null 2>&1
  timeout 8 ssh-keyscan -H "$ip" 2>/dev/null >> "$HOME/.ssh/known_hosts"
done
sort -u "$HOME/.ssh/known_hosts" -o "$HOME/.ssh/known_hosts"
```

### 0.2. Comprobación de estado (debe salir todo como se indica)

```bash
# 4 nodos Ready, nodo1 Leader
$SSH_MGR 'sudo -n docker node ls'

# app-cluster 5/5 y servweb 4x 1/1
$SSH_MGR 'sudo -n docker service ls; sudo -n docker stack services servweb'

# las tres webs
curl -s -o /dev/null -w 'docker80  /central   -> %{http_code}\n'  http://$DOCKER_EXT/central
curl -s -o /dev/null -w 'docker80  /sucursal  -> %{http_code}\n'  http://$DOCKER_EXT/sucursal
curl -s -o /dev/null -w 'nodo1:80            -> %{http_code}\n'  http://$N1/
curl -s -o /dev/null -w 'app-cluster :8080   -> %{http_code}\n'  http://$N2:8080
curl -s -o /dev/null -w 'stack /central      -> %{http_code}\n'  http://$N1:8081/central
curl -s -o /dev/null -w 'stack /sucursal     -> %{http_code}\n'  http://$N1:8081/sucursal
```

Esperado: `4 nodos Ready` (nodo1 `Leader`), `app-cluster-ga110 5/5`, los cuatro servicios
`servweb_*` en `1/1`, y **200** en todo menos `/sucursal` (que da **302** al instalador de
WordPress, es lo correcto).

### 0.3. Ventanas que conviene tener abiertas

| Ventana     | Contenido                                                                                                                                                      |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Consola GCP | *Compute Engine → Instancias* (las 5 MVs) y *VPC → Firewall* (`allow-web-ga110`)                                                                               |
| Terminal 1  | SSH a `docker-ga110` (con las variables de §0.1 exportadas)                                                                                                    |
| Terminal 2  | Desde el **portátil**, entra a `docker-ga110` igual que en la Terminal 1 y desde ahí salta al manager: `$SSH_MGR`. (La clave `usuario-ubuntu-ga110.pem` **solo existe dentro de `docker-ga110`**; en el portátil no está) |
| Navegador   | pestañas: `http://$N1/`, `http://$N2:8080`, `http://$DOCKER_EXT/central`, `http://$DOCKER_EXT/sucursal`, `http://$N1:8081/central`, `http://$N1:8081/sucursal` |

### 0.4. Aparcar el clúster entre clases: **apagar sí, destruir no**

Sí, se puede apagar todo y volver a encenderlo sin perder el trabajo. Apagar una instancia
(`stop`) es como desenchufar el ordenador: **los discos siguen ahí**, y con ellos el Docker
instalado, las imágenes, el estado del Swarm, el plugin `vieux/sshfs`, el volumen
`sshvolumen-ga110` y el `terraform.tfstate`. Lo único que se pierde es lo que vive en RAM.

Lo que **sí** cambia al volver a encender:

| Cosa | ¿Sobrevive? | Detalle |
|---|---|---|
| Disco de arranque de las 5 MVs | Sí | `stop` no borra discos (`autoDelete` solo actúa al **borrar** la instancia) |
| Disco de datos `voldocker-ga110` (10 GB) | Sí | Tiene `autoDelete=False`, sobrevive incluso a borrar la MV |
| `/home/ubuntu/ga110` y el `terraform.tfstate` | Sí | Están en ese disco; `fstab` lo monta por UUID en cada arranque |
| IP **interna** (10.128.0.x) | Sí | Se conserva mientras la instancia exista → el volumen SSHFS sigue apuntando bien |
| IP **externa** | **No** | Es efímera: cambia en cada arranque. Por eso se regenera `~/ga110-ips.json` |
| Swarm, servicios, imágenes, `docker config`, plugin y volumen | Sí | Están en `/var/lib/docker` de cada disco |
| Contenedores de `servidorWeb` (`restart: always`) | Sí | Docker los levanta solo al arrancar |
| Datos de **MariaDB** (`db`) | **Depende** | Volumen **local** al nodo: si la tarea cae en otro nodo tras el arranque, la BD aparece vacía |

> **Consecuencia práctica:** instala WordPress *después* del último arranque, o acepta que al
> volver a encender `/sucursal` pueda pedir la instalación otra vez (2 minutos, se repite y ya).
> La web de Tomcat y las del apartado 9 sí vuelven siempre, porque su contenido está en el
> volumen compartido.

#### Apagar (💻 portátil con `gcloud`, o consola GCP)

Primero los workers y el manager, y al final la MV principal (así los servicios se apagan
ordenadamente antes de que desaparezca el servidor SSHFS):

```bash
gcloud compute instances stop nodo2-ga110 nodo3-ga110 nodo4-ga110 --zone=us-central1-a
gcloud compute instances stop nodo1-ga110 docker-ga110 --zone=us-central1-a
gcloud compute instances list --format='table(name,status)'
```

Sin `gcloud` a mano (token caducado o prisa): en la consola, *Compute Engine → Instancias*,
seleccionar las cinco → **Detener**. Tarda ~30-60 s por máquina.

**Coste:** paradas, el cómputo es **0**. Solo se facturan los discos (≈ 0,04 $/mes por cada
disco estándar de 10 GB), o sea céntimos al día hasta la demo.

#### Volver a encender (💻 portátil o consola)

```bash
gcloud compute instances start docker-ga110 --zone=us-central1-a
gcloud compute instances start nodo1-ga110 nodo2-ga110 nodo3-ga110 nodo4-ga110 --zone=us-central1-a
```

La MV principal primero: es el servidor SSHFS de todos los nodos. Aun así, si algún nodo
arranca antes y el montaje falla, no pasa nada: las tareas fallan, se reintentan y se
recuperan solas (por eso `restart_policy: any`). Si al cabo de 2-3 minutos algo sigue caído,
está el arreglo en el paso 4.

#### Recuperar el estado (💻 dentro de `docker-ga110`)

La IP nueva de `docker-ga110` se mira en la consola (o `gcloud compute instances describe
docker-ga110 --zone=us-central1-a --format='value(networkInterfaces[0].accessConfigs[0].natIP)'`).
Con ella, `ssh` como siempre y:

```bash
# 1) el disco de datos tiene que estar montado
findmnt /home/ubuntu/ga110          # debe decir /dev/sdb ext4

# 2) refrescar el state y regenerar el mapa de IPs (las externas han cambiado)
cd ~/ga110/Terraform
terraform apply -refresh-only -auto-approve
terraform output -json nodos > ~/ga110-ips.json
jq -r 'to_entries[] | "\(.key)\t\(.value.interna)\t\(.value.externa)"' ~/ga110-ips.json
```

```bash
# 3) comprobar el clúster (desde docker-ga110, contra el manager)
export N1=$(jq -r '.["nodo1-ga110"].externa' ~/ga110-ips.json)
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$N1 \
  'sudo -n docker node ls; sudo -n docker service ls; sudo -n docker stack services servweb'
```

> **Aviso con `known_hosts`:** las externas no solo cambian, se **intercambian** entre
> máquinas (en la prueba real, la IP que tenía `nodo1` pasó a `docker-ga110`). Si `ssh` se
> queja de `REMOTE HOST IDENTIFICATION HAS CHANGED`, no es un ataque: añade
> `-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null`, o limpia con
> `ssh-keygen -R <ip>`. El volumen SSHFS no se ve afectado, porque usa la IP **interna**.

Esperado: 4 nodos `Ready` (`nodo1` `Leader`), `app-cluster-ga110 5/5`, y los cuatro
`servweb_*` en `1/1`. Después, repetir las comprobaciones de §0.2 con las IPs nuevas.

```bash
# 4) solo si algo no vuelve solo
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$N1 'sudo -n docker service update --force app-cluster-ga110'
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$N1 'sudo -n docker service update --force servweb_central'
```

Y si el volumen se ve **vacío** dentro de un nodo (montó el SSHFS antes de que
`docker-ga110` estuviera listo):

```bash
ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@<IP_NODO> 'sudo systemctl restart docker'
```

…y luego `docker service update --force` del servicio que monta ese volumen.

#### Lo que **no** hay que hacer para "ahorrar"

- ❌ `terraform destroy`: se lleva por delante los nodos, y con ellos el plugin SSHFS, el
  volumen y el Swarm. Habría que repetir media práctica.
- ❌ Borrar las instancias desde la consola (`Delete` ≠ `Stop`). El disco de datos se salva,
  pero el resto del trabajo no.
- ❌ `gcloud compute instances stop` con `--discard-local-ssd` o similar: aquí no hay SSDs
  locales, pero la costumbre de "limpiar" es la que rompe las cosas.

**Regla mental:** `stop` = cerrar el portátil. `destroy`/`delete` = tirarlo a la basura.

> **Comprobado el 16/11/2026** (ciclo completo, no teoría): apagado total de las 5 MVs y
> arranque posterior → `findmnt` con `/dev/sdb ext4`, 4 nodos `Ready` (`nodo1` `Leader`),
> `app-cluster-ga110 5/5`, los cuatro `servweb_*` en `1/1`, el volumen con todo su contenido
> (`ROOT`, `servidorWeb`, `Terraform`…) y **200** en todas las URLs de §0.2. No hizo falta
> ningún `--force` ni `systemctl restart docker`: el clúster se recuperó solo.

---

## 1. Vídeo 1 — La MV principal, cloud-init y el volumen (apartados 1-3)

Duración objetivo: 4-5 min. Todo se hace **en `docker-ga110`** salvo lo que se indique.

| t | Dónde | Qué tecleas | Qué dices |
|---|---|---|---|
| 0:00 | Consola GCP | Instancias | "La práctica va sobre cinco máquinas `e2-micro` en `us-central1-a`: una principal, `docker-ga110`, y cuatro nodos. Todo en la misma zona para que el tráfico interno no se facture y las IPs privadas se vean entre sí." |
| 0:30 | Terminal MV | `docker --version; systemctl is-active docker` | "Docker 29.1.3 instalado por el script de arranque. No lo he instalado a mano: lo hace `cloud-init` la primera vez que arranca la máquina." |
| 0:45 | Terminal MV | `head -12 /home/ubuntu/ga110/script-ga110.sh` | "Este es el fichero que se pasa como *user-data*: un `#cloud-config` que instala Docker, `docker compose`, Terraform, `fuse3` y `jq`, crea el usuario y deja el disco listo. La primera línea `#cloud-config` es obligatoria; sin ella, cloud-init lo ignora." |
| 1:15 | Terminal MV | `cloud-init status; sudo tail -5 /var/log/cloud-init-output.log` | "`status: done` significa que cloud-init terminó; el log es lo que se mira si algo falta." |
| 1:40 | Terminal MV | `findmnt /home/ubuntu/ga110; df -h /home/ubuntu/ga110` | "El disco de 10 GB está montado en `/home/ubuntu/ga110`: es el **volumen compartido**. `findmnt` tiene que decir `/dev/sdb` y `ext4`." |
| 2:00 | Terminal MV | `grep ga110 /etc/fstab` | "Una sola línea, por **UUID** y con `nofail`: si el disco no está, la máquina arranca igual en vez de quedarse en emergencia. Por UUID porque `/dev/sdb` puede cambiar de nombre." |
| 2:20 | Terminal MV | `sudo blkid /dev/sdb` | "UUID y etiqueta `voldocker`. La etiqueta es la que pedía el enunciado." |
| 2:40 | Terminal MV | `ls -l /home/ubuntu/ga110` | "Dentro del volumen: `html/` (la web), `script-ga110.sh`, `terraform/`… Todo lo que se sirve sale de aquí, no del disco de arranque." |
| 3:00 | Terminal MV | `cat /home/ubuntu/ga110/html/index.html` | "Esta página es la que veremos servida desde los nodos del clúster: se edita **aquí** y aparece allí sin copiar nada." |
| 3:20 | Consola GCP | Discos | "El disco está adjunto a la instancia como `voldocker-ga110`, de 10 GB estándar, que es lo barato." |

**Preguntas que puede hacer aquí**

- *¿Por qué `/etc/fstab` y no montarlo a mano?* → para que persista en cada arranque; a mano
  se pierde al reiniciar.
- *¿Por qué `nofail`?* → para que un disco ausente no impida arrancar.
- *¿Por qué etiqueta y UUID a la vez?* → la etiqueta es cómoda y la pide el enunciado; el
  UUID es único y no cambia.

---

## 2. Vídeo 2 — Terraform, SSHFS, Swarm y las 5 réplicas (apartados 4-8)

Duración objetivo: 6-8 min. Terminal 1 = `docker-ga110`; Terminal 2 = `nodo1`.

| t | Dónde | Qué tecleas | Qué dices |
|---|---|---|---|
| 0:00 | Terminal 1 | `cd ~/ga110/Terraform && ls -l` | "El despliegue del clúster son cuatro ficheros: proveedor, variables, recursos y salidas. El `state` vive aquí, en el volumen, así que sobrevive a parar la máquina." |
| 0:15 | Terminal 1 | `grep -n "count\|name\s*=" main.tf \| head` | "Los cuatro nodos son **el mismo recurso repetido** con `count`: cambiar `node_count` a 3 o a 4 es cambiar una línea. Cada uno lleva la clave pública en el metadato `ssh-keys`, el tag `web-ga110` y el script que instala Docker." |
| 0:40 | Terminal 1 | `terraform state list; terraform output` | "El `state` conoce los cuatro nodos y sus IPs, interna y externa. La interna es la que importa para el almacenamiento: `10.128.0.33` en `nodo1`, etc." |
| 1:00 | Terminal 2 | `hostname; sudo docker node ls` | "Ya en `nodo1`, que es el manager del Swarm: cuatro nodos `Ready`, `nodo1` como `Leader`." |
| 1:20 | Terminal 2 | `sudo docker plugin ls` | "El plugin `vieux/sshfs` está habilitado en los cuatro nodos. Lo instala el script `preparar-sshfs.sh`, que además crea un par de claves por nodo y autoriza la pública en `docker-ga110`." |
| 1:40 | Terminal 2 | `sudo docker volume inspect sshvolumen-ga110 --format '{{.Driver}} {{.Options.sshcmd}}'` | "El volumen no guarda datos: **monta por SSHFS** el directorio `/home/ubuntu/ga110` de `docker-ga110`. Por eso todos los nodos ven el mismo contenido." |
| 2:00 | Terminal 2 | `sudo docker run --rm -v sshvolumen-ga110:/datos alpine ls /datos` | "La prueba de fuego: un contenedor desechable que lista el volumen. Sale el contenido real de `docker-ga110`." |
| 2:20 | Terminal 1 + 2 | editar `html/index.html` en `docker-ga110` y repetir el `docker run` en `nodo1` | "Cambio la página en la máquina principal… y en `nodo1` ya está el cambio, sin copiar ni redesplegar. Eso es el almacenamiento compartido." |
| 2:50 | Terminal 2 | `sudo docker ps` | "`app-nodo1-ga110`: nginx en el puerto **80** de `nodo1`, montando el volumen en `/usr/share/nginx/html`. El 80 de esta máquina queda ocupado por esto." |
| 3:10 | Navegador | `http://<IP_NODO1>/` | "Y aquí está la página, servida desde el volumen de `docker-ga110`." |
| 3:25 | Terminal 2 | `sudo docker service ls; sudo docker service ps app-cluster-ga110` | "El servicio del apartado 8: cinco réplicas de nginx. `ps` enseña **en qué nodo** está cada tarea: dos en `nodo2`, dos en `nodo4`, una en `nodo1`… repartidas por el scheduler." |
| 3:50 | Navegador | `http://<IP_NODO2>:8080` y `http://<IP_NODO3>:8080` | "Mismo contenido desde el 8080 de cualquier nodo, aunque en ese nodo no haya ninguna réplica: eso es el *routing mesh*." |
| 4:15 | — | *(pregunta)* | "¿Por qué el 8080 y no el 80? Porque el 80 de `nodo1` ya lo ocupa `app-nodo1`, y el mesh necesita el puerto libre en **todos** los nodos. El enunciado permite reasignarlo." |
| 4:30 | Terminal 2 | `sudo docker service scale app-cluster-ga110=12` y luego `docker service ps ... \| grep Running` | "Al escalar, el scheduler reparte las réplicas nuevas entre los nodos. Todas montan el mismo volumen, así que todas sirven lo mismo." |
| 5:00 | Terminal 2 | `sudo docker service scale app-cluster-ga110=5` | "Y vuelvo a las 5 que pide el enunciado." |

**Preguntas del bloque 1 (respuestas cortas)**

- *¿Se navega desde `docker-ga110` y desde `nodo1`?* → Sí. `docker-ga110` sirve en su 80
  las webs del apartado 9; `nodo1` sirve `app-nodo1-ga110` en su 80 desde el volumen.
- *¿En qué host corre cada contenedor?* → `app-nodo1` solo en `nodo1`; `app-cluster`
  repartido entre los cuatro (lo enseña `docker service ps`).
- *¿Se puede navegar desde `nodo3`?* → Sí: el mesh publica el 8080 en todos los nodos y
  reenvía a una réplica viva.
- *¿Cómo se comprueba que el volumen se comparte entre hosts?* → se edita el `index.html` en
  `docker-ga110` y el cambio aparece en los nodos sin redesplegar.
- *¿Qué pasa al escalar?* → réplicas nuevas en otros nodos, todas con el mismo volumen y
  por tanto el mismo contenido.

---

## 3. Vídeo 3 — Subdominios y stack con Tomcat/WordPress (apartados 9-10)

Duración objetivo: 7-9 min.

### 3.1. Apartado 9 — las webs de `ejemplo.com` en `docker-ga110` (~3 min)

| t | Dónde | Qué tecleas | Qué dices |
|---|---|---|---|
| 0:00 | Terminal 1 | `cd ~/ga110/servidorWeb && cat docker-compose.yml` | "El compose del enunciado: `central` y `sucursal` construidas desde `httpd`, con `VIRTUAL_HOST`, y un `nginx-proxy` que lee el socket de Docker. He añadido un `router` y he movido el proxy al 8080: explico por qué." |
| 0:30 | Terminal 1 | `sudo docker compose ps` | "Cuatro contenedores: central, sucursal, el proxy por nombre en el 8080 y el router por ruta en el 80." |
| 0:50 | Terminal 1 | `getent hosts central.ejemplo.com sucursal.ejemplo.com` | "No hay DNS real para `ejemplo.com`, así que los nombres se resuelven en `/etc/hosts` apuntando a `127.0.0.1`. Eso cumple el acceso **por nombre** desde dentro de la máquina." |
| 1:10 | Terminal 1 | `curl -s http://central.ejemplo.com; echo; curl -s http://sucursal.ejemplo.com` | "Y aquí están las dos webs por nombre." |
| 1:35 | Terminal 1 | `curl -s http://127.0.0.1/central; echo; curl -s http://127.0.0.1/sucursal` | "Pero desde fuera no hay DNS: el navegador manda `Host: <IP>` y el `nginx-proxy` contesta 503 porque solo enruta por `Host`. Por eso el `router` enruta por **ruta**: `/central` y `/sucursal`." |
| 2:05 | Terminal 1 | `curl -s -H 'Host: central.ejemplo.com' http://127.0.0.1:8080` | "El proxy por nombre sigue funcionando en el 8080, que es lo que demuestra el `VIRTUAL_HOST` del enunciado." |
| 2:25 | Navegador | `http://<IP_DOCKER>/central` y `/sucursal` | "Y desde el navegador del portátil, por la IP pública: `/central` y `/sucursal`. Esto es lo que pide la demo." |

**Lo que hay que saber explicar (pregunta del enunciado)**

1. **`/etc/hosts`** resuelve los nombres solo *dentro* de la MV. No hay DNS de `ejemplo.com`.
2. **El proxy del enunciado enruta solo por `Host`** (`VIRTUAL_HOST`). Desde fuera el `Host`
   es la IP, así que devuelve 503. Solución: un `router` nginx que enruta por **ruta**
   (`location /central`, `location /sucursal`) sin tocar el proxy original.
3. **Firewall**: la MV solo tenía el tag `ssh-ga110`; se le añade `web-ga110`, que es el
   destino de la regla `allow-web-ga110` (tcp 80, 8080, 8081).
4. El 80 de la MV no colisiona con el 80 de `nodo1`: son máquinas distintas. El 8080 del
   `nginx-proxy` es local a `docker-ga110`.

### 3.2. Apartado 10 — stack `servweb` en el Swarm (~4 min)

| t | Dónde | Qué tecleas | Qué dices |
|---|---|---|---|
| 0:00 | Terminal 2 | `sudo docker stack services servweb; sudo docker stack ps servweb` | "Cuatro servicios: `central` con **Tomcat**, `sucursal` con **WordPress**, `db` con MariaDB y el `router`. El router está fijado al manager y los demás a los workers." |
| 0:25 | Terminal 2 | `sudo docker config ls` | "La configuración del router no va en un fichero del host: va en un `docker config`. En Swarm no hay bind-mounts, y así llega a cualquier nodo donde caiga la tarea." |
| 0:45 | Navegador | `http://<IP_NODO1>:8081/central` | "Tomcat sirviendo la página del volumen compartido." |
| 1:00 | Navegador | `http://<IP_NODO1>:8081/sucursal` | "Y WordPress: sale el instalador porque la base de datos está vacía. Eso prueba que WordPress está vivo y conectado a MariaDB." |
| 1:20 | Terminal 2 | `sudo docker stack ps servweb --format '{{.Name}} {{.Node}}'` | "Aquí se ve el reparto real: cada tarea en un nodo distinto." |
| 1:40 | Navegador | `http://<IP_NODO2>:8081/central` | "Y desde la IP de un worker, lo mismo: *routing mesh*." |
| 2:00 | — | *(pregunta)* | "¿Por qué el 8081? El 8080 ya lo publica `app-cluster-ga110`, y Swarm no permite dos servicios en el mismo puerto del mesh. El 80 tampoco: en `nodo1` lo ocupa `app-nodo1`." |
| 2:20 | Terminal 1 | `ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ubuntu@$N3 'sudo reboot'` (o, desde el portátil: `gcloud compute instances reset nodo3-ga110 --zone=us-central1-a`) | "Y el apartado f: reinicio un worker en caliente. El router está en el manager, así que el servicio sigue respondiendo." |
| 2:50 | Terminal 2 | *(esperar ~60 s)* `sudo docker node ls; sudo docker stack services servweb` | "El nodo vuelve solo al Swarm como `Ready` y las tareas se recrean solas: no he vuelto a hacer `stack deploy`. El estado del Swarm vive en `/var/lib/docker/swarm`, y los servicios tienen `restart_policy: any`." |
| 3:20 | Navegador | recargar `/central` y `/sucursal` | "Sigue funcionando después del reinicio. Eso es lo que pedía el apartado f." |

**Opcional (si quieres que quede redondo)**: completar la instalación de WordPress en el
formulario con BD `db`, usuario `wp`, contraseña `wp-ga110`, nombre `wordpress`. Después,
`/sucursal` muestra la portada.

**Preguntas del bloque 2 (respuestas cortas)**

- *¿Qué modificaciones para que funcione el stack?* → volumen SSHFS como `external`;
  configuración del router por `docker config`; router al manager y resto a workers;
  MariaDB con volumen **local** (no sobre SSHFS); publicar en **8081** por el conflicto con
  el 8080 y el 80.
- *¿IP privada vs pública del líder?* → mismo contenido; la privada solo se alcanza desde
  la VPC, la pública exige el firewall abierto.
- *¿Y con la IP de un worker?* → igual, por el *routing mesh*.
- *¿Y con otros puertos?* → idéntico; solo cambia la regla de firewall.
- *¿Sobrevive a reinicios?* → sí: Docker habilitado al arranque, estado del Swarm en disco,
  `restart_policy: any` y el router fijado al manager.

---

## 4. Chuleta de una línea (para tener a mano)

| Idea | Frase |
|---|---|
| Volumen | "Disco `ext4` montado por UUID en `/home/ubuntu/ga110`, con `nofail`." |
| SSHFS | "El volumen no guarda datos: monta por SSH el directorio de `docker-ga110` en cada nodo." |
| Swarm | "Un manager (`nodo1`) y tres workers; el estado vive en `/var/lib/docker/swarm`." |
| Routing mesh | "El puerto publicado escucha en todos los nodos y reenvía a una réplica viva." |
| Escalado | "`docker service scale` reparte réplicas nuevas; todas ven el mismo volumen." |
| Subdominios | "`/etc/hosts` para dentro, router por ruta para fuera; el proxy del enunciado solo enruta por `Host`." |
| Stack | "Tomcat y WordPress sobre el volumen compartido; MariaDB con volumen local." |
| Persistencia | "Docker al arranque + estado en disco + `restart_policy: any`." |

---

## 5. Si algo falla en directo

| Síntoma | Arreglo rápido |
|---|---|
| `/sucursal` da 502 | La tarea de WordPress está arrancando: espera 40 s o `docker service update --force servweb_sucursal` |
| `/sucursal` pide instalar WordPress otra vez | La tarea de `db` cayó en otro nodo tras apagar/encender y su volumen es local: reinstala (2 min) o asume que la BD se reinicia |
| `/central` da 502 | Tomcat aún no está: `docker stack services servweb` y espera a `1/1` |
| `/datos` vacío en un nodo | `sudo systemctl restart docker` en ese nodo; luego `docker service update --force <servicio>` |
| 8080 no responde | `docker service ps app-cluster-ga110`; si hay tareas `Shutdown`, `docker service update --force app-cluster-ga110` |
| El navegador no carga por IP | ¿La IP es la de ahora? `terraform output -json nodos`; y comprueba el tag `web-ga110` |
| `ssh: Connection refused` | La MV está arrancando (no es firewall: el firewall descarta y da *timeout*) |

---

## 6. Lo que NO se hace en la demo

- **No** `terraform destroy`: los nodos guardan el plugin SSHFS, el volumen y el Swarm.
- **No** `docker stack rm servweb`: se perdería la demo del apartado 10.
- **No** `docker compose down` en `servidorWeb`: se perderían las webs del apartado 9.
- **No** borrar instancias para ahorrar: para eso está `stop` (§0.4), que conserva los discos.

Si el profesor pregunta cómo se limpiaría:

```bash
cd ~/ga110/Terraform && terraform destroy -auto-approve
# y en docker-ga110:
cd ~/ga110/servidorWeb && sudo docker compose down
gcloud compute instances delete docker-ga110 --zone=us-central1-a
```

Eso es el bloque 6 de la guía. Se hace **después** de la demo, nunca antes.
