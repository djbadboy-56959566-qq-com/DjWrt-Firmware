京东云鲁班（JDCloud Luban / RE-CP-02）定制固件，基于 Kwrt 25.12，ramips/mt7621。

定制内容：
- 主题 Argon（默认）+ Maofan，去掉 Bootstrap
- HomeProxy 菜单内置；sing-box 内核不进闪存，仅在开启 HomeProxy 时自动下载到内存运行（Kwrt 官方源直连优先，GitHub 镜像加速源兜底），关闭不下载
- 去掉 ZeroTier、nano、wget-ssl、nginx+uwsgi、wifihistory、advancedplus、syscontrol、ds-lite、swconfig、coremark、htop；保留 fan、ext4/mmc 驱动、filemanager、bash、mwan3、wizard，后台用 uhttpd
- 保留硬件流加速+fullcone、upnp、timedreboot、dnsmasq-full、BBR、硬件流加速
- 默认 root/root，Argon 主题，Asia/Shanghai；设备标识 jdcloud,luban，可从现有 Kwrt 直接 sysupgrade

使用方法：
- 新机：刷完 U-Boot 后在 Recovery 直接刷 sysupgrade 包，不用过渡包
- 已刷机：后台系统升级里直接 sysupgrade，首次建议不保留配置
- 登录：192.168.1.1，root/root
- HomeProxy：在服务菜单开启后自动下载内核到内存运行；关闭不下载；重启后自动重新下载；下载失败局域网保持直连
- 文件区别：squashfs-sysupgrade.bin 是正式刷机包，写进闪存；initramfs-kernel.bin 是临时内存系统，救砖用，平时不刷
