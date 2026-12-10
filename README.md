# hello-k3s

一个最小的 Python 服务，只用标准库，部署到本地 k3s（Colima）。启动时打印 `Hello, World!`，只提供一个接口 `GET /healthz`，返回 `{"status": "ok"}`。

## 前置条件

需要先启动带 k3s 的 Colima 虚拟机：

```bash
colima start k3s --kubernetes --runtime containerd
```

## 使用

```bash
make build    # 在 k3s 虚拟机里构建镜像，k3s 直接可用，不需要镜像仓库
make deploy   # 部署 Deployment 和 LoadBalancer Service
make test     # 分别从集群内部和 localhost:8088 检查一次 /healthz
make clean    # 删除部署
```

部署完成后，用浏览器打开 http://localhost:8088/healthz 。

`IMAGE`、`PROFILE`、`CONTEXT` 都可以覆盖，例如 `make build deploy IMAGE=hello-k3s:0.2.0`。如果改了镜像版本号，`k8s.yaml` 里的 `image` 也要同步修改。
