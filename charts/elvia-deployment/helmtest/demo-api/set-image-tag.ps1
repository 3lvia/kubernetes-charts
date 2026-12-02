# Fetches the demo-api image tag deployed in an AKS cluster and exports it as DEMO_API_IMAGE_TAG.
# Defaults to dev, which gets new demo-api builds first. Sandbox only runs what was last applied to it,
# so reading the tag from sandbox would re-apply sandbox's own (possibly old) image.
# Run from PowerShell in this folder: .\set-image-tag.ps1 [-SourceContext atlasclustersandbox]
param(
    [string]$SourceContext = 'atlasclusterdev'
)
$ErrorActionPreference = 'Stop'

$image = kubectl --context $SourceContext get deploy demo-api -n core -o jsonpath='{.spec.template.spec.containers[0].image}'
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($image)) {
    throw "Could not read the demo-api image from $SourceContext (core namespace)."
}

# Image looks like registry/core/demo-api:<tag>[@sha256:<digest>]
$tag = ($image -split '@')[0] -replace '^.*:', ''
if ([string]::IsNullOrWhiteSpace($tag)) {
    throw "Could not parse an image tag from '$image'."
}

$env:DEMO_API_IMAGE_TAG = $tag
Write-Host "DEMO_API_IMAGE_TAG=$tag (from $SourceContext)"
