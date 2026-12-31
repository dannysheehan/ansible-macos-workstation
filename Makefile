# One workstation per invocation. Makefile.local is a trusted, untracked override.
.DEFAULT_GOAL := help
-include Makefile.local
INVENTORY ?= inventory/local
target_origin := $(origin TARGET)
TARGET ?= $(INVENTORY)
ifeq ($(origin INVENTORY),command line)
TARGET := $(INVENTORY)
endif
# A saved or explicit target wins over an old AI_INVENTORY export.
# Make still gives an explicit command-line AI_INVENTORY highest priority.
ifneq ($(target_origin),undefined)
AI_INVENTORY := $(TARGET)
else ifeq ($(origin INVENTORY),command line)
AI_INVENTORY := $(TARGET)
else
AI_INVENTORY ?= $(TARGET)
endif

.PHONY: help setup install-requirements inventory ping bootstrap syntax lint test check apply smoke apply-smoke
PLAYBOOK ?= playbook.yaml
ANSIBLE_BIN ?= .venv/bin
export PYTHONWARNINGS ?= ignore:DSA is deprecated and support will be removed in a future release. Use a more modern signature algorithm.:UserWarning:ansible._internal._ssh._ssh_agent
SOCKET_FIREWALL ?= 0
ifeq ($(SOCKET_FIREWALL),1)
UV_INSTALL = "$(HOME)/.local/bin/sfw" uv
else ifeq ($(SOCKET_FIREWALL),0)
UV_INSTALL = uv
else
$(error SOCKET_FIREWALL must be 0 or 1)
endif
ARGS ?=

# Keep combined apply and verification in sequence even with make -j.
.NOTPARALLEL:
.PHONY: doctor plan target-plan smoke require-ai-target
inventory ping syntax check apply smoke: require-target
ai-status ai-check ai-install ai-outdated ai-upgrade ai-verify: require-ai-target

require-ai-target:
	@test -n "$(AI_INVENTORY)" && test -f "$(AI_INVENTORY)" || { echo 'Missing AI inventory. Check TARGET and AI_INVENTORY.'; exit 2; }

doctor: require-target ## Inspect the selected host, profile and tool availability
	@test -x "$(ANSIBLE_BIN)/ansible-playbook" || { echo 'Controller missing. Run make setup first.'; exit 2; }
	@echo "Inventory: $(TARGET) | AI inventory: $(AI_INVENTORY)"
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" doctor.yml --check $(ARGS)

plan: require-target ## Show selected packages and features without installing
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" workstation-plan.yml --check $(ARGS)

target-plan: plan ## Alias for plan

help: ## Show available commands
	@awk -F ':.*## ' '/^[a-zA-Z0-9_-]+:.*## / {printf "  %-24s %s\n", $$1, $$2}' Makefile

.PHONY: lock lock-check lock-update
lock: ## Refresh controller lock, keeping compatible pins
	python3 -I scripts/python-lock.py --write $(if $(filter 1,$(SOCKET_FIREWALL)),--socket)

lock-update: ## Re-resolve eligible controller dependencies
	python3 -I scripts/python-lock.py --write --upgrade $(if $(filter 1,$(SOCKET_FIREWALL)),--socket)

lock-check: ## Verify input fingerprint and hashed pins offline
	python3 -I scripts/python-lock.py

setup: lock-check ## Create this repository's controller virtual environment
ifeq ($(SOCKET_FIREWALL),1)
	@test -x "$(HOME)/.local/bin/sfw" || { echo "Socket selected but ~/.local/bin/sfw is missing. Install the pinned release first." >&2; exit 1; }
endif
	uv venv --allow-existing .venv
	$(UV_INSTALL) pip install --python .venv/bin/python --only-binary=:all: --require-hashes -r requirements.lock
	$(MAKE) install-requirements

install-requirements: ## Install SHA-pinned Ansible collections from upstream Git
	@command -v git >/dev/null || { echo 'git is required to install collections from upstream Git.' >&2; exit 1; }
	ANSIBLE_COLLECTIONS_PATH="$(CURDIR)/.ansible/collections" $(ANSIBLE_BIN)/python scripts/install-collections.py $(ANSIBLE_BIN)/ansible-galaxy -p .ansible/collections

inventory: ## Inspect target inventory
	$(ANSIBLE_BIN)/ansible-inventory -i "$(TARGET)" --graph

ping: ## Verify Ansible can connect to the Mac
	$(ANSIBLE_BIN)/ansible -i "$(TARGET)" all -m ansible.builtin.ping $(ARGS)

bootstrap: ping ## Verify the existing Mac is ready for deployment

syntax: ## Check deployment and verification playbooks
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --syntax-check $(PLAYBOOK) $(ARGS)
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --syntax-check doctor.yml
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --syntax-check workstation-plan.yml
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --syntax-check verify.yaml $(ARGS)
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --syntax-check ai-tools.yml

lint: ## Run Ansible lint, YAML lint and compatibility Ruby syntax checks
	@PATH="$(abspath $(ANSIBLE_BIN)):$(PATH)" $(ANSIBLE_BIN)/ansible-lint --offline playbook.yaml doctor.yml workstation-plan.yml ai-tools.yml verify.yaml tests/package-selection.yml
	$(ANSIBLE_BIN)/yamllint .
	@for file in roles/homebrew/files/compat-tap/Formula/*.rb roles/homebrew/files/compat-tap/Casks/*.rb; do ruby -c "$$file" || exit; done

test: test-runner ## Check the Brewfile and run offline package-selection tests
	$(ANSIBLE_BIN)/python -B roles/omlx/tests/test_configure.py
	$(ANSIBLE_BIN)/python -B tests/cask-auth.py
	$(ANSIBLE_BIN)/ansible-playbook -i localhost, -c local tests/workstation-tools.yml
	ruby scripts/generate-brewfile.rb --check
	$(ANSIBLE_BIN)/ansible-playbook -i localhost, -c local tests/package-selection.yml
	$(ANSIBLE_BIN)/ansible-playbook -i localhost, -c local tests/vagrant.yml --check
	$(ANSIBLE_BIN)/ansible-playbook -i localhost, -c local tests/vagrant.yml

check: ## Preview changes on the Mac
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" --check --diff $(PLAYBOOK) $(ARGS)

apply: ## Deploy the workstation through Ansible
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" $(PLAYBOOK) $(ARGS)

smoke: ## Verify installed core commands on the Mac
	$(ANSIBLE_BIN)/ansible-playbook -i "$(TARGET)" verify.yaml $(ARGS)

apply-smoke: apply smoke ## Deploy and verify the core workstation

.PHONY: ai-status ai-check ai-install
ai-status: ## Audit AI CLI paths and versions without installing
	$(ANSIBLE_BIN)/ansible-playbook -i "$(AI_INVENTORY)" ai-tools.yml $(ARGS) -e '{"ai_tools_audit_only":true}'

ai-check: ## Preview missing AI tools and OpenCode V1 migrations
	$(ANSIBLE_BIN)/ansible-playbook -i "$(AI_INVENTORY)" ai-tools.yml --check $(ARGS)

ai-install: ## Install selected AI CLIs as the desktop user
	$(ANSIBLE_BIN)/ansible-playbook -i "$(AI_INVENTORY)" ai-tools.yml $(ARGS)

.PHONY: ai-outdated ai-upgrade ai-verify
ai-outdated: ## Compare installed AI tools with vendor stable releases
ai-upgrade: ## Update eligible AI tools (ARGS=--check previews)
ai-verify: ## Verify AI tool versions and default Hermes gateway
ai-outdated ai-upgrade ai-verify:
	$(ANSIBLE_BIN)/ansible-playbook -i "$(AI_INVENTORY)" ai-tools.yml $(ARGS) -e ai_tools_action=$(patsubst ai-%,%,$@)


.PHONY: require-target target-ping target-check target-apply identity-key identity-check
require-target:
	@test -n "$(TARGET)" && test -f "$(TARGET)" || { echo 'Missing inventory. Set TARGET to an existing inventory file.' >&2; exit 2; }

target-ping: ping ## Alias for ping
target-check: check ## Alias for check
target-apply: apply ## Alias for apply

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

.PHONY: parity
PEER ?= ../ansible-ubuntu-workstation
parity: ## Compare shared settings against the other checkout (PEER=path)
	$(ANSIBLE_BIN)/python scripts/check-parity.py "$(PEER)"

.PHONY: hooks-install hooks-check hooks-update hooks-uninstall
hooks-install: ## Prepare hooks for this trusted checkout only
	@for tool in gitleaks shellcheck zsh pre-commit; do command -v "$$tool" >/dev/null || { echo "Missing $$tool"; exit 1; }; done
	pre-commit install-hooks
	pre-commit install

hooks-check: ## Run repository checks without installing Git hooks
	pre-commit run --all-files

hooks-update: ## Refresh frozen hook revisions for review
	pre-commit autoupdate --freeze

hooks-uninstall: ## Restore the previous pre-commit hook if present
	pre-commit uninstall

.PHONY: test-runner integration-plan integration e2e-plan e2e
export BOX PROVIDER PROFILE
test-runner: ## Exercise test routing and cleanup without creating guests
	python3 -B tests/runner_test.py

integration-plan: ## Preview isolated integration targets
integration: ## Run disposable provisioning tests
e2e-plan: ## Preview disposable machines and profiles
e2e: ## Provision, repeat, restart and verify disposable machines
integration-plan integration e2e-plan e2e:
	@python3 -B tests/runner.py $@
