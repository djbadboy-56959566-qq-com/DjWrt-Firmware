# Ruijie SG350H（ZTE ZX279133 / ZWRT）

2026-12-13 从旧仓库 [ZWRT-SG350H](https://github.com/djbadboy-56959566-qq-com/ZWRT-SG350H)（master `761d65a`）迁入**定制层**。

旧仓库是整棵 ZWRT/OpenWrt 源码树（11161 个文件、415MB），与上游 [xiaoxiaozhou-zcx/ZWRT](https://github.com/xiaoxiaozhou-zcx/ZWRT) 的共同基准为 `d44c7b2`，定制差异只有 2 个文件，所以不迁上游源码，只迁：

- `sg350h-dualwan.config`：双 WAN + Lucky + Tailscale + ZTE IPTV + Nikki 依赖模块/主题的编译种子配置（原样迁入）。
- 工作流 `.github/workflows/sg350h-build-zwrt.yml`（原 `build-zwrt.yml`）：改为构建时克隆上游 `fxfall/ZWRT` master 到 `/mnt/zwrt`，再套 `sg350h/sg350h-dualwan.config`，其余步骤（Vantage/Maofan/Lucky feed、Tailscale 1.104.7、Nikki Concord 预装与首启自动装、Argon 默认）与原工作流一致；每周滚动预发布 tag 改为 `sg350h-weekly`。

未迁：上游源码树、旧仓库的 issue 模板/CI gate/发布工作流等与本机型构建无关的文件。

## 构建方法

Actions 页手动运行 **SG350H Build ZWRT dual-WAN**（产物 Artifact `zwrt-sg350h-dualwan`，保留 30 天）；或等每周五 22:00 UTC 自动构建，成功后发布滚动预发布 `sg350h-weekly`。刷机用 `*-squashfs-sysupgrade.bin`（保留配置），`*-initramfs.itb` 是救砖/首刷用。

## 历史 Release（留在原仓库，未迁移资产）

- [sg350h-20261206-v3](https://github.com/djbadboy-56959566-qq-com/ZWRT-SG350H/releases/tag/sg350h-20261206-v3)
- [sg350h-20261206](https://github.com/djbadboy-56959566-qq-com/ZWRT-SG350H/releases/tag/sg350h-20261206)
- [weekly](https://github.com/djbadboy-56959566-qq-com/ZWRT-SG350H/releases/tag/weekly)

原仓库保留未删，待确认迁移无误后再处理。

## 全量源码已迁入（2026-12-13）
ZWRT-SG350H 整棵源码已全量迁入本目录，构建工作流改用仓库内 sg350h/ 源码，不再克隆上游。历史 Release 已在 DjWrt-Firmware 重建。旧仓库删除等用户确认。
