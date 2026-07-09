resource "azurerm_resource_group" "rg-azure-vpn" {
    name = "rg-azure-vpn-001"
    location = "East US"
}

#virtual network
resource "azurerm_virtual_network" "vnet-azure-vpn" {
    name = "vnet-azure-vpn"
    location = azurerm_resource_group.rg-azure-vpn.location
    resource_group_name = azurerm_resource_group.rg-azure-vpn.name
    address_space = [ "10.0.0.0/16" ] #por que 16?
}

#subnet for vpn gateway execution
resource "azurerm_subnet" "snet-gateway-azure-vpn" {
     name = "snet-gateway-azure-vpn"
     resource_group_name = azurerm_resource_group.rg-azure-vpn.name
     virtual_network_name = azurerm_virtual_network.vnet-azure-vpn.name
     address_prefixes = [ "10.0.1.0/24" ]
}

#subnet for VMs and storage endpoints
resource "azurerm_subnet" "internal-snet-azure-vpn" {
  name = "snet-internal-azure-vpn"
  resource_group_name = azurerm_resource_group.rg-azure-vpn.name
  virtual_network_name = azurerm_virtual_network.vnet-azure-vpn.name
  address_prefixes = [ "10.0.2.0/24" ]
}

#public IP for basic network gateway
resource "azurerm_public_ip" "pip-azure-vpn" {
    name = "pip-azure-vpn-001"
    location = azurerm_resource_group.rg-azure-vpn.location
    resource_group_name = azurerm_resource_group.rg-azure-vpn.name
    allocation_method = "Dynamic"
    sku = "Basic"
}

resource "azurerm_virtual_network_gateway" "vng-azure-vpn" {
    name = "vng-basic-001"
    location = azurerm_resource_group.rg-azure-vpn.location
    resource_group_name = azurerm_resource_group.rg-azure-vpn.name
    type = "Vpn"
    vpn_type = "RouteBased"
    sku = "Basic"
    
    ip_configuration {
        name = "vng-ip-config"
        public_ip_address_id = azurerm_public_ip.pip-azure-vpn.id
        private_ip_address_allocation = "Dynamic"
        subnet_id = azurerm_subnet.snet-gateway-azure-vpn.id
    }

    vpn_client_configuration {
      address_space = ["172.16.0.0/24"]
      vpn_client_protocols = ["IkeV2"]

      root_certificate {
        name = "VPNRootCert"
        public_cert_data = "MIIC8DCCAdigAwIBAgIIPzRn2mq0q6owDQYJKoZIhvcNAQELBQAwFjEUMBIGA1UEAxMLVlBOUm9vdENlcnQwHhcNMjYwNjI1MjMxODA3WhcNMjkwNjI0MjMxODA3WjAWMRQwEgYDVQQDEwtWUE5Sb290Q2VydDCCASIwDQYJKoZIhvcNAQEBBQADggEPADCCAQoCggEBAMZ0LUOr7WLc7zHiOGik+nL6iW2EYOy6/c+qz+cTom3QVkuXYilz2doKvjcwuq9myI8FyP4CmcEmzbeq2R9e8D1alTXiozePMZWag+Nc3KFfAaku5DFoh1gV07Z8FqSs4vNok/twLEwXO0+zytnRgULPfWmDSjm70zgr8hWB4Vprm1yVG4qUmQPONgVm1qVXPbjvDUMtG3zzZYPSVEg6wEZJ+DPpl6zVODN2SkXlHwr1UsBebzkNRJme4A/s/KLgH5DP8fG1+SeTgeONblHUKkXbQbij2Lk6LtBwGxZ987VTPrKmXrLyHB9Wvb5MA59fvazCQv/60iEPZe2SdUoUntECAwEAAaNCMEAwDwYDVR0TAQH/BAUwAwEB/zAOBgNVHQ8BAf8EBAMCAQYwHQYDVR0OBBYEFCQG0bWqGxKepGRYkflkApM991xWMA0GCSqGSIb3DQEBCwUAA4IBAQAEZX9R3e29nibRfB2icJ9dG3XMFbnj+ly5PsUGiHu/wNBO/eep02gk/jsSONEurxuArHMVDgrZBi9hmYirA4p+wiVjdoixfjtyq3MF+qWgzk+aRUvQ0NTYatpZoEOSJDfexRUuPAlrkY11pFMLZDfBoq5sXupO1FX21bZmZYz0/taKbVIBvrwa8SnuMSCDkIl7vfVzao2lRT8WvjqlfaqDzurJmYNF25ufmXmKhoZfuFL4iTn69o+YVF58sQ4yLtqbBr17BC/jakYkwnDQ80YrUHI6nh119QAEMGIfezC8B1ZVAnb/naupGSKZUoP/RBBmTDYTQFcgMtK04rtrh2XT"

      }
    }
}

resource "azurerm_storage_account" "sa-azure-vpn" {
    name = "saazurevpn001"
    resource_group_name = azurerm_resource_group.rg-azure-vpn.name
    location = azurerm_resource_group.rg-azure-vpn.location
    account_tier = "Standard"
    account_replication_type = "LRS"
    public_network_access_enabled = false
}

resource "azurerm_storage_share" "fileshare" {
    name = "shared-drive"
    storage_account_name = azurerm_storage_account.sa-azure-vpn.name
    quota = 50
}

resource "azurerm_private_endpoint" "pe-azure-vpn" {
    name = "pe-storage-azure-vpn"
    location = azurerm_resource_group.rg-azure-vpn.location
    resource_group_name = azurerm_resource_group.rg-azure-vpn.name
    subnet_id = azurerm_subnet.internal-snet-azure-vpn.id

    private_service_connection {
      name = "psc-storage-azure-vpn"
      private_connection_resource_id = azurerm_storage_account.sa-azure-vpn.id
      subresource_names = ["file"] 
      is_manual_connection = false
    }
}

resource "azurerm_network_interface" "nic_vm" {
  name                = "nic-vm-001"
  location            = azurerm_resource_group.rg-azure-vpn.location
  resource_group_name = azurerm_resource_group.rg-azure-vpn.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.internal-snet-azure-vpn.id
    private_ip_address_allocation = "Dynamic"
  }
}

