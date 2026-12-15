京东云鲁班（JDCloud Luban / RE-CP-02）定制固件，基于 Kwrt 25.12，ramips/mt7621。两个版本，刷哪个选哪个。

定制内容：
- 主题 Argon（默认）+ Maofan，去掉 Bootstrap
- 纯净版（pure）：不集成 HomeProxy，没有代理菜单
- 下载内核版（homeproxy）：HomeProxy 菜单内置；sing-box 内核不进闪存，仅在开启 HomeProxy 时自动下载到内存运行（Kwrt 官方源直连优先，GitHub 镜像加速源兜底），关闭不下载，重启后自动重新下载
- TF 卡自动扩容（两版都有）：插入空白 TF 卡自动分区格式化并把系统扩容到卡上（自动重启一次生效）；已扩容的卡插上直接用；卡里有数据的不会自动格式化，要先备份，再 SSH 执行 luban-tf-expand confirm-format 才会清空扩容
- 去掉 ZeroTier、nano、wget-ssl、nginx+uwsgi、wifihistory、advancedplus、syscontrol、ds-lite、swconfig、coremark、htop；保留 fan、ext4/mmc 驱动、filemanager、bash、mwan3、wizard，后台用 uhttpd
- 保留硬件流加速+fullcone、upnp、定时重启、dnsmasq-full、BBR、zram、WiFi
- 默认主机名 Luban-Kwrt，Argon 与 Maofan 左上角品牌字跟随主机名，改主机名刷新即变
- 默认 DNS 223.5.5.5 + 119.29.29.29；LAN 接上级路由当 AP 用时网关自动按网段填写，路由器自己也能上网下载；DHCP 默认开启，当主路由照常发地址
- 软件包管理器打开不自动更新软件源，手动点才更新；默认源已去掉不存在的死源，更新不再报错
- 下载内核版 HomeProxy 规则库更新加了直连兜底，GitHub 连不上也能更新
- 默认 root/root，Argon 主题，Asia/Shanghai；设备标识 jdcloud,luban，可从现有 Kwrt 直接 sysupgrade

使用方法：
- 新机：刷完 U-Boot 后在 Recovery 直接刷 sysupgrade 包，不用过渡包
- 已刷机：后台系统升级里直接 sysupgrade，首次建议不保留配置
- 登录：192.168.1.1，root/root；SSH 同样 root@192.168.1.1，密码 root，端口 22
- 纯净版就是普通路由器固件；下载内核版在服务菜单开启 HomeProxy 后自动下载内核到内存运行，关闭不下载，重启后自动重新下载，下载失败局域网保持直连
- TF 扩容：插空白卡等它自动重启，重启后后台空间就是卡的容量；有数据的卡先备份，SSH 执行 luban-tf-expand confirm-format 清空扩容；扩容后不要拔卡运行
- 文件区别：文件名带 pure 的是纯净版、带 homeproxy 的是下载内核版；squashfs-sysupgrade.bin 是正式刷机包，写进闪存；initramfs-kernel.bin 是临时内存系统，救砖用，平时不刷；sing-box ipk 是下载内核版的内核镜像附件，不用手动刷
