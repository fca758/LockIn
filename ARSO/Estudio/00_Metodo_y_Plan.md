---
title: ARSO Exam Lab — Método y plan
tags:
  - arso
  - gcp
  - estudio
  - metodo
updated: 2026-12-04
---

# ARSO Exam Lab

> Objetivo: llegar al examen capaces de **montar desde cero, en un proyecto nuevo, todo lo que pidan**, dejarlo en **producción** (funcionando y persistente) y que un **script de evaluación** lo verifique sin tocar nada.

## 1. El examen, tal como lo conocemos

1. Proyecto **nuevo** en GCP.
2. Adjuntar **cuenta de facturación**.
3. Dar rol de **Owner** al profesor (`jsanjuan@ual.es`).
4. Configurar lo que pida el enunciado.
5. **Fase de producción**: el profesor ejecuta un script que comprueba que todo funciona.

Consecuencias directas:

| Lo que dice el enunciado | Lo que significa para nosotros |
|---|---|
| "Crea una MV llamada X" | El nombre debe ser exacto y el script lo buscará por nombre |
| "Debe funcionar tras reiniciar" | `systemctl enable`, `fstab` con UUID, `restart: always`, Deployments (no pods sueltos) |
| "Accesible por HTTP" | Puerto abierto en firewall + servicio escuchando + respuesta 200 |
| "IP pública reservada" | `gcloud compute addresses create` y asociada, no efímera |
| "Debe verse desde fuera y desde dentro" | Hay que probar por IP pública, IP privada y nombre DNS interno |
| "Fase de producción" | Se queda encendido mientras corrigen → **minimizar coste** |

**Definición de terminado** (regla de oro):

> Un apartado está terminado cuando (a) funciona, (b) **sobrevive a un reinicio**, (c) el evaluador lo comprueba en verde y (d) sé explicarlo en 60 segundos.

## 2. Estrategia de cuentas

| Entorno | Cuenta | Proyecto | Facturación |
|---|---|---|---|
| Laboratorio (estudio) | Gmail personal | `arso-lab-<alias>` | Bono 300 € personal |
| Examen | `ga110@inlumine.ual.es` | nuevo, el día D | La de la cuenta institucional |

Reglas:

- **Un solo bono de 300 €** (el free trial es uno por cuenta de facturación; duplicarlo puede violar las condiciones).
- La cuenta institucional **no se toca** hasta la última práctica / examen.
- `gcloud` con **configuraciones separadas** (`lab` y `ual`) para no crear recursos en el proyecto equivocado.
- El email del profesor es una **variable** (`PROFESOR_EMAIL`): en el lab se simula, en el examen se pone el real.

```sh
gcloud config configurations create lab   # Gmail personal
gcloud config configurations create ual   # institucional, intacta
gcloud config configurations activate lab
gcloud config list                        # comprobar SIEMPRE antes de crear
```

## 3. Estructura del laboratorio

```text
~/ARSO/Estudio/
├── 00_Metodo_y_Plan.md              ← este documento
├── 01_Chuleta_Examen.md             ← lo memorizable (ritual + comandos clave)
├── 02_Referencia_Comandos.md        ← consulta por tarea (gcloud/linux/docker/k8s/mikrotik)
├── 03_Guia_Reconstruccion_Total.md  ← de cero a producción, argumentado
├── 04_Protocolo_Proyecto_Nuevo.md   ← ritual del día D
├── 05_Errores_y_Diagnostico.md      ← síntoma → causa → comando (cuaderno de fallos)
├── Ejercicios/B01…B12.md            ← un bloque por sesión
├── Simulacros/S1…S3.md              ← exámenes cronometrados
├── Evaluador/                       ← "script del profesor" simulado
│   ├── evaluar.sh
│   └── perfil.env.example
└── scripts/
    ├── bootstrap-proyecto.sh        ← crea proyecto+billing+IAM+APIs+budget (dry-run por defecto)
    ├── inventario.sh                ← inventario y coste orientativo (solo lectura)
    ├── kill-switch.sh               ← apaga/borra todo (dry-run por defecto)
    └── verificar-entorno.sh         ← comprueba el equipo local (solo lectura)
```

## 4. Método de estudio

### Ciclo de 5 pasos (cada ejercicio)

1. **LEER** el enunciado sin tocar nada.
2. **PLANIFICAR** en papel los comandos y el orden (dependencias).
3. **EJECUTAR** cronometrado.
4. **EXPLICAR** en voz alta 60 s ("qué he hecho, por qué, cómo lo verifico").
5. **LIMPIAR** y apuntar fallos en `05_Errores_y_Diagnostico.md`.

### Reglas que marcan la diferencia

- **Predecir antes de ejecutar**: escribe qué salida esperas; si no coincide, es un fallo de modelo mental, no de comando.
- **Reboot test**: al final de cada bloque, `sudo reboot`, espera y repite las verificaciones.
- **Repetición ciega a las 48 h**: mismo enunciado, sin guía, cronómetro.
- **10 preguntas/día** de repaso espaciado, respuesta en 3 líneas.
- **Modo profesor**: termina cada bloque explicando qué miraría el evaluador y por qué.
- **Cuaderno de fallos**: solo síntoma exacto + causa + comando de diagnóstico.

### Cómo usar el evaluador

```sh
cd ~/ARSO/Estudio/Evaluador
cp perfil.env.example perfil.env      # y rellenar (perfil.env NO se versiona)
set -a; source perfil.env; set +a
./evaluar.sh proyecto                 # billing, IAM, APIs, firewall, metadatos
./evaluar.sh compute                  # VMs, estado, SSH, HTTP
./evaluar.sh storage                  # discos, fstab, RAID, backups
./evaluar.sh red                      # redes, subredes, rutas, firewall, ping/nc
./evaluar.sh servicios                # HTTP/HTTPS, contenedores, réplicas
./evaluar.sh k8s                      # nodos, deployments, services, PVC
./evaluar.sh todo
```

Salida: `PASS` / `FAIL` / `WARN` / `SKIP` con el comando de arreglo. El objetivo es **todo PASS** antes de pasar al bloque siguiente.

## 5. Calendario (10 días, ~2 h/día)

| Día | Contenido | Evaluador |
|---|---|---|
| 0 | Ritual proyecto nuevo + bootstrap + diagnóstico ciego 30 min | `proyecto` |
| 1 | B01 Proyecto/IAM + B02 VM/SSH/imagen | `proyecto compute` |
| 2 | B03 Discos/fstab/resize + B04 RAID 1 y 5 | `storage` |
| 3 | B05 Backup/cron + B06 VPC/rutas/firewall | `storage red` |
| 4 | B07 Mikrotik (sesión larga) | `red` |
| 5 | B08 LAMP/TLS/proxy/subdominios | `servicios` |
| 6 | B09 Docker/Swarm/SSHFS (sesión larga) | `servicios` |
| 7 | B10 GKE/PVC/escalado | `k8s` |
| 8 | B11 Serverless + B12 correo/LDAP/MIG+LB | `k8s servicios` |
| 9 | Simulacro S1 + repaso de fallos | `todo` |
| 10 | Simulacros S2 y S3 + chuleta + limpieza total | `todo` |

Si el examen es antes, prioridad: **B01 → B04 → B06 → B07 → B09 → S1**.

## 6. Coste: reglas de oro

| Recurso | Estrategia |
|---|---|
| VM | 1 sola `e2-micro` en `us-central1`/`us-east1`/`us-west1` (Free Tier) |
| Disco | `pd-standard`; borrar al acabar; snapshot solo si hay que conservar |
| IP | efímera durante práctica; estática solo para entrega; borrar después |
| GKE | clúster **zonal** (1 gratis por cuenta de facturación); nunca Autopilot para pruebas |
| Serverless | Cloud Run (0 en reposo) en vez de VM 24/7 |
| Mikrotik | licencia free 60 días (1 Mbps/interfaz) |
| Fin de sesión | `kill-switch.sh` + comprobar que el gasto del día no sube |
| Presupuesto | alertas a 5 / 10 / 25 € y revisión semanal |

Presupuesto objetivo del ciclo completo: **< 15 €** de los 300 €.

## 7. Producción: qué dejar vivo

| Escenario | Dejar | Apagar/borrar |
|---|---|---|
| Práctica de redes/Mikrotik | 3 VMs pequeñas + 1 IP | discos extra, snapshots |
| Práctica de almacenamiento | 1 VM + discos + RAID | VMs de prueba |
| Práctica de servicios | 1 VM + volumen | contenedores de prueba (`scale 0`) |
| Práctica de K8s | 1 clúster zonal + 1 pool mínimo | nodos extra, PVC huérfanos |
| Práctica serverless | Cloud Run + registro | VMs auxiliares |

Antes de entregar: `./scripts/inventario.sh` y `./Evaluador/evaluar.sh todo`.

## 8. Checklist de progreso

- [ ] Sesión 0: ritual + bootstrap + diagnóstico
- [ ] B01 Proyecto/IAM
- [ ] B02 Cómputo y acceso
- [ ] B03 Discos y copias
- [ ] B04 RAID y LVM
- [ ] B05 Backup y cuotas
- [ ] B06 Redes GCP
- [ ] B07 Mikrotik
- [ ] B08 Servicios web
- [ ] B09 Docker/Swarm
- [ ] B10 GKE
- [ ] B11 Serverless
- [ ] B12 Correo/LDAP/MIG+LB
- [ ] S1 Redes/Mikrotik
- [ ] S2 Almacenamiento/Servicios
- [ ] S3 K8s/Serverless
- [ ] Chuleta repasada
- [ ] Limpieza total y facturación a 0
