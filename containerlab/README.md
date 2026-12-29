# Containerlab (`netautoai-lab`)

This directory holds the generated Containerlab topology (`netautoai-lab.clab.yml`) and Ansible inventory (`generated-inventory/`), both ignored by git and produced from NetBox by `ansible/deploy_containerlab.yml`.

## Architecture & networking

- **Host:** Proxmox LXC `netautoai-lab` (CT `9101`, privileged, `/dev/kvm` and `/dev/net/tun` passed through), provisioned by `terraform/lab.tf`.
- **Runtime:** Docker Engine + Containerlab (`clab_version` in `ansible/group_vars/lab/vars.yml`, currently `0.68.0`), running Cisco IOL nodes.
- **Management network:** `172.20.20.0/24` (`clab_mgmt_subnet` in `ansible/group_vars/all/vars.yml`, must match `MGMT_SUBNET` in `scripts/netbox_to_containerlab.py`).
- **Routing from `netautoai` (manager LXC):**
  - `ansible/roles/common` installs a persistent static route (`172.20.20.0/24 via 192.168.100.251`) via `/etc/rc.local` and `FORWARD`/`MASQUERADE` rules for k3s pods (`10.42.0.0/16` → `172.16.0.0/12`).
  - `ansible/roles/containerlab` installs `clab-docker-user.service` (`/usr/local/sbin/clab-docker-user.sh`) on `netautoai-lab` to allow routed traffic between `clab_allowed_sources` (in `ansible/group_vars/lab/vars.yml`) and `clab_mgmt_subnet` through Docker's `DOCKER-USER` chain.

## 1. Bootstrap the lab LXC

After provisioning `netautoai-lab` with OpenTofu (`terraform/lab.tf`) and setting `proxmox-node` / `lab-node` in `ansible/inventory/hosts.yml`:

```bash
ansible-playbook -i ansible/inventory/hosts.yml ansible/site_lab.yml --ask-vault-pass
```

This runs the `lab_base`, `docker`, `tailscale`, and `containerlab` roles on `netautoai-lab`.

## 2. Build Cisco IOL images locally (`vrnetlab`)

Cisco IOL binaries cannot be redistributed on public registries. Build the images locally on `netautoai-lab` using [hellt/vrnetlab](https://github.com/hellt/vrnetlab) and tag them to match `clab_required_images` in `ansible/group_vars/lab/vars.yml` (and `IMAGE_L3` / `IMAGE_L2` in `scripts/netbox_to_containerlab.py`):

- `vrnetlab/cisco_iol:17.12.01` (L3 IOL)
- `vrnetlab/cisco_iol:l2-17.12.01` (L2 IOL)

`ansible/deploy_containerlab.yml` checks for both images with `docker image inspect` before deploying and fails early if either is missing.

## 3. Tag devices in NetBox

`scripts/netbox_to_containerlab.py` queries NetBox (`http://netautoai:8081`) using `netbox_superuser_api_token` from Ansible Vault:

- Only devices tagged `containerlab` and point-to-point cables connecting two tagged devices are included.
- Device roles mapped to L2 (`kind: cisco_iol`, `type: l2`): `site-core-switch`, `site-access-switch` (`L2_ROLE_SLUGS` in `scripts/netbox_to_containerlab.py`).
- All other tagged roles default to L3 (`kind: cisco_iol`).

You can also test topology generation standalone:

```bash
NETBOX_URL=http://netautoai:8081 NETBOX_TOKEN=<token> \
  python3 scripts/netbox_to_containerlab.py --tag containerlab \
  --output containerlab/netautoai-lab.clab.yml
```

## 4. Deploy the topology

```bash
ansible-playbook -i ansible/inventory/hosts.yml ansible/deploy_containerlab.yml --ask-vault-pass
```

What this playbook does:

1. Installs `pynetbox` and `pyyaml` locally if needed and regenerates `containerlab/netautoai-lab.clab.yml` from NetBox.
2. Verifies the required `vrnetlab/cisco_iol` images exist on `netautoai-lab`.
3. Copies the topology to `/opt/containerlab/netautoai-lab/netautoai-lab.clab.yml` and runs `containerlab deploy --reconfigure`.
4. Displays `containerlab inspect --name netautoai-lab` output.
5. Fetches the generated Ansible inventory to `containerlab/generated-inventory/lab-node-inventory.yml`.

> **Note:** `containerlab deploy --reconfigure` tears down and rebuilds the lab nodes. Any runtime device configuration pushed via Ansible/Nornir must be re-applied afterwards.
