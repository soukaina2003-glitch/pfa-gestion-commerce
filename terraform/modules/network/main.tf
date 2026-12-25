variable "location" { type = string }
variable "rg" { type = string }
variable "admin_cidr" { type = string }
resource "azurerm_virtual_network" "this" {
  name                = "ecomflow-vnet"
  location            = var.location
  resource_group_name = var.rg
  address_space       = ["10.20.0.0/16"]
}
resource "azurerm_subnet" "this" {
  name                 = "ecomflow-subnet"
  resource_group_name  = var.rg
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.20.1.0/24"]
}
resource "azurerm_network_security_group" "this" {
  name                = "ecomflow-nsg"
  location            = var.location
  resource_group_name = var.rg
  dynamic "security_rule" {
    for_each = {
      ssh   = { port = "22", src = var.admin_cidr, prio = 100 }
      api   = { port = "6443", src = var.admin_cidr, prio = 110 }
      http  = { port = "80", src = "*", prio = 120 }
      https = { port = "443", src = "*", prio = 130 }
    }
    content {
      name                       = security_rule.key
      priority                   = security_rule.value.prio
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = security_rule.value.port
      source_address_prefix      = security_rule.value.src
      destination_address_prefix = "*"
    }
  }
}
resource "azurerm_subnet_network_security_group_association" "this" {
  subnet_id                 = azurerm_subnet.this.id
  network_security_group_id = azurerm_network_security_group.this.id
}
output "subnet_id" { value = azurerm_subnet.this.id }
