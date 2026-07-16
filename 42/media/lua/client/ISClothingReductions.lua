CJSArmorWearingSkill = CJSArmorWearingSkill or {}
CJSArmorWearingSkill.ClothingReductions = CJSArmorWearingSkill.ClothingReductions or {}

local ClothingReductions = CJSArmorWearingSkill.ClothingReductions
local MOD_DATA_PREFIX = "cjsAWS_"
local EPSILON = 0.0001
local DISCOMFORT_REDUCTION_PER_LEVEL = 0.10

local lastSignature = nil
local discomfortBaseByType = {}
local discomfortAppliedByType = {}
local discomfortScriptItemByType = {}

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

local function getDiscomfortFactor()
    if not getSandboxOptions then return 1 end

    local options = getSandboxOptions()
    local option = options and options:getOptionByName("DiscomfortFactor")
    local factor = option and tonumber(option:getValue()) or 1
    if factor <= 0 then return nil end

    return factor
end

local function getItemFullType(item)
    if not item then return nil end

    return item:getFullType()
end

local function getScriptItem(item)
    if not item then return nil end

    return item:getScriptItem()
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

-- B42.19 exposes discomfort as a script item value, not an item-level setter.
local function getBaseDiscomfort(item)
    if not item then return nil, nil end

    local fullType = getItemFullType(item)
    local scriptItem = getScriptItem(item)
    if not fullType or not scriptItem then return nil, nil end

    discomfortScriptItemByType[fullType] = scriptItem
    if discomfortBaseByType[fullType] ~= nil then
        return fullType, discomfortBaseByType[fullType]
    end

    local factor = getDiscomfortFactor()
    if not factor then return nil, nil end

    local currentValue = item:getDiscomfortModifier()
    if not currentValue or currentValue <= 0 then return nil, nil end

    local baseValue = currentValue / factor
    discomfortBaseByType[fullType] = baseValue

    return fullType, baseValue
end

local function setScriptDiscomfort(fullType, value)
    local scriptItem = discomfortScriptItemByType[fullType]
    if not scriptItem then return end

    scriptItem:DoParam("DiscomfortModifier = " .. string.format("%.6f", value))
    discomfortAppliedByType[fullType] = value
end

local function restoreUnusedDiscomfortTypes(desiredDiscomfortByType)
    for fullType, appliedValue in pairs(discomfortAppliedByType) do
        if desiredDiscomfortByType[fullType] == nil then
            local baseValue = discomfortBaseByType[fullType]
            if baseValue ~= nil and math.abs(appliedValue - baseValue) > EPSILON then
                setScriptDiscomfort(fullType, baseValue)
            end
            discomfortAppliedByType[fullType] = nil
        end
    end
end

local function applyDiscomfortReductions(desiredDiscomfortByType)
    for fullType, targetValue in pairs(desiredDiscomfortByType) do
        local appliedValue = discomfortAppliedByType[fullType]
        if appliedValue == nil or math.abs(appliedValue - targetValue) > EPSILON then
            setScriptDiscomfort(fullType, targetValue)
        end
    end
end

local function reduceDiscomfort(item, armorSkill, desiredDiscomfortByType)
    local fullType, baseValue = getBaseDiscomfort(item)
    if not fullType or not baseValue or baseValue <= 0 then return end

    local reduction = math.min(armorSkill * DISCOMFORT_REDUCTION_PER_LEVEL, 1.0)
    local targetValue = baseValue * (1.0 - reduction)
    if math.abs(targetValue) <= EPSILON then
        targetValue = 0
    end

    desiredDiscomfortByType[fullType] = targetValue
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
        local fullType = getItemFullType(item)
        parts[#parts + 1] = tostring(modData[MOD_DATA_PREFIX .. "baseRunSpeed"])
        parts[#parts + 1] = tostring(modData[MOD_DATA_PREFIX .. "baseCombatSpeed"])
        parts[#parts + 1] = tostring(discomfortBaseByType[fullType])
        parts[#parts + 1] = tostring(discomfortAppliedByType[fullType])
    end

    if item and item.getRunSpeedModifier then
        parts[#parts + 1] = tostring(item:getRunSpeedModifier())
    end

    if item and item.getCombatSpeedModifier then
        parts[#parts + 1] = tostring(item:getCombatSpeedModifier())
    end

    if item then
        parts[#parts + 1] = tostring(item:getDiscomfortModifier())
    end
end

local function buildWornSignature(player)
    local sandboxVars = getSandboxVars()
    local wornItems = player:getWornItems()
    local parts = {
        tostring(player:getPerkLevel(Perks.cjsArmorWearing)),
        tostring(sandboxVars.DisableRunSpeedReduce == true),
        tostring(sandboxVars.DisableCombatSpeedReduce == true),
        tostring(getDiscomfortFactor()),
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
    local armorSkill = player:getPerkLevel(Perks.cjsArmorWearing)
    local desiredDiscomfortByType = {}

    for i = 0, wornItems:size() - 1 do
        local item = wornItems:get(i):getItem()
        ClothingReductions.reduceDebuffs(item, player)

        if armorSkill > 0 then
            reduceDiscomfort(item, armorSkill, desiredDiscomfortByType)
        end
    end

    restoreUnusedDiscomfortTypes(desiredDiscomfortByType)
    applyDiscomfortReductions(desiredDiscomfortByType)

    -- B42.19 caches worn clothing combat modifiers on the character.
    player:updateSpeedModifiers()

    lastSignature = buildWornSignature(player)
    ClothingReductions.lastRefreshAt = getTimestamp()
end

local function getDiscomfortScore(item)
    if not item or not item.getDiscomfortModifier then
        return 0
    end

    local discomfort = item:getDiscomfortModifier()
    if not discomfort or discomfort <= 0 then
        return 0
    end

    return discomfort
end

function ClothingReductions.calculateWornPenaltyScore(player)
    if not player or not player.getWornItems then return 0 end

    local wornItems = player:getWornItems()
    local totalScore = 0

    for i = 0, wornItems:size() - 1 do
        local item = wornItems:get(i):getItem()
        totalScore = totalScore + getDiscomfortScore(item)
    end

    return totalScore
end
