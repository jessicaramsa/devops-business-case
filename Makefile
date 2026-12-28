.PHONY: up down init validate plan plan-all-regions policy policy-lint policy-test apply destroy

REGION ?= mx
TF := lstk terraform -chdir=clara-iac
POLICY_MOUNT := --rm --network none -v "$(CURDIR)/clara-iac/policy:/policy:ro"
OPA := docker run $(POLICY_MOUNT) openpolicyagent/opa:1.23.3

up:
	docker compose up -d --wait

down:
	docker compose down

init:
	$(TF) init -input=false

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

# verify Rego syntax, formatting and style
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
	$(TF) workspace select -or-create $(REGION)
	$(TF) destroy -var-file=regions/$(REGION).tfvars
