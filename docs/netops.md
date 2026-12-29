# Instalação do NetOps em LXC (Proxmox)

Este guia documenta o provisionamento do container LXC `netops` via OpenTofu e a instalação da plataforma **NetOps** para gerenciamento e automação de rede com agentes de IA.

## 1. Provisionar o container LXC

O container `netops` já está definido em `terraform/main.tf` com o template **Debian 13** (compatível com o requisito Debian 12+ com `systemd`):

- **CT ID:** `9102`
- **Hostname:** `netops`
- **IP LAN:** `192.168.100.250/24` (gateway `192.168.100.1`)
- **Recursos padrão:** 2 vCPUs, 4 GB RAM, 512 MB swap, 20 GB disco

Com o host Proxmox (`homelab`) online, execute a partir da raiz do repositório:

```bash
tofu -chdir=terraform plan
tofu -chdir=terraform apply
```

Verifique o IP atribuído ao container:

```bash
tofu -chdir=terraform output netops_vm_ipv4_addresses
```

## 2. Preparar o container

Acesse o LXC via SSH como `root`:

```bash
ssh root@192.168.100.250
```

Atualize os pacotes e instale `curl`, `ca-certificates` e `sudo` (templates padrão do Debian não vêm com `sudo` instalado):

```bash
apt update && apt upgrade -y
apt install -y curl ca-certificates sudo
```

## 3. (Opcional) Integrar com o homelab (Tailscale e Containerlab)

### Acesso ao pnetlab (via Tailscale)

Se o NetOps precisar alcançar equipamentos no `pnetlab` ou se você quiser acessar o console web pela Tailnet:

1. Adicione o host `netops` ao inventário `ansible/inventory/hosts.yml` (ou instale o Tailscale manualmente no container).
2. Conecte à Tailnet aceitando rotas anunciadas:

```bash
tailscale up --accept-routes --accept-dns=true --hostname=netops
```

### Acesso ao Containerlab (`172.20.20.0/24`)

Se o NetOps também for gerenciar nós do `netautoai-lab` (`192.168.100.251`):

1. No LXC `netops`, adicione a rota para a sub-rede de gerência do Containerlab:

```bash
ip route replace 172.20.20.0/24 via 192.168.100.251 dev eth0
```

   Para persistir após reinicializações, adicione o comando em `/etc/rc.local` (com `chmod +x /etc/rc.local` e `systemctl enable rc-local`).

2. No repositório, adicione `192.168.100.250/32` em `clab_allowed_sources` no arquivo `ansible/group_vars/lab/vars.yml` e reaplique o playbook do lab (`ansible/site_lab.yml`) para liberar o tráfego na chain `DOCKER-USER` do `netautoai-lab`.

## 4. Instalar o NetOps

Dentro do container `netops`, execute o instalador oficial:

```bash
curl -fsSL https://netops.redesbrasil.com | sudo bash
```

O instalador automatizado realiza:

- Instalação de dependências (Python, Nmap, SSH, Git, `traceroute`, `mtr` e utilitários de rede).
- Criação do usuário dedicado `netops` (a plataforma não roda como `root`).
- Download da versão mais recente do NetOps com validação de integridade via SHA256.
- Configuração do ambiente Python e componentes dos agentes de IA.
- Criação e habilitação do serviço `systemd` para inicialização automática.
- Definição interativa da **senha-mestra** de acesso ao console.
- Inicialização da aplicação e verificação básica de funcionamento.

Ao final da execução, o instalador exibirá a URL e a porta do console web.

## 5. Acesso e configuração inicial

1. Acesse pelo navegador o endereço exibido ao final da instalação:

   ```text
   http://192.168.100.250:<PORTA>/
   ```

   *(ou `http://netops:<PORTA>/` caso o Tailscale/MagicDNS esteja ativo)*

2. Faça login com a **senha-mestra** criada durante a instalação.
3. No console, realize a configuração inicial:
   - Cadastrar os equipamentos de rede gerenciados.
   - Configurar credenciais de acesso (SSH, Telnet ou API), protegidas em repouso pela senha-mestra.
   - Descrever a topologia da rede.

## 6. (Opcional) Desprovisionar o Hermes Agent

Caso o NetOps substitua o Hermes Agent no cluster k3s:

1. Remova os recursos do Hermes no cluster:

```bash
KUBECONFIG=ansible/.kube/manager-node-k3s.yaml kubectl -n automation delete deployment/hermes-agent service/hermes-agent pvc/hermes-data ingressroute/hermes-dashboard secret/hermes-secrets
```

2. Remova do repositório:
   - Diretório `k8s/hermes/`
   - Entrypoint `hermes` (`:8084`) em `k8s/traefik/helmchartconfig.yaml`
   - Template `ansible/templates/hermes-secret.yaml.j2`
   - Tasks do Hermes em `ansible/deploy_k8s.yml`
   - Variáveis `hermes_*` em `ansible/group_vars/all/vault.yml` e `ansible/group_vars/all/vault.yml.example`
