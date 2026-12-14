"""Check provider keys and sizing instructions for Terraform review gaps."""

import unittest

from resource_guidance import RESOURCE_GUIDANCE


class ResourceGuidanceTests(unittest.TestCase):
    def test_terraform_addresses_resolve_to_one_plain_sentence(self):
        addresses = [
            "azapi_resource_action.tags",
            "azurerm_batch_account.main",
            'azurerm_arc_kubernetes_cluster_extension.addons["flux"]',
            'azurerm_kubernetes_flux_configuration.delivery["production"]',
            "mongodbatlas_privatelink_endpoint.service",
            "mongodbatlas_privatelink_endpoint_service.binding",
        ]
        for address in addresses:
            self.assertIn(address.split(".", 1)[0], RESOURCE_GUIDANCE)
        for resource_type, guidance in RESOURCE_GUIDANCE.items():
            with self.subTest(resource_type=resource_type):
                self.assertRegex(resource_type, r"^(azapi|azurerm|mongodbatlas)_[a-z0-9_]+$")
                self.assertRegex(guidance, r"^[A-Z][^.;:|\r\n$]+\.$")
                self.assertNotIn("Verify the billing model", guidance)

    def test_shared_capacity_and_existing_estimates(self):
        cases = {
            "azurerm_batch_account": ("node-hours", "listed Batch"),
            "azurerm_elastic_san_volume": ("GiB", "priced base"),
            "azurerm_eventgrid_domain_topic": ("parent domain", "allowance once"),
            "azurerm_spring_cloud_active_deployment": ("overlapping", "replicas"),
            "mongodbatlas_privatelink_endpoint_service": ("endpoint ID", "once"),
        }
        for resource_type, terms in cases.items():
            with self.subTest(resource_type=resource_type):
                for term in terms:
                    self.assertIn(term, RESOURCE_GUIDANCE[resource_type])


if __name__ == "__main__":
    unittest.main()
