{{- define "ship.labels" -}}
app.kubernetes.io/name: {{ .Values.service }}
app.kubernetes.io/part-of: ship
ship.frai.ai/project: {{ .Values.project }}
ship.frai.ai/environment: {{ .Values.environment }}
{{- end -}}

{{- define "ship.selector" -}}
app.kubernetes.io/name: {{ .Values.service }}
{{- end -}}

{{- define "ship.image" -}}
{{- $spec := required "image.spec is required" .Values.image.spec -}}
{{- if not (contains "@sha256:" $spec) -}}
{{- fail "image.spec must be pinned by digest (…@sha256:…)" -}}
{{- end -}}
{{- $spec -}}
{{- end -}}

{{- define "ship.limits" -}}
{{- $tiers := dict "S" (list "250m" "512Mi") "M" (list "500m" "1Gi") "L" (list "1" "2Gi") "XL" (list "2" "4Gi") -}}
{{- $tier := required "size must be S, M, L or XL" (get $tiers .Values.size) -}}
cpu: {{ index $tier 0 | quote }}
memory: {{ index $tier 1 | quote }}
{{- end -}}
