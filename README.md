# openwrt-magpie

把 [yetone/magpie](https://github.com/yetone/magpie) 做成 OpenWrt 插件：本地跑一个 OpenAI 兼容网关，局域网里的 Claude Code / Codex / Gemini CLI 等客户端统一从这里取模型。

- 上游：magpie（MIT），CLI 构建，无 GUI
- 本仓库：packaging + procd 服务 + LuCI 页面 + 打包脚本
- 适配：OpenWrt 25.12+ / apk-tools 3.x / `aarch64_generic`

## 特性

| 项 | 说明 |
|---|---|
| 服务托管 | procd（`/etc/init.d/magpie`），开机自启，崩溃重拉 |
| 配置 | UCI `/etc/config/magpie`，可用 `uci` 改，也可在 LuCI 页面改 |
| 管理页 | `http://<设备IP>:3430/?k=<web_key>`，密钥首次启动自动生成并写回 UCI |
| 网关 | `http://<设备IP>:3425/v1`，OpenAI 兼容；局域网共享需在 Gateway 页建访问密钥 |
| LuCI | 服务 → Magpie：状态 / 访问链接 / 密钥 / 端口 / 局域网开关 / 启停 |
| 插件运行时 | 可选 musl 版 Bun，解决 OpenWrt 上装插件报 libc 不匹配 |

## 安装

### 方式一：apk 包（推荐）

从 [Releases](https://github.com/BadCodeZ/openwrt-magpie/releases) 下载两个 apk，传到设备后：

```sh
apk add --allow-untrusted --force-non-repository \
  /tmp/magpie-<版本>-r0.apk /tmp/luci-app-magpie-<版本>-r0.apk

/etc/init.d/magpie enable
/etc/init.d/magpie start

uci get magpie.main.web_key    # 取访问密钥
```

两个参数缺一不可：包未做 OpenWrt 官方签名（`--allow-untrusted`），也不在软件源里（`--force-non-repository`）。

### 方式二：脚本安装（无 apk 工具的旧系统不适用）

```sh
sh scripts/install.sh
```

## 首次配置

**1. 数据目录**

默认 `data_dir=/mnt/mu300-disk/magpie/home`（供应商、插件、登录态都在这）。目标设备没有这个分区时先改：

```sh
uci set magpie.main.data_dir='/mnt/你的磁盘/magpie/home'
uci commit magpie
/etc/init.d/magpie restart
```

**2. 插件运行时（可选）**

OpenWrt 用 musl，而 magpie 自动下载的 Bun 是 glibc 版，装插件会报：

```
this system can't start the Bun magpie downloaded ... the build doesn't match this system's C library
```

装一次 musl 版 Bun 即可：

```sh
sh /usr/bin/get-bun-musl.sh
# 默认落到 /mnt/mu300-disk/magpie/bun/magpie-bun

uci set magpie.main.bun_path='/你的/目录/magpie-bun'
uci commit magpie
/etc/init.d/magpie restart
```

不装插件的话跳过这步，核心网关功能不依赖 Bun。

## 配置项

| UCI 键 | 默认 | 说明 |
|---|---|---|
| `enabled` | `1` | 是否随服务启动 |
| `port` | `3430` | Web 管理端口 |
| `listen_lan` | `1` | `1` 局域网可访问，`0` 仅本机 |
| `gateway_only` | `1` | `1` 仅网关模式（隐藏 Agents/会话页） |
| `web_key` | 空 | 管理页访问密钥，空则首次启动自动生成 16 位 |
| `data_dir` | `/mnt/mu300-disk/magpie/home` | 数据目录 |
| `bin` | `/usr/bin/magpie` | 主程序路径 |
| `bun_path` | `/mnt/mu300-disk/magpie/bun/magpie-bun` | 插件用 Bun，不存在则不注入 |

## 迁移已有配置

只搬这三样（都在 `data_dir/.config/magpie/` 下）：

```
providers.json     供应商（含密钥）
plugins.json       插件清单
plugins/           插件包本体
plugin-auth.json   插件登录态（明文，可直接用）
```

**不要搬**：`gateway.json`、`caller-keys.json`、`install-id`、`cli-identity.json`、
`settings.json` 里的 `lan`/`lanKey`，以及任何带 `runtime/` 的插件缓存（平台相关二进制）。

## 重新打包

设备上装一次 apk-tools 静态版（含 `mkpkg`）：

```sh
curl -L -o /tmp/apts.apk \
  https://dl-cdn.alpinelinux.org/alpine/edge/main/aarch64/apk-tools-static-3.0.11-r0.apk
apk add --allow-untrusted --force-non-repository --root /tmp/apts --initdb /tmp/apts.apk
cp /tmp/apts/sbin/apk.static /mnt/mu300-disk/tools/apk.static
chmod 755 /mnt/mu300-disk/tools/apk.static
```

然后：

```sh
sh scripts/magpie-build-apk.sh
# 输出 /mnt/mu300-disk/magpie/apk/magpie-<版本>/
```

脚本会读当前安装的 magpie 版本，并**清空配置模板里的 `web_key`**，不会把本机密钥打进包。

> `arch` 必须写 `aarch64_generic`，写成 `aarch64` 包能生成但装不上（`uninstallable`）。
> 取真实值：`cat /etc/apk/arch`

## 仓库结构

```
etc/config/magpie                        UCI 配置模板
etc/init.d/magpie                        procd 服务
usr/lib/lua/luci/controller/magpie.lua   LuCI 控制器
usr/lib/lua/luci/view/magpie/overview.htm LuCI 页面
scripts/install.sh                       手工安装
scripts/get-magpie.sh                    下载 magpie 二进制
scripts/get-bun-musl.sh                  下载 musl 版 Bun
scripts/magpie-build-apk.sh              打 apk 包
docs/INSTALL.txt                         面向使用者的安装说明
```

## 已知限制

- 只提供 CLI 构建，无桌面 GUI；Web 管理页由 magpie 自带
- `aarch64_generic` 以外架构需在目标设备上用 `magpie-build-apk.sh` 重打
- 配置文件升级时按 apk 规则保护：已有 `/etc/config/magpie` 会保留，新模板另存为 `magpie.apk.new`

## 许可

本仓库的打包脚本、服务脚本与 LuCI 页面：MIT。
magpie 本体：MIT，版权归 [yetone](https://github.com/yetone/magpie) 及其贡献者。
