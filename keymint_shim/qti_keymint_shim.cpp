/*
 * LD_PRELOAD shim for QTI KeyMint HAL (keymint-qti) in OrangeFox recovery.
 *
 * AOSP keystore2 create_operation forwards operation parameters (such as
 * Tag::BLOCK_MODE, Tag::MAC_LENGTH, Tag::NONCE) into IKeyMintDevice::upgradeKey
 * when begin() returns KEY_REQUIRES_UPGRADE (-62). QTI's Keymaster/KeyMint TA
 * rejects cipher operation tags in upgradeKey with INCOMPATIBLE_BLOCK_MODE (-8).
 *
 * Filter KeymasterHalDevice::upgrade_key parameters down to the keyblob
 * upgrade tags specified by IKeyMintDevice.aidl (KM_TAG_APPLICATION_ID and
 * KM_TAG_APPLICATION_DATA).
 */

#define LOG_TAG "qti_keymint_shim"

#include <atomic>
#include <cstdint>
#include <dlfcn.h>
#include <hardware/keymaster_defs.h>
#include <log/log.h>
#include <vector>

namespace keymasterdevice {

class KeymasterHalDevice {
  public:
    __attribute__((visibility("default"))) int32_t upgrade_key(
            const keymaster_key_blob_t* key_to_upgrade,
            const keymaster_key_param_set_t* upgrade_params,
            keymaster_key_blob_t* upgraded_key);
};

}  // namespace keymasterdevice

namespace {

constexpr const char* kUpgradeKeySym =
        "_ZN15keymasterdevice18KeymasterHalDevice11upgrade_keyEPK20keymaster_key_blob_t"
        "PK25keymaster_key_param_set_tPS1_";

using UpgradeKeyFn = int32_t (*)(keymasterdevice::KeymasterHalDevice*,
                                 const keymaster_key_blob_t*,
                                 const keymaster_key_param_set_t*,
                                 keymaster_key_blob_t*);

UpgradeKeyFn ResolveRealUpgradeKey() {
    static UpgradeKeyFn real_fn = []() -> UpgradeKeyFn {
        void* sym = dlsym(RTLD_NEXT, kUpgradeKeySym);
        if (!sym) {
            void* handle = dlopen("libqtikeymint.so", RTLD_NOLOAD | RTLD_LAZY);
            if (handle) {
                sym = dlsym(handle, kUpgradeKeySym);
            }
        }
        return reinterpret_cast<UpgradeKeyFn>(sym);
    }();
    return real_fn;
}

bool IsAllowedUpgradeTag(keymaster_tag_t tag) {
    return tag == KM_TAG_APPLICATION_ID || tag == KM_TAG_APPLICATION_DATA;
}

}  // namespace

namespace keymasterdevice {

int32_t KeymasterHalDevice::upgrade_key(const keymaster_key_blob_t* key_to_upgrade,
                                        const keymaster_key_param_set_t* upgrade_params,
                                        keymaster_key_blob_t* upgraded_key) {
    UpgradeKeyFn real_fn = ResolveRealUpgradeKey();
    if (!real_fn) {
        ALOGE("Failed to resolve %s", kUpgradeKeySym);
        return KM_ERROR_UNKNOWN_ERROR;
    }

    if (!upgrade_params || !upgrade_params->params || upgrade_params->length == 0) {
        return real_fn(this, key_to_upgrade, upgrade_params, upgraded_key);
    }

    std::vector<keymaster_key_param_t> filtered;
    filtered.reserve(upgrade_params->length);
    for (size_t i = 0; i < upgrade_params->length; ++i) {
        if (IsAllowedUpgradeTag(upgrade_params->params[i].tag)) {
            filtered.push_back(upgrade_params->params[i]);
        }
    }

    static std::atomic<bool> logged{false};
    if (!logged.exchange(true, std::memory_order_relaxed)) {
        ALOGI("Filtered upgrade_key params: %zu -> %zu", upgrade_params->length, filtered.size());
    }

    const keymaster_key_param_set_t filtered_set{
            filtered.empty() ? nullptr : filtered.data(),
            filtered.size(),
    };
    return real_fn(this, key_to_upgrade, &filtered_set, upgraded_key);
}

}  // namespace keymasterdevice
