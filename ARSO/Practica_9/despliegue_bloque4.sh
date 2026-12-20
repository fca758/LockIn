#!/usr/bin/env bash
# Práctica 9 ARSO — apartados 20 y 21 (bloque 4) desde el terminal local.
# Clúster: ga110-cluster (Standard, us-central1-a). login = ga110.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAN="$DIR/manifiestos"

gcloud container clusters get-credentials ga110-cluster --zone=us-central1-a

kubectl apply -f "$MAN/pvol-claim-ldap.yaml"
kubectl apply -f "$MAN/openldap-ga110.yaml"
kubectl apply -f "$MAN/phpldapadmin-ga110.yaml"

echo "== Esperando a los pods =="
kubectl rollout status deployment/ga110-openldap --timeout=600s
kubectl rollout status deployment/ga110-phpldapadmin --timeout=600s

echo "== IP del LoadBalancer =="
for i in $(seq 1 60); do
  IP=$(kubectl get svc ga110-phpldapadmin -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
  [ -n "$IP" ] && break
  sleep 10
done
echo "LB_IP=$IP"

echo "== Crear Ana, Pepe y María (equivalente a phpLDAPadmin > User Account) =="
POD=$(kubectl get pods -l app=ga110-openldap -o jsonpath='{.items[0].metadata.name}')
kubectl cp "$MAN/usuarios-ldap-ga110.ldif" "$POD:/tmp/usuarios.ldif" -c openldap
kubectl exec "$POD" -- ldapadd -x -H ldap://127.0.0.1 \
  -D "cn=admin,dc=prueba,dc=org" -w Admin -f /tmp/usuarios.ldif || true

echo "== Verificación =="
kubectl get pods,pvc,svc
curl -ksS -o /dev/null -w "phpLDAPadmin HTTPS=%{http_code}\n" --max-time 30 "https://$IP/" || true
kubectl run ldap-list --rm -i --restart=Never --image=osixia/openldap:1.5.0 -- \
  ldapsearch -x -H ldap://ga110-openldap -b "dc=prueba,dc=org" \
  -D "cn=admin,dc=prueba,dc=org" -w Admin dn
kubectl run ldap-check --rm -i --restart=Never --image=osixia/openldap:1.5.0 -- \
  ldapwhoami -x -H ldap://ga110-openldap -D "cn=ana,dc=prueba,dc=org" -w Ga110Ana2026
set +e
kubectl run ldap-bad --rm -i --restart=Never --image=osixia/openldap:1.5.0 -- \
  ldapwhoami -x -H ldap://ga110-openldap -D "cn=ana,dc=prueba,dc=org" -w Equivocada
echo "ldap_bad exit=$? (49 = Invalid credentials, esperado)"
