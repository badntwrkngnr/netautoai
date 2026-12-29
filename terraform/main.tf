# Download a Debian 13 LXC template to storage that supports container templates.
resource "proxmox_download_file" "debian_13_lxc_template" {
  content_type = "vztmpl"
  datastore_id = var.template_datastore_id
  node_name    = var.proxmox_node

  url       = "https://download.proxmox.com/images/system/debian-13-standard_13.6-1_amd64.tar.zst"
  file_name = "debian-13-standard_13.6-1_amd64.tar.zst"

  overwrite = false
}

module "manager_lxc" {
  source = "./modules/proxmox_lxc"

  vm_name          = var.vm_name
  vm_id            = var.vm_id
  node_name        = var.proxmox_node
  datastore_id     = var.datastore_id
  template_file_id = proxmox_download_file.debian_13_lxc_template.id

  cores     = var.vm_cores
  memory    = var.vm_memory
  swap      = var.vm_swap
  disk_size = var.vm_disk_size

  bridge  = var.network_bridge
  vlan_id = var.vlan_id

  ci_password = var.ci_password
  ci_ssh_keys = var.ssh_public_keys
  ip_address  = var.vm_ip_address
  ip_gateway  = var.vm_ip_gateway
  dns_servers = var.dns_servers

  unprivileged = false
  kvm_enabled  = false
  kmsg_enabled = true

  tags = ["opentofu", "lxc", "manager-node"]
}

module "netops_lxc" {
  source = "./modules/proxmox_lxc"

  vm_name          = var.netops_vm_name
  vm_id            = var.netops_vm_id
  node_name        = var.proxmox_node
  datastore_id     = var.datastore_id
  template_file_id = proxmox_download_file.debian_13_lxc_template.id

  cores     = var.netops_vm_cores
  memory    = var.netops_vm_memory
  swap      = var.netops_vm_swap
  disk_size = var.netops_vm_disk_size

  bridge  = var.network_bridge
  vlan_id = var.vlan_id

  ci_password = var.ci_password
  ci_ssh_keys = var.ssh_public_keys
  ip_address  = var.netops_vm_ip_address
  ip_gateway  = var.netops_vm_ip_gateway
  dns_servers = var.dns_servers

  unprivileged = false
  kvm_enabled  = false
  kmsg_enabled = false

  tags = ["opentofu", "lxc", "netops"]
}
