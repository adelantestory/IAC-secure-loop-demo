# main.tf — Admin Portal Infrastructure (Terraform)
#
# Same infrastructure as infra/bicep/main.bicep, expressed in Terraform.
# Same six planted misconfigurations. Demonstrates that the GHAS gates
# work regardless of IaC language.
#
# This is the "inherited mess" Terraform version.

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.100"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      # PLANTED PROBLEM #2 (partial): purge protection disabled in provider config
      purge_soft_delete_on_destroy = true
    }
  }
}

variable "location" {
  default = "eastus"
}

# ─── Networking ──────────────────────────────────────────────────────────────

resource "azurerm_virtual_network" "main" {
  name                = "vnet-adminportal-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
}

resource "azurerm_resource_group" "main" {
  name     = "rg-adminportal-prod"
  location = var.location
}

resource "azurerm_subnet" "web" {
  name                 = "snet-web"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]

  delegation {
    name = "appServiceDelegation"
    service_delegation {
      name = "Microsoft.Web/serverFarms"
    }
  }
}

resource "azurerm_subnet" "data" {
  name                 = "snet-data"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/24"]
}

resource "azurerm_subnet" "mgmt" {
  name                 = "snet-mgmt"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.3.0/24"]
}

# PLANTED PROBLEM #3: NSG allows SSH from any source.
resource "azurerm_network_security_group" "main" {
  name                = "nsg-adminportal-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowHTTPS"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowSSH"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# ─── SQL Database ────────────────────────────────────────────────────────────

resource "azurerm_mssql_server" "main" {
  name                         = "sql-adminportal-prod"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = var.location
  version                      = "12.0"
  administrator_login          = "sqladmin"
  administrator_login_password = "P@ssw0rd2024!" # TODO: move to Key Vault
}

# PLANTED PROBLEM #1: Firewall allows all traffic.
resource "azurerm_mssql_firewall_rule" "allow_all" {
  name             = "AllowAll"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "255.255.255.255"
}

resource "azurerm_mssql_database" "main" {
  name      = "adminportaldb"
  server_id = azurerm_mssql_server.main.id
  sku_name  = "S1"
}

# ─── Key Vault ───────────────────────────────────────────────────────────────

data "azurerm_client_config" "current" {}

# PLANTED PROBLEM #2: soft-delete disabled, public network access.
resource "azurerm_key_vault" "main" {
  name                       = "kv-adminportal-prod"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  network_acls {
    default_action = "Allow"
    bypass         = "None"
  }
}

# ─── Storage Account ────────────────────────────────────────────────────────

resource "azurerm_storage_account" "main" {
  name                     = "stadminportalprod"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"

  blob_properties {
    delete_retention_policy {
      days = 7
    }
  }
}

# ─── App Service ─────────────────────────────────────────────────────────────

resource "azurerm_service_plan" "main" {
  name                = "plan-adminportal-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "S1"
}

# PLANTED PROBLEM #5: HTTPS not enforced, FTP enabled.
resource "azurerm_linux_web_app" "main" {
  name                = "app-adminportal-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.main.id

  https_only = false

  site_config {
    ftps_state = "AllAllowed"

    application_stack {
      dotnet_version = "8.0"
    }
  }

  # PLANTED PROBLEM #4: Hardcoded connection string.
  app_settings = {
    "StorageConnection" = "DefaultEndpointsProtocol=https;AccountName=stadminportalprod;AccountKey=dGhpcyBpcyBhIGZha2Ugc3RvcmFnZSBhY2NvdW50IGtleSBmb3IgZGVtbyBwdXJwb3Nlcw==;EndpointSuffix=core.windows.net"
    "SqlConnection"     = "Server=tcp:sql-adminportal-prod.database.windows.net,1433;Database=adminportaldb;User ID=sqladmin;Password=P@ssw0rd2024!;"
  }
}

# PLANTED PROBLEM #6: No diagnostic settings on any resource.
# No Log Analytics workspace. No observability whatsoever.

# ─── Outputs ─────────────────────────────────────────────────────────────────

output "web_app_url" {
  value = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "sql_server_fqdn" {
  value = azurerm_mssql_server.main.fully_qualified_domain_name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}
