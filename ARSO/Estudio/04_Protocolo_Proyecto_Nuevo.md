---
title: Protocolo — proyecto nuevo (día D)
tags:
  - arso
  - gcp
  - procedimiento
  - examen
updated: 2026-12-04
---

# Protocolo: proyecto nuevo en GCP

> Esto es lo primero que hay que hacer en el examen y lo que más se olvida. Objetivo: **proyecto listo y verificado en menos de 5 minutos**, sin tocar nada más.

## 0. Antes de empezar (30 segundos)

```sh
gcloud config configurations activate ual     # en el examen; en el lab, 'lab'
gcloud auth list                              # ¿cuenta correcta?
gcloud config list                            # ¿proyecto activo?
```

> [!warning] Error caro
> Si no compruebas esto, puedes crear recursos en el proyecto viejo (y facturar donde no toca).
> El prompt debe mostrar el proyecto **nuevo**.

Variables del día D:

```sh
export LOGIN=ga110
export PROJECT="arso-examen-${LOGIN}"
export PROFESOR_EMAIL="jsanjuan@ual.es"
export REGION="us-central1"
export ZONE="us-central1-a"
```

En el laboratorio:

```sh
export PROJECT="arso-lab-${LOGIN}"
export PROFESOR_EMAIL="profe.simulado@gmail.com"   # NUNCA el real en el lab
```

## 1. Ritual (7 comandos)

```sh
# 1) Crear el proyecto
gcloud projects create "$PROJECT" --name="ARSO $LOGIN"

# 2) Ver cuentas de facturación disponibles
gcloud billing accounts list
#    copiar el ID con formato XXXXXX-XXXXXX-XXXXXX

# 3) Adjuntar la facturación al proyecto
gcloud billing projects link "$PROJECT" --billing-account=XXXXXX-XXXXXX-XXXXXX

# 4) Fijar el proyecto como activo
gcloud config set project "$PROJECT"

# 5) Dar Owner al profesor (y a ti, si usas otra identidad)
gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="user:${PROFESOR_EMAIL}" --role="roles/owner"

# 6) Habilitar las APIs que se van a usar
gcloud services enable compute.googleapis.com \
  storage.googleapis.com artifactregistry.googleapis.com \
  run.googleapis.com container.googleapis.com \
  sqladmin.googleapis.com cloudbilling.googleapis.com

# 7) Verificar
gcloud projects describe "$PROJECT" --format="value(projectId,lifecycleState)"
gcloud billing projects describe "$PROJECT"
```

## 2. Verificación (copiar y pegar)

```sh
# Facturación activa
gcloud billing projects describe "$PROJECT" --format="value(billingEnabled)"

# IAM: ¿aparece el profesor como owner?
gcloud projects get-iam-policy "$PROJECT" \
  --flatten="bindings[].members" \
  --filter="bindings.members:${PROFESOR_EMAIL}" \
  --format="table(bindings.role)"

# APIs habilitadas
gcloud services list --enabled --project="$PROJECT" \
  --format="value(config.name)" | sort
```

Resultado esperado:

| Comprobación | Esperado |
|---|---|
| `lifecycleState` | `ACTIVE` |
| `billingEnabled` | `True` |
| rol del profesor | `roles/owner` |
| APIs | las 6 anteriores |

También se puede comprobar todo con:

```sh
cd ~/ARSO/Estudio/Evaluador
set -a; source perfil.env; set +a
./evaluar.sh proyecto
```

## 3. Endurecer lo básico (2 minutos)

El proyecto nuevo trae la red `default` con reglas abiertas. Para el examen suele haber que crear redes propias, pero conviene no dejar SSH abierto a todo Internet:

```sh
# Ver reglas actuales
gcloud compute firewall-rules list --format="table(name,network,sourceRanges.list(),allowed[].map().firewall_rule().list())"

# Restringir SSH a tu IP actual (ejemplo)
MYIP=$(curl -s https://ifconfig.me)
gcloud compute firewall-rules update default-allow-ssh --source-ranges="${MYIP}/32"

# Clave SSH a nivel de proyecto (formato usuario:clave)
gcloud compute project-info add-metadata \
  --metadata="ssh-keys=${LOGIN}:$(cat ~/.ssh/${LOGIN}-ssh-key.pub)"

# Comprobar que OS Login está desactivado (si se usan claves en metadatos)
gcloud compute project-info describe --format="value(commonInstanceMetadata.items)"
```

> [!tip] Regla
> `enable-oslogin=TRUE` en el proyecto o en la instancia **ignora** las claves de metadatos. En ARSO se usa clave con `ssh -i login-ssh-key`, así que OS Login debe estar **desactivado**.

## 4. Presupuesto y alertas (no facturar de más)

Consola: **Facturación → Presupuestos y alertas → Crear presupuesto**.

| Campo | Valor |
|---|---|
| Nombre | `presupuesto-arso` |
| Ámbito | Proyecto `$PROJECT` |
| Importe | 10 € |
| Alertas | 50 %, 90 %, 100 % |

Por CLI (si está disponible en tu versión):

```sh
gcloud billing budgets create \
  --billing-account=XXXXXX-XXXXXX-XXXXXX \
  --display-name="presupuesto-arso" \
  --budget-amount=10USD \
  --threshold-rule=percent=0.5 \
  --threshold-rule=percent=0.9 \
  --threshold-rule=percent=1.0
```

> El presupuesto **avisa**, no corta. El corte real es apagar/borrar recursos.

## 5. Cuotas que suelen frenar

```sh
gcloud compute regions describe "$REGION" \
  --format="table(quotas.metric,quotas.limit,quotas.usage)" | grep -E "CPUS|INSTANCES|DISKS|ADDRESSES"
```

Límites habituales en cuentas nuevas:

| Cuota | Valor típico | Nos afecta en |
|---|---|---|
| `CPUS` | 8–24 | P6 (5 VMs), P7 (5 VMs), P8 (GKE) |
| `INSTANCES` | 8–24 | P7 (5 VMs) |
| `STATIC_ADDRESSES` | 8 por región | P1–P7 |
| `DISKS_TOTAL_GB` | 250–500 | RAID de 3×10 GB + discos |

Si falta cuota: pedir ampliación o repartir por regiones.

## 6. Gotchas del ritual

| Síntoma | Causa | Arreglo |
|---|---|---|
| `The project ID you specified is not valid` | ID con mayúsculas o caracteres raros | Solo minúsculas, números y guiones; 6–30 caracteres |
| `Project 'X' already exists` | Alguien lo usó | Añade sufijo (`-2`) |
| `billingEnabled: False` | No se enlazó la facturación | `gcloud billing projects link` |
| `Caller does not have permission` al enlazar | La cuenta no es administradora de la facturación | Usar la cuenta dueña del bono, o pedir rol `roles/billing.user` |
| El profesor no puede entrar | Se añadió como `serviceAccount:` o con rol distinto | `--member=user:jsanjuan@ual.es --role=roles/owner` |
| `SOLO_MUST_INVITE_OWNERS` | Proyecto bajo cuenta personal (no Workspace) | Invitar al Owner desde la consola; o rol Editor en el lab |
| `Permission denied (publickey)` | OS Login activo o clave no autorizada | Desactivar OS Login; metadatos `usuario:clave` |
| `Connection timed out` | Firewall, no clave | Revisar `sourceRanges` y `targetTags` |
| `gcloud` habla con el proyecto viejo | Config activa equivocada | `gcloud config set project` + `gcloud config list` |

## 7. Cierre del proyecto (cuando ya esté corregido)

```sh
# Opción A: borrar todo el proyecto (lo más barato y limpio)
gcloud projects delete "$PROJECT"

# Opción B: conservar el proyecto y borrar recursos
~/ARSO/Estudio/scripts/kill-switch.sh --apply
```

> No borres el proyecto hasta que el profesor confirme la corrección. Mientras tanto, apaga las VMs y deja solo lo imprescindible.

## 8. Variante examen vs laboratorio

| Paso | Lab | Examen |
|---|---|---|
| Cuenta | Gmail personal | `ga110@inlumine.ual.es` |
| Config `gcloud` | `lab` | `ual` |
| Proyecto | `arso-lab-ga110` | `arso-examen-ga110` |
| Facturación | Bono personal | La de la institucional |
| Profesor | `profe.simulado@gmail.com` | `jsanjuan@ual.es` |
| Resto | idéntico | idéntico |
