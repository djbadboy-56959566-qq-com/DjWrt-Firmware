京东云鲁班（JDCloud Luban / RE-CP-02）定制固件，基于 Kwrt 25.12，ramips/mt7621。

定制内容：
- 主题 Argon（默认）+ Maofan，去掉 Bootstrap
- HomeProxy 菜单内置；sing-box 内核不进闪存，仅在开启 HomeProxy 时自动下载到内存运行（Kwrt 官方源直连优先，GitHub 镜像加速源兜底），关闭不下载
- 砍掉 ZeroTier、bash、nginx+uwsgi、mwan3 等基本用不上的包，网页服务换 uhttpd
- 保留硬件流加速+fullcone、upnp、timedreboot、dnsmasq-full、BBR、硬件流加速
- 默认 root/root，Argon 主题，Asia/Shanghai；设备标识 jdcloud,luban，可从现有 Kwrt 直接 sysupgrade

编译信息见下方构建记录（源码提交、工作流运行号）。
