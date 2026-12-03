terraform {
  backend "azurerm" {
    resource_group_name  = "rg-ztna-tfstate"
    storage_account_name = "stztnatfstatedev"
    container_name       = "tfstate"
    key                  = "dev.terraform.tfstate"
    use_oidc             = true
  }
}
