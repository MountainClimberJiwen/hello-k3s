# ship/：本地端到端测试的部署配置

本地测试时，这个仓库同时充当应用源码仓库和 `ship-apps`。集群是 Colima 虚拟机 `argocd` 里的 K3s（kube context `colima-argocd`）。

## 流程

```
源码（仓库根目录）──Argo Workflows + BuildKit──► 本地 registry：localhost:5000/hello-k3s:main
                                                       │ 产生新 digest
Argo CD Image Updater ◄───────────────────────────────┘
   └─ 开 PR：更新 ship/apps/demo/dev/hello/values.yaml 的 image.spec（ship-bot）
合并到 main ──► ApplicationSet ship-services ──► Application demo-dev-hello ──► namespace ship-demo-dev
           ──► Traefik ──► http://hello-demo.ship.localhost:18080/healthz
```

Argo CD 是唯一写入服务资源的组件；服务的任何变更都以修改 `ship/apps/` 的 PR 形式进入。

## 目录

| 路径 | 内容 |
|---|---|
| `chart/` | Ship chart：Deployment、Service、Ingress。镜像必须按 digest 引用；Pod 不挂 SA token，满足 restricted。生产中这个 chart 由 infra 维护，不放在业务仓库 |
| `apps/<project>/<environment>/<service>/` | `release.json`：ApplicationSet 据此发现服务；`values.yaml`：服务配置 |
| `argocd/` | AppProject `ship`、ApplicationSet `ship-services`、Image Updater 规则 |
| `build/` | 构建模板（Argo Workflows）和触发脚本 `run.sh` |
| `platform/` | 本地 registry、namespace（含配额和默认拒绝的 NetworkPolicy）、Image Updater 的 registry 配置 |
| `bootstrap.sh` | 一次性安装上述平台组件，可重复执行 |
| `e2e/` | 发布生命周期端到端测试：步骤、Openship CLI 输入生成脚本、hello 的初始配置。`apps/` 不预置服务，由测试的“创建服务”一步通过 CLI 提交 |

## 使用

```bash
ship/bootstrap.sh          # 安装平台组件（kubectl 只在这里使用）
ship/build/run.sh [rev]    # 构建并推送，打印 localhost:5000/hello-k3s@sha256:…
```

Image Updater 开 PR 需要 Secret `ship-bot/ship-bot-github`（只有 `argocd-image-updater-controller` 能读，由 `platform/argocd/harden.sh` 管理）：`username` 为 GitHub 用户名，`password` 为只授权本仓库、具备 Contents 和 Pull requests 读写权限的 fine-grained token。Secret 只存在集群里，不进 Git。

## 本地专用，生产不照搬

- registry 是明文 HTTP，没有认证。
- 构建用特权 BuildKit（Ubuntu 24.04 禁止非特权 user namespace，rootless BuildKit 起不来），只放在 `ship-build` namespace。
- digest 写在 `values.yaml`，不是原设计的 `release.json`：Image Updater 只能回写 Helm values 或 kustomization。
- 本地收不到 GitHub webhook，Argo CD 每 3 分钟轮询一次 `main`。
