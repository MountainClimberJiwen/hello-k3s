# 发布生命周期端到端测试

按架构图走一个服务的关键生命周期。写操作都以 PR 进入 `main`，由 Argo CD 部署；CLI 是 Openship CLI（fork 的 `remove-kubernetes-access` 分支构建产物）。

```bash
ship/e2e/openship <命令>     # 用 ~/.bun/bin/bun 运行 openship/apps/cli/dist/index.js（bun 不在 PATH 上）
```

## 前提（一次性）

1. `main` 已包含 `ship/`，并已执行 `ship/bootstrap.sh`。
2. Secret `argocd/ship-bot-github`：Image Updater 用它开 PR（见 `ship/README.md`）。Image Updater v1.5 只接受和 Argo 应用同一 namespace（`argocd`）里的回写 Secret。
3. CLI 登录：在 http://openship.ship.localhost:18080/settings?tab=tokens 创建 PAT 并复制，执行 `ship/e2e/openship-login.sh`（从剪贴板读取，不打印 token）。
4. Openship 写仓库：执行 `ship/e2e/openship settings clone-token - --default`，从 stdin 传入只授权 hello-k3s、具备 Contents 和 Pull requests 读写权限的 GitHub token。实例级 token（`openship github token`，或 dashboard 的 Git 设置）只用于读，写仓库会返回 403。

## 写入方式

`publish-input.py` 以 `main` 当前 commit 为基准生成 `git publish` 的输入（含 `provider: github`），每个文件给出完整内容：

```bash
ship/e2e/publish-input.py --title "<标题>" <仓库路径>=<本地文件> ... > input.json
ship/e2e/openship git publish --yes input.json   # 建分支 openship/changes/<requestId> 并开 draft PR
```

draft PR 需要先在 GitHub 上标记 Ready for review 再合并。合并后约 3–4 分钟生效（Argo 轮询 `main`）。

## 步骤与结果

| # | 生命周期 | 操作 | 预期 | 结果（2026-12-11） |
|---|---|---|---|---|
| 1 | 登录 | `openship token list` | 返回 PAT 列表 | 通过 |
| 2 | 创建服务 | `ship/build/run.sh` 得到 D1，写进 `hello-values.yaml`；`git publish` 新增 `release.json` 和 `values.yaml` | 出现应用 `demo-dev-hello`，Synced/Healthy；http://hello-demo.ship.localhost:18080/healthz 返回 200 | 通过（PR #2） |
| 3 | 改代码发布 | 合并改 `app.py` 的 PR；`ship/build/run.sh` 得到 D2；Image Updater 开 PR 更新 `image.spec`，合并 | `/healthz` 返回新版本 | 由另一个会话单独验证 |
| 4 | 改环境变量 | `git publish`：`env.GREETING` 设为新值；合并 | `/` 的 `message` 变成新值 | 未执行 |
| 5 | 加域名 | `git publish`：`domain.hosts` 加 `hello.custom.localhost`；合并 | http://hello.custom.localhost:18080/healthz 返回 200 | 通过（PR #4），原域名仍返回 200 |
| 6 | 查看状态 | Openship CLI 没有对接 Argo（缺口） | 记录缺口 | 未执行 |
| 7 | 查看日志 | Openship CLI 读不到集群日志（缺口） | 记录缺口 | 未执行 |
| 8 | 回滚 | `git publish`：`image.spec` 改回旧 digest；合并 | 回到旧版本 | 未执行 |
| 9 | 删除服务 | `git publish --delete` 两个文件；合并 | 应用被删除，`ship-demo-dev` 中没有残留资源 | 未执行 |

## 已知问题

- AppProject `ship` 原来只允许 Deployment、Service、Ingress，Argo CD 因此不把 Pod 放进资源树，应用的镜像摘要为空，Image Updater 会跳过镜像。当时用 `forceUpdate: true` 绕过，结果它每轮都重推同一个分支，PR #3 合并后 GitHub 返回 422（No commits between main and …）。现在的做法：项目白名单加上 Pod 和 ReplicaSet（Argo 的 RBAC 只允许读它们，所以 Git 仍然创建不了），去掉 `forceUpdate`。
- Image Updater 回写的格式是 `<镜像>:<tag>@sha256:…`。初始 `values.yaml` 用别的写法时，它会开一个只改格式、digest 不变的 PR（PR #3）。`hello-values.yaml` 已改成这种写法。
- 新的 Ship namespace 除了在 `ship/platform/namespaces.yaml` 里创建，还要加进 `platform/argocd/harden.sh` 的列表，否则 Argo 无权部署进去。
