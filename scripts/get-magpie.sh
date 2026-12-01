#!/bin/sh
# 下载 magpie 二进制（走国内镜像）并安装 OpenWrt 插件
set -e

URL="https://gh-proxy.com/https://github.com/yetone/magpie/releases/download/v0.1.5254/magpie-cli-linux-arm64"
SHA="925c79b8dacc28291717a426d6b3f8899c89a9979fb153e1e572c5c3ade111bf"
DST=/mnt/mu300-disk/magpie

mkdir -p "$DST"
if [ ! -f "$DST/magpie" ]; then
	echo "下载 magpie-cli-linux-arm64（约 88 MB）..."
	curl -L --retry 2 --retry-delay 2 -o "$DST/magpie" "$URL"
fi
chmod 755 "$DST/magpie"

if command -v sha256sum >/dev/null 2>&1; then
	got=$(sha256sum "$DST/magpie" | awk '{print $1}')
	if [ "$got" != "$SHA" ]; then
		echo "SHA256 不匹配：$got"
		exit 1
	fi
	echo "SHA256 校验通过"
fi

sh "$(dirname "$0")/install.sh"
