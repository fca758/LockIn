# Práctica 9 ARSO — web, correo y autenticación (GCP)

Trabajo realizado con `login = ga110` en el proyecto `stunning-hull-435611-a1`.
El Bloque 0 (preparación de proyecto, IAM, APIs, presupuestos) **ya está hecho** en prácticas anteriores; este directorio arranca directamente en el apartado 1.

## Política de uso: terminal local primero

- **💻 Vía preferida: el terminal local del usuario**, con `gcloud`, `docker`,
  `kubectl`, `curl` y `telnet`, autenticado como `ga110@inlumine.ual.es`. Todo se
  ejecuta desde aquí; el usuario solo abre el navegador para grabar las demos.
- **🖥️ La consola web queda como alternativa documentada** (bloques 🖥️ con menús y
  botones), pero **no es la vía principal**; se conserva para quien la prefiera.
- **⚠️ Navegador solo para demostrar:** WebAdmin/WebMail (bloque 3) y
  phpLDAPadmin (bloque 4) se abren desde la IP pública del balanceador.
- Los `manifiestos/` se aplican con `kubectl apply -f` desde el terminal local;
  también sirven para *Crear desde YAML* en la consola.

## Ficheros

| Fichero | Para qué |
|---|---|
| `Guia_Practica_9_ARSO.md` | Guía completa de los apartados 1-21, paso a paso, con el "por qué" y las órdenes 💻. |
| `Guion_Demo_Practica_9.md` | Los 8 puntos "Demostrar y explicar en el vídeo", con 🎙️ (texto literal), pasos en pantalla y respuesta corta. |
| `manifiestos/` | YAMLs listos para `kubectl apply -f`, incluido `usuarios-ldap-ga110.ldif` (Ana, Pepe y María, hash SSHA). |

## Orden de grabación (un bloque vivo a la vez)

1. **Vídeo 1 — apartados 1-9** → `ga110-cluster-estandar` (1 nodo `e2-small`). Borrar el clúster al terminar.
2. **Vídeo 2 — apartados 10-11** → Ghost en Cloud Run + Cloud SQL `db-f1-micro`. Borrar Cloud SQL en cuanto termine la demo.
3. **Vídeo 3 — apartados 12-17** → Axigen en `ga110-cluster-kubernetes` (Autopilot). **Ya borrado**: el Autopilot se eliminó antes de crear el último clúster.
4. **Vídeo 4 — apartados 18-21** → `ga110-cluster` (Standard) con OpenLDAP + phpLDAPadmin. **Se conserva** junto con sus dos PVC y el balanceador, según petición final.

## Regla de oro

Crear → demostrar → borrar **en la misma sesión**. Nunca dejar dos clústeres ni dos LoadBalancer vivos a la vez: el crédito *free tier* de GKE cubre **uno**, no dos. Excepción final de esta sesión: se mantiene vivo el bloque 4 para su comprobación; el bloque 3 sí se borró.

## Uso de los manifiestos

Se han escrito para `us-central1` y `ga110`. Cópialos a Cloud Shell (Editor → New File, o `nano`) y lánzalos con `kubectl apply -f`. No contienen contraseñas reales: las que pide el enunciado (`Admin` para LDAP) son las del laboratorio; la de Cloud SQL se genera en local con `openssl rand -hex 12` y se pasa como variable de entorno.
