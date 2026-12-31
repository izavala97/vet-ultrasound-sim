# Browser build and deployment

BrainBeam Vet runs entirely in a WebGL 2 browser. The Godot 4.8 `Web` preset uses GL Compatibility, one thread and no native extensions. No VM, API, cross-origin isolation or Blender installation is required.

| Resource | Destination |
| --- | --- |
| Source | [izavala97/vet-ultrasound-sim](https://github.com/izavala97/vet-ultrasound-sim), `main` |
| Pipeline | [Godot web](https://github.com/izavala97/vet-ultrasound-sim/actions/workflows/web.yml) |
| Azure Static Web App | `swa-vet-ultrasound-sim-prod`, Free SKU, `KulcanGames-RG` |
| Production | [mango-beach-0b4c92a10.3.azurestaticapps.net](https://mango-beach-0b4c92a10.3.azurestaticapps.net) |

The resource group is shared. Never delete the group to remove one game. The deployed website is public even if the source repository is private.

## Run locally

Install the Godot 4.8 stable editor and matching Web templates (**Editor → Manage Export Templates**), Python 3.11 or newer and Edge or Chrome. Run these commands from the repository root in PowerShell:

```powershell
$env:GODOT = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
$env:BROWSER_CHANNEL = 'msedge'  # Defaults to chrome if unset
$venv = Join-Path $env:TEMP 'brainbeam-browser'
python -m venv $venv
$python = Join-Path $venv 'Scripts\python.exe'
& $python -m pip install -r tools\requirements.txt
& $python tools\build_web.py
if ($LASTEXITCODE) { throw 'Build failed' }
& $python tools\smoke_web.py
if ($LASTEXITCODE) { throw 'Browser check failed' }
& $python -m http.server 8174 --bind 127.0.0.1 --directory build\web
```

Open [localhost:8174](http://127.0.0.1:8174/). Stop with **Ctrl+C**. Do not open the HTML from disk. The simple local server uses the uncompressed engine. The smoke test starts its own temporary server to test the Brotli path.

## What ships

[The release builder](../tools/build_web.py) imports resources, runs [the simulator suite](../tools/verify_simulator.gd) in English and Mexican Spanish, exports into a staging directory, checks the required files and generates the hosting configuration and Brotli copy. A missing `PASS:` or a Godot error fails verification even if Godot exits zero.

Publish **all files** in `build/web` together. An editor-only export does not refresh the Brotli copy or hosting configuration. Rebuild with the script before publishing to avoid stale engine data.

| Component | Approximate size | Purpose |
| --- | ---: | --- |
| `index.wasm` | 32.0 MB | Standard engine for clients without Brotli |
| `index.wasm.br` | 7.7 MB | Compressed copy of the same engine |
| `index.pck` | 10.6 MB | Both patients, scan volumes, UI, translations and game logic |

These are rounded decimal sizes for the current assets. The site stores **both** engine files, but a browser requests `index.wasm` once. [Static Web Apps negotiates the `.br` copy](https://learn.microsoft.com/azure/static-web-apps/faq#how-do-i-enable-gzip-or-brotli-compression). With Brotli, the engine and game data total about 18.3 MB before the HTML, JavaScript and icons. The PCK is already compressed. Check [current storage and bandwidth quotas](https://learn.microsoft.com/azure/static-web-apps/quotas) as more games are added.

In browser DevTools, disable the cache and reload. Inspect `index.wasm` for `Content-Type: application/wasm` and `Content-Encoding: br` on the published site. `index.pck` should use `application/octet-stream`. The release uses cache revalidation because filenames are stable across versions.

## Release and rollback

1. Verify `git remote get-url origin` points to this simulator. Push to a branch and open a pull request. [The workflow](../.github/workflows/web.yml) uses checksum-verified Godot binaries, runs the build and [launches Chrome](../tools/smoke_web.py). The browser test also verifies that the Brotli copy decompresses to exactly the original engine. Pull requests never deploy.
2. A push to `main` or manual **Run workflow** on `main` publishes only when the repository variable `AZURE_DEPLOY_ENABLED` is `true`. `deploy` downloads the tested `godot-web` artifact, publishes it without rebuilding and compares the decoded hosted files and binary MIME types. Artifacts expire after seven days.
3. For a new or replacement site, select **Other** as the deployment source in Azure to avoid creating a duplicate workflow. Verify the account, subscription, group and site before using **Manage deployment token**. Put the token in the protected GitHub `production` environment as `AZURE_STATIC_WEB_APPS_API_TOKEN` (or a repository Actions secret if environments are unavailable). Keep it out of chat, screenshots, logs and Git. Rotate exposed tokens.
4. Check both jobs and run the manual checks below. To pause releases, set `AZURE_DEPLOY_ENABLED=false`. A skipped deployment does not change the live site. To roll back, revert the change through a reviewed pull request and redeploy `main`.

## Browser checks

- Try a laptop and a landscape tablet layout. Verify both languages, the shortcut guide, all three target columns, tap placement, orbit, wheel zoom and pinch release. Test an actual tablet before claiming hardware support.
- Change patients with the same transducer. The 10 cm reference and probe should stay fixed. Select a kidney, **Show position**, **Layers**, **Beam view** and **Isolate target**. The scan should still show neighboring tissue.
- Freeze and watch for unwanted motion. Orbit and place two calipers while frozen, switch language and check that the measurement persists. Resume, switch to **B-mode** and change a TGC band.
- Compare live, anatomy and idle frozen views with the same browser, resolution and GPU. Count submitted WebGL draws, not just `requestAnimationFrame` callbacks. While idle and frozen, no continuous 3D or scan redraw is needed.
