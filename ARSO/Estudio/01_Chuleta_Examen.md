---
title: Chuleta de examen — ARSO
tags:
  - arso
  - gcp
  - chuleta
  - examen
updated: 2026-12-04
---

# Chuleta de examen

> Solo lo que hay que **saber de memoria**. La referencia completa está en `02_Referencia_Comandos.md`.

## 0. Variables y comprobación (10 s)

```sh
export LOGIN=ga110
export PROJECT="arso-examen-$LOGIN"
export PROFESOR="jsanjuan@ual.es"
export REGION=us-central1 ZONE=us-central1-a

gcloud auth list && gcloud config list      # ¿cuenta y proyecto correctos?
```

## 1. Ritual proyecto nuevo

```sh
gcloud projects create "$PROJECT" --name="ARSO $LOGIN"
gcloud billing accounts list                 # copiar ID
gcloud billing projects link "$PROJECT" --billing-account=XXXXXX-XXXXXX-XXXXXX
gcloud config set project "$PROJECT"
gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="user:$PROFESOR" --role=roles/owner
gcloud services enable compute.googleapis.com artifactregistry.googleapis.com \
  run.googleapis.com container.googleapis.com storage.googleapis.com
```

Verificar: `billingEnabled=True`, profesor `roles/owner`, APIs habilitadas.

## 2. Cómputo

```sh
gcloud compute instances create "$VM" --zone=$ZONE --machine-type=e2-micro \
  --image-family=debian-12 --image-project=debian-cloud \
  --boot-disk-size=10GB --boot-disk-type=pd-standard \
  --tags=allow-ssh --metadata=ssh-keys="$LOGIN:$(cat ~/.ssh/$LOGIN-ssh-key.pub)"

gcloud compute ssh "$VM" --zone=$ZONE         # o:
ssh -i ~/.ssh/$LOGIN-ssh-key -o IdentitiesOnly=yes $LOGIN@IP

gcloud compute instances stop|start|reset "$VM" --zone=$ZONE
gcloud compute instances list --format="table(name,zone,status,networkInterfaces[0].accessConfigs[0].natIP)"
```

Imagen y snapshot:

```sh
gcloud compute snapshots create "$VM-snap" --source-disk="$VM" --source-disk-zone=$ZONE
gcloud compute images create "img-$VM" --source-snapshot="$VM-snap"
gcloud compute images create "img2-$VM" --source-disk="$VM" --source-disk-zone=$ZONE
```

## 3. Almacenamiento (lo que más cae)

```sh
# Crear y adjuntar
gcloud compute disks create "vol-$LOGIN" --size=20GB --type=pd-standard --zone=$ZONE
gcloud compute instances attach-disk "$VM" --disk="vol-$LOGIN" --zone=$ZONE

# En la VM: particionar y formatear
lsblk
sudo mkfs.ext4 /dev/sdb
sudo mkdir -p /mnt/disks/mnt_dir
sudo blkid /dev/sdb                          # copiar UUID
sudo mount UUID=xxxx /mnt/disks/mnt_dir
sudo chown -R $USER:$USER /mnt/disks/mnt_dir

# fstab (persistente) — comprobar SIEMPRE con mount -a
echo 'UUID=xxxx /mnt/disks/mnt_dir ext4 defaults,nofail 0 2' | sudo tee -a /etc/fstab
sudo mount -a && findmnt /mnt/disks/mnt_dir

# Redimensionar (GCP) y crecer el FS
gcloud compute disks resize "vol-$LOGIN" --size=40GB --zone=$ZONE
sudo growpart /dev/sdb 1 || true
sudo resize2fs /dev/sdb
df -h && sudo lsblk                          # sin reiniciar: df puede no verlo
```

RAID 5 (3×10 GB → 20 GB útiles, tolera 1 fallo):

```sh
sudo mdadm --create /dev/md0 --level=5 --raid-devices=3 /dev/sdb /dev/sdc /dev/sdd
sudo mkfs.ext4 /dev/md0
sudo mkdir -p /mnt/raid
sudo mount /dev/md0 /mnt/raid
sudo mdadm --detail --scan | sudo tee -a /etc/mdadm/mdadm.conf
sudo update-initramfs -u
# fstab con UUID de /dev/md0
sudo mdadm --detail /dev/md0
# Simular fallo y rebuild
sudo mdadm /dev/md0 --fail /dev/sdc --remove /dev/sdc
sudo mdadm /dev/md0 --add /dev/sdc
```

LVM (resumen): `pvcreate /dev/sdc` → `vgcreate vg0 /dev/sdc` → `lvcreate -L 5G -n lv0 vg0` → `mkfs.ext4 /dev/vg0/lv0` → `lvextend -L +5G -r /dev/vg0/lv0`.

## 4. Backup y cron

```sh
# Script con rotación (se guarda en /home/ubuntu/copia_seguridad.sh)
sudo tar czf /mnt/vol/copia-$LOGIN-$(date +%d_%m_%Y).tar.gz /home
# cron: todos los días a la 01:00
crontab -e
0 1 * * * /home/ubuntu/copia_seguridad.sh >> /var/log/copia.log 2>&1
```

Rotación: `ls -1t /mnt/vol/copia-*.tar.gz | tail -n +6 | xargs -r rm -f` (conserva 5).

## 5. Redes GCP

```sh
gcloud compute networks create net-$LOGIN --subnet-mode=custom
gcloud compute networks subnets create subnet-$LOGIN \
  --network=net-$LOGIN --range=10.0.0.0/24 --region=$REGION
gcloud compute firewall-rules create allow-ssh-$LOGIN --network=net-$LOGIN \
  --allow=tcp:22,icmp --source-ranges=0.0.0.0/0 --target-tags=allow-ssh
gcloud compute routers create r-$LOGIN --network=net-$LOGIN --region=$REGION
gcloud compute routers nats create nat-$LOGIN --router=r-$LOGIN --region=$REGION \
  --auto-allocate-nat-external-ips --nat-all-subnet-ip-ranges
```

Ruta hacia una MV router (Mikrotik):

```sh
gcloud compute routes create to-net2-$LOGIN --network=net-$LOGIN \
  --destination-range=192.168.2.0/24 --priority=100 \
  --next-hop-instance=mikrotik-$LOGIN --next-hop-instance-zone=$ZONE
```

IP estática:

```sh
gcloud compute addresses create ip-$LOGIN --region=$REGION \
  --addresses=$(gcloud compute instances describe "$VM" --zone=$ZONE \
    --format="value(networkInterfaces[0].accessConfigs[0].natIP)")
```

## 6. Mikrotik (RouterOS)

```routeros
/ip address add address=192.168.2.1/24 interface=ether2
/ip route add dst-address=0.0.0.0/0 gateway=<IP_GATEWAY_GCP>
/ip firewall nat add chain=srcnat out-interface=ether1 action=masquerade
/ip firewall nat add chain=dstnat in-interface=ether1 protocol=tcp dst-port=80 \
    action=dst-nat to-addresses=192.168.2.10 to-ports=80
/ip firewall filter print
/ip firewall connection print
/ip dns set servers=8.8.8.8 allow-remote-requests=yes
/ip service set www port=443
/queue simple add name=limite target=192.168.3.0/24 max-limit=500k/500k
/tool torch interface=ether1
/export file=backup
```

GCP: la MV Mikrotik necesita **IP forwarding** (`--can-ip-forward`) y **no** puede tener IP pública en la interfaz privada.

## 7. Docker y Swarm

```sh
sudo apt update && sudo apt install -y docker.io docker-compose-plugin
sudo usermod -aG docker $USER && newgrp docker

docker run -d --name app -p 80:80 nginx
docker ps -a && docker logs app
docker plugin install vieux/sshfs DEBUG=1

# Swarm
docker swarm init --advertise-addr <IP_PRIVADA>
docker swarm join --token <TOKEN> <IP_MANAGER>:2377
docker node ls
docker service create --name app --replicas 5 -p 80:80 nginx
docker service scale app=10
docker stack deploy -c docker-compose.yml servweb
```

## 8. Kubernetes

```sh
gcloud container clusters create "$LOGIN-cluster" --zone=$ZONE \
  --num-nodes=3 --machine-type=e2-small --disk-size=20
gcloud container clusters get-credentials "$LOGIN-cluster" --zone=$ZONE

kubectl get nodes,pods,svc,deploy,pvc,pv
kubectl describe pod <pod> ; kubectl logs <pod>
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer
kubectl scale deployment nginx --replicas=10
kubectl apply -f pvol-claim.yaml
kubectl exec -it <pod> -- sh
```

PVC:

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: nginx-disk
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 30Gi
```

## 9. Serverless

```sh
gcloud artifacts repositories create helloapp-$LOGIN \
  --repository-format=docker --location=europe-west1
gcloud auth configure-docker europe-west1-docker.pkg.dev
docker tag nginx:latest europe-west1-docker.pkg.dev/$PROJECT/helloapp-$LOGIN/nginx:$LOGIN
docker push europe-west1-docker.pkg.dev/$PROJECT/helloapp-$LOGIN/nginx:$LOGIN
gcloud run deploy nginx-$LOGIN --image=... --region=europe-west1 \
  --allow-unauthenticated --port=8080
```

## 10. Diagnóstico en 60 segundos

| Síntoma | Primer comando | Causa probable |
|---|---|---|
| `Connection timed out` | `gcloud compute firewall-rules list` | Firewall / ruta / IP |
| `Permission denied (publickey)` | `gcloud compute project-info describe` | Clave u OS Login |
| No resuelve nombres | `cat /etc/resolv.conf` | DNS / cloud-init |
| Web no carga | `ss -tlnp` + `curl -v localhost` | Servicio o puerto |
| `df` no ve el nuevo tamaño | `sudo lsblk` | Hace falta `resize2fs`/reinicio |
| RAID no monta tras reboot | `cat /etc/mdadm/mdadm.conf` | Falta `update-initramfs` |
| Contenedor sin red | `docker network ls` | Red / puerto |
| Pod no arranca | `kubectl describe pod` | Imagen, recursos, PVC |
| Cambios perdidos tras reboot | `systemctl is-enabled` / `fstab` | No persistente |
| Coste sube sin usar nada | `gcloud compute disks list` | Discos/IPs huérfanos |

## 11. Producción: qué dejar vivo

| Práctica | Dejar | Apagar |
|---|---|---|
| Redes/Mikrotik | 3 VMs + 1 IP | snapshots, discos extra |
| Almacenamiento | 1 VM + RAID | VMs de prueba |
| Servicios | 1 VM + volumen | contenedores de prueba |
| K8s | 1 clúster zonal mínimo | nodos extra |
| Serverless | Cloud Run | VMs auxiliares |

## 12. Borrado

```sh
gcloud compute instances list
gcloud compute disks list
gcloud compute addresses list
gcloud compute snapshots list
gcloud compute images list
# y cuando ya esté corregido:
gcloud projects delete "$PROJECT"
```
