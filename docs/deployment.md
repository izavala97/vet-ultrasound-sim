# Web release and Azure deployment

## 1. Choose the host

No VM, game server, database or container is needed. The Godot 4.8 export runs on the player's device; the host only serves static files over HTTPS. Use one **Azure Static Web App** per game in the existing `KucalGames-RG` resource group. Each game gets an independent hostname, release history and deployment token. A resource group is a management boundary, not a website. Do not delete the shared group to remove a game.

Start with the **Free** SKU for this prototype. The current export is about 32 MB, below the 250 MB per-environment storage limit. The [published quotas](https://learn.microsoft.com/azure/static-web-apps/quotas) list 10 Free apps and 100 GB monthly included bandwidth per subscription, not per game. Each uncached launch downloads a substantial WebAssembly file. Track combined traffic and GitHub Actions usage. Reassess hosting before a commercial launch, high traffic, or adding an authoritative multiplayer backend.

## 2. Create the private GitHub repository and push

The intended repository is `izavala97/vet-ultrasound-sim`, branch `main`. The local Git remote is `origin`. Use [GitHub CLI](https://cli.github.com/) or create an empty private repository in the GitHub UI. Do not initialize a second README or license. If the repository already exists, inspect it instead of recreating it or force-pushing.

```powershell
gh auth login --hostname github.com --web --git-protocol https --scopes workflow
gh auth switch --hostname github.com --user izavala97
if ((gh api user --jq .login) -ne 'izavala97') { throw 'Wrong GitHub account' }
gh repo create izavala97/vet-ultrasound-sim --private
git remote get-url origin
git push -u origin main
gh run list --repo izavala97/vet-ultrasound-sim --workflow web.yml
```

Run the creation command only once. The initial push should verify the game and upload the build without deploying. Check the **Actions** tab for a green `verify` job. A private source repository does **not** make the deployed game private.

## 3. Verify the Azure destination

Sign in with the personal account that owns the game resources. To avoid replacing a work login, use a separate Azure CLI configuration in this PowerShell session. Do not store credentials in this repository.

```powershell
$env:AZURE_CONFIG_DIR = Join-Path $HOME '.azure-games'
az login
az account list --query "[].{Name:name,Subscription:id,State:state}" --output table
$subscription = Read-Host 'Personal subscription ID'
$group = 'KucalGames-RG'
$app = 'swa-vet-ultrasound-sim'
az account show --subscription $subscription --query "{Subscription:name,Account:user.name}" --output table
az group show --subscription $subscription --name $group --query "{Group:name,Location:location}" --output table
if ($LASTEXITCODE -ne 0) { throw 'Check subscription, resource group spelling and access' }
az staticwebapp list --subscription $subscription --resource-group $group --output table
```

Stop if the account, subscription or group is wrong. Confirm the exact spelling: the requested Azure group is `KucalGames-RG`, while the local parent folder is named `KulcanGames`. The publishing identity needs permission to create a static site and access its deployment token, not subscription-wide ownership.

## 4. Create the site once

Only after verifying the destination, run the following if no site exists for this game. `centralus` is an example supported region, not an inferred location. Choose an available Static Web Apps region for the subscription. Do not specify a GitHub source here: this repository already contains its own workflow.

```powershell
az staticwebapp create --subscription $subscription --resource-group $group --name $app --location centralus --sku Free --output none
if ($LASTEXITCODE -ne 0) { throw 'Site creation failed' }
az staticwebapp show --subscription $subscription --resource-group $group --name $app --query defaultHostname --output tsv
```

## 5. Enable production releases

1. In the Azure portal open **this game's** Static Web App and choose **Manage deployment token**. Keep the token out of issues, chat, Git, screenshots and logs.
2. In GitHub, create the `production` environment under **Settings → Environments**. Where supported, restrict it to `main` and require a reviewer. Save the site's token as `AZURE_STATIC_WEB_APPS_API_TOKEN` there. If environments are unavailable for the repository plan, use an Actions repository secret of the same name. Limit write access and protect `main`.
3. Under **Settings → Secrets and variables → Actions → Variables**, create the **repository variable** `AZURE_DEPLOY_ENABLED` with value `true`. Do not make this an environment variable: the deploy job is gated before the environment is loaded.
4. Run **Actions → Godot web → Run workflow** on `main` for the first release. After that, pushes to `main` publish automatically. Pull requests only verify the build and never receive the deployment credential.
5. Open the HTTPS hostname from step 4, run the manual checks below, and record the released commit and workflow URL in the release notes. If a deployment token is exposed, rotate it in Azure and update only this game's secret.

To pause deployment set `AZURE_DEPLOY_ENABLED` to `false`. To roll back, revert the offending change through a reviewed pull request and deploy the resulting `main` commit. Disabling deployments does not remove an already published site.

## 6. Pipeline checks

[Godot web](../.github/workflows/web.yml) downloads the official checksum-verified Linux editor and matching templates. [The build script](../tools/build_web.py) imports resources, runs [the headless simulator checks](../tools/verify_simulator.gd) with English and Mexican Spanish startup, and exports a single-threaded web release. The tests combine geometry and input assertions with whole-scene integration checks. A missing `PASS:` or a Godot error fails the job even if Godot exits zero.

[The browser smoke test](../tools/smoke_web.py) serves the export on loopback, waits for the Godot loader to finish in Chrome and checks for browser, network and runtime errors. It does not validate visual fidelity, hardware performance or medical accuracy. A successful run stores the `godot-web` artifact for seven days. Production downloads that same artifact without rebuilding, publishes it using the [Static Web Apps action](https://learn.microsoft.com/azure/static-web-apps/build-configuration), then compares the hosted HTML, JavaScript, WASM and PCK with the tested files and checks binary MIME types.

## 7. Reproduce the release locally

Use the matching Godot 4.8 stable web export templates. On a new machine install them through **Editor > Manage Export Templates**. The `Web` preset uses GL Compatibility, a single thread and no native extensions. It does not require cross-origin isolation.

Run from the project root in PowerShell with Python 3.11+ and Edge installed. On Linux CI the channel defaults to Chrome. If the build already exists, only the final command is needed to serve it.

```powershell
$env:GODOT = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
python tools\build_web.py
$env:BROWSER_CHANNEL = 'msedge'
$venv = Join-Path $env:TEMP 'brainbeam-browser'
python -m venv $venv
& "$venv\Scripts\python.exe" -m pip install -r tools\requirements.txt
& "$venv\Scripts\python.exe" tools\smoke_web.py
python -m http.server 8174 --bind 127.0.0.1 --directory build\web
```

Open [localhost](http://127.0.0.1:8174/) in a WebGL 2 browser. Stop the server with Ctrl+C. Do not open the HTML directly from disk.

For static hosting, publish **all files** in `build/web` together over HTTPS. The build script adds `staticwebapp.config.json` for `.wasm` (`application/wasm`), `.pck` (`application/octet-stream`) and cache revalidation. A manual editor-only export does not generate this file.

## 8. Manual release checks

Verify the shortcut guide remains visible inside the patient panel in both camera views. Right-drag over the patient to orbit, left-drag to reposition the probe, and press Q and E to rotate it. Freeze with Space and verify that only the camera moves. Scroll over the patient to zoom. On a touchscreen, spread two fingers and pinch them together. Verify that lifting the last finger does not move the probe. R or the zoom percentage should reset the view without resuming acquisition.

Compare the Chihuahua and German Shepherd in top view with the same transducer. The patient should change size against the fixed 10 cm bar, not the probe. Compare the two curved near edges, rectangular linear field and pointed cardiac sector. Freeze and resume the heartbeat.

Confirm the patient and grayscale sector both render. Switch patients, toggle Anatomy + beam, drag the probe, and select Show position. Check that changing depth updates both the image and ruler, gain changes brightness, and Space locks and releases the scan. Select Beam view, rotate 90°, then use Layers to compare the linked cursor with the fan. Verify two Measure clicks give a distance. Resume B-mode and test one TGC band. Resize the window and verify pointer alignment. Synthetic touch events are not a substitute for testing on physical tablets.
