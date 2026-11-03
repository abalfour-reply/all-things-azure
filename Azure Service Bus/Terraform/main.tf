resource "azurerm_resource_group" "rg-demo" {
  name     = "rg-servicebus-demo-1448"
  location = "uksouth"
}

resource "azurerm_servicebus_namespace" "sb-demo" {
  name                = "sb-ab-1448"
  location            = "uksouth"
  resource_group_name = azurerm_resource_group.rg-demo.name
  sku                 = "Standard"

  tags = {
    source = "terraform"
  }
}

resource "azurerm_servicebus_queue" "queue-demo" {
  name         = "queue-demo"
  namespace_id = azurerm_servicebus_namespace.sb-demo.id

}
