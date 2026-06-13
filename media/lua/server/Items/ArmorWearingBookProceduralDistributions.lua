require "Items/ProceduralDistributions"

-- Distribution Name = first book spawn chance

local armorWearingDistributions = {
   BookstoreBlueCollar = 10, 
   SurvivalGear = 2,
   ClassroomMisc = 2,
   ClassroomShelves = 2,
   CrateBooks = 6,
   LibraryBooks = 8,
   LivingRoomShelf = 2,
   LivingRoomShelfNoTapes = 2,
   PostOfficeBooks = 6,
   ShelfGeneric = 2,
}

local function addBooksToDistribution(distributionList, item)
    for place, chance in pairs(distributionList) do 
        if ProceduralDistributions["list"][place] then
            local spawnChance = 1
            for i = 1, 5, 1 do
                table.insert(ProceduralDistributions["list"][place].items, item .. i);
                table.insert(ProceduralDistributions["list"][place].items, chance * spawnChance);
                spawnChance = spawnChance - 0.2
            end
        end
    end
end

local function addBooks()
    addBooksToDistribution(armorWearingDistributions, "cjsArmorWearing.BookArmorWearing")
    ItemPickerJava.Parse()
end

local function parseTables()
  if ItemPickerJava.doParse then
      ItemPickerJava.Parse()
      ItemPickerJava.doParse = nil
  end
end

Events.OnLoadedMapZones.Add(parseTables)
Events.OnInitGlobalModData.Add(addBooks)
