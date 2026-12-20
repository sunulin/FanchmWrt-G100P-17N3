#!/usr/bin/env bash
# ============================================================
# 部署 DNS "装而不跑" 保护（FanchmWrt 适配版）
#  A. 构建期：中和 smartdns / mosdns / adguardhome feed 包中
#     会改写 dnsmasq 的 uci-defaults（改名 .disabled）。
#  B. 运行期：注入 uci-defaults，强制 dnsmasq 独占 53，三个 DNS 服务不自启。
# ============================================================
set -euo pipefail

ROOT="${1:-$(pwd)}"
PATCH_DIR="${2:-$(cd "$(dirname "$0")/.." && pwd)}"

echo "==> [A] 中和 feed 中改写 dnsmasq 的 uci-defaults"

neutralize_defaults() {
  local base="$1"
  [ -d "$base" ] || return 0
  find "$base" -type d -name 'uci-defaults' -print0 2>/dev/null | while IFS= read -r -d '' dir; do
    case "$dir" in
      *smartdns*|*mosdns*|*adguard*) ;;
      *) continue ;;
    esac
    for f in "$dir"/*; do
      [ -f "$f" ] || continue
      case "$(basename "$f")" in *.disabled) continue ;; esac
      if grep -qE 'dnsmasq|dns_redirect|listen_port|port.*53|server=' "$f"; then
        echo "    禁用: $f"
        mv "$f" "$f.disabled"
      fi
    done
  done
}

# FanchmWrt 的 feed 目录名（feeds install -a 之后才生成软链）
for feed in packages luci mosdns_luci passwall_core; do
  neutralize_defaults "$ROOT/feeds/$feed"
done

echo "==> [B] 部署运行期保护脚本"
GUARD_DIR="$ROOT/package/diy/dns-guard/files/etc/uci-defaults"
mkdir -p "$GUARD_DIR"
cp "$PATCH_DIR/04-dns-guard/99-dns-guard" "$GUARD_DIR/99-dns-guard"
chmod 0755 "$GUARD_DIR/99-dns-guard"
mkdir -p "$ROOT/package/diy/dns-guard"
cp "$PATCH_DIR/04-dns-guard/Makefile" "$ROOT/package/diy/dns-guard/Makefile"

echo "==> DNS guard 部署完成"
echo "    注意：[A] 必须在 './scripts/feeds install -a' 之后执行才生效"
