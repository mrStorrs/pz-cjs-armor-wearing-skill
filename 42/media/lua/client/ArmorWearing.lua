require("ISClothingReductions")

local clothingReductions = CJSArmorWearingSkill.ClothingReductions
local BASE_XP_MULTIPLIER = 40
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

local function giveArmorWearingXP()
    local player = resolvePlayer()
    if not player then return end

    local xpScore = clothingReductions.calculateWornPenaltyScore(player)
    if xpScore <= 0 then return end

    local oldLevel = player:getPerkLevel(Perks.cjsArmorWearing)
    local xpModifier = getSandboxVars().XpModifier or 1
    awardArmorWearingXP(player, xpScore * BASE_XP_MULTIPLIER * xpModifier)

    if player:getPerkLevel(Perks.cjsArmorWearing) ~= oldLevel then
        clothingReductions.invalidate()
        clothingReductions.refreshPlayer(player, true)
    end
end

local function onCreatePlayer(playerIndex, player)
    clothingReductions.refreshPlayer(player or (getSpecificPlayer and getSpecificPlayer(playerIndex or 0)), true)
end

local function onClothingUpdated(character)
    clothingReductions.refreshPlayer(resolvePlayer(character))
end

Events.OnCreatePlayer.Add(onCreatePlayer)
Events.OnClothingUpdated.Add(onClothingUpdated)
Events.EveryHours.Add(giveArmorWearingXP)
