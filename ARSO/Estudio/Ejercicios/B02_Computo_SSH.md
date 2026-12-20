---
title: B02 — Cómputo, SSH y acceso web
tags: [arso, ejercicio, gcp, compute, ssh]
dificultad: 🟢
tiempo: 90 min
coste: ~0,05 €
evaluador: compute
updated: 2026-12-04
---

# B02 — Cómputo, SSH y acceso web

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Crear VMs, entrar por clave, gestionar usuarios y publicar una consola web |
| Requisitos | B01 |
| Coste | ~0,05 € (e2-micro en Free Tier) |
| Evaluador | `./evaluar.sh compute` |

## Enunciado (tipo producción)

1. Crea `servidor-$LOGIN` (`e2-micro`, Debian 12, disco `pd-standard` 10 GB) en la red por defecto.
2. Autoriza tu clave `$LOGIN-ssh-key` a nivel de proyecto (OS Login desactivado).
3. Verifica el acceso con `ssh -i login-ssh-key` sin contraseña.
4. Crea el usuario `gerente`, con `sudo`, y una clave propia `gerente-$LOGIN`. Comprueba que **no** puede entrar con la clave de `$LOGIN`.
5. Instala `shellinabox` accesible por navegador en el puerto 4200, sin SSL, y demuestra que SSH sigue funcionando.
6. Crea una imagen privada `img-servidor-$LOGIN` a partir del disco.
7. Configura el apagado automático de la VM a las 23:00 (consola o cron).

## Pistas

- Clave: `ssh-keygen -t ed25519 -f ~/.ssh/$LOGIN-ssh-key`.
- Metadatos: `--metadata=ssh-keys="$LOGIN:$(cat ...pub)"`.
- `shellinabox`: `/etc/default/shellinabox` → `SHELLINABOX_ARGS="--no-beep --disable-ssl --port=4200"`.
- Imagen desde disco: `gcloud compute images create --source-disk`.
- Apagado: consola → instancia → Programaciones, o `crontab` con `shutdown -h now`.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| VM creada | `gcloud compute instances list` | `RUNNING` y `e2-micro` |
| SSH por clave | `ssh -i ... -o BatchMode=yes` | `hostname; whoami` responde |
| Usuario gerente | `id gerente` | existe y está en `sudo` |
| Aislamiento de claves | `ssh -i clave-$LOGIN gerente@IP` | `Permission denied` |
| shellinabox | `curl -I http://IP:4200` | `200`/`302` |
| SSH sigue vivo | `nc -zv IP 22` | abierto |
| Imagen privada | `gcloud compute images list --no-standard-images` | aparece y sin proyecto público |
| Apagado | consola/cron | programado o `crontab -l` |

## Preguntas de examen

**1. ¿Qué ocurre si `gerente` intenta entrar con la clave de `$LOGIN`?**
`Permission denied (publickey)`: la clave pública de `$LOGIN` solo está autorizada para ese usuario.

**2. ¿Por qué no funciona la clave si OS Login está activo?**
Porque OS Login ignora las claves de metadatos y usa IAM/Google Identity.

**3. Diferencia entre parar y borrar una VM.**
Parar conserva disco e IP estática (la IP estática empieza a facturar); borrar elimina la VM y, según la opción, el disco.

**4. ¿Qué demuestra `curl -I http://IP:4200`?**
Que el servicio escucha y responde por el puerto; no demuestra que el login funcione, pero sí la conectividad.

## Trampa

- Abrir el 22 a `0.0.0.0/0` y luego quejarse de que "no entra": el problema suele ser `sourceRanges` desactualizado (tu IP cambió).
- Instalar shellinabox y no reiniciar: `systemctl restart shellinabox`.

## Limpieza

```sh
gcloud compute instances delete servidor-$LOGIN --zone=$ZONE
gcloud compute images delete img-servidor-$LOGIN
```

Conserva la VM si vas a hacer B03 encima.

## Si algo falla

| Error | Arreglo |
|---|---|
| `Permission denied` | Metadatos `usuario:clave`, OS Login off |
| Timeout | Regla de firewall para el tag `ssh` |
| shellinabox no arranca | Revisar `journalctl -u shellinabox` y el puerto |
| Imagen falla | La VM debe estar apagada para `--source-disk` |
