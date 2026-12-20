---
title: Guía de reconstrucción total — de cero a producción
tags:
  - arso
  - gcp
  - guia
updated: 2026-12-04
---

# Guía de reconstrucción total

> Cómo montar **todo el laboratorio desde cero**, en un proyecto nuevo, con el mínimo coste y dejándolo en producción. Cada fase explica **qué**, **por qué** y **cómo se verifica**. Los enunciados concretos están en `Ejercicios/`.

## Mapa

```text
F0 Proyecto ──► F1 Red ──► F2 Cómputo ──► F3 Almacenamiento
                                   │
                                   ├──► F4 Servicios web
                                   ├──► F5 Contenedores
                                   └──► F6 K8s / Serverless
                                                    │
                                            F7 Producción y limpieza
```

Regla: **no se pasa de fase sin `./Evaluador/evaluar.sh` en verde y un reboot test**.

---

## F0 — Proyecto (5 min, 0 €)

Sigue `04_Protocolo_Proyecto_Nuevo.md`. Resumen:

```sh
gcloud projects create "$PROJECT"
gcloud billing projects link "$PROJECT" --billing-account=$BILLING
gcloud config set project "$PROJECT"
gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="user:$PROFESOR" --role=roles/owner
gcloud services enable compute.googleapis.com container.googleapis.com \
  run.googleapis.com artifactregistry.googleapis.com
```

**Por qué**: sin facturación no se puede crear nada; sin APIs habilitadas los comandos fallan con `SERVICE_DISABLED`; sin Owner el profesor no puede evaluar.

**Verificación**: `./Evaluador/evaluar.sh proyecto`.

**Riesgo**: crear recursos en el proyecto viejo. Comprueba `gcloud config list` antes de cada fase.

---

## F1 — Red base (10 min, 0 €)

### Decisión: red auto vs custom

| | Auto | Custom |
|---|---|---|
| Subredes | una por región, automáticas | las defines tú |
| Rutas | automáticas | tú |
| Control | bajo | total |
| Uso en ARSO | P6 (comparar) | P4, P5, P6 (net2), examen |

**Elegimos custom** porque el examen suele pedir rangos concretos y aislamiento.

```sh
gcloud compute networks create net-$LOGIN --subnet-mode=custom
gcloud compute networks subnets create subnet-$LOGIN \
  --network=net-$LOGIN --range=10.0.0.0/24 --region=$REGION

# Firewall mínimo: SSH solo desde tu IP, ICMP interno, HTTP/HTTPS a tags
MYIP=$(curl -s https://ifconfig.me)
gcloud compute firewall-rules create allow-ssh-$LOGIN --network=net-$LOGIN \
  --allow=tcp:22 --source-ranges="$MYIP/32" --target-tags=ssh
gcloud compute firewall-rules create allow-internal-$LOGIN --network=net-$LOGIN \
  --allow=tcp,udp,icmp --source-ranges=10.0.0.0/8
gcloud compute firewall-rules create allow-web-$LOGIN --network=net-$LOGIN \
  --allow=tcp:80,tcp:443 --source-ranges=0.0.0.0/0 --target-tags=web
```

**Por qué el tag**: el firewall se aplica solo a instancias etiquetadas; así no abres puertos a MVs que no los necesitan.

**Salida a Internet sin IP pública**: Cloud NAT (útil para MVs privadas que deben actualizar paquetes).

```sh
gcloud compute routers create r-$LOGIN --network=net-$LOGIN --region=$REGION
gcloud compute routers nats create nat-$LOGIN --router=r-$LOGIN --region=$REGION \
  --auto-allocate-nat-external-ips --nat-all-subnet-ip-ranges
```

**Verificación**:

```sh
gcloud compute networks subnets list --filter="network:net-$LOGIN"
gcloud compute routes list --filter="network:net-$LOGIN"
gcloud compute firewall-rules list --filter="network:net-$LOGIN"
```

**Coste**: red, subredes, rutas y firewall son gratis. Cloud NAT ~0,044 $/h.

---

## F2 — Cómputo y acceso (10 min, ~0 €)

### Decisión: tipo de máquina

| Tipo | Coste | Uso |
|---|---|---|
| `e2-micro` | Free Tier (1 por cuenta, 744 h) | todo lo posible |
| `e2-small` | ~12 €/mes | Mikrotik, Swarm, GKE nodos |
| `e2-medium` | ~24 €/mes | solo si el servicio no arranca |

```sh
gcloud compute instances create servidor-$LOGIN --zone=$ZONE \
  --machine-type=e2-micro --image-family=debian-12 --image-project=debian-cloud \
  --boot-disk-size=10GB --boot-disk-type=pd-standard --tags=ssh,web \
  --metadata=enable-oslogin=FALSE \
  --metadata=ssh-keys="$LOGIN:$(cat ~/.ssh/$LOGIN-ssh-key.pub)"
```

**Por qué `enable-oslogin=FALSE`**: con OS Login activo, las claves de metadatos se ignoran y el examen pide `ssh -i login-ssh-key`.

**Acceso**:

```sh
ssh -i ~/.ssh/$LOGIN-ssh-key -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=no $LOGIN@IP
```

**Verificación**: `hostname; whoami` debe devolver la VM y el usuario.

**Persistencia**: nada que instales sobrevive a un borrado de VM; para eso están los discos (F3) y las imágenes.

---

## F3 — Almacenamiento, RAID y backup (30 min, ~0,50 €)

### Decisión: disco nuevo vs RAID vs LVM

| Necesidad | Solución |
|---|---|
| Datos que sobreviven a la VM | disco persistente + `fstab` por UUID |
| Tolerancia a fallo de disco | RAID 1 (2 discos) o RAID 5 (3+) |
| Flexibilidad de tamaño | LVM |
| Backup puntual | snapshot / imagen |
| Backup automático | script + cron + rotación |

### 3.1 Disco persistente

```sh
gcloud compute disks create vol-$LOGIN --size=20GB --type=pd-standard --zone=$ZONE
gcloud compute instances attach-disk servidor-$LOGIN --disk=vol-$LOGIN --zone=$ZONE
```

En la VM:

```sh
lsblk
sudo mkfs.ext4 -F /dev/sdb
sudo mkdir -p /mnt/disks/mnt_dir
UUID=$(sudo blkid -s UUID -o value /dev/sdb)
echo "UUID=$UUID /mnt/disks/mnt_dir ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo mount -a && sudo findmnt /mnt/disks/mnt_dir
sudo chown -R $USER:$USER /mnt/disks/mnt_dir
```

**Por qué UUID y no `/dev/sdb`**: el nombre del dispositivo puede cambiar al reiniciar o al añadir discos; el UUID no.

**Por qué `nofail`**: si el disco no está, la VM arranca igualmente (evita quedarse fuera por SSH).

**Verificación**: crear un fichero, `sudo reboot`, comprobar que sigue.

### 3.2 RAID 5

3 discos de 10 GB → **20 GB útiles**, tolera **1 fallo**.

```sh
sudo mdadm --create /dev/md0 --level=5 --raid-devices=3 /dev/sdb /dev/sdc /dev/sdd
sudo mkfs.ext4 /dev/md0
sudo mkdir -p /mnt/raid && sudo mount /dev/md0 /mnt/raid
sudo mdadm --detail --scan | sudo tee -a /etc/mdadm/mdadm.conf
sudo update-initramfs -u
# fstab con el UUID de /dev/md0
```

**Por qué `mdadm.conf` + `update-initramfs`**: sin eso, el array no se ensambla al arrancar y `fstab` falla.

**Simulación de fallo** (pregunta típica):

```sh
sudo mdadm /dev/md0 --fail /dev/sdc --remove /dev/sdc
cat /proc/mdstat                       # degradado
sudo mdadm /dev/md0 --add /dev/sdc     # rebuild
```

**Verificación**: `cat /proc/mdstat` → `[UUU]`; `findmnt /mnt/raid`; reboot y repetir.

### 3.3 Backup con rotación

```sh
#!/usr/bin/env bash
# /home/ubuntu/copia_seguridad.sh
set -euo pipefail
DEST=/mnt/disks/mnt_dir
NAME="copia-$LOGIN-$(date +%d_%m_%Y).tar.gz"
tar czf "$DEST/$NAME" /home
# conservar las 5 más recientes
ls -1t "$DEST"/copia-*.tar.gz | tail -n +6 | xargs -r rm -f
```

```sh
chmod +x /home/ubuntu/copia_seguridad.sh
( crontab -l 2>/dev/null; echo "0 1 * * * /home/ubuntu/copia_seguridad.sh >> /var/log/copia.log 2>&1" ) | crontab -
```

**Verificación**: `crontab -l`, ejecutar a mano, `ls -lh $DEST`, y `grep CRON /var/log/syslog`.

### 3.4 Resize

```sh
gcloud compute disks resize vol-$LOGIN --size=40GB --zone=$ZONE
sudo resize2fs /dev/sdb
df -h ; sudo lsblk
```

**Pregunta clásica**: sin reiniciar, `df` puede no reflejar el nuevo tamaño; `lsblk` sí ve el disco. Tras `resize2fs` (o reinicio si hay partición), coinciden.

---

## F4 — Servicios web (20 min, ~0,10 €)

### Decisión: Apache vs Nginx

| | Apache | Nginx |
|---|---|---|
| Simplicidad LAMP | alta | media |
| Proxy inverso | módulos | nativo |
| Uso en ARSO | P2, P4 | P7, P8 |

```sh
sudo apt update && sudo apt install -y apache2 mariadb-server php libapache2-mod-php
sudo systemctl enable --now apache2 mariadb
echo '<?php phpinfo(); ?>' | sudo tee /var/www/html/phpinfo.php
```

TLS autofirmado:

```sh
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/self.key -out /etc/ssl/certs/self.crt \
  -subj "/CN=servidor-$LOGIN"
sudo a2enmod ssl && sudo systemctl reload apache2
```

**Verificación**: `curl -I http://IP`, `curl -k https://IP`, `curl http://IP/phpinfo.php`.

**Subdominios** (P7): `nginx-proxy` + `VIRTUAL_HOST`; en `/etc/hosts` de la MV, `127.0.0.1 central.ejemplo.com`. Para que sobreviva a cloud-init, editar `/etc/cloud/templates/hosts.debian.tmpl`.

---

## F5 — Contenedores y almacenamiento compartido (45 min, ~0,30 €)

### Decisión: VM + Docker vs Swarm vs K8s

| | 1 VM + Docker | Swarm | K8s |
|---|---|---|---|
| Complejidad | baja | media | alta |
| HA | no | sí | sí |
| Coste | 1 VM | 3–4 VMs | clúster |
| Uso | P7 inicio | P7 | P8/P9 |

### 5.1 Docker + Compose

```sh
sudo apt install -y docker.io docker-compose-plugin
sudo usermod -aG docker $USER && newgrp docker
docker run -d --name web -p 80:80 --restart always nginx
```

### 5.2 Volumen compartido por SSHFS

En el nodo que consume:

```sh
sudo apt install -y sshfs
docker plugin install vieux/sshfs DEBUG=1
docker volume create -d vieux/sshfs \
  -o sshcmd=$LOGIN@IP_DOCKER:/home/$LOGIN \
  -o password=<pass> sshvolumen-$LOGIN
```

**Gotcha**: si reinicias la VM que sirve el volumen, hay que reiniciar Docker en los nodos consumidores (los montajes SSHFS se cuelgan).

### 5.3 Swarm

```sh
docker swarm init --advertise-addr <IP_PRIVADA>
docker swarm join --token <TOKEN> <IP_MANAGER>:2377   # en cada worker
docker node ls
docker service create --name app --replicas 5 --publish 80:80 nginx
docker service scale app=10
```

**Por qué Deployments/servicios y no `docker run`**: el servicio se recrea solo si muere o si la VM reinicia (con `--restart` no basta para réplicas).

---

## F6 — Kubernetes y serverless (60 min, ~0,40 €)

### Decisión: GKE vs Cloud Run

| | GKE | Cloud Run |
|---|---|---|
| Coste en reposo | nodos encendidos | 0 |
| Control | total | limitado |
| Uso | P8, P9 | P8, P9 (blog, LDAP no) |

```sh
gcloud container clusters create $LOGIN-cluster --zone=$ZONE \
  --num-nodes=3 --machine-type=e2-small --disk-size=20
gcloud container clusters get-credentials $LOGIN-cluster --zone=$ZONE
kubectl get nodes
```

**Por qué clúster zonal**: el primero es gratis por cuenta de facturación; el regional multiplica nodos y coste.

Despliegue + servicio + PVC:

```sh
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer
kubectl apply -f pvol-claim.yaml
kubectl get svc,pvc,pv -w
```

**Pregunta clásica**: si borras un **pod**, el Deployment lo recrea; si borras el **Deployment**, desaparecen los pods; el **PVC** conserva los datos.

Cloud Run:

```sh
gcloud run deploy web-$LOGIN --image=... --region=europe-west1 \
  --allow-unauthenticated --port=8080
```

**Ventaja**: escala a cero, coste 0 sin tráfico. **Limitación**: sin estado local; para persistencia, Cloud SQL o un contenedor con volumen (GKE).

---

## F7 — Producción y limpieza

### Antes de entregar

```sh
cd ~/ARSO/Estudio/Evaluador && set -a && source perfil.env && set +a
./evaluar.sh todo
cd ~/ARSO/Estudio && ./scripts/inventario.sh
```

Checklist:

- [ ] Nombres exactos del enunciado.
- [ ] Todo sobrevive a un reboot.
- [ ] Puertos abiertos solo donde toca.
- [ ] IPs estáticas solo las pedidas.
- [ ] El profesor es Owner.
- [ ] Facturación adjunta.
- [ ] Presupuesto con alertas.

### Al terminar

```sh
./scripts/kill-switch.sh            # dry-run: enseña qué borraría
./scripts/kill-switch.sh --apply    # borra
gcloud projects delete "$PROJECT"   # solo cuando ya esté corregido
```

**Por qué borrar el proyecto entero**: es la única forma de garantizar coste 0 (discos, IPs, snapshots e imágenes huérfanas facturan aunque no haya VMs).

---

## Tabla de decisiones rápidas

| Pregunta del examen | Respuesta corta |
|---|---|
| ¿Auto o custom? | Custom si piden rangos o aislamiento |
| ¿IP efímera o estática? | Estática solo si la piden o hay entrega |
| ¿Snapshot o imagen? | Snapshot = backup; imagen = plantilla/MIG |
| ¿RAID 5 o 10? | 5 con 3 discos (20 GB útiles, 1 fallo); 10 con 4 (20 GB, 2 fallos) |
| ¿LVM o partición? | LVM si piden redimensionar/flexibilidad |
| ¿Mikrotik o Cloud NAT? | Mikrotik si piden router propio/segmentación |
| ¿Docker o K8s? | Docker para 1 VM; K8s si piden réplicas/HA |
| ¿GKE o Cloud Run? | Cloud Run si no piden clúster (coste 0) |
| ¿Qué dejo encendido? | Lo mínimo que el script necesite para evaluar |
