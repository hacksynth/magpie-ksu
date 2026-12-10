# magpie-ksu

Magisk / KernelSU / APatch 模块：以 root 运行 [yetone/magpie](https://github.com/yetone/magpie) LLM 网关。
直接使用官方发布的 `magpie-cli-android-arm64` 预编译二进制（bionic，来自 [magpie-releases](https://github.com/yetone/magpie-releases)），不自行编译。结构参考 [NetProxy-Magisk](https://github.com/Fanju6/NetProxy-Magisk)。

## 安装

1. 从 [Releases](https://github.com/hacksynth/magpie-ksu/releases/latest) 下载 `Magpie_<magpie 版本>_r<构建号>.zip`（仅 arm64）。
2. 在 Root 管理器中刷入。已有数据时用音量键选择：**音量+ 保留数据**（默认，10 秒无操作）/ **音量- 全新安装**（需再次确认）。
3. 首次安装重启后生效；已安装时升级会在后台热切换模块目录并恢复服务，无需重启。

## 使用

| 入口 | 说明 |
|---|---|
| 模块操作按钮 | 启动 / 停止服务，并显示网关地址与 Web UI 链接 |
| 模块 WebUI | 状态、启停、重启、开机自启、日志、打开 magpie Web UI |
| `magpiectl` | 终端管理，见下 |

- 网关：`http://127.0.0.1:3425`（OpenAI / Anthropic / Gemini 兼容）
- magpie Web UI：`http://127.0.0.1:3430/?k=<key>`（key 固定保存在 `/data/adb/magpie/web.key`）

```sh
CTL=/data/adb/modules/magpie/magpiectl
su -c $CTL service start|stop|restart|toggle|status
su -c $CTL autostart on|off|status
su -c $CTL url        # Web UI 链接
su -c $CTL log 100    # 服务日志
su -c $CTL cli provider add deepseek sk-...   # 任意 magpie 命令，与服务共用配置
alias magpie="su -c $CTL cli"                 # 方便起见
```

客户端（如 Termux 里的 Claude Code / Codex）：

```sh
export OPENAI_BASE_URL=http://127.0.0.1:3425/v1     OPENAI_API_KEY=magpie
export ANTHROPIC_BASE_URL=http://127.0.0.1:3425     ANTHROPIC_API_KEY=magpie
```

## 配置与数据

- 所有数据（配置、订阅登录、密钥、日志）位于 `/data/adb/magpie`，与模块目录分离；卸载不删除，需要时手动 `rm -rf /data/adb/magpie`。
- `/data/adb/magpie/magpie.conf`：`AUTOSTART`、`MAGPIE_ADDR`、`WEB_ENABLE`、`WEB_ADDR`，改完 `magpiectl service restart`。
- `MAGPIE_ADDR=0.0.0.0:3425` 可局域网共享，远程请求需 gateway key：`magpiectl cli gateway-key add <名字>`。
- 运行时状态（PID、锁）在 `/dev/magpie`（tmpfs，重启清空）。
- 模块已负责更新二进制，建议关闭 magpie 自更新：`magpiectl cli update auto off`。

## 发布

`release.yml` 每 6 小时检查 magpie-releases 新版本；`src/module` 有改动推送到 main 时也会构建。流程：下载并校验 SHA256 → 测试 → 7z（ZIP + XZ）打包 → 发布 Release，附 `update.json`（管理器内更新）和 `changelog.md`。

- 版本：`<magpie tag>-r<仓库提交数>`，versionCode = `(major·100000 + minor·10000 + patch)·1000 + 提交数`
- 手动：Actions → 发布 → 可指定 magpie 版本

## 源码结构

```text
src/module/          模块文件（magpiectl、service/action/customize/uninstall、WebUI）
.github/scripts/     版本解析、二进制下载校验、打包
.github/workflows/   CI 与发布
tests/               脚本与生命周期回归测试（假二进制）
```

本地测试：`sh tests/module_scripts_test.sh`

## 许可

模块脚本 MIT；magpie 为 MIT，版权归原作者。
