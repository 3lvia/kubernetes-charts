@echo off
if "%DEMO_API_IMAGE_TAG%"=="" (
  echo ERROR: DEMO_API_IMAGE_TAG is not set. Run .\set-image-tag.ps1 first. 1>&2
  exit /b 1
)
helm upgrade --debug --install --kube-context atlasclustersandbox -n core -f values-demo-api.yaml demo-api ./../../../elvia-deployment --set-string environment=sandbox --set-string labels.repositoryName=core --set-string image.tag="%DEMO_API_IMAGE_TAG%" --set-string labels.commitHash="c%DEMO_API_IMAGE_TAG:~0,7%" --dry-run=server
