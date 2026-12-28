variable "vm_name" {
  type = string
}

variable "vm_id" {
  type = number
}

variable "node_name" {
  type = string
}

variable "datastore_id" {
  type = string
}

variable "template_file_id" {
  type = string
}

variable "cores" {
  type = number
}

variable "memory" {
  type = number
}

variable "swap" {
  type = number
}

variable "disk_size" {
  type = number
}

variable "bridge" {
  type = string
}

variable "vlan_id" {
  type    = number
  default = null
}

variable "ip_address" {
  type = string
}

variable "ip_gateway" {
  type    = string
  default = null
}

variable "dns_servers" {
  type    = list(string)
  default = []
}

variable "ci_password" {
  type      = string
  sensitive = true
  default   = null
}

variable "ci_ssh_keys" {
  type = list(string)
}

variable "unprivileged" {
  type    = bool
  default = false
}

variable "kvm_enabled" {
  type    = bool
  default = false
}

variable "kmsg_enabled" {
  type    = bool
  default = false
}

variable "tags" {
  type    = list(string)
  default = []
}

variable "started" {
  description = "Whether to start the LXC container."
  type        = bool
  default     = false
}
