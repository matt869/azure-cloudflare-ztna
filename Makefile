SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help

ENV ?= dev
ENV_DIR := environments/$(ENV)
TF := terraform -chdir=$(ENV_DIR)

.PHONY: help fmt lint validate plan apply destroy test test-go test-integration policy-check clean

help: ## Show available targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

fmt: ## Format all Terraform files recursively
	terraform fmt -recursive .

fmt-check: ## Verify Terraform formatting without modifying files
	terraform fmt -check -recursive .

lint: fmt-check ## Run tflint, shellcheck, and YAML checks
	@command -v tflint >/dev/null 2>&1 && (tflint --init && tflint --recursive) || echo "tflint not installed; skipping"
	@command -v shellcheck >/dev/null 2>&1 && shellcheck -x scripts/*.sh tests/integration/*.sh || echo "shellcheck not installed; skipping"
	@python3 -c "import glob, yaml; [yaml.safe_load(open(f)) for f in glob.glob('policies/**/*.yaml', recursive=True)]"

validate: ## Initialize (backend=false) and validate all Terraform environments and modules
	@for env in dev staging prod; do \
		echo "Validating environments/$$env..."; \
		terraform -chdir=environments/$$env init -backend=false -input=false >/dev/null; \
		terraform -chdir=environments/$$env validate; \
	done

init: ## Initialize Terraform backend for ENV (default: dev)
	$(TF) init -input=false

plan: ## Run Terraform plan for ENV (default: dev)
	$(TF) plan -var-file=terraform.tfvars -out=tfplan

apply: ## Apply saved Terraform plan for ENV (default: dev)
	$(TF) apply -input=false tfplan

destroy: ## Safely destroy an environment using scripts/destroy-safe.sh
	./scripts/destroy-safe.sh $(ENV)

test-go: ## Run Terratest plan tests
	cd tests/terraform && go test -v -timeout 15m ./...

test-integration: ## Run Zero Trust access integration checks
	./tests/integration/access_test.sh

test: fmt-check validate test-go ## Run formatting, validation, and Go plan tests

clean: ## Remove local Terraform caches and plan files
	find . -type d -name ".terraform" -prune -exec rm -rf {} +
	find . -type f -name "tfplan" -delete
