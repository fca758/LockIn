---
title: B11 — Serverless y registro de contenedores
tags: [arso, ejercicio, cloud-run, artifact-registry]
dificultad: 🟡
tiempo: 90 min
coste: ~0,15 €
evaluador: servicios
updated: 2026-12-04
---

# B11 — Serverless y registro de contenedores

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Publicar imágenes y servir una app sin gestionar VMs |
| Requisitos | B01 |
| Coste | ~0,15 € (Cloud Run casi 0) |
| Evaluador | `./evaluar.sh servicios` |

## Enunciado (tipo producción)

1. Crea el repositorio `helloapp-$LOGIN` en Artifact Registry (`europe-west1`).
2. Descarga `hello-app` o `nginx`, etiqueta y sube la imagen.
3. Despliega la imagen en Cloud Run con URL pública.
4. Personaliza Nginx con `Welcome to nginx by $LOGIN!`, súbelo y despliega otra revisión.
5. Despliega Ghost (`blogserver-$LOGIN`) en Cloud Run, con puerto correcto, y crea la cuenta de administración en `/ghost`.
6. Conecta Ghost a una base de datos persistente (Cloud SQL o contenedor con volumen) mediante variables de entorno.
7. Demuestra que al reiniciar/redeploy el blog conserva el contenido.

## Pistas

- `gcloud auth configure-docker europe-west1-docker.pkg.dev`.
- Cloud Run espera que la app escuche en `$PORT` (por defecto 8080).
- Ghost necesita `url`, `database__client`, `database__connection__*`.
- `--allow-unauthenticated` para acceso público.
- Cloud Run escala a cero: coste 0 sin tráfico.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Repositorio | `gcloud artifacts repositories list` | existe en `europe-west1` |
| Imagen | `gcloud artifacts docker images list` | tag `$LOGIN` |
| Servicio | `gcloud run services list` | `Ready` |
| URL | `curl https://URL` | mensaje personalizado |
| Ghost | `curl https://URL/ghost` | panel de admin |
| Persistencia | redeploy + post | contenido intacto |
| Coste | `gcloud run services describe` | `minScale: 0` |

## Preguntas de examen

**1. ¿Coste de Cloud Run sin peticiones?**
0: escala a cero y solo se factura por uso (CPU/memoria durante la petición).

**2. ¿Por qué no arranca Ghost ("We'll be right back")?**
Falta configuración de base de datos o la URL pública; Ghost no arranca sin BD válida.

**3. ¿Qué puerto hay que configurar?**
El que expone el contenedor (Cloud Run inyecta `$PORT`, por defecto 8080; Ghost suele usar 2368 y se mapea).

**4. ¿Diferencia con GKE?**
Cloud Run no permite estado local ni daemons; GKE da control total pero cuesta aunque no haya tráfico.

**5. ¿Qué pasa si borras el servicio y lo vuelves a crear?**
La imagen sigue en Artifact Registry; el contenido depende de la BD (si es persistente, se conserva).

## Trampa

- Subir la imagen con el nombre mal formado (`europe-west1-docker.pkg.dev` es el host, no la región suelta).
- Ghost en Cloud Run sin BD: arranca y falla al instanciar; revisa logs (`gcloud run services logs read`).

## Limpieza

```sh
gcloud run services delete blogserver-$LOGIN --region=europe-west1
gcloud artifacts repositories delete helloapp-$LOGIN --location=europe-west1
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `denied: Permission` al push | `gcloud auth configure-docker` y rol writer |
| `Container failed to start` | El contenedor no escucha en `$PORT` |
| 503 | Arranque lento o crash; revisar logs |
| Contenido perdido | BD no persistente |
