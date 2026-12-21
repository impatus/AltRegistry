local _, AL = ...
local call = AL.Call
local bagEnum = Enum and Enum.BagIndex or {}
local keyringID = bagEnum.Keyring or -1

local bagIDs = {}
for id = 0, NUM_BAG_SLOTS or 4 do bagIDs[#bagIDs + 1] = id end
if bagEnum.ReagentBag then bagIDs[#bagIDs + 1] = bagEnum.ReagentBag end
bagIDs[#bagIDs + 1] = keyringID

local bankIDs = {}
for i = 1, 9 do
    local id = bagEnum["CharacterBankTab_" .. i]
    if id then bankIDs[#bankIDs + 1] = id end
end

local function containerLabel(id)
    if id == 0 then return "Backpack" end
    if id == keyringID then return "Keyring" end
    if id == bagEnum.ReagentBag then return "Reagent Bag" end
    return "Bag " .. id
end

local function readContainer(id, title, icon, isBank)
    local api = C_Container
    local size = call(api.GetContainerNumSlots, id)
    if type(size) ~= "number" or size < 0 then return end
    local bag = { id = id, size = size, name = title, icon = icon, slots = {} }
    if not isBank and id > 0 then
        local slot = call(api.ContainerIDToInventoryID, id)
        if slot then
            bag.link = call(GetInventoryItemLink, "player", slot)
            bag.icon = call(GetInventoryItemTexture, "player", slot)
        end
    end
    local free = 0
    for slot = 1, size do
        local ok, info = pcall(api.GetContainerItemInfo, id, slot)
        if not ok or (issecretvalue and issecretvalue(info)) then return end
        if info then
            local link = AL.Public(info.hyperlink)
            local itemID, count = AL.Public(info.itemID) or AL.ItemID(link), AL.Public(info.stackCount)
            if not itemID or not count then return end
            bag.slots[slot] = {
                id = itemID, count = count, link = link,
                icon = AL.Public(info.iconFileID), quality = AL.Public(info.quality),
            }
        else
            free = free + 1
        end
    end
    local expectedFree = call(api.GetContainerNumFreeSlots, id)
    if expectedFree and expectedFree ~= free then return end
    return bag, free
end

function AL.CaptureInventory()
    if not AL.me or not C_Container or (InCombatLockdown and InCombatLockdown()) then return end
    local snapshot = { bags = {}, free = 0, size = 0, at = AL.Now() }
    for _, id in ipairs(bagIDs) do
        local bag, free = readContainer(id, containerLabel(id))
        if not bag or (id == 0 and bag.size == 0) then return end
        if bag.size > 0 or (id > 0 and id <= (NUM_BAG_SLOTS or 4)) then
            snapshot.bags[#snapshot.bags + 1] = bag
            if id ~= keyringID then
                snapshot.free = snapshot.free + free
                snapshot.size = snapshot.size + bag.size
            end
        end
    end
    AL.me.inventory = snapshot
    return true
end

function AL.CaptureBank()
    if not AL.me or not AL.bankOpen or not C_Container or (InCombatLockdown and InCombatLockdown()) then return end
    local bankType = Enum and Enum.BankType and Enum.BankType.Character
    if bankType == nil then return end
    if C_Bank and C_Bank.CanViewBank and call(C_Bank.CanViewBank, bankType) ~= true then return end

    local ids = call(C_Bank and C_Bank.FetchPurchasedBankTabIDs, bankType)
    local purchased = call(C_Bank and C_Bank.FetchNumPurchasedBankTabs, bankType)
    local records = call(C_Bank and C_Bank.FetchPurchasedBankTabData, bankType)
    local tabs, allowed = {}, {}
    for _, id in ipairs(bankIDs) do allowed[id] = true end
    for _, tab in ipairs(records or {}) do tabs[tab.ID or tab.id or tab.tabID or 0] = tab end
    if type(ids) ~= "table" then ids = bankIDs end
    if #ids == 0 and purchased ~= 0 then return end
    local snapshot = { bags = {}, count = 0, at = AL.Now() }
    for order, id in ipairs(ids) do
        if not allowed[id] then return end
        local tab = tabs[id] or (records and records[order]) or {}
        local bag = readContainer(id, AL.Public(tab.name) or ("Bank Tab " .. order), AL.Public(tab.icon), true)
        if not bag then return end
        if bag.size > 0 then
            snapshot.bags[#snapshot.bags + 1] = bag
            for _, item in pairs(bag.slots) do snapshot.count = snapshot.count + item.count end
        elseif ids ~= bankIDs then
            return
        end
    end
    if ids == bankIDs and #snapshot.bags == 0 and purchased ~= 0 then return end
    if purchased and purchased ~= #snapshot.bags then return end
    AL.me.bank = snapshot
    return true
end

AL.gearSlots = {
    left = { {"HeadSlot", "Head"}, {"NeckSlot", "Neck"}, {"ShoulderSlot", "Shoulder"}, {"BackSlot", "Back"},
        {"ChestSlot", "Chest"}, {"ShirtSlot", "Shirt"}, {"TabardSlot", "Tabard"}, {"WristSlot", "Wrist"} },
    right = { {"HandsSlot", "Hands"}, {"WaistSlot", "Waist"}, {"LegsSlot", "Legs"}, {"FeetSlot", "Feet"},
        {"Finger0Slot", "Ring 1"}, {"Finger1Slot", "Ring 2"}, {"Trinket0Slot", "Trinket 1"}, {"Trinket1Slot", "Trinket 2"} },
    weapons = { {"MainHandSlot", "Main Hand"}, {"SecondaryHandSlot", "Off Hand"}, {"RangedSlot", "Ranged / Relic"} },
}

function AL.CaptureGear()
    if not AL.me or (InCombatLockdown and InCombatLockdown()) then return end
    local gear, stats, current, maximum = {}, {}, 0, 0
    for _, column in pairs(AL.gearSlots) do
        for _, entry in ipairs(column) do
            local slot = call(GetInventorySlotInfo, entry[1])
            if slot and slot > 0 then
                local id = call(GetInventoryItemID, "player", slot)
                if id then
                    local durability, maxDurability = call(GetInventoryItemDurability, slot)
                    gear[entry[1]] = {
                        id = id, count = 1, link = call(GetInventoryItemLink, "player", slot),
                        icon = call(GetInventoryItemTexture, "player", slot),
                        quality = call(GetInventoryItemQuality, "player", slot),
                        durability = durability, maxDurability = maxDurability,
                    }
                    current, maximum = current + (durability or 0), maximum + (maxDurability or 0)
                end
            end
        end
    end
    for i = 1, 5 do
        local base, effective = call(UnitStat, "player", i)
        stats[i] = effective or base
    end
    local base, effective = call(UnitArmor, "player")
    stats.armor = effective or base
    stats.health = call(UnitHealthMax, "player")
    if not stats[1] or stats[1] <= 0 then return end
    AL.me.gear, AL.me.stats = gear, stats
    AL.me.durability = AL.Percent(current, maximum)
end

-- PLAYER_LEVEL_UP can arrive before UnitLevel and the XP bar catch up.
function AL.RecordLevel(level)
    local char = AL.me
    if not char or type(level) ~= "number" or level <= 0 or level < (char.level or 0) then return false end
    if level ~= char.level then
        char.level = level
        char.xp, char.xpMax, char.rested = nil, nil, nil
    end
    return true
end

function AL.CaptureProgress()
    if not AL.RecordLevel(call(UnitLevel, "player")) then return end
    local xp, maximum = call(UnitXP, "player"), call(UnitXPMax, "player")
    if not xp or not maximum or maximum <= 0 or xp < 0 or xp > maximum then return end
    AL.me.xp, AL.me.xpMax, AL.me.rested = xp, maximum, call(GetXPExhaustion) or 0
end

function AL.CaptureOverview(moneyEvent)
    local char = AL.me
    if not char then return end
    local className, class = call(UnitClass, "player")
    local raceName, race = call(UnitRace, "player")
    char.className, char.class = className or char.className, class or char.class
    char.raceName, char.race = raceName or char.raceName, race or char.race
    char.sex = call(UnitSex, "player") or char.sex
    AL.CaptureProgress()
    local copper = call(GetMoney)
    if copper and (copper > 0 or moneyEvent or not char.money) then char.money = copper end
    local zone, subzone = call(GetRealZoneText), call(GetSubZoneText)
    if zone and zone ~= "" then
        char.zone = zone
        char.subzone = subzone ~= "" and subzone ~= zone and subzone or nil
    end
    local home = call(GetBindLocation)
    if home and home ~= "" then char.home = home end
    char.lastSeen = AL.Now()
    local cooldown = C_Container and C_Container.GetItemCooldown
    if cooldown and GetTime then
        local start, duration, enabled = call(cooldown, 6948)
        if start and duration and (enabled == true or enabled == 1) then
            char.hearthReadyAt = AL.Now() + math.max(0, start + duration - GetTime())
        end
    end
end
