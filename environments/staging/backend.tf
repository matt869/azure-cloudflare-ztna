terraform {
  backend "azurerm" {
    resource_group_name  = "rg-ztna-tfstate"
    storage_account_name = "stztnatfstatestaging"
    container_name       = "tfstate"
    key                  = "staging.terraform.tfstate"
    use_oidc             = true
  }
}
