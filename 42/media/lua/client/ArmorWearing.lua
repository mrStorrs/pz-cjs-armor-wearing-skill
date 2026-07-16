require("ISClothingReductions")

local clothingReductions = CJSArmorWearingSkill.ClothingReductions
local BASE_XP_MULTIPLIER = 40
local CharacterTraits = CharacterTrait or {}

local function resolvePlayer(character)
    if character and character.getWornItems then
        return character
    end

    if getSpecificPlayer then
        return getSpecificPlayer(0)
    end

    return getPlayer()
end

local function awardArmorWearingXP(player, amount)
    if not player or amount <= 0 then return end

    local xp = player:getXp()
    if not xp then return end

    -- B42.19 only applies Pacifist to named vanilla combat perks.
    if CharacterTraits.PACIFIST and player:hasTrait(CharacterTraits.PACIFIST) then
        amount = amount * 0.75
    end

    xp:AddXP(Perks.cjsArmorWearing, amount)
end

local function giveArmorWearingXP()
    local player = resolvePlayer()
    if not player then return end

    local xpScore = clothingReductions.calculateWornPenaltyScore(player)
    if xpScore <= 0 then return end

    local oldLevel = player:getPerkLevel(Perks.cjsArmorWearing)
    awardArmorWearingXP(player, xpScore * BASE_XP_MULTIPLIER)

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
