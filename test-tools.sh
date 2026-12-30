#!/bin/bash
set -euo pipefail

PROFILE="${1:-}"
ARCH="$(uname -m)"

echo "=== Testing GitHub Runner Tools ==="
echo "Architecture: ${ARCH}"
if [ -n "${PROFILE}" ]; then
  echo "Profile: ${PROFILE}"
fi
echo ""

require_tool() {
  local name="$1"
  local bin="$2"
  shift 2
  if ! command -v "${bin}" &> /dev/null; then
    echo "ERROR: Required tool '${name}' (${bin}) is not installed!" >&2
    exit 1
  fi
  echo "Testing ${name}..."
  "$@"
  echo "${name}: OK"
  echo ""
}

test_if_present() {
  local name="$1"
  local bin="$2"
  shift 2
  if command -v "${bin}" &> /dev/null; then
    echo "Testing ${name}..."
    "$@"
    echo "${name}: OK"
    echo ""
  fi
}

# Base tools (always installed in all profiles)
require_tool "git" git git --version
require_tool "curl" curl bash -c 'curl --version | head -n1'
require_tool "wget" wget bash -c 'wget --version | head -n1'
require_tool "sudo" sudo sudo --version

if [ -n "${PROFILE}" ]; then
  case "${PROFILE}" in
    minimal)
      ;;
    k8s)
      require_tool "Docker" docker docker --version
      require_tool "jq" jq jq --version
      require_tool "yq" yq yq --version
      require_tool "kubectl" kubectl bash -c 'kubectl version --client=true --output=yaml | head -n3'
      require_tool "kubelogin" kubelogin kubelogin --version
      require_tool "Kustomize" kustomize kustomize version
      require_tool "Helm" helm helm version
      ;;
    iac)
      require_tool "Docker" docker docker --version
      require_tool "jq" jq jq --version
      require_tool "yq" yq yq --version
      require_tool "AWS CLI" aws aws --version
      require_tool "Azure CLI" az bash -c 'az version --output tsv | head -n1'
      require_tool "Terraform" terraform terraform version
      require_tool "OpenTofu" tofu tofu version
      if [ "${ARCH}" = "x86_64" ]; then
        require_tool "Terraspace" terraspace terraspace --version
      fi
      ;;
    iac-pwsh)
      require_tool "Docker" docker docker --version
      require_tool "jq" jq jq --version
      require_tool "yq" yq yq --version
      require_tool "AWS CLI" aws aws --version
      require_tool "Azure CLI" az bash -c 'az version --output tsv | head -n1'
      require_tool "Terraform" terraform terraform version
      require_tool "OpenTofu" tofu tofu version
      if [ "${ARCH}" = "x86_64" ]; then
        require_tool "Terraspace" terraspace terraspace --version
      fi
      require_tool "PowerShell" pwsh pwsh -Version
      ;;
    full)
      require_tool "Docker" docker docker --version
      require_tool "jq" jq jq --version
      require_tool "yq" yq yq --version
      require_tool "kubectl" kubectl bash -c 'kubectl version --client=true --output=yaml | head -n3'
      require_tool "kubelogin" kubelogin kubelogin --version
      require_tool "Kustomize" kustomize kustomize version
      require_tool "Helm" helm helm version
      require_tool "AWS CLI" aws aws --version
      require_tool "Azure CLI" az bash -c 'az version --output tsv | head -n1'
      require_tool "Terraform" terraform terraform version
      require_tool "OpenTofu" tofu tofu version
      if [ "${ARCH}" = "x86_64" ]; then
        require_tool "Terraspace" terraspace terraspace --version
      fi
      require_tool "PowerShell" pwsh pwsh -Version
      require_tool "GitHub CLI" gh gh --version
      ;;
    *)
      echo "ERROR: Unknown profile '${PROFILE}'" >&2
      exit 1
      ;;
  esac
else
  test_if_present "PowerShell" pwsh pwsh -Version
  test_if_present "Azure CLI" az bash -c 'az version --output tsv | head -n1'
  test_if_present "AWS CLI" aws aws --version
  test_if_present "kubectl" kubectl bash -c 'kubectl version --client=true --output=yaml | head -n3'
  test_if_present "kubelogin" kubelogin kubelogin --version
  test_if_present "yq" yq yq --version
  test_if_present "Terraform" terraform terraform version
  test_if_present "OpenTofu" tofu tofu version
  test_if_present "Terraspace" terraspace terraspace --version
  test_if_present "Helm" helm helm version
  test_if_present "Kustomize" kustomize kustomize version
  test_if_present "jq" jq jq --version
  test_if_present "Docker" docker docker --version
  test_if_present "GitHub CLI" gh gh --version
fi

echo "=== All available tools tested successfully ==="
