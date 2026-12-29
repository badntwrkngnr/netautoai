# Homelab Network Automation Manager

A self-hosted Kubernetes platform for a home network automation lab, deployed in a Proxmox LXC running k3s and connected to the rest of the homelab over Tailscale.

This project is part of a personal learning journey into network automation and infrastructure engineering: monitoring, documentation/source-of-truth, and (eventually) automated configuration of lab devices running in [pnetlab](https://pnetlab.com/). It started as a Docker Compose stack and was later migrated to k3s as a hands-on exercise in Kubernetes, Helm, and
declarative infrastructure.

## What it deploys

| Service      | Purpose                                                  | Deployed via              |
|--------------|----------------------------------------------------------|---------------------------|
| **Zabbix**   | SNMP monitoring/data collection from network devices     | Raw k8s manifests         |
| **Grafana**  | Dashboards, using Zabbix as a data source                | Raw k8s manifests         |
| **Netbox**   | DCIM/IPAM — source of truth for network documentation    | Raw k8s manifests         |
| **Infrahub** | Graph-based source of truth, synced from Netbox          | Official Helm chart       |
| **Hermes Agent** | AI agent and dashboard integrated with Infrahub       | Raw k8s manifests         |
| **Traefik**  | Ingress controller, bundled with k3s                     | k3s built-in (customized) |

All application services run as Kubernetes workloads in the `automation` namespace on a single-node k3s cluster, provisioned via Terraform and bootstrapped/deployed via Ansible. Kubernetes manifests include resource requests/limits and health probes to improve stability.

## Architecture

```bash
                 ┌────────────────────────────────────────────┐
                 │         Manager LXC (netautoai, CT 9100)   │
                 │            Proxmox + k3s + Tailscale       │
                 │                                            │
   Tailnet ──────┤   Traefik (k3s built-in ingress)           │
  (MagicDNS)     │   :8080 Grafana | :8081 Netbox | :8082 Zabbix
                 │   :8083 Infrahub | :8084 Hermes Agent      │
                 │   namespace: automation (k3s, single node) │
                 └──────────┬───────────────────────┬─────────┘
                            │                       │
                       tailscale0                LAN route
                            │              (172.20.20.0/24 via .251)
                 ┌──────────┴───────────┐  ┌────────┴──────────────────────┐
                 │  pnetlab subnet(s)   │  │ Lab LXC (netautoai-lab, 9101) │
                 │ (lab devices, SNMP)  │  │ Docker + Containerlab (IOL)   │
                 └──────────────────────┘  └───────────────────────────────┘

                 ┌────────────────────────────────────────────┐
                 │          NetOps LXC (netops, CT 9102)      │
                 │     Debian 13 LXC — see docs/netops.md     │
                 └────────────────────────────────────────────┘
```

In addition to the manager LXC (`netautoai`), OpenTofu provisions two companion LXCs on Proxmox:

- **`netautoai-lab` (`terraform/lab.tf`, CT `9101`)**: runs Docker and Containerlab with Cisco IOL nodes, generated dynamically from NetBox — see [`containerlab/README.md`](containerlab/README.md).
- **`netops` (`terraform/main.tf`, CT `9102`)**: dedicated Debian 13 LXC for the NetOps AI network automation platform — see [`docs/netops.md`](docs/netops.md).

Each service on `netautoai` is reachable on its own static port via Traefik, customized through a `HelmChartConfig` to add entrypoints alongside the default ones k3s ships with. This mirrors the original Docker Compose design (one port per service on a single Tailscale hostname) rather than per-service hostnames, since it was the lower-friction path for a single-node homelab.

Storage is handled by k3s's bundled `local-path` provisioner — every stateful service's data lives in a `PersistentVolumeClaim` backed by a directory on the manager LXC's root filesystem.

## Repository structure

```bash
.
├── ansible/
│   ├── ansible.cfg
│   ├── collections/
│   │   └── requirements.yml
│   ├── inventory/
│   │   └── hosts.yml
│   ├── group_vars/
│   │   ├── all/
│   │   │   ├── vars.yml
│   │   │   ├── vault.yml            # encrypted secrets (gitignored)
│   │   │   └── vault.yml.example
│   │   └── lab/
│   │       └── vars.yml             # Containerlab version, images, allowed sources
│   ├── roles/
│   │   ├── common/                  # base packages, ufw, static route & iptables to lab
│   │   ├── containerlab/            # Containerlab + clab-docker-user systemd service
│   │   ├── docker/                  # Docker Engine for netautoai-lab
│   │   ├── k3s/                     # k3s installation and kubeconfig fetch
│   │   ├── lab_base/                # base packages & ufw for netautoai-lab
│   │   ├── proxmox_k3s_host/        # br_netfilter & sysctls on the Proxmox host
│   │   └── tailscale/               # Tailscale setup and subnet route acceptance
│   ├── templates/
│   │   ├── grafana-secret.yaml.j2
│   │   ├── hermes-secret.yaml.j2
│   │   ├── infrahub-values.yaml.j2
│   │   ├── netbox-secret.yaml.j2
│   │   └── zabbix-secret.yaml.j2
│   ├── requirements.yml
│   ├── site.yml                     # Proxmox host prerequisites + manager LXC bootstrap
│   ├── site_lab.yml                 # netautoai-lab LXC bootstrap (Docker + Containerlab)
│   ├── deploy_k8s.yml               # Kubernetes workloads & Infrahub Helm chart
│   └── deploy_containerlab.yml      # Generate topology from NetBox & deploy Containerlab
├── containerlab/
│   └── README.md                    # Containerlab, vrnetlab IOL images, and topology workflow
├── docs/
│   └── netops.md                    # NetOps LXC installation and integration guide
├── k8s/
│   ├── namespaces.yml
│   ├── traefik/
│   │   └── helmchartconfig.yaml
│   ├── grafana/grafana.yaml
│   ├── zabbix/zabbix.yaml
│   ├── netbox/netbox.yaml
│   ├── hermes/hermes.yaml
│   ├── hermes/ingressroute.yaml
│   └── infrahub/ingressroute.yaml
├── scripts/
│   ├── netbox_to_containerlab.py    # Generates .clab.yml from NetBox devices tagged `containerlab`
│   └── netbox_infrahub_sync.py      # Placeholder (TODO) for NetBox -> Infrahub sync
├── terraform/
│   ├── main.tf                      # Debian 13 template, manager_lxc, netops_lxc
│   ├── lab.tf                       # lab_lxc (netautoai-lab)
│   └── modules/proxmox_lxc/         # Reusable Proxmox LXC module
└── README.md
```

## Prerequisites

- A Proxmox host (`homelab`) able to run the manager and lab LXCs; it must expose `/dev/net/tun` for Tailscale, and the lab host must also expose `/dev/kvm` for Cisco IOL nodes
- [OpenTofu](https://opentofu.org/) and [Ansible](https://docs.ansible.com/) installed on your workstation
- Ansible collections (`ansible.posix`, `community.general`, `kubernetes.core`): `ansible-galaxy collection install -r ansible/collections/requirements.yml`
- [Helm](https://helm.sh/) and `kubectl` installed locally; on Apple Silicon,
  use ARM64 binaries and ensure `/opt/homebrew/bin` precedes `/usr/local/bin`
  in `PATH` to avoid selecting Intel binaries.
- A Tailscale account, with the manager LXC and pnetlab joined to the tailnet
- Pnetlab advertising the lab subnet(s) as Tailscale routes

## Validation

Before running a full build, validate the configuration files:

```bash
# Terraform
cd terraform
tofu validate
tofu fmt -check

# Ansible
cd ansible && \
  ansible-playbook --syntax-check -i inventory/hosts.yml site.yml && \
  ansible-playbook --syntax-check -i inventory/hosts.yml site_lab.yml && \
  ansible-playbook --syntax-check -i inventory/hosts.yml deploy_k8s.yml && \
  ansible-playbook --syntax-check -i inventory/hosts.yml deploy_containerlab.yml
```

## Setup

### 1. **Provision the LXCs**

```bash
   cd terraform
   cp terraform.tfvars.example terraform.tfvars   # edit with real values
   tofu init
   tofu apply
```

`terraform.tfvars` is excluded from git tracking (see `.gitignore`) to prevent committing secrets. Sensitive variables such as `proxmox_ssh_password` and `ci_password` are marked `sensitive = true` in `terraform/variables.tf` so they are redacted from plan and apply output.

See [`terraform/README.md`](terraform/README.md) for Proxmox-side prerequisites. Note the IP from `tofu output manager_vm_ipv4_addresses` for the first Ansible run.

### 2. **Configure inventory**

   Edit `ansible/inventory/hosts.yml`. Set `proxmox-node.ansible_host` to the Proxmox SSH hostname or IP reachable from Ansible (the example uses `homelab`). Use the LXCs' LAN IPs for the *first* run (Tailscale hasn't joined yet); switch to their MagicDNS hostnames for subsequent runs. LXC initialization installs the SSH keys for `root`, which is the configured Ansible user.

### 3. **Set up secrets**

```bash
   cp ansible/group_vars/all/vault.yml.example ansible/group_vars/all/vault.yml
   # fill in real values, then:
   ansible-vault encrypt ansible/group_vars/all/vault.yml
```

Required variables:

- `tailscale_authkey`
- `grafana_admin_password`
- `zabbix_db_password`
- `netbox_superuser_password`
- `netbox_superuser_api_token` (also used by `deploy_containerlab.yml` / `scripts/netbox_to_containerlab.py`)
- `netbox_db_password`
- `netbox_secret_key`
- `netbox_redis_password`
- `infrahub_db_password`
- `infrahub_security_secret_key`
- `infrahub_admin_token`
- `infrahub_agent_token`
- `infrahub_neo4j_password`
- `infrahub_rabbitmq_password`
- `hermes_api_server_key`
- `hermes_dashboard_username`
- `hermes_dashboard_password`
- `hermes_dashboard_secret`

At least one LLM provider key is needed for Hermes to make model requests:
`hermes_openrouter_api_key`,
`hermes_anthropic_api_key`, or `hermes_openai_api_key`. These can be left empty
if you only want to deploy the service without model access.

Generate UUID-style tokens with: `python3 -c "import uuid; print(uuid.uuid4())"`

### 4. **Configure Proxmox and bootstrap the manager LXC**

The first play configures `br_netfilter` and the host-wide kernel settings
required by k3s and Containerlab on the Proxmox node. Review the host-impact
warning in [`terraform/README.md`](terraform/README.md) before running it. The
next play installs Tailscale and k3s in the manager LXC:

```bash
   ansible-playbook -i ansible/inventory/hosts.yml ansible/site.yml --ask-vault-pass
```

Verify with `KUBECONFIG=ansible/.kube/manager-node-k3s.yaml kubectl get nodes` — should show the node `Ready`.

### 5. **Deploy the workloads**

```bash
   ansible-playbook -i ansible/inventory/hosts.yml ansible/deploy_k8s.yml --ask-vault-pass
```

This applies the namespace, Traefik customization, all per-service manifests (including Hermes Agent and its dashboard route), and installs Infrahub via its official Helm chart. Hermes reads its API and dashboard credentials from Ansible Vault and uses `infrahub_admin_token` to connect to Infrahub.

Raw Kubernetes manifests are applied declaratively so removed fields are reconciled on later runs. Rendered Secret resources are updated separately to avoid storing their values in apply annotations.

### 6. **Approve pnetlab's subnet routes**

In the Tailscale admin console, approve the route(s) advertised by `pnetlab`.

### 7. **Bootstrap and deploy Containerlab (`netautoai-lab`)**

Bootstrap Docker, Tailscale, Containerlab, and `DOCKER-USER` firewall rules on `netautoai-lab`:

```bash
ansible-playbook -i ansible/inventory/hosts.yml ansible/site_lab.yml --ask-vault-pass
```

After building the local Cisco IOL images (`vrnetlab`) and tagging devices with `containerlab` in NetBox, generate and deploy the topology:

```bash
ansible-playbook -i ansible/inventory/hosts.yml ansible/deploy_containerlab.yml --ask-vault-pass
```

See [`containerlab/README.md`](containerlab/README.md) for the full workflow, image tags, and routing details.

### 8. **Install NetOps (`netops` LXC)**

See [`docs/netops.md`](docs/netops.md) for preparing the `netops` LXC, running the NetOps installer, integrating with Tailscale/Containerlab, and optionally decommissioning Hermes Agent.

## Scripts

- `scripts/netbox_to_containerlab.py`: queries NetBox for devices tagged `containerlab` (and cables between them) and generates `containerlab/netautoai-lab.clab.yml`. Invoked automatically by `ansible/deploy_containerlab.yml`.
- `scripts/netbox_infrahub_sync.py`: placeholder (`NotImplementedError`) for future NetBox → Infrahub synchronization.

## Accessing the services

| Service           | URL                     |
|-------------------|-------------------------|
| Grafana           | `http://netautoai:8080` |
| Netbox            | `http://netautoai:8081` |
| Zabbix            | `http://netautoai:8082` |
| Infrahub          | `http://netautoai:8083` |
| Hermes dashboard  | `http://netautoai:8084` |
| Traefik dashboard | `http://netautoai:8090` |

The Hermes dashboard uses the Basic Auth username and password configured in
Ansible Vault.

## Notes for future-me

A few things worth knowing if anything ever needs rebuilding from scratch:

- **CPU sizing matters more than it looks.** Running Netbox, Zabbix, Grafana, Infrahub's full stack (Neo4j, RabbitMQ, Prefect, plus its own Postgres), and Hermes concurrently needs meaningfully more than 4 vCPUs once their resource requests are accounted for — the original Terraform default was too low and had to be increased on the Proxmox side.
- **Neo4j's password and Infrahub's connection credentials are two separate settings.** Setting the Neo4j subchart's password does *not* automatically propagate to `infrahub-server`/`infrahub-task-worker` — they each need their own `INFRAHUB_DB_USERNAME`/`INFRAHUB_DB_PASSWORD` (and `INFRAHUB_BROKER_USERNAME`/`PASSWORD` for RabbitMQ) explicitly set to match, or they'll silently fall back to the chart's defaults and fail to authenticate. See `ansible/templates/infrahub-values.yaml.j2`.
- **After recreating an LXC, it has a new SSH host key.** Run `ssh-keygen -R <ip>` or rely on `ansible.cfg`'s `host_key_checking = False`.
- **A reused/expired Tailscale authkey hangs silently.** If the `tailscale up` task in the `k3s` role (sic — `tailscale` role) never completes, it's usually an authkey that's already been consumed; generate a new one in the Tailscale admin console.

## Roadmap

- [ ] Configure Zabbix SNMP polling against pnetlab lab devices
- [ ] Connect Grafana to Zabbix as a data source
- [ ] Populate Netbox with lab topology/documentation
- [ ] Build the Netbox → Infrahub sync script
- [ ] Start automating lab device configuration from Infrahub/Netbox data
- [ ] Evaluate moving to per-service Tailscale hostnames via the Tailscale Kubernetes Operator instead of static Traefik ports

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for
details. Feel free to use, modify, and build on it; attribution is
appreciated but not required beyond what the license states.
