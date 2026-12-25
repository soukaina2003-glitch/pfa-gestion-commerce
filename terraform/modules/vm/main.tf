variable "location" { type = string }
variable "rg" { type = string }
variable "subnet_id" { type = string }
variable "public_key" { type = string }
variable "size" { type = string }
resource "azurerm_public_ip" "this" {
  name                = "ecomflow-ip"
  location            = var.location
  resource_group_name = var.rg
  allocation_method   = "Static"
  sku                 = "Standard"
}
resource "azurerm_network_interface" "this" {
  name                = "ecomflow-nic"
  location            = var.location
  resource_group_name = var.rg
  ip_configuration {
    name                          = "primary"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.this.id
  }
}
resource "azurerm_linux_virtual_machine" "node" {
  name                  = "ecomflow-k3s"
  location              = var.location
  resource_group_name   = var.rg
  size                  = var.size
  admin_username        = "ubuntu"
  network_interface_ids = [azurerm_network_interface.this.id]
  admin_ssh_key {
    username   = "ubuntu"
    public_key = var.public_key
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 64
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
output "public_ip" { value = azurerm_public_ip.this.ip_address }
