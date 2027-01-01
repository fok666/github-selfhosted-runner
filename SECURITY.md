# Security Policy

## Reporting a Vulnerability

Do **not** open a public GitHub issue for security vulnerabilities. Report them privately through [GitHub Security Advisories](https://github.com/fok666/github-selfhosted-runner/security/advisories/new) with reproduction steps, affected image profile or script, and potential impact.

## Security Practices

- Published images are scanned with Trivy (`HIGH` and `CRITICAL` vulnerabilities plus secret detection), built with SPDX SBOMs and SLSA provenance, and signed with keyless Sigstore Cosign.
- Pass `GITHUB_TOKEN` and other credentials via environment variables or secret stores at runtime; never bake tokens into Docker images or commit them to Git.
- Prefer the smallest profile (`minimal`, `k8s`, `iac`) that covers your pipeline requirements to reduce attack surface.
- Review host-level Docker socket mounting (`run.sh`) and sudoers configuration in [ARCHITECTURE.md](ARCHITECTURE.md) before deploying on shared infrastructure.

## Verifying Image Signatures (Sigstore Cosign)

All multi-arch manifests published to GHCR from `main` are signed using keyless Sigstore Cosign via GitHub Actions OIDC. Verify an image before deploying it:

```bash
cosign verify \
  --certificate-identity-regexp '^https://github\.com/fok666/github-selfhosted-runner/\.github/workflows/docker-image\.yml@refs/heads/main$' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  ghcr.io/fok666/github-selfhosted-runner:latest-iac
```

Replace `latest-iac` with the profile or versioned tag you deploy (e.g., `latest-minimal`, `latest-k8s`, `latest-iac-pwsh`, `latest-full`).

## Building Zero-Sudo Images

By default, the `runner` user is granted passwordless `sudo` (`ALLOW_SUDO=true`) for backward compatibility with workflows that install packages at runtime. For hardened or multi-tenant environments, disable passwordless `sudo` at build time by setting `ALLOW_SUDO=false`:

```bash
docker build \
  --target iac \
  --build-arg ALLOW_SUDO=false \
  -t github-selfhosted-runner:iac-nosudo .
```

When `ALLOW_SUDO=false` is passed, `/etc/sudoers.d/runner` is not created.
