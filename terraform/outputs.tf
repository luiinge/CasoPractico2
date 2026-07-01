# =============================================================================
# outputs.tf — Valores de salida de Terraform
#
# Los outputs son valores que Terraform imprime al terminar el "apply".
# Sirven para dos cosas:
#   1. Informarte de datos que necesitarás después (IPs, contraseñas, etc.)
#   2. Permitir que otros comandos/scripts los lean con:
#      terraform output -raw <nombre>
# =============================================================================

# URL del registro de contenedores. Ejemplo: cp2luisacr.azurecr.io
# La usaremos para hacer login con Podman y para nombrar las imágenes.
output "acr_login_server" {
  description = "URL del ACR para hacer login con Podman."
  value       = azurerm_container_registry.acr.login_server
}

# Usuario administrador del ACR (generado automáticamente por Azure).
output "acr_admin_username" {
  description = "Usuario para autenticarse en el ACR."
  value       = azurerm_container_registry.acr.admin_username
}

# Contraseña del ACR. sensitive = true significa que Terraform no la mostrará
# en los logs de CI/CD, pero sí puedes verla con: terraform output -raw acr_admin_password
output "acr_admin_password" {
  description = "Contraseña para autenticarse en el ACR."
  value       = azurerm_container_registry.acr.admin_password
  sensitive   = true
}

# IP pública de la VM: la necesitarás para:
#   - Conectarte por SSH: ssh azureuser@<esta_ip>
#   - Poner en el inventario de Ansible (fichero hosts)
#   - Acceder al servidor web: https://<esta_ip>
output "vm_public_ip" {
  description = "IP pública de la VM Linux. Úsala en el inventario de Ansible."
  value       = azurerm_public_ip.vm_ip.ip_address
}

# Nombre del cluster AKS. Lo necesitarás para obtener el kubeconfig:
#   az aks get-credentials --resource-group rg-casopractico2 --name <este_valor>
output "aks_cluster_name" {
  description = "Nombre del cluster AKS para usar con az aks get-credentials."
  value       = azurerm_kubernetes_cluster.aks.name
}

# Nombre del resource group: útil para los comandos az aks get-credentials.
output "resource_group_name" {
  description = "Nombre del resource group de Azure."
  value       = azurerm_resource_group.rg.name
}


# =============================================================================
# GENERACIÓN AUTOMÁTICA DE FICHEROS PARA ANSIBLE
#
# En lugar de que el usuario tenga que copiar la IP de la VM y las credenciales
# del ACR a mano en los ficheros de Ansible, Terraform los genera automáticamente
# al terminar el "apply". Así el script deploy.sh puede ejecutar ansible-playbook
# directamente sin ningún paso manual intermedio.
# =============================================================================

# hosts.ini: inventario de Ansible con la IP de la VM.
# Ansible lo lee para saber a qué máquina conectarse por SSH.
# Se escribe en la raíz del proyecto (un nivel por encima de terraform/).
resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../ansible/hosts.ini"
  file_permission = "0644"

  content = <<-EOT
    [podman_vm]
    cp2-vm ansible_host=${azurerm_public_ip.vm_ip.ip_address}

    [podman_vm:vars]
    ansible_user=${var.vm_admin_username}
    ansible_ssh_private_key_file=~/.ssh/casopractico2
    ansible_ssh_common_args='-o StrictHostKeyChecking=no'
  EOT
}

# group_vars/all.yml: variables compartidas entre todos los playbooks de Ansible.
# Contiene las credenciales del ACR para que el playbook de Podman pueda
# hacer login y descargar la imagen. IMPORTANTE: este fichero está en .gitignore
# porque contiene la contraseña del ACR (valor sensible).
resource "local_file" "ansible_group_vars" {
  filename        = "${path.module}/../ansible/group_vars/all.yml"
  file_permission = "0600"  # solo lectura para el propietario (contiene secretos)

  content = <<-EOT
    # Generado automáticamente por Terraform — no editar a mano.
    # Este fichero está en .gitignore porque contiene la contraseña del ACR.
    acr_login_server: "${azurerm_container_registry.acr.login_server}"
    acr_username: "${azurerm_container_registry.acr.admin_username}"
    acr_password: "${azurerm_container_registry.acr.admin_password}"
    image_tag: "casopractico2"
  EOT
}
