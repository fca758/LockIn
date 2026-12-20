---
title: B01 — Proyecto, facturación e IAM
tags: [arso, ejercicio, gcp, iam]
dificultad: 🟢
tiempo: 45 min
coste: 0 €
evaluador: proyecto
updated: 2026-12-04
---

# B01 — Proyecto, facturación e IAM

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Dejar un proyecto nuevo listo para trabajar y para evaluar |
| Requisitos | Cuenta Google + cuenta de facturación con saldo |
| Coste | 0 € |
| Evaluador | `./evaluar.sh proyecto` |

## Enunciado (tipo producción)

En un proyecto **nuevo**:

1. Crea el proyecto `arso-lab-$LOGIN` (o el nombre que indique el enunciado).
2. Adjunta la cuenta de facturación.
3. Añade al profesor (`$PROFESOR`) como **Owner**.
4. Habilita las APIs de Compute, Artifact Registry, Cloud Run, GKE y Storage.
5. Crea un presupuesto de 10 € con alertas al 50 %, 90 % y 100 %.
6. Comprueba las cuotas de CPU, instancias, discos e IPs de la región.
7. Deja constancia en un fichero `entorno.env` con proyecto, región, zona y facturación.

## Pistas

- El ID del proyecto no admite mayúsculas ni guiones bajos.
- `gcloud billing accounts list` muestra el ID de facturación.
- Para el presupuesto: consola → Facturación → Presupuestos y alertas.
- No mezcles cuentas: usa `gcloud config configurations`.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Proyecto activo | `gcloud projects describe $PROJECT` | `lifecycleState: ACTIVE` |
| Facturación | `gcloud billing projects describe $PROJECT` | `billingEnabled: True` |
| Profesor Owner | `get-iam-policy --filter=bindings.members:$PROFESOR` | `roles/owner` |
| APIs | `gcloud services list --enabled` | las 5+ pedidas |
| Presupuesto | Consola / `gcloud billing budgets list` | existe y tiene umbrales |
| Cuotas | `gcloud compute regions describe $REGION` | suficiente para el resto |
| `entorno.env` | `cat entorno.env` | 5 variables correctas |

## Preguntas de examen

**1. ¿Qué diferencia hay entre dar `roles/owner` y `roles/editor`?**
Owner incluye IAM y facturación; editor puede crear recursos pero no gestionar permisos. El profesor necesita Owner para evaluar y, si acaso, borrar.

**2. ¿El profesor puede ver la facturación solo con Owner del proyecto?**
No necesariamente: Owner del proyecto no da permisos sobre la cuenta de facturación. Para ver costes necesita un rol de facturación (`roles/billing.viewer`) sobre la cuenta.

**3. ¿Qué pasa si no habilitas una API?**
El comando falla con `SERVICE_DISABLED` y un enlace para habilitarla.

**4. ¿Borrar el proyecto elimina la facturación?**
No: elimina los recursos. La cuenta de facturación sigue existiendo y hay que desvincularla o dejarla sin proyectos.

## Trampa

Crear el proyecto con la cuenta/configuración equivocada. Antes de cualquier `create`:

```sh
gcloud config list
gcloud auth list
```

## Limpieza

No borres el proyecto: es la base de los siguientes bloques. Si repites el ejercicio, borra el proyecto anterior (`gcloud projects delete`) antes de crearlo de nuevo.

## Si algo falla

| Error | Arreglo |
|---|---|
| `project ID not valid` | minúsculas, números y guiones; 6–30 caracteres |
| `already exists` | sufijo `-2` o borra el anterior |
| `billingEnabled: False` | `gcloud billing projects link` |
| `permission denied` al enlazar | usa la cuenta dueña del bono |
