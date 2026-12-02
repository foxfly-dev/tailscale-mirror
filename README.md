# Tailscale amd64 Mirror

在服务器无法直接访问 `pkgs.tailscale.com` 时，通过 GitHub Releases 分发官方静态二进制压缩包（`x86_64` / `amd64`）及一键安装脚本。

## 一键安装

```bash
curl -fsSL https://github.com/foxfly-dev/tailscale-mirror/releases/latest/download/install.sh | sudo bash
```

如果 Release 下载脚本较慢，也可以使用 `raw.githubusercontent.com` 地址：

```bash
curl -fsSL https://raw.githubusercontent.com/foxfly-dev/tailscale-mirror/main/install.sh | sudo bash
```

安装完成后，登录 Tailscale：

```bash
sudo tailscale up
```

## 可选环境变量

### 指定版本（`VERSION`）

```bash
curl -fsSL https://github.com/foxfly-dev/tailscale-mirror/releases/latest/download/install.sh | sudo VERSION=1.104.7 bash
```

### 使用 GitHub 加速代理（`GH_PROXY`）

若服务器访问 GitHub 也较慢，可通过 `GH_PROXY` 指定代理前缀：

```bash
curl -fsSL https://ghproxy.example/https://github.com/foxfly-dev/tailscale-mirror/releases/latest/download/install.sh | sudo GH_PROXY=https://ghproxy.example/ bash
```

## 卸载

```bash
curl -fsSL https://github.com/foxfly-dev/tailscale-mirror/releases/latest/download/install.sh | sudo bash -s -- --uninstall
```

> 卸载会停止并移除 `tailscaled` 服务及二进制文件，但会保留 `/var/lib/tailscale` 中的状态数据。

## 自动同步说明

仓库配置了 GitHub Actions（`.github/workflows/release.yml`）：
- 每周一 UTC 03:00 自动检查 Tailscale 最新稳定版，若有新版本则自动拉取官方 `amd64` 静态包、校验 SHA256 并发布到 GitHub Release。
- 也可以在 GitHub Actions 页面手动触发 `Mirror Tailscale amd64` 工作流（可留空自动同步最新版，或填写指定版本号）。
