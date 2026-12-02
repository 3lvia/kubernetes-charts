{{/*
Expand the name of the chart.
*/}}
{{- define "elvia-deployment.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "elvia-deployment.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "elvia-deployment.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "elvia-deployment.labels" -}}
helm.sh/chart: {{ include "elvia-deployment.chart" . }}
{{ include "elvia-deployment.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "elvia-deployment.selectorLabels" -}}
app.kubernetes.io/name: {{ include "elvia-deployment.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "elvia-deployment.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "elvia-deployment.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Define the image, using containerregistryelvia.azurecr.io as default container registry.

Supports image for any environment:

  image:
    repository: myrepo
    tag: mytag

or environment-specific:

  image:
    sandbox:
      repository: myrepo
      tag: mytag
    dev:
      repository: myrepo
      tag: mytag
    kptest:
      repository: myrepo
      tag: mytag
    test:
      repository: myrepo
      tag: mytag
    prod:
      repository: myrepo
      tag: mytag

*/}}
{{- define "image" -}}
{{- $imagetag := .Values.image.tag }}
{{- $imagedigest := .Values.image.digest }}
{{- $imagerepository := .Values.image.repository }}
{{- if and (eq .Values.environment "sandbox") .Values.image.sandbox }}
{{- $imagerepository = .Values.image.sandbox.repository }}
{{- $imagetag = .Values.image.sandbox.tag }}
{{- $imagedigest = .Values.image.sandbox.digest }}
{{- end }}
{{- if and (eq .Values.environment "dev") .Values.image.dev }}
{{- $imagerepository = .Values.image.dev.repository }}
{{- $imagetag = .Values.image.dev.tag }}
{{- $imagedigest = .Values.image.dev.digest }}
{{- end }}
{{- if and (eq .Values.environment "kptest") .Values.image.kptest }}
{{- $imagerepository = .Values.image.kptest.repository }}
{{- $imagetag = .Values.image.kptest.tag }}
{{- $imagedigest = .Values.image.kptest.digest }}
{{- end }}
{{- if and (eq .Values.environment "test") .Values.image.test }}
{{- $imagerepository = .Values.image.test.repository }}
{{- $imagetag = .Values.image.test.tag }}
{{- $imagedigest = .Values.image.test.digest }}
{{- end }}
{{- if and (eq .Values.environment "prod") .Values.image.prod }}
{{- $imagerepository = .Values.image.prod.repository }}
{{- $imagetag = .Values.image.prod.tag }}
{{- $imagedigest = .Values.image.prod.digest }}
{{- end }}
{{- /* only allow setting image repo if it is not on old deprecated syntax */}}
{{- if and .Values.image.repository (ne .Values.image.repository (printf "containerregistryelvia.azurecr.io/%s-%s" .Values.namespace .Values.name)) }}
{{- $imagerepository = .Values.image.repository }}
{{- else }}
{{- $imagerepository = printf "containerregistryelvia.azurecr.io/%s/%s" .Values.namespace .Values.name }}
{{- end }}
{{- /*
  With image.digest set, the image is pinned by digest (repository:tag@sha256:...). Keeping the tag in
  front of the digest is valid and preserves readability. Pinning by digest in the Deployment template
  matters when an admission webhook (sigstore policy-controller) resolves tags to digests on
  ReplicaSets: a Deployment template without the digest never matches its ReplicaSets, and the
  deployment controller creates new ReplicaSets forever.
*/}}
{{- $imagerepository }}:{{ required (printf "Missing image.tag or image.%s.tag" .Values.environment) $imagetag }}{{- if $imagedigest }}@{{ $imagedigest }}{{- end }}
{{- end }}


{{/*
Define the sidecar.image, using containerregistryelvia.azurecr.io as default container registry
*/}}
{{- define "sidecar.image" -}}
{{- $imagetag := .tag}}
{{- if .sidecar.image.tag}}
{{- $imagetag = .sidecar.image.tag}}
{{- end}}
{{- if .sidecar.image.repository }}
{{- .sidecar.image.repository }}:{{ required "Missing $imagetag" $imagetag }}
{{- else }}
{{- printf "containerregistryelvia.azurecr.io/%s-%s" .namespace .sidecar.name }}:{{ required "Missing $imagetag" $imagetag }}
{{- end }}
{{- end }}

{{/*
Create the host of the ingress
*/}}
{{- define "ingress.host" -}}
{{- if not .Values.ingress.subdomain }}
{{- required "Missing .Values.ingress.subdomain" ""}}
{{- end }}
{{- if eq .Values.environment "prod"}}
{{- printf "%s.elvia.io" .Values.ingress.subdomain }}
{{- else if eq .Values.environment "sandbox"}}
{{- printf "%s.sandbox.dev-elvia.io" .Values.ingress.subdomain }}
{{- else }}
{{- printf "%s.%s-elvia.io" .Values.ingress.subdomain .Values.environment }}
{{- end }}
{{- end }}

{{/*
Validate ingress.path / ingress.paths and return the routed paths as JSON: {"paths": [...], "strip": [...]}.
strip holds the prefix each ingress.paths entry strips, or "" for none. An entry without stripPrefix inherits it from
its nearest parent entry (the longest other entry whose path is a leading part of its own), or strips its own path when
it has no parent. stripPrefix: true strips the entry's own path, false strips nothing, and stripPrefix: /prefix strips
that leading part of the path.
Use ingress.path (single route) or ingress.paths (list of routes), not both.
Every entry in ingress.paths needs an explicit elviaNetworkOnly, and a top-level elviaNetworkOnly is not allowed.
Entries are normalized by removing a trailing slash, so /demo-api/ matches like /demo-api.
*/}}
{{- define "ingress.routePaths" -}}
{{- $paths := .Values.ingress.paths | default list -}}
{{- if and .Values.ingress.path $paths }}
{{- fail "ingress.path cannot be combined with ingress.paths. Move the path into ingress.paths and remove ingress.path." }}
{{- end }}
{{- if not $paths }}
{{- dict "paths" (list (required "Missing .Values.ingress.path" .Values.ingress.path)) | toJson }}
{{- else }}
{{- if not (kindIs "slice" $paths) }}
{{- fail "ingress.paths must be a list of entries with a path, e.g. - path: /docs" }}
{{- end }}
{{- if hasKey .Values.ingress "elviaNetworkOnly" }}
{{- fail "ingress.elviaNetworkOnly cannot be set together with ingress.paths. Set elviaNetworkOnly (true or false) on every entry in ingress.paths instead." }}
{{- end }}
{{- $seen := list }}
{{- /* Per entry: "__inherit__" (no stripPrefix), "__own__" (true), "" (false) or the prefix to strip. */}}
{{- $explicit := list }}
{{- range $i, $entry := $paths }}
{{- if not $entry.path }}
{{- fail (printf "Missing path in ingress.paths[%d]" $i) }}
{{- end }}
{{- if not (kindIs "bool" $entry.elviaNetworkOnly) }}
{{- fail (printf "ingress.paths[%d].elviaNetworkOnly is required and must be true or false" $i) }}
{{- end }}
{{- if not (hasPrefix "/" $entry.path) }}
{{- fail (printf "ingress.paths[%d].path must start with /, got %s" $i $entry.path) }}
{{- end }}
{{- $normalized := ternary $entry.path (trimSuffix "/" $entry.path) (eq $entry.path "/") }}
{{- if has $normalized $seen }}
{{- fail (printf "Duplicate path %s in ingress.paths" $normalized) }}
{{- end }}
{{- $seen = append $seen $normalized }}
{{- $value := "__inherit__" }}
{{- if hasKey $entry "stripPrefix" }}
{{- if kindIs "bool" $entry.stripPrefix }}
{{- $value = ternary "__own__" "" $entry.stripPrefix }}
{{- else if kindIs "string" $entry.stripPrefix }}
{{- $value = trimSuffix "/" $entry.stripPrefix }}
{{- if or (not (hasPrefix "/" $value)) (not (or (eq $value $normalized) (hasPrefix (printf "%s/" $value) $normalized))) }}
{{- fail (printf "ingress.paths[%d].stripPrefix %s must start with / and be a leading part of the path %s" $i $entry.stripPrefix $normalized) }}
{{- end }}
{{- else }}
{{- fail (printf "ingress.paths[%d].stripPrefix must be true, false or the prefix to strip" $i) }}
{{- end }}
{{- end }}
{{- $explicit = append $explicit $value }}
{{- end }}
{{- $strips := list }}
{{- range $i, $own := $seen }}
{{- $current := $i }}
{{- $resolved := "" }}
{{- $done := false }}
{{- range $step := until (len $seen) }}
{{- if not $done }}
{{- $currentPath := index $seen $current }}
{{- $value := index $explicit $current }}
{{- if eq $value "__own__" }}
{{- $resolved = $currentPath }}
{{- $done = true }}
{{- else if ne $value "__inherit__" }}
{{- $resolved = $value }}
{{- $done = true }}
{{- else }}
{{- $parent := -1 }}
{{- $parentLength := 0 }}
{{- range $j, $candidate := $seen }}
{{- $candidatePrefix := ternary "/" (printf "%s/" $candidate) (eq $candidate "/") }}
{{- if and (ne $j $current) (hasPrefix $candidatePrefix $currentPath) (gt (len $candidate) $parentLength) }}
{{- $parent = $j }}
{{- $parentLength = len $candidate }}
{{- end }}
{{- end }}
{{- if lt $parent 0 }}
{{- $resolved = $currentPath }}
{{- $done = true }}
{{- else }}
{{- $current = $parent }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- $strips = append $strips $resolved }}
{{- end }}
{{- dict "paths" $seen "strip" $strips | toJson }}
{{- end }}
{{- end }}
{{/*
Render one Traefik route rule of the IngressRoute (indent it 2 spaces under spec.routes).

Arguments (dict):
  root             the root context (.)
  path             the PathPrefix to match
  networkOnly      resolved elviaNetworkOnly flag for this rule
  routemiddlewares resolved routemiddlewares for this rule (replaces the default middleware list)
  stripPrefixName  name of the strip-prefix Middleware to use, empty to not strip the prefix
*/}}
{{- define "ingressroute.rule" -}}
{{- $root := .root -}}
- kind: Rule
  match: Host(`{{ include "ingress.host" $root }}`) && PathPrefix(`{{ .path }}`)
  {{- if and .networkOnly $root.Values.ingress.enforceApiManagement }}
  {{- fail "ingress.elviaNetworkOnly cannot be combined with ingress.enforceApiManagement: calls through Api Management come from Api Management's IP, not the Elvia network, and would all be rejected." }}
  {{- end }}
  {{- if .routemiddlewares }}
  {{- if .networkOnly }}
  {{- fail (printf "ingress.elviaNetworkOnly cannot be combined with ingress.routemiddlewares (rule for path %s). Add {name: elvia-network-only, namespace: dns} to routemiddlewares instead." .path) }}
  {{- end }}
  middlewares: {{- toYaml .routemiddlewares | nindent 2 }}
  {{- else }}
  middlewares:
  {{- if .stripPrefixName }}
  - name: {{ .stripPrefixName }}
  {{- end }}
  {{- if .networkOnly }}
  # Shared allowlist maintained by Core in 3lvia/argocd (dns namespace).
  - name: elvia-network-only
    namespace: dns
  {{- end }}
  - name: hsts-header
    namespace: dns
  - name: remove-metrics
    namespace: dns
  {{- end }}
  services:
    - name: {{ required "Missing .Values.name" $root.Values.name }}
      {{- if $root.Values.service.port }}
      port: {{ $root.Values.service.port }}
      {{- else }}
      port: 80
      {{- end}}
      {{- if $root.Values.ingress.stickysession }}
      sticky: {{- toYaml $root.Values.ingress.stickysession | nindent 8 }}
      {{- end}}
{{- end }}

{{/*
Find the limits.cpu in millicores, but capped at 50m
*/}}
{{- define "resources.limits.cpu.max50m" -}}
{{- if .Values.resources.limits }}
{{- if .Values.resources.limits.cpu | toString | hasSuffix "m" }}
{{- .Values.resources.limits.cpu  | toString | regexFind "[0-9.]+" | min 50 -}}m
{{- else -}}
{{- mulf .Values.resources.limits.cpu 1000 | min 50 -}}m
{{- end -}}
{{- else if .Values.resources.dev.limits }}
{{- if .Values.resources.dev.limits.cpu | toString | hasSuffix "m" }}
{{- .Values.resources.dev.limits.cpu  | toString | regexFind "[0-9.]+" | min 50 -}}m
{{- else -}}
{{- mulf .Values.resources.dev.limits.cpu 1000 | min 50 -}}m
{{- end -}}
{{- else -}}
{{- fail "Missing resource.limits.cpu" }}
{{- end -}}
{{- end -}}

{{/*
Find the limits.memory in Mi, but capped at 100Mi
*/}}
{{- define "resources.limits.memory.max100Mi" -}}
{{- if .Values.resources.limits }}
{{- if .Values.resources.limits.memory | toString | hasSuffix "Mi" }}
{{- .Values.resources.limits.memory  | toString | regexFind "[0-9.]+" | min 100 -}}Mi
{{- else if .Values.resources.limits.memory | toString | hasSuffix "Gi" }}
{{- .Values.resources.limits.memory  | toString | regexFind "[0-9.]+" | mulf 1000 | min 100 -}}Mi
{{- else -}}
{{- fail "value for resources.limits.memory must be given in Mi or Gi units." }}
{{- end -}}
{{- else if .Values.resources.dev.limits }}
{{- if .Values.resources.dev.limits.memory | toString | hasSuffix "Mi" }}
{{- .Values.resources.dev.limits.memory  | toString | regexFind "[0-9.]+" | min 100 -}}Mi
{{- else if .Values.resources.dev.limits.memory | toString | hasSuffix "Gi" }}
{{- .Values.resources.dev.limits.memory  | toString | regexFind "[0-9.]+" | mulf 1000 | min 100 -}}Mi
{{- else -}}
{{- fail "value for resources.limits.memory must be given in Mi or Gi units." }}
{{- end -}}
{{- else -}}
{{- fail "Missing resource.limits.memory" }}
{{- end -}}
{{- end -}}
