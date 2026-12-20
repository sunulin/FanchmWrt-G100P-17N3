#!/usr/bin/env bash
# ============================================================
# 同步上游 FanchmWrt(FCM) 更新到你的定制库
# 在本地 clone 的定制库根目录执行。同步后 push 触发定制 workflow 重新出包。
# ============================================================
set -euo pipefail

UPSTREAM="https://github.com/destan19/zwrt-g100s-fcm.git"
UPSTREAM_BRANCH="zwrt-fcm-25.12"
BRANCH="main"

echo "==> 检查工作区是否干净（补丁改动由 CI 全新 checkout 时注入，不 commit）"
if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: 工作区有未提交改动，请先处理" >&2
  git status --short >&2
  exit 1
fi

if git remote get-url upstream >/dev/null 2>&1; then
  echo "==> upstream remote 已存在"
else
  echo "==> 添加 upstream remote"
  git remote add upstream "$UPSTREAM"
fi

echo "==> 抓取上游更新"
git fetch upstream

echo "==> 合并上游 $UPSTREAM_BRANCH 到 $BRANCH"
git checkout "$BRANCH"
git merge "upstream/$UPSTREAM_BRANCH" --no-edit

echo "==> 推送（触发 build-custom.yml 自动编译）"
git push origin "$BRANCH"

echo ""
echo "同步完成。接下来："
echo "  1) 到 GitHub Actions 页面确认 build-custom 已触发"
echo "  2) 编译完成后下载 artifact（sysupgrade.bin + initramfs.itb）"
echo "  3) 若上游改了 feeds/DTS 结构导致补丁冲突，需比对并更新 custom-patches"
