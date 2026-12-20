#!/bin/bash

ZONA="us-central1-a"
REGION="us-central1"
DISCOS="vol-cs1-ga110 vol-cs2-ga110 vol-a-ga110 vol-b-ga110 vol-c-ga110 vol-cs2-fca758"
SNAPSHOT="vol-cs2-ga110-snap"
IMAGEN="img-principal-ga110"
IP_PUBLICA"ip-estatica-ga110 ip-secundaria-ga110"
ROUTER="ga110-router"
SUBRED="subnet-ga110"
RED="net-ga110"
FIREWALLS="allow-ga110-externo"

echo "============================"
echo "SCRIPT de limpieza"
echo "============================"
echo ""

read -p "Se procede a borrar las maquinas virtuales. Confirmar: " confirm
if [ "$confirm" = "y" ]; then
	gcloud compute instances delete mv-principal-ga110 mv-secundaria-ga110 --zone=$ZONA --quiet
fi

read -p "Se procede a borrar los discos: " confirm
if [ "$confirm" = "y" ]; then
	gcloud compute disks delete $DISCOS --zone="$ZONA" --quiet
fi

read -p "Borrar snapshots: " confirm
if [ "$confirm" = "y" ]; then
	gcloud compute snapshots delete $SNAPSHOT --quiet
fi

read -p "Borrar imagenes: " confirm
if [ "$confirm" = "y" ]; then
	gcloud compute images delete $IMAGEN --quiet
fi

read -p "Liberacion de ips estaticas: " confirm
if [ "$confirm" = "y" ]; then
	gcloud compute addresses delete $IP_PUBLICA --region=$REGION --quiet
fi

read -p "Borrar estructura de red y firewall: " confirm
if [ " $confirm" = "y"  ]; then
	gcloud compute firewall-rules delete $FIREWALLS --quiet
	gcloud compute routers delete $ROUTER --region=$REGION --quiet
	gcloud compute networks subnets delete $SUBNET --region=$REGION --quiet
	gcloud compute networks delete $RED --quiet
fi

echo ""
echo "Limpieza terminada"
