# Práctica 10 ARSO — Pila ELK en GCP (Terraform + Ansible + GKE)

Material de ejecución **manual** para la Práctica 10 de ARSO. Todo está pensado
para que lo ejecutes tú, paso a paso, desde la consola web de GCP y/o `gcloud`.

- **Cuenta:** `ga110@inlumine.ual.es`
- **Proyecto:** `stunning-hull-435611-a1`
- **Zona:** `us-central1-a` · **Región:** `us-central1`
- **Convenio:** todo `login` del enunciado → `ga110`
- **Coste previsto:** < 1 € (Elastic Cloud en trial = 0 €; `e2-micro` en free tier;
  los `e2-small` del clúster solo existen mientras grabas y se destruyen al final).

## Ficheros

| Fichero | Para qué |
|---|---|
| `Guia_Practica_10_ARSO.md` | **Guía completa** apartado por apartado (1-11), con consola web, `gcloud`, verificación y justificación de cada decisión. |
| `Guion_Demo_Practica_10.md` | **4 guiones de vídeo** con lo que se muestra en pantalla y la narración literal 🎙️. |
| `terraform/` | Receta Terraform (`providers.tf`, `main.tf`, `variables.tf`, `outputs.tf`) para el clúster `ga110-cluster`. |
| `ansible/` | `ansible.cfg`, inventario de ejemplo, `group_vars/`, `secrets.yml.example`, plantilla Jinja2 y playbook **final** (v2). |
| `ansible/legacy/` | Playbook **inicial** (v1) y su configuración estática: sirven para grabar la modificación que pide el apartado 7. |
| `k8s/apache-ga110.yaml` | Apache httpd con `access.log` en un `hostPath` (apartado 7). |
| `k8s/apache-logstash-ga110.yaml` | Apache + **Logstash sidecar** leyendo el mismo fichero (apartados 8-9). |
| `scripts/instalar-herramientas.sh` | Prepara la MV `terraform-ga110` (Terraform, `gcloud`, Ansible, `ab`, `jq`). |
| `scripts/generar-inventory.sh` | Genera `inventory.ini` con los nodos reales del clúster. |
| `scripts/probar-dos.sh` | Lanza el ataque de laboratorio con Apache Bench (apartado 11). |
| `scripts/cleanup.sh` | Borra clúster, VM, SAs y metadatos en el orden correcto. |

## Orden de trabajo (4 vídeos, 5 sesiones)

| Sesión | Apartados | Vídeo | Qué queda encendido al terminar |
|---|---|---|---|
| **A** | 1-2 | **V1** | Solo Elastic Cloud (trial, 0 €) |
| **B** | 3-4 | — | Nada: `terraform destroy` + VM `stop` |
| **C** | 5-7 | **V2** | Nada: `terraform destroy` + VM `stop` |
| **D** | 8-10 | **V3** | Nada: `terraform destroy` + VM `stop` |
| **E** | 11 | **V4** | Nada: limpieza total |

> El clúster se **recrea** en cada sesión (`terraform apply`, ~5-8 min) y se
> destruye al acabar. Es más barato que dejarlo encendido varios días y el
> estado de Terraform vive en la MV, que se conserva apagada.

## Antes de empezar

1. `gcloud auth login ga110@inlumine.ual.es`
2. `gcloud config set project stunning-hull-435611-a1`
3. Lee la guía, sección **«Antes de empezar»**: solo la autenticación y el
   estado inicial. Las APIs que faltan, las service accounts y las claves SSH se
   crean **cuando se necesitan**, indicado en cada sesión (§5.1, §5.2 y §6.2).

## Avisos

- **No** subas `secrets.yml`, `terraform.tfvars` ni contraseñas a ningún repo.
- El estado de Terraform está en `~/terraform/terraform.tfstate` **dentro de la
  VM**: no borres la VM antes de ejecutar `terraform destroy`.
- Si el autoscaler reduce el número de nodos, el inventario se regenera con
  `scripts/generar-inventory.sh` (acepta 1-5 nodos).
