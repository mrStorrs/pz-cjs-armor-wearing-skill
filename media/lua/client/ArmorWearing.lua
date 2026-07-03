local MOD_DATA_PREFIX = "cjsAWS_"
local EPSILON = 0.0001
local BASE_XP_MULTIPLIER = 40
local lastSignature = nil
local CharacterTraits = CharacterTrait or {}

local function getSandboxVars()
    return SandboxVars.cjsArmorWearingSkill or {}
end

local function resolvePlayer(character)
    if character and character.getWornItems then
        return character
    end

    if getSpecificPlayer then
        return getSpecificPlayer(0)
    end

    return getPlayer()
end

local function hasTrait(player, trait)
    return player and trait and player:hasTrait(trait)
end

local function getTraitMultiplier(player, perk)
    local multiplier = 1

    if hasTrait(player, CharacterTraits.FAST_LEARNER) then
        multiplier = 1.3
    end

    if hasTrait(player, CharacterTraits.SLOW_LEARNER) then
        multiplier = 0.7
    end

    if hasTrait(player, CharacterTraits.PACIFIST) and (perk:getParent() == Perks.Combat or perk == Perks.Aiming) then
        multiplier = multiplier * 0.75
    end

    return multiplier
end

local function getXpBoostMultiplier(player, perk)
    local xp = player:getXp()
    local xpBoostId = xp and xp:getPerkBoost(perk) or 1

    if xpBoostId == 0 then return 0.25 end
    if xpBoostId == 2 then return 1.33 end
    if xpBoostId == 3 then return 1.66 end

    return 1
end

local function awardArmorWearingXP(player, amount)
    if not player or amount <= 0 then return end

    local perk = Perks.cjsArmorWearing
    local xp = player:getXp()
    if not xp then return end

    local sandboxMultiplier = SandboxVars.XpMultiplier or 1
    local traitMultiplier = getTraitMultiplier(player, perk)
    local xpBoostMultiplier = getXpBoostMultiplier(player, perk)
    local skillBookMultiplier = math.max(1, xp:getMultiplier(perk) or 1)
    local adjustedAmount = amount * sandboxMultiplier * traitMultiplier * xpBoostMultiplier * skillBookMultiplier

    xp:AddXP(perk, adjustedAmount, false, false, true)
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
        return false
    end

    local baseValue = getBaseModifier(item, debuffType, getterMethod)
    if not baseValue or baseValue >= 1 then return false end

    local targetValue = math.min(baseValue + reduceValue, 1.0)
    local modData = item:getModData()
    local appliedKey = MOD_DATA_PREFIX .. "applied" .. debuffType
    local currentValue = item[getterMethod](item)

    if modData[appliedKey] == targetValue and math.abs(currentValue - targetValue) <= EPSILON then
        return false
    end

    item[setterMethod](item, targetValue)
    modData[appliedKey] = targetValue
    return true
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

local function reduceDebuffs(character, force)
    local player = resolvePlayer(character)
    if not player or not player.getWornItems then return end

    local signature = buildWornSignature(player)
    if not force and signature == lastSignature then return end

    local armorSkill = player:getPerkLevel(Perks.cjsArmorWearing)
    if armorSkill <= 0 then
        lastSignature = signature
        return
    end

    local sandboxVars = getSandboxVars()
    local wornItems = player:getWornItems()
    local reduceValue = armorSkill / 100

    for i = 0, wornItems:size() - 1 do
        local item = wornItems:get(i):getItem()

        if sandboxVars.DisableRunSpeedReduce ~= true and reduceDebuff(item, "RunSpeed", reduceValue) then
            sendClientCommand("cjsArmorWearingSkill", "reduceRunSpeed", {
                item = item,
                armorSkill = armorSkill,
            })
        end

        if sandboxVars.DisableCombatSpeedReduce ~= true and reduceDebuff(item, "CombatSpeed", reduceValue) then
            sendClientCommand("cjsArmorWearingSkill", "reduceCombatSpeed", {
                item = item,
                armorSkill = armorSkill,
            })
        end
    end

    lastSignature = buildWornSignature(player)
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

local function giveArmorWearingXP()
    local player = resolvePlayer()
    if not player then return end

    local wornItems = player:getWornItems()
    local totalXPGained = 0

    for i = 0, wornItems:size() - 1 do
        local item = wornItems:get(i):getItem()
        totalXPGained = totalXPGained + getDiscomfortScore(item)
    end

    if totalXPGained <= 0 then return end

    local oldLevel = player:getPerkLevel(Perks.cjsArmorWearing)
    awardArmorWearingXP(player, totalXPGained * BASE_XP_MULTIPLIER * (getSandboxVars().XpModifier or 1))

    if player:getPerkLevel(Perks.cjsArmorWearing) ~= oldLevel then
        lastSignature = nil
        reduceDebuffs(player, true)
    end
end

Events.OnCreatePlayer.Add(function(playerIndex, player)
    reduceDebuffs(player or (getSpecificPlayer and getSpecificPlayer(playerIndex or 0)), true)
end)
Events.OnClothingUpdated.Add(reduceDebuffs)
Events.EveryHours.Add(giveArmorWearingXP)
