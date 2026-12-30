#!/usr/bin/env python3
"""Sanity checks for the Cloudflare packager. Run from the repo root:

    python3 -m pip install -r scripts/requirements.txt
    python3 tests/test_package_cloudflare_web.py
"""

from __future__ import annotations

import importlib.util
import os
import tempfile
import unittest
from pathlib import Path

import brotli

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "package_cloudflare_web", ROOT / "scripts" / "package_cloudflare_web.py"
)
pkg = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(pkg)


def write_fake_export(src: Path, wasm: bytes, pck: bytes = b"pck-bytes") -> None:
    src.mkdir(parents=True)
    (src / "index.html").write_text(
        "<!DOCTYPE html><html><head>\n"
        '<link rel="icon" href="index.icon.png" />\n'
        "</head><body>\n"
        '<script src="index.js"></script>\n'
        '<script>const GODOT_CONFIG = {"executable":"index"};</script>\n'
        "</body></html>\n",
        encoding="utf-8",
    )
    (src / "index.wasm").write_bytes(wasm)
    (src / "index.js").write_bytes(b"console.log('engine')")
    (src / "index.pck").write_bytes(pck)
    (src / "index.icon.png").write_bytes(b"png")
    (src / "index.audio.worklet.js").write_bytes(b"worklet")
    (src / "index.audio.position.worklet.js").write_bytes(b"position")


class PackagerTest(unittest.TestCase):
    def test_splits_hashes_and_keeps_wasm_name_stable(self) -> None:
        wasm = b"\x00asm" + os.urandom(80_000)
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            src = tmp_path / "src"
            dst = tmp_path / "dst"
            write_fake_export(src, wasm)
            result = pkg.package(src, dst, part_max_bytes=800)
            manifest = result["manifest"]
            parts = manifest["wasm"]["parts"]
            self.assertGreater(len(parts), 1)
            merged = b"".join((dst / part).read_bytes() for part in parts)
            self.assertEqual(brotli.decompress(merged), wasm)
            for part in parts:
                self.assertLessEqual((dst / part).stat().st_size, 800)
                self.assertTrue(part.startswith("a/index.wasm."))
                self.assertIn(pkg.content_hash((dst / part).read_bytes()), part)

            pck_url = manifest["files"]["index.pck"]
            self.assertEqual(brotli.decompress((dst / pck_url).read_bytes()), b"pck-bytes")
            self.assertEqual(
                (dst / manifest["brotliDecoder"]).read_bytes(), pkg.BROTLI_DECODER.read_bytes()
            )

            html = (dst / "index.html").read_text(encoding="utf-8")
            self.assertIn("window.LANTERN_PACK", html)
            self.assertNotIn('src="index.js"', html)
            self.assertIn('src="a/index.', html)
            headers = (dst / "_headers").read_text(encoding="utf-8")
            self.assertIn("max-age=0, must-revalidate", headers)
            self.assertIn("immutable", headers)

            wasm_hash = manifest["wasm"]["sha256_12"]
            src2 = tmp_path / "src2"
            dst2 = tmp_path / "dst2"
            write_fake_export(src2, wasm, pck=b"changed-pck")
            result2 = pkg.package(src2, dst2, part_max_bytes=800)
            self.assertEqual(result2["manifest"]["wasm"]["sha256_12"], wasm_hash)
            self.assertEqual(result2["manifest"]["wasm"]["parts"], parts)
            self.assertNotEqual(
                result2["manifest"]["files"]["index.pck"],
                manifest["files"]["index.pck"],
            )


if __name__ == "__main__":
    unittest.main()
