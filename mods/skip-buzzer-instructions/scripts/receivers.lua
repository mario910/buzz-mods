-- Only skip presentation. A disconnected device always uses the stock flow.
local installed
local function connected()
    return type(AreAnyBuzzersConnected)=='function' and AreAnyBuzzersConnected()
end
local function receivers()
    if not connected() then return 0 end
    if type(TwoSetsOfDevicesArePluggedIn)=='function' and TwoSetsOfDevicesArePluggedIn() then return 2 end
    return 1
end
