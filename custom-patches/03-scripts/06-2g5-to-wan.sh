#!/usr/bin/env bash
# ============================================================
# 把 G100P-17N3 的 2.5G 网口改成 WAN 口
#
# 原理：
#   G100P-17N3 的 2.5G 口是 RTL8221B PHY，经板载 ZX279201 桥接，
#   在 DTS 里由 &nppt 节点表示，当前 label = "lan1"。
#   上游 board.d/02_network 是「拓扑 + DTS label 驱动」的：
#     nppt 的 label 若为 wan -> 自动设为 WAN；
#     若为 lan1 -> 并入 LAN 桥。
#   因此只需把 &nppt 的 label 由 "lan1" 改为 "wan"，
#   02_network 无需改动即会把 2.5G 口设为 WAN，
#   其余 4 个千兆口(lan2/lan3/lan4/lan5)保持 LAN。
#
# 同时把对应 LED 从 green:lan1 改为 green:wan，保持指示语义一致。
#
# 顺带更新 DTS 注释里的 lan1 提法（仅文字，不影响功能）。
# ============================================================
set -euo pipefail

ROOT="${1:-$(pwd)}"
DTS="$ROOT/target/linux/zte/files/arch/arm64/boot/dts/zte/zx279133-zte-g100s-17n3.dts"

[ -f "$DTS" ] || { echo "ERROR: 找不到 DTS: $DTS"; exit 1; }

echo "==> 2.5G 口改 WAN（G100P-17N3 / zte_g100s-17n3）"

# 幂等：已经改过则跳过
if grep -A2 '^&nppt {' "$DTS" | grep -q 'label = "wan"'; then
  echo "    已是 WAN，跳过"
  exit 0
fi

python3 - "$DTS" <<'PY'
import sys, pathlib, re
p = pathlib.Path(sys.argv[1])
s = p.read_text(encoding="utf-8")
orig = s

# 1) &nppt 节点内的 label = "lan1" -> "wan"（只改该节点，不动其它 lan1）
m = re.search(r"(&nppt \{)(.*?)(\n\};)", s, flags=re.S)
if not m:
    sys.exit("ERROR: 未找到 &nppt 节点")
block = m.group(2)
if 'label = "lan1"' not in block:
    print("    WARN: &nppt 内没有 lan1 label，检查 DTS 是否已变")
else:
    block2 = block.replace('label = "lan1"', 'label = "wan"', 1)
    s = s[:m.start(2)] + block2 + s[m.end(2):]
    print("    &nppt label: lan1 -> wan（2.5G 口设为 WAN）")

# 2) 对应 LED: green:lan1 -> green:wan（led_lan1 节点）
m2 = re.search(r"(led_lan1: led-lan1 \{)(.*?)(\n\t\t\};)", s, flags=re.S)
if m2:
    b2 = m2.group(2).replace('label = "green:lan1"', 'label = "green:wan"', 1)
    s = s[:m2.start(2)] + b2 + s[m2.end(2):]
    print("    LED: green:lan1 -> green:wan")

if s != orig:
    p.write_text(s, encoding="utf-8")
PY

# 校验
grep -A2 '^&nppt {' "$DTS" | grep -q 'label = "wan"' || { echo "ERROR: &nppt 未改为 wan"; exit 1; }
echo "==> 完成：2.5G 口(RTL8221B/ZX279201) = WAN，4×1G = LAN"
echo "    board.d/02_network 为 label 驱动，无需改动；首次启动自动生成 WAN/LAN 配置"
