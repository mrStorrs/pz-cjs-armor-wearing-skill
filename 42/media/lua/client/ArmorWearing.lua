require("ISClothingReductions")

local clothingReductions = CJSArmorWearingSkill.ClothingReductions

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

local function giveArmorWearingXP()
    local player = resolvePlayer()
    if not player then return end

    local xpScore = clothingReductions.calculateWornPenaltyScore(player)
    if xpScore <= 0 then return end

    local oldLevel = player:getPerkLevel(Perks.cjsArmorWearing)
    local xpModifier = getSandboxVars().XpModifier or 1
    player:getXp():AddXP(Perks.cjsArmorWearing, xpScore * xpModifier)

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
