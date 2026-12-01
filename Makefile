.DEFAULT_GOAL		:=help
SHELL				:=/bin/bash

KEY_VAULT_PURGE_PROTECTION=false
ARM_TEMPLATE_TAG=1.1.6
SERVICE_NAME=apply-for-qts
SERVICE_SHORT=afqts
DOCKER_REPOSITORY = ghcr.io/dfe-digital/apply-for-qualified-teacher-status
# Update this immutable pin when adopting a new github-actions/postgres-tools revision.
POSTGRES_TOOLS_REF ?= 7b17a3f4252f8205a6f3fc14c1eeb8a0a9a26fdd
POSTGRES_TOOLS_REPOSITORY ?= https://github.com/DFE-Digital/github-actions.git
POSTGRES_TOOLS_CACHE_DIR ?= $(CURDIR)/tmp/postgres-tools-$(POSTGRES_TOOLS_REF)
POSTGRES_TOOLS_DIR = $(POSTGRES_TOOLS_CACHE_DIR)/postgres-tools
POSTGRES_TOOLS_SCRIPTS_DIR = $(POSTGRES_TOOLS_DIR)/scripts
export POSTGRES_TOOLS_REF POSTGRES_TOOLS_REPOSITORY POSTGRES_TOOLS_CACHE_DIR POSTGRES_TOOLS_SCRIPTS_DIR

.PHONY: help
help: ## Show this help
	@grep -E '^[a-zA-Z\._\-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'

.PHONY: development
development: test-cluster ## Specify development configuration
	$(eval include global_config/development.sh)
	$(eval DOMAINS_TERRAFORM_BACKEND_KEY=afqtsdomains_dev.tfstate)

.PHONY: review
review: test-cluster ## Specify review configuration
	$(if ${PR_NUMBER},,$(error Missing PR_NUMBER))
	$(eval ENVIRONMENT=pr-${PR_NUMBER})
	$(eval include global_config/review.sh)
	$(eval TERRAFORM_BACKEND_KEY=terraform-$(PR_NUMBER).tfstate)
	$(eval export TF_VAR_app_suffix=-$(PR_NUMBER))
	$(eval export TF_VAR_uploads_storage_account_name=$(AZURE_RESOURCE_PREFIX)afqtsrv$(PR_NUMBER)sa)

.PHONY: test
test: test-cluster ## Specify test configuration
	$(eval include global_config/test.sh)

.PHONY: production
production: set-production-azure-subscription production-cluster ## Specify production configuration
	$(eval include global_config/production.sh)
	$(eval KEY_VAULT_PURGE_PROTECTION=true)

.PHONY: set-test-azure-subscription
set-test-azure-subscription:
	$(eval AZURE_SUBSCRIPTION=s189-teacher-services-cloud-test)
	$(eval AZURE_RESOURCE_PREFIX=s189t01)
	$(eval AZURE_ENV_TAG=Test)

.PHONY: set-production-azure-subscription
set-production-azure-subscription:
	$(eval AZURE_SUBSCRIPTION=s189-teacher-services-cloud-production)
	$(eval AZURE_RESOURCE_PREFIX=s189p01)
	$(eval AZURE_ENV_TAG=Prod)

.PHONY: set-key-vault-names
set-key-vault-names:
	$(eval KEY_VAULT_APPLICATION_NAME=$(AZURE_RESOURCE_PREFIX)-$(SERVICE_SHORT)-$(CONFIG_SHORT)-app-kv)
	$(eval KEY_VAULT_INFRASTRUCTURE_NAME=$(AZURE_RESOURCE_PREFIX)-$(SERVICE_SHORT)-$(CONFIG_SHORT)-inf-kv)

.PHONY: print-application-key-vault-name
print-application-key-vault-name: set-key-vault-names  ## Print the name of the application key vault
	echo ${KEY_VAULT_APPLICATION_NAME}

.PHONY: print-infrastructure-key-vault-name
print-infrastructure-key-vault-name: set-key-vault-names  ## Print the name of the infrastructure key vault
	echo ${KEY_VAULT_INFRASTRUCTURE_NAME}

.PHONY: set-resource-group-name
set-resource-group-name:
	$(eval RESOURCE_GROUP_NAME=$(AZURE_RESOURCE_PREFIX)-$(SERVICE_SHORT)-$(CONFIG_SHORT)-rg)

.PHONY: print-resource-group-name
print-resource-group-name: set-resource-group-name
	echo ${RESOURCE_GROUP_NAME}

.PHONY: set-azure-account
set-azure-account:
	[ "${SKIP_AZURE_LOGIN}" != "true" ] && az account set -s ${AZURE_SUBSCRIPTION} || true

.PHONY: ci
ci:	## Run in automation environment
	$(eval AUTO_APPROVE=-auto-approve)
	$(eval SKIP_AZURE_LOGIN=true)
	$(eval CONFIRM_PRODUCTION=true)

composed-variables: ## Compose variables needed for deployments
	$(eval RESOURCE_GROUP_NAME=${AZURE_RESOURCE_PREFIX}-${SERVICE_SHORT}-${CONFIG_SHORT}-rg)
	$(eval KEYVAULT_NAMES='("${AZURE_RESOURCE_PREFIX}-${SERVICE_SHORT}-${CONFIG_SHORT}-app-kv", "${AZURE_RESOURCE_PREFIX}-${SERVICE_SHORT}-${CONFIG_SHORT}-inf-kv")')
	$(eval STORAGE_ACCOUNT_NAME=$(AZURE_RESOURCE_PREFIX)$(SERVICE_SHORT)tfstate$(CONFIG_SHORT)sa)
	$(eval LOG_ANALYTICS_WORKSPACE_NAME=${AZURE_RESOURCE_PREFIX}-${SERVICE_SHORT}-${CONFIG_SHORT}-log)

airbyte: ## Add airbyte for review apps
	$(if $(PR_NUMBER), , $(error Missing environment variable "PR_NUMBER", Please specify a pr number for your review app))
	$(eval export TF_VAR_pg_airbyte_enabled=true)
	$(eval export TF_VAR_airbyte_enabled=true)
	$(eval export TF_VAR_connection_status=active)

bin/konduit.sh:
	curl -s https://raw.githubusercontent.com/DFE-Digital/teacher-services-cloud/main/scripts/konduit.sh -o bin/konduit.sh \
		&& chmod +x bin/konduit.sh

.PHONY: install-konduit
install-konduit: bin/konduit.sh ## Install the konduit script, for accessing backend services

.PHONY: vendor-modules
vendor-modules:
	rm -rf terraform/application/vendor/modules
	git -c advice.detachedHead=false clone --depth=1 --single-branch --branch ${TERRAFORM_MODULES_TAG} https://github.com/DFE-Digital/terraform-modules.git terraform/application/vendor/modules/dfe-terraform-modules

terraform-init: composed-variables vendor-modules set-azure-account ## Initialize terraform for AKS
	$(if $(DOCKER_IMAGE), , $(eval DOCKER_IMAGE=$(DOCKER_REPOSITORY):main))
	$(eval TERRAFORM_BACKEND_KEY=$(or ${TERRAFORM_BACKEND_KEY},terraform.tfstate))

	terraform -chdir=terraform/application init -upgrade -reconfigure \
		-backend-config=resource_group_name=${RESOURCE_GROUP_NAME} \
		-backend-config=storage_account_name=${STORAGE_ACCOUNT_NAME} \
		-backend-config=key=${TERRAFORM_BACKEND_KEY}

	$(eval export TF_VAR_environment=${ENVIRONMENT})
	$(eval export TF_VAR_azure_resource_prefix=${AZURE_RESOURCE_PREFIX})
	$(eval export TF_VAR_config=${CONFIG})
	$(eval export TF_VAR_config_short=${CONFIG_SHORT})
	$(eval export TF_VAR_service_name=${SERVICE_NAME})
	$(eval export TF_VAR_service_short=${SERVICE_SHORT})
	$(eval export TF_VAR_docker_image=$(DOCKER_IMAGE))
	$(eval export TF_VAR_resource_group_name=${RESOURCE_GROUP_NAME})

.PHONY: terraform-plan
terraform-plan: terraform-init
	terraform -chdir=terraform/application plan ${DETAILED_EXITCODE} -var-file config/$(CONFIG)/variables.tfvars.json

.PHONY: terraform-refresh
terraform-refresh: terraform-init
	terraform -chdir=terraform/application refresh -var-file config/$(CONFIG)/variables.tfvars.json

.PHONY: terraform-apply
terraform-apply: terraform-init
	terraform -chdir=terraform/application apply -var-file config/$(CONFIG)/variables.tfvars.json ${AUTO_APPROVE}

.PHONY: terraform-destroy
terraform-destroy: terraform-init
	terraform -chdir=terraform/application destroy -var-file config/$(CONFIG)/variables.tfvars.json ${AUTO_APPROVE}

.PHONY: set-azure-resource-group-tags
set-azure-resource-group-tags: ##Tags that will be added to resource group on its creation in ARM template
	$(eval RG_TAGS=$(shell echo '{"Portfolio": "Early years and Schools Group", "Parent Business":"Teaching Regulation Agency", "Product" : "Apply for QTS in England", "Service Line": "Teaching Workforce", "Service": "Teacher Services", "Service Offering": "Apply for QTS in England", "Environment" : "$(AZURE_ENV_TAG)"}' | jq . ))

.PHONY: set-what-if
set-what-if:
	$(eval WHAT_IF=--what-if)

.PHONY: check-auto-approve
check-auto-approve:
	$(if $(AUTO_APPROVE), , $(error can only run with AUTO_APPROVE))

.PHONY: arm-deployment
arm-deployment: composed-variables set-azure-account
	$(if ${DISABLE_KEYVAULTS},, $(eval KV_ARG=keyVaultNames=${KEYVAULT_NAMES}))
	$(if ${ENABLE_KV_DIAGNOSTICS}, $(eval KV_DIAG_ARG=enableDiagnostics=${ENABLE_KV_DIAGNOSTICS} logAnalyticsWorkspaceName=${LOG_ANALYTICS_WORKSPACE_NAME}),)

	az deployment sub create --name "resourcedeploy-tsc-$(shell date +%Y%m%d%H%M%S)" \
		-l "${REGION}" --template-uri "https://raw.githubusercontent.com/DFE-Digital/tra-shared-services/${ARM_TEMPLATE_TAG}/azure/resourcedeploy.json" \
		--parameters "resourceGroupName=${RESOURCE_GROUP_NAME}" 'tags=${RG_TAGS}' \
		"tfStorageAccountName=${STORAGE_ACCOUNT_NAME}" "tfStorageContainerName=terraform-state" \
		${KV_ARG} \
		${KV_DIAG_ARG} \
		"enableKVPurgeProtection=${KV_PURGE_PROTECTION}" \
		${WHAT_IF}

deploy-arm-resources: arm-deployment ## Validate ARM resource deployment. Usage: make domains validate-arm-resources

validate-arm-resources: set-what-if arm-deployment ## Validate ARM resource deployment. Usage: make domains validate-arm-resources

.PHONY: deploy-azure-resources
deploy-azure-resources: check-auto-approve arm-deployment # make development deploy-azure-resources AUTO_APPROVE=1

.PHONY: validate-azure-resources
validate-azure-resources: set-what-if arm-deployment # make development validate-azure-resources

.PHONY: domains-arm-deployment
domains-arm-deployment: set-azure-account set-azure-resource-group-tags
	az deployment sub create -l "UK South" --template-uri "https://raw.githubusercontent.com/DFE-Digital/tra-shared-services/${ARM_TEMPLATE_TAG}/azure/resourcedeploy.json" \
		--name "afqtsdomains-$(shell date +%Y%m%d%H%M%S)" --parameters "resourceGroupName=${AZURE_RESOURCE_PREFIX}-afqtsdomains-rg" 'tags=${RG_TAGS}' \
			"tfStorageAccountName=${AZURE_RESOURCE_PREFIX}afqtsdomainstf" "tfStorageContainerName=afqtsdomains-tf"  "keyVaultName=${AZURE_RESOURCE_PREFIX}-afqtsdomains-kv" ${WHAT_IF}

.PHONY: validate-azure-domains-resources
validate-azure-domains-resources: set-production-azure-subscription set-what-if domains-arm-deployment # make deploy-azure-domains-resources AUTO_APPROVE=1

.PHONY: deploy-azure-domains-resources
deploy-azure-domains-resources: set-production-azure-subscription check-auto-approve domains-arm-deployment # make validate-azure-domains-resources

.PHONY: vendor-domain-infra-modules
vendor-domain-infra-modules:
	rm -rf terraform/domains/infrastructure/vendor/modules/domains
	$(eval include global_config/domains.sh)
	git -c advice.detachedHead=false clone --depth=1 --single-branch --branch ${TERRAFORM_MODULES_TAG} https://github.com/DFE-Digital/terraform-modules.git terraform/domains/infrastructure/vendor/modules/domains

domains-infra-init: set-production-azure-subscription vendor-domain-infra-modules set-azure-account ## make domains-infra-init -  terraform init for dns core resources, eg Main FrontDoor resource
	terraform -chdir=terraform/domains/infrastructure init -reconfigure -upgrade

domains-infra-plan: domains-infra-init ## terraform plan for dns core resources
	terraform -chdir=terraform/domains/infrastructure plan ${DETAILED_EXITCODE} -var-file config/zones.tfvars.json

domains-infra-apply: domains-infra-init ## terraform apply for dns core resources
	terraform -chdir=terraform/domains/infrastructure apply -var-file config/zones.tfvars.json ${AUTO_APPROVE}

.PHONY: vendor-domain-modules
vendor-domain-modules:
	rm -rf terraform/domains/environment_domains/vendor/modules/domains
	git -c advice.detachedHead=false clone --depth=1 --single-branch --branch ${TERRAFORM_MODULES_TAG} https://github.com/DFE-Digital/terraform-modules.git terraform/domains/environment_domains/vendor/modules/domains

domains-init: set-production-azure-subscription vendor-domain-modules set-azure-account ## terraform init for dns resources: make <env>  domains-init
	terraform -chdir=terraform/domains/environment_domains init -upgrade -reconfigure -backend-config=key=$(or $(DOMAINS_TERRAFORM_BACKEND_KEY),afqtsdomains_$(CONFIG).tfstate)

domains-plan: domains-init  ## terraform plan for dns resources, eg dev.<domain_name> dns records and frontdoor routing
	terraform -chdir=terraform/domains/environment_domains plan ${DETAILED_EXITCODE} -var-file config/$(CONFIG).tfvars.json

domains-apply: domains-init ## terraform apply for dns resources
	terraform -chdir=terraform/domains/environment_domains apply -var-file config/$(CONFIG).tfvars.json ${AUTO_APPROVE}

domains-destroy: domains-init ## terraform destroy for dns resources
	terraform -chdir=terraform/domains/environment_domains destroy -var-file config/$(CONFIG).tfvars.json

test-cluster:
	$(eval CLUSTER_RESOURCE_GROUP_NAME=s189t01-tsc-ts-rg)
	$(eval CLUSTER_NAME=s189t01-tsc-test-aks)

production-cluster:
	$(eval CLUSTER_RESOURCE_GROUP_NAME=s189p01-tsc-pd-rg)
	$(eval CLUSTER_NAME=s189p01-tsc-production-aks)

get-cluster-credentials: set-azure-account
	az aks get-credentials --overwrite-existing -g ${CLUSTER_RESOURCE_GROUP_NAME} -n ${CLUSTER_NAME}
	kubelogin convert-kubeconfig -l $(if ${AAD_LOGIN_METHOD},${AAD_LOGIN_METHOD},azurecli)

maintenance-image-push: ## Build and push maintenance page image: make production maintenance-image-push GITHUB_TOKEN=x [MAINTENANCE_IMAGE_TAG=y]
	$(if ${GITHUB_TOKEN},, $(error Provide a valid Github token with write:packages permissions as GITHUB_TOKEN variable))
	$(if ${MAINTENANCE_IMAGE_TAG},, $(eval export MAINTENANCE_IMAGE_TAG=$(shell date +%s)))
	docker build -t ghcr.io/dfe-digital/apply-for-qualified-teacher-status-maintenance:${MAINTENANCE_IMAGE_TAG} maintenance_page
	echo ${GITHUB_TOKEN} | docker login ghcr.io -u USERNAME --password-stdin
	docker push ghcr.io/dfe-digital/apply-for-qualified-teacher-status-maintenance:${MAINTENANCE_IMAGE_TAG}

maintenance-fail-over: get-cluster-credentials ## Fail main app over to the maintenance page. Requires an existing maintenance docker image: make production maintenance-fail-over MAINTENANCE_IMAGE_TAG=y. See https://github.com/DFE-Digital/teacher-services-cloud/blob/main/documentation/maintenance-page.md#github-token
	$(eval export CONFIG)
	./maintenance_page/scripts/failover.sh

enable-maintenance: maintenance-image-push maintenance-fail-over ## Build, push, fail over: make production enable-maintenance GITHUB_TOKEN=x [MAINTENANCE_IMAGE_TAG=y]

disable-maintenance: get-cluster-credentials ## Fail back to the main app: make production disable-maintenance
	$(eval export CONFIG)
	./maintenance_page/scripts/failback.sh

set-pgserver:
	$(eval SERVERNAME=${AZURE_RESOURCE_PREFIX}-${SERVICE_SHORT}-${CONFIG_SHORT}-pg)

list-pglogs: composed-variables set-pgserver set-azure-account
	az postgres flexible-server server-logs list --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME}

download-pglogs: composed-variables set-pgserver set-azure-account
	$(if $(LOG_NAME), , $(error Please specify a LOG_NAME for download))
	az postgres flexible-server server-logs download --name ${LOG_NAME} --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME}
	ls -l $(LOG_NAME)*

enable-pglogs: composed-variables set-pgserver set-azure-account
	echo "Enabling server logs for PostgreSQL server ${SERVERNAME}"
	echo "Current Value"
	az postgres flexible-server parameter show --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME} --name logfiles.download_enable --query value
	echo "Setting Value"
	az postgres flexible-server parameter set --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME} --name logfiles.download_enable --value on
	echo "New Value"
	az postgres flexible-server parameter show --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME} --name logfiles.download_enable --query value

disable-pglogs: composed-variables set-pgserver set-azure-account
	echo "Current Value"
	az postgres flexible-server parameter show --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME} --name logfiles.download_enable --query value
	echo "Setting Value"
	az postgres flexible-server parameter set --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME} --name logfiles.download_enable --value off
	echo "New Value"
	az postgres flexible-server parameter show --resource-group ${RESOURCE_GROUP_NAME} --server-name ${SERVERNAME} --name logfiles.download_enable --query value

show-service: get-cluster-credentials
	$(if $(PR_NUMBER), $(eval export DSUFFIX="-${ENVIRONMENT}-${PR_NUMBER}"), $(eval export DSUFFIX="-${CONFIG}") )
	$(eval NAMESPACE=$(shell jq -r '.namespace' terraform/aks/config/$(CONFIG).tfvars.json))
	echo "Show service deployments"
	kubectl -n ${NAMESPACE} get deployment/${SERVICE_NAME}${DSUFFIX}
	kubectl -n ${NAMESPACE} get deployment/${SERVICE_NAME}${DSUFFIX}-worker

scale-app: get-cluster-credentials
	$(if $(PR_NUMBER), $(eval export DSUFFIX="-${ENVIRONMENT}-${PR_NUMBER}"), $(eval export DSUFFIX="-${CONFIG}") )
	$(if $(REPLICAS),,$(error Missing REPLICAS))
	$(eval NAMESPACE=$(shell jq -r '.namespace' terraform/aks/config/$(CONFIG).tfvars.json))
	echo "Scaling app to ${REPLICAS}"
	kubectl -n ${NAMESPACE} scale deployment/${SERVICE_NAME}${DSUFFIX} --replicas ${REPLICAS}

scale-worker: get-cluster-credentials
	$(if $(PR_NUMBER), $(eval export DSUFFIX="-${ENVIRONMENT}-${PR_NUMBER}"), $(eval export DSUFFIX="-${CONFIG}") )
	$(if $(REPLICAS),,$(error Missing REPLICAS))
	$(eval NAMESPACE=$(shell jq -r '.namespace' terraform/aks/config/$(CONFIG).tfvars.json))
	echo "Scaling worker to ${REPLICAS}"
	kubectl -n ${NAMESPACE} scale deployment/${SERVICE_NAME}${DSUFFIX}-worker --replicas ${REPLICAS}

.PHONY: postgres-tools-action-inputs
postgres-tools-action-inputs: ## Print resource names for the PostgreSQL tools action
	@set -eu; \
	case "$(CONFIG)" in \
		test|production) ;; \
		*) echo "Unknown PostgreSQL environment: $(CONFIG)" >&2; exit 1 ;; \
	esac; \
	. "global_config/$(CONFIG).sh"; \
	SERVICE_NAME="$(SERVICE_NAME)"; \
	SERVICE_SHORT="$(SERVICE_SHORT)"; \
	TF_VARS_FILE="terraform/application/config/$${CONFIG}/variables.tfvars.json"; \
	CLUSTER=$$(jq -er '.cluster' "$$TF_VARS_FILE"); \
	NAMESPACE=$$(jq -er '.namespace' "$$TF_VARS_FILE"); \
	case "$$CLUSTER" in \
		test) CLUSTER_RG="s189t01-tsc-ts-rg"; CLUSTER_NAME="s189t01-tsc-test-aks" ;; \
		platform-test) CLUSTER_RG="s189t01-tsc-pt-rg"; CLUSTER_NAME="s189t01-tsc-platform-test-aks" ;; \
		production) CLUSTER_RG="s189p01-tsc-pd-rg"; CLUSTER_NAME="s189p01-tsc-production-aks" ;; \
		*) echo "Unknown cluster: $$CLUSTER" >&2; exit 1 ;; \
	esac; \
	if [ -n "$${AZURE_RESOURCE_PREFIX:-}" ]; then \
		RESOURCE_PREFIX="$$AZURE_RESOURCE_PREFIX"; \
	elif [ -n "$${RESOURCE_NAME_PREFIX:-}" ]; then \
		RESOURCE_PREFIX="$$RESOURCE_NAME_PREFIX"; \
	else \
		echo "Unable to determine resource prefix" >&2; exit 1; \
	fi; \
	STORAGE_ACCOUNT_NAME="$${RESOURCE_PREFIX}$${SERVICE_SHORT}dbbkp$${CONFIG_SHORT}sa"; \
	DEPLOYMENT_NAME="$${SERVICE_NAME}-$${CONFIG}"; \
	DB_TOOLS_POD_NAME="$${DEPLOYMENT_NAME}-postgres-db-tools-pod"; \
	printf 'cluster_name=%s\n' "$$CLUSTER_NAME"; \
	printf 'cluster_rg=%s\n' "$$CLUSTER_RG"; \
	printf 'namespace=%s\n' "$$NAMESPACE"; \
	printf 'storage_account_name=%s\n' "$$STORAGE_ACCOUNT_NAME"; \
	printf 'deployment_name=%s\n' "$$DEPLOYMENT_NAME"; \
	printf 'db_tools_pod_name=%s\n' "$$DB_TOOLS_POD_NAME"; \
	printf 'container_name=database-backup\n'

.PHONY: postgres-tools-fetch
postgres-tools-fetch:
	@set -eu; \
	case "$$POSTGRES_TOOLS_REF" in *[!0-9a-f]*|'') echo "POSTGRES_TOOLS_REF must be a full 40-character commit SHA" >&2; exit 1 ;; esac; \
	[ "$${#POSTGRES_TOOLS_REF}" -eq 40 ] || { echo "POSTGRES_TOOLS_REF must be a full 40-character commit SHA" >&2; exit 1; }; \
	if [ -e "$$POSTGRES_TOOLS_CACHE_DIR" ] && [ ! -d "$$POSTGRES_TOOLS_CACHE_DIR/.git" ]; then \
		echo "PostgreSQL tools cache exists but is not a git checkout: $$POSTGRES_TOOLS_CACHE_DIR" >&2; exit 1; \
	fi; \
	if [ ! -d "$$POSTGRES_TOOLS_CACHE_DIR/.git" ]; then \
		git clone --no-checkout --filter=blob:none --depth=1 "$$POSTGRES_TOOLS_REPOSITORY" "$$POSTGRES_TOOLS_CACHE_DIR"; \
	fi; \
	current_ref=$$(git -C "$$POSTGRES_TOOLS_CACHE_DIR" rev-parse HEAD 2>/dev/null || true); \
	if [ "$$current_ref" != "$$POSTGRES_TOOLS_REF" ]; then \
		git -C "$$POSTGRES_TOOLS_CACHE_DIR" fetch --depth=1 origin "$$POSTGRES_TOOLS_REF"; \
	fi; \
	if [ "$$current_ref" != "$$POSTGRES_TOOLS_REF" ] || [ ! -f "$$POSTGRES_TOOLS_SCRIPTS_DIR/db-backup.sh" ]; then \
		git -C "$$POSTGRES_TOOLS_CACHE_DIR" checkout --detach "$$POSTGRES_TOOLS_REF"; \
	fi; \
	for script in common.sh cleanup-db-tools-pod.sh create-backup-secret.sh create-db-tools-pod.sh db-backup.sh db-list-backups.sh db-restore.sh db-restore-custom-target.sh; do \
		test -f "$$POSTGRES_TOOLS_SCRIPTS_DIR/$$script" || { echo "Missing PostgreSQL tools script in the pinned revision: $$script" >&2; exit 1; }; \
	done; \
	test -f "$$POSTGRES_TOOLS_CACHE_DIR/postgres-tools/templates/db-pod.yaml.tpl" || { echo "PostgreSQL tools pod template is missing from the pinned revision" >&2; exit 1; }

.PHONY: postgres-tools-validate-config
postgres-tools-validate-config:
	@case "$(CONFIG)" in \
		test|production) ;; \
		*) echo "Unknown PostgreSQL environment: $(CONFIG)" >&2; exit 1 ;; \
	esac

.PHONY: postgres-tools-common-vars
postgres-tools-common-vars: postgres-tools-validate-config postgres-tools-fetch get-cluster-credentials
	$(eval POSTGRES_TOOLS_TF_VARS_FILE=terraform/application/config/$(CONFIG)/variables.tfvars.json)
	$(eval POSTGRES_TOOLS_NAMESPACE=$(shell jq -er '.namespace' "$(POSTGRES_TOOLS_TF_VARS_FILE)"))
	$(eval POSTGRES_TOOLS_DEPLOYMENT_NAME=$(SERVICE_NAME)-$(CONFIG))
	$(eval POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME=$(AZURE_RESOURCE_PREFIX)$(SERVICE_SHORT)dbbkp$(CONFIG_SHORT)sa)
	$(eval POSTGRES_TOOLS_DB_TOOLS_POD_NAME=$(POSTGRES_TOOLS_DEPLOYMENT_NAME)-postgres-db-tools-pod)
	$(eval POSTGRES_TOOLS_CONTAINER_NAME=database-backup)
	$(eval POSTGRES_TOOLS_EXPIRY=$(shell python3 -c 'from datetime import datetime,timedelta,timezone; print((datetime.now(timezone.utc)+timedelta(hours=2)).strftime("%Y-%m-%dT%H:%MZ"))'))

.PHONY: postgres-tools-check-single-pod
postgres-tools-check-single-pod: postgres-tools-common-vars
	@if kubectl get pod "$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" -n "$(POSTGRES_TOOLS_NAMESPACE)" >/dev/null 2>&1; then \
		echo "DB tools pod already exists; clean it up before starting another operation." >&2; \
		exit 1; \
	fi

.PHONY: postgres-tools-prepare-backup
postgres-tools-prepare-backup: postgres-tools-common-vars
	$(eval POSTGRES_TOOLS_TODAY=$(shell date +"%F_%H%M%S"))
	$(eval POSTGRES_TOOLS_BLOB_URL=https://$(POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME).blob.core.windows.net/$(POSTGRES_TOOLS_CONTAINER_NAME)/postgres-backup-$(POSTGRES_TOOLS_TODAY).sql)
	@STORAGE_ACCOUNT_NAME="$(POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME)" \
	CONTAINER_NAME="$(POSTGRES_TOOLS_CONTAINER_NAME)" \
	NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	EXPIRY="$(POSTGRES_TOOLS_EXPIRY)" \
	BLOB_URL="$(POSTGRES_TOOLS_BLOB_URL)" \
	SAS_PERMISSIONS=cw \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/create-backup-secret.sh"

.PHONY: postgres-tools-prepare-list
postgres-tools-prepare-list: postgres-tools-common-vars
	$(eval POSTGRES_TOOLS_BLOB_URL=https://$(POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME).blob.core.windows.net/$(POSTGRES_TOOLS_CONTAINER_NAME))
	@STORAGE_ACCOUNT_NAME="$(POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME)" \
	CONTAINER_NAME="$(POSTGRES_TOOLS_CONTAINER_NAME)" \
	NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	EXPIRY="$(POSTGRES_TOOLS_EXPIRY)" \
	BLOB_URL="$(POSTGRES_TOOLS_BLOB_URL)" \
	SAS_PERMISSIONS=rl \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/create-backup-secret.sh"

.PHONY: postgres-tools-validate-restore
postgres-tools-validate-restore:
	@test -n "$(RESTORE_FILE)" || { echo "Missing RESTORE_FILE" >&2; exit 1; }

.PHONY: postgres-tools-prepare-restore
postgres-tools-prepare-restore: postgres-tools-validate-restore postgres-tools-common-vars
	$(eval POSTGRES_TOOLS_BLOB_URL=https://$(POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME).blob.core.windows.net/$(POSTGRES_TOOLS_CONTAINER_NAME)/$(RESTORE_FILE))
	@STORAGE_ACCOUNT_NAME="$(POSTGRES_TOOLS_STORAGE_ACCOUNT_NAME)" \
	CONTAINER_NAME="$(POSTGRES_TOOLS_CONTAINER_NAME)" \
	NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	EXPIRY="$(POSTGRES_TOOLS_EXPIRY)" \
	BLOB_URL="$(POSTGRES_TOOLS_BLOB_URL)" \
	SAS_PERMISSIONS=r \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/create-backup-secret.sh"

.PHONY: postgres-tools-create-pod
postgres-tools-create-pod: postgres-tools-common-vars
	@set -euo pipefail; \
	secret_ref_name=$$(kubectl get deployment "$(POSTGRES_TOOLS_DEPLOYMENT_NAME)" -n "$(POSTGRES_TOOLS_NAMESPACE)" -o json | jq -er '.spec.template.spec.containers[].envFrom[]?.secretRef?.name // empty' | head -1); \
	if [ -z "$$secret_ref_name" ]; then echo "Unable to determine SECRET_REF_NAME for $(POSTGRES_TOOLS_DEPLOYMENT_NAME)" >&2; exit 1; fi; \
	NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	DB_TOOLS_POD_NAME="$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" \
	SECRET_REF_NAME="$$secret_ref_name" \
	TEMPLATE_FILE="$(POSTGRES_TOOLS_DIR)/templates/db-pod.yaml.tpl" \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/create-db-tools-pod.sh"

.PHONY: postgres-tools-cleanup
postgres-tools-cleanup: postgres-tools-common-vars
	@NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	DB_TOOLS_POD_NAME="$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/cleanup-db-tools-pod.sh"

.PHONY: postgres-tools-validate-custom-restore
postgres-tools-validate-custom-restore:
	@set -eu; \
	[ -n "$(DESTINATION_SERVER)" ] || { echo "Missing DESTINATION_SERVER" >&2; exit 1; }; \
	[ -n "$(DESTINATION_DATABASE)" ] || { echo "Missing DESTINATION_DATABASE" >&2; exit 1; }

.PHONY: postgres-tools-backup postgres-tools-list-backups postgres-tools-restore postgres-tools-restore-custom
.NOTPARALLEL: postgres-tools-backup postgres-tools-list-backups postgres-tools-restore postgres-tools-restore-custom
postgres-tools-backup: postgres-tools-check-single-pod postgres-tools-prepare-backup postgres-tools-create-pod ## Back up the configured PostgreSQL database
	@NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	DB_TOOLS_POD_NAME="$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" \
	CLEANUP_DB_TOOLS_POD=true \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/db-backup.sh"

postgres-tools-list-backups: postgres-tools-check-single-pod postgres-tools-prepare-list postgres-tools-create-pod ## List available PostgreSQL backups
	@NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	DB_TOOLS_POD_NAME="$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" \
	CLEANUP_DB_TOOLS_POD=true \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/db-list-backups.sh"

postgres-tools-restore: postgres-tools-validate-restore postgres-tools-check-single-pod postgres-tools-prepare-restore postgres-tools-create-pod ## Restore a backup to the configured PostgreSQL database
	@NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	DB_TOOLS_POD_NAME="$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" \
	CLEANUP_DB_TOOLS_POD=true \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/db-restore.sh"

postgres-tools-restore-custom: postgres-tools-validate-restore postgres-tools-validate-custom-restore postgres-tools-check-single-pod postgres-tools-prepare-restore postgres-tools-create-pod ## Restore a backup to a custom PostgreSQL database
	@NAMESPACE="$(POSTGRES_TOOLS_NAMESPACE)" \
	DB_TOOLS_POD_NAME="$(POSTGRES_TOOLS_DB_TOOLS_POD_NAME)" \
	DESTINATION_SERVER="$(DESTINATION_SERVER)" \
	DESTINATION_DATABASE="$(DESTINATION_DATABASE)" \
	CLEANUP_DB_TOOLS_POD=true \
	bash "$(POSTGRES_TOOLS_SCRIPTS_DIR)/db-restore-custom-target.sh"
