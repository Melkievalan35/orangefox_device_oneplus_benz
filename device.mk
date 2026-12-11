# Dynamic partitions
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# A/B & flashing tools
PRODUCT_PACKAGES += \
    fastbootd \
    otapreopt_script \
    update_engine_sideload
PRODUCT_CHECK_PREBUILT_MAX_PAGE_SIZE := false
