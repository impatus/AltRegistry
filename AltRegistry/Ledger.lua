local _, AL = ...

AL.media = "Interface\\AddOns\\AltRegistry\\Media\\"

local defaults = { itemTooltips = true, modifier = "Always", includeBank = true, recipeTooltips = true, minimap = true }

function AL.Public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function publicResults(success, ...)
    if not success then return end
    local values = {}
    for i = 1, select("#", ...) do values[i] = AL.Public((select(i, ...))) end
    return unpack(values, 1, select("#", ...))
end

function AL.Call(fn, ...)
    if type(fn) == "function" then return publicResults(pcall(fn, ...)) end
end

function AL.Now()
    return (GetServerTime and GetServerTime()) or time()
end

function AL.Init()
    AltRegistryDB = AltRegistryDB or {}
    local db = AltRegistryDB
    db.notes = db.notes or ""
    db.realms = db.realms or {}
    db.settings = db.settings or {}
    for key, value in pairs(defaults) do
        if db.settings[key] == nil then db.settings[key] = value end
    end
    AL.db = db
    AL.itemCounts = {}
end

function AL.Login()
    local name, surname = AL.Call(UnitNameUnmodified, "player")
    if not name or name == "" or name == UNKNOWNOBJECT then
        name, surname = AL.Call(UnitFullName, "player")
    end
    if not name or name == "" or name == UNKNOWNOBJECT then
        name, surname = AL.Call(UnitName, "player")
    end
    if not name or name == "" or name == UNKNOWNOBJECT then return end
    -- Forever reports the player's surname in the second name result.
    if surname and surname ~= "" and not name:find(" ", 1, true) then name = name .. " " .. surname end

    local realm = AL.Call(GetRealmName)
    if not realm or realm == "" then realm = AL.Call(GetNormalizedRealmName) end
    realm = realm or ""

    -- Forever may withhold the realm. The full player GUID identifies the
    -- record even then, and can associate it with a realm if one is supplied later.
    local guid = AL.Call(UnitGUID, "player")
    if type(guid) ~= "string" or guid == "" then guid = nil end
    local key = guid or name
    local realms = AL.db.realms
    local characters = realms[realm] or {}
    local record = characters[key]

    if not record and guid then
        for savedRealm, savedCharacters in pairs(realms) do
            if savedCharacters[guid] then
                record = savedCharacters[guid]
                if realm == "" then
                    realm, characters = savedRealm, savedCharacters
                else
                    savedCharacters[guid] = nil
                end
                break
            end
        end
        if not record then
            record = characters[name]
            characters[name] = nil
        end
    end

    realms[realm] = characters
    AL.me = record or { note = "", recipes = {} }
    AL.me.name, AL.me.realm = name, realm
    AL.me.guid = guid or AL.me.guid
    AL.me.recipes = AL.me.recipes or {}
    characters[key] = AL.me
    return AL.me
end

function AL.Characters()
    local result = {}
    for _, chars in pairs(AL.db.realms) do
        for _, char in pairs(chars) do result[#result + 1] = char end
    end
    table.sort(result, function(a, b)
        if a.name == b.name then return a.realm < b.realm end
        return a.name < b.name
    end)
    return result
end

function AL.DisplayName(char)
    if AL.me and char.realm ~= "" and char.realm ~= AL.me.realm then return char.name .. " - " .. char.realm end
    return char.name
end

function AL.Matches(text, query)
    return (text or ""):lower():find((query or ""):lower(), 1, true) ~= nil
end

function AL.ItemID(link)
    if type(AL.Public(link)) == "string" then return tonumber(link:match("item:(%d+)")) end
end

function AL.ItemDetails(id)
    local name, _, quality = AL.Call(C_Item and C_Item.GetItemInfo, id)
    local _, _, _, _, icon = AL.Call(C_Item and C_Item.GetItemInfoInstant, id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then
        AL.pendingItems = AL.pendingItems or {}
        if not AL.pendingItems[id] then
            AL.pendingItems[id] = true
            AL.Call(C_Item.RequestLoadItemDataByID, id)
        end
    end
    return name, icon, quality
end

function AL.ItemName(item)
    return item.name or (item.link and item.link:match("%[(.-)%]")) or AL.ItemDetails(item.id) or ("Item " .. item.id)
end

function AL.ForItems(char, visit)
    for _, location in ipairs({ "inventory", "bank" }) do
        local snapshot = char[location]
        for _, bag in ipairs(snapshot and snapshot.bags or {}) do
            for slot = 1, bag.size do
                local item = bag.slots[slot]
                if item then visit(item, location, bag, slot) end
            end
        end
    end
end

function AL.IndexItems()
    AL.itemCounts = {}
    for _, char in ipairs(AL.Characters()) do
        AL.ForItems(char, function(item, location)
            local owners = AL.itemCounts[item.id] or {}
            AL.itemCounts[item.id] = owners
            local count = owners[#owners]
            if not count or count.char ~= char then
                count = { char = char, inventory = 0, bank = 0 }
                owners[#owners + 1] = count
            end
            count[location] = count[location] + item.count
        end)
    end
    AL.revision = (AL.revision or 0) + 1
end

function AL.ItemRows(id, includeBank)
    local total, rows = 0, {}
    for _, count in ipairs(AL.itemCounts[id] or {}) do
        local bank = includeBank and count.bank or 0
        local sum = count.inventory + bank
        if sum > 0 then
            rows[#rows + 1] = { char = count.char, inventory = count.inventory, bank = bank }
            total = total + sum
        end
    end
    return total, rows
end

function AL.FindItems(query)
    local results = {}
    for _, char in ipairs(AL.Characters()) do
        local byLocation = { bank = {}, inventory = {} }
        AL.ForItems(char, function(item, location, bag, slot)
            local name = AL.ItemName(item)
            if AL.Matches(name, query) or tostring(item.id) == query then
                local result = byLocation[location][item.id]
                if not result then
                    result = { char = char, item = item, name = name, location = location, bag = bag.id, slot = slot, count = 0 }
                    byLocation[location][item.id] = result
                    results[#results + 1] = result
                end
                result.count = result.count + item.count
            end
        end)
    end
    table.sort(results, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        local left, right = AL.DisplayName(a.char), AL.DisplayName(b.char)
        if left ~= right then return left < right end
        if a.location ~= b.location then return a.location < b.location end
        return a.item.id < b.item.id
    end)
    return results
end

function AL.Duration(seconds)
    if not seconds then return "Unknown" end
    seconds = math.max(0, seconds)
    if seconds < 60 then return math.floor(seconds) .. "s" end
    if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
    if seconds < 86400 then return ("%dh %dm"):format(math.floor(seconds / 3600), math.floor(seconds / 60) % 60) end
    return ("%dd %dh"):format(math.floor(seconds / 86400), math.floor(seconds / 3600) % 24)
end

function AL.Age(stamp)
    return stamp and (AL.Duration(AL.Now() - stamp) .. " ago") or "Unknown"
end

function AL.ScanLabel(snapshot)
    return snapshot and ("Last scanned " .. AL.Age(snapshot.at)) or "Not scanned yet"
end

function AL.Money(amount)
    if not amount then return "Unknown" end
    return ("|cffffcb60%dg|r |cffe4ded7%02ds|r |cffe19a65%02dc|r"):format(math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100)
end

function AL.Percent(value, maximum)
    if not value or not maximum or maximum <= 0 then return nil end
    return math.floor(100 * value / maximum + .5)
end
