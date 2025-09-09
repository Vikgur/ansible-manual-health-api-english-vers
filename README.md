# Table of Contents

- [About the Project](#about-the-project)  
  - [The "Closed Stage/Prod" Pattern](#the-closed-stageprod-pattern)  
- [Structure](#structure)  
- [Environment Configurations](#environment-configurations)  
  - [ansible/ Structure](#ansible-structure)  
- [Entry Point: Makefile](#entry-point-makefile)  
  - [Available Commands](#available-commands)  
  - [Usage Examples](#usage-examples)  
- [Launch Instructions](#launch-instructions)  
  - [Deployment Steps Logic](#deployment-steps-logic)  
- [Playbook: Execution Steps](#playbook-execution-steps)  
- [Implemented DevSecOps Practices](#implemented-devsecops-practices)  
  - [Security Architecture](#security-architecture)  
  - [Coverage](#coverage)  
    - [Basic Checks](#basic-checks)  
    - [Linters and SAST](#linters-and-sast)  
    - [Policy-as-Code](#policy-as-code)  
    - [Secrets Configuration and Security](#secrets-configuration-and-security)  
      - [Ansible Vault Setup](#ansible-vault-setup)  
    - [CI/CD and Infrastructure](#cicd-and-infrastructure)  
  - [Result](#result)  
  - [Running Checks](#running-checks)  
  - [OWASP Top-10 Mapping](#owasp-top-10-mapping)  

---

# About the Project

This project is a production-grade automated configuration management setup for the web application [`health-api`](https://github.com/vikgur/health-api-for-microservice-stack) using **Ansible**. The repository provisions and configures a k3s cluster on virtual machines in **Yandex Cloud**, prepares the environment, installs required tools, and deploys the application.  

Key tasks:  
* full automation of installation and configuration of master/worker nodes;  
* importing and distributing container images;  
* configuring access to the private GHCR registry;  
* installing the ingress controller and deploying all services via helmfile;  
* using a `Makefile` and a series of `bash scripts` for reproducible execution of steps;  
* implementing modern [DevSecOps practices](#implemented-devsecops-practices) with optimal coverage.

## The "Closed Stage/Prod" Pattern

**The project implements a `stage/prod` pattern with fully closed worker ports:**

This follows an industry-standard approach for projects where priorities are security, reproducibility, and strict change control. Workers are isolated from the outside world: all ports are closed, and installation and configuration are performed only via the master node. Workers only receive pre-built and verified artifacts, eliminating uncontrolled downloads from external sources.  

Separation into `stage` and `prod` ensures identical environments: updates and changes are fully validated on stage first, and then promoted to production without risking the live environment. This pattern is used in companies where security is critical, configuration drift must be prevented, and guaranteed reproducibility of infrastructure is required.  

---

# Structure

* **ansible/** — Boilerplate for reproducible installation/upgrade of the cluster and application deployment in two environments (stage/prod).  
* **.ansible-lint** — ansible-lint configuration: production profile, exceptions, strict rules.  
* **.gitignore** — excludes artifacts (vault keys, logs, tmp files) from Git.  
* **.gitleaks.toml** — gitleaks rules: secret detection, ignore encrypted files and artifacts.  
* **.pre-commit-config.yaml** — hooks for automated checks (ansible-lint, yamllint, shellcheck, gitleaks).  
* **.yamllint.yml** — rules for yamllint (YAML style and validation).  
* **add_ips_to_hosts.sh** — retrieves VM IPs and updates `ansible/inventories/<env>/hosts.yaml`.  
* **Makefile** — single entry point: linters, DevSecOps checks, ansible-playbook, bash scripts.  
* **README.md** — project documentation: structure, usage instructions, DevSecOps practices.  
* **run_ansible_on_master.sh** — connects to the master and runs ansible-playbook with the given ENV.  
* **sync_to_master.sh** — syncs ansible/ and supporting files to the master.   

---

# Environment Configurations

* **ansible/group_vars/prod** — production variables: GHCR access, image tags, deployment parameters.  
* **ansible/group_vars/stage** — exact copy of prod for testing in an identical environment.  
* **ansible/group_vars/vault** — encrypted secrets in Ansible Vault (tokens/passwords etc.).  
* **ansible/inventories/prod** — production cluster inventory (master/workers, connections).  
* **ansible/inventories/stage** — stage inventory.  

## ansible/ Structure

Everything environment-specific is moved into group_vars and inventories. Secrets are handled via Ansible Vault.

* `group_vars/` — variables per environment and shared.  
  * `prod/`  
    * `ghcr.yaml` — registry/secret parameters, namespace, pull policy.  
    * `version.yaml` — image tag and release version for production deploy.  
  * `stage/`  
    * `ghcr.yaml` — same as prod, but for stage.  
    * `version.yaml` — tag/version for stage.  
  * `vault/`  
    * `vault.yaml` — encrypted secrets (e.g., GHCR_TOKEN etc.).  
  * `master.yaml` — common master variables (paths/settings, not environment-dependent).  
* `inventories/`  
  * `prod/hosts.yaml` — list of hosts and connections for production.  
  * `stage/hosts.yaml` — list of hosts and connections for stage.  
* `roles/` — roles with idempotent logic.  
   * **common** — basic environment setup (packages, ssh, system tools).  
   * **deploy** — application deployment via helm/helmfile using VERSION.  
   * **distribute_tar_images** — distribute .tar images to nodes.  
   * **docker** — install and configure docker/ctr tools required for image handling.  
   * **ghcr** — configure access to GitHub Container Registry (secrets, login).  
   * **images_copy_to_agents** — copy prepared images from master to workers.  
   * **images_master** — prepare and export images on the master.  
   * **import_images_on_agents** — import previously copied images on workers.  
   * **ingress** — configure ingress-nginx controller and dependencies.  
   * **k3s** — install and configure k3s server/agents, basic checks.  
   * **kubernetes-tools** — utilities for cluster operations (kubectl, helm, helmfile etc.).  
   * **nginx_fix** — bug fixes/patches for nginx after installation.  
* **.vault_pass.txt** — file with Ansible Vault password for automatic decryption of secrets.  
* **ansible.cfg** — global Ansible configuration (paths to roles, inventory, ssh settings, retries).  
* **playbook.yaml** — main playbook: invokes roles (k3s, docker, deploy etc.) for installation and deployment.  
* **requirements.yml** — list of external Ansible roles/collections to fetch via `ansible-galaxy`.   

---

# Entry Point: Makefile

The project uses a `Makefile` as the single entry point. All main actions — linters, inventory preparation, synchronization, and deployment — are executed through `make`.

## Available Commands

* `make help` — list of available targets.
* `make lint ENV=stage` — runs DevSecOps checks (`ansible-lint`, `yamllint`, `shellcheck`).
* `make add-ips ENV=stage` — retrieves IPs from Yandex Cloud and updates `ansible/inventories/stage/hosts.yaml`.
* `make sync ENV=stage` — synchronizes the `ansible/` directory and supporting files to the master node.
* `make deploy ENV=stage` — connects to the master and runs `ansible-playbook` for installation and deployment.
* `make all ENV=stage` — executes the full deployment pipeline: `lint → add-ips → sync → deploy`.

## Usage Examples

Run deployment steps for stage:

```bash
make all ENV=stage
```

Run deployment steps for production:

```bash
make all ENV=prod
```

Run only linters:

```bash
make lint ENV=stage
```

Step-by-step execution:

```bash
make add-ips ENV=prod
make sync ENV=prod
make deploy ENV=prod
```

> Without explicitly specifying `ENV` (stage or prod), commands will not run — this prevents accidental deployment.

---

# Launch Instructions

1. Install dependencies: `ansible`, `ansible-lint`, `yamllint`, `shellcheck`, `pre-commit`, `gitleaks`.
2. [Configure Ansible Vault](#ansible-vault-setup) (`.vault_pass.txt` with the password).
3. Add ssh keys to the cloud (Terraform has already done this).
4. Run deployment steps:

```bash
make all ENV=stage
```

5. After verification — deploy to prod:

```bash
make all ENV=prod
```

## Deployment Steps Logic

1. **lint** — validate code and configs.
2. **add-ips** — fetch VM IPs and generate inventory.
3. **sync** — synchronize ansible/ to the master.
4. **deploy** — run playbook, install and deploy.

---

# Playbook: Execution Steps

1. **Copying ssh key** — adds the public key to `~/.ssh/authorized_keys` so Ansible can connect without a password.
2. **Installing system packages** — installs basic tools (curl, jq, tar, etc.) required for later steps.
3. **Installing Docker/ctr** — prepares environment for working with container images.
4. **Installing kubectl/helm/helmfile** — tools for managing Kubernetes and Helm charts.
5. **Installing k3s on master** — deploys k3s server and creates the cluster.
6. **Fetching master IP and token** — stores data required for worker connection.
7. **Installing k3s on workers** — joins worker nodes to the master.
8. **Checking node status** — ensures all nodes are in Ready state.
9. **Preparing images on master** — imports required `.tar` images (pause, postgres, etc.).
10. **Copying images to workers** — transfers prepared images to worker nodes.
11. **Importing images on workers** — makes images available locally on agents.
12. **Creating GHCR secret** — configures access to private GitHub Container Registry.
13. **Installing ingress-nginx** — deploys ingress controller for incoming traffic.
14. **Fixing ingress/nginx** — applies bugfixes and config patches after installation.
15. **Deploying the application** — runs `helmfile apply` for all services (backend, frontend, postgres, jaeger, etc.).

---

# Implemented DevSecOps Practices

The project design is built around the secure `stage/prod` pattern with closed worker ports; DevSecOps practices are integrated as a mandatory control and automated validation layer.

To enable checks, the following tools must be installed: **ansible-lint**, **yamllint**, **shellcheck**, **pre-commit**, **gitleaks**.

## Security Architecture

* **.pre-commit-config.yaml** — hooks to run ansible-lint, yamllint, shellcheck, and gitleaks on every commit.
* **.ansible-lint** — profile and exceptions for strict validation of roles and playbooks.
* **.yamllint.yml** — YAML style and syntax rules (two environments, vault ignored).
* **.gitignore** — excludes artifacts (tar images, retry files, vault password).
* **.gitleaks.toml** — rules for secret scanning, exclusions for encrypted files and binaries.
* **Principles for bash scripts** — standards: shebang `#!/usr/bin/env bash`, `set -Eeuo pipefail`, safe IFS, argument checks, `exit 1` on errors.
* **Makefile** — targets `lint` and `secrets-scan` to run DevSecOps checks with one command.
* **.vault\_pass.txt** + **group\_vars/vault/** — secrets encrypted with Ansible Vault, password stored outside Git.

## Coverage

### Basic Checks

* **yamllint** — unified style and YAML syntax validation.
* **ansible-lint** — role errors, best practices.
  → *Secure SDLC principle*: early error detection.

### Linters and SAST

* **shellcheck** — analysis of bash scripts, protection against common mistakes.
* **ansible-lint** — checks idempotency, forbids unsafe constructs.
  → aligns with *OWASP IaC Security* and *CIS Benchmarks*: rejection of unsafe practices.

### Policy-as-Code

* **ansible-lint** with production profile: forbids unsafe tasks (`command` without `creates`, shell without `changed_when`, etc.).
  → *OWASP Top-10*:

  * A5 Security Misconfiguration,
  * A4 Insecure Design.

# Implemented DevSecOps Practices

The project design is built around the secure `stage/prod` pattern with closed worker ports; DevSecOps practices are integrated as a mandatory control and automated validation layer.

To enable checks, the following tools must be installed: **ansible-lint**, **yamllint**, **shellcheck**, **pre-commit**, **gitleaks**.

## Security Architecture

* **.pre-commit-config.yaml** — hooks to run ansible-lint, yamllint, shellcheck, and gitleaks on every commit.
* **.ansible-lint** — profile and exceptions for strict validation of roles and playbooks.
* **.yamllint.yml** — YAML style and syntax rules (two environments, vault ignored).
* **.gitignore** — excludes artifacts (tar images, retry files, vault password).
* **.gitleaks.toml** — rules for secret scanning, exclusions for encrypted files and binaries.
* **Principles for bash scripts** — standards: shebang `#!/usr/bin/env bash`, `set -Eeuo pipefail`, safe IFS, argument checks, `exit 1` on errors.
* **Makefile** — targets `lint` and `secrets-scan` to run DevSecOps checks with one command.
* **.vault\_pass.txt** + **group\_vars/vault/** — secrets encrypted with Ansible Vault, password stored outside Git.

## Coverage

### Basic Checks

* **yamllint** — unified style and YAML syntax validation.
* **ansible-lint** — role errors, best practices.
  → *Secure SDLC principle*: early error detection.

### Linters and SAST

* **shellcheck** — analysis of bash scripts, protection against common mistakes.
* **ansible-lint** — checks idempotency, forbids unsafe constructs.
  → aligns with *OWASP IaC Security* and *CIS Benchmarks*: rejection of unsafe practices.

### Policy-as-Code

* **ansible-lint** with production profile: forbids unsafe tasks (`command` without `creates`, shell without `changed_when`, etc.).
  → *OWASP Top-10*:

  * A5 Security Misconfiguration,
  * A4 Insecure Design.

### Secrets Configuration and Security

* **Ansible Vault** — tokens and passwords are stored only in encrypted form.
* **.vault\_pass.txt** — password is not stored in Git, only used on the server.
  → *OWASP A2 Cryptographic Failures*: secret protection.
  → *OWASP A3 Injection*: exclusion of secrets from code.
* **Gitleaks** — scans for secrets in code and commits, prevents leaks of access tokens and passwords.
  → *OWASP A2 Cryptographic Failures*: prevents storing secrets in plain text.
  → *OWASP A3 Injection*: protection from accidental hardcoded credentials.
  → *OWASP A5 Security Misconfiguration*: no sensitive data in repository.

#### Ansible Vault Setup

1. Create `ansible/group_vars/vault/vault.yaml` with registry token:

```yaml
vault_ghcr_token: ghp_xxxxxxxxxxxxxxxxxxxxxx
```

2. Encrypt it:

```bash
ansible-vault encrypt ansible/group_vars/vault/vault.yaml
```

3. Verify the file is encrypted — it now looks like:

```
$ANSIBLE_VAULT;1.1;AES256
xxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

4. Create `.vault_pass.txt` in the `ansible/` root and put the Vault password inside.
   This file is used when running playbooks so the password is automatically provided.

### CI/CD and Infrastructure

* **pre-commit** — ensures linters run locally and in CI. Runs ansible-lint, yamllint, shellcheck, gitleaks locally on git commit and in CI, blocking errors and secrets from entering the repo.
* **stage/prod separation** — testing on identical environments without affecting production.
  → *OWASP A1 Broken Access Control*: minimal external entry points.
  → *OWASP A5 Security Misconfiguration*: deny by default.

---

# Implemented DevSecOps Practices

The project design is built around the secure `stage/prod` pattern with closed worker ports; DevSecOps practices are integrated as a mandatory control and automated validation layer.

To enable checks, the following tools must be installed: **ansible-lint**, **yamllint**, **shellcheck**, **pre-commit**, **gitleaks**.

## Security Architecture

* **.pre-commit-config.yaml** — hooks to run ansible-lint, yamllint, shellcheck, and gitleaks on every commit.
* **.ansible-lint** — profile and exceptions for strict validation of roles and playbooks.
* **.yamllint.yml** — YAML style and syntax rules (two environments, vault ignored).
* **.gitignore** — excludes artifacts (tar images, retry files, vault password).
* **.gitleaks.toml** — rules for secret scanning, exclusions for encrypted files and binaries.
* **Principles for bash scripts** — standards: shebang `#!/usr/bin/env bash`, `set -Eeuo pipefail`, safe IFS, argument checks, `exit 1` on errors.
* **Makefile** — targets `lint` and `secrets-scan` to run DevSecOps checks with one command.
* **.vault\_pass.txt** + **group\_vars/vault/** — secrets encrypted with Ansible Vault, password stored outside Git.

## Coverage

### Basic Checks

* **yamllint** — unified style and YAML syntax validation.
* **ansible-lint** — role errors, best practices.
  → *Secure SDLC principle*: early error detection.

### Linters and SAST

* **shellcheck** — analysis of bash scripts, protection against common mistakes.
* **ansible-lint** — checks idempotency, forbids unsafe constructs.
  → aligns with *OWASP IaC Security* and *CIS Benchmarks*: rejection of unsafe practices.

### Policy-as-Code

* **ansible-lint** with production profile: forbids unsafe tasks (`command` without `creates`, shell without `changed_when`, etc.).
  → *OWASP Top-10*:

  * A5 Security Misconfiguration,
  * A4 Insecure Design.

### Secrets Configuration and Security

* **Ansible Vault** — tokens and passwords are stored only in encrypted form.
* **.vault\_pass.txt** — password is not stored in Git, only used on the server.
  → *OWASP A2 Cryptographic Failures*: secret protection.
  → *OWASP A3 Injection*: exclusion of secrets from code.
* **Gitleaks** — scans for secrets in code and commits, prevents leaks of access tokens and passwords.
  → *OWASP A2 Cryptographic Failures*: prevents storing secrets in plain text.
  → *OWASP A3 Injection*: protection from accidental hardcoded credentials.
  → *OWASP A5 Security Misconfiguration*: no sensitive data in repository.

#### Ansible Vault Setup

1. Create `ansible/group_vars/vault/vault.yaml` with registry token:

```yaml
vault_ghcr_token: ghp_xxxxxxxxxxxxxxxxxxxxxx
```

2. Encrypt it:

```bash
ansible-vault encrypt ansible/group_vars/vault/vault.yaml
```

3. Verify the file is encrypted — it now looks like:

```
$ANSIBLE_VAULT;1.1;AES256
xxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

4. Create `.vault_pass.txt` in the `ansible/` root and put the Vault password inside.
   This file is used when running playbooks so the password is automatically provided.

### CI/CD and Infrastructure

* **pre-commit** — ensures linters run locally and in CI. Runs ansible-lint, yamllint, shellcheck, gitleaks locally on git commit and in CI, blocking errors and secrets from entering the repo.
* **stage/prod separation** — testing on identical environments without affecting production.
  → *OWASP A1 Broken Access Control*: minimal external entry points.
  → *OWASP A5 Security Misconfiguration*: deny by default.

---

## Result

* Key DevSecOps practices for Ansible implemented: linters, SAST, secret scanning, secret management.
* Protection ensured against main OWASP Top-10 categories (*Security Misconfiguration, Insecure Design, Cryptographic Failures, Broken Access Control, Secrets Management*).
* Configuration is reproducible and secure: no secrets or artifacts end up in Git.

---

## Running Checks

All checks are grouped into commands:

```bash
make lint
make secrets-scan
make lint-security
```

---

## OWASP Top-10 Mapping

* **A1 Broken Access Control** → closed workers, access only via master, stage/prod pattern.
* **A2 Cryptographic Failures** → Ansible Vault for secrets, `.vault_pass.txt` outside Git.
* **A3 Injection** → no secrets in code, YAML and bash linters.
* **A4 Insecure Design** → ansible-lint policy (production profile), stage/prod pattern.
* **A5 Security Misconfiguration** → deny by default, closed ports, linters.
* **A6 Vulnerable and Outdated Components** → partially: ansible-lint checks roles, package updates manually.
* **A7 Identification and Authentication Failures** → partially: GHCR tokens in Vault, no dedicated RBAC for ansible infra.
* **A8 Software and Data Integrity Failures** → pre-commit, image delivery only via master.
* **A9 Security Logging and Monitoring Failures** → partially: centralized logging planned (e.g., Loki).
* **A10 SSRF** → less relevant in Ansible, restrict external `get_url` and control sources.
