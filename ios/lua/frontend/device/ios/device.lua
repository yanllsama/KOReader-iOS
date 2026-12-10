--[[--
iOS / iPadOS Device abstraction for KOReader (v2026.07.1+).
Builds on KOReader's SDL3 backend (Metal rendering, multi-touch, Apple Pencil,
on-screen keyboard, clipboard, gamepads, and file drop) while wiring native
iOS capabilities through `ios.lua` / `IOSBridge`.
--]]

local Event = require("ui/event")
local Geom = require("ui/geometry")
local Generic = require("device/generic/device")
local Gamepad = require("device/sdl/gamepad")
local Key = require("device/key")
local SDL = require("ffi/SDL3")
local ios = require("ios")
local logger = require("logger")
local time = require("ui/time")

local UIManager

local function yes() return true end
local function no() return false end

local IOSDevice = Generic:extend{
    model = ios.getDeviceModel(),
    firmware_rev = ios.getOSVersion(),
    isIOS = yes,
    isSDL = yes,
    isAndroid = no,
    isDesktop = no,
    isEmulator = no,

    -- Storage exposed in the iOS Files app
    home_dir = ios.getDocumentsDir(),

    -- Display & input capabilities
    display_dpi = ios.getScreenDPI(),
    hasColorScreen = yes,
    hasEinkScreen = no,
    hasSystemFonts = yes,
    isTouchDevice = yes,
    isDefaultFullscreen = yes,
    hasKeyboard = yes,
    hasKeys = yes,
    hasDPad = no,
    supportsGamepad = yes,
    hasClipboard = yes,

    -- Power, frontlight (screen brightness), haptics
    hasBattery = yes,
    hasFrontlight = yes,
    hasNaturalLight = no,
    hasNaturalLightApi = no,
    canSuspend = no,
    canStandby = no,
    canRestart = no,
    hasExitOptions = no,
    hasWifiToggle = no,
    hasSeamlessWifiToggle = no,
    needsScreenRefreshAfterResume = no,
    isHapticFeedbackEnabled = yes,

    -- Native text input via SDL3 UIKit keyboard
    startTextInput = SDL.startTextInput,
    stopTextInput = SDL.stopTextInput,

    -- Native iOS integrations
    canOpenLink = yes,
    openLink = function(self, link)
        if not link or type(link) ~= "string" then return false end
        return ios.openURL(link)
    end,

    canShareText = yes,
    doShareText = function(self, text, reason, title, mimetype)
        ios.shareText(text, title)
    end,

    canImportFiles = yes,
    importFile = function(path)
        ios.importFile(path)
    end,

    canExternalDictLookup = yes,
    getExternalDictLookupList = function()
        return {
            { "Apple", "Apple Dictionary", false, "apple_dict" },
        }
    end,
    doExternalDictLookup = function(self, text, method, callback)
        local ok = ios.lookupDictionary(text)
        if ok and callback then
            callback()
        end
        return ok
    end,
}

function IOSDevice:_updateSafeAreaViewport()
    if not self.screen then
        return
    end
    local insets = ios.getSafeAreaInsets()
    local sw = self.screen:getScreenWidth()
    local sh = self.screen:getScreenHeight()
    local vw = math.max(1, sw - insets.left - insets.right)
    local vh = math.max(1, sh - insets.top - insets.bottom)

    if insets.top > 0 or insets.bottom > 0 or insets.left > 0 or insets.right > 0 then
        self.viewport = Geom:new{
            x = insets.left,
            y = insets.top,
            w = vw,
            h = vh,
        }
        logger.dbg("iOS safe area viewport:", self.viewport)
    else
        self.viewport = nil
    end
end

function IOSDevice:init()
    self.screen = require("ffi/framebuffer_SDL3"):new{
        device = self,
        debug = logger.dbg,
        is_always_portrait = false,
    }
    self.powerd = require("device/ios/powerd"):new{ device = self }
    self:_updateSafeAreaViewport()

    local function makeKeyPressEvent(keycode)
        if not keycode then
            return nil
        end
        return Event:new("KeyPress", Key:new(keycode, {}))
    end

    self.input = require("device/input"):new{
        device = self,
        event_map = dofile("frontend/device/sdl/event_map_sdl2.lua"),
        handleSdlEv = function(device_input, ev)
            if ev.code == SDL.SDL.SDL_EVENT_DROP_FILE then
                local dropped_file_path = ev.value
                if dropped_file_path and dropped_file_path ~= "" then
                    local ReaderUI = require("apps/reader/readerui")
                    ReaderUI:doShowReader(dropped_file_path)
                end
            elseif ev.code == SDL.SDL.SDL_EVENT_WINDOW_RESIZED
                or ev.code == SDL.SDL.SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED then
                device_input.device.screen:resize(ev.value.data1, ev.value.data2)
                self:_updateSafeAreaViewport()

                local new_size = device_input.device.screen:getSize()
                device_input.device.screen.screen_size.w = new_size.w
                device_input.device.screen.screen_size.h = new_size.h

                logger.dbg("iOS screen resized to", new_size)
                UIManager:broadcastEvent(Event:new("SetDimensions", new_size))
                UIManager:broadcastEvent(Event:new("ScreenResize", new_size))
                UIManager:broadcastEvent(Event:new("RedrawCurrentPage"))

                local FileManager = require("apps/filemanager/filemanager")
                if FileManager.instance then
                    FileManager.instance:reinit(FileManager.instance.path,
                        FileManager.instance.focused_file)
                end
                UIManager:setDirty("all", "ui")
            elseif ev.code == SDL.SDL.SDL_EVENT_GAMEPAD_BUTTON_DOWN then
                if not UIManager:broadcastEvent(Event:new("GamepadButtonDown", ev.value)) then
                    return makeKeyPressEvent(Gamepad:getButtonKeyName(ev.value.button))
                end
            elseif ev.code == SDL.SDL.SDL_EVENT_GAMEPAD_BUTTON_UP then
                UIManager:broadcastEvent(Event:new("GamepadButtonUp", ev.value))
            elseif ev.code == SDL.SDL.SDL_EVENT_TEXT_INPUT then
                UIManager:sendEvent(Event:new("TextInput", tostring(ev.value)))
            end
        end,
    }

    self.keyboard_layout = dofile("frontend/device/sdl/keyboard_layout.lua")

    Generic.init(self)
end

function IOSDevice:isAlwaysFullscreen()
    return true
end

function IOSDevice:performHapticFeedback(haptic_type)
    local style = 0
    if haptic_type == "long_press" or haptic_type == "heavy" then
        style = 2
    elseif haptic_type == "medium" then
        style = 1
    end
    ios.hapticFeedback(style)
end

function IOSDevice:setKeepScreenOn(enable)
    ios.setIdleTimerDisabled(enable)
end

function IOSDevice:UIManagerReady(uimgr)
    UIManager = uimgr
end

function IOSDevice:initNetworkManager(NetworkMgr)
    function NetworkMgr:isWifiOn() return true end
    function NetworkMgr:isConnected() return true end
end

return IOSDevice
