"""Tests for secret_scan.py, each in a throwaway git repo with planted files."""
import contextlib
import io
import subprocess
import tempfile
import unittest
from pathlib import Path

import secret_scan

FAKE_HEADER = "-----BEGIN RSA " + "PRIVATE KEY-----"
FAKE_BODY = "MIIEowIBAAKCAQEAfakefakefakefakefakefake"


class SecretScanTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self._tmp.name)
        subprocess.run(["git", "init", "-q"], cwd=self.repo, check=True)

    def tearDown(self):
        self._tmp.cleanup()

    def track(self, name, text="ok\n"):
        path = self.repo / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        subprocess.run(["git", "add", "-f", name], cwd=self.repo, check=True)

    def run_main(self):
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            code = secret_scan.main(self.repo)
        return code, err.getvalue()

    def test_a_clean_repo_passes(self):
        self.track("README.md")
        self.track(".env.example", "API_KEY=\n")
        self.track("rails/config/credentials.yml.enc", "encrypted\n")
        self.assertEqual(self.run_main(), (0, ""))

    def test_key_files_are_caught(self):
        for name in ["rails/config/master.key", "keys/rsa_key.p8", "certs/server.pem", "id.key"]:
            self.track(name)
        code, err = self.run_main()
        self.assertEqual(code, 1)
        for name in ["rails/config/master.key", "keys/rsa_key.p8", "certs/server.pem", "id.key"]:
            self.assertIn(f"{name}: key file", err)

    def test_env_files_are_caught_but_the_example_is_allowed(self):
        self.track(".env")
        self.track("rails/.env.production")
        self.track(".env.example")
        code, err = self.run_main()
        self.assertEqual(code, 1)
        self.assertIn(".env: environment file", err)
        self.assertIn("rails/.env.production: environment file", err)
        self.assertNotIn(".env.example", err)

    def test_a_private_key_header_is_caught_by_line(self):
        self.track("config/notes.txt", f"first line\n{FAKE_HEADER}\n{FAKE_BODY}\n")
        code, err = self.run_main()
        self.assertEqual(code, 1)
        self.assertIn("config/notes.txt:2: private key header", err)

    def test_output_never_contains_the_secret(self):
        self.track("config/notes.txt", f"{FAKE_HEADER}\n{FAKE_BODY}\n")
        _, err = self.run_main()
        self.assertNotIn("BEGIN", err)
        self.assertNotIn(FAKE_BODY, err)

    def test_untracked_files_are_ignored(self):
        self.track("README.md")
        (self.repo / ".env").write_text("SECRET=1\n")
        self.assertEqual(self.run_main(), (0, ""))


if __name__ == "__main__":
    unittest.main()
