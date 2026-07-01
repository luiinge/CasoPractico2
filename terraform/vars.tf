# =============================================================================
# vars.tf — Variables de configuración
#
# Las variables permiten parametrizar el código: en lugar de escribir valores
# fijos (como el nombre del grupo de recursos) directamente en el código,
# los ponemos aquí. Así es fácil cambiar la configuración sin tocar el código.
#
# Estructura de cada variable:
#   description = explicación de para qué sirve
#   type        = tipo de dato (string, number, bool, list...)
#   default     = valor por defecto si no se especifica otro
# =============================================================================

variable "subscription_id" {
  description = "ID de suscripción Azure. Si está vacío, Terraform usa la variable de entorno ARM_SUBSCRIPTION_ID (configurada en env.sh)."
  type        = string
  default     = ""
}

variable "location" {
  description = "Región de Azure donde se crearán todos los recursos. Las regiones disponibles en la cuenta de estudiante son: spaincentral, francecentral, polandcentral, italynorth, germanywestcentral."
  type        = string
  default     = "spaincentral"
}

variable "resource_group_name" {
  description = "Nombre del grupo de recursos (la 'carpeta' en Azure que contiene todo)."
  type        = string
  default     = "rg-casopractico2"
}

variable "acr_name" {
  description = "Nombre del Azure Container Registry. IMPORTANTE: debe ser único a nivel mundial en Azure (como un nombre de dominio). Solo puede contener minúsculas y números."
  type        = string
  default     = "cp2luisacr"
}

variable "vm_admin_username" {
  description = "Nombre del usuario administrador de la VM Linux. Este usuario existirá en la VM y es el que Ansible usará para conectarse por SSH."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Ruta a la clave pública SSH en tu máquina local. Esta clave se instala en la VM para que puedas conectarte sin contraseña. Generada con: ssh-keygen -t rsa -b 4096 -f ~/.ssh/casopractico2"
  type        = string
  default     = "~/.ssh/casopractico2.pub"
}

variable "aks_cluster_name" {
  description = "Nombre del cluster de Kubernetes gestionado (AKS = Azure Kubernetes Service)."
  type        = string
  default     = "aks-casopractico2"
}

variable "aks_node_vm_size" {
  description = "Tamaño de la máquina virtual que usará cada nodo del cluster AKS. Standard_B2s_v2 = 2 CPUs, 4GB RAM (Standard_B2s no está permitido en spaincentral)."
  type        = string
  default     = "Standard_B2s_v2"
}
