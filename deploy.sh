#!/usr/bin/env bash
# =============================================================================
# deploy.sh — Caso Práctico 2
#
# Script maestro: despliega toda la infraestructura y las aplicaciones con
# un único comando. Prerequisito obligatorio (no automatizable):
#
#   az login
#   export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
#
# Uso:
#   ./deploy.sh          # despliegue completo
#   ./deploy.sh destroy  # destruir toda la infraestructura
# =============================================================================

set -euo pipefail  # abortar ante cualquier error, variable sin definir o pipe fallida

# Terraform necesita esta variable para saber con qué suscripción de Azure trabajar.
# Se obtiene de la sesión activa del CLI (requiere haber ejecutado "az login" antes).
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

# -----------------------------------------------------------------------------
# DESTRUCCIÓN (modo destroy)
# -----------------------------------------------------------------------------
if [[ "${1:-}" == "destroy" ]]; then
  echo ">>> Destruyendo toda la infraestructura..."
  terraform -chdir=terraform destroy -auto-approve
  echo ">>> Infraestructura destruida. Crédito liberado."
  exit 0
fi


# =============================================================================
# FASE 1 — Infraestructura en Azure (Terraform)
#
# Crea de una vez: ACR + VM + AKS + red + rol AcrPull.
# Al terminar, genera automáticamente ansible/hosts.ini y
# ansible/group_vars/all.yml con la IP de la VM y las credenciales del ACR.
# =============================================================================
echo ""
echo "=========================================="
echo " FASE 1: Infraestructura (Terraform)"
echo "=========================================="

terraform -chdir=terraform init -upgrade
terraform -chdir=terraform apply -auto-approve

# Leer los outputs que necesitamos en las fases siguientes.
# Se resuelven en tiempo de ejecución: no hay valores hardcodeados.
ACR_LOGIN=$(terraform -chdir=terraform output -raw acr_login_server)
AKS_RG=$(terraform -chdir=terraform output -raw resource_group_name)
AKS_NAME=$(terraform -chdir=terraform output -raw aks_cluster_name)

echo ">>> ACR:     $ACR_LOGIN"
echo ">>> AKS RG:  $AKS_RG"
echo ">>> AKS:     $AKS_NAME"
echo ">>> Hosts.ini y group_vars generados en ansible/"


# =============================================================================
# FASE 2 — Construir y subir imágenes al ACR
# (se implementará en la siguiente fase del ejercicio)
# =============================================================================
echo ""
echo "=========================================="
echo " FASE 2: Imágenes (pendiente)"
echo "=========================================="
# az acr login usa la sesión activa del CLI de Azure, sin necesidad de
# usuario/contraseña explícitos. El nombre del ACR se extrae del login server
# eliminando el sufijo ".azurecr.io" con la sustitución ${VAR%%.*}.
az acr login --name "${ACR_LOGIN%%.*}"

docker build --platform linux/amd64 -t "$ACR_LOGIN/app-web:casopractico2" app-web/
docker push "$ACR_LOGIN/app-web:casopractico2"

# TODO: descomentar cuando esté lista app-k8s/
# docker build --platform linux/amd64 -t "$ACR_LOGIN/app-k8s:casopractico2" app-k8s/
# docker push "$ACR_LOGIN/app-k8s:casopractico2"


# =============================================================================
# FASE 3 — App en VM con Podman (Ansible)
# (se implementará cuando esté el playbook_podman.yml)
# =============================================================================
echo ""
echo "=========================================="
echo " FASE 3: App Podman en VM (pendiente)"
echo "=========================================="
ansible-playbook ansible/playbook_podman.yml


# =============================================================================
# FASE 4 — App en AKS con almacenamiento persistente (Ansible)
# (se implementará cuando esté el playbook_k8s.yml)
# =============================================================================
echo ""
echo "=========================================="
echo " FASE 4: App en AKS (pendiente)"
echo "=========================================="
# TODO: implementar cuando esté ansible/playbook_k8s.yml
#
# az aks get-credentials -g "$AKS_RG" -n "$AKS_NAME" --overwrite-existing
# ansible-playbook ansible/playbook_k8s.yml -e acr_login="$ACR_LOGIN"


# =============================================================================
# RESUMEN FINAL — URLs de acceso a las aplicaciones desplegadas
# =============================================================================

VM_IP=$(terraform -chdir=terraform output -raw vm_public_ip)

# La IP externa del Service de AKS la obtiene kubectl una vez desplegado.
# Mientras la fase 4 esté pendiente, este valor será "<pendiente>".
AKS_IP=$(kubectl get svc cp2-todolist-svc --output jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "<pendiente — ejecutar fase 4>")

echo ""
echo "=============================================="
echo "  DESPLIEGUE COMPLETADO"
echo "=============================================="
echo ""
echo "  App web (VM + Podman):"
echo "    URL:      https://$VM_IP"
echo "    Usuario:  alumno"
echo "    Password: unir2026"
echo ""
echo "  Todo List (AKS):"
echo "    URL:      http://$AKS_IP"
echo ""
echo "  Para destruir toda la infraestructura:"
echo "    ./deploy.sh destroy"
echo "=============================================="
