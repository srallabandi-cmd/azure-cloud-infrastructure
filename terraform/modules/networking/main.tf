###############################################################################
# Hub Virtual Network
###############################################################################

resource "azurerm_virtual_network" "hub" {
  name                = "vnet-hub-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  address_space       = [var.hub_vnet_cidr]
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_subnet" "hub" {
  for_each = var.hub_subnets

  name                 = each.key
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [each.value.address_prefix]
}

###############################################################################
# Spoke Virtual Network
###############################################################################

resource "azurerm_virtual_network" "spoke" {
  name                = "vnet-spoke-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  address_space       = [var.spoke_vnet_cidr]
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_subnet" "spoke" {
  for_each = var.spoke_subnets

  name                 = "snet-${each.key}-${var.name_prefix}"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [each.value.address_prefix]

  # Enable private endpoint network policies for private endpoint subnets
  private_endpoint_network_policies_enabled = each.key == "private-endpoints" || each.key == "database" ? true : false
}

###############################################################################
# VNet Peering - Hub to Spoke
###############################################################################

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                         = "peer-hub-to-spoke-${var.name_prefix}"
  resource_group_name          = var.resource_group_name
  virtual_network_name         = azurerm_virtual_network.hub.name
  remote_virtual_network_id    = azurerm_virtual_network.spoke.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = true
  use_remote_gateways          = false
}

resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                         = "peer-spoke-to-hub-${var.name_prefix}"
  resource_group_name          = var.resource_group_name
  virtual_network_name         = azurerm_virtual_network.spoke.name
  remote_virtual_network_id    = azurerm_virtual_network.hub.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = false
  use_remote_gateways          = false
}

###############################################################################
# Network Security Groups
###############################################################################

# NSG for AKS Subnet
resource "azurerm_network_security_group" "aks" {
  name                = "nsg-aks-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  # Allow HTTPS inbound from Application Gateway subnet
  security_rule {
    name                       = "AllowHTTPSFromAppGateway"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.spoke_subnets["app-gateway"].address_prefix
    destination_address_prefix = "*"
  }

  # Allow HTTP inbound from Application Gateway subnet
  security_rule {
    name                       = "AllowHTTPFromAppGateway"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = var.spoke_subnets["app-gateway"].address_prefix
    destination_address_prefix = "*"
  }

  # Allow intra-VNet communication
  security_rule {
    name                       = "AllowVNetInbound"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "VirtualNetwork"
  }

  # Allow Azure Load Balancer probes
  security_rule {
    name                       = "AllowAzureLoadBalancer"
    priority                   = 300
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  # Deny all other inbound traffic
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# NSG for Database Subnet
resource "azurerm_network_security_group" "database" {
  name                = "nsg-database-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  # Allow SQL traffic from AKS subnet only
  security_rule {
    name                       = "AllowSQLFromAKS"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "1433"
    source_address_prefix      = var.spoke_subnets["aks"].address_prefix
    destination_address_prefix = "*"
  }

  # Allow SQL traffic from management subnet
  security_rule {
    name                       = "AllowSQLFromManagement"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "1433"
    source_address_prefix      = var.hub_subnets["ManagementSubnet"].address_prefix
    destination_address_prefix = "*"
  }

  # Deny all other inbound traffic
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# NSG for Private Endpoints Subnet
resource "azurerm_network_security_group" "private_endpoints" {
  name                = "nsg-pe-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  # Allow HTTPS from VNet
  security_rule {
    name                       = "AllowHTTPSFromVNet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  # Deny all other inbound
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# NSG for Application Gateway Subnet
resource "azurerm_network_security_group" "app_gateway" {
  name                = "nsg-appgw-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  # Allow incoming internet traffic on HTTPS
  security_rule {
    name                       = "AllowHTTPSInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  # Allow incoming internet traffic on HTTP (for redirect)
  security_rule {
    name                       = "AllowHTTPInbound"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  # Allow Azure Gateway Manager (required for App Gateway v2)
  security_rule {
    name                       = "AllowGatewayManager"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "65200-65535"
    source_address_prefix      = "GatewayManager"
    destination_address_prefix = "*"
  }

  # Allow Azure Load Balancer probes
  security_rule {
    name                       = "AllowAzureLoadBalancer"
    priority                   = 300
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  # Deny all other inbound
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# NSG for Management Subnet
resource "azurerm_network_security_group" "management" {
  name                = "nsg-mgmt-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  # Allow SSH from specific IP ranges
  security_rule {
    name                       = "AllowSSHInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  # Allow RDP from specific IP ranges
  security_rule {
    name                       = "AllowRDPInbound"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3389"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  # Deny all other inbound
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# NSG Associations
###############################################################################

resource "azurerm_subnet_network_security_group_association" "aks" {
  subnet_id                 = azurerm_subnet.spoke["aks"].id
  network_security_group_id = azurerm_network_security_group.aks.id
}

resource "azurerm_subnet_network_security_group_association" "database" {
  subnet_id                 = azurerm_subnet.spoke["database"].id
  network_security_group_id = azurerm_network_security_group.database.id
}

resource "azurerm_subnet_network_security_group_association" "private_endpoints" {
  subnet_id                 = azurerm_subnet.spoke["private-endpoints"].id
  network_security_group_id = azurerm_network_security_group.private_endpoints.id
}

resource "azurerm_subnet_network_security_group_association" "app_gateway" {
  subnet_id                 = azurerm_subnet.spoke["app-gateway"].id
  network_security_group_id = azurerm_network_security_group.app_gateway.id
}

resource "azurerm_subnet_network_security_group_association" "management" {
  subnet_id                 = azurerm_subnet.hub["ManagementSubnet"].id
  network_security_group_id = azurerm_network_security_group.management.id
}

###############################################################################
# Azure Firewall
###############################################################################

resource "azurerm_public_ip" "firewall" {
  name                = "pip-fw-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_firewall_policy" "main" {
  name                = "fwpol-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.firewall_sku_tier
  tags                = var.tags

  dns {
    proxy_enabled = true
  }

  threat_intelligence_mode = "Alert"

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_firewall" "main" {
  name                = "fw-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier
  firewall_policy_id  = azurerm_firewall_policy.main.id
  zones               = ["1", "2", "3"]
  tags                = var.tags

  ip_configuration {
    name                 = "fw-ipconfig"
    subnet_id            = azurerm_subnet.hub["AzureFirewallSubnet"].id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Firewall Rule Collections
###############################################################################

resource "azurerm_firewall_policy_rule_collection_group" "main" {
  name               = "fwrcg-${var.name_prefix}"
  firewall_policy_id = azurerm_firewall_policy.main.id
  priority           = 100

  # Network Rules - Allow AKS required outbound traffic
  network_rule_collection {
    name     = "network-rules-aks"
    priority = 100
    action   = "Allow"

    # Allow AKS to communicate with Azure API server
    rule {
      name                  = "AllowAKSAPIServer"
      protocols             = ["TCP"]
      source_addresses      = [var.spoke_subnets["aks"].address_prefix]
      destination_addresses = ["AzureCloud"]
      destination_ports     = ["443", "9000"]
    }

    # Allow NTP for time sync
    rule {
      name                  = "AllowNTP"
      protocols             = ["UDP"]
      source_addresses      = [var.spoke_subnets["aks"].address_prefix]
      destination_addresses = ["*"]
      destination_ports     = ["123"]
    }

    # Allow DNS
    rule {
      name                  = "AllowDNS"
      protocols             = ["UDP", "TCP"]
      source_addresses      = [var.spoke_subnets["aks"].address_prefix]
      destination_addresses = ["*"]
      destination_ports     = ["53"]
    }

    # Allow Azure Monitor
    rule {
      name                  = "AllowAzureMonitor"
      protocols             = ["TCP"]
      source_addresses      = [var.spoke_subnets["aks"].address_prefix]
      destination_addresses = ["AzureMonitor"]
      destination_ports     = ["443"]
    }
  }

  # Application Rules - Allow AKS required FQDNs
  application_rule_collection {
    name     = "app-rules-aks"
    priority = 200
    action   = "Allow"

    # Allow Microsoft Container Registry
    rule {
      name = "AllowMCR"
      protocols {
        type = "Https"
        port = 443
      }
      source_addresses  = [var.spoke_subnets["aks"].address_prefix]
      destination_fqdns = ["mcr.microsoft.com", "*.data.mcr.microsoft.com"]
    }

    # Allow Azure AD authentication
    rule {
      name = "AllowAzureAD"
      protocols {
        type = "Https"
        port = 443
      }
      source_addresses  = [var.spoke_subnets["aks"].address_prefix]
      destination_fqdns = ["login.microsoftonline.com", "aadcdn.msftauth.net", "aadcdn.msauth.net"]
    }

    # Allow AKS management endpoints
    rule {
      name = "AllowAKSManagement"
      protocols {
        type = "Https"
        port = 443
      }
      source_addresses  = [var.spoke_subnets["aks"].address_prefix]
      destination_fqdns = ["management.azure.com", "*.hcp.eastus2.azmk8s.io", "*.tun.eastus2.azmk8s.io"]
    }

    # Allow Ubuntu/package updates
    rule {
      name = "AllowUbuntuUpdates"
      protocols {
        type = "Https"
        port = 443
      }
      protocols {
        type = "Http"
        port = 80
      }
      source_addresses  = [var.spoke_subnets["aks"].address_prefix]
      destination_fqdns = ["security.ubuntu.com", "azure.archive.ubuntu.com", "changelogs.ubuntu.com", "packages.microsoft.com"]
    }

    # Allow Docker Hub for public images
    rule {
      name = "AllowDockerHub"
      protocols {
        type = "Https"
        port = 443
      }
      source_addresses  = [var.spoke_subnets["aks"].address_prefix]
      destination_fqdns = ["*.docker.io", "production.cloudflare.docker.com", "registry-1.docker.io"]
    }
  }

  # NAT Rules - DNAT for inbound traffic (if needed)
  nat_rule_collection {
    name     = "nat-rules"
    priority = 300
    action   = "Dnat"

    rule {
      name                = "DNATtoAppGateway"
      protocols           = ["TCP"]
      source_addresses    = ["*"]
      destination_address = azurerm_public_ip.firewall.ip_address
      destination_ports   = ["443"]
      translated_address  = cidrhost(var.spoke_subnets["app-gateway"].address_prefix, 10)
      translated_port     = "443"
    }
  }
}

###############################################################################
# Route Table for AKS - Force tunnel through Firewall
###############################################################################

resource "azurerm_route_table" "aks" {
  name                          = "rt-aks-${var.name_prefix}"
  resource_group_name           = var.resource_group_name
  location                      = var.location
  disable_bgp_route_propagation = false
  tags                          = var.tags

  route {
    name                   = "default-route-via-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
  }

  route {
    name           = "route-to-internet"
    address_prefix = "${azurerm_public_ip.firewall.ip_address}/32"
    next_hop_type  = "Internet"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_subnet_route_table_association" "aks" {
  subnet_id      = azurerm_subnet.spoke["aks"].id
  route_table_id = azurerm_route_table.aks.id
}

###############################################################################
# Private DNS Zones
###############################################################################

# Private DNS Zone for Key Vault
resource "azurerm_private_dns_zone" "keyvault" {
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = var.resource_group_name
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_private_dns_zone_virtual_network_link" "keyvault_hub" {
  name                  = "link-kv-hub-${var.name_prefix}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "keyvault_spoke" {
  name                  = "link-kv-spoke-${var.name_prefix}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.spoke.id
  registration_enabled  = false
  tags                  = var.tags
}

# Private DNS Zone for SQL
resource "azurerm_private_dns_zone" "sql" {
  name                = "privatelink.database.windows.net"
  resource_group_name = var.resource_group_name
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_private_dns_zone_virtual_network_link" "sql_hub" {
  name                  = "link-sql-hub-${var.name_prefix}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.sql.name
  virtual_network_id    = azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "sql_spoke" {
  name                  = "link-sql-spoke-${var.name_prefix}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.sql.name
  virtual_network_id    = azurerm_virtual_network.spoke.id
  registration_enabled  = false
  tags                  = var.tags
}

# Private DNS Zone for ACR
resource "azurerm_private_dns_zone" "acr" {
  name                = "privatelink.azurecr.io"
  resource_group_name = var.resource_group_name
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_private_dns_zone_virtual_network_link" "acr_hub" {
  name                  = "link-acr-hub-${var.name_prefix}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.acr.name
  virtual_network_id    = azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "acr_spoke" {
  name                  = "link-acr-spoke-${var.name_prefix}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.acr.name
  virtual_network_id    = azurerm_virtual_network.spoke.id
  registration_enabled  = false
  tags                  = var.tags
}
