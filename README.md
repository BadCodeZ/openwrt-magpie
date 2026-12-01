<div align="center">

# openwrt-magpie

**把 [magpie](https://github.com/yetone/magpie) 变成 OpenWrt 上开箱可用的 AI 网关**

在本机跑一个 OpenAI 兼容网关，局域网里的 Claude Code、Codex、Gemini CLI 等客户端统一从这里取模型、统一计费与路由。

[![Release](https://img.shields.io/github/v/release/BadCodeZ/openwrt-magpie?style=flat-square)](https://github.com/BadCodeZ/openwrt-magpie/releases)
[![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-25.12%2B-00A3E0?style=flat-square)](https://openwrt.org)
[![Arch](https://img.shields.io/badge/arch-aarch64__generic-lightgrey?style=flat-square)]()
[![Package](https://img.shields.io/badge/package-apk%20tools%203.x-2496ED?style=flat-square)]()

[功能](#功能特性) · [安装](#安装) · [配置](#配置说明) · [FAQ](#常见问题) · [打包](#重新打包)

</div>

## 功能特性

| 特性 | 说明 |
| :--- | :--- |
| **服务托管** | procd 托管，开机自启，进程崩溃自动重拉（`respawn 3600 5 5`） |
| **UCI 配置** | 全部配置集中在 `/etc/config/magpie`，命令行与 LuCI 页面双向可改 |
| **LuCI 面板** | 服务 → Magpie：运行状态、内存占用、带密钥的访问链接、端口/局域网开关、启停 |
| **访问密钥** | 首次启动自动生成 16 位并写回 UCI，重启后链接不变；支持随时更换或随机生成 |
| **OpenAI 兼容网关** | `:3425/v1`，支持局域网共享，可在 Gateway 页为每个客户端单独签发密钥与额度 |
| **插件运行时** | 附带 musl 版 Bun 下载脚本，直接解决 OpenWrt 上装插件报 libc 不匹配的问题 |
| **打包脚本** | 设备上一条命令重打 apk，自动清空密钥、路径归一，产物可直接分发 |

## 安装

> 适用于 **OpenWrt 25.12+ / apk-tools 3.x / `aarch64_generic`**。
> 其它架构需在目标设备上用 [打包脚本](#重新打包) 重打。

### 方式一：apk 包（推荐）

从 [Releases](https://github.com/BadCodeZ/openwrt-magpie/releases/latest) 下载两个 apk，传到设备（scp / 局域网 HTTP / U 盘均可）：

```sh
apk add --allow-untrusted --force-non-repository \
  magpie-<版本>-r0.apk luci-app-magpie-<版本>-r0.apk

/etc/init.d/magpie enable
/etc/init.d/magpie start

uci get magpie.main.web_key    # 取访问密钥
```

两个参数缺一不可：包未做 OpenWrt 官方签名（`--allow-untrusted`），也不在软件源里（`--force-non-repository`）。

### 方式二：脚本安装

适合没有 apk 工具链、或想从源码文件直接部署的场景：

```sh
git clone https://github.com/BadCodeZ/openwrt-magpie.git
cd openwrt-magpie
sh scripts/get-magpie.sh      # 下载 magpie 二进制
sh scripts/install.sh         # 部署文件并启动服务
```

## 首次配置

### 1. 数据目录

默认 `data_dir=/mnt/magpie/home`，供应商、插件、登录态都放这里。**如果设备没有独立存储分区，务必先改**，否则会写进 flash：

```sh
uci set magpie.main.data_dir='/mnt/你的磁盘/magpie/home'
uci commit magpie
/etc/init.d/magpie restart
```

### 2. 打开管理页

```
http://<设备IP>:3430/?k=<web_key>
```

密钥也可以在 LuCI 的「服务 → Magpie」页面点「显示」看到。首次访问后浏览器会记住登录态。

### 3. 插件运行时（可选）

OpenWrt 用 musl，而 magpie 自动下载的 Bun 是 glibc 版，装插件会报：

```
this system can't start the Bun magpie downloaded ... the build doesn't match this system's C library
```

装一次 musl 版 Bun：

```sh
sh /usr/bin/get-bun-musl.sh
# 默认落到 /mnt/magpie/bun/magpie-bun

uci set magpie.main.bun_path='/你的/目录/magpie-bun'
uci commit magpie
/etc/init.d/magpie restart
```

不装插件可跳过这步，核心网关功能不依赖 Bun。

## 配置说明

| UCI 键 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `enabled` | `1` | 是否随服务启动 |
| `port` | `3430` | Web 管理端口 |
| `listen_lan` | `1` | `1` 局域网可访问，`0` 仅本机 |
| `gateway_only` | `1` | `1` 仅网关模式（隐藏 Agents/会话页） |
| `web_key` | 空 | 访问密钥，空则首次启动自动生成 16 位 |
| `data_dir` | `/mnt/magpie/home` | 数据目录 |
| `bin` | `/usr/bin/magpie` | 主程序路径 |
| `bun_path` | `/mnt/magpie/bun/magpie-bun` | 插件用 Bun，文件不存在则不注入该变量 |

修改后统一：

```sh
uci commit magpie
/etc/init.d/magpie restart
```

## 端口

| 端口 | 用途 | 鉴权 |
| :--- | :--- | :--- |
| `3430` | Web 管理页 | `?k=<web_key>`，登录后 cookie 有效 |
| `3425` | OpenAI 兼容网关 | 局域网模式需在 Gateway 页建访问密钥；默认仅本机 |

> 给多个人用，请在 Gateway 页为每人单独签发密钥并设额度，**不要共享管理密钥**。

## 迁移已有配置

从另一台 magpie 迁移，只需搬这三样（都在 `data_dir/.config/magpie/`）：

```
providers.json     供应商（含密钥）
plugins.json       插件清单
plugins/           插件包本体
plugin-auth.json   插件登录态（明文，可直接用）
```

**不要搬**：`gateway.json`、`caller-keys.json`、`install-id`、`cli-identity.json`、
`settings.json` 里的 `lan`/`lanKey`，以及任何带 `runtime/` 的插件缓存（平台相关二进制）。

## 常见问题

<details>
<summary><b>装包时报 <code>uninstallable</code></b></summary>

包架构与设备不符。确认设备架构：

```sh
cat /etc/apk/arch     # 通常是 aarch64_generic
```

本仓库的包是 `aarch64_generic`。`x86_64` 等架构请在目标设备上重打。
</details>

<details>
<summary><b>升级后配置被覆盖了吗</b></summary>

没有。apk 对已存在的 `/etc/config/magpie` 会保留，新模板另存为 `magpie.apk-new`，需要时自行比对合并。
</details>

<details>
<summary><b>管理页打不开 / 返回 401</b></summary>

访问链接必须带 `?k=<web_key>`。密钥在 LuCI 页面「访问密钥」区可见。换过密钥后旧 cookie 立即失效，需要用新链接重新登录。
</details>

<details>
<summary><b>装插件报 Bun 的 libc 不匹配</b></summary>

见上文「插件运行时」。执行 `sh /usr/bin/get-bun-musl.sh` 后重启服务即可。
</details>

<details>
<summary><b>网关能连上但不返回内容</b></summary>

先确认供应商已登录、模型可用：

```sh
curl -s http://127.0.0.1:3425/v1/models | head
```

再看管理页 Providers 里对应条目是否显示 `signed in`。
</details>

## 重新打包

设备上装一次 apk-tools 静态版（含 `mkpkg`）：

```sh
curl -L -o /tmp/apts.apk \
  https://dl-cdn.alpinelinux.org/alpine/edge/main/aarch64/apk-tools-static-3.0.11-r0.apk
apk add --allow-untrusted --force-non-repository --root /tmp/apts --initdb /tmp/apts.apk
cp /tmp/apts/sbin/apk.static /mnt/magpie/tools/apk.static
chmod 755 /mnt/magpie/tools/apk.static
```

然后：

```sh
sh scripts/magpie-build-apk.sh
# 输出到 <data_dir 同级>/apk/magpie-<版本>/
```

脚本会读取当前安装的 magpie 版本，并：

- 清空配置模板里的 `web_key`，不把本机密钥打进包
- 把 `data_dir`/`bun_path` 归一为 `/mnt/magpie/...`，不把本机挂载点带出去

> **架构必须写对**：`arch` 用 `aarch64_generic`，写成 `aarch64` 包能生成但装不上。

## 卸载

```sh
/etc/init.d/magpie stop
/etc/init.d/magpie disable
apk del luci-app-magpie magpie
```

apk 只删除包内文件，`data_dir` 下的供应商、插件、会话等用户数据不会被清，需要自行删除。

## 仓库结构

```
etc/config/magpie                          UCI 配置模板
etc/init.d/magpie                          procd 服务脚本
usr/lib/lua/luci/controller/magpie.lua     LuCI 控制器
usr/lib/lua/luci/view/magpie/overview.htm  LuCI 页面
scripts/install.sh                         手工安装
scripts/get-magpie.sh                      下载 magpie 二进制
scripts/get-bun-musl.sh                    下载 musl 版 Bun
scripts/magpie-build-apk.sh                打 apk 包
docs/INSTALL.txt                           详细安装说明
```

## 已知限制

- 只提供 CLI 构建，无桌面 GUI；Web 管理页由 magpie 自带
- 仅 `aarch64_generic` 预编译，其它架构需自行重打
- 包未签名，需 `--allow-untrusted` 安装

## 致谢

- [yetone/magpie](https://github.com/yetone/magpie) — 上游项目，MIT
- [Alpine apk-tools](https://gitlab.alpinelinux.org/alpine/apk-tools) — `mkpkg` 打包工具

## 许可

本仓库的打包脚本、服务脚本与 LuCI 页面：**MIT**。
magpie 本体：MIT，版权归 yetone 及贡献者。
