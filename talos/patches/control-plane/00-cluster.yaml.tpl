---
# Configure etcd. Talos 1.15 moved cluster.etcd to EtcdMemberConfig and the two
# cannot be combined, so pick the form by the version the node runs. Drop the
# else branch once every control plane runs Talos 1.15.
{{ if semverCompare ">= 1.15.0-0" (.Node.RuntimeData.TalosVersion | default .Node.TalosVersion | default .TalosVersion) -}}
apiVersion: v1alpha1
kind: EtcdMemberConfig
extraArgs:
  listen-metrics-urls: http://0.0.0.0:2381
advertisedSubnets:
  - 192.168.10.0/24
{{- else -}}
cluster:
  etcd:
    extraArgs:
      listen-metrics-urls: http://0.0.0.0:2381
    advertisedSubnets:
      - 192.168.10.0/24
{{- end }}
---
# Allow scheduling on control planes
apiVersion: v1alpha1
kind: KubeNodeConfig
taints:
  node-role.kubernetes.io/control-plane:
    $patch: delete
---
apiVersion: v1alpha1
kind: KubeAPIServerConfig
image: registry.k8s.io/kube-apiserver:{{ .KubernetesVersion }}
certExtraSANs:
  - 127.0.0.1
  - 192.168.10.20
  - k8s.internal
extraArgs:
  # https://kubernetes.io/docs/tasks/extend-kubernetes/configure-aggregation-layer/
  enable-aggregator-routing: "true"
  feature-gates: HPAScaleToZero=true,ImageVolume=true
---
apiVersion: v1alpha1
kind: KubeAdmissionControlConfig
name: PodSecurity
$patch: delete
---
apiVersion: v1alpha1
kind: KubeControllerManagerConfig
image: registry.k8s.io/kube-controller-manager:{{ .KubernetesVersion }}
extraArgs:
  bind-address: 0.0.0.0
  feature-gates: HPAScaleToZero=true
---
apiVersion: v1alpha1
kind: KubeCoreDNSConfig
enabled: false
---
apiVersion: v1alpha1
kind: KubeProxyConfig
enabled: false
image: registry.k8s.io/kube-proxy:{{ .KubernetesVersion }}
---
apiVersion: v1alpha1
kind: KubeSchedulerConfig
image: registry.k8s.io/kube-scheduler:{{ .KubernetesVersion }}
config:
  apiVersion: kubescheduler.config.k8s.io/v1
  kind: KubeSchedulerConfiguration
  profiles:
    - schedulerName: default-scheduler
      plugins:
        score:
          disabled:
            - name: ImageLocality
      pluginConfig:
        - name: PodTopologySpread
          args:
            defaultingType: List
            defaultConstraints:
              - maxSkew: 1
                topologyKey: kubernetes.io/hostname
                whenUnsatisfiable: ScheduleAnyway
extraArgs:
  bind-address: 0.0.0.0
