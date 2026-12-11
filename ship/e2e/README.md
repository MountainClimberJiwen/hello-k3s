# 发布生命周期端到端测试

按架构图走一个服务的关键生命周期。写操作都以 PR 进入 `main`，由 Argo CD 部署；CLI 是 Openship CLI（`remove-kubernetes-access` 分支源码）。

```bash
alias openship='bun /Users/air/hellyeah-paas/openship/apps/cli/src/index.ts'
```

## 前提（一次性）

1. `main` 已包含 `ship/`（合并 `ship-e2e`），并已执行 `ship/bootstrap.sh`。
2. Secret `argocd/ship-bot-github`：Image Updater 用它开 PR（见 `ship/README.md`）。
3. Openship 已连接 GitHub，能写 hello-k3s（Contents、Pull requests 读写）：`openship github connect`。
4. CLI 已登录：在 http://openship.ship.localhost:18080 经 Authentik 登录后创建 PAT，再 `openship login --api-url http://openship.ship.localhost:18080 --token-file <file>`。

## 步骤

| # | 生命周期 | 操作 | 预期 |
|---|---|---|---|
| 1 | 登录 | `openship token list` | 返回 PAT 列表 |
| 2 | 创建服务 | `ship/build/run.sh` 得到 D1，写进 `hello-values.yaml`；`publish-input.py` 生成新增 `release.json` 和 `values.yaml` 的输入；`openship git publish <input>`；把 draft PR 转为正式 PR 并合并 | 出现应用 `demo-dev-hello`，Synced/Healthy；http://hello-demo.ship.localhost:18080/healthz 返回 200 |
| 3 | 改代码发布 | 合并改 `app.py` 的 PR（新增 `GET /`）；`ship/build/run.sh` 得到 D2；Image Updater 开 PR 更新 `image.spec`，合并 | `/` 返回 `{"message": "Hello, World!", "version": "2"}` |
| 4 | 改环境变量 | `openship git publish`：`env.GREETING` 设为新值；合并 | `/` 的 `message` 变成新值 |
| 5 | 加域名 | `openship git publish`：`domain.hosts` 加 `hello.custom.localhost`；合并 | http://hello.custom.localhost:18080/healthz 返回 200 |
| 6 | 查看状态 | Openship CLI 没有对接 Argo（缺口）；暂用只读 Argo 查询 | 记录缺口 |
| 7 | 查看日志 | Openship CLI 读不到集群日志（缺口）；暂用只读 `kubectl logs` | 记录缺口 |
| 8 | 回滚 | `openship git publish`：`image.spec` 改回 D1；合并 | `/` 返回 404（回到旧版本） |
| 9 | 删除服务 | `openship git publish --delete` 两个文件；合并 | 应用被删除，`ship-demo-dev` 中没有残留资源 |
