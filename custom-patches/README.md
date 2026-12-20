# FanchmWrt G100P-17N3 定制固件补丁包

基于 `destan19/zwrt-g100s-fcm`（ZWRT + FanchmWrt patch，分支 `zwrt-fcm-25.12`，ImmortalWrt v25.12 + Linux 7.3）的定制补丁，生成你自己的刷机包。

- **目标机型**：`zte_g100s-17n3`（兼容 ZTE ZXEN G100P-17N3 / G100S-17N3，512M，RTL8221B 2.5G 口经 ZX279201 桥接）
- **本次新增需求**：**2.5G 口改为 WAN**（原为 lan1，其余 4×1G 保持 LAN）
- **软件**：与前面 FerroOS 库一致的 14 个包，DNS 三个"装而不跑"

## 包清单（14 个）

| 类别 | 包 | 来源 | 处理 |
|---|---|---|---|
| 组网/VPN（需内核模块，源码内编译） | passwall | fxfall/luci 界面 + passwall_core 核心库 | 编译 |
| | VNT 1.2.16 | 新增源 lmq8267/luci-app-vnt;1.2.16 | 编译 |
| | EasyTier | 新增源 EasyTier/luci-app-easytier | 编译 |
| | wireguard | 注入脚本拉 openwrt/openwrt + openwrt/luci | 编译 |
| | tailscale | immortalwrt/packages 已有 | 编译 |
| | ZeroTier | immortalwrt/packages 已有 | 编译 |
| DNS（装而不跑） | AdGuard Home | immortalwrt/packages 已有 | 禁用改写脚本 + 不自启 |
| | smartdns | immortalwrt/packages 已有 | 同上 |
| | mosdns | 新增源 sbwml/luci-app-mosdns;v5 | 同上 |
| 工具 | lucky | 新增源 sirpdboy/luci-app-lucky | 编译 |
| | VirtualHere | 新增源 altman08/luci-app-virtualhere | 仅界面，二进制自部署 |
| | p910nd | immortalwrt/packages 已有 | 编译 |
| | 终端 ttyd | fxfall/luci 已有 | 编译 |
| 主题 | vantage | 新增源 anothaDev/luci-theme-vantage | 编译 |

已按前次决定移除：OFA 行为管理、eMMC 健康监测（G100P 是 NAND，无 eMMC 设备）。

## 与 FerroOS 基线的主要差异

1. **标准 OpenWrt 树**：没有 `configs/*.defconfig`，CI gate 明确禁止；用标准 3 行 `.config` + `make defconfig`。
2. **软件源更全**：immortalwrt/packages + fxfall/luci 已含 smartdns/mosdns 内核/adguardhome/tailscale/zerotier/p910nd/sing-box/xray-core/passwall 界面，无需像 FerroOS 那样加一堆源。
3. **无签名门禁**：FanchmWrt 不强制官方 APK 签名指纹，编译流程大幅简化，产物可直接用。
4. **2.5G 改 WAN 已实现**：DTS `&nppt` 的 label 由 lan1 改为 wan，`02_network` 为 label 驱动，自动把 2.5G 设为 WAN。

## 关键约束

1. **kmod-tun 循环依赖**：FanchmWrt 与 FerroOS 一样用 `npu-tun` 的 `PROVIDES:=kmod-tun` 虚拟顶替，25.12 Kconfig 下会与 78 个 `+kmod-tun` 依赖形成循环依赖（recursive dependency detected），`make defconfig` 失败。`05-fix-kmod-tun.sh` 已修复：把标准 tun 放开为真实包并挂 `+kmod-zte-npu`，删除 npu-tun 虚拟包，`.config` 中 `CONFIG_PACKAGE_kmod-tun=y`。实际加载仍是同一 tun.ko + NPU 驱动，加速路径不变。
2. **2.5G 口 label**：`06-2g5-to-wan.sh` 幂等修改 DTS，只改 `&nppt` 节点（RTL8221B）与其 LED，不动 4 个千兆口。
3. **DNS 装而不跑**：构建期中和一个 DNS 包改写 dnsmasq 的 uci-defaults；运行期 `dns-guard` 强制 dnsmasq 独占 53，三个服务保持 disable。将来要用时手动 enable 并配转发链。
4. **Go 版本**：mosdns v5 需要 Go 1.25+，v2ray-plugin v5.57.0 要求 Go >= 1.26.11；feed 默认 1.26 补丁版不足且 `GOTOOLCHAIN=local`。CI 用 `07-use-go-127.sh` 切到 1.27.1。
5. **VirtualHere**：`luci-app-virtualhere` 只是管理界面，二进制需自行部署（官方闭源）。

## 目录结构

```
FanchmWrt-patches/
├── README.md
├── 01-feeds/
│   └── feeds.conf.default.append      # 追加软件源
├── 02-config/
│   └── custom-packages.config         # 14 包 .config 勾选片段
├── 03-scripts/
│   ├── 01-apply-patches.sh             # 主套用脚本
│   ├── 02-inject-wireguard.sh          # wireguard 注入
│   ├── 03-deploy-dns-guard.sh          # DNS guard 部署（FanchmWrt 适配）
│   ├── 05-fix-kmod-tun.sh              # kmod-tun 循环依赖修复
│   ├── 06-2g5-to-wan.sh                # 2.5G 口改 WAN
│   └── 07-use-go-127.sh                # 目标 Go 工具链切到 1.27
├── 04-dns-guard/
│   ├── Makefile
│   └── 99-dns-guard
└── 05-github/
    ├── build-custom.yml                # 编译 workflow
    └── sync-upstream.sh                # 同步上游并触发重编
```

## 套用步骤（本地手动，CI 会自动做）

```bash
# 在定制库源码根目录
bash /path/to/FanchmWrt-patches/03-scripts/01-apply-patches.sh /path/to/FanchmWrt-patches
./scripts/feeds update -a && ./scripts/feeds install -a
bash custom-patches/03-scripts/03-deploy-dns-guard.sh "$PWD" "$PWD/custom-patches"
cat > .config <<EOF
CONFIG_TARGET_zte=y
CONFIG_TARGET_zte_zx279133=y
CONFIG_TARGET_zte_zx279133_DEVICE_zte_g100s-17n3=y
EOF
cat custom-patches/02-config/custom-packages.config >> .config
make defconfig && make -j4
```

## GitHub 自动编译与跟随上游

workflow `build-custom.yml` 放到 `.github/workflows/`，push main 或手动触发即出包：
- checkout → 装依赖 → Go 1.27.1 → 应用补丁（含 2.5G 改 WAN）→ feeds → 切 Go 1.27 → 3 行 config + 定制包 → make defconfig → 编译 → 上传 artifact（sysupgrade.bin + initramfs.itb + SHA256SUMS）

跟随上游：`05-github/sync-upstream.sh`（fetch upstream/zwrt-fcm-25.12 → merge → push → 自动重编）。核心原则：补丁改动永不 commit 进源码树的受跟踪文件，CI 每次全新 checkout 后临时注入，只把 `custom-patches/` 和 workflow 作为新增文件提交，合并上游零冲突。

## 合规提示

passwall 等代理工具请仅在合规场景下使用。遵守各开源组件许可证（GPL-2.0 等），保留 FanchmWrt 版权信息。
