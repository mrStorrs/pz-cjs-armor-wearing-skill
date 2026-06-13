CJSArmorChange = {}

CJSArmorChange.reduceDebuff = function(item, debuffType, reduceValue)
    if not item or not item.getModData then return end

    local modData = item:getModData()
    local baseValueKey = "cjsAWS_base" .. debuffType
    local appliedKey = "cjsAWS_applied" .. debuffType
    local modifierMethod = "get" .. debuffType .. "Modifier"
    local setterMethod = "set" .. debuffType .. "Modifier"

    if not item[modifierMethod] or not item[setterMethod] then return end

    if modData[baseValueKey] == nil then
        modData[baseValueKey] = item[modifierMethod](item)
    end

    if modData[baseValueKey] >= 1 then return end

    local newValue = modData[baseValueKey] + reduceValue
    local targetValue = math.min(newValue, 1.0)

    if modData[appliedKey] == targetValue then return end

    item[setterMethod](item, targetValue)
    modData[appliedKey] = targetValue
end

CJSArmorChange.reduceRunSpeedDebuff = function(item, reduceValue)
    CJSArmorChange.reduceDebuff(item, "RunSpeed", reduceValue)
end

CJSArmorChange.reduceCombatSpeedDebuff = function(item, reduceValue)
    CJSArmorChange.reduceDebuff(item, "CombatSpeed", reduceValue)
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module == "cjsArmorWearingSkill" then
        if not args or not args.item or not args.armorSkill then return end

        if command == "reduceRunSpeed" then
            local item = args.item
            CJSArmorChange.reduceRunSpeedDebuff(item, args.armorSkill / 100)
        end
        if command == "reduceCombatSpeed" then
            local item = args.item
            CJSArmorChange.reduceCombatSpeedDebuff(item, args.armorSkill / 100)
        end
    end
end)
