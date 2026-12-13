# 京东云鲁班 JDCloud RE-CP-02

- 基础：Kwrt 25.12.5（ramips/mt7621，内核 6.12.94）原样复刻，设备标识 `jdcloud,luban`
- 主题：Argon + Maofan，去 Bootstrap
- 精简：砍 ZeroTier 及基本用不上的包
- HomeProxy：菜单编进固件；仅当开启 HomeProxy 时才下载 sing-box-tiny 内核到内存运行
  - 下载顺序：Kwrt 官方源直连 → GitHub 镜像 + gh-proxy.com → gh.2i.gs → gh-proxy.org → ghfast.top
  - SHA256 校验通过才启动；下载失败局域网保持直连，退避重试
