#!/bin/bash
# ============================================================
# 修复 FanchmWrt 的 rust host 编译失败（仅 FanchmWrt 需要）
#
# 现象：feeds/packages/lang/rust 的 host-compile 报
#   ERROR: failed to download llvm from ci
#   curl: (22) The requested URL returned error: 404
#   下载 ci-artifacts.rust-lang.org/.../rust-dev-1.96.0-...tar.xz 失败
#
# 根因：immortalwrt/packages 旧版 rust Makefile 的 x.py 调用缺少
#   --set=llvm.download-ci-llvm=false，默认去拉官方 CI 预编译 LLVM，
#   而该产物已被 Rust 官方清理。新版（1.96.1）已加此参数。
#
# 修复：给旧版 Makefile 的 x.py 调用补上该参数，改为从源码编译 LLVM。
# 幂等：若已含该参数则跳过。执行时机：feeds install 之后、编译之前。
# ============================================================
set -euo pipefail

ROOT="${1:-$PWD}"
RUST_MK="$ROOT/feeds/packages/lang/rust/Makefile"

if [ ! -f "$RUST_MK" ]; then
  echo "::warning::rust Makefile not found: $RUST_MK (skip)"
  exit 0
fi

python3 - "$RUST_MK" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()

if 'llvm.download-ci-llvm=false' in s:
    print('==> rust Makefile already has download-ci-llvm=false, no change')
    sys.exit(0)

lines = s.split('\n')
out = []
done = False
for line in lines:
    out.append(line)
    # 找到 x.py 调用那一行（以反斜杠续行），紧跟其后插入参数
    if not done and 'x.py' in line and line.rstrip().endswith('\\'):
        out.append('\t\t--set=llvm.download-ci-llvm=false \\')
        done = True

if not done:
    print('::error::could not locate x.py invocation in %s' % p, file=sys.stderr)
    sys.exit(1)

open(p, 'w', encoding='utf-8').write('\n'.join(out))
print('==> patched rust Makefile: added --set=llvm.download-ci-llvm=false')
PY

grep -n 'download-ci-llvm' "$RUST_MK"
