"""Tests for tool/release/updater_signature.sh.

Signs with a throwaway test seed (never the release key) in every accepted
input format and checks the result against the matching public key, a wrong
key and a tampered file. The private key must never reach a process argument.
"""

import base64
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "release" / "updater_signature.sh"
BASH = shutil.which("bash") or ""
OPENSSL = shutil.which("openssl") or ""

SEED = bytes((i * 7 + 3) % 256 for i in range(32))
PUBLIC = "dVxMuSVsp83ErP3Gz+7ahJAX5bn5UU6ZGRvWfgsNQnY="
OTHER = "slzPUHLxEYuOEw4fPaIcvw69Kkwc1Yj9pMEYceouR+k="


@unittest.skipUnless(BASH and OPENSSL, "needs bash and openssl")
class UpdaterSignatureTest(unittest.TestCase):
    def setUp(self) -> None:
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.sums = self.dir / "SHA256SUMS.txt"
        self.sums.write_bytes(b"0" * 64 + b"  app.exe\n")
        self.sig = self.dir / "SHA256SUMS.txt.sig"

    def run_script(self, *args: str, key: str | None = None):
        env = dict(os.environ)
        env.pop("UPDATER_ED25519_PRIVATE_KEY", None)
        if key is not None:
            env["UPDATER_ED25519_PRIVATE_KEY"] = key
        return subprocess.run(
            [BASH, str(SCRIPT), *args],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )

    def sign(self, key: str) -> None:
        r = self.run_script("sign", str(self.sums), str(self.sig), key=key)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.sig.stat().st_size, 64)

    def verify(self, public: str) -> int:
        return self.run_script(
            "verify", str(self.sums), str(self.sig), public
        ).returncode

    def test_32_byte_seed(self) -> None:
        self.sign(base64.b64encode(SEED).decode())
        self.assertEqual(self.verify(PUBLIC), 0)

    def test_64_byte_seed_and_public_key(self) -> None:
        self.sign(base64.b64encode(SEED + base64.b64decode(PUBLIC)).decode())
        self.assertEqual(self.verify(PUBLIC), 0)

    def test_pubkey_of_seed(self) -> None:
        r = self.run_script("pubkey", key=base64.b64encode(SEED).decode())
        self.assertEqual(r.stdout.strip(), PUBLIC)

    def test_wrong_key_and_tampered_file_fail(self) -> None:
        self.sign(base64.b64encode(SEED).decode())
        self.assertNotEqual(self.verify(OTHER), 0)
        self.sums.write_bytes(self.sums.read_bytes() + b"x")
        self.assertNotEqual(self.verify(PUBLIC), 0)

    def test_bad_key_is_refused_without_echo(self) -> None:
        r = self.run_script(
            "sign", str(self.sums), str(self.sig), key="Zm9vYmFy"
        )
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn("Zm9vYmFy", r.stdout + r.stderr)

    def test_no_secret_in_process_arguments(self) -> None:
        text = SCRIPT.read_text(encoding="utf-8")
        self.assertNotIn('hex_to_der "$pkcs8_prefix$', text)
        self.assertIn('head -c 32 "$work/key.bin"', text)


if __name__ == "__main__":
    unittest.main()
