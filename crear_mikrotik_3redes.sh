#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: crear_mikrotik_3redes.sh <vm-name> <admin-pass> <net1> <net2> <net3> <server-ip> [--zone Z] [--image IMG] [--machine-type MT]
Crea una VM MikroTik (RouterOS/CHR) con 3 NICs (net1 pública, net2 privada, net3 privada) y la configura para P4 ARSO.
Defaults: zone=gcloud config|europe-southwest1-b, image=mikrotik-v2, machine-type=e2-standard-4.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
[[ $# -lt 6 ]] && { usage; exit 1; }

VM="$1"; PASS="$2"; NET1="$3"; NET2="$4"; NET3="$5"; SERVER_IP="$6"; shift 6
ZONE=""; IMAGE="mikrotik-v2"; MTYPE="e2-standard-4"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --zone) ZONE="$2"; shift 2;;
    --image) IMAGE="$2"; shift 2;;
    --machine-type) MTYPE="$2"; shift 2;;
    *) echo "Arg desconocido: $1" >&2; usage; exit 1;;
  esac
done

PROJECT="$(gcloud config get-value core/project 2>/dev/null)"
[[ -z "$PROJECT" || "$PROJECT" == "(unset)" ]] && { echo "No hay proyecto gcloud configurado" >&2; exit 1; }
[[ -z "$ZONE" ]] && ZONE="$(gcloud config get-value compute/zone 2>/dev/null)"
[[ -z "$ZONE" || "$ZONE" == "(unset)" ]] && ZONE="europe-southwest1-b"
REGION="${ZONE%-*}"

subnet_of(){ local net="$1"; gcloud compute networks subnets list --network="$net" --filter="region:($REGION)" --format='value(name)' --limit=1; }
subnet_cidr(){ gcloud compute networks subnets describe "$1" --region="$REGION" --format='value(ipCidrRange)'; }
subnet_gw(){ gcloud compute networks subnets describe "$1" --region="$REGION" --format='value(gatewayAddress)'; }

SUB1="$(subnet_of "$NET1")"; SUB2="$(subnet_of "$NET2")"; SUB3="$(subnet_of "$NET3")"
[[ -z "$SUB1" || -z "$SUB2" || -z "$SUB3" ]] && { echo "No se encontró subnet para $NET1/$NET2/$NET3 en $REGION" >&2; exit 1; }
CIDR2="$(subnet_cidr "$SUB2")"; GW2="$(subnet_gw "$SUB2")"
PFX2="${CIDR2#*/}"

echo "[mikrotik-3redes] Proyecto=$PROJECT zona=$ZONE region=$REGION"
echo "[mikrotik-3redes] net1=$NET1/$SUB1 net2=$NET2/$SUB2 net3=$NET3/$SUB3 cidr2=$CIDR2 gw2=$GW2 server=$SERVER_IP"

echo "[mikrotik-3redes] Creando VM $VM..."
if ! gcloud compute instances describe "$VM" --zone="$ZONE" >/dev/null 2>&1; then
  gcloud compute instances create "$VM" --zone="$ZONE" --machine-type="$MTYPE" \
    --image="$IMAGE" --can-ip-forward \
    --network-interface "subnet=$SUB1" \
    --network-interface "subnet=$SUB2,no-address" \
    --network-interface "subnet=$SUB3,no-address" \
    --boot-disk-size=10GB --boot-disk-type=pd-standard --quiet
else
  echo "[mikrotik-3redes] VM $VM ya existe, se reutiliza."
fi

NIC1_INT="$(gcloud compute instances describe "$VM" --zone="$ZONE" --format='get(networkInterfaces[0].networkIP)')"
NIC1_PUB="$(gcloud compute instances describe "$VM" --zone="$ZONE" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"
NIC2_INT="$(gcloud compute instances describe "$VM" --zone="$ZONE" --format='get(networkInterfaces[1].networkIP)')"
echo "[mikrotik-3redes] nic1(pub)=${NIC1_PUB} nic1(int)=${NIC1_INT} nic2(int)=${NIC2_INT}"

echo "[mikrotik-3redes] Reglas firewall..."
gcloud compute firewall-rules create "${NET1}-allow-icmp" --network="$NET1" --allow=icmp --source-ranges=0.0.0.0/0 --direction=INGRESS --quiet 2>/dev/null || true
gcloud compute firewall-rules create "${NET1}-allow-ssh" --network="$NET1" --allow=tcp:22 --source-ranges=0.0.0.0/0 --direction=INGRESS --quiet 2>/dev/null || true
gcloud compute firewall-rules create "${NET1}-allow-http" --network="$NET1" --allow=tcp:80 --source-ranges=0.0.0.0/0 --direction=INGRESS --quiet 2>/dev/null || true
gcloud compute firewall-rules create "${NET1}-allow-3389" --network="$NET1" --allow=tcp:3389 --source-ranges=0.0.0.0/0 --direction=INGRESS --quiet 2>/dev/null || true
gcloud compute firewall-rules create "${NET2}-allow-internal" --network="$NET2" --allow=tcp,udp,icmp --source-ranges="$CIDR2" --direction=INGRESS --quiet 2>/dev/null || true
gcloud compute firewall-rules create "${NET2}-allow-http" --network="$NET2" --allow=tcp:80 --source-ranges=0.0.0.0/0 --direction=INGRESS --quiet 2>/dev/null || true

echo "[mikrotik-3redes] Rutas GCP..."
DEF_ROUTE="$(gcloud compute routes list --filter="network:(${NET2}) AND destRange=0.0.0.0/0 AND nextHopGateway~default-internet-gateway" --format='value(name)' | head -n1 || true)"
[[ -n "$DEF_ROUTE" ]] && gcloud compute routes delete "$DEF_ROUTE" --quiet || true
gcloud compute routes delete "${VM}-${NET2}-default" --quiet 2>/dev/null || true
gcloud compute routes create "${VM}-${NET2}-default" --network="$NET2" --destination-range=0.0.0.0/0 --next-hop-address="$NIC2_INT" --priority=500 --quiet
gcloud compute routes delete "${VM}-${NET1}-to-${NET2}" --quiet 2>/dev/null || true
gcloud compute routes create "${VM}-${NET1}-to-${NET2}" --network="$NET1" --destination-range="$CIDR2" --next-hop-address="$NIC1_INT" --priority=500 --quiet

echo "[mikrotik-3redes] Esperando SSH a ${NIC1_PUB}..."
for i in $(seq 1 30); do
  if python3 - "$NIC1_PUB" "$PASS" "/system identity print" >/dev/null 2>&1 <<'PY'
import os, pty, select, sys, time
host,pw,cmd=sys.argv[1],sys.argv[2],sys.argv[3]
pid,fd=pty.fork()
if pid==0:
    os.execvp('ssh',['ssh','-tt','-o','StrictHostKeyChecking=no','-o','UserKnownHostsFile=/dev/null','-o','PreferredAuthentications=password','-o','PubkeyAuthentication=no','-o','ConnectTimeout=8',f'admin@{host}',cmd])
buf=b''; sent=False; start=time.time(); out=b''
while time.time()-start<20:
    r,_,_=select.select([fd],[],[],0.3)
    if r:
        try:d=os.read(fd,4096)
        except OSError: break
        if not d: break
        buf+=d; out+=d
    if b'password' in buf.lower() and not sent:
        os.write(fd,(pw+'\n').encode()); sent=True; buf=b''
    if b'] >' in buf: break
sys.exit(0 if sent else 1)
PY
  then break; fi
  echo "  intento $i/30..."; sleep 5
done

ros(){
  python3 - "$NIC1_PUB" "$PASS" "$1" <<'PY'
import os, pty, select, sys, time
host,pw,cmd=sys.argv[1],sys.argv[2],sys.argv[3]
pid,fd=pty.fork()
if pid==0:
    os.execvp('ssh',['ssh','-tt','-o','StrictHostKeyChecking=no','-o','UserKnownHostsFile=/dev/null','-o','PreferredAuthentications=password','-o','PubkeyAuthentication=no','-o','ConnectTimeout=10',f'admin@{host}',cmd])
buf=b''; sent=False; start=time.time(); out=b''
while time.time()-start<25:
    r,_,_=select.select([fd],[],[],0.3)
    if r:
        try:d=os.read(fd,8192)
        except OSError: break
        if not d: break
        buf+=d; out+=d
    if b'password' in buf.lower() and not sent:
        os.write(fd,(pw+'\n').encode()); sent=True; buf=b''
    if sent and b'] >' in buf[-80:]: break
text=out.decode('utf-8','replace')
print(text)
if (not sent) or ('failure' in text.lower() and 'authentication' in text.lower()):
    sys.exit(1)
PY
}

echo "[mikrotik-3redes] Configurando RouterOS..."
ros "/user set admin password=\"$PASS\""
ros "/ip dns set servers=8.8.8.8 allow-remote-requests=no"
ros "/interface ethernet set [find default-name=ether1] mtu=1460"
ros "/interface ethernet set [find default-name=ether2] mtu=1460"
ros "/interface ethernet set [find default-name=ether3] mtu=1460"
ros "/ip address remove [find interface=ether2 and comment=net2]"
ros "/ip address add address=${NIC2_INT}/${PFX2} interface=ether2 comment=net2"
ros "/ip firewall nat remove [find chain=srcnat and out-interface=ether1 and action=masquerade]"
ros "/ip firewall nat add chain=srcnat out-interface=ether1 action=masquerade comment=nat-salida"
ros "/ip firewall mangle remove [find comment=clamp-mss]"
ros "/ip firewall mangle add chain=forward protocol=tcp tcp-flags=syn action=change-mss new-mss=clamp-to-pmtu comment=clamp-mss"
ros "/ip route remove [find dst-address=${SERVER_IP}/32]"
ros "/ip route add dst-address=${SERVER_IP}/32 gateway=${GW2}%ether2 comment=to-server"
ros "/ip service set www port=3389"
ros "/ip firewall nat remove [find chain=dstnat and protocol=tcp and dst-port=80]"
ros "/ip firewall nat add chain=dstnat protocol=tcp dst-port=80 in-interface=ether1 action=dst-nat to-addresses=${SERVER_IP} to-ports=80 comment=dnat-http"

echo "[mikrotik-3redes] OK. WebFig: http://${NIC1_PUB}:3389  SSH: ssh admin@${NIC1_PUB}"
echo "[mikrotik-3redes] Checks: desde servidor -> ping 8.8.8.8 / curl http://example.com ; desde cliente -> curl http://${SERVER_IP}"
