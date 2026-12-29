# --- Proxmox connection ---

variable "proxmox_endpoint" {
  description = "Proxmox VE API endpoint, e.g. https://homelab:8006/"
  type        = string
  validation {
    condition     = can(regex("^https://", var.proxmox_endpoint))
    error_message = "proxmox_endpoint must be a valid HTTPS URL (e.g. https://homelab:8006/)."
  }
}

variable "proxmox_api_token" {
  description = "Legacy input retained for existing tfvars; API tokens cannot configure the LXC features used here"
  type        = string
  sensitive   = true
  default     = null
}

variable "proxmox_api_username" {
  description = "Proxmox API username; must be root@pam for LXC feature configuration"
  type        = string
  default     = "root@pam"
}

variable "proxmox_insecure" {
  description = "Skip TLS verification (true for self-signed PVE certs)"
  type        = bool
  default     = true
}

variable "proxmox_ssh_username" {
  description = "SSH username the provider uses for node-level operations"
  type        = string
  default     = "root"
}

variable "proxmox_ssh_password" {
  description = "root@pam password used for Proxmox API and SSH authentication"
  type        = string
  sensitive   = true
}

variable "proxmox_node" {
  description = "Target Proxmox node name, e.g. homelab"
  type        = string
}

# --- Storage / networking ---

variable "datastore_id" {
  description = "Proxmox storage ID for the LXC root filesystems (must support container root directories)"
  type        = string
  default     = "local-lvm"
}

variable "template_datastore_id" {
  description = "Proxmox storage ID for the Debian LXC template (must support container templates)"
  type        = string
  default     = "local"
}

variable "network_bridge" {
  description = "Proxmox network bridge for the LXC network interfaces"
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "VLAN tag for the LXCs' network interfaces, or null for none"
  type        = number
  default     = null
}

# --- Manager LXC sizing ---

variable "vm_name" {
  description = "Hostname of the manager LXC (legacy variable name)"
  type        = string
  default     = "netautoai"
}

variable "vm_id" {
  description = "Proxmox CT ID of the manager LXC (legacy variable name)"
  type        = number
  default     = 9100
}

variable "vm_cores" {
  description = "Number of CPU cores for the manager LXC"
  type        = number
  default     = 4
  validation {
    condition     = var.vm_cores >= 1 && var.vm_cores <= 8
    error_message = "vm_cores must be between 1 and 8."
  }
}

variable "vm_memory" {
  description = "Memory in MB for the manager LXC"
  type        = number
  default     = 6144
  validation {
    condition     = var.vm_memory >= 1024 && var.vm_memory <= 32768
    error_message = "vm_memory must be between 1024 MB (1 GB) and 32768 MB (32 GB)."
  }
}

variable "vm_disk_size" {
  description = "Root filesystem size in GB for the manager LXC"
  type        = number
  default     = 30
  validation {
    condition     = var.vm_disk_size >= 8 && var.vm_disk_size <= 500
    error_message = "vm_disk_size must be between 8 GB and 500 GB."
  }
}

# --- LXC initialization ---

variable "vm_ip_address" {
  description = "Static CIDR (e.g. 192.168.1.50/24) or \"dhcp\" for the manager LXC"
  type        = string
  default     = "dhcp"
  validation {
    condition     = var.vm_ip_address == "dhcp" || can(cidrhost(var.vm_ip_address, 0))
    error_message = "vm_ip_address must be a valid CIDR (e.g. 192.168.1.50/24) or the literal string 'dhcp'."
  }
}

variable "vm_ip_gateway" {
  description = "Gateway IP, required only when vm_ip_address is static"
  type        = string
  default     = null
  validation {
    condition     = var.vm_ip_gateway == null || can(regex("^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$", var.vm_ip_gateway))
    error_message = "vm_ip_gateway must be a valid IPv4 address or null."
  }
}

variable "dns_servers" {
  description = "DNS servers for the LXCs"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}

variable "ci_user" {
  description = "Legacy input retained for existing tfvars; ignored because LXC initialization configures root"
  type        = string
  default     = "debian"
}

variable "ci_password" {
  description = "Password assigned to the LXC root account"
  type        = string
  sensitive   = true
  default     = null
}

variable "ssh_public_keys" {
  description = "SSH public keys authorized for the LXC root account"
  type        = list(string)
}

variable "vm_swap" {
  description = "Swap size in MB for the manager LXC"
  type        = number
  default     = 512
}

# --- NetOps LXC sizing & networking ---

variable "netops_vm_name" {
  description = "Hostname of the NetOps LXC"
  type        = string
  default     = "netops"
}

variable "netops_vm_id" {
  description = "Proxmox CT ID of the NetOps LXC"
  type        = number
  default     = 9102
}

variable "netops_vm_cores" {
  description = "Number of CPU cores for the NetOps LXC"
  type        = number
  default     = 2
  validation {
    condition     = var.netops_vm_cores >= 1 && var.netops_vm_cores <= 16
    error_message = "netops_vm_cores must be between 1 and 16."
  }
}

variable "netops_vm_memory" {
  description = "Memory in MB for the NetOps LXC"
  type        = number
  default     = 4096
  validation {
    condition     = var.netops_vm_memory >= 1024 && var.netops_vm_memory <= 32768
    error_message = "netops_vm_memory must be between 1024 MB (1 GB) and 32768 MB (32 GB)."
  }
}

variable "netops_vm_swap" {
  description = "Swap size in MB for the NetOps LXC"
  type        = number
  default     = 512
}

variable "netops_vm_disk_size" {
  description = "Root filesystem size in GB for the NetOps LXC"
  type        = number
  default     = 20
  validation {
    condition     = var.netops_vm_disk_size >= 8 && var.netops_vm_disk_size <= 500
    error_message = "netops_vm_disk_size must be between 8 GB and 500 GB."
  }
}

variable "netops_vm_ip_address" {
  description = "Static CIDR (e.g. 192.168.100.250/24) or \"dhcp\" for the NetOps LXC"
  type        = string
  default     = "dhcp"
  validation {
    condition     = var.netops_vm_ip_address == "dhcp" || can(cidrhost(var.netops_vm_ip_address, 0))
    error_message = "netops_vm_ip_address must be a valid CIDR (e.g. 192.168.100.250/24) or the literal string 'dhcp'."
  }
}

variable "netops_vm_ip_gateway" {
  description = "Gateway IP, required only when netops_vm_ip_address is static"
  type        = string
  default     = null
  validation {
    condition     = var.netops_vm_ip_gateway == null || can(regex("^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$", var.netops_vm_ip_gateway))
    error_message = "netops_vm_ip_gateway must be a valid IPv4 address or null."
  }
}
