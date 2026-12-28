.PHONY: up down init validate plan plan-all-regions policy policy-fix-fmt policy-lint policy-test apply destroy

REGION ?= mx
TARGET := localstack

ifeq ($(TARGET),localstack)
TF := lstk terraform -chdir=clara-iac
INIT_ARGS :=
else ifeq ($(TARGET),aws)
ifndef AWS_PROFILE
$(error TARGET=aws needs AWS_PROFILE)
endif
ifndef STATE_BUCKET
$(error TARGET=aws needs STATE_BUCKET)
endif
# required to avoid collisions with LocalStack data folder at clara-iac/.terraform/
TF := TF_DATA_DIR="$(HOME)/.terraform-clara-aws" terraform -chdir=clara-iac
INIT_ARGS := -backend-config=bucket=$(STATE_BUCKET) -backend-config=use_lockfile=true -backend-config=encrypt=true

else
$(error TARGET must be localstack or aws)
endif

POLICY_MOUNT := --rm --network none -v "$(CURDIR)/clara-iac/policy:/policy:ro"
OPA := docker run $(POLICY_MOUNT) openpolicyagent/opa:1.23.3

up:
	docker compose up -d --wait

down:
	docker compose down

init:
	$(TF) init -input=false $(INIT_ARGS)

validate:
	$(TF) fmt -check -recursive
	$(TF) validate

plan:
	$(TF) workspace select -or-create $(REGION)
	$(TF) plan -input=false -var-file=regions/$(REGION).tfvars

plan-all-regions:
	$(MAKE) plan REGION=mx
	$(MAKE) plan REGION=br

policy:
	$(TF) workspace select -or-create $(REGION)
	$(TF) plan -input=false -var-file=regions/$(REGION).tfvars -out=$(REGION).tfplan
	$(TF) show -json $(REGION).tfplan > clara-iac/$(REGION).tfplan.json
	docker compose run --rm policy $(REGION).tfplan.json

policy-fix-fmt:
	docker run --rm --network none -v "$(CURDIR)/clara-iac/policy:/policy" openpolicyagent/opa:1.23.3 fmt --write /policy

# verify syntax, formatting and style
policy-lint:
	$(OPA) check --strict /policy
	$(OPA) fmt --diff --fail /policy

policy-test:
	docker compose run --rm --entrypoint conftest policy verify --policy policy

apply:
	$(TF) workspace select -or-create $(REGION)
	$(TF) apply -var-file=regions/$(REGION).tfvars

destroy:
	$(TF) workspace select -or-create $(REGION)
	$(TF) destroy -var-file=regions/$(REGION).tfvars
