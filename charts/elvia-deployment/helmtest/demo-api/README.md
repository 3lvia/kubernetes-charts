# Scripts

The scripts in this folder are for **testing only**.

They apply the Helm chart directly using `helm upgrade --install`, bypassing the normal CI/CD pipeline and 3lvia CLI.
This allows you to quickly validate Helm chart changes or deployment configuration without triggering a full deployment workflow.

> **Note:** These scripts should never be used to deploy to production environments.

## Files

| File | Purpose |
| --- | --- |
| `set-image-tag.ps1` | Reads the deployed `demo-api` image tag from a cluster and exports it as `DEMO_API_IMAGE_TAG`. |
| `render-manifest.cmd` | Renders the manifests locally with `helm template`. |
| `dryrun-helm.cmd` | Runs `helm upgrade --install --dry-run=server` against `atlasclustersandbox`. |
| `apply-helm.cmd` | Installs/upgrades `demo-api` in the `core` namespace on `atlasclustersandbox`. |
| `values-demo-api.yaml` | Values used by the scripts. |

## Usage

Run from PowerShell in this folder:

```powershell
# 1. Set the image tag (defaults to reading it from atlasclusterdev)
.\set-image-tag.ps1
# or read it from another cluster
.\set-image-tag.ps1 -SourceContext atlasclustersandbox

# 2. Render, dry-run or apply
.\render-manifest.cmd
.\dryrun-helm.cmd
.\apply-helm.cmd
```

The `.cmd` scripts fail if `DEMO_API_IMAGE_TAG` is not set. The variable only lives in the current
PowerShell session, so run `set-image-tag.ps1` again in a new terminal.

The tag is read from `atlasclusterdev` by default because dev receives new `demo-api` builds first.
Sandbox only runs what was last applied to it, so reading from sandbox re-applies its own (possibly old) image.

`labels.commitHash` is derived from the first 7 characters of the image tag.

## Prerequisites

- `helm` and `kubectl` on `PATH`.
- Kube contexts `atlasclusterdev` (or the chosen source context) and `atlasclustersandbox` configured.
