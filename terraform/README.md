# Terraform/OpenTofu - Proxmox LXC containers

Provisions two Debian 13 LXC containers on Proxmox VE with the
[bpg/proxmox](https://registry.terraform.io/providers/bpg/proxmox/latest)
provider:

- `netautoai` runs k3s and the manager services.
- `netautoai-lab` runs Docker and Containerlab, with `/dev/kvm` passed through
  for the IOL nodes.

The configuration requires `bpg/proxmox` `~> 0.113.1` for the LXC device
passthrough resource options.

## One-time Proxmox setup

**1. Create an API token**

The provider needs a `root@pam` API token to configure `keyctl` and device
passthrough on the containers:

```bash
pveum user token add root@pam tofu-lxc --privsep 0
```

The command prints the token secret once. Set `proxmox_api_token` to
`root@pam!tofu-lxc=<secret>`. If the token currently in use was created with
privilege separation enabled, create a new token with `--privsep 0`; the LXC
feature flags and KVM device passthrough require the full `root@pam` identity.
This token has broad privileges; protect it like a root credential.

**2. Configure storage**

- `datastore_id` is the storage for the two LXC root filesystems. It must
  support container root directories (for example, `local-lvm`).
- `template_datastore_id` is the storage for the downloaded `vztmpl` file. It
  must have **Container template** content enabled (usually `local`).

**3. Enable KVM on the Proxmox host**

Enable Intel VT-x or AMD-V in the host firmware and ensure `/dev/kvm` exists
on the Proxmox node. The lab container is privileged and receives this device
through Proxmox's device passthrough setting.

**4. SSH access for the provider**

The provider uses SSH for some node-level operations. The machine running
`tofu apply` must be able to SSH to the Proxmox node as `root` (the default
`proxmox_ssh_username`), or the SSH block in `providers.tf` must be adjusted.

## Usage

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with the endpoint, API token, node, SSH credentials,
# network addresses, and public keys.

tofu init
tofu plan
tofu apply
```

On first apply, OpenTofu downloads the Debian 13 LXC template and creates the
two containers. Both use `nesting` and `keyctl`; the lab container additionally
gets `/dev/kvm`. The default rootfs size and memory limit are 30 GB and 6 GB
per container. Adjust the existing `vm_*` and `lab_vm_*` variables in
`terraform.tfvars` as needed; the `vm_*` names remain for compatibility.
`ci_user` is also retained for older tfvars files but no longer changes the
login account: the supplied SSH keys are installed for `root`.

## Getting addresses for Ansible

```bash
tofu output manager_vm_ipv4_addresses
tofu output lab_vm_ipv4_addresses
```

The outputs are maps keyed by interface name (`eth0`). Use the LAN addresses
for the first Ansible run, before the containers have joined Tailscale. The
inventory is configured to connect as `root`, since Proxmox LXC initialization
installs the supplied SSH keys for that account.

## Migration and limitations

LXC containers cannot be converted from QEMU VMs in place. Back up persistent
application and lab data, make sure the CT IDs are free, and review the plan
before applying. Existing VM disks and data are not migrated automatically.

An LXC root filesystem still lives on the Proxmox storage selected by
`datastore_id`; LXC removes the guest kernel and QEMU disk layer, but does not
remove the physical storage's I/O limits. Actual disk use and performance
depend on the selected backend and workload.

Both containers are configured as privileged because this setup needs nested
container runtimes and `keyctl`; the lab also needs KVM device access. A
privileged container has a larger host security impact than an unprivileged
one, so keep the Proxmox host and container access restricted.
