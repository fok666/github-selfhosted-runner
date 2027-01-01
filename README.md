# github-selfhosted-runner

GitHub Self-Hosted Linux Runner. General purpose Docker image with pre-installed tools.

[![CodeQL](https://github.com/fok666/github-selfhosted-runner/actions/workflows/github-code-scanning/codeql/badge.svg)](https://github.com/fok666/github-selfhosted-runner/actions/workflows/github-code-scanning/codeql) [![Dependabot Updates](https://github.com/fok666/github-selfhosted-runner/actions/workflows/dependabot/dependabot-updates/badge.svg)](https://github.com/fok666/github-selfhosted-runner/actions/workflows/dependabot/dependabot-updates) [![Docker Image CI](https://github.com/fok666/github-selfhosted-runner/actions/workflows/docker-image.yml/badge.svg)](https://github.com/fok666/github-selfhosted-runner/actions/workflows/docker-image.yml)

Goals:

- Run anywhere
- Auto scalable
- Self-configurable
- Feature rich
- Customizable


## Features

Bundled tools:

- [Docker-in-Docker](https://docs.docker.com/engine/install/)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli-linux)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- [Powershell](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-linux)
- [Azure Powershell modules](https://learn.microsoft.com/powershell/azure/install-azps-linux)
- [AWS Tools for PowerShell (bundle)](https://aws.amazon.com/powershell/)
- [Kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)
- [Kubelogin](https://github.com/Azure/kubelogin/releases)
- [Kustomize](https://kubectl.docs.kubernetes.io/installation/kustomize/)
- [Helm](https://helm.sh/docs/intro/install/)
- [JQ](https://github.com/jqlang/jq) & [YQ](https://github.com/mikefarah/yq)
- [Terraform](https://developer.hashicorp.com/terraform/install)
- [OpenTofu](https://opentofu.org/docs/intro/install/)
- [Terraspace](https://terraspace.cloud/docs/install/)
- [GitHub CLI](https://cli.github.com/) (`full` profile)


## Build configuration

### Multi-Stage Build Architecture

This project uses a **multi-stage Docker build** optimized for maximum layer reusability across different profiles. This architecture significantly improves build times and reduces cache storage requirements:

- **40-60% cache improvement** on shared base layers
- **25-35% faster build times** for subsequent builds
- **55% reduction** in build cache storage
- **NO increase** in final image sizes

For technical details, see [ARCHITECTURE.md](ARCHITECTURE.md).

### Building Custom Images

To build a specific profile:

```bash
# Build minimal profile
docker build --target minimal -t github-runner:minimal .

# Build full profile  
docker build --target full -t github-runner:full .

# Build for specific architecture
docker buildx build --platform linux/amd64 --target full -t github-runner:full-amd64 .
```


## Available Profiles

Pre-configured profiles are available for different use cases. Each profile is built as a separate Docker stage, allowing for optimal layer sharing and caching:

| Profile | Size | Description | Included Tools |
|---------|------|-------------|----------------|
| **minimal** | ~550 MB | Lightweight profile with essential tools only | GitHub Runner, sudo |
| **k8s** | ~850 MB | Kubernetes-focused profile | + Docker, kubectl, kubelogin, kustomize, Helm, jq, yq |
| **iac** | ~1.75 GB | Infrastructure as Code profile with bash-based tools | + Docker, Azure CLI, AWS CLI, Terraform, OpenTofu, Terraspace, jq, yq |
| **iac-pwsh** | ~2.25 GB | Infrastructure as Code profile with PowerShell support | + PowerShell (with Azure & AWS modules) |
| **full** | ~2.45 GB | Complete toolset with all available tools | All tools from k8s + iac-pwsh profiles + GitHub CLI (`gh`) |

### Using Profiles

Pull a specific profile from the registry:

```bash
# Pull full profile (default)
docker pull ghcr.io/fok666/github-selfhosted-runner:latest-full

# Pull minimal profile
docker pull ghcr.io/fok666/github-selfhosted-runner:latest-minimal

# Pull k8s profile
docker pull ghcr.io/fok666/github-selfhosted-runner:latest-k8s
```

## Ecosystem & Automated Infrastructure Deployment

This image repository is part of the [`fok666/selfhosted-devops`](https://github.com/fok666/selfhosted-devops) ecosystem. Instead of provisioning hosts manually, you can deploy this image with **dynamic scale-to-zero** across AWS, Azure, Kubernetes, or Docker Compose:

- **Interactive Stack Builder:** [Configure GitHub Runner Stack ↗](https://fok666.github.io/selfhosted-devops/?runner=github-runner&source=fok666&profile=iac)
- **Kubernetes Scale-to-Zero (ARC):** [Configure ARC Helm Values ↗](https://fok666.github.io/selfhosted-devops/?runner=github-runner&source=fok666&profile=k8s&target=kubernetes&s2z=1) · Templates in [`selfhosted-devops/kubernetes/github-runner`](https://github.com/fok666/selfhosted-devops/tree/main/kubernetes/github-runner)
- **AWS EC2 Auto Scaling Group (Spot):** [`selfhosted-devops/aws/github-runner`](https://github.com/fok666/selfhosted-devops/tree/main/aws/github-runner)
- **Azure VM Scale Sets (Spot):** [`selfhosted-devops/azure/github-runner`](https://github.com/fok666/selfhosted-devops/tree/main/azure/github-runner)
- **AI-Safe Adoption:** See [`selfhosted-devops/AGENTS.md`](https://github.com/fok666/selfhosted-devops/blob/main/AGENTS.md) and [`llms.txt`](https://fok666.github.io/selfhosted-devops/llms.txt).


## References


### GitHub Actions Runner
https://github.com/actions/runner


### Docker Hub images
https://hub.docker.com/r/fok666/github-runner


### GitHub Actions Self-Hosted Runners Reference
https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners


## Running

This runner is intended to run on virtual machines.  
To build Docker images with the runner, Docker must be installed on the host. `run.sh` mounts `/var/run/docker.sock` and passes its GID via `--group-add` so `--privileged` is not required by default (set `RUNNER_PRIVILEGED=true` if full Docker-in-Docker is needed).  


``` bash
# Docker install (Ubuntu):
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update -y
sudo apt-get install -y docker-ce docker-ce-cli containerd.io

# Docker startup:
sudo systemctl start docker
sudo systemctl enable docker

# Get the runner management scripts and make them executable:
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/github-selfhosted-runner/main/run.sh
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/github-selfhosted-runner/main/stop.sh
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/github-selfhosted-runner/main/vmss_monitor.sh
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/github-selfhosted-runner/main/ec2_monitor.sh
sudo chmod +x run.sh stop.sh vmss_monitor.sh ec2_monitor.sh

# Set the parameters from GitHub:
export GITHUB_URL="https://github.com/YOUR-ORGANIZATION"
export GITHUB_TOKEN="xxxxxxxxxxxxxxxxxxxxxxxxxxx"
export RUNNER_LABELS="self-hosted,linux,x64"

# Start one runner per vCPU (default), passing GITHUB_TOKEN via environment:
sudo -E ./run.sh ghcr.io/fok666/github-selfhosted-runner:latest-full "$GITHUB_URL" "" "$RUNNER_LABELS"

# Or specify a custom number of runners (e.g., 4 runners):
sudo -E ./run.sh ghcr.io/fok666/github-selfhosted-runner:latest-full "$GITHUB_URL" "" "$RUNNER_LABELS" 4
```


## Cloud Provider Support

This project supports graceful shutdown for multiple cloud providers:

### Azure VMSS (Virtual Machine Scale Sets)
- `vmss_monitor.sh`: Monitor Azure VMSS scheduled events for termination notices
- Reference: https://learn.microsoft.com/en-us/azure/virtual-machines/linux/scheduled-events

### AWS EC2 Spot Instances
- `ec2_monitor.sh`: Monitor EC2 spot instance termination notices
- Reference: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/spot-instance-termination-notices.html

### Setup

```bash
# Copy monitor and stop scripts to /opt:
sudo cp stop.sh vmss_monitor.sh ec2_monitor.sh /opt/
sudo chmod +x /opt/stop.sh /opt/vmss_monitor.sh /opt/ec2_monitor.sh

# For Azure VMSS - check every minute via cron:
(crontab -l 2>/dev/null; echo "* * * * * /opt/vmss_monitor.sh >> /var/log/vmss_monitor.log 2>&1") | crontab -

# For AWS EC2 Spot - poll every 5 seconds continuously (e.g. via systemd service):
# ExecStart=/bin/bash -c 'while true; do /opt/ec2_monitor.sh >> /var/log/ec2_monitor.log 2>&1; sleep 5; done'
```

Both monitor scripts require `curl` and `jq` to be installed.


## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for local build/test commands and pull request guidelines. All participants are expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md). For security issues, see [SECURITY.md](SECURITY.md).

## Planned

- Add Google Compute Cloud (GCP) CLI bundles
- Add GKE auth support
- Add GCP Preemptible VM support
