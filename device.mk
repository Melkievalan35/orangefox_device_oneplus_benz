LOCAL_PATH := device/oneplus/benz

# Inherit Virtual A/B and emulated storage configuration
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota.mk)

AB_OTA_UPDATER := true
PRODUCT_USE_DYNAMIC_PARTITIONS := true

PRODUCT_PACKAGES += \
    android.hardware.boot@1.2-impl.recovery \
    android.hardware.boot@1.2-service \
    cgroups.recovery.json \
    ld.config.recovery.txt \
    fastbootd \
    qcom_decrypt \
    sg_write_buffer \
    f2fs_io \
    check_f2fs
