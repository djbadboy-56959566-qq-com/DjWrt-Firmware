define Device/jdcloud_luban
  $(Device/dsa-migration)
  IMAGE_SIZE := 16000k
  DEVICE_VENDOR := JDCloud
  DEVICE_MODEL := Luban (RE-CP-02)
  DEVICE_PACKAGES := kmod-mt7915-firmware
  SUPPORTED_DEVICES += jdcloud,luban
endef
TARGET_DEVICES += jdcloud_luban
