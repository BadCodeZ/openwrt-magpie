#!/bin/sh
# Magpie OpenWrt 插件安装/升级
# 前提：二进制已放在 /mnt/mu300-disk/magpie/magpie
set -e

BIN_SRC=/mnt/mu300-disk/magpie/magpie
BIN_DST=/usr/bin/magpie

if [ ! -f "$BIN_SRC" ] && [ ! -f "$BIN_DST" ]; then
	echo "缺少 magpie 二进制：请先把 magpie-cli-linux-arm64 放到 $BIN_SRC"
	exit 1
fi

if [ ! -f "$BIN_DST" ]; then
	echo "复制二进制到 $BIN_DST ..."
	cp "$BIN_SRC" "$BIN_DST"
fi
chmod 755 "$BIN_DST"

mkdir -p /mnt/mu300-disk/magpie/home

/etc/init.d/magpie enable >/dev/null 2>&1 || true
/etc/init.d/magpie restart

rm -f /tmp/luci-indexcache*
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true

sleep 3
echo "== 状态 =="
/etc/init.d/magpie status 2>&1 | head -2 || true
pgrep -af "magpie web" | head -2 || true
echo "== 配置 =="
uci show magpie 2>/dev/null | head -10
echo "DONE"
