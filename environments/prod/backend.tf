terraform {
  backend "azurerm" {
    resource_group_name  = "rg-ztna-tfstate"
    storage_account_name = "stztnatfstateprod"
    container_name       = "tfstate"
    key                  = "prod.terraform.tfstate"
    use_oidc             = true
  }
}
