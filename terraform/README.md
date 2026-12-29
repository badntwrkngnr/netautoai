# Terraform/OpenTofu - Proxmox LXC containers

Provisions three Debian 13 LXC containers on Proxmox VE with the
[bpg/proxmox](https://registry.terraform.io/providers/bpg/proxmox/latest)
provider:

- `netautoai` runs k3s and the manager services.
- `netautoai-lab` runs Docker and Containerlab, with `/dev/kvm` passed through
  for the IOL nodes.
- `netops` runs the NetOps network automation platform (see [`docs/netops.md`](../docs/netops.md)).

The configuration requires `bpg/proxmox` `~> 0.113.1` for the LXC device
passthrough resource options.

## One-time Proxmox setup

**1. Configure Proxmox root authentication**

Proxmox rejects LXC feature-flag changes through API-token authentication,
including tokens owned by `root@pam`. This provider configuration therefore
uses the `root@pam` username/password for both the API and SSH:

Set `proxmox_api_username` to `root@pam` and `proxmox_ssh_password` to the
Proxmox root password in the untracked `terraform.tfvars` file. This is a
high-privilege credential; protect it and never commit it. The old
`proxmox_api_token` variable is accepted only for compatibility and is ignored.

**2. Configure storage**

- `datastore_id` is the storage for the two LXC root filesystems. It must
  support container root directories (for example, `local-lvm`).
- `template_datastore_id` is the storage for the downloaded `vztmpl` file. It
  must have **Container template** content enabled (usually `local`).

**3. Enable KMSG, TUN, and KVM on the Proxmox host**

Ensure `/dev/kmsg` and `/dev/net/tun` exist on the Proxmox node. The manager
receives `/dev/kmsg` for the k3s kubelet and both containers receive
`/dev/net/tun` so `tailscaled` can create its tunnel interface. If TUN is
missing, load the `tun` module on the Proxmox host (not inside the LXC). For
Cisco IOL, also enable Intel VT-x or AMD-V in firmware and ensure `/dev/kvm`
exists; only the privileged lab container receives that device.

Kernel-wide sysctls cannot be changed from inside an LXC. Configure these on
the Proxmox host so the k3s kubelet can start and Containerlab can use higher
inotify limits. These settings affect the Proxmox host and all its containers.
In particular, `kernel.panic_on_oops=1` can panic and reboot the host after a
kernel oops. The Ansible `proxmox_k3s_host` role applies these settings when
you run `ansible/site.yml`; configure the Proxmox SSH target in
`ansible/inventory/hosts.yml` first. The commands below are the manual
equivalent.

```bash
modprobe br_netfilter
printf 'br_netfilter\n' >/etc/modules-load.d/99-netautoai.conf

cat >/etc/sysctl.d/99-netautoai.conf <<'EOF'
vm.overcommit_memory=1
vm.panic_on_oom=0
kernel.panic=10
kernel.panic_on_oops=1
net.netfilter.nf_conntrack_max=131072
fs.inotify.max_user_instances=4096
fs.inotify.max_user_watches=524288
fs.inotify.max_queued_events=524288
EOF
sysctl --system
```

**4. SSH access for the provider**

The provider uses SSH for some node-level operations. The machine running
`tofu apply` must be able to SSH to the Proxmox node as `root` (the default
`proxmox_ssh_username`), or the SSH block in `providers.tf` must be adjusted.

## Usage

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with the endpoint, root password, node, network
# addresses, and public keys.

tofu init
tofu plan
tofu apply
```

On first apply, OpenTofu downloads the Debian 13 LXC template and creates the
three containers. All use `nesting`, `keyctl`, and `/dev/net/tun`; the manager
also gets `/dev/kmsg`, and the lab gets `/dev/kvm`. The default rootfs size and
memory limit are 30 GB / 6 GB for `netautoai` and `netautoai-lab`, and
20 GB / 4 GB for `netops`. Adjust the `vm_*`, `lab_vm_*`, and `netops_vm_*`
variables in `terraform.tfvars` as needed; the `vm_*` names remain for
compatibility.
`ci_user` is also retained for older tfvars files but no longer changes the
login account: the supplied SSH keys are installed for `root`.

## Getting addresses for Ansible

```bash
tofu output manager_vm_ipv4_addresses
tofu output lab_vm_ipv4_addresses
tofu output netops_vm_ipv4_addresses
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
