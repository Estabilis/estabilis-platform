{{/*
Estabilis Platform — standard metadata helpers.

Duplicated identically across every internal chart in the platform
(Option 2 from estabilis-platform-tools issue #45). Keep them in sync —
if you change one, run
`git grep -A 8 "define \"estabilis.labels\""` across core/components
and apply the same edit everywhere.
*/}}
{{- define "estabilis.labels" -}}
estabilis.io/component: {{ .Chart.Name }}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/part-of: estabilis-platform
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "estabilis.annotations" -}}
estabilis.io/platform: "Estabilis Platform"
estabilis.io/chart-version: {{ .Chart.Version | quote }}
estabilis.io/website: "https://estabilis.com"
estabilis.io/source: "https://github.com/Estabilis/estabilis-platform"
estabilis.io/support: "ops@estabilis.com"
estabilis.io/license: "proprietary"
{{- include "estabilis.provenanceAnnotations" . }}
{{- end -}}

{{- define "estabilis.provenanceAnnotations" -}}
{{- if and .Values.global .Values.global.provenance .Values.global.provenance.gitRevision }}
estabilis.io/git-revision: {{ .Values.global.provenance.gitRevision | quote }}
estabilis.io/git-source: {{ .Values.global.provenance.gitSource | quote }}
estabilis.io/built-at: {{ .Values.global.provenance.builtAt | quote }}
estabilis.io/build-id: {{ .Values.global.provenance.buildId | quote }}
{{- end }}
{{- end -}}

{{- define "estabilis.metadata" -}}
labels:
  {{- include "estabilis.labels" . | nindent 2 }}
annotations:
  {{- include "estabilis.annotations" . | nindent 2 }}
{{- end -}}

{{/*
Slack channel helpers.

`slack.channels` is a map, and Helm ranges over a map in key order, not in
the order the keys were written. Alertmanager routes are first-match, so the
order matters: each channel carries an integer `order` and the routes and
receivers are emitted sorted by it (ascending, ties broken by key).

"mimir-alertmanager-config.channelNames" returns the channel keys in that
order, space-separated. Keys must be valid Kubernetes Secret keys and must
not contain spaces; `order` must be a positive integer.
*/}}
{{- define "mimir-alertmanager-config.channelNames" -}}
{{- $sorted := list -}}
{{- range $name, $ch := .Values.slack.channels -}}
{{- $sorted = append $sorted (printf "%08d|%s" (int (default 1000 $ch.order)) $name) -}}
{{- end -}}
{{- $names := list -}}
{{- range sortAlpha $sorted -}}
{{- $names = append $names (index (splitList "|" .) 1) -}}
{{- end -}}
{{- join " " $names -}}
{{- end -}}

{{/*
Upper-case token for a channel key, used in the webhook placeholder and in
the env var that carries the webhook into the render-config container.
`critical` -> `CRITICAL`, `data-ingest` -> `DATA_INGEST`.
*/}}
{{- define "mimir-alertmanager-config.channelToken" -}}
{{- . | upper | replace "-" "_" -}}
{{- end -}}

{{/*
Name of the secret in the platform secret store that holds a channel's
webhook URL. Precedence:
  1. `slack.channels.<key>.secretName`, when set;
  2. `kvSecrets.slackWebhook<Key>` for critical, warnings and info, so the
     prefixed paths platform-root injects on AWS keep working;
  3. `platform-alertmanager-slack-<key>`.
Called with (dict "name" <key> "channel" <channel> "root" $).
*/}}
{{- define "mimir-alertmanager-config.secretName" -}}
{{- $kvKey := printf "slackWebhook%s" (title .name) -}}
{{- if .channel.secretName -}}
{{- .channel.secretName -}}
{{- else if hasKey .root.Values.kvSecrets $kvKey -}}
{{- index .root.Values.kvSecrets $kvKey -}}
{{- else -}}
{{- printf "platform-alertmanager-slack-%s" .name -}}
{{- end -}}
{{- end -}}
