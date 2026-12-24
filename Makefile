# Variables requises : TF_STATE_BUCKET, ADMIN_CIDR (votre_ip/32), SLACK_WEBHOOK_URL
REGION ?= eu-west-3
TF = terraform -chdir=terraform
export TF_VAR_admin_cidr = $(ADMIN_CIDR)
export TF_VAR_region = $(REGION)

bootstrap:   ## une seule fois : bucket de l'état distant
	aws s3 mb s3://$(TF_STATE_BUCKET) --region $(REGION)
	aws s3api put-bucket-versioning --bucket $(TF_STATE_BUCKET) --versioning-configuration Status=Enabled

init:
	$(TF) init -reconfigure -backend-config="bucket=$(TF_STATE_BUCKET)" -backend-config="region=$(REGION)"

up: init
	$(TF) apply -auto-approve
	cd ansible && ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i "$$(terraform -chdir=../terraform output -raw public_ip)," -u ubuntu -e ansible_ssh_retries=10 site.yml

down: init
	$(TF) destroy -auto-approve

rebuild: down up
