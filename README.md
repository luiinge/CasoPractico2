# Caso Práctico 2 — Despliegue automatizado en Azure

Infraestructura y aplicaciones desplegadas automáticamente en Azure con Terraform y Ansible:
ACR privado, VM Linux con contenedor Podman (HTTPS + autenticación), y cluster AKS con
almacenamiento persistente.

## Requisitos previos

- [Azure CLI](https://learn.microsoft.com/es-es/cli/azure/install-azure-cli)
- [Terraform >= 1.9.0](https://developer.hashicorp.com/terraform/install)
- [Ansible >= 2.12](https://docs.ansible.com/ansible/latest/installation_guide/) con colecciones `containers.podman` y `kubernetes.core`
- [Docker](https://docs.docker.com/engine/install/) o Podman
- [kubectl](https://kubernetes.io/docs/tasks/tools/)

## Preparación (solo la primera vez)

Autenticarse en Azure:

```bash
az login
```

Generar el par de claves SSH para acceso a la VM. Terraform instala la clave pública
en la VM durante su creación, y Ansible usa la clave privada para conectarse por SSH
y configurarla. Sin este paso, `terraform apply` fallará al intentar leer la clave pública.

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/casopractico2 -N ""
```

Instalar las colecciones de Ansible y la librería Python `kubernetes`:

```bash
ansible-galaxy collection install containers.podman kubernetes.core
pip install kubernetes
```

> **Importante:** la librería `kubernetes` se instala en tu máquina local, no en el pod.
> El playbook de AKS corre en `localhost` y habla con la API del clúster usando el kubeconfig
> que genera `az aks get-credentials`. Sin esta librería, el playbook falla al crear el PVC.

## Despliegue

```bash
./deploy.sh
```

## Destruir la infraestructura

```bash
./deploy.sh destroy
```

## Licencia

MIT License — ver [LICENSE](LICENSE).
