#!/bin/sh
# 在 OpenWrt 设备上把已安装的 magpie 重新打成 apk 包
# 依赖：/mnt/mu300-disk/tools/apk.static（apk-tools 3.x，含 mkpkg；Alpine static 版）
# 用法：magpie-build-apk.sh [输出目录]
#   默认输出到 /mnt/mu300-disk/magpie/apk

set -e

OUT="${1:-/mnt/mu300-disk/magpie/apk}"
STATIC=/mnt/mu300-disk/tools/apk.static

[ -x "$STATIC" ] || { echo "缺少 $STATIC（apk-tools 3.x static，含 mkpkg）"; exit 1; }
[ -x /usr/bin/magpie ] || { echo "未安装 magpie"; exit 1; }

ARCH=$(cat /etc/apk/arch 2>/dev/null || echo aarch64_generic)
VER=$(/usr/bin/magpie --version 2>/dev/null | awk '{print $2}')
[ -n "$VER" ] || { echo "无法读取 magpie 版本"; exit 1; }

OUT="$OUT/magpie-${VER}"
echo "架构=$ARCH  版本=$VER  输出=$OUT"
mkdir -p "$OUT"

# ---------- 核心包 ----------
rm -rf /tmp/mkpkg-core
mkdir -p /tmp/mkpkg-core/usr/bin /tmp/mkpkg-core/etc/init.d /tmp/mkpkg-core/etc/config

cp /usr/bin/magpie            /tmp/mkpkg-core/usr/bin/magpie
cp /etc/init.d/magpie         /tmp/mkpkg-core/etc/init.d/magpie
[ -f /usr/bin/get-bun-musl.sh ] && cp /usr/bin/get-bun-musl.sh /tmp/mkpkg-core/usr/bin/get-bun-musl.sh
chmod 755 /tmp/mkpkg-core/usr/bin/magpie /tmp/mkpkg-core/etc/init.d/magpie
[ -f /tmp/mkpkg-core/usr/bin/get-bun-musl.sh ] && chmod 755 /tmp/mkpkg-core/usr/bin/get-bun-musl.sh

# 配置模板：清空本机密钥，避免把访问密钥打进包
if [ -f /etc/config/magpie ]; then
	sed "s/^\\([[:space:]]*option web_key\\).*/\\1 ''/" /etc/config/magpie > /tmp/mkpkg-core/etc/config/magpie
	chmod 644 /tmp/mkpkg-core/etc/config/magpie
fi

"$STATIC" mkpkg \
	-I name:magpie \
	-I version:"${VER}-r0" \
	-I arch:"$ARCH" \
	-I description:"Magpie AI gateway: local OpenAI-compatible gateway plus web console (CLI build)" \
	-I url:https://github.com/yetone/magpie \
	-I license:MIT \
	-I origin:magpie \
	-I maintainer:"local build" \
	-F /tmp/mkpkg-core \
	-o "$OUT/magpie-${VER}-r0.apk"

# ---------- LuCI 包 ----------
rm -rf /tmp/mkpkg-luci
mkdir -p /tmp/mkpkg-luci/usr/lib/lua/luci/controller /tmp/mkpkg-luci/usr/lib/lua/luci/view/magpie
[ -f /usr/lib/lua/luci/controller/magpie.lua ] && \
	cp /usr/lib/lua/luci/controller/magpie.lua /tmp/mkpkg-luci/usr/lib/lua/luci/controller/magpie.lua
[ -f /usr/lib/lua/luci/view/magpie/overview.htm ] && \
	cp /usr/lib/lua/luci/view/magpie/overview.htm /tmp/mkpkg-luci/usr/lib/lua/luci/view/magpie/overview.htm
chmod 644 /tmp/mkpkg-luci/usr/lib/lua/luci/controller/magpie.lua \
	/tmp/mkpkg-luci/usr/lib/lua/luci/view/magpie/overview.htm 2>/dev/null

"$STATIC" mkpkg \
	-I name:luci-app-magpie \
	-I version:"${VER}-r0" \
	-I arch:"$ARCH" \
	-I description:"LuCI interface for Magpie AI gateway (status, key, port, start/stop)" \
	-I url:https://github.com/yetone/magpie \
	-I license:MIT \
	-I origin:magpie \
	-I depends:"magpie luci-base" \
	-F /tmp/mkpkg-luci \
	-o "$OUT/luci-app-magpie-${VER}-r0.apk"

rm -rf /tmp/mkpkg-core /tmp/mkpkg-luci

echo
echo "完成："
ls -lh "$OUT" | awk 'NR>1 {print "  " $5 "\t" $9}'
echo
echo "安装（同一台或另一台 aarch64_generic 设备）："
echo "  apk add --allow-untrusted --force-non-repository $OUT/magpie-${VER}-r0.apk $OUT/luci-app-magpie-${VER}-r0.apk"
echo "  /etc/init.d/magpie enable && /etc/init.d/magpie start"
