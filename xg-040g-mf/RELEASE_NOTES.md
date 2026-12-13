<!-- 定制固件 Release 简介（用户 2026-12-06 定：以后定制固件都如此）。
  工作流 .github/workflows/build-ponwrt.yml 在生成 Release 正文时把本文件原样放在最前面，
  正文只显示本文件 + 编译信息表，整个「固件文件校验」SHA256 段不显示。
  定制内容变了就改本文件（版本号 v2/v3 也随之改），不用改工作流。 -->
## v4 定制内容

### 新增
- 5 个主题：Argon（默认）+ Vantage 1.3.1 + Design 7.1.1 + Maofan 1.1.0 + Bootstrap
- Lucky 2.27.2 + 中文包
- kmod-dummy
- Nikki Concord 预装：首次启动自动安装 `/root/` 里的 apk（重试 3 次、双日志），装完自动删除；yq 已编进固件，自动装不用联网
- Zashboard 默认空密码，9090 直进（局域网内任何人能进仪表盘）
- 品牌字体 1.5rem、一行显示
- SSH 提示符固化为绿色 PS1
- Vantage light 模式配置
- 软件源修复：南大镜像，6 个源正常，无 video / pon_drivers / pon_userspace 死源
- 修复 files 嵌套复制 bug：定制文件这次真正落到 `/etc/` 下
- 首次启动清理旧主题：Aurora / FanchmWrt（保留设置刷机后 overlay 里残留的，构建里去掉还不够，首次启动自动删干净）

### 去掉
- Aurora、FanchmWrt 主题（v3 刷后主题下拉里的旧残留）
- Carbon 主题
- dae / honk / luci-app-daeuniverse（bare 变体，无代理）

### 用哪个文件
- 刷机：`ponwrt-airoha-an7583-nokia_xg-040g-mf-ubi-bare-squashfs-sysupgrade.itb`，LuCI 系统 → 备份/升级上传，只刷这一个
- 救砖：`ponwrt-airoha-an7583-nokia_xg-040g-mf-ubi-initramfs-recovery.itb`，仅恢复用
- `preloader.bin` + `bl31-uboot.fip` 是引导，首次刷机才用，已是 UBI 的设备不要刷
