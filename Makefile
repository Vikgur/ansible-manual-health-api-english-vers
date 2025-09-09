SHELL := /bin/bash

.PHONY: all help check-env lint add-ips sync deploy secrets-scan lint-security

# Require explicit ENV (stage|prod)
check-env:
	@if [ -z "$(ENV)" ]; then \
		echo "ERROR: ENV is not set (use ENV=stage or ENV=prod)"; \
		exit 1; \
	fi
	@if [ "$(ENV)" != "stage" ] && [ "$(ENV)" != "prod" ]; then \
		echo "ERROR: ENV must be 'stage' or 'prod'"; \
		exit 1; \
	fi

# Full cycle: linters → IP → sync → deploy
all: check-env lint add-ips sync deploy

# Help
help:
	@echo "Targets:"
	@echo "  all            - Full pipeline (lint → add-ips → sync → deploy)"
	@echo "  lint           - Run pre-commit linters (ansible-lint, yamllint, shellcheck)"
	@echo "  add-ips        - Update ansible/inventories/$${ENV}/hosts.yaml"
	@echo "  sync           - Sync ansible/ to master node"
	@echo "  deploy         - Run ansible-playbook on master node"
	@echo "  secrets-scan   - Run gitleaks scan for secrets"
	@echo "  lint-security  - Linters + secrets scan"

# DevSecOps checks (pre-commit: ansible-lint, yamllint, shellcheck)
lint:
	pre-commit run --all-files

# Update inventory IP for environment
add-ips: check-env
	./add_ips_to_hosts.sh $(ENV)

# Sync ansible/ and helper files to master
sync: check-env
	./sync_to_master.sh $(ENV)

# Run playbook on master
deploy: check-env
	./run_ansible_on_master.sh $(ENV)

# Secrets scan
secrets-scan:
	gitleaks detect --source . --redact --config .gitleaks.toml

# Everything: linters + secrets scan
lint-security: lint secrets-scan
