# Dummy sing-box package for the JDCloud Luban (16MB flash).
# Satisfies luci-app-homeproxy's +sing-box dependency without putting the
# real ~34MB core binary into the image. The real core (sing-box-tiny
# 1.13.21) is downloaded into RAM by /usr/sbin/homeproxy-core-fetch, but
# only when HomeProxy is enabled. Version 99.x mirrors Kwrt's small_flash
# placeholder packages so opkg never tries to "upgrade" it from a feed.

include $(TOPDIR)/rules.mk

PKG_NAME:=sing-box
PKG_VERSION:=99.1.13.21
PKG_RELEASE:=1
PKG_LICENSE:=GPL-3.0-or-later
PKG_MAINTAINER:=DjWrt-Firmware

include $(INCLUDE_DIR)/package.mk

define Package/sing-box
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=Web Servers/Proxies
  TITLE:=sing-box core placeholder (downloaded to RAM on demand)
  URL:=https://sing-box.sagernet.org/
  DEPENDS:=+ca-bundle +curl +kmod-inet-diag +kmod-tun +kmod-nft-tproxy
  USERID:=sing-box=5566:sing-box=5566
endef

define Package/sing-box/description
  Placeholder for the sing-box core on small-flash devices. The real core
  is fetched into /tmp by homeproxy-core-fetch when HomeProxy is enabled.
endef

define Build/Compile
endef

define Package/sing-box/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) ./files/sing-box-placeholder $(1)/usr/bin/sing-box
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/sing-box.config $(1)/etc/config/sing-box
endef

$(eval $(call BuildPackage,sing-box))
