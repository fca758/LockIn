---
title: B08 — Servicios web, TLS y proxy
tags: [arso, ejercicio, linux, apache, nginx]
dificultad: 🟡
tiempo: 90 min
coste: ~0,10 €
evaluador: servicios
updated: 2026-12-04
---

# B08 — Servicios web, TLS y proxy

## Ficha

| Campo | Valor |
|---|---|
| Objetivo | LAMP funcionando, HTTPS y subdominios por proxy inverso |
| Requisitos | B02, B03 |
| Coste | ~0,10 € |
| Evaluador | `./evaluar.sh servicios` |

## Enunciado (tipo producción)

1. Instala Apache, PHP y MariaDB en `servidor-$LOGIN`.
2. Publica `index.html` y `phpinfo.php`; comprueba que responden por IP pública.
3. Crea un certificado autofirmado y sirve el sitio por HTTPS.
4. Crea dos vhosts `central.ejemplo.com` y `sucursal.ejemplo.com` con contenido distinto.
5. Añade un proxy inverso con `nginx-proxy` (o Apache) que enrute por `Host` y por ruta `/central` y `/sucursal`.
6. Haz que `/etc/hosts` sobreviva a reinicios (cloud-init).
7. Demuestra con `curl -H "Host: ..."` y con `curl http://IP/central`.

## Pistas

- `a2ensite`, `a2enmod ssl proxy proxy_http`, `systemctl reload apache2`.
- Certificado: `openssl req -x509 -nodes -days 365 -newkey rsa:2048`.
- `/etc/hosts` se reescribe en cada arranque; edita `/etc/cloud/templates/hosts.debian.tmpl`.
- `jwilder/nginx-proxy`: `VIRTUAL_HOST`, `ports: 80:80`, socket de Docker.
- Para rutas `/central`, un `location /central { proxy_pass http://central:80/; }`.

## Criterios de producción

| Criterio | Comprobación | Esperado |
|---|---|---|
| Apache | `systemctl is-active apache2` | `active` |
| HTTP | `curl -I http://IP` | `200` |
| PHP | `curl http://IP/phpinfo.php` | `PHP Version` |
| HTTPS | `curl -k https://IP` | `200` |
| Vhosts | `curl -H "Host: central.ejemplo.com"` | contenido central |
| Proxy | `curl http://IP/central` | contenido central |
| Persistencia | reboot + curl | sigue funcionando |
| Contenedores | `docker ps` | proxy y apps `Up` |

## Preguntas de examen

**1. ¿Qué hace `VIRTUAL_HOST` en nginx-proxy?**
Genera automáticamente la configuración del proxy para enrutar por nombre de host al contenedor.

**2. ¿Por qué `/central` no funciona con `VIRTUAL_HOST`?**
Porque el proxy enruta por `Host`, no por ruta. Hace falta un `location` con `proxy_pass`.

**3. ¿Diferencia entre TLS autofirmado y Let's Encrypt?**
El autofirmado no lo valida ninguna CA (el navegador avisa); Let's Encrypt requiere dominio público y validación.

**4. ¿Qué pasa si reinicias y `/etc/hosts` vuelve a su estado original?**
cloud-init lo reescribe; hay que editar su plantilla o usar un DNS propio.

**5. ¿Por qué el 443 no responde desde fuera?**
Falta la regla de firewall o el servicio escucha solo en `127.0.0.1`.

## Trampa

Apache escuchando en `127.0.0.1:80` (revisar `ports.conf`) o el firewall de GCP sin el tag `web`. Comprueba `ss -tlnp` antes de tocar el firewall.

## Limpieza

```sh
sudo docker compose down
sudo rm -rf /home/ubuntu/servidorWeb
sudo apt purge -y apache2 php* mariadb-server
```

## Si algo falla

| Error | Arreglo |
|---|---|
| 403 | Falta `index.html` o permisos |
| 404 en `/central` | Falta `location` en el proxy |
| SSL error | Certificado o `curl -k` |
| phpinfo descarga el fichero | Falta `libapache2-mod-php` |
