# Selects the application to test and exports APPLICATION and IMAGE_TAG.
# The application name is also the values file name: values-<application>.yaml.
# The image tag is read from the deployed application in an AKS cluster. Defaults to dev, which gets new builds first.
# Sandbox only runs what was last applied to it, so reading the tag from sandbox would re-apply its own (possibly old) image.
# Run from PowerShell in this folder: .\set-application.ps1 -Application demo-api [-SourceContext atlasclustersandbox]
param(
    [Parameter(Mandatory = $true)]
    [string]$Application,
    [string]$SourceContext = 'atlasclusterdev'
)
$ErrorActionPreference = 'Stop'

# Accept a values file name (values-<application>.yaml) as well as the bare application name
$Application = $Application -replace '^values-', '' -replace '\.ya?ml$', ''

if (-not (Test-Path (Join-Path $PSScriptRoot "values-$Application.yaml"))) {
    throw "Values file values-$Application.yaml not found."
}

$image = kubectl --context $SourceContext get deploy $Application -n core -o jsonpath='{.spec.template.spec.containers[0].image}'
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($image)) {
    throw "Could not read the $Application image from $SourceContext (core namespace)."
}

# Image looks like registry/core/<application>:<tag>[@sha256:<digest>]
$tag = ($image -split '@')[0] -replace '^.*:', ''
if ([string]::IsNullOrWhiteSpace($tag)) {
    throw "Could not parse an image tag from '$image'."
}

$env:APPLICATION = $Application
$env:IMAGE_TAG = $tag
Write-Host "APPLICATION=$Application IMAGE_TAG=$tag (from $SourceContext)"
