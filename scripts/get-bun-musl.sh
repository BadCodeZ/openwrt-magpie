#!/bin/sh
# 为 magpie 下载 musl 版 Bun（OpenWrt 用 musl，magpie 自动下的是 glibc 版，跑不起来）
# 用法: get-bun-musl.sh [版本] [目标目录]
#   默认: 1.4.2  /mnt/mu300-disk/magpie/bun

VER="${1:-1.4.2}"
DEST="${2:-/mnt/mu300-disk/magpie/bun}"

case "$(uname -m)" in
	aarch64|arm64) ARCH=aarch64 ;;
	x86_64|amd64)  ARCH=x64 ;;
	*) echo "不支持的架构: $(uname -m)"; exit 1 ;;
esac

NAME="bun-linux-${ARCH}-musl"
ZIP="/tmp/${NAME}.zip"
mkdir -p "$DEST"

echo "下载 Bun ${VER} (${ARCH}, musl) ..."
if ! curl -fsSL --connect-timeout 15 --max-time 600 -o "$ZIP" \
	"https://github.com/oven-sh/bun/releases/download/bun-v${VER}/${NAME}.zip"; then
	echo "直连失败，改走镜像 ..."
	curl -fsSL --connect-timeout 15 --max-time 600 -o "$ZIP" \
		"https://gh-proxy.com/https://github.com/oven-sh/bun/releases/download/bun-v${VER}/${NAME}.zip" \
		|| { echo "下载失败"; rm -f "$ZIP"; exit 1; }
fi

python3 - "$ZIP" "$DEST" "$NAME" <<'PY'
import sys, zipfile, os, shutil
zpath, dest, name = sys.argv[1], sys.argv[2], sys.argv[3]
out = os.path.join(dest, 'magpie-bun')
with zipfile.ZipFile(zpath) as z:
    with z.open(name + '/bun') as src, open(out, 'wb') as dst:
        shutil.copyfileobj(src, dst)
os.chmod(out, 0o755)
print('已写入 %s (%d 字节)' % (out, os.path.getsize(out)))
PY

rm -f "$ZIP"

if "$DEST/magpie-bun" --version >/dev/null 2>&1; then
	echo "Bun 可用: $("$DEST/magpie-bun" --version)"
	echo "重启 magpie 生效: /etc/init.d/magpie restart"
else
	echo "Bun 无法运行，检查架构或 libc"
	exit 1
fi
