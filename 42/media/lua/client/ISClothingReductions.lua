CJSArmorWearingSkill = CJSArmorWearingSkill or {}
CJSArmorWearingSkill.ClothingReductions = CJSArmorWearingSkill.ClothingReductions or {}

local ClothingReductions = CJSArmorWearingSkill.ClothingReductions
local MOD_DATA_PREFIX = "cjsAWS_"
local EPSILON = 0.0001

local lastSignature = nil

local function getSandboxVars()
    return SandboxVars.cjsArmorWearingSkill or {}
end

local function getTimestamp()
    if getTimestampMs then
        return getTimestampMs()
    end

    return os.time() * 1000
end

local function isLocalPlayer(player)
    return not player.isLocalPlayer or player:isLocalPlayer()
end

local function getBaseModifier(item, debuffType, getterMethod)
    if not item or not item.getModData or not item[getterMethod] then return nil end

    local modData = item:getModData()
    local baseValueKey = MOD_DATA_PREFIX .. "base" .. debuffType
    local baseValue = modData[baseValueKey]

    if baseValue == nil then
        baseValue = item[getterMethod](item)
        modData[baseValueKey] = baseValue
    end

    return baseValue
end

local function reduceDebuff(item, debuffType, reduceValue)
    local getterMethod = "get" .. debuffType .. "Modifier"
    local setterMethod = "set" .. debuffType .. "Modifier"

    if not item or not item.getModData or not item[getterMethod] or not item[setterMethod] then
        return
    end

    local baseValue = getBaseModifier(item, debuffType, getterMethod)
    if not baseValue or baseValue >= 1 then return end

    local targetValue = math.min(baseValue + reduceValue, 1.0)
    local modData = item:getModData()
    local appliedKey = MOD_DATA_PREFIX .. "applied" .. debuffType
    local currentValue = item[getterMethod](item)

    if modData[appliedKey] == targetValue and math.abs(currentValue - targetValue) <= EPSILON then
        return
    end

    item[setterMethod](item, targetValue)
    modData[appliedKey] = targetValue
end

function ClothingReductions.invalidate()
    lastSignature = nil
end

function ClothingReductions.reduceDebuffs(item, player)
    if not player or not item then return end

    local armorSkill = player:getPerkLevel(Perks.cjsArmorWearing)
    if armorSkill <= 0 then return end

    local sandboxVars = getSandboxVars()
    local reduceValue = armorSkill / 100

    if sandboxVars.DisableRunSpeedReduce ~= true then
        reduceDebuff(item, "RunSpeed", reduceValue)
    end

    if sandboxVars.DisableCombatSpeedReduce ~= true then
        reduceDebuff(item, "CombatSpeed", reduceValue)
    end
end

local function appendItemSignature(parts, item)
    parts[#parts + 1] = tostring(item)

    if item and item.getModData then
        local modData = item:getModData()
        parts[#parts + 1] = tostring(modData[MOD_DATA_PREFIX .. "baseRunSpeed"])
        parts[#parts + 1] = tostring(modData[MOD_DATA_PREFIX .. "baseCombatSpeed"])
    end

    if item and item.getRunSpeedModifier then
        parts[#parts + 1] = tostring(item:getRunSpeedModifier())
    end

    if item and item.getCombatSpeedModifier then
        parts[#parts + 1] = tostring(item:getCombatSpeedModifier())
    end
end

local function buildWornSignature(player)
    local sandboxVars = getSandboxVars()
    local wornItems = player:getWornItems()
    local parts = {
        tostring(player:getPerkLevel(Perks.cjsArmorWearing)),
        tostring(sandboxVars.DisableRunSpeedReduce == true),
        tostring(sandboxVars.DisableCombatSpeedReduce == true),
        tostring(wornItems:size()),
    }

    for i = 0, wornItems:size() - 1 do
        appendItemSignature(parts, wornItems:get(i):getItem())
    end

    return table.concat(parts, "|")
end

function ClothingReductions.refreshPlayer(player, force)
    if not player or not player.getWornItems or not isLocalPlayer(player) then return end

    local signature = buildWornSignature(player)
    if not force and signature == lastSignature then return end

    local wornItems = player:getWornItems()
    for i = 0, wornItems:size() - 1 do
        ClothingReductions.reduceDebuffs(wornItems:get(i):getItem(), player)
    end

    lastSignature = buildWornSignature(player)
    ClothingReductions.lastRefreshAt = getTimestamp()
end

local function getPenaltyScore(item, debuffType)
    local getterMethod = "get" .. debuffType .. "Modifier"
    local baseValue = getBaseModifier(item, debuffType, getterMethod)

    if not baseValue or baseValue <= 0 or baseValue >= 1 then
        return 0
    end

    return math.min((1 / math.max(baseValue, 0.1)) - 1, 5)
end

function ClothingReductions.calculateWornPenaltyScore(player)
    if not player or not player.getWornItems then return 0 end

    local wornItems = player:getWornItems()
    local totalScore = 0

    for i = 0, wornItems:size() - 1 do
        local item = wornItems:get(i):getItem()
        totalScore = totalScore + getPenaltyScore(item, "RunSpeed")
        totalScore = totalScore + getPenaltyScore(item, "CombatSpeed")
    end

    return totalScore
end
