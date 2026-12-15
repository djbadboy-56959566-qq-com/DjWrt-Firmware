# JDCloud Luban 包清单说明

基础：Kwrt 25.12（openwrt-25.12 + kiddin9/op-packages feed），
ramips/mt7621，设备 `jdcloud_luban`（compatible `jdcloud,luban`，
与现有 Kwrt 固件一致，可直接 sysupgrade），IMAGE_SIZE 16000k。
原固件为 Kwrt 25.12.5 / 内核 6.12.94 / 264 包，本构建按下面清单复刻并精简。

## 保留

- LuCI：base、mod-admin-full、proto-ipv6/ppp、app-firewall、
  app-package-manager、中文语言包；网页服务用 uhttpd
- 主题：**Argon（默认）+ Maofan**，去掉 Bootstrap
- 应用：**HomeProxy**（仅 homeproxy 版：菜单进固件，内核内存下载，见
  README；pure 纯净版无 HomeProxy 菜单/占位/下载脚本）、
  硬件流加速+fullcone（turboacc 菜单包上游 feed 已无）、upnp、timedreboot
- 系统：dnsmasq-full、curl、ca-bundle、zram-swap、kmod-tcp-bbr、
  kmod-mt7915e + mt7915 固件、wpad-mini、block-mount、resolveip、dropbear
- TF 卡自动扩容（两版）：e2fsprogs（mkfs.ext4）、fdisk、block-mount、
  kmod-fs-ext4/mmc；脚本 `files/usr/sbin/luban-tf-expand`，空白卡自动
  格式化扩容，有数据卡须 SSH `luban-tf-expand confirm-format` 确认
- HomeProxy 小依赖：kmod-inet-diag、kmod-tun、kmod-nft-tproxy、
  kmod-nft-socket、kmod-dummy、ip-full
- sing-box 占位包（`package/sing-box-dummy/`，版本 99.1.13.21）：
  只满足依赖，真内核不进镜像
- my-default-settings（Kwrt 默认：root/root、Asia/Shanghai 等），
  本仓库 uci-defaults 再把 Argon 设默认、流加速打开

## 砍掉（基本用不上，用户 2026-12-13 确认）

ZeroTier 全套、nano、wget-ssl、nginx+uwsgi（换 uhttpd）、
wifihistory、advancedplus、syscontrol、ds-lite、swconfig、coremark、htop。
（bash、mwan3、filemanager、wizard、fan、ext4/mmc 按用户 2026-12-13
最终清单保留。）

依赖修正（在 `diy/apply-customizations.sh` 里做）：
Argon 去掉 wget-ssl 依赖（脚本自动回落 uclient-fetch）；
timedreboot 去掉 bash 依赖（dorboot 改 /bin/sh）；
lua 兼容层保留，因为 timedreboot 是 lua 控制器。

## HomeProxy 内核

sing-box-tiny 1.13.21，ipk 10,885,024 字节，
SHA256 `896789c69654e62a70216242de1a0faee84a0bee4a10a2e83de2c322c01f0825`。
仅当 HomeProxy 开启时下载到内存 `/tmp/sing-box/` 并链接
`/usr/bin/sing-box`；源顺序：Kwrt 官方源直连 → 本仓库 Release 镜像
经 gh-proxy.com → gh.2i.gs → gh-proxy.org → ghfast.top 加速前缀。
脚本源码：`files/usr/sbin/homeproxy-core-fetch`，
开机钩子：`files/etc/init.d/homeproxy-core`。
