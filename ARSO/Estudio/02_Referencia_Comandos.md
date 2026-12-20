---
title: Referencia de comandos — ARSO
tags:
  - arso
  - gcp
  - referencia
updated: 2026-12-04
---

# Referencia de comandos por tarea

> Consulta, no memorización. La chuleta memorizable está en `01_Chuleta_Examen.md`.

## Índice

1. [gcloud: proyecto, facturación e IAM](#1-gcloud-proyecto-facturación-e-iam)
2. [Cómputo](#2-cómputo)
3. [Discos, snapshots e imágenes](#3-discos-snapshots-e-imágenes)
4. [Redes](#4-redes)
5. [Linux: usuarios, permisos y paquetes](#5-linux-usuarios-permisos-y-paquetes)
6. [Linux: almacenamiento, RAID y LVM](#6-linux-almacenamiento-raid-y-lvm)
7. [Linux: servicios, red y diagnóstico](#7-linux-servicios-red-y-diagnóstico)
8. [Mikrotik RouterOS](#8-mikrotik-routeros)
9. [Docker, Compose y Swarm](#9-docker-compose-y-swarm)
10. [Kubernetes y GKE](#10-kubernetes-y-gke)
11. [Serverless y registros](#11-serverless-y-registros)
12. [Coste](#12-coste)

---

## 1. gcloud: proyecto, facturación e IAM

```sh
gcloud auth login                       # añadir/cambiar cuenta
gcloud auth list
gcloud config configurations list
gcloud config configurations activate lab
gcloud config set project "$PROJECT"
gcloud config set compute/region "$REGION"
gcloud config set compute/zone "$ZONE"

gcloud projects create "$PROJECT" --name="ARSO $LOGIN"
gcloud projects list --format="table(projectId,name,lifecycleState)"
gcloud projects describe "$PROJECT"
gcloud projects delete "$PROJECT"

gcloud billing accounts list
gcloud billing projects link "$PROJECT" --billing-account=XXXXXX-XXXXXX-XXXXXX
gcloud billing projects describe "$PROJECT"
gcloud billing accounts describe XXXXXX-XXXXXX-XXXXXX

gcloud services list --available | grep -i run
gcloud services enable compute.googleapis.com run.googleapis.com
gcloud services list --enabled --format="value(config.name)"

gcloud iam service-accounts create sa-$LOGIN --display-name="SA $LOGIN"
gcloud iam service-accounts keys create sa-$LOGIN.json \
  --iam-account=sa-$LOGIN@$PROJECT.iam.gserviceaccount.com   # ¡no versionar!
gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="serviceAccount:sa-$LOGIN@$PROJECT.iam.gserviceaccount.com" \
  --role=roles/compute.admin
```

Roles que aparecen en las prácticas:

| Rol | Para qué |
|---|---|
| `roles/owner` | Profesor / propietario |
| `roles/editor` | Casi todo, sin IAM |
| `roles/compute.admin` | VMs, discos, redes |
| `roles/storage.admin` | Buckets |
| `roles/artifactregistry.writer` | Subir imágenes |
| `roles/run.admin` | Cloud Run |
| `roles/container.admin` | GKE |
| `roles/billing.user` | Enlazar facturación |

## 2. Cómputo

```sh
gcloud compute machine-types list --filter="zone:$ZONE"
gcloud compute images list --filter="name~debian-12"

gcloud compute instances create "$VM" --zone=$ZONE --machine-type=e2-micro \
  --image-family=debian-12 --image-project=debian-cloud \
  --boot-disk-size=10GB --boot-disk-type=pd-standard \
  --tags=allow-ssh --can-ip-forward \
  --metadata=ssh-keys="$LOGIN:$(cat ~/.ssh/$LOGIN-ssh-key.pub)" \
  --metadata=enable-oslogin=FALSE

gcloud compute instances list \
  --format="table(name,zone,status,machineType.basename(),networkInterfaces[0].networkIP,networkInterfaces[0].accessConfigs[0].natIP)"
gcloud compute instances describe "$VM" --zone=$ZONE
gcloud compute instances stop|start|reset|delete "$VM" --zone=$ZONE
gcloud compute instances add-metadata "$VM" --zone=$ZONE --metadata=clave=valor
gcloud compute instances attach-disk "$VM" --disk="$DISK" --zone=$ZONE
gcloud compute instances detach-disk "$VM" --disk="$DISK" --zone=$ZONE
gcloud compute instances set-scheduling "$VM" --zone=$ZONE \
  --maintenance-policy=TERMINATE
```

Apagado automático (instancia):

```sh
gcloud compute instances add-resource-policies "$VM" --zone=$ZONE \
  --resource-policies=<política>
# o vía Cloud Scheduler + Cloud Functions; o cron dentro de la VM
```

Clave SSH:

```sh
ssh-keygen -t ed25519 -f ~/.ssh/$LOGIN-ssh-key -C "$LOGIN@ual"
gcloud compute project-info add-metadata \
  --metadata="ssh-keys=$LOGIN:$(cat ~/.ssh/$LOGIN-ssh-key.pub)"
gcloud compute os-login describe-profile 2>/dev/null
```

## 3. Discos, snapshots e imágenes

```sh
gcloud compute disks create "vol-$LOGIN" --size=20GB --type=pd-standard --zone=$ZONE
gcloud compute disks list --format="table(name,zone,sizeGb,type,users)"
gcloud compute disks resize "vol-$LOGIN" --size=40GB --zone=$ZONE
gcloud compute disks snapshot "vol-$LOGIN" --zone=$ZONE --snapshot-names="vol-$LOGIN-snap"
gcloud compute disks delete "vol-$LOGIN" --zone=$ZONE

gcloud compute snapshots list
gcloud compute snapshots create "$VM-snap" --source-disk="$VM" --source-disk-zone=$ZONE
gcloud compute snapshots describe "$VM-snap"
gcloud compute snapshots delete "$VM-snap"

gcloud compute images create "img-$VM" --source-snapshot="$VM-snap"
gcloud compute images create "img2-$VM" --source-disk="$VM" --source-disk-zone=$ZONE
gcloud compute images list --no-standard-images
gcloud compute images delete "img-$VM"

# Snapshot programado
gcloud compute resource-policies create snapshot-schedule daily-$LOGIN \
  --region=$REGION --max-retention-days=7 --on-source-disk-delete=keep-auto-snapshots \
  --daily-schedule --start-time=03:00
gcloud compute disks add-resource-policies "vol-$LOGIN" --zone=$ZONE \
  --resource-policies=daily-$LOGIN
```

Diferencias (pregunta clásica):

| | Snapshot | Imagen |
|---|---|---|
| Alcance | zonal/regional | global |
| Restaurar | crea disco | crea instancia |
| Tamaño | incremental | artefacto completo |
| Coste | ~0,026 $/GB/mes | almacenamiento de la imagen |
| Uso | backup puntual | plantilla / MIG |

## 4. Redes

```sh
gcloud compute networks list
gcloud compute networks create net-$LOGIN --subnet-mode=custom
gcloud compute networks create net-auto-$LOGIN --subnet-mode=auto
gcloud compute networks subnets create subnet-$LOGIN \
  --network=net-$LOGIN --range=10.0.0.0/24 --region=$REGION
gcloud compute networks subnets list --filter="network:net-$LOGIN"

gcloud compute routes list
gcloud compute routes create to-net2-$LOGIN --network=net-$LOGIN \
  --destination-range=192.168.2.0/24 --priority=100 \
  --next-hop-instance=mikrotik-$LOGIN --next-hop-instance-zone=$ZONE

gcloud compute firewall-rules list \
  --format="table(name,network,direction,sourceRanges.list(),allowed[].map().firewall_rule().list(),targetTags.list())"
gcloud compute firewall-rules create allow-web-$LOGIN --network=net-$LOGIN \
  --allow=tcp:80,tcp:443 --source-ranges=0.0.0.0/0 --target-tags=web
gcloud compute firewall-rules update default-allow-ssh --source-ranges=1.2.3.4/32
gcloud compute firewall-rules delete allow-web-$LOGIN

gcloud compute addresses create ip-$LOGIN --region=$REGION
gcloud compute addresses create ip-lb-$LOGIN --global
gcloud compute addresses list --format="table(name,address,region,status,addressType)"

gcloud compute routers create r-$LOGIN --network=net-$LOGIN --region=$REGION
gcloud compute routers nats create nat-$LOGIN --router=r-$LOGIN --region=$REGION \
  --auto-allocate-nat-external-ips --nat-all-subnet-ip-ranges
```

Conceptos:

- Red **auto**: una subred por región, rutas automáticas.
- Red **custom**: control total; hay que crear subredes y rutas.
- Firewall: `direction=INGRESS`, `priority`, `targetTags` (etiquetas de instancia).
- IP forwarding en la MV router: `--can-ip-forward` (equivale a desactivar anti-spoofing).

## 5. Linux: usuarios, permisos y paquetes

```sh
sudo adduser estudiante-A
sudo groupadd estudiantes && sudo groupadd profesores
sudo usermod -aG estudiantes estudiante-A
sudo usermod -aG sudo profesor-A
sudo deluser --remove-home usuario
id usuario ; groups usuario

sudo chown root:profesores /opt/privado
sudo chmod 770 /opt/privado
sudo chmod 755 /opt/publico
sudo chmod g+s /opt/publico          # setgid: nuevos ficheros heredan grupo
umask 027

sudo passwd -S usuario
sudo chage -l usuario

# Paquetes
sudo apt update && sudo apt upgrade -y
dpkg -S $(which nslookup)            # ¿a qué paquete pertenece?
sudo apt install --reinstall dnsutils
apt-cache policy dnsutils

# Servicios
sudo systemctl enable --now apache2
systemctl is-enabled apache2 ; systemctl is-active apache2
sudo systemctl restart apache2
journalctl -u apache2 -n 50 --no-pager
```

## 6. Linux: almacenamiento, RAID y LVM

```sh
lsblk -f
sudo blkid
df -h ; df -i
sudo findmnt --verify

# Montaje persistente
sudo mkdir -p /mnt/disks/mnt_dir
sudo mkfs.ext4 -F /dev/sdb
UUID=$(sudo blkid -s UUID -o value /dev/sdb)
echo "UUID=$UUID /mnt/disks/mnt_dir ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo mount -a
sudo findmnt /mnt/disks/mnt_dir

# Resize
sudo growpart /dev/sdb 1
sudo resize2fs /dev/sdb1
# o si es el disco entero:
sudo resize2fs /dev/sdb

# RAID
sudo mdadm --create /dev/md0 --level=5 --raid-devices=3 /dev/sdb /dev/sdc /dev/sdd
sudo mkfs.ext4 /dev/md0
sudo mdadm --detail /dev/md0
cat /proc/mdstat
sudo mdadm --detail --scan | sudo tee -a /etc/mdadm/mdadm.conf
sudo update-initramfs -u
sudo mdadm /dev/md0 --fail /dev/sdc --remove /dev/sdc
sudo mdadm /dev/md0 --add /dev/sdc
sudo mdadm --assemble --scan

# LVM
sudo pvcreate /dev/sdc
sudo vgcreate vg0 /dev/sdc
sudo lvcreate -L 5G -n lv0 vg0
sudo mkfs.ext4 /dev/vg0/lv0
sudo lvextend -L +5G -r /dev/vg0/lv0
sudo pvs ; sudo vgs ; sudo lvs

# Cuotas
sudo apt install -y quota
# /etc/fstab: añadir usrquota,grpquota a la partición
sudo quotacheck -cugm /
sudo quotaon -v /
sudo setquota -g estudiantes 500000 500000 0 0 /
sudo repquota -g /
```

## 7. Linux: servicios, red y diagnóstico

```sh
ip -br a ; ip r
ss -tlnp
sudo ss -tulpn | grep -E ':22|:80|:443'
curl -I http://localhost ; curl -vk https://localhost
nc -zv 10.0.0.2 80
ping -c 3 8.8.8.8 ; ping -c 3 google.com
traceroute -I google.com
mtr -rw -c 5 8.8.8.8
sudo tcpdump -ni any port 80 -c 20
sudo journalctl -xe
sudo tail -f /var/log/syslog
resolvectl status 2>/dev/null || cat /etc/resolv.conf
```

Rutas persistentes (Ubuntu con netplan):

```yaml
# /etc/netplan/99-extra.yaml
network:
  version: 2
  ethernets:
    ens4:
      routes:
        - to: 192.168.2.0/24
          via: 10.0.0.2
```

```sh
sudo netplan apply
```

Alternativa robusta en GCP: crear la ruta en la VPC (no depende de la MV).

Apache/Nginx:

```sh
sudo apt install -y apache2 php libapache2-mod-php mariadb-server
sudo a2enmod ssl rewrite headers proxy proxy_http
sudo a2ensite midominio.conf && sudo systemctl reload apache2
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/self.key -out /etc/ssl/certs/self.crt \
  -subj "/CN=ejemplo.com"
```

## 8. Mikrotik RouterOS

```routeros
# Interfaces e IPs
/interface print
/ip address add address=192.168.2.1/24 interface=ether2
/ip address print

# Rutas
/ip route print
/ip route add dst-address=0.0.0.0/0 gateway=10.0.0.1

# DNS
/ip dns set servers=8.8.8.8,1.1.1.1 allow-remote-requests=yes

# NAT
/ip firewall nat add chain=srcnat out-interface=ether1 action=masquerade
/ip firewall nat add chain=dstnat in-interface=ether1 protocol=tcp dst-port=80 \
    action=dst-nat to-addresses=192.168.2.10 to-ports=80

# Firewall
/ip firewall filter add chain=forward action=drop connection-state=invalid
/ip firewall filter add chain=forward action=accept connection-state=established,related
/ip firewall filter add chain=forward action=drop src-address=192.168.2.0/24 dst-address=192.168.3.0/24
/ip firewall filter print
/ip firewall connection print

# DHCP
/ip pool add name=dhcp_pool ranges=192.168.2.100-192.168.2.200
/ip dhcp-server add interface=ether2 address-pool=dhcp_pool disabled=no
/ip dhcp-server network add address=192.168.2.0/24 gateway=192.168.2.1 dns-server=8.8.8.8

# Servicios y acceso
/ip service print
/ip service set www port=443
/ip service disable telnet,ftp,www
/ip service enable www-ssl

# QoS
/queue simple add name=limite-youtube target=192.168.3.0/24 max-limit=500k/500k

# Diagnóstico
/tool torch interface=ether1
/tool ping address=8.8.8.8 count=4
/log print
/export file=backup
/system backup save name=backup
```

## 9. Docker, Compose y Swarm

```sh
sudo apt update && sudo apt install -y docker.io docker-compose-plugin
sudo usermod -aG docker $USER
sudo systemctl enable --now docker

docker images ; docker ps -a ; docker logs -f app
docker run -d --name app -p 80:80 --restart always nginx
docker exec -it app sh
docker inspect app | jq '.[0].NetworkSettings'
docker plugin install vieux/sshfs DEBUG=1
docker plugin ls

docker swarm init --advertise-addr 10.0.0.2
docker swarm join-token worker
docker swarm join --token <TOKEN> 10.0.0.2:2377
docker node ls
docker node promote nodo2
docker service create --name app --replicas 5 --publish 80:80 nginx
docker service ls ; docker service ps app
docker service scale app=10
docker stack deploy -c docker-compose.yml servweb
docker stack services servweb
docker stack rm servweb
```

Compose mínimo:

```yaml
services:
  central:
    build: central
    environment:
      VIRTUAL_HOST: central.ejemplo.com
    restart: always
  nginx-proxy:
    image: jwilder/nginx-proxy
    ports: ["80:80"]
    volumes:
      - /var/run/docker.sock:/tmp/docker.sock:ro
    privileged: true
    restart: always
```

## 10. Kubernetes y GKE

```sh
gcloud container clusters create "$LOGIN-cluster" --zone=$ZONE \
  --num-nodes=3 --machine-type=e2-small --disk-size=20 \
  --enable-autoscaling --min-nodes=0 --max-nodes=5
gcloud container clusters get-credentials "$LOGIN-cluster" --zone=$ZONE
gcloud container clusters list
gcloud container clusters delete "$LOGIN-cluster" --zone=$ZONE

kubectl get nodes -o wide
kubectl get pods,deploy,svc,pvc,pv -A
kubectl describe pod <pod>
kubectl logs <pod> --previous
kubectl exec -it <pod> -- sh
kubectl apply -f manifiesto.yaml
kubectl delete -f manifiesto.yaml
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer
kubectl scale deployment nginx --replicas=10
kubectl rollout restart deployment/nginx
kubectl rollout status deployment/nginx
kubectl get svc nginx -w
kubectl top nodes
```

Depuración típica:

| Síntoma | Comando | Causa |
|---|---|---|
| `ImagePullBackOff` | `kubectl describe pod` | Imagen/credenciales |
| `CrashLoopBackOff` | `kubectl logs --previous` | Config/app |
| `Pending` | `kubectl describe pod` | Recursos o PVC |
| Sin IP externa | `kubectl get svc` | Tipo ClusterIP o cuota |
| PVC `Pending` | `kubectl get pvc,pv` | StorageClass / disco |

## 11. Serverless y registros

```sh
gcloud artifacts repositories create helloapp-$LOGIN \
  --repository-format=docker --location=europe-west1
gcloud artifacts repositories list
gcloud auth configure-docker europe-west1-docker.pkg.dev

docker tag hello-app europe-west1-docker.pkg.dev/$PROJECT/helloapp-$LOGIN/ejemplo:$LOGIN
docker push europe-west1-docker.pkg.dev/$PROJECT/helloapp-$LOGIN/ejemplo:$LOGIN

gcloud run deploy nginx-$LOGIN \
  --image=europe-west1-docker.pkg.dev/$PROJECT/helloapp-$LOGIN/nginx:$LOGIN \
  --region=europe-west1 --allow-unauthenticated --port=8080
gcloud run services list
gcloud run services describe nginx-$LOGIN --region=europe-west1
gcloud run services delete nginx-$LOGIN --region=europe-west1
```

Cloud Run + BD: variables de entorno `--set-env-vars=KEY=VAL,...`; para secretos, `--set-secrets`.

## 12. Coste

```sh
# Inventario rápido
for t in instances disks images snapshots addresses forwarding-rules \
         target-http-proxies url-maps backend-services health-checks \
         instance-groups-managed networks firewall-rules; do
  echo "## $t"; gcloud compute "$t" list --format="value(name)"
done

# Facturación del proyecto
gcloud billing projects describe "$PROJECT"
gcloud billing accounts list
```

Precios orientativos (verificar en la calculadora):

| Recurso | Precio aprox. |
|---|---|
| `e2-micro` | Free Tier (744 h/mes, 1 instancia, us-central1/east1/west1) |
| `e2-small` | ~0,017 €/h (~12 €/mes) |
| `e2-medium` | ~0,033 €/h (~24 €/mes) |
| `pd-standard` | ~0,04 $/GB/mes |
| `pd-balanced` | ~0,10 $/GB/mes |
| Snapshot | ~0,026 $/GB/mes |
| IP estática sin usar | ~0,01 $/h |
| GKE zonal | 1 clúster gratis por cuenta de facturación; luego ~0,10 $/h |
| Cloud Run | 0 en reposo (2 M peticiones/mes gratis) |
| Cloud NAT | ~0,044 $/h + tráfico |
