variable "lab_vm_name" {
  description = "Hostname of the containerlab LXC"
  type        = string
  default     = "netautoai-lab"
}

variable "lab_vm_id" {
  description = "Proxmox CT ID for the containerlab LXC"
  type        = number
  default     = 9101
}

variable "lab_vm_cores" {
  description = "Number of CPU cores for the lab LXC"
  type        = number
  default     = 4
  validation {
    condition     = var.lab_vm_cores >= 1 && var.lab_vm_cores <= 32
    error_message = "lab_vm_cores must be between 1 and 32."
  }
}

variable "lab_vm_memory" {
  description = "Memory in MB for the lab LXC"
  type        = number
  default     = 6144
  validation {
    condition     = var.lab_vm_memory >= 2048 && var.lab_vm_memory <= 131072
    error_message = "lab_vm_memory must be between 2048 MB and 131072 MB."
  }
}

variable "lab_vm_swap" {
  description = "Swap size in MB for the lab LXC"
  type        = number
  default     = 512
}

variable "lab_vm_disk_size" {
  description = "Root filesystem size in GB for the lab LXC (IOL images + Docker layers)"
  type        = number
  default     = 30
  validation {
    condition     = var.lab_vm_disk_size >= 20 && var.lab_vm_disk_size <= 500
    error_message = "lab_vm_disk_size must be between 20 GB and 500 GB."
  }
}

variable "lab_vm_ip_address" {
  description = "Static CIDR for the lab LXC (e.g. 192.168.3.60/24). DHCP is not allowed: the manager routes to this address."
  type        = string
  validation {
    condition     = can(cidrhost(var.lab_vm_ip_address, 0))
    error_message = "lab_vm_ip_address must be a valid CIDR (e.g. 192.168.3.60/24)."
  }
}

variable "lab_vm_ip_gateway" {
  description = "Gateway IP for the lab LXC"
  type        = string
  validation {
    condition     = can(regex("^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$", var.lab_vm_ip_gateway))
    error_message = "lab_vm_ip_gateway must be a valid IPv4 address."
  }
}

module "lab_lxc" {
  source = "./modules/proxmox_lxc"

  vm_name          = var.lab_vm_name
  vm_id            = var.lab_vm_id
  node_name        = var.proxmox_node
  datastore_id     = var.datastore_id
  template_file_id = proxmox_download_file.debian_13_lxc_template.id

  cores     = var.lab_vm_cores
  memory    = var.lab_vm_memory
  swap      = var.lab_vm_swap
  disk_size = var.lab_vm_disk_size

  bridge  = var.network_bridge
  vlan_id = var.vlan_id

  ci_password = var.ci_password
  ci_ssh_keys = var.ssh_public_keys
  ip_address  = var.lab_vm_ip_address
  ip_gateway  = var.lab_vm_ip_gateway
  dns_servers = var.dns_servers

  unprivileged = false
  kvm_enabled  = true

  tags = ["opentofu", "lxc", "lab-node", "containerlab"]
}

output "lab_vm_id" {
  description = "Proxmox CT ID of the containerlab LXC"
  value       = module.lab_lxc.vm_id
}

output "lab_vm_ipv4_addresses" {
  description = "IPv4 addresses per network interface for the lab LXC"
  value       = module.lab_lxc.ipv4_addresses
}
