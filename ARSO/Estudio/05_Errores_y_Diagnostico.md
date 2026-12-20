---
title: Errores y diagnóstico — cuaderno de fallos
tags:
  - arso
  - gcp
  - diagnostico
  - errores
updated: 2026-12-04
---

# Errores y diagnóstico

> Regla: apunta **síntoma exacto → causa → comando de diagnóstico → arreglo**. No apuntes "no funcionaba".

## 1. Orden de diagnóstico (siempre el mismo)

```text
1. ¿Existe el recurso?        gcloud ... list / describe
2. ¿Está encendido/activo?    status RUNNING / systemctl is-active
3. ¿Escucha el servicio?      ss -tlnp
4. ¿Llega el paquete?         ping / nc -zv / curl -v
5. ¿Lo permite el firewall?   gcloud compute firewall-rules list / iptables
6. ¿Resuelve el nombre?       getent hosts / dig
7. ¿Persiste tras reboot?     systemctl is-enabled / fstab / mdadm.conf
```

Timeout = red. `Permission denied` = autenticación. No mezclarlos.

## 2. Proyecto, facturación e IAM

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| `Project ... not found` | Proyecto inactivo o mal ID | `gcloud projects list` | `gcloud config set project` |
| `billingEnabled: False` | No enlazado | `gcloud billing projects describe` | `gcloud billing projects link` |
| `Caller does not have permission` al enlazar billing | Falta rol en la cuenta de facturación | `gcloud billing accounts list` | Usar la cuenta dueña o pedir `roles/billing.user` |
| El profesor no puede ver el proyecto | Principal mal escrito o rol erróneo | `gcloud projects get-iam-policy` | `--member=user:... --role=roles/owner` |
| `SOLO_MUST_INVITE_OWNERS` al dar Owner | Proyecto bajo cuenta personal: Google exige invitar al Owner desde la consola | `gcloud projects get-iam-policy` | Consola → IAM → Otorgar acceso → Owner (flujo invitar); en cuenta Workspace el binding directo sí funciona |
| `SERVICE_DISABLED` | API apagada | `gcloud services list --enabled` | `gcloud services enable ...` |
| `Quota exceeded` | Cuota de la región | `gcloud compute regions describe` | Cambiar región o pedir ampliación |

## 3. SSH y acceso

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| `Connection timed out` | Firewall, ruta o IP | `gcloud compute firewall-rules list` | Abrir 22 desde tu `/32` |
| `Permission denied (publickey)` | Clave no autorizada u OS Login | `gcloud compute project-info describe` | Metadatos `usuario:clave`, OS Login off |
| La clave funciona en una MV y en otra no | Firewall por red/tag | Comparar reglas y tags | Misma red o regla nueva |
| `Host key verification failed` | IP reutilizada | `ssh-keygen -R IP` | Limpiar known_hosts |
| `ssh` pide contraseña | Solo clave pública | `grep PasswordAuthentication /etc/ssh/sshd_config` | `PasswordAuthentication yes` + restart |
| La IP cambia al reiniciar | Era efímera | `gcloud compute addresses list` | Reservar estática |
| `Error opening terminal: xterm-kitty` (nano, `crontab -e`) | El terminfo de kitty no existe en la VM | `echo $TERM` | `sudo apt install -y ncurses-term`, o `TERM=xterm-256color`, o `kitty +kitten ssh` |
| La web de shellinabox pide login y no sé cuál | shellinabox valida por PAM: usuario del sistema + contraseña (no claves SSH) | `sudo passwd -S usuario` | Entrar con un usuario que tenga contraseña (`gerente`) o `sudo passwd ga110` |

## 4. Discos, RAID y fstab

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| No arranca tras tocar `fstab` | Entrada errónea sin `nofail` | Consola serie | Corregir desde consola o `nofail` |
| El disco no aparece | No adjunto | `lsblk`, `gcloud compute disks describe` | `instances attach-disk` |
| Monta en otro device | Nombre inestable | `blkid` | Usar UUID en `fstab` |
| RAID no se ensambla tras reboot | Falta `mdadm.conf`/initramfs | `cat /proc/mdstat` | `mdadm --detail --scan` + `update-initramfs -u` |
| RAID degradado | Disco fallado | `mdadm --detail /dev/md0` | `--add` y rebuild |
| `df` no ve el resize | FS no redimensionado | `lsblk` vs `df -h` | `resize2fs` o `growpart` |
| `mount -a` falla | UUID mal copiado | `findmnt --verify` | Corregir UUID |
| Backup no se ejecuta | cron sin entorno | `grep CRON /var/log/syslog` | Rutas absolutas y log |
| La imagen no tiene los últimos cambios | Se creó antes de terminar la configuración | `images describe` vs `stat` del archivo en la VM | Rehacer: stop → `images delete` → `images create` → start |
| El apagado automático desaparece | El cron vive en la VM; si la borras o recreas, se pierde | `sudo crontab -l` | Reinstalar el cron, o usar *instance schedule* (nivel plataforma) |
| Cron dispara a hora equivocada | La VM arranca en UTC | `timedatectl` | `sudo timedatectl set-timezone Europe/Madrid` |

## 5. Redes

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| Sin Internet en MV privada | Sin NAT ni router | `ip r`, `ping 8.8.8.8` | Cloud NAT o Mikrotik |
| Ping entre redes falla | Sin ruta o firewall | `gcloud compute routes list` | Ruta + regla ICMP |
| Nombre no resuelve | DNS | `cat /etc/resolv.conf` | `allow-remote-requests`, DNS interno |
| Web no accesible desde fuera | Firewall o servicio | `curl` local + regla | Abrir puerto/tag |
| Puerto 80 responde 403 | Falta `index.html` | `curl -v`, logs | Crear índice |
| `/etc/hosts` se resetea | cloud-init | `grep hosts /etc/cloud` | Editar plantilla de cloud-init |
| MTU y web no carga | Fragmentación | `ping -M do -s 1472` | Bajar MTU (1450/1460) |

## 6. Mikrotik

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| No hay salida a Internet | Falta masquerade | `/ip firewall nat print` | `action=masquerade` |
| No se accede a la web desde fuera | Falta dst-nat | `/ip firewall nat print` | Regla `dstnat` al puerto 80 |
| No responde entre interfaces | Anti-spoofing | `/ip firewall filter print` | IP forwarding en GCP |
| WebFig no abre | Sin contraseña admin | — | Asignar password por SSH |
| WebFig no abre desde fuera | Servicio www deshabilitado | `/ip service print` | `set www disabled=no` |
| Cambios perdidos | No se guardó | `/export` | Guardar backup/export |
| Cola no limita | Target mal definido | `/queue simple print` | `target=` red correcta |

## 7. Docker y Swarm

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| `permission denied` en docker | Usuario sin grupo | `id` | `usermod -aG docker` + relogin |
| Contenedor reinicia | App/config | `docker logs` | Corregir config |
| Servicio no arranca | Puerto ocupado/imagen | `docker service ps` | Cambiar puerto/imagen |
| SSHFS roto tras reinicio | Montaje colgado | `docker volume ls`, `mount` | Reiniciar Docker en nodos |
| Stack no despliega | Ruta/volume | `docker stack services` | Revisar compose |
| Réplicas no se reparten | Constraints | `docker node ls` | Quitar constraints |

## 8. Kubernetes

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| `ImagePullBackOff` | Imagen/credenciales | `kubectl describe pod` | Imagen correcta / registry |
| `CrashLoopBackOff` | App | `kubectl logs --previous` | Corregir config |
| `Pending` | Recursos/PVC | `kubectl describe pod` | Más nodos o PVC |
| Sin IP externa | Tipo ClusterIP | `kubectl get svc` | `type=LoadBalancer` |
| PVC `Pending` | StorageClass | `kubectl get pvc,pv` | Revisar clase/volumen |
| Pod no persiste datos | Sin PVC | `kubectl exec ... df -h` | Montar PVC |
| `kubectl` apunta a otro clúster | Contexto | `kubectl config current-context` | `get-credentials` |

## 9. Coste

| Síntoma | Causa | Diagnóstico | Arreglo |
|---|---|---|---|
| Gasto sube sin usar nada | Discos/IPs/snapshots huérfanos | `inventario.sh` | Borrar |
| GKE caro | Nodos 24/7 | `gcloud container clusters list` | Borrar clúster o escalar a 0 |
| IP factura | Estática sin usar | `addresses list` | Borrar |
| Snapshots diarios | La consola crea `default-schedule-1` (diario 00:00, retención 14 días) al crear la VM | `gcloud compute resource-policies list` | `disks remove-resource-policies` y después `resource-policies delete` |

## 10. Plantilla para nuevas entradas

```markdown
### <síntoma literal>

- **Fecha**:
- **Contexto** (práctica/bloque):
- **Causa real**:
- **Diagnóstico** (comando que lo confirmó):
- **Arreglo**:
- **Cómo evitarlo**:
```
