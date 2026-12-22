{{- /*
Alertmanager configuration template for Mimir.

Two layers of templating:
  1. Helm `tpl` renders this file at chart-sync time, materialising the
     channel names, routing tree, repeat intervals, etc. from
     .Values.slack.* into static YAML.
  2. The rendered YAML still contains __SLACK_WEBHOOK_<KEY>__ placeholders
     for the secret values; the Job's initContainer substitutes those
     at runtime before calling `mimirtool alertmanager load`.

The double-curly literals like `{{` `}}` you see below escape the
inner Go templates that Alertmanager itself processes when formatting
each notification (so the sequence `{{` ... `}}` survives Helm rendering
and reaches Alertmanager intact).

Template functions: Alertmanager uses Go text/template + a small set of
helpers (toUpper, toLower, title, join, match, reReplaceAll, safeHtml,
stringSlice). It does NOT include Sprig's `default` — use `or` (text/
template builtin: returns first non-empty arg) for missing-label fallback.
Confirmed in cortex prd 2026-05-03 by `function "default" not defined`
notify error.

Channels: one route and one receiver per enabled entry of
.Values.slack.channels, emitted in ascending `order` (see
"mimir-alertmanager-config.channelNames" in _helpers.tpl). A channel
matches `tier="<tier>"` unless it sets `matchers`, a list of Alertmanager
matcher strings that replaces the tier matcher. Routes are first-match,
so a channel with narrower matchers must have a lower `order` than the
tier channel it carves alerts out of.
*/ -}}
route:
  receiver: slack-{{ include "mimir-alertmanager-config.defaultChannel" . }}
  group_by: {{ toJson .Values.slack.defaults.groupBy }}
  group_wait: {{ .Values.slack.defaults.groupWait }}
  group_interval: {{ .Values.slack.defaults.groupInterval }}
  repeat_interval: {{ .Values.slack.defaults.repeatInterval }}
  routes:
{{- range $name := splitList " " (include "mimir-alertmanager-config.channelNames" .) }}
{{- $ch := index $.Values.slack.channels $name }}
{{- if $ch.enabled }}
    - matchers:
{{- if $ch.matchers }}
{{- range $ch.matchers }}
        - {{ toJson . }}
{{- end }}
{{- else }}
        - tier="{{ $ch.tier }}"
{{- end }}
      receiver: slack-{{ $name }}
      group_wait: {{ $ch.groupWait }}
      repeat_interval: {{ $ch.repeatInterval }}
{{- if eq $name "critical" }}
      continue: {{ $.Values.slack.criticalContinue }}
{{- else if hasKey $ch "continue" }}
      continue: {{ $ch.continue }}
{{- end }}
{{- end }}
{{- end }}

inhibit_rules:
  # A firing critical alert silences related warning/info alerts so a
  # single underlying incident doesn't page three times in three channels.
  - source_matchers:
      - severity="critical"
    target_matchers:
      - severity=~"warning|info"
    equal: [alertname, namespace]

receivers:
{{- range $name := splitList " " (include "mimir-alertmanager-config.channelNames" .) }}
{{- $ch := index $.Values.slack.channels $name }}
{{- if $ch.enabled }}
  - name: slack-{{ $name }}
    slack_configs:
      - api_url: __SLACK_WEBHOOK_{{ include "mimir-alertmanager-config.channelToken" $name }}__
        channel: '{{ $ch.channelName }}'
        send_resolved: {{ if hasKey $ch "sendResolved" }}{{ $ch.sendResolved }}{{ else }}{{ $.Values.slack.defaults.sendResolved }}{{ end }}
        color: '{{ $ch.color }}'
        title: '{{`[{{ .Status | toUpper }}] {{ .GroupLabels.alertname }}`}}'
        text: |
          {{`*Cluster:* {{ or .CommonLabels.cluster "?" }}`}}
          {{`*Namespace:* {{ or .CommonLabels.namespace "?" }}`}}
{{- if $ch.compactText }}
          {{`*Tier:* {{ or .CommonLabels.tier "?" }}`}}
          {{`{{ range .Alerts -}}`}}
          {{`  • {{ .Annotations.summary }}{{ if .Annotations.runbook_url }}`}}
          {{`    Runbook: {{ .Annotations.runbook_url }}{{ end }}`}}
          {{`{{ end }}`}}
{{- else }}
          {{`*Tier:* {{ or .CommonLabels.tier "?" }} | *Severity:* {{ or .CommonLabels.severity "?" }}`}}
          {{`{{ range .Alerts -}}`}}
          {{`  • *{{ .Annotations.summary }}*`}}
          {{`    {{ .Annotations.description }}{{ if .Annotations.runbook_url }}`}}
          {{`    Runbook: {{ .Annotations.runbook_url }}{{ end }}`}}
          {{`{{ end }}`}}
{{- end }}
{{- end }}
{{- end }}
