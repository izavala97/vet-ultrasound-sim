"""Run the simulator checks and package a clean web export for static hosting."""

import json
import os
from pathlib import Path
import subprocess
import tempfile

import brotli


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "build" / "web"


def godot(*args, expect_pass=False):
    result = subprocess.run(
        [os.environ.get("GODOT", "godot"), "--headless", *args],
        cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True, encoding="utf-8", errors="replace", timeout=180,
    )
    print(result.stdout, flush=True)
    result.check_returncode()
    # A failed GDScript assertion can still exit zero after --quit-after.
    if "ERROR:" in result.stdout or (expect_pass and "PASS:" not in result.stdout):
        raise SystemExit(f"Godot check failed: {args}")


def main():
    godot("--import")
    for locale in ("en", "es_MX"):
        godot("--language", locale, "--script", "res://tools/verify_simulator.gd",
              "--quit-after", "120", expect_pass=True)

    OUTPUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUTPUT.parent) as staging:
        site = Path(staging)
        godot("--export-release", "Web", str(site / "index.html"))
        for name in ("index.html", "index.js", "index.wasm", "index.pck"):
            if not (site / name).stat().st_size:
                raise SystemExit(f"Empty web asset: {name}")
        # Static Web Apps negotiates this sibling automatically. Keep the raw fallback.
        wasm = (site / "index.wasm").read_bytes()
        compressed = brotli.compress(wasm, quality=9)
        (site / "index.wasm.br").write_bytes(compressed)
        print(f"Engine: {len(wasm):,} bytes raw, {len(compressed):,} bytes with Brotli")
        config = {
            "mimeTypes": {".wasm": "application/wasm", ".pck": "application/octet-stream"},
            "globalHeaders": {"Cache-Control": "no-cache"},
        }
        (site / "staticwebapp.config.json").write_text(json.dumps(config, indent=2), encoding="utf-8")
        for asset in site.iterdir():
            asset.replace(OUTPUT / asset.name)


if __name__ == "__main__":
    main()
