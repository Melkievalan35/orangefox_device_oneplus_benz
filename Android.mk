LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_DEVICE),benz)
include $(call all-subdir-makefiles,$(LOCAL_PATH))
endif
