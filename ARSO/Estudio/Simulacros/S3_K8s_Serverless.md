---
title: Simulacro S3 — Kubernetes y serverless
tags: [arso, simulacro, examen, kubernetes, cloud-run]
tiempo: 2 h
coste: ~0,40 €
updated: 2026-12-04
---

# Simulacro S3 — Kubernetes y serverless

> Cronómetro en marcha. Proyecto **nuevo**. Sin mirar apuntes salvo `01_Chuleta_Examen.md`.

## Contexto

Una empresa quiere servir una web en un clúster y un blog en serverless. Los datos del blog deben persistir y el clúster debe escalar según la carga. Hay que demostrar el comportamiento ante fallos.

## Tareas (100 puntos)

| # | Tarea | Puntos |
|---|---|---|
| 1 | Proyecto nuevo, facturación, APIs de GKE y Run | 10 |
| 2 | Clúster zonal `$LOGIN-cluster` con 3 nodos | 15 |
| 3 | Deployment Nginx + Service LoadBalancer | 15 |
| 4 | Personalizar la página y verificar por IP externa | 10 |
| 5 | PVC de 30 GB montado en `/var/www/html` | 15 |
| 6 | Demostrar persistencia al borrar y recrear el pod | 10 |
| 7 | Escalar a 10 pods y repartir entre nodos | 10 |
| 8 | Blog Ghost en Cloud Run con URL pública | 10 |
| 9 | Persistencia del blog (BD) tras redeploy | 5 |

## Entregables

- `kubectl get nodes,pods,svc,pvc -o wide`.
- `curl http://IP_EXTERNA` con la página personalizada.
- Captura de `gcloud run services list`.
- `./Evaluador/evaluar.sh k8s servicios` en verde.

## Rúbrica de evaluación automática

| Comprobación | Comando | Puntos |
|---|---|---|
| Proyecto y APIs | `evaluar.sh proyecto` | 10 |
| Clúster y nodos | `kubectl get nodes` | 15 |
| Deployment listo | `kubectl get deploy` | 15 |
| Service con IP | `kubectl get svc` | 15 |
| PVC `Bound` | `kubectl get pvc` | 15 |
| Persistencia | borrar pod + curl | 10 |
| Réplicas | `kubectl get pods` | 10 |
| Cloud Run | `curl URL` | 10 |

## Criterios de fallo automático

- Pod suelto en vez de Deployment.
- PVC sin `volumeMounts` (no persiste).
- Service `ClusterIP` sin IP externa.
- Clúster regional (coste) o con más nodos de los pedidos.
- Ghost sin BD persistente.

## Tiempo orientativo

| Fase | Minutos |
|---|---|
| Proyecto y clúster | 25 |
| Deployment y Service | 20 |
| PVC y persistencia | 25 |
| Escalado | 10 |
| Cloud Run | 25 |
| Verificación | 15 |

## Limpieza

```sh
kubectl delete deployment,svc,pvc --all
gcloud container clusters delete $LOGIN-cluster --zone=$ZONE
gcloud run services delete blogserver-$LOGIN --region=europe-west1
gcloud artifacts repositories delete helloapp-$LOGIN --location=europe-west1
```
