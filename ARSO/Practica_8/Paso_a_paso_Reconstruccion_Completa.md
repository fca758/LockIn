---
title: Reconstrucción completa de la Práctica 8 (apartados 1-18) + modo espera + script
tags:
  - arso
  - gcp
  - practica
  - gke
  - coste
tipo: procedimiento
created: 2026-11-24
updated: 2026-11-24
---

# Ejecución completa de la Práctica 8 — 24 noviembre 2026

Documento de ejecución real. Parte del estado verificado (apartados 1-7 vivos) y reconstruye
todo lo borrado (apartados 8-18). Incluye ahorro durante el día y reactivación para el script.

---

## 0. Verificación del bloque 1-7 (YA EJECUTADA — resultado OK)

| Comprobación | Resultado |
|---|---|
| `gcloud auth print-access-token` | OK |
| `gcloud projects get-iam-policy ... --filter=bindings.members:jsanjuan@ual.es` | `roles/owner` ✅ |
| `gcloud run services list --platform=managed` | `hello-ga110`, `nginx-ga110` ✅ |
| `curl` a ambas URLs de Cloud Run | HTTP 200 ✅ |
| `gcloud artifacts docker images list ...` | `ejemplo-ga110:ga110` y `nginx-ga110:ga110` ✅ |
| `gcloud compute instances list` | `mosquitto-ga110` en `TERMINATED` ✅ |
| `gcloud compute firewall-rules list --filter='name~ga110'` | `allow-mqtt-ga110` (1883) y `allow-nodeport-ga110` (30001) ✅ |

🎙️ *"Verifico que el bloque serverless sigue funcionando: repositorios, imágenes, Cloud Run y Mosquitto apagado. El profesor tiene permisos de propietario."*

---

## 1. Apartados 8-13 — clúster GKE

### 1.1 Crear clúster (apartados 8-9)

```bash
gcloud container clusters create ga110-cluster \
  --zone=us-central1-a --num-nodes=3 --machine-type=e2-medium \
  --disk-size=20 --disk-type=pd-standard --no-enable-autoscaling --quiet
```

**Gotcha:** `--disk-size=10` falla (`Disk_size_gb must be greater than 15`). Mínimo real: 16 GB. Usamos 20 GB.

Mientras arranca: Compute Engine → Instancias aparecen tres `gke-ga110-cluster-default-pool-...`.

🎙️ *"Standard, no Autopilot, porque el apartado 13 pide editar default-pool. Zonal en us-central1-a, tres nodos e2-medium, disco estándar de 20 GB y autoscaler apagado."*

### 1.2 Credenciales, versión y nodos (apartado 10)

```bash
gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a
kubectl version
kubectl get nodes -o wide
```

🎙️ *"La versión del servidor es esta y los tres nodos están Ready. Son solo workers; el control plane lo gestiona Google."*

### 1.3 hello-server sin Service (apartado 10)

```bash
kubectl create deployment hello-server \
  --image=us-docker.pkg.dev/google-samples/containers/gke/hello-app:1.0
kubectl get pods -l app=hello-server -w
```

Alternativa literal del PDF (nota 18): `--image=gcr.io/google-samples/hello-app:1.0`.

### 1.4 Nginx con LoadBalancer (apartado 11)

```bash
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer --name=nginx
kubectl get svc nginx -w
```

Abrir `http://EXTERNAL-IP` (con `http://`, nunca `https://`).

### 🎙️ Preguntas tras apartado 11

```bash
kubectl get services
kubectl get pods
kubectl delete pod <ID_POD_HELLO>
kubectl get pods -l app=hello-server -w
```

Responder: hello-app no tiene Service (solo IP interna del clúster); al borrar el pod el ReplicaSet crea otro al instante.

### 1.5 Escalar a 10 y monitorizar (apartado 12)

```bash
kubectl scale deployment nginx --replicas=10
kubectl get pods -l app=nginx -o wide
```

Consola: GKE → Cargas de trabajo → nginx (CPU/memoria).

### 1.6 Autoescalado 0-5 (apartado 13)

```bash
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5
gcloud container node-pools describe default-pool --cluster=ga110-cluster \
  --zone=us-central1-a --format='value(autoscaling)'
```

**Matiz:** el campo admite mínimo 0, pero GKE mantiene al menos 1 nodo para pods del sistema con carga; por defecto el autoscaler NO baja a 0 en Standard.

### 🎙️ Preguntas tras apartado 13

```bash
kubectl get services
kubectl get pods
kubectl delete pod nginx-<ID>
kubectl get pods -l app=nginx -w
kubectl delete service nginx
```

Responder: se autorrecrea; escalar pods no sube coste si caben; escalar nodos sí; Cloud Run 0 € sin peticiones vs GKE nodos + management fee + LB.

---

## 2. Apartados 14-18 — microservicios

### 2.1 Preparación (apdo. 14)

```bash
cd /home/laflame/kubernetes-example-voting-app
kubectl get nodes
```

### 2.2 Voting App (apdo. 15)

```bash
kubectl create namespace vote
for f in postgres-pod redis-pod worker-app-pod voting-app-pod result-app-pod \
         postgres-service redis-service voting-app-service result-app-service; do
  kubectl apply -n vote -f ${f}.yml
done
kubectl get pods,svc -n vote
```

### 2.3 Fix de Postgres y escalado a 25 (apdo. 16)

`postgres-pod.yml` corregido: imagen `postgres:15`, `env` alineado a 4 espacios con
`POSTGRES_PASSWORD`, `POSTGRES_USER` y `POSTGRES_DB` = `postgres`.

```bash
kubectl delete pod postgres-pod -n vote 2>/dev/null || true
kubectl apply -n vote -f postgres-pod.yml
kubectl get pods -n vote -w
kubectl get svc -n vote -w     # EXTERNAL-IP de voting-service y result-service
```

```bash
kubectl delete pod voting-app-pod -n vote 2>/dev/null || true
kubectl apply -f voting-deployment.yml
kubectl scale deployment voting-app -n vote --replicas=25
kubectl get deployment voting-app -n vote     # READY 25/25
```

Responder: se escala el frontend de votación; escalar Redis/Postgres/worker no añade capacidad de entrada.

### 2.4 Sock Shop (apdo. 17)

```bash
kubectl apply -f https://raw.githubusercontent.com/microservices-demo/microservices-demo/master/deploy/kubernetes/complete-demo.yaml
kubectl get pods -n sock-shop -w
kubectl get svc -n sock-shop
```

Firewall `allow-nodeport-ga110` ya existe (TCP 30001, `0.0.0.0/0`). Abrir `http://IP_NODO:30001`.

🎙️ *"HTTP vía DNS interno de Kubernetes y RabbitMQ asíncrono entre orders y shipping; persistencia en MongoDB/MySQL."*

### 2.5 Online Boutique (apdo. 18)

```bash
kubectl create namespace online-boutique
kubectl apply -n online-boutique -f https://raw.githubusercontent.com/GoogleCloudPlatform/microservices-demo/main/release/kubernetes-manifests.yaml
kubectl get pods -n online-boutique -w
kubectl get svc -n online-boutique
```

`frontend-external` ya es LoadBalancer.

### 🎙️ Preguntas tras apartado 18

- Comunicación/config de Sock Shop (ver 2.4).
- Nodos: ninguno es solo manager (control plane de Google); los 3 del `default-pool` son solo workers; no hay manager+worker simultáneo.
- Config de Boutique: namespace + manifiesto oficial; microservicios se hablan por gRPC.
- Si se apaga el nodo manager: no es accesible; si el control plane cae, `kubectl` deja de responder aunque los pods sigan sirviendo.

---

## 3. Modo espera (después de la evaluación, antes del script)

```bash
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --no-enable-autoscaling
gcloud container clusters resize ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --num-nodes=0 --quiet
kubectl patch svc voting-service -n vote -p '{"spec":{"type":"ClusterIP"}}'
kubectl patch svc result-service -n vote -p '{"spec":{"type":"ClusterIP"}}'
gcloud compute instances stop mosquitto-ga110 --zone=us-central1-a --quiet
```

**Gotcha:** al drenar nodos, los Pods sueltos (postgres, redis, worker, result) NO se reinician al volver.

### Reactivación (30-40 min antes del script)

```bash
gcloud container clusters resize ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --num-nodes=3 --quiet
gcloud container clusters update ga110-cluster --zone=us-central1-a \
  --node-pool=default-pool --enable-autoscaling --min-nodes=0 --max-nodes=5
cd /home/laflame/kubernetes-example-voting-app
for f in postgres-pod redis-pod worker-app-pod result-app-pod; do kubectl apply -n vote -f ${f}.yml; done
kubectl patch svc voting-service -n vote -p '{"spec":{"type":"LoadBalancer"}}'
kubectl patch svc result-service -n vote -p '{"spec":{"type":"LoadBalancer"}}'
kubectl get nodes
kubectl get pods -A | grep -v Running
kubectl get svc -A
```

---

## 4. Script del profesor (medianoche)

Tres apps juntas, votación a 5 réplicas y 4 IPs externas:

```bash
kubectl scale deployment voting-app -n vote --replicas=5
kubectl patch svc front-end -n sock-shop -p '{"spec":{"type":"LoadBalancer"}}'
# Boutique ya trae frontend-external como LoadBalancer
kubectl get svc -A
kubectl get nodes
```

Coste de la noche ≈ 0,20 $/h (3 nodos + 4 balanceadores).

### Borrado final (tras el script)

```bash
gcloud container clusters delete ga110-cluster --zone=us-central1-a --quiet
gcloud compute instances delete mosquitto-ga110 --zone=us-central1-a --quiet
gcloud compute firewall-rules delete allow-mqtt-ga110 allow-nodeport-ga110 --quiet
gcloud run services delete hello-ga110 nginx-ga110 --platform=managed --region=europe-west1 --quiet
gcloud artifacts repositories delete helloapp-ga110 nginx-ga110 --location=europe-west1 --quiet
```

Verificar con `gcloud container clusters list`, `gcloud compute instances list`,
`gcloud compute forwarding-rules list`, `gcloud compute disks list`, `gcloud run services list`.

---

## Reglas de oro

- No mezclar autoscaler y `resize` manual (Google lo advierte: inestable).
- No apagar VMs de nodos a mano: GKE las recrea.
- No dejar LoadBalancers activos en modo espera: 0,025 $/h cada uno.
- No tocar red `default`, reglas `default-*` ni el rol de `jsanjuan@ual.es`.
