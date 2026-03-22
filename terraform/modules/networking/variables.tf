variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource naming"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "hub_vnet_cidr" {
  description = "CIDR block for the hub virtual network"
  type        = string
}

variable "spoke_vnet_cidr" {
  description = "CIDR block for the spoke virtual network"
  type        = string
}

variable "hub_subnets" {
  description = "Map of hub subnet names to their configuration"
  type = map(object({
    address_prefix = string
  }))
}

variable "spoke_subnets" {
  description = "Map of spoke subnet names to their configuration"
  type = map(object({
    address_prefix = string
  }))
}

variable "firewall_sku_tier" {
  description = "SKU tier for Azure Firewall (Standard or Premium)"
  type        = string
  default     = "Standard"
}
