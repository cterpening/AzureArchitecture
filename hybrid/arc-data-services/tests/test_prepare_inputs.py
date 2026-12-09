import unittest

from prepare_inputs import inputs


class ExistingInstallation(unittest.TestCase):
    def setUp(self):
        scope = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test-arc/providers/"
        host = scope + "Microsoft.Kubernetes/connectedClusters/test-cluster"
        extension_id = host + "/providers/Microsoft.KubernetesConfiguration/extensions/arc-data"
        self.custom = dict(id=scope + "Microsoft.ExtendedLocation/customLocations/test-location", location="eastus2",
                           namespace="arc", hostResourceId=host, clusterExtensionIds=[extension_id], provisioningState="Succeeded")
        self.extension = dict(id=extension_id, extensionType="microsoft.arcdataservices", provisioningState="Succeeded", version="test",
                              configurationSettings={"systemDefaultValues.image": "registry.test:5000/arc/team/arc-bootstrapper:pinned"})
        self.profile = {"kind": "DataController"}

    def test_uses_extension_image_and_preserves_unmodified_profile(self):
        values = inputs(self.custom, self.extension, self.profile)
        self.assertEqual(values["controller_profile"], self.profile)
        self.assertEqual(values["controller_image"], dict(registry="registry.test:5000", repository="arc/team", imageTag="pinned", imagePullPolicy="Always"))

    def test_requires_explicit_release_when_extension_omits_image(self):
        self.extension["configurationSettings"] = {}
        with self.assertRaisesRegex(ValueError, "installed extension version"):
            inputs(self.custom, self.extension, self.profile)
        self.assertEqual(inputs(self.custom, self.extension, self.profile, "tested")["controller_image"]["registry"], "mcr.microsoft.com")

    def test_rejects_mismatched_release(self):
        with self.assertRaisesRegex(ValueError, "bootstrapper image"):
            inputs(self.custom, self.extension, self.profile, "other")

    def test_rejects_extension_outside_custom_location(self):
        self.custom["clusterExtensionIds"] = []
        with self.assertRaisesRegex(ValueError, "must include"):
            inputs(self.custom, self.extension, self.profile)

    def test_rejects_disconnected_provisioning(self):
        self.extension["provisioningState"] = "Failed"
        with self.assertRaisesRegex(ValueError, "Succeeded"):
            inputs(self.custom, self.extension, self.profile)

    def test_rejects_wrong_host_type(self):
        self.custom["hostResourceId"] = self.custom["hostResourceId"].replace("connectedClusters", "other")
        with self.assertRaisesRegex(ValueError, "Arc-enabled cluster"):
            inputs(self.custom, self.extension, self.profile)


if __name__ == "__main__":
    unittest.main()
