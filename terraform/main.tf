# =============================================================================
# main.tf — Punto de entrada de Terraform
#
# Este fichero hace tres cosas:
#   1. Declara qué versión mínima de Terraform se necesita.
#   2. Declara los "providers" (plugins) que vamos a usar. En nuestro caso,
#      el provider de Azure (azurerm) que le enseña a Terraform a hablar con Azure.
#   3. Crea el Resource Group (grupo de recursos) en Azure, que es el
#      "contenedor" donde vivirán todos los demás recursos (VM, ACR, AKS...).
# =============================================================================

terraform {
  # Versión mínima de Terraform necesaria para este código.
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"  # cualquier versión 4.x, pero no la 5.x
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"  # necesario para generar hosts.ini y group_vars automáticamente
    }
  }
}

# Configuración del provider de Azure.
# "features {}" es obligatorio aunque esté vacío (requisito del provider azurerm).
# subscription_id: si la variable está vacía, Terraform usará la variable de entorno
# ARM_SUBSCRIPTION_ID que configuramos en env.sh.
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id != "" ? var.subscription_id : null
}

# El Resource Group es como una carpeta en Azure.
# Todos los recursos que creemos (VM, ACR, AKS) van dentro de esta "carpeta".
# Así es fácil borrar todo de golpe al final: borramos el grupo y desaparece todo.
resource "azurerm_resource_group" "rg" {
  name     = var.resource_group_name  # nombre definido en vars.tf
  location = var.location             # región Azure (swedencentral)

  tags = {
    environment = "casopractico2"
  }
}
