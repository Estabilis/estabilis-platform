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

{{/*
Uppercase, shell-safe suffix for an extra Slack channel's webhook
placeholder and env var: `data-platform` -> `DATA_PLATFORM`.

Shared by files/alertmanager.yaml.tpl (which writes the
__SLACK_WEBHOOK_<SUFFIX>__ placeholder) and templates/upload-job.yaml
(which substitutes it from $SLACK_WEBHOOK_<SUFFIX>). Both MUST derive the
suffix the same way, hence one helper instead of two inline expressions.
Dots and dashes are illegal in POSIX env var names, so both collapse to
underscore.
*/}}
{{- define "estabilis.amWebhookEnvSuffix" -}}
{{- . | upper | replace "-" "_" | replace "." "_" -}}
{{- end -}}

{{- define "estabilis.metadata" -}}
labels:
  {{- include "estabilis.labels" . | nindent 2 }}
annotations:
  {{- include "estabilis.annotations" . | nindent 2 }}
{{- end -}}
