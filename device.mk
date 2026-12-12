LOCAL_PATH := device/oneplus/benz

AB_OTA_UPDATER := true
PRODUCT_PACKAGES += \
    android.hardware.boot@1.2-impl-qti \
    android.hardware.boot@1.2-impl-qti.recovery \
    android.hardware.boot@1.2-service \
    android.hardware.health-service.qti \
    android.hardware.health-service.qti_recovery \
    fastbootd

PRODUCT_COPY_FILES += \
