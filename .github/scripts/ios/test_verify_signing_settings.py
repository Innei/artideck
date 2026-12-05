import json
from pathlib import Path
import subprocess
import unittest


class VerifySigningSettingsTests(unittest.TestCase):
    bundle = "com.example.app"
    team = "TEAM"
    profiles = {bundle: "app-profile", bundle + ".share": "share-profile"}

    def settings(self, bundle, **changes):
        return {"buildSettings": {
            "PRODUCT_BUNDLE_IDENTIFIER": bundle,
            "WRAPPER_EXTENSION": "app" if bundle == self.bundle else "appex",
            "CODE_SIGN_STYLE": "Manual",
            "CODE_SIGN_IDENTITY": "Apple Distribution",
            "DEVELOPMENT_TEAM": self.team,
            "PROVISIONING_PROFILE_SPECIFIER": self.profiles.get(bundle, ""),
            **changes,
        }}

    def valid_targets(self):
        return [self.settings(bundle) for bundle in self.profiles]

    def accepts(self, targets):
        result = subprocess.run([
            "jq", "-e", "--arg", "team", self.team, "--arg", "bundle", self.bundle,
            "--argjson", "profiles", json.dumps(self.profiles),
            "-f", str(Path(__file__).with_name("verify-signing-settings.jq")),
        ], input=json.dumps(targets), text=True, capture_output=True)
        self.assertIn(result.returncode, (0, 1), result.stderr)
        return result.returncode == 0

    def test_test_bundles_do_not_need_distribution_signing(self):
        targets = self.valid_targets() + [self.settings(
            self.bundle + ".uitests", WRAPPER_EXTENSION="xctest", CODE_SIGN_STYLE="Automatic",
            CODE_SIGN_IDENTITY="Apple Development",
        )]
        self.assertTrue(self.accepts(targets))

    def test_missing_production_extension_is_rejected(self):
        self.assertFalse(self.accepts([self.settings(self.bundle)]))

    def test_unconfigured_production_app_or_extension_is_rejected(self):
        for wrapper in ("app", "appex"):
            with self.subTest(wrapper=wrapper):
                self.assertFalse(self.accepts(self.valid_targets() + [self.settings(
                    self.bundle + ".other", WRAPPER_EXTENSION=wrapper,
                )]))

    def test_wrong_signing_settings_on_production_targets_are_rejected(self):
        for bundle in self.profiles:
            for key, value in [("CODE_SIGN_STYLE", "Automatic"), ("CODE_SIGN_IDENTITY", "Apple Development"),
                               ("DEVELOPMENT_TEAM", "OTHER"), ("PROVISIONING_PROFILE_SPECIFIER", "wrong-profile")]:
                with self.subTest(bundle=bundle, key=key):
                    targets = [self.settings(other, **({key: value} if other == bundle else {})) for other in self.profiles]
                    self.assertFalse(self.accepts(targets))


if __name__ == "__main__":
    unittest.main()
