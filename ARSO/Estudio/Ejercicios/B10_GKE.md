---
title: B10 — GKE y volúmenes persistentes
tags: [arso, ejercicio, kubernetes, gke]
dificultad: 🔴
tiempo: 2,5 h
coste: ~0,40 €
evaluador: k8s
updated: 2026-12-04
---

# B10 — GKE y volúmenes persistentes

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Clúster zonal, despliegues, servicio LB, PVC y escalado |
| Requisitos | B09 |
| Coste | ~0,40 € (3 nodos e2-small, 2–3 h) |
| Evaluador | `./evaluar.sh k8s` |

## Enunciado (tipo producción)

1. Crea `$LOGIN-cluster` **zonal** con 3 nodos `e2-small` y disco de 20 GB.
2. Obtén credenciales y verifica versión y nodos.
3. Crea un pod `nginx-$LOGIN` **sin servicio** y comprueba que no es accesible desde fuera.
4. Borra el pod, crea un Deployment y expón con `Service` tipo `LoadBalancer`.
5. Personaliza la página (`Hola, soy $LOGIN`) y verifica por la IP externa.
6. Crea un PVC de 30 GB (`nginx-disk`), móntalo en `/var/www/html` y comprueba que la personalización persiste al borrar y recrear el pod.
7. Escala a 10 réplicas y comprueba el reparto entre nodos.
8. Activa el autoscaling de nodos de 0 a 5 y demuestra que funciona con carga.
9. Borra el Deployment, el Service y el PVC y explica qué se conserva.

## Pistas

- Clúster zonal: `--zone=$ZONE`; el primero es gratis por cuenta de facturación.
- `kubectl get svc -w` hasta que aparezca `EXTERNAL-IP`.
- PVC: `ReadWriteOnce` con `storage: 30Gi`; GKE lo aprovisiona dinámicamente.
- Para personalizar sin entrar al pod: `kubectl exec` o montar ConfigMap.
- `kubectl scale deployment` afecta a pods, no a nodos.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Clúster | `gcloud container clusters list` | `RUNNING`, zonal |
| Nodos | `kubectl get nodes` | 3 `Ready` |
| Deployment | `kubectl get deploy` | `READY 1/1`+ |
| Service | `kubectl get svc` | `EXTERNAL-IP` |
| Web | `curl http://IP` | mensaje personalizado |
| PVC | `kubectl get pvc` | `Bound` |
| Persistencia | borrar pod + recrear | página personalizada |
| Escalado | `kubectl get pods -o wide` | 10 pods repartidos |
| Autoscaling | `gcloud container clusters describe` | `autoscaling: enabled` |

## Preguntas de examen

**1. ¿Por qué no se accede al pod `nginx-$LOGIN` desde fuera?**
Porque un pod aislado no tiene Service; solo es accesible por IP interna del clúster.

**2. ¿Qué pasa si borras un pod de un Deployment?**
El Deployment lo recrea automáticamente (self-healing).

**3. ¿Qué pasa si borras el Deployment?**
Desaparecen los pods, pero el PVC y sus datos siguen existiendo.

**4. ¿Se conserva la personalización sin PVC?**
No: al recrear el pod, el sistema de ficheros vuelve a la imagen.

**5. ¿Escalar pods incrementa el coste?**
No directamente; el coste lo marcan los nodos. Escalar nodos sí incrementa el coste.

**6. ¿Diferencia entre `deployment` y `service`?**
Deployment gestiona pods; Service da una IP/balanceo estable hacia esos pods.

## Trampa

- `ImagePullBackOff` con imágenes de Artifact Registry: falta el `imagePullSecret` o el nombre está mal.
- PVC `Pending`: la StorageClass no existe o no hay cuota de disco.
- `kubectl` apuntando a otro clúster: revisa `kubectl config current-context`.

## Limpieza

```sh
kubectl delete deployment,svc,pvc --all
gcloud container clusters delete $LOGIN-cluster --zone=$ZONE
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `Pending` | `kubectl describe pod` (recursos/PVC) |
| Sin IP externa | `type: LoadBalancer` y esperar |
| No persiste | Falta `volumeMounts`/`volumes` |
| Autoscaling no baja a 0 | GKE necesita al menos 0 nodos y el pool configurado |
