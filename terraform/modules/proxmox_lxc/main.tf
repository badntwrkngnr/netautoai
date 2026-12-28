resource "proxmox_virtual_environment_container" "container" {
  description  = "Managed by OpenTofu"
  node_name    = var.node_name
  vm_id        = var.vm_id
  unprivileged = var.unprivileged
  tags         = var.tags
  started      = var.started

  cpu {
    cores = var.cores
  }

  memory {
    dedicated = var.memory
    swap      = var.swap
  }

  disk {
    datastore_id = var.datastore_id
    size         = var.disk_size
  }

  operating_system {
    template_file_id = var.template_file_id
    type             = "debian"
  }

  network_interface {
    name    = "eth0"
    bridge  = var.bridge
    vlan_id = var.vlan_id
  }

  initialization {
    hostname = var.vm_name

    ip_config {
      ipv4 {
        address = var.ip_address
        gateway = var.ip_gateway
      }
    }

    dns {
      servers = var.dns_servers
    }

    user_account {
      password = var.ci_password
      keys     = var.ci_ssh_keys
    }
  }

  features {
    nesting = true
    keyctl  = true
  }

  dynamic "device_passthrough" {
    for_each = concat(
      var.kvm_enabled ? ["/dev/kvm"] : [],
      ["/dev/net/tun"],
      var.kmsg_enabled ? ["/dev/kmsg"] : [],
    )

    content {
      path = device_passthrough.value
    }
  }

  wait_for_ip {
    ipv4 = true
  }
}
