# =============================================================================
# recursos.tf — Todos los recursos de Azure (excepto el Resource Group)
#
# Contiene tres bloques principales:
#   1. ACR   — Azure Container Registry (almacén de imágenes Docker/Podman)
#   2. VM    — Máquina virtual Linux con toda la red necesaria
#   3. AKS   — Cluster de Kubernetes gestionado por Azure
# =============================================================================


# =============================================================================
# BLOQUE 1: ACR — Azure Container Registry
#
# El ACR es como DockerHub pero privado y en tu propia cuenta de Azure.
# Aquí subiremos las imágenes de contenedor que luego ejecutarán la VM y el AKS.
# =============================================================================

resource "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  # SKU Basic es suficiente para el caso práctico (el más barato).
  # Alternativas: Standard, Premium (más almacenamiento y funciones avanzadas).
  sku = "Basic"

  # admin_enabled = true habilita un usuario y contraseña para hacer login.
  # Lo necesitamos para que Podman pueda subir imágenes desde nuestra máquina.
  admin_enabled = true

  tags = {
    environment = "casopractico2"
  }
}


# =============================================================================
# BLOQUE 2: VM Linux — Máquina Virtual
#
# Una VM en Azure no se crea sola: necesita toda una infraestructura de red
# alrededor. Hay que crearla en este orden:
#
#   Red virtual (VNet) → Subred → IP pública
#                                      ↓
#   Grupo de seguridad (NSG/firewall) → Interfaz de red (NIC) → VM
#
# El NSG es el firewall: decide qué tráfico puede entrar y salir.
# La NIC es la "tarjeta de red virtual" de la VM.
# =============================================================================

# Red virtual: es la red privada en Azure donde vivirá la VM.
# El bloque 10.0.0.0/16 define el rango de IPs que puede usar esta red.
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-casopractico2"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  address_space       = ["10.0.0.0/16"]
}

# Subred: una partición dentro de la red virtual.
# La VM irá dentro de esta subred (rango 10.0.1.0/24 = hasta 254 IPs).
resource "azurerm_subnet" "subnet" {
  name                 = "subnet-vm"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

# IP pública: dirección IP accesible desde Internet para conectarse a la VM.
# Sin esto, la VM solo sería accesible desde dentro de la red virtual.
resource "azurerm_public_ip" "vm_ip" {
  name                = "pip-vm-casopractico2"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  allocation_method   = "Static"  # la IP no cambia aunque se reinicie la VM
  sku                 = "Standard" # Basic está en proceso de deprecación en Azure;
                                   # Standard es obligatorio para IPs estáticas modernas
}

# Grupo de seguridad de red (NSG): el firewall de la VM.
# Define qué puertos están abiertos al tráfico entrante.
resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-vm-casopractico2"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  # Regla para permitir SSH (puerto 22): necesario para que Ansible se conecte.
  security_rule {
    name                       = "allow-ssh"
    priority                   = 100       # menor número = mayor prioridad
    direction                  = "Inbound" # tráfico entrante
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"       # desde cualquier IP
    destination_address_prefix = "*"
  }

  # Regla para permitir HTTPS (puerto 443): el servidor web irá por aquí.
  security_rule {
    name                       = "allow-https"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Interfaz de red (NIC): la "tarjeta de red virtual" de la VM.
# Conecta la VM con la subred y le asigna la IP pública.
resource "azurerm_network_interface" "nic" {
  name                = "nic-vm-casopractico2"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.vm_ip.id
  }
}

# Asociación NIC ↔ NSG: conecta el firewall a la tarjeta de red.
# Sin esto, el NSG existe pero no protege nada.
resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

# La VM en sí.
resource "azurerm_linux_virtual_machine" "vm" {
  name                = "vm-casopractico2"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  # Standard_B2s_v2 = 2 CPUs, 4 GB RAM. Standard_B1s no tiene capacidad en spaincentral.
  size = "Standard_B2s_v2"

  # El usuario administrador que se creará en la VM.
  admin_username = var.vm_admin_username

  # La NIC que conecta la VM a la red.
  network_interface_ids = [azurerm_network_interface.nic.id]

  # Instalamos la clave pública SSH para que Ansible pueda conectarse.
  # file(pathexpand(...)) lee el fichero .pub de tu máquina local.
  admin_ssh_key {
    username   = var.vm_admin_username
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  # Disco del sistema operativo: HDD estándar (el más barato).
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  # Imagen del sistema operativo: Ubuntu 22.04 LTS (Long Term Support).
  # publisher/offer/sku/version son los "coordenadas" de la imagen en Azure Marketplace.
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
}


# =============================================================================
# BLOQUE 3: AKS — Azure Kubernetes Service
#
# AKS es un cluster de Kubernetes gestionado por Azure: Azure se encarga
# de mantener el plano de control (master nodes) y tú solo pagas los nodos
# worker donde se ejecutan tus contenedores.
#
# También necesitamos dar permiso al AKS para descargar imágenes del ACR
# (por defecto no tiene acceso).
# =============================================================================

resource "azurerm_kubernetes_cluster" "aks" {
  name                = var.aks_cluster_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  # dns_prefix es parte del nombre de dominio del cluster. Debe ser único.
  dns_prefix = "cp2luis"

  default_node_pool {
    name       = "default"
    node_count = 1             # un solo nodo worker (suficiente y barato)
    vm_size    = var.aks_node_vm_size  # Standard_B2s: mínimo recomendado para AKS
  }

  # Identidad: cómo se autentica el cluster ante Azure para gestionar recursos
  # (como escalar nodos o acceder al ACR). SystemAssigned = Azure la gestiona sola.
  identity {
    type = "SystemAssigned"
  }

  # sku_tier = "Free" es obligatorio en cuentas de estudiante: el tier Standard
  # tiene coste adicional y puede agotar los créditos. El tier Free es suficiente
  # para este caso práctico (sin SLA de uptime garantizado, lo cual no nos importa).
  sku_tier = "Free"
}

# Permiso AKS → ACR: le damos al AKS el rol "AcrPull" sobre el ACR.
# Sin esto, cuando el AKS intente descargar la imagen del ACR, recibirá un error
# de "acceso denegado". AcrPull = solo puede descargar imágenes, no subir.
resource "azurerm_role_assignment" "aks_acr_pull" {
  # El "principal" es la identidad del kubelet del AKS, que es quien realmente
  # descarga las imágenes de los nodos. Es distinta de la identidad del cluster.
  principal_id = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id

  # Rol predefinido de Azure que permite descargar imágenes de un ACR.
  role_definition_name = "AcrPull"

  # El recurso sobre el que se aplica el permiso: el ACR.
  scope = azurerm_container_registry.acr.id

  # Azure Active Directory tarda unos segundos en propagar la nueva identidad
  # del kubelet. Sin este flag, Terraform puede fallar con "principal not found"
  # justo después de crear el cluster. Con él, omite esa comprobación previa.
  skip_service_principal_aad_check = true
}
