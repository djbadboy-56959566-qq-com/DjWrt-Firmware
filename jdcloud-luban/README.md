# 京东云鲁班 JDCloud RE-CP-02

- 基础：Kwrt 25.12.5（ramips/mt7621，内核 6.12.94）原样复刻，设备标识 `jdcloud,luban`
- 主题：Argon + Maofan，去 Bootstrap
- 精简：砍 ZeroTier 及基本用不上的包
- 两个版本：pure 纯净版（不集成 HomeProxy）/ homeproxy 下载内核版
  （菜单编进固件；仅当开启 HomeProxy 时才下载 sing-box-tiny 内核到内存运行）
- TF 卡自动扩容（两版）：插空白卡自动扩 overlay 并重启生效；有数据卡
  不自动格式化，SSH 执行 `luban-tf-expand confirm-format` 确认后清空扩容
  - 下载顺序：Kwrt 官方源直连 → GitHub 镜像 + gh-proxy.com → gh.2i.gs → gh-proxy.org → ghfast.top
  - SHA256 校验通过才启动；下载失败局域网保持直连，退避重试

## 相对原 Kwrt 固件：加了什么、砍了什么

加了：
- 主题 Maofan（与 Argon 并存，Argon 默认）
- HomeProxy 菜单（服务菜单里）+ sing-box 占位包 + 小依赖模块
  （kmod-inet-diag、kmod-tun、kmod-nft-tproxy、kmod-nft-socket、kmod-dummy、ip-full）
- HomeProxy 内核下载脚本与开机钩子：仅开启 HomeProxy 时才按
  Kwrt 官方源直连 → GitHub 镜像加速源顺序下载 sing-box-tiny 内核到内存运行
- 本仓库全部构建源码（配置、diy、DTS/设备定义、脚本、测试、验包工具）

砍了：
- 主题 Bootstrap
- ZeroTier 全套、mwan3 全套
- bash、nano、wget-ssl
- nginx+uwsgi（网页服务换 uhttpd）
- filemanager、wizard、wifihistory、advancedplus、syscontrol、fan
- ext4/mmc 驱动、ds-lite、swconfig、coremark、htop

保留：硬件流加速+fullcone（turboacc 菜单包上游 feed 已无）、upnp、timedreboot、dnsmasq-full、curl、zram-swap、
BBR、MT7915 无线、硬件流加速、root/root、Asia/Shanghai。

## 使用方法

- 新机：刷完 U-Boot 后，在 Recovery 页面直接刷 sysupgrade 包，不用过渡包
- 已刷机机器：后台直接 sysupgrade 升级（首次建议不保留配置）
- HomeProxy：在服务菜单里开启后，才自动按 Kwrt 官方源直连 →
  gh-proxy.com → gh.2i.gs → gh-proxy.org → ghfast.top 顺序下载内核到内存运行；
  关闭状态不下载、不占内存。开启状态下重启/断电，开机自动重下再启动；
  关掉再开内核还在内存里，秒开。下载失败时局域网保持直连，不断网

## 源码布局（全部入库，可完整复现构建）

| 路径 | 内容 |
|---|---|
| `build.sh` | 构建入口：克隆 openwrt-25.12 + kiddin9/Kwrt 25.12，应用定制，编译，收集产物 |
| `config/jdcloud-luban.config` | 构建配置（diffconfig 风格，包清单见 PACKAGES.md） |
| `diy/apply-customizations.sh` | diy/补丁脚本：feed、Kwrt 补丁、设备定义、依赖修正、HomeProxy 钩子 |
| `dts/mt7621_jdcloud_luban.dts` | 设备树（上游 RE-CP-02 DTS，compatible 改 `jdcloud,luban`） |
| `device/jdcloud_luban.mk` | 设备定义（IMAGE_SIZE 16000k，SUPPORTED_DEVICES jdcloud,luban） |
| `package/sing-box-dummy/` | sing-box 占位包源码（满足 HomeProxy 依赖，真内核不进镜像） |
| `files/usr/sbin/homeproxy-core-fetch` | HomeProxy 内核下载脚本（仅开启时下载、源顺序、校验换源、退避重试） |
| `files/usr/sbin/luban-tf-expand` | TF 卡 overlay 自动扩容（空白卡自动、有数据卡确认后格式化） |
| `files/etc/init.d/luban-tf` + `files/etc/hotplug.d/block/99-luban-tf` | 开机/插卡触发 TF 扩容检查 |
| `tests/test-luban-tf-expand.sh` | TF 扩容决策 mock 测试 |
| `files/etc/init.d/homeproxy-core` | 开机钩子（HomeProxy 开启才触发下载，关闭不下载） |
| `files/etc/uci-defaults/99-zz-luban-settings` | 默认设置（Argon 默认、流加速、时区） |
| `tests/test-homeproxy-core-fetch.sh` | 下载脚本 mock 测试（源顺序/校验失败换源/enabled 判断） |
| `tools/verify-firmware.py` | 验包工具（体积、supported_devices、主题/菜单/脚本、无真内核） |
| `PACKAGES.md` / `RELEASE.md` | 包清单说明 / 发布说明模板 |

工作流 `.github/workflows/jdcloud-luban.yml` 只做环境准备并调用
`jdcloud-luban/build.sh`，关键逻辑都在本目录源码里。

## 本地复现

```sh
# 需要 OpenWrt 常规构建依赖（build-essential、git、python3 等）
VARIANT=homeproxy jdcloud-luban/build.sh ./build-work
VARIANT=pure jdcloud-luban/build.sh ./build-work
# 产物在 build-work/artifacts/<variant>/（sysupgrade + initramfs + 配置 + manifest）
python3 jdcloud-luban/tools/verify-firmware.py build-work/artifacts/homeproxy/*sysupgrade.bin homeproxy
python3 jdcloud-luban/tools/verify-firmware.py build-work/artifacts/pure/*sysupgrade.bin pure
sh jdcloud-luban/tests/test-homeproxy-core-fetch.sh
sh jdcloud-luban/tests/test-luban-tf-expand.sh
```

## HomeProxy 内核镜像

sing-box-tiny 1.13.21 ipk 镜像是鲁班固件 Release（tag
`jdcloud-luban-<日期>`）的附件，供加速前缀下载；一个型号一个发行版，
两版固件同在该发行版，文件名以 pure/homeproxy 区分。
