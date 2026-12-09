# magpie-ksu

KernelSU（也兼容 Magisk / APatch）模块：开机后以 root 运行 [yetone/magpie](https://github.com/yetone/magpie) 网关。
直接使用官方发布的 `magpie-cli-android-arm64` 预编译二进制（bionic 链接，来自 [magpie-releases](https://github.com/yetone/magpie-releases)），不自行编译。

## 安装

从 [Releases](https://github.com/hacksynth/magpie-ksu/releases/latest) 下载 `magpie-ksu-<版本>.zip`，在 KernelSU 管理器里安装并重启。仅支持 arm64。

## 使用

- 网关：`http://127.0.0.1:3425`（OpenAI / Anthropic / Gemini 兼容）
- Web UI：`http://127.0.0.1:3430/?k=<key>`，点模块的 **Action** 按钮或打开模块 **WebUI** 获取链接
- 命令行（root）：
  ```sh
  su -c magpie provider add deepseek sk-...
  su -c magpie quota
  su -c magpie url        # 打印 Web UI 链接
  su -c magpie restart    # start / stop / restart 服务
  ```

Termux 等客户端可直接用：
```sh
export OPENAI_BASE_URL=http://127.0.0.1:3425/v1     OPENAI_API_KEY=magpie
export ANTHROPIC_BASE_URL=http://127.0.0.1:3425     ANTHROPIC_API_KEY=magpie
```

## 配置与数据

- 全部数据（配置、登录、密钥、日志）在 `/data/adb/magpie`，更新/卸载模块都会保留
- `/data/adb/magpie/magpie.conf`：监听地址、是否启用 Web UI。改 `MAGPIE_ADDR=0.0.0.0:3425` 可在局域网共享（远程请求需 gateway key：`su -c magpie gateway-key add <名字>`）
- 日志：`/data/adb/magpie/logs/serve.log`

## 更新

GitHub Actions 每 6 小时检查 magpie-releases 最新版本，自动下载、校验 SHA256、打包并发布 Release，同时更新 `update.json`，KernelSU 管理器内可直接收到模块更新。也可在 Actions 里手动运行 `build` 并指定 tag。

本地构建：`./build.sh [tag]`，产物在 `out/`。

## 许可

模块脚本 MIT；magpie 本身为 MIT，版权归原作者。
