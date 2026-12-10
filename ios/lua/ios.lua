--[[--
iOS native platform bridge via LuaJIT FFI.
Mirrors the role of `android.lua` for iOS / iPadOS.

@module ios
--]]

local ffi = require("ffi")
local C = ffi.C

ffi.cdef[[
const char *ko_ios_get_documents_dir(void);
const char *ko_ios_get_data_dir(void);
const char *ko_ios_get_bundle_dir(void);
const char *ko_ios_get_frameworks_dir(void);

const char *ko_ios_get_device_model(void);
const char *ko_ios_get_os_version(void);
double ko_ios_get_screen_scale(void);
int ko_ios_get_screen_dpi(void);
void ko_ios_get_safe_area_insets(int *top, int *bottom, int *left, int *right);

float ko_ios_get_brightness(void);
void ko_ios_set_brightness(float brightness);

void ko_ios_set_idle_timer_disabled(int disabled);
int ko_ios_get_battery_level(void);
int ko_ios_is_charging(void);

void ko_ios_haptic_feedback(int style);

int ko_ios_open_url(const char *url);
void ko_ios_share_text(const char *text, const char *title);
int ko_ios_lookup_dictionary(const char *word);
void ko_ios_import_file(const char *dest_dir);

void ko_ios_log(const char *level, const char *message);
]]

local ios = {}

local function cstr(ptr, fallback)
    if ptr == nil then
        return fallback or ""
    end
    return ffi.string(ptr)
end

ios.dir = cstr(C.ko_ios_get_bundle_dir(), ".")
ios.documentsDir = cstr(C.ko_ios_get_documents_dir(), ".")
ios.dataDir = cstr(C.ko_ios_get_data_dir(), ".")
ios.frameworksDir = cstr(C.ko_ios_get_frameworks_dir(), "Frameworks")

function ios.getDocumentsDir()
    return cstr(C.ko_ios_get_documents_dir(), ios.documentsDir)
end

function ios.getDataDir()
    return cstr(C.ko_ios_get_data_dir(), ios.dataDir)
end

function ios.getBundleDir()
    return cstr(C.ko_ios_get_bundle_dir(), ios.dir)
end

function ios.getFrameworksDir()
    return cstr(C.ko_ios_get_frameworks_dir(), ios.frameworksDir)
end

function ios.getDeviceModel()
    return cstr(C.ko_ios_get_device_model(), "iPhone")
end

function ios.getOSVersion()
    return cstr(C.ko_ios_get_os_version(), "15.0")
end

function ios.getScreenScale()
    return tonumber(C.ko_ios_get_screen_scale()) or 2.0
end

function ios.getScreenDPI()
    return tonumber(C.ko_ios_get_screen_dpi()) or 326
end

function ios.getSafeAreaInsets()
    local top = ffi.new("int[1]", 0)
    local bottom = ffi.new("int[1]", 0)
    local left = ffi.new("int[1]", 0)
    local right = ffi.new("int[1]", 0)
    C.ko_ios_get_safe_area_insets(top, bottom, left, right)
    return {
        top = tonumber(top[0]) or 0,
        bottom = tonumber(bottom[0]) or 0,
        left = tonumber(left[0]) or 0,
        right = tonumber(right[0]) or 0,
    }
end

function ios.getBrightness()
    return tonumber(C.ko_ios_get_brightness()) or 0.5
end

function ios.setBrightness(level)
    local val = tonumber(level) or 0.5
    if val < 0 then val = 0 elseif val > 1 then val = 1 end
    C.ko_ios_set_brightness(val)
end

function ios.setIdleTimerDisabled(disabled)
    C.ko_ios_set_idle_timer_disabled(disabled and 1 or 0)
end

function ios.getBatteryLevel()
    return tonumber(C.ko_ios_get_battery_level()) or -1
end

function ios.isCharging()
    return C.ko_ios_is_charging() ~= 0
end

function ios.hapticFeedback(style)
    C.ko_ios_haptic_feedback(tonumber(style) or 0)
end

function ios.openURL(url)
    if type(url) ~= "string" or url == "" then
        return false
    end
    return C.ko_ios_open_url(url) ~= 0
end

function ios.shareText(text, title)
    if type(text) ~= "string" then
        return
    end
    C.ko_ios_share_text(text, type(title) == "string" and title or nil)
end

function ios.lookupDictionary(word)
    if type(word) ~= "string" or word == "" then
        return false
    end
    return C.ko_ios_lookup_dictionary(word) ~= 0
end

function ios.importFile(dest_dir)
    C.ko_ios_import_file(type(dest_dir) == "string" and dest_dir or ios.getDocumentsDir())
end

function ios.LOGI(msg)
    C.ko_ios_log("INFO", tostring(msg))
end

function ios.LOGW(msg)
    C.ko_ios_log("WARN", tostring(msg))
end

function ios.LOGE(msg)
    C.ko_ios_log("ERROR", tostring(msg))
end

return ios
