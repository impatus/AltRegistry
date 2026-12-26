local _, AL = ...
local UI = AL.UI
local controls, views = {}, {}
UI.controls, UI.views = controls, views
local text, panel, button, icon = UI.Text, UI.Panel, UI.Button, UI.Icon
local gold, muted = UI.gold, UI.muted
local online = { .52, .91, .39 }
local icons = "Interface\\Icons\\"
local subheading = { .94, .81, .59 }
local function hint(parent, value, x, y, width)
    return text(parent, value, 13, x, y, width, 40, muted)
end

local function labelValue(parent, label, value, x, y, w)
    text(parent, label, 15, x, y, w * .4, 27)
    text(parent, value or "Unknown", 15, x + w * .4, y, w * .6, 27, gold, "RIGHT")
end

local function percent(value)
    return value and ("%d%%"):format(value) or "—"
end

local function characterLine(char)
    return ("Level %s  ·  %s %s"):format(char.level or "—", char.raceName or "", char.className or "")
end

local function professionSkill(profession)
    return ("%d / %d"):format(profession.skill, profession.max)
end

local function seen(char)
    return char == AL.me and "Online" or AL.Age(char.lastSeen)
end

local function professionTile(parent, x, y, w, profession, action, selected)
    local tile = button(parent, "", x, y, w, 53, action, selected)
    local badge = icon(tile, 7, 8, 37, profession.icon)
    local title = text(tile, profession.name, 13, 52, 5, w - 58, 20)
    title:SetWordWrap(false)
    text(tile, professionSkill(profession), 11, 52, 23, w - 60, 13, muted)
    UI.Bar(tile, 52, 38, w - 62, profession.skill, profession.max)
    return badge
end

local sortColumns = {
    { "Character", "name", 0, 229, function(c) return c.name:lower() end },
    { "Lvl", "level", 231, 44, function(c) return c.level end },
    { "Rested", "rested", 277, 69, function(c) return AL.Percent(c.rested, c.xpMax) end },
    { "Professions", nil, 348, 149 },
    { "Gold", "gold", 499, 110, function(c) return c.money end },
    { "Bags", "bags", 611, 56, function(c) return c.inventory and c.inventory.free end },
}

function controls.Roster(root, y)
    UI.Search(root, 16, y, 300, 31, UI.rosterQuery, "Search characters…", function(value)
        UI.rosterQuery = value
        UI.scroll.roster = 0
        UI.Refresh()
    end)
    button(root, (UI.classLabel or "All classes") .. "  v", 327, y, 172, 31, function(owner)
        local options = { { "All classes", function()
            UI.classLabel, UI.classFilter, UI.scroll.roster = nil, nil, 0
            UI.Render()
        end, not UI.classFilter } }
        local found = {}
        for _, char in ipairs(AL.Characters()) do
            local class, name = char.class, char.className
            if class and name and not found[class] then
                found[class] = true
                options[#options + 1] = { name, function()
                    UI.classFilter, UI.classLabel, UI.scroll.roster = class, name, 0
                    UI.Render()
                end, UI.classFilter == class }
            end
        end
        UI.Menu(owner, options)
    end)
end

function views.Roster(root, char)
    local height = root:GetHeight()
    local left = panel(root, 0, 0, 695, height)
    local right = panel(root, 705, 0, 267, height)
    local sort = UI.sort or "name"
    local sorter = sortColumns[1][5]
    for _, col in ipairs(sortColumns) do
        local label, key, x, w, getter = unpack(col, 1, 5)
        if key == sort then sorter = getter end
        if key then
            button(left, label .. (key == sort and (UI.desc and "  v" or "  ^") or ""), 7 + x, 8, w, 30, function()
                local same = sort == key
                UI.desc = same and not UI.desc or (not same and key ~= "name")
                UI.sort = key
                UI.scroll.roster = 0
                UI.Refresh()
            end, key == sort)
        else
            text(left, label, 13, 7 + x, 8, w, 30, gold, "CENTER")
        end
    end
    local list = {}
    local total = 0
    for _, row in ipairs(AL.Characters()) do
        if (not UI.classFilter or row.class == UI.classFilter) and
            AL.Matches(row.name .. " " .. row.realm, UI.rosterQuery) then
            list[#list + 1] = row
            total = total + (row.money or 0)
        end
    end
    table.sort(list, function(a, b)
        local leftValue, rightValue = sorter(a), sorter(b)
        if leftValue == rightValue then return a.name .. a.realm < b.name .. b.realm end
        if leftValue == nil then return false end
        if rightValue == nil then return true end
        if UI.desc then return leftValue > rightValue end
        return leftValue < rightValue
    end)
    local area, done = UI.Scroll(left, 7, 45, 682, height - 86, "roster")
    for i, row in ipairs(list) do
        local tile = button(area, "", 0, (i - 1) * 48, 668, 45, function() UI.Select(row, "Overview") end, row == char)
        local badge = icon(tile, 6, 5, 35)
        UI.ClassIcon(badge.icon, row)
        text(tile, AL.DisplayName(row), 15, 48, 2, 178, 20, UI.ClassColor(row)):SetWordWrap(false)
        local status = row == AL.me and "|cff89e969Online|r" or seen(row)
        text(tile, (row.zone or "Unknown") .. "  ·  " .. status, 11, 48, 23, 178, 17, muted):SetWordWrap(false)
        text(tile, row.level or "—", 14, 231, 0, 44, 44, nil, "CENTER")
        text(tile, percent(AL.Percent(row.rested, row.xpMax)), 13, 277, 0, 69, 44, nil, "CENTER")
        local primary = 0
        for _, profession in ipairs(row.professions or {}) do
            if profession.primary then
                primary = primary + 1
                local emblem = icon(tile, 382 + (primary - 1) * 38, 6, 33, profession.icon, profession.skill)
                UI.Hover(emblem, function(tip) tip:SetText(profession.name .. "  " .. professionSkill(profession)) end)
                emblem:SetScript("OnClick", function() UI.Select(row, "Overview") end)
            end
        end
        text(tile, AL.Money(row.money), 12, 499, 0, 110, 44, nil, "CENTER")
        text(tile, row.inventory and row.inventory.free or "—", 14, 611, 0, 56, 44, nil, "CENTER")
    end
    if #list == 0 then
        local message = AL.me and "No characters match your search." or "Waiting for the client to identify this character."
        hint(area, message, 12, 4, 420)
    end
    done(#list * 48)
    UI.Line(left, 8, height - 37, 678)
    text(left, ("%d %s"):format(#list, #list == 1 and "character" or "characters"), 13, 14, height - 34, 200, 28, muted)
    text(left, "Total  " .. AL.Money(total), 13, 255, height - 34, 417, 28, gold, "RIGHT")
    if not char then return end
    UI.Portrait(right, char, 14, 17, 70)
    text(right, AL.DisplayName(char), 17, 96, 13, 155, 49, UI.ClassColor(char))
    text(right, ("Level %s · %s"):format(char.level or "—", char.className or ""), 12, 96, 60, 157, 25, muted)
    UI.Line(right, 13, 103, 240)
    labelValue(right, "Zone", char.zone, 15, 118, 236)
    labelValue(right, "Last seen", seen(char), 15, 154, 236)
    UI.Line(right, 13, 197, 240)
    local y = 212
    for _, profession in ipairs(char.professions or {}) do
        if profession.primary then
            professionTile(right, 13, y, 240, profession, function()
                UI.Select(char, "Professions")
                UI.profession = profession.id
                UI.Refresh()
            end)
            y = y + 59
        end
    end
    button(right, "View Character", 13, height - 55, 241, 35, function() UI.Select(char, "Overview") end)
end

function views.Overview(root, char)
    if not char then return end
    local height = root:GetHeight()
    local left = panel(root, 0, 0, 411, height)
    local right = panel(root, 421, 0, 551, height)
    UI.Portrait(left, char, 20, 22, 118)
    text(left, AL.DisplayName(char), 23, 154, 32, 237, 57, UI.ClassColor(char))
    text(left, characterLine(char), 14, 154, 95, 235, 37, muted)
    UI.Line(left, 20, 163, 371)
    local function meter(label, x, y, value, maximum, color)
        text(left, label, 16, x, y, 190, 27)
        text(left, percent(AL.Percent(value, maximum)), 15, x + 231, y, 140, 27, gold, "RIGHT")
        UI.Bar(left, x, y + 32, 371, value or 0, maximum or 1, color)
        local counts = maximum and ("%s / %s XP"):format(value or 0, maximum) or "Unavailable"
        text(left, counts, 11, x, y + 47, 371, 18, muted, "RIGHT")
    end
    meter("Experience", 20, 183, char.xp, char.xpMax)
    meter("Rested XP", 20, 259, char.rested, char.xpMax, { .31, .63, .95 })
    UI.Line(left, 20, 345, 371)
    text(left, "Note", 16, 20, 362, 365, 25)
    UI.note = UI.Edit(left, 20, 399, 371, 42, char.note, "Saving for a Mount", function(value) char.note = value end, 250)

    local location = (char.subzone and char.subzone .. ", " or "") .. (char.zone or "Unknown")
    local hearth = char.home
    if hearth and char.hearthReadyAt then
        local remaining = char.hearthReadyAt - AL.Now()
        hearth = hearth .. "  ·  " .. (remaining > 0 and AL.Duration(remaining) or "|cff89e969Ready|r")
    end
    local inventory = char.inventory
    local rows = {
        { "Gold", AL.Money(char.money), "INV_Misc_Coin_01" },
        { "Played", AL.Duration(char.played and (char.played + (char == AL.me and AL.playedAt and math.max(0, AL.Now() - AL.playedAt) or 0))), "INV_Misc_PocketWatch_01" },
        { "Location", location, "INV_Misc_Map_01" },
        { "Hearthstone", hearth, "INV_Misc_Rune_01" },
        { "Durability", char.durability and percent(char.durability), "Trade_BlackSmithing" },
        { "Bags", inventory and (("%d free of %d"):format(inventory.free, inventory.size)), "INV_Misc_Bag_08" },
        { "Last seen", seen(char), "INV_Misc_PocketWatch_02" },
    }
    for i, row in ipairs(rows) do
        local y = 18 + (i - 1) * 63
        local badge = icon(right, 18, y + 5, 40, icons .. row[3])
        if i == 4 then UI.ItemHover(badge, { id = 6948 }) end
        text(right, row[1], 17, 70, y, 160, 50)
        text(right, row[2] or "Unknown", 15, 229, y, 298, 50, i == 7 and char == AL.me and online or gold, "RIGHT")
        if i < #rows then UI.Line(right, 18, y + 54, 510) end
    end
end

local function searchControls(kind, placeholder)
    return function(root, y)
        local state = UI[kind] or {}
        UI[kind] = state
        UI.noteMessage = text(root, "", 13, 530, y, 450, 31, gold, "RIGHT")
        UI.Search(root, 16, y, 308, 31, state.query, placeholder, function(value)
            state.query = value
            if kind == "items" then UI.itemTarget = nil end
            UI.scroll[kind .. "Results"] = 0
            if kind == "professions" then UI.scroll.recipeList = 0 end
            UI.Refresh()
        end)
        button(root, (state.all and "All alts" or "Selected character") .. "  v", 336, y, 180, 31, function(owner)
            UI.Menu(owner, {
                { "Selected character", function() state.all = false; UI.Render() end, not state.all },
                { "All alts", function() state.all = true; UI.Render() end, state.all },
            })
        end)
    end
end

controls.Items = searchControls("items", "Search items…")
controls.Professions = searchControls("professions", "Search recipes…")

local function renderContainerPanel(root, char, location, x)
    local snapshot = char[location]
    local width, height = 481, root:GetHeight()
    local side = panel(root, x, 0, width, height)
    local isBank = location == "bank"
    text(side, isBank and "Bank" or "Inventory", 22, 13, 7, 192, 32, gold)
    local status = AL.ScanLabel(snapshot)
    if snapshot and not isBank then status = ("%d free of %d  ·  %s"):format(snapshot.free, snapshot.size, status) end
    if snapshot and isBank and snapshot.count == 0 then status = "Empty  ·  " .. status end
    text(side, status, 12, 185, 9, 281, 27, muted, "RIGHT")
    UI.Line(side, 12, 44, 456)
    if not snapshot then
        local message = isBank and "Visit a banker on this character to record the bank." or "Log in on this character to record inventory."
        hint(side, message, 14, 52, 441)
        return
    end
    if #snapshot.bags == 0 then hint(side, "No bank tabs available.", 14, 52, 441); return end
    local area, done = UI.Scroll(side, 12, 54, 457, height - 66, location)
    local y, jump = 1, nil
    local target = UI.itemTarget
    local query = UI.items.query
    for _, bag in ipairs(snapshot.bags) do
        for slot = 1, bag.size do
            local item = bag.slots[slot]
            local row = y + math.floor((slot - 1) / 11) * 39
            local tile = UI.ItemIcon(area, ((slot - 1) % 11) * 40, row, 36, item)
            if item and query and query ~= "" and not (AL.Matches(AL.ItemName(item), query) or tostring(item.id) == query) then
                tile.icon:SetAlpha(.22)
                tile.corner:SetAlpha(.32)
            else
                tile.corner:SetAlpha(1)
            end
            if target and target.location == location and target.bag == bag.id and target.slot == slot then
                local color = UI.gold
                tile.skin.rim:SetColorTexture(color[1], color[2], color[3], 1)
                if target.jump then jump = math.max(0, row - 32) end
            end
        end
        if bag.size > 0 then y = y + math.ceil(bag.size / 11) * 39 + 7 end
    end
    done(y, jump)
    if jump then target.jump = false end
end

function views.Items(root, char)
    if not char then return end
    local query = UI.items.query
    if not UI.items.all or not query or query == "" then
        renderContainerPanel(root, char, "inventory", 0)
        renderContainerPanel(root, char, "bank", 491)
        return
    end
    local height = root:GetHeight()
    local surface = panel(root, 0, 0, 972, height)
    text(surface, "Item Search", 22, 14, 8, 440, 33, gold)
    UI.Line(surface, 14, 45, 944)
    local area, done = UI.Scroll(surface, 14, 55, 944, height - 68, "itemsResults")
    local results = AL.FindItems(query)
    for i, result in ipairs(results) do
        local tile = button(area, "", 0, (i - 1) * 41, 929, 38, function()
            if UI.NoteItemClick(result.item) then return end
            UI.items.all = false
            UI.Select(result.char, "Items")
            UI.itemTarget = { location = result.location, bag = result.bag, slot = result.slot, jump = true }
            UI.Refresh()
        end)
        local badge = UI.ItemIcon(tile, 4, 3, 32, result.item)
        badge:SetScript("OnClick", function() tile:Click() end)
        text(tile, result.name, 14, 45, 0, 379, 38):SetWordWrap(false)
        text(tile, AL.DisplayName(result.char), 14, 430, 0, 250, 38, UI.ClassColor(result.char))
        text(tile, result.location == "bank" and "Bank" or "Inventory", 13, 702, 0, 117, 38, muted)
        text(tile, "×" .. result.count, 14, 826, 0, 86, 38, gold, "RIGHT")
    end
    if #results == 0 then hint(area, "No matching items in recorded inventory or banks.", 6, 0, 550) end
    done(#results * 41)
end

local difficulty = { optimal = { 1, .65, .24 }, medium = { 1, .86, .35 },
    easy = { .53, .84, .34 }, trivial = { .64, .64, .64 } }

local function spellHover(frame, recipe)
    UI.Hover(frame, function(tip)
        if recipe.id and tip.SetSpellByID then tip:SetSpellByID(recipe.id) end
        if tip:NumLines() == 0 then tip:SetText(recipe.name) end
    end)
end

local function renderRecipeDetail(root, char, recipe)
    local height = root:GetHeight()
    local right = panel(root, 626, 0, 346, height)
    if not recipe then hint(right, "Select a learned recipe.", 14, 14, 308); return end
    local badge = icon(right, 13, 13, 65, recipe.icon)
    spellHover(badge, recipe)
    UI.RecipeMenu(badge, recipe)
    text(right, recipe.name, 19, 89, 10, 242, 68, gold)
    UI.Line(right, 13, 90, 319)
    text(right, "Reagents", 17, 13, 101, 318, 23, subheading)
    local area, done = UI.Scroll(right, 13, 134, 319, height - 180, "reagents")
    local y = 0
    for _, reagent in ipairs(recipe.reagents or {}) do
        for i, itemID in ipairs(reagent.items) do
            UI.ItemIcon(area, 0, y, 32, { id = itemID, count = 1 })
            local name = AL.ItemName({ id = itemID })
            local prefix = i == 1 and (reagent.count .. " × ") or "or "
            text(area, prefix .. name .. (reagent.optional and " (optional)" or ""), 13, 41, y, 262, 32)
            y = y + 37
        end
    end
    if y == 0 then hint(area, recipe.reagents and "No reagents required." or "Reagents unavailable.", 0, 0, 295) end
    done(y)
    UI.Line(right, 13, height - 41, 319)
    text(right, "Known by " .. AL.DisplayName(char), 13, 13, height - 39, 319, 34, muted)
end

local function showRecipeDetail(root, char, recipe)
    UI.Clear("recipeDetail")
    local group = UI.group
    UI.group = "recipeDetail"
    renderRecipeDetail(root, char, recipe)
    UI.group = group
end

local function renderRecipeSearch(root, query, selected)
    local height = root:GetHeight()
    local results = AL.FindRecipes(query, selected)
    local pane = panel(root, 0, 0, 972, height)
    text(pane, "Learned Recipes", 22, 14, 8, 900, 33, gold)
    UI.Line(pane, 14, 45, 944)
    local area, done = UI.Scroll(pane, 14, 55, 944, height - 68, "professionsResults")
    for i, result in ipairs(results) do
        local recipe, char = result.recipe, result.char
        local tile = button(area, "", 0, (i - 1) * 41, 929, 38, function()
            UI.professions.all, UI.professions.query = false, ""
            UI.Select(char, "Professions")
            UI.profession, UI.recipe = result.profession.id, recipe.id
            UI.recipeJump = true
            UI.Refresh()
        end)
        local badge = icon(tile, 4, 3, 32, recipe.icon)
        spellHover(badge, recipe)
        badge:SetScript("OnClick", function() tile:Click() end)
        UI.RecipeMenu(tile, recipe)
        UI.RecipeMenu(badge, recipe)
        text(tile, recipe.name, 14, 45, 0, 412, 38):SetWordWrap(false)
        text(tile, AL.DisplayName(char), 14, 467, 0, 254, 38, UI.ClassColor(char))
        text(tile, result.profession.name, 13, 726, 0, 185, 38, muted, "RIGHT")
    end
    if #results == 0 then hint(area, "No matching learned recipes in the recorded books.", 6, 0, 800) end
    done(#results * 41)
end

function views.Professions(root, char)
    if not char then return end
    local state = UI.professions
    if state.query and state.query ~= "" then
        renderRecipeSearch(root, state.query, not state.all and char or nil)
        return
    end
    local professions = char.professions or {}
    local height = root:GetHeight()
    local left = panel(root, 0, 0, 213, height)
    local middle = panel(root, 223, 0, 393, height)
    local selected
    for _, profession in ipairs(professions) do if profession.id == UI.profession then selected = profession; break end end
    selected = selected or professions[1]
    local professionList, finishProfessions = UI.Scroll(left, 8, 8, 196, height - 16, "professionList")
    local y = 0
    for _, group in ipairs({ "Primary", "Secondary" }) do
        text(professionList, group, 16, 1, y, 181, 23, gold)
        UI.Line(professionList, 0, y + 25, 181)
        y = y + 33
        local any = false
        for _, profession in ipairs(professions) do
            if profession.primary == (group == "Primary") then
                any = true
                professionTile(professionList, 0, y, 181, profession, function()
                    UI.profession, UI.recipe = profession.id, nil
                    UI.scroll.recipeList, UI.scroll.reagents = 0, 0
                    UI.Refresh()
                end, selected == profession)
                y = y + 58
            end
        end
        if not any then
            text(professionList, "None recorded", 12, 3, y, 177, 24, muted)
            y = y + 30
        end
        y = y + 10
    end
    finishProfessions(y)
    if not selected then
        hint(middle, "No professions recorded for this character.", 12, 12, 365)
        showRecipeDetail(root, char)
        return
    end
    local book = char.recipes[selected.id]
    local selectedRecipe = book and book.entries[UI.recipe]
    if selectedRecipe and not selectedRecipe.learned then selectedRecipe = nil end
    text(middle, selected.name, 19, 12, 7, 225, 30, gold)
    text(middle, AL.ScanLabel(book), 11, 210, 8, 168, 27, muted, "RIGHT")
    UI.Line(middle, 12, 41, 366)
    if not book then
        hint(middle, "Open this profession in-game to record its recipes.", 12, 49, 365)
        showRecipeDetail(root, char)
        return
    end
    local list = {}
    for _, recipe in pairs(book.entries) do
        if recipe.learned and AL.Matches(recipe.name, state.query) then list[#list + 1] = recipe end
    end
    table.sort(list, function(a, b)
        if (a.category or "") ~= (b.category or "") then return (a.category or "") < (b.category or "") end
        return a.name < b.name
    end)
    selectedRecipe = selectedRecipe or list[1]
    local area, done = UI.Scroll(middle, 12, 49, 370, height - 61, "recipeList")
    local category, jump, selectedTile
    y = 0
    for _, recipe in ipairs(list) do
        local group = recipe.category or "Recipes"
        if group ~= category then
            category = group
            text(area, group, 13, 3, y, 350, 24, subheading)
            UI.Line(area, 2, y + 22, 350)
            y = y + 25
        end
        local tile
        tile = button(area, "", 0, y, 354, 34, function()
            if tile == selectedTile then return end
            UI.profession, UI.recipe = selected.id, recipe.id
            UI.scroll.reagents = 0
            if selectedTile then UI.SelectButton(selectedTile, false) end
            UI.SelectButton(tile, true)
            selectedTile = tile
            showRecipeDetail(root, char, recipe)
        end, recipe == selectedRecipe)
        if recipe == selectedRecipe then selectedTile = tile end
        local emblem = icon(tile, 3, 3, 28, recipe.icon)
        spellHover(emblem, recipe)
        emblem:SetScript("OnClick", function() tile:Click() end)
        UI.RecipeMenu(tile, recipe)
        UI.RecipeMenu(emblem, recipe)
        text(tile, recipe.name, 13, 40, 0, 300, 34, difficulty[recipe.difficulty]):SetWordWrap(false)
        if UI.recipeJump and recipe == selectedRecipe then jump = math.max(0, y - 28) end
        y = y + 37
    end
    UI.recipeJump = nil
    if #list == 0 then hint(area, "No matching learned recipes.", 2, 0, 348) end
    done(y, jump)
    showRecipeDetail(root, char, selectedRecipe)
end

local function renderGearSlots(parent, char, slots, startX, startY, horizontal)
    for i, slot in ipairs(slots) do
        local key, label = slot[1], slot[2]
        local id, empty = AL.Call(GetInventorySlotInfo, key)
        if id and id > 0 then
            local item = char.gear and char.gear[key]
            local step = horizontal and 58 or 46
            local x = startX + (horizontal and (i - 1) * step or 0)
            local y = startY + (horizontal and 0 or (i - 1) * step)
            local badge = UI.ItemIcon(parent, x, y, horizontal and 48 or 41, item, empty)
            if not item then UI.Hover(badge, function(tip) tip:SetText(label) end) end
        end
    end
end

function views.Gear(root, char)
    if not char then return end
    local height = root:GetHeight()
    local left = panel(root, 0, 0, 620, height)
    local right = panel(root, 630, 0, 342, height)
    local stage = panel(left, 78, 13, 464, height - 84, "sunken")
    if char == AL.me then
        if not UI.DisplayPlayerModel(stage) then UI.Portrait(stage, char, 144, 102, 176) end
    else
        UI.Portrait(stage, char, 144, 78, 176)
        text(stage, AL.DisplayName(char), 21, 24, 277, 416, 31, UI.ClassColor(char), "CENTER")
        text(stage, characterLine(char), 13, 24, 310, 416, 23, muted, "CENTER")
    end
    renderGearSlots(left, char, AL.gearSlots.left, 18, 20)
    renderGearSlots(left, char, AL.gearSlots.right, 560, 20)
    renderGearSlots(left, char, AL.gearSlots.weapons, 228, height - 60, true)

    text(right, "Character Stats", 22, 15, 8, 312, 36, gold)
    UI.Line(right, 15, 48, 312)
    text(right, AL.DisplayName(char), 19, 15, 56, 312, 30, UI.ClassColor(char))
    text(right, characterLine(char), 13, 15, 88, 312, 24, muted)
    local stats = char.stats or {}
    local function statHeader(label, y)
        local bar = panel(right, 14, y, 314, 27, "selected")
        text(bar, label, 15, 9, 0, 294, 27, gold)
    end
    statHeader("Attributes", 127)
    for i, name in ipairs({ "Strength", "Agility", "Stamina", "Intellect", "Spirit" }) do
        local y = 158 + (i - 1) * 35
        labelValue(right, name, stats[i] or "—", 21, y, 298)
        UI.Line(right, 17, y + 31, 308)
    end
    statHeader("Defense", 340)
    labelValue(right, "Armor", stats.armor or "—", 21, 374, 298)
    labelValue(right, "Health", stats.health or "—", 21, 406, 298)
    labelValue(right, "Durability", percent(char.durability), 21, 438, 298)
end

function controls.Talents(root, y)
    local char = UI.char
    local talents = char and char.talents
    if not talents then return end
    local keys, spec = {}, UI.spec or talents.active
    for index in pairs(talents.specs) do keys[#keys + 1] = index end
    table.sort(keys)
    if not talents.specs[spec] then spec = keys[1] end
    local function specName(index)
        return (index == 1 and "Primary Spec" or index == 2 and "Secondary Spec" or ("Spec " .. index))
            .. (index == talents.active and "  ·  Active" or "")
    end
    if #keys > 1 then
        button(root, specName(spec) .. "  v", 16, y, 210, 31, function(owner)
            local options = {}
            for _, index in ipairs(keys) do
                options[#options + 1] = { specName(index), function() UI.spec = index; UI.Render() end, index == spec }
            end
            UI.Menu(owner, options)
        end)
    elseif spec then
        text(root, specName(spec), 14, 16, y, 210, 31, gold)
    end
    local snapshot = talents.specs[spec]
    if snapshot then
        local available = snapshot.available ~= nil and ("Available points  " .. snapshot.available .. "   ·   ") or ""
        text(root, available .. AL.ScanLabel(snapshot), 13, 511, y, 472, 31, muted, "RIGHT")
    end
end

local function talentTooltip(frame, node, requirements)
    UI.Hover(frame, function(tip)
        if node.spell and tip.SetSpellByID then tip:SetSpellByID(node.spell) end
        if tip:NumLines() == 0 then tip:SetText(node.name) end
        tip:AddLine(("Rank %d / %d"):format(node.rank, node.max), .98, .81, .49)
        if node.description and node.description ~= "" then tip:AddLine(node.description, 1, .91, .77, true) end
        for _, condition in ipairs(node.conditions or {}) do
            tip:AddLine(condition, .87, .72, .53, true)
        end
        for _, requirement in ipairs(requirements or {}) do
            local relation = requirement.alternative and "One path through " or "Requires "
            tip:AddLine(relation .. requirement.name, .87, .72, .53, true)
        end
        if #node.options > 1 then
            local names = {}
            for _, choice in ipairs(node.options) do names[#names + 1] = choice.name end
            tip:AddLine("Choices  " .. table.concat(names, " / "), .87, .72, .53, true)
        end
    end)
end

local function renderTalentGroup(root, group, x, width, index, requirements)
    local height = root:GetHeight()
    local pane = panel(root, x, 0, width, height)
    local nodes = AL.TalentDisplayNodes(group.nodes, requirements)
    local points = 0
    local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
    local columns, columnSeen, rows, rowSeen = {}, {}, {}, {}
    for _, node in ipairs(nodes) do
        points = points + (node.spent or node.rank)
        minX, maxX = math.min(minX, node.x), math.max(maxX, node.x)
        minY, maxY = math.min(minY, node.y), math.max(maxY, node.y)
        if not columnSeen[node.x] then columnSeen[node.x] = true; columns[#columns + 1] = node.x end
        if not rowSeen[node.y] then rowSeen[node.y] = true; rows[#rows + 1] = node.y end
    end
    table.sort(columns)
    table.sort(rows)
    local function smallestGap(positions)
        local gap = math.huge
        for i = 2, #positions do gap = math.min(gap, positions[i] - positions[i - 1]) end
        return gap
    end
    local space = width - 32
    local nativeY = smallestGap(rows)
    local cell = math.min(42, math.max(20, (space / math.max(1, #columns)) - 5))
    local xScale = math.min(76 / smallestGap(columns), (space - cell) / math.max(1, maxX - minX))
    local yScale = 49 / nativeY
    local trackHeight = 21 + (maxY - minY) * yScale + cell
    local offset = math.max(0, (space - ((maxX - minX) * xScale + cell)) / 2)
    local left = 12
    if group.icon then icon(pane, 9, 7, 28, group.icon); left = 45 end
    if group.atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(group.atlas) then
        local badge = icon(pane, 9, 7, 28)
        badge.icon:SetAtlas(group.atlas)
        badge.icon:SetTexCoord(0, 1, 0, 1)
        left = 45
    end
    text(pane, group.title or "Talents", 17, left, 5, width - left - 65, 34, gold)
    text(pane, tostring(points), 16, width - 63, 5, 47, 34, gold, "RIGHT")
    UI.Line(pane, 9, 42, width - 18)
    local area, done = UI.Scroll(pane, 9, 49, width - 18, height - 59, "talents" .. index)
    local positions = {}
    for _, node in ipairs(nodes) do
        positions[node.id] = { x = offset + (node.x - minX) * xScale, y = 9 + (node.y - minY) * yScale }
    end
    for _, node in ipairs(nodes) do
        local from = positions[node.id]
        for _, edge in ipairs(node.edges) do
            local to = positions[edge.target]
            if to then
                UI.Connection(area, from.x + cell / 2, from.y + cell / 2, to.x + cell / 2, to.y + cell / 2,
                    node.rank > 0)
            end
        end
    end
    for _, node in ipairs(nodes) do
        local point = positions[node.id]
        local tile = icon(area, point.x, point.y, cell, node.icon, node.rank .. "/" .. node.max, nil, node.rank == 0)
        if node.rank > 0 then
            local color = node.rank >= node.max and gold or online
            tile.corner:SetTextColor(unpack(color))
            tile.skin.rim:SetColorTexture(color[1], color[2], color[3], 1)
        end
        talentTooltip(tile, node, requirements[node.id])
    end
    done(trackHeight)
end

function views.Talents(root, char)
    if not char then return end
    local talents = char.talents
    local data = talents and talents.specs[UI.spec or talents.active]
    if not data and talents then
        local first = next(talents.specs)
        data = first and talents.specs[first]
    end
    if not data then
        local pane = panel(root, 0, 0, 972, root:GetHeight())
        hint(pane, "Not scanned yet. Talent data is recorded when this character's trees become available.", 15, 12, 928)
        return
    end
    local groups, requirements = {}, {}
    for _, tree in ipairs(data.trees) do
        for _, group in pairs(tree.groups) do
            groups[#groups + 1] = group
            for _, node in ipairs(group.nodes) do
                for _, edge in ipairs(node.edges) do
                    requirements[edge.target] = requirements[edge.target] or {}
                    table.insert(requirements[edge.target], { name = node.name, alternative = edge.alternative })
                end
            end
        end
    end
    table.sort(groups, function(a, b) return (a.order or a.nodes[1].x) < (b.order or b.nodes[1].x) end)
    local gap = 10
    local width = (972 - (#groups - 1) * gap) / #groups
    for i, group in ipairs(groups) do renderTalentGroup(root, group, (i - 1) * (width + gap), width, i, requirements) end
end

function views.Settings(root)
    local settings = AL.db.settings
    local page = panel(root, 0, 0, 972, root:GetHeight())
    text(page, "Settings", 24, 19, 12, 928, 40, gold)
    local function switch(label, key, y, detail)
        UI.Line(page, 19, y - 5, 931)
        text(page, label, 16, 23, y, 580, 39)
        if detail then text(page, detail, 13, 23, y + 37, 677, 36, muted) end
        button(page, settings[key] and "On" or "Off", 739, y + 3, 194, 34, function()
            settings[key] = not settings[key]
            if key == "minimap" then AL.UpdateMinimap() end
            if AL.RefreshTooltips then AL.RefreshTooltips(true) end
            UI.Refresh()
        end, settings[key])
    end
    switch("Item tooltips", "itemTooltips", 69, "Show how many of the item your characters have.")
    text(page, "Show item counts", 15, 23, 150, 600, 36)
    button(page, settings.modifier .. "  v", 739, 150, 194, 34, function(owner)
        local options = {}
        for _, option in ipairs({ "Always", "Hold Shift", "Hold Alt", "Hold Ctrl" }) do
            options[#options + 1] = { option, function()
                settings.modifier = option
                AL.RefreshTooltips(true)
                UI.Refresh()
            end, settings.modifier == option }
        end
        UI.Menu(owner, options)
    end)
    switch("Include Bank", "includeBank", 213, "Include recorded bank items in character rows and the total.")
    switch("Recipe tooltips", "recipeTooltips", 312, "Show characters whose recorded profession book lacks the recipe.")
    switch("Minimap button", "minimap", 411, "Open Alt Registry at any time with /altregistry.")
end
