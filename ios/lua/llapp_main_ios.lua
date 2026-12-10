--[[--
iOS entry point for KOReader (iOS equivalent of Android's `llapp_main.lua`).
Executed by `ios/src/main.m` inside the bundled `koreader-bundle/` directory.
--]]

local ios = require("ios")

-- Setup Lua search paths and ffi.loadlib
require("setupkoenv")

local ffi = require("ffi")
require("ffi/posix_h")
local C = ffi.C

-- Ensure environment variables are propagated for KOReader modules
C.setenv("KO_HOME", ios.getDataDir(), 1)
C.setenv("FONTDIR", ios.getBundleDir() .. "/fonts", 1)
C.setenv("SDL_FULLSCREEN", "1", 1)

ios.LOGI("Starting KOReader reader.lua (dataDir=" .. ios.getDataDir() .. ")")

-- Normalize command-line args (preserve any file path passed via iOS Open-In)
local launch_file
if type(arg) == "table" and type(arg[1]) == "string" and arg[1] ~= "" then
    launch_file = arg[1]
end

-- luacheck: ignore 121
if launch_file then
    arg = { launch_file }
else
    arg = {}
end

dofile(ios.getBundleDir() .. "/reader.lua")
