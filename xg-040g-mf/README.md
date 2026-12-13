# Nokia XG-040G-MF（Airoha AN758x PON）

2026-12-13 从旧仓库 [Actions-OpenWrt-AN758X](https://github.com/djbadboy-56959566-qq-com/Actions-OpenWrt-AN758X)（master `0c4d732`）全量迁入，34 个文件无一遗漏；两个工作流按单仓多机型规则改名放到仓库根 `.github/workflows/`：

- `xg-040g-mf-build-ponwrt.yml`（原 `build-ponwrt.yml`）：内部路径已改到 `xg-040g-mf/` 子目录；工具链缓存 Release tag 改为 `xg-040g-mf-toolchain-cache`；旧 Release 清理已限定只动 `ponwrt-*`，不会删其它机型的 Release；原「Delete workflow runs」步骤已移除（单仓多机型下会误删其它机型记录）。
- `xg-040g-mf-cache-keepalive.yml`（原 `cache-keepalive.yml`）：每 5 天 touch 工具链/dl 缓存防回收。

其余文件（`configs/` 各机型配置、`diy-part1/2/3.sh`、`files/` overlay、`scripts/`、`RELEASE_NOTES.md`、`docs/`）原样在 `xg-040g-mf/` 下。

## 构建方法

Actions 页手动运行 **XG-040G-MF Build PonWrt**，选源码/分支/SoC/profile（默认 `nokia_xg-040g-mf-ubi`）/代理变体。固件发到固定 tag 的 Release（同机型+分支+变体覆盖更新），或关 `upload_release` 只取 Artifact。

## 历史 Release（留在原仓库，未迁移资产）

- [ponwrt-an7583-nokia_xg-040g-mf-ubi-master-bare](https://github.com/djbadboy-56959566-qq-com/Actions-OpenWrt-AN758X/releases/tag/ponwrt-an7583-nokia_xg-040g-mf-ubi-master-bare)（6 个资产）
- [toolchain-cache](https://github.com/djbadboy-56959566-qq-com/Actions-OpenWrt-AN758X/releases/tag/toolchain-cache)（1 个资产；新仓库首次构建会在本仓库重建 `xg-040g-mf-toolchain-cache`）

原仓库保留未删，待确认迁移无误后再处理。

## 原 README 说明（迁入时保留）

基于 P3TERX `Actions-OpenWrt` 模板重构，源码指向 ponwrt。支持机型：AN7581（`fiberhome_hg5382a`、`fiberhome_hg5585f-ct/cu`、`gemtek_xg2010g`、`nokia_xg-040g-md-ubi`、`nokia_xg-040g-tf-ubi`、`unionman_ung00a`、`znxt_zn504xg-d`、`znxt_zn515xg-d`）、AN7583（`nokia_xg-040g-mf`、`nokia_xg-040g-mf-ubi`）。

个性化说明：默认 LAN2 口作 IPTV 口，不要接上网设备；honk 不支持 xhttp 等协议，可自行替换 `/usr/bin/honk-core`；不再编译 openclash 变体，需要时 `apk add`；默认允许安装未签名 apk，不放心可删 `/etc/apk/config`。AN7583 带硬解 AES，AN7581 软解。赞赏码见 `docs/donate.png`（原作者 ztb）。
