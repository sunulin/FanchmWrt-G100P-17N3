#!/usr/bin/env bash
# ============================================================
# FanchmWrt G100P-17N3 定制补丁 - 主套用脚本
# 在源码树根目录执行（Linux / WSL / Ubuntu 24.04）
# 作用：注入 feeds、注入 wireguard、修 kmod-tun、2.5G 改 WAN、部署 DNS guard
# 注意：FanchmWrt 是标准 OpenWrt 树，不用 defconfig；.config 在 workflow 里生成
# ============================================================
set -euo pipefail

PATCH_DIR="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
ROOT="$(pwd)"

echo "==> 补丁目录: $PATCH_DIR"
echo "==> 源码根目录: $ROOT"

# 前置检查
[ -f "$ROOT/feeds.conf.default" ] || { echo "ERROR: 不是 FanchmWrt 源码树（缺 feeds.conf.default）" >&2; exit 1; }
DTS="$ROOT/target/linux/zte/files/arch/arm64/boot/dts/zte/zx279133-zte-g100s-17n3.dts"
[ -f "$DTS" ] || { echo "ERROR: 缺 G100S-17N3 DTS" >&2; exit 1; }

# ---------- 1. 备份 feeds ----------
echo "==> [1/6] 备份 feeds.conf.default"
cp -n "$ROOT/feeds.conf.default" "$ROOT/feeds.conf.default.orig"

# ---------- 2. 追加 feeds ----------
echo "==> [2/6] 追加软件源"
if grep -q 'passwall_core' "$ROOT/feeds.conf.default"; then
  echo "    feeds 已包含定制源，跳过"
else
  cat "$PATCH_DIR/01-feeds/feeds.conf.default.append" >> "$ROOT/feeds.conf.default"
fi

# ---------- 3. 注入 wireguard ----------
echo "==> [3/6] 注入 wireguard-tools / luci-proto-wireguard"
bash "$PATCH_DIR/03-scripts/02-inject-wireguard.sh" "$ROOT"

# ---------- 4. 修复 kmod-tun 循环依赖 ----------
echo "==> [4/6] 修 kmod-tun Kconfig 循环依赖"
bash "$PATCH_DIR/03-scripts/05-fix-kmod-tun.sh" "$ROOT"

# ---------- 5. 2.5G 改 WAN ----------
echo "==> [5/6] 2.5G 口改 WAN"
bash "$PATCH_DIR/03-scripts/06-2g5-to-wan.sh" "$ROOT"

# ---------- 6. 部署 DNS guard ----------
echo "==> [6/6] 部署 DNS uci-defaults 保护"
# 注意：DNS guard 的 [A] 部分需在 feeds install 之后跑（workflow 里会再调一次）
bash "$PATCH_DIR/03-scripts/03-deploy-dns-guard.sh" "$ROOT" "$PATCH_DIR"

echo ""
echo "==> 补丁套用完成。下一步（workflow 会自动做）："
echo "    1) ./scripts/feeds update -a && ./scripts/feeds install -a"
echo "    2) 重新跑 03-deploy-dns-guard.sh（feeds install 后中和 uci-defaults）"
echo "    3) 生成 3 行 .config + 追加 custom-packages.config + make defconfig"
echo "    4) make -j4"
echo "    详见 README.md"
