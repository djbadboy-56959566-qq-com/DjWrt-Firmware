# 京东云鲁班 JDCloud RE-CP-02

- 基础：Kwrt 25.12.5（ramips/mt7621，内核 6.12.94）原样复刻，设备标识 `jdcloud,luban`
- 主题：Argon + Maofan，去 Bootstrap
- 精简：砍 ZeroTier 及基本用不上的包
- HomeProxy：菜单编进固件；仅当开启 HomeProxy 时才下载 sing-box-tiny 内核到内存运行
  - 下载顺序：Kwrt 官方源直连 → GitHub 镜像 + gh-proxy.com → gh.2i.gs → gh-proxy.org → ghfast.top
  - SHA256 校验通过才启动；下载失败局域网保持直连，退避重试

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
jdcloud-luban/build.sh ./build-work
# 产物在 build-work/artifacts/（sysupgrade + initramfs + 配置 + manifest）
python3 jdcloud-luban/tools/verify-firmware.py build-work/artifacts/*sysupgrade.bin
sh jdcloud-luban/tests/test-homeproxy-core-fetch.sh
```

## HomeProxy 内核镜像

sing-box-tiny 1.13.21 ipk 镜像在本仓库 Release
`jdcloud-luban-sing-box-tiny-1.13.21`，供加速前缀下载；
固件产物 Release 为草稿（tag `jdcloud-luban-*`），确认后再正式发布。
