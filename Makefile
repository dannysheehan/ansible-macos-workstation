.PHONY: help setup install-requirements inventory ping bootstrap syntax lint test check apply smoke apply-smoke
INVENTORY ?= inventory/hosts
PLAYBOOK ?= playbook.yaml
ANSIBLE_BIN ?= .venv/bin
SOCKET_FIREWALL ?= 0
ifeq ($(SOCKET_FIREWALL),1)
UV_INSTALL = "$(HOME)/.local/bin/sfw" uv
else ifeq ($(SOCKET_FIREWALL),0)
UV_INSTALL = uv
else
$(error SOCKET_FIREWALL must be 0 or 1)
endif
ARGS ?=

help: ## Show available commands
	@awk -F ':.*## ' '/^[a-zA-Z0-9_-]+:.*## / {printf "  %-24s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

setup: ## Create this repository's controller virtual environment
ifeq ($(SOCKET_FIREWALL),1)
	@test -x "$(HOME)/.local/bin/sfw" || { echo "Socket selected but ~/.local/bin/sfw is missing. Install the pinned release first." >&2; exit 1; }
endif
	uv venv --allow-existing .venv
	$(UV_INSTALL) pip install --python .venv/bin/python -r requirements.txt
	$(MAKE) install-requirements

install-requirements: ## Install pinned Ansible collections
	ANSIBLE_COLLECTIONS_PATH="$(CURDIR)/.ansible/collections" $(ANSIBLE_BIN)/ansible-galaxy collection install -r requirements.yaml -p .ansible/collections

inventory: ## Inspect target inventory
	$(ANSIBLE_BIN)/ansible-inventory -i $(INVENTORY) --list

ping: ## Verify Ansible can connect to the Mac
	$(ANSIBLE_BIN)/ansible -i $(INVENTORY) all -m ansible.builtin.ping $(ARGS)

bootstrap: ping ## Verify the existing Mac is ready for deployment

syntax: ## Check deployment and verification playbooks
	$(ANSIBLE_BIN)/ansible-playbook -i $(INVENTORY) --syntax-check $(PLAYBOOK) $(ARGS)
	$(ANSIBLE_BIN)/ansible-playbook -i $(INVENTORY) --syntax-check verify.yaml $(ARGS)
	$(ANSIBLE_BIN)/ansible-playbook -i $(INVENTORY) --syntax-check ai-tools.yml

lint: ## Run Ansible lint, YAML lint and compatibility Ruby syntax checks
	@PATH="$(abspath $(ANSIBLE_BIN)):$(PATH)" $(ANSIBLE_BIN)/ansible-lint --offline playbook.yaml ai-tools.yml verify.yaml tests/package-selection.yml
	$(ANSIBLE_BIN)/yamllint .
	@for file in roles/homebrew/files/compat-tap/Formula/*.rb roles/homebrew/files/compat-tap/Casks/*.rb; do ruby -c "$$file" || exit; done

test: ## Check the Brewfile and run offline package-selection tests
	$(ANSIBLE_BIN)/python -B roles/omlx/tests/test_configure.py
	ruby scripts/generate-brewfile.rb --check
	$(ANSIBLE_BIN)/ansible-playbook -i localhost, -c local tests/package-selection.yml

check: ## Preview changes on the Mac
	$(ANSIBLE_BIN)/ansible-playbook -i $(INVENTORY) --check --diff $(PLAYBOOK) $(ARGS)

apply: ## Deploy the workstation through Ansible
	$(ANSIBLE_BIN)/ansible-playbook -i $(INVENTORY) $(PLAYBOOK) $(ARGS)

smoke: ## Verify installed core commands on the Mac
	$(ANSIBLE_BIN)/ansible-playbook -i $(INVENTORY) verify.yaml $(ARGS)

apply-smoke: apply smoke ## Deploy and verify the core workstation

# Deliberately separate from the default inventory and the always-tagged base roles.
AI_INVENTORY ?= $(if $(filter file,$(origin INVENTORY)),inventory/local,$(INVENTORY))
.PHONY: ai-status ai-check ai-install
ai-status: ## Audit AI CLI paths and versions without installing
	$(ANSIBLE_BIN)/ansible-playbook -i $(AI_INVENTORY) ai-tools.yml $(ARGS) -e '{"ai_tools_audit_only":true}'

ai-check: ## Preview missing AI tools and OpenCode V1 migrations
	$(ANSIBLE_BIN)/ansible-playbook -i $(AI_INVENTORY) ai-tools.yml --check $(ARGS)

ai-install: ## Install selected AI CLIs as the desktop user
	$(ANSIBLE_BIN)/ansible-playbook -i $(AI_INVENTORY) ai-tools.yml $(ARGS)

.PHONY: ai-outdated ai-upgrade ai-verify
ai-outdated: ## Compare installed AI tools with vendor stable releases
ai-upgrade: ## Update eligible AI tools (ARGS=--check previews)
ai-verify: ## Verify AI tool versions and default Hermes gateway
ai-outdated ai-upgrade ai-verify:
	$(ANSIBLE_BIN)/ansible-playbook -i $(AI_INVENTORY) ai-tools.yml $(ARGS) -e ai_tools_action=$(patsubst ai-%,%,$@)

# Explicit target selection keeps normal workstation runs independent of Vagrant.
.PHONY: require-target target-ping target-check target-apply identity-key identity-check
require-target:
	@test -n "$(TARGET)" && test -f "$(TARGET)" || { echo 'Set TARGET to one inventory file.' >&2; exit 2; }

target-ping: require-target ## Test one workstation inventory (TARGET=path)
	$(ANSIBLE_BIN)/ansible -i "$(TARGET)" all -m ansible.builtin.ping $(ARGS)

target-check: require-target ## Preview the selected workstation (TARGET=path)
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --check --diff $(PLAYBOOK) $(ARGS)

target-apply: require-target ## Provision the selected workstation (TARGET=path)
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" $(PLAYBOOK) $(ARGS)

identity-key: ## Interactively prepare a GitHub key on this machine
	./scripts/github-key.zsh

identity-check: require-target ## Inspect public fingerprint and Git configuration (TARGET=path)
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" developer-identity.yml $(ARGS)

.PHONY: cluster-check cluster-install cluster-upgrade
cluster-check: require-target ## Preview the selected Kubernetes, GitOps and Cilium clients
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" cluster-tools.yml --check $(ARGS)

cluster-install: require-target ## Install the selected clients without changing clusters
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" cluster-tools.yml $(ARGS)

cluster-upgrade: require-target ## Refresh selected managed clients to the reviewed versions
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" cluster-tools.yml $(ARGS) -e cluster_tools_upgrade=true

.PHONY: extras-check extras-install extras-upgrade
extras-check: require-target ## Preview optional workstation groups
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" workstation-tools.yml --check $(ARGS)

extras-install: require-target ## Install selected workstation groups
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" workstation-tools.yml $(ARGS)

extras-upgrade: require-target ## Refresh only selected workstation groups
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" workstation-tools.yml $(ARGS) -e workstation_tools_upgrade=true

.PHONY: omlx-check omlx-apply omlx-verify
omlx-check: require-target ## Preview native oMLX setup
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" omlx.yml --check $(ARGS)

omlx-apply: require-target ## Install or reconcile native oMLX
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" omlx.yml $(ARGS)

omlx-verify: require-target ## Check native oMLX without changes
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" omlx.yml --check -e omlx_verify_only=true $(ARGS)
