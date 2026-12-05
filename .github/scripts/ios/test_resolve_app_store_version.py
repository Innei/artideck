import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("resolver", Path(__file__).with_name("resolve-app-store-version.py"))
resolver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(resolver)


def version(value, state="PREPARE_FOR_SUBMISSION", platform="IOS", **attributes):
    return {"attributes": {"versionString": value, "appStoreState": state, "platform": platform, **attributes}}


class ResolveVersionTests(unittest.TestCase):
    def test_published_version_advances_once(self):
        payload = {"data": [version("1.0", "READY_FOR_SALE")]}
        self.assertEqual(resolver.resolve(payload), "1.0.1")

    def test_active_update_reuses_its_version(self):
        payload = {"data": [version("1.0", "READY_FOR_SALE"), version("1.0.1", "WAITING_FOR_REVIEW")]}
        self.assertEqual(resolver.resolve(payload), "1.0.1")

    def test_numeric_order_and_platform_filter(self):
        payload = {"data": [version("1.9.9"), version("1.10"), version("9.0", platform="MAC_OS")]}
        self.assertEqual(resolver.resolve(payload), "1.10.0")

    def test_current_state_overrides_deprecated_state(self):
        payload = {"data": [version("1.0.1", "READY_FOR_SALE", appVersionState="PENDING_DEVELOPER_RELEASE")]}
        self.assertEqual(resolver.resolve(payload), "1.0.1")

    def test_current_published_state_advances_patch(self):
        payload = {"data": [version("1.0.1", None, appVersionState="READY_FOR_DISTRIBUTION")]}
        self.assertEqual(resolver.resolve(payload), "1.0.2")

    def test_project_version_advances_past_an_older_asc_draft(self):
        payload = {"data": [version("1.0.1", "READY_FOR_SALE"), version("1.0.2")]}
        self.assertEqual(resolver.resolve(payload, "1.1.0"), "1.1.0")

    def test_stale_project_version_does_not_reuse_a_published_version(self):
        payload = {"data": [version("1.1.0", "READY_FOR_DISTRIBUTION")]}
        self.assertEqual(resolver.resolve(payload, "1.1.0"), "1.1.1")

    def test_invalid_project_version_fails_instead_of_falling_back(self):
        with self.assertRaises(ValueError):
            resolver.resolve({"data": [version("1.0.2")]}, "1.1.beta")

    def test_missing_or_invalid_asc_data_fails_instead_of_using_project_version(self):
        for data in ([], [version("oops")], [version("1.0.1", None)]):
            with self.subTest(data=data), self.assertRaises(ValueError):
                resolver.resolve({"data": data})


if __name__ == "__main__":
    unittest.main()
