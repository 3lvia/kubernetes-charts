@echo off
if "%APPLICATION%"=="" (
  echo ERROR: APPLICATION is not set. Run .\set-application.ps1 first. 1>&2
  exit /b 1
)
if "%IMAGE_TAG%"=="" (
  echo ERROR: IMAGE_TAG is not set. Run .\set-application.ps1 first. 1>&2
  exit /b 1
)
helm upgrade --debug --install --kube-context atlasclustersandbox -n core -f values-%APPLICATION%.yaml %APPLICATION% ./../../../elvia-deployment --set-string environment=sandbox --set-string labels.repositoryName=core --set-string image.tag="%IMAGE_TAG%" --set-string labels.commitHash="c%IMAGE_TAG:~0,7%" --dry-run=server
