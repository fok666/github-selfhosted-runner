# ============================================================================
# Multi-Stage Dockerfile for GitHub Self-Hosted Runner
# Optimized for maximum layer reusability across profiles
# ============================================================================

# ============================================================================
# Stage 0: BASE - Common dependencies + GitHub Runner (100% shared)
# ============================================================================
FROM ubuntu:26.04 AS base

ARG TARGETARCH
ARG AGENT_VERSION=2.339.1

LABEL org.opencontainers.image.source=https://github.com/fok666/github-selfhosted-runner
LABEL org.opencontainers.image.description="GitHub Self-Hosted Runner"
LABEL org.opencontainers.image.licenses=MIT
LABEL org.opencontainers.image.authors="Fernando Korndorfer"
LABEL org.opencontainers.image.version="${AGENT_VERSION}"
LABEL org.opencontainers.image.base.name="ubuntu"
LABEL org.opencontainers.image.base.version="26.04"

USER root

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# To make it easier for build and release pipelines to run apt-get,
# configure apt to not require confirmation (assume the -y argument by default)
ENV DEBIAN_FRONTEND=noninteractive

# Install agent dependencies - shared across ALL profiles
RUN echo "APT::Get::Assume-Yes \"true\";" > /etc/apt/apt.conf.d/90assumeyes \
    && apt-get update && apt-get install -y --no-install-recommends \
    apt-transport-https \
    software-properties-common \
    ca-certificates \
    curl \
    wget \
    bzip2 \
    zip \
    unzip \
    xz-utils \
    git \
    netcat-traditional \
    iputils-ping \
    gss-ntlmssp \
    ucf \
    debsums \
    libcurl4 \
    libicu-dev \
    libunwind8 \
    libxcb1 \
    libnss3 \
    libssl-dev \
    libssl3 \
    liblttng-ust-common1t64 \
    liblttng-ust-ctl6 \
    liblttng-ust1t64 \
    libnuma1 \
    libdpkg-perl \
    libfile-fcntllock-perl \
    libfile-fnmatch-perl \
    liblocale-gettext-perl \
    && apt-get upgrade \
    && apt clean \
    && rm -rf /var/lib/apt/lists/*

# Install GitHub Runner - shared across ALL profiles
WORKDIR /runner
RUN RUNNER_ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "x64" || echo "arm64") && \
    curl -fsSL "https://github.com/actions/runner/releases/download/v${AGENT_VERSION}/actions-runner-linux-${RUNNER_ARCH}-${AGENT_VERSION}.tar.gz" | tar -xz \
    && ./bin/installdependencies.sh

# ============================================================================
# Stage 1: COMMON - Add sudo (100% of profiles use this)
# ============================================================================
FROM base AS common

ARG ALLOW_SUDO=false

# Install sudo and create non-root runner user
# SECURITY NOTE: Passwordless sudo is disabled by default for least privilege.
# Pass --build-arg ALLOW_SUDO=true only if your CI workloads explicitly require sudo.
RUN apt-get update && apt-get install -y --no-install-recommends sudo \
    && apt clean \
    && rm -rf /var/lib/apt/lists/* \
    && useradd -m -d /home/runner -s /bin/bash runner \
    && chown -R runner:runner /runner /home/runner \
    && if [ "$ALLOW_SUDO" = "true" ]; then \
        echo "runner ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/runner \
        && chmod 0440 /etc/sudoers.d/runner; \
    fi

# ============================================================================
# Stage 2: DOCKER-TOOLS - Add Docker + common tools (80% of profiles)
# Used by: k8s, iac, iac-pwsh, full
# ============================================================================
FROM common AS docker-tools

ARG TARGETARCH

# Install Docker and jq
RUN apt-get update && apt-get install -y --no-install-recommends \
        docker.io \
        jq \
    && apt clean \
    && rm -rf /var/lib/apt/lists/* \
    && usermod -aG docker runner

# Install YQ - https://github.com/mikefarah/yq
RUN ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "amd64" || echo "arm64") && \
    YQ_VERSION=$(curl -fsSI https://github.com/mikefarah/yq/releases/latest | grep -i '^location:' | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+') && \
    curl -fsSL "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_${ARCH}" -o "yq_linux_${ARCH}" \
    && install -o root -g root -m 0755 "yq_linux_${ARCH}" /usr/local/bin/yq \
    && rm -f "yq_linux_${ARCH}"

# ============================================================================
# Stage 3a: K8S-TOOLS - Add Kubernetes tools (40% of profiles)
# Used by: k8s, full
# ============================================================================
FROM docker-tools AS k8s-tools

ARG TARGETARCH

# Install Kubectl - https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/
RUN ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "amd64" || echo "arm64") && \
    KUBECTL_VERSION=$(curl -fsSL https://dl.k8s.io/release/stable.txt) && \
    curl -fsSL "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/${ARCH}/kubectl" -o kubectl && \
    curl -fsSL "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/${ARCH}/kubectl.sha256" -o kubectl.sha256 && \
    echo "$(cat kubectl.sha256)  kubectl" | sha256sum -c - && \
    install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && \
    rm -f kubectl kubectl.sha256

# Install Kubelogin https://github.com/Azure/kubelogin/releases
RUN ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "amd64" || echo "arm64") && \
    KUBELOGIN_VERSION=$(curl -fsSI https://github.com/Azure/kubelogin/releases/latest | grep -i '^location:' | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+') && \
    curl -fsSL "https://github.com/Azure/kubelogin/releases/download/v${KUBELOGIN_VERSION}/kubelogin-linux-${ARCH}.zip" -o "kubelogin-linux-${ARCH}.zip" && \
    curl -fsSL "https://github.com/Azure/kubelogin/releases/download/v${KUBELOGIN_VERSION}/kubelogin-linux-${ARCH}.zip.sha256" -o "kubelogin-linux-${ARCH}.zip.sha256" && \
    sha256sum -c "kubelogin-linux-${ARCH}.zip.sha256" && \
    unzip -j "kubelogin-linux-${ARCH}.zip" && \
    install -o root -g root -m 0755 kubelogin /usr/local/bin/kubelogin && \
    rm -f "kubelogin-linux-${ARCH}.zip" "kubelogin-linux-${ARCH}.zip.sha256" kubelogin

# Install Kustomize https://kubectl.docs.kubernetes.io/installation/kustomize/
RUN ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "amd64" || echo "arm64") && \
    KUSTOMIZE_VERSION=$(curl -fsSI https://github.com/kubernetes-sigs/kustomize/releases/latest | grep -i '^location:' | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+') && \
    KUSTOMIZE_TAR="kustomize_v${KUSTOMIZE_VERSION}_linux_${ARCH}.tar.gz" && \
    curl -fsSL "https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2Fv${KUSTOMIZE_VERSION}/${KUSTOMIZE_TAR}" -o "/tmp/${KUSTOMIZE_TAR}" && \
    curl -fsSL "https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2Fv${KUSTOMIZE_VERSION}/checksums.txt" -o /tmp/kustomize-checksums.txt && \
    (cd /tmp && grep " ${KUSTOMIZE_TAR}\$" /tmp/kustomize-checksums.txt | sha256sum -c -) && \
    tar -xzf "/tmp/${KUSTOMIZE_TAR}" -C /tmp kustomize && \
    install -o root -g root -m 0755 /tmp/kustomize /usr/local/bin/kustomize && \
    rm -f /tmp/kustomize "/tmp/${KUSTOMIZE_TAR}" /tmp/kustomize-checksums.txt

# Install HELM https://helm.sh/docs/intro/install/
RUN curl -fsSL https://packages.buildkite.com/helm-linux/helm-debian/gpgkey | gpg --dearmor | tee /usr/share/keyrings/helm.gpg > /dev/null \
    && echo "deb [signed-by=/usr/share/keyrings/helm.gpg] https://packages.buildkite.com/helm-linux/helm-debian/any/ any main" > /etc/apt/sources.list.d/helm-stable-debian.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends helm \
    && apt clean \
    && rm -rf /var/lib/apt/lists/*

# ============================================================================
# Stage 3b: CLOUD-TOOLS - Add Cloud CLIs (60% of profiles)
# Used by: iac, iac-pwsh, full
# ============================================================================
FROM docker-tools AS cloud-tools

ARG TARGETARCH

# Install AWS CLI (official installer for Linux amd64/arm64)
RUN AWS_ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "x86_64" || echo "aarch64") && \
    curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${AWS_ARCH}.zip" -o "awscliv2.zip" && \
    unzip -q awscliv2.zip && \
    ./aws/install && \
    rm -rf awscliv2.zip aws

# Install latest Azure CLI https://learn.microsoft.com/cli/azure/install-azure-cli-linux
# Store CLI extensions in a shared directory so the non-root runner user can access them
ENV AZURE_EXTENSION_DIR=/usr/local/share/azure-cli/cliextensions
RUN curl -fsSL "https://aka.ms/InstallAzureCLIDeb" -o /tmp/install-azure-cli.sh \
    && bash /tmp/install-azure-cli.sh \
    && rm -f /tmp/install-azure-cli.sh \
    && apt clean \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p "${AZURE_EXTENSION_DIR}" \
    && az config set extension.use_dynamic_install=yes_without_prompt \
    && az extension add --name azure-devops \
    && az extension add --name resource-graph \
    && chmod -R a+rX "${AZURE_EXTENSION_DIR}"

# ============================================================================
# Stage 4: IAC-TOOLS - Add IaC tools (60% of profiles)
# Used by: iac, iac-pwsh, full
# ============================================================================
FROM cloud-tools AS iac-tools

# Install Terraform, OpenTofu, and Terraspace
# Terraform: https://developer.hashicorp.com/terraform/install
# OpenTofu: https://opentofu.org/docs/intro/install/
# Terraspace: https://terraspace.cloud/docs/install/ (amd64 only)
ARG TARGETARCH
RUN curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --dearmor -o /usr/share/keyrings/terraform-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/terraform-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" > /etc/apt/sources.list.d/terraform.list \
    && curl -fsSL https://packages.opentofu.org/opentofu/tofu/gpgkey | gpg --dearmor -o /usr/share/keyrings/opentofu-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/opentofu-archive-keyring.gpg] https://packages.opentofu.org/opentofu/tofu/any/ any main" > /etc/apt/sources.list.d/opentofu.list \
    && if [ "${TARGETARCH}" = "amd64" ]; then \
        curl -fsSL https://apt.boltops.com/boltops-key.public | gpg --dearmor -o /usr/share/keyrings/boltops-archive-keyring.gpg \
        && echo "deb [signed-by=/usr/share/keyrings/boltops-archive-keyring.gpg] https://apt.boltops.com stable main" > /etc/apt/sources.list.d/boltops.list; \
    fi \
    && apt-get update \
    && apt-get install -y --no-install-recommends terraform tofu $([ "${TARGETARCH}" = "amd64" ] && echo "terraspace") \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# ============================================================================
# Stage 5: PWSH-TOOLS - Add PowerShell + modules (40% of profiles)
# Used by: iac-pwsh, full
# ============================================================================
FROM iac-tools AS pwsh-tools

ARG TARGETARCH

# Install latest PowerShell https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-linux
RUN PWSH_VERSION=$(curl -fsSI https://github.com/PowerShell/PowerShell/releases/latest | grep -i '^location:' | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+') && \
    PWSH_ARCH=$([ "${TARGETARCH}" = "amd64" ] && echo "x64" || echo "arm64") && \
    curl -fsSL "https://github.com/PowerShell/PowerShell/releases/download/v${PWSH_VERSION}/powershell-${PWSH_VERSION}-linux-${PWSH_ARCH}.tar.gz" -o "powershell-${PWSH_VERSION}-linux-${PWSH_ARCH}.tar.gz" && \
    mkdir -p /opt/microsoft/powershell/7 && \
    tar -xzf "./powershell-${PWSH_VERSION}-linux-${PWSH_ARCH}.tar.gz" -C /opt/microsoft/powershell/7 && \
    chmod +x /opt/microsoft/powershell/7/pwsh && \
    ln -s /opt/microsoft/powershell/7/pwsh /usr/bin/pwsh && \
    rm -f "powershell-${PWSH_VERSION}-linux-${PWSH_ARCH}.tar.gz"

# Install latest Azure Powershell Modules https://learn.microsoft.com/powershell/azure/install-azps-linux
RUN pwsh -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12; Install-Module -Name Az -Repository PSGallery -Scope AllUsers -Force;"

# Install AWS Tools for PowerShell (bundle) https://aws.amazon.com/powershell/
RUN pwsh -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12; Install-Module -Name AWSPowerShell.NetCore -Repository PSGallery -Scope AllUsers -Force;"

# ============================================================================
# Stage 6: FULL-TOOLS - Combine K8s and PowerShell for full profile
# Used by: full only
# ============================================================================
FROM pwsh-tools AS full-tools

# Copy K8s tools from k8s-tools stage
COPY --from=k8s-tools /usr/local/bin/kubectl /usr/local/bin/kubectl
COPY --from=k8s-tools /usr/local/bin/kubelogin /usr/local/bin/kubelogin
COPY --from=k8s-tools /usr/local/bin/kustomize /usr/local/bin/kustomize
COPY --from=k8s-tools /usr/bin/helm /usr/local/bin/helm

# ============================================================================
# Stage 6b: GH-CLI-TOOLS - Add GitHub CLI (full profile only)
# Used by: full
# ============================================================================
FROM full-tools AS gh-cli-tools

# Install GitHub CLI https://cli.github.com/
RUN mkdir -p -m 755 /etc/apt/keyrings \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null \
    && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
    && apt-get update && apt-get install -y --no-install-recommends gh \
    && apt clean \
    && rm -rf /var/lib/apt/lists/*

# ============================================================================
# FINAL STAGES - One per profile with finalization
# ============================================================================

# Profile: minimal (only base + sudo)
FROM common AS minimal
COPY --chown=runner:runner --chmod=0755 ./start.sh .
COPY --chown=runner:runner --chmod=0755 ./test-tools.sh .
USER runner
ENV RUNNER_ALLOW_RUNASROOT="0"
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD ["/bin/sh", "-c", "grep -qa '[R]unner\\.Listener' /proc/[0-9]*/cmdline 2>/dev/null || exit 1"]
ENTRYPOINT [ "./start.sh" ]

# Profile: k8s (docker-tools + k8s components)
FROM k8s-tools AS k8s
COPY --chown=runner:runner --chmod=0755 ./start.sh .
COPY --chown=runner:runner --chmod=0755 ./test-tools.sh .
USER runner
ENV RUNNER_ALLOW_RUNASROOT="0"
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD ["/bin/sh", "-c", "grep -qa '[R]unner\\.Listener' /proc/[0-9]*/cmdline 2>/dev/null || exit 1"]
ENTRYPOINT [ "./start.sh" ]

# Profile: iac (docker-tools + cloud-tools + iac-tools)
FROM iac-tools AS iac
COPY --chown=runner:runner --chmod=0755 ./start.sh .
COPY --chown=runner:runner --chmod=0755 ./test-tools.sh .
USER runner
ENV RUNNER_ALLOW_RUNASROOT="0"
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD ["/bin/sh", "-c", "grep -qa '[R]unner\\.Listener' /proc/[0-9]*/cmdline 2>/dev/null || exit 1"]
ENTRYPOINT [ "./start.sh" ]

# Profile: iac-pwsh (iac + powershell)
FROM pwsh-tools AS iac-pwsh
COPY --chown=runner:runner --chmod=0755 ./start.sh .
COPY --chown=runner:runner --chmod=0755 ./test-tools.sh .
USER runner
ENV RUNNER_ALLOW_RUNASROOT="0"
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD ["/bin/sh", "-c", "grep -qa '[R]unner\\.Listener' /proc/[0-9]*/cmdline 2>/dev/null || exit 1"]
ENTRYPOINT [ "./start.sh" ]

# Profile: full (everything - k8s + iac + powershell + github cli)
FROM gh-cli-tools AS full
COPY --chown=runner:runner --chmod=0755 ./start.sh .
COPY --chown=runner:runner --chmod=0755 ./test-tools.sh .
USER runner
ENV RUNNER_ALLOW_RUNASROOT="0"
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD ["/bin/sh", "-c", "grep -qa '[R]unner\\.Listener' /proc/[0-9]*/cmdline 2>/dev/null || exit 1"]
ENTRYPOINT [ "./start.sh" ]
