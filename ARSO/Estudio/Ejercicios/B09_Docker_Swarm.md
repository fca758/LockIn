---
title: B09 — Docker, Swarm y SSHFS
tags: [arso, ejercicio, docker, swarm, sshfs]
dificultad: 🔴
tiempo: 2,5 h
coste: ~0,35 €
evaluador: servicios
updated: 2026-12-04
---

# B09 — Docker, Swarm y SSHFS

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | Volumen compartido entre hosts y servicios con réplicas |
| Requisitos | B08 |
| Coste | ~0,35 € (4 VMs pequeñas) |
| Evaluador | `./evaluar.sh servicios` |

## Enunciado (tipo producción)

1. Crea `docker-$LOGIN` con cloud-init que instale Docker, Compose y añada `ubuntu` al grupo `docker`.
2. Crea `voldocker-$LOGIN` de 10 GB, móntalo en `/home/ubuntu/$LOGIN` y deja ahí `index.html` y `script-$LOGIN.sh`.
3. Despliega con Terraform (o `gcloud`) 3 nodos: `nodo1`, `nodo2`, `nodo3`.
4. En `nodo1`, monta el volumen remoto con el plugin SSHFS (`sshvolumen-$LOGIN`).
5. Ejecuta `app-nodo1-$LOGIN` (Nginx) sirviendo el `index.html` del volumen.
6. Inicializa Swarm en `nodo1` y une `nodo2` y `nodo3` como workers.
7. Despliega `app-cluster-$LOGIN` con **5 réplicas** y compruébalo desde `nodo2`.
8. Despliega un stack con `central` y `sucursal` y un proxy; verifica los subdominios.
9. Reinicia `docker-$LOGIN` y demuestra qué hay que hacer para que los montajes SSHFS vuelvan.

## Pistas

- Cloud-init: `#cloud-config`, `packages: [docker.io]`, `runcmd: [usermod -aG docker ubuntu]`.
- Plugin: `docker plugin install vieux/sshfs DEBUG=1`; volumen con `sshcmd=ubuntu@IP:/home/ubuntu/$LOGIN`.
- Swarm: `docker swarm init --advertise-addr <IP_PRIVADA>`; el token se copia a los workers.
- Servicio: `docker service create --name app --replicas 5 --publish 80:80 nginx`.
- El stack necesita el volumen SSHFS ya creado y accesible en todos los nodos.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Docker | `docker info` | sin errores |
| Volumen | `docker volume ls` | `sshvolumen-$LOGIN` |
| Página | `curl http://IP_NODO1` | contenido del volumen |
| Swarm | `docker node ls` | 1 manager + 2 workers |
| Réplicas | `docker service ls` | 5/5 |
| Balanceo | `curl` a nodo1 y nodo2 | responde |
| Stack | `docker stack services` | todos los servicios |
| Reinicio | `docker-$LOGIN` reboot | pasos de recuperación documentados |

## Preguntas de examen

**1. ¿Dónde se ejecutan los contenedores de un servicio Swarm?**
En los nodos que el scheduler elige (normalmente workers); el manager también puede ejecutar si no se restringe.

**2. ¿Cómo compruebas que el volumen se comparte entre hosts?**
Creas un fichero desde un contenedor en `nodo1` y lo lees desde otro contenedor en `nodo2`.

**3. ¿Qué pasa si reinicias la VM que sirve el volumen?**
Los montajes SSHFS se cuelgan: hay que reiniciar Docker en los nodos consumidores (o volver a montar el volumen).

**4. `docker run` vs `docker service`.**
`docker run` es un contenedor local sin HA; `docker service` mantiene réplicas y las recrea si mueren.

**5. ¿Cómo garantizas que el servicio sobrevive a un reinicio?**
`restart: always` en Compose; en Swarm, el servicio se reconcilia solo al volver el nodo.

## Trampa

- El plugin SSHFS necesita el **host key** aceptado; añade la clave del host o usa opciones `StrictHostKeyChecking=no`.
- El contenedor no ve el volumen si el plugin no está instalado en **todos** los nodos donde puede programarse.

## Limpieza

```sh
docker stack rm servweb
docker service rm app-cluster-$LOGIN app-nodo1-$LOGIN
docker swarm leave --force
# en el manager: docker node rm ...
gcloud compute instances delete docker-$LOGIN nodo1-$LOGIN nodo2-$LOGIN nodo3-$LOGIN --zone=$ZONE
gcloud compute disks delete voldocker-$LOGIN --zone=$ZONE
```

## Si algo falla

| Error | Arreglo |
|---|---|
| `permission denied` | `newgrp docker` o relogin |
| `no such volume` | Crear el volumen antes del servicio |
| Réplicas 0/5 | Revisar `docker service ps` (imagen, constraints) |
| 404 | El `index.html` no está en la raíz del volumen |
