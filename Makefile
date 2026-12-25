TF = terraform -chdir=terraform
export TF_VAR_location = $(AZ_LOCATION)
export TF_VAR_admin_cidr = $(ADMIN_CIDR)
export ARM_SUBSCRIPTION_ID = $(shell az account show --query id -o tsv)
bootstrap:
	az group create -n rg-ecomflow-state -l $(AZ_LOCATION)
	az storage account create -n $(TF_STATE_ACCOUNT) -g rg-ecomflow-state -l $(AZ_LOCATION) --sku Standard_LRS
	az storage container create -n tfstate --account-name $(TF_STATE_ACCOUNT)
init:
	$(TF) init -reconfigure -backend-config="storage_account_name=$(TF_STATE_ACCOUNT)"
up: init
	$(TF) apply -auto-approve
	cd ansible && ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i "$$(terraform -chdir=../terraform output -raw public_ip)," -u ubuntu -e ansible_ssh_retries=10 site.yml
down: init
	$(TF) destroy -auto-approve
rebuild: down up
