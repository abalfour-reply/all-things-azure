
## Process
1. Create Providers.tf, which describes the service to be used (e.g. Azure, AWS, Google, etc...)
2. Create main.tf, which is the actual terraform code for the resource you want to deploy. In future utilise outputs and variables for more robust/readable code
3. Execute the powershell commands mentioned below to apply the changes.


## Commands for deploying terraform

```powershell
# Initialises the Terraform
terraform init
# Formats
terraform fmt
# Validates
terraform validate
# Actually does the change
terraform apply
# Reverses the change
terraform destroy
```