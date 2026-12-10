--[[--
iOS PowerD implementation for KOReader.
Maps KOReader frontlight controls to UIScreen.brightness and battery info to UIDevice.
--]]

local BasePowerD = require("device/generic/powerd")
local ios = require("ios")

local IOSPowerD = BasePowerD:new{
    fl_min = 0,
    fl_max = 100,
    fl_warmth_min = 0,
    fl_warmth_max = 0,
}

function IOSPowerD:init()
    self.fl_intensity = self:frontlightIntensityHW()
end

function IOSPowerD:frontlightIntensityHW()
    local level = ios.getBrightness()
    return math.floor(level * 100 + 0.5)
end

function IOSPowerD:setIntensityHW(intensity)
    local clamped = math.max(self.fl_min, math.min(self.fl_max, intensity))
    ios.setBrightness(clamped / 100.0)
    self:_decideFrontlightState()
end

function IOSPowerD:getCapacityHW()
    local level = ios.getBatteryLevel()
    if level < 0 then
        return 100
    end
    return level
end

function IOSPowerD:isChargingHW()
    return ios.isCharging()
end

return IOSPowerD
