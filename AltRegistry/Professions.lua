local _, AL = ...
local call = AL.Call
local recipeSubclass = { [1] = 165, [2] = 197, [3] = 202, [4] = 164, [5] = 185, [6] = 171,
    [7] = 129, [8] = 333, [9] = 356, [10] = 755, [11] = 773 }
local recipeBookClass = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or 9
local secondarySpells = { { 185, 2550 }, { 129, 3273 }, { 356, 7620 } }

function AL.CaptureProfessions()
    if not AL.me or not GetProfessions then return end
    local primary, secondary, archaeology, fishing, cooking, firstAid = call(GetProfessions)
    local indices = { primary, secondary, archaeology, fishing, cooking, firstAid }
    local professions, byID = {}, {}
    for position = 1, 6 do
        local index = indices[position]
        if index then
            local name, icon, skill, maximum, _, _, line = call(GetProfessionInfo, index)
            if not name or not line or not skill or not maximum then return end
            professions[#professions + 1] = { id = line, name = name, icon = icon,
                skill = skill, max = maximum, primary = position <= 2 }
            byID[line] = true
        end
    end
    for _, data in ipairs(secondarySpells) do
        local line, spell = data[1], data[2]
        if not byID[line] then
            local skill = call(C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID, line)
            local rank = skill and AL.Public(skill.rank)
            local maximum = skill and AL.Public(skill.maxRank)
            local name = skill and AL.Public(skill.name)
            if name and rank and rank > 0 and maximum and maximum > 0 then
                local icon = call(C_Spell and C_Spell.GetSpellTexture, spell)
                professions[#professions + 1] = { id = line, name = name, icon = icon, skill = rank,
                    max = maximum, primary = false }
                byID[line] = true
            end
        end
    end
    AL.me.professions = professions
    AL.me.professionIDs = byID
    return true
end

local function readCraft(trade, id, prior)
    local schematic = call(trade.GetRecipeSchematic, id, false)
    local outputID = schematic and AL.Public(schematic.outputItemID)
    if not outputID or outputID <= 0 then outputID = prior and prior.outputID end
    local slots = schematic and AL.Public(schematic.reagentSlotSchematics)
    if not slots then return prior and prior.reagents, outputID end
    local reagents = {}
    for _, slot in ipairs(slots) do
        local quantity = AL.Public(slot.quantityRequired)
        local choices = {}
        for _, option in ipairs(AL.Public(slot.reagents) or {}) do
            local itemID = AL.Public(option.itemID)
            if itemID and itemID > 0 then choices[#choices + 1] = itemID end
        end
        if #choices > 0 and quantity and quantity > 0 then
            reagents[#reagents + 1] = { items = choices, count = quantity, optional = not AL.Public(slot.required) }
        end
    end
    return reagents, outputID
end

function AL.CaptureRecipes(allowEmpty)
    local trade, char = C_TradeSkillUI, AL.me
    if not AL.tradeOpen or not trade or not char or (InCombatLockdown and InCombatLockdown()) then return end
    if call(trade.IsTradeSkillLinked) or call(trade.IsTradeSkillGuild) or call(trade.IsNPCCrafting) then return true end
    if (trade.IsTradeSkillReady and call(trade.IsTradeSkillReady) ~= true) or call(trade.IsDataSourceChanging) then return end

    local profession = call(trade.GetBaseProfessionInfo)
    local line = profession and AL.Public(profession.professionID)
    if not line or not (char.professionIDs and char.professionIDs[line]) then return end
    local ids = call(trade.GetAllRecipeIDs)
    if not ids or (#ids == 0 and not allowEmpty) then return end
    local prior = char.recipes[line]
    -- An empty API response can occur while switching sources. A previously populated
    -- book is kept until the API supplies individual learned/unlearned entries again.
    if #ids == 0 and prior and next(prior.entries) then return end
    local entries = {}
    for _, id in ipairs(ids) do
        local info = call(trade.GetRecipeInfo, id)
        local learned = info and AL.Public(info.learned)
        local name = info and AL.Public(info.name)
        if type(learned) ~= "boolean" or type(name) ~= "string" or name == "" then return end
        if not AL.Public(info.isRecraft) then
            local categoryID = AL.Public(info.categoryID)
            local category = categoryID and call(trade.GetCategoryInfo, categoryID)
            local reagents, outputID
            if learned then reagents, outputID = readCraft(trade, id, prior and prior.entries[id]) end
            entries[id] = { id = id, name = name, learned = learned,
                icon = AL.Public(info.icon), category = category and AL.Public(category.name),
                difficulty = AL.Public(info.relativeDifficulty),
                reagents = reagents, outputID = outputID }
        end
    end
    char.recipes[line] = { at = AL.Now(), entries = entries }
    AL.recipeIndex = nil
    AL.revision = (AL.revision or 0) + 1
    local name = AL.Public(profession.professionName)
    if not name or name == "" then
        for _, owned in ipairs(char.professions) do
            if owned.id == line then name = owned.name; break end
        end
    end
    return true, AL.CaptureCraftCooldowns(line, name or "Profession", entries)
end

function AL.FindRecipes(query, selected)
    local results = {}
    for _, char in ipairs(selected and { selected } or AL.Characters()) do
        for _, profession in ipairs(char.professions or {}) do
            local book = char.recipes[profession.id]
            for _, recipe in pairs(book and book.entries or {}) do
                if recipe.learned and AL.Matches(recipe.name, query) then
                    results[#results + 1] = { char = char, profession = profession, recipe = recipe }
                end
            end
        end
    end
    table.sort(results, function(a, b)
        if a.recipe.name ~= b.recipe.name then return a.recipe.name < b.recipe.name end
        return AL.DisplayName(a.char) < AL.DisplayName(b.char)
    end)
    return results
end

local function recipeKey(name)
    return name and name:lower():gsub("^.-:%s+", ""):gsub("^enchant%s+", ""):gsub("[^%w\128-\255]", "")
end

local function indexRecipes()
    local index = {}
    for _, char in ipairs(AL.Characters()) do
        for line, book in pairs(char.recipes) do
            local byName = index[line] or {}
            index[line] = byName
            for id, recipe in pairs(book.entries) do
                local key = recipeKey(recipe.name)
                if key and key ~= "" then
                    local ids = byName[key] or {}
                    byName[key] = ids
                    ids[id] = true
                end
            end
        end
    end
    AL.recipeIndex = index
    return index
end

function AL.MissingRecipe(itemID)
    if not C_Item then return end
    local _, _, _, _, _, class, subclass = call(C_Item.GetItemInfoInstant, itemID)
    if class ~= recipeBookClass then return end
    local name = AL.ItemDetails(itemID)
    local spellName, spellID = call(C_Item.GetItemSpell, itemID)
    local line = recipeSubclass[subclass]
    local index = AL.recipeIndex or indexRecipes()
    local function candidates(profession)
        local names = index[profession] or {}
        return names[recipeKey(name) or ""] or names[recipeKey(spellName) or ""]
    end
    if not line then
        for profession in pairs(index) do
            if candidates(profession) then
                if line then return end
                line = profession
            end
        end
    end
    if not line then return end
    local names = candidates(line)
    local id
    local characters = AL.Characters()
    for _, char in ipairs(characters) do
        local book = char.recipes[line]
        if book and book.entries[spellID] then id = spellID; break end
    end
    if not id then
        if not names then return end
        id = next(names)
        if next(names, id) then return end
    end
    local results = {}
    for _, char in ipairs(characters) do
        local book = char.recipes[line]
        if char.professionIDs and char.professionIDs[line] and book then
            local recipe = book.entries[id]
            if not recipe or not recipe.learned then results[#results + 1] = char end
        end
    end
    return results
end
