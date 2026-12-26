-- Run with Lua 5.1 from the workspace root.
local objects, eventFrames, timers = {}, {}, {}
local cursorScreenY, leftDown = 0, false
function GetCursorPosition() return 0, cursorScreenY end
function IsMouseButtonDown(button) return button == "LeftButton" and leftDown end
local methods = {}
local function object(kind, parent)
    local frame = setmetatable({ kind = kind, parent = parent, shown = true, scripts = {}, events = {} }, { __index = methods })
    objects[#objects + 1] = frame
    return frame
end
local function noop() end
for _, name in ipairs({ "SetAllPoints", "SetFrameLevel", "SetFrameStrata",
    "SetScale", "SetMovable", "SetClampedToScreen", "EnableMouse", "EnableKeyboard", "EnableMouseWheel", "SetClipsChildren",
    "RegisterForDrag", "SetTextInsets", "SetAutoFocus",
    "SetJustifyV", "SetWordWrap", "SetAlpha", "SetTexCoord", "SetColorTexture",
    "SetVertexColor", "SetAtlas", "SetDesaturated", "SetMaxLetters", "SetCursorPosition", "SetStartPoint",
    "SetEndPoint", "SetThickness", "SetPortraitZoom", "SetFacing", "UpdateScrollChildRect" }) do
    methods[name] = noop
end
function methods:SetParent(parent) self.parent = parent end
function methods:GetObjectType() return self.kind end
function methods:GetFrameLevel() return 3 end
function methods:SetSize(w, h) assert(w >= 0 and h >= 0); self.w, self.h = w, h end
function methods:SetHeight(h) self.h = h end
function methods:SetWidth(w) self.w = w end
function methods:SetPoint(...) self.point = { ... } end
function methods:ClearAllPoints()
    self.point = nil
    if self.parent and self.parent.scrollChild == self then self.renderedOffset = 0 end
end
function methods:SetUnit() self.unitLoads = (self.unitLoads or 0) + 1 end
function methods:SetFont(file, height, flags)
    assert(type(file) == "string" and type(height) == "number")
    if self.kind == "EditBox" then
        assert(type(flags) == "string", "EditBox:SetFont requires a flags string")
    end
    self.font, self.fontSize = file, height
    return true
end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:GetTop() return 800 end
function methods:GetBottom() return self.bottom or 500 end
function methods:GetEffectiveScale() return .75 end
function methods:IsMouseOver() return self.mouseOver end
function methods:SetPropagateKeyboardInput(value) self.propagatesKeyboard = value end
function methods:SetJustifyH(value) self.justifyH = value end
function methods:SetTextColor(...) self.textColor = { ... } end
function methods:SetTexture(value) self.texture = value end
function methods:SetText(value)
    local changed = self.text ~= value
    self.text = value
    if changed and self.kind == "EditBox" and self.scripts.OnTextChanged then
        self.scripts.OnTextChanged(self, false)
    end
end
function methods:GetText() return self.text end
function methods:SetMultiLine(value) self.multiline = value end
function methods:SetHyperlinksEnabled(value) self.hyperlinks = value end
function methods:SetCountInvisibleLetters(value) self.countInvisible = value end
function methods:SetCursorPosition(position) self.cursor = position end
function methods:Insert(value)
    local pos = self.cursor
    self:SetText(self.text:sub(1, pos) .. value .. self.text:sub(pos + 1))
    self.cursor = pos + #value
end
function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:GetScript(name) return self.scripts[name] end
function methods:HookScript(name, fn)
    local previous = self.scripts[name]
    self.scripts[name] = function(...) if previous then previous(...) end; fn(...) end
end
function methods:RegisterEvent(event) self.events[event] = true end
function methods:SetScrollChild(child) self.scrollChild = child end
function methods:GetVerticalScrollRange() return math.max(0, self.scrollChild.h - self.h) end
function methods:GetVerticalScroll() return self.scroll or 0 end
function methods:SetVerticalScroll(value)
    if self.scroll == value then return end
    self.scroll = value
    self.scrollChild.renderedOffset = value
    if self.scripts.OnVerticalScroll then self.scripts.OnVerticalScroll(self, value) end
end
function methods:CreateTexture() return object("Texture", self) end
function methods:SetHighlightTexture() self.highlightTexture = self:CreateTexture() end
function methods:GetHighlightTexture() return self.highlightTexture end
function methods:CreateLine() return object("Line", self) end
function methods:CreateFontString() return object("FontString", self) end
function methods:IsShown() return self.shown end
function methods:SetShown(shown) self.shown = shown end
function methods:Show() self.shown = true end
function methods:Hide()
    self.shown = false
    self.focus = false
    self.hideCalls = (self.hideCalls or 0) + 1
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:HasFocus() return self.focus end
function methods:SetFocus() self.focus = true end
function methods:ClearFocus() self.focus = false end
function methods:RegisterForClicks(...) self.clicks = { ... } end
function methods:Click(mouse) self.scripts.OnClick(self, mouse or "LeftButton") end

function CreateFrame(kind, _, parent)
    local frame = object(kind, parent)
    eventFrames[#eventFrames + 1] = frame
    return frame
end
UIParent, Minimap = object("Frame"), object("Frame")
UIParent:SetSize(1280, 800); Minimap:SetSize(140, 140)
UISpecialFrames, SlashCmdList = {}, {}
SetPortraitTexture = noop
C_Texture = { GetAtlasInfo = function() return {} end }
CLASS_ICON_TCOORDS = { MAGE = { 0, 1, 0, 1 } }
RAID_CLASS_COLORS = { MAGE = { r = .4, g = .8, b = 1 } }
ITEM_QUALITY_COLORS = { [2] = { r = 0, g = 1, b = 0 } }

local postCall
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end }
GameTooltip = object("GameTooltip")
function GameTooltip:IsForbidden() return false end
function GameTooltip:SetOwner(owner) self.owner = owner end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:GetItem() return "", "item:" .. self.id end
function GameTooltip:GetProcessingTooltipInfo() return { append = false } end
function GameTooltip:AddLine(value) self.lines[#self.lines + 1] = value end
function GameTooltip:NumLines() return #self.lines end
function GameTooltip:RebuildFromTooltipInfo()
    self.lines = { "Native tooltip" }
    if self.scripts.OnTooltipCleared then self.scripts.OnTooltipCleared(self) end
    postCall(self, { id = self.id })
end
function GameTooltip:SetItemByID(id)
    self.id = id
    self:RebuildFromTooltipInfo()
    self:Show()
end
function GameTooltip:SetHyperlink(link) self:SetItemByID(tonumber(link:match("item:(%d+)"))) end

local down = {}
IsShiftKeyDown = function() return down.shift end
IsAltKeyDown = function() return down.alt end
IsControlKeyDown = function() return down.ctrl end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
function C_Timer.NewTicker(_, tick)
    return { tick = tick, Cancel = function(self) self.canceled = true end }
end
date = os.date
AUCTION_SOLD_MAIL_SUBJECT = "Auction successful: %s"
AUCTION_INVOICE_MAIL_SUBJECT = "Sale Pending: %s"
AUCTION_EXPIRED_MAIL_SUBJECT = "Auction expired: %s"
AUCTION_REMOVED_MAIL_SUBJECT = "Auction canceled: %1$s."
Enum = {
    BagIndex = { ReagentBag = 5, CharacterBankTab_1 = 6, AccountBankTab_1 = 15 },
    BankType = { Character = 0 }, TooltipDataType = { Item = 0 },
    TraitEdgeType = { SufficientForAvailability = 2, RequiredForAvailability = 3 },
}
local name, realm, clock = "Alpha", "First Realm", 10000
function GetServerTime() return clock end
function GetTime() return clock end
function UnitName() return name end
function GetRealmName() return realm end
function UnitClass() return "Mage", "MAGE" end
function UnitRace() return "Gnome", "Gnome" end
function UnitSex() return 2 end
function UnitLevel() return 26 end
function UnitXP() return 40 end
function UnitXPMax() return 100 end
function GetXPExhaustion() return 30 end
function GetMoney() return 123456 end
function GetRealZoneText() return "Elwynn Forest" end
function GetSubZoneText() return "Goldshire" end
function GetBindLocation() return "Goldshire" end
function UnitStat() return 30, 33 end
function UnitArmor() return 190, 200 end
function UnitHealthMax() return 420 end
function GetInventorySlotInfo() return 1, "empty-slot" end
function GetInventoryItemID() return 1 end
function GetInventoryItemLink() return "item:1" end
function GetInventoryItemQuality() return 2 end
function GetInventoryItemTexture() return 123 end
function GetInventoryItemDurability() return 30, 40 end
function GetProfessions() return 1 end
function GetProfessionInfo() return "Alchemy", 456, name == "Alpha" and 150 or 1, 225, nil, nil, 171 end
C_SkillInfo = { GetSkillLineInfoByID = function(id)
    if id == 129 then return { rank = 10, maxRank = 75, name = "First Aid" } end
end }
C_Item = {
    GetItemInfo = function(id) return id == 2 and "Recipe: Healing Potion" or "Linen Cloth", nil, 2 end,
    GetItemInfoInstant = function(id) return id, nil, nil, nil, 123, id == 2 and 9 or 0, id == 2 and 6 or 0 end,
    GetItemSpell = function(id) if id == 2 then return "Learn Recipe", 700 end end,
}
C_Spell = {
    GetSpellInfo = function(id) return { name = "Spell " .. id, iconID = 123 } end,
    GetSpellTexture = function() return 321 end,
}

local slots = { [0] = 4, [6] = 2, [15] = 2 }
local dish = { [0] = { [2] = 2 }, [6] = { [1] = 1 }, [15] = { [1] = 999 } }
local purchased = { 6 }
local partyBank = true
C_Container = {
    GetContainerNumSlots = function(id) return slots[id] or 0 end,
    GetContainerNumFreeSlots = function(id)
        local occupied = 0
        for _ in pairs(dish[id] or {}) do occupied = occupied + 1 end
        return (slots[id] or 0) - occupied
    end,
    GetContainerItemInfo = function(id, slot)
        local quantity = dish[id] and dish[id][slot]
        if quantity then return { itemID = 1, stackCount = quantity, hyperlink = "|Hitem:1|h[Linen Cloth]|h", quality = 2 } end
    end,
    GetItemCooldown = function() return 0, 0, 1 end,
}
C_Bank = {
    CanViewBank = function(id) return id == 0 and partyBank end,
    FetchPurchasedBankTabIDs = function() return purchased end,
    FetchNumPurchasedBankTabs = function() return #purchased end,
    FetchPurchasedBankTabData = function() return { { ID = 6, name = "Materials", icon = 123 } } end,
}
local recipesReady, linked = true, false
C_TradeSkillUI = {
    IsTradeSkillReady = function() return recipesReady end,
    IsTradeSkillLinked = function() return linked end,
    GetBaseProfessionInfo = function() return { professionID = 171 } end,
    GetAllRecipeIDs = function() return { 700, 701 } end,
    GetRecipeInfo = function(id)
        return { name = id == 700 and "Healing Potion" or "Mana Potion", learned = name == "Alpha" and id == 700,
            icon = 111, categoryID = 3 }
    end,
    GetCategoryInfo = function() return { name = "Potions" } end,
    GetRecipeSchematic = function() return { reagentSlotSchematics = {
        { quantityRequired = 2, required = true, reagents = { { itemID = 1 } } },
    } } end,
}
C_SpecializationInfo = { GetActiveSpecGroup = function() return 1 end,
    GetNumSpecGroups = function() return 2 end, GetCombatConfigIDForSpecGroup = function(index) return index end }
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 5 } } end,
    GetTreeNodes = function() return { 20, 21, 22 } end,
    GetGroupDisplayInfoByTreeID = function()
        return { { groupID = 1, displayName = "Arcane", orderIndex = 1, icon = 123 },
            { groupID = 2, displayName = "Fire", orderIndex = 2, icon = 124 } }
    end,
    GetNodeInfo = function(config, id)
        local group = id == 22 and 2 or 1
        return { ID = id, entryIDs = { id + 50 }, conditionIDs = id == 21 and { 9 } or {},
            posX = group * 1200, posY = id == 21 and 600 or 0, maxRanks = 5, activeRank = config - 1,
            ranksPurchased = config - 1, isVisible = true, groupIDs = { group },
            visibleEdges = id == 20 and { { type = 3, targetNode = 21 } } or {} }
    end,
    GetConditionInfo = function() return { spentAmountRequired = 5 } end,
    GetEntryInfo = function(_, id) return { definitionID = id } end,
    GetDefinitionInfo = function(id) return { spellID = id + 100 } end,
    GetTreeCurrencyInfo = function() return { { traitCurrencyID = 1, quantity = 2 } } end,
}

local function fire(event, ...)
    for _, frame in ipairs(eventFrames) do
        if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end
    end
end
local function runTimers()
    for step = 1, 30 do
        if #timers == 0 then return end
        local pending = timers
        timers = {}
        for _, fn in ipairs(pending) do fn() end
    end
    error("Timers did not settle")
end

local function boot()
    eventFrames = {}
    GameTooltip.scripts = {}
    local addon = {}
    for file in io.lines("AltRegistry/AltRegistry.toc") do
        if file:match("%.lua$") then assert(loadfile("AltRegistry/" .. file))("AltRegistry", addon) end
    end
    fire("ADDON_LOADED", "AltRegistry")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD", true, false)
    runTimers()
    return addon
end

local function dump(value)
    local kind = type(value)
    if kind == "number" or kind == "boolean" then return tostring(value) end
    if kind == "string" then return string.format("%q", value) end
    assert(kind == "table", "SavedVariables value of type " .. kind)
    local pieces = {}
    for k, v in pairs(value) do pieces[#pieces + 1] = "[" .. dump(k) .. "]=" .. dump(v) end
    return "{" .. table.concat(pieces, ",") .. "}"
end

local AL = boot()
local a = AL.me
assert(a.inventory.bags[1].slots[1] == nil)
assert(a.inventory.bags[1].slots[2].count == 2)
assert(a.inventory.size == 4 and a.inventory.free == 3)
assert(a.bank == nil and AL.ScanLabel(a.bank) == "Not scanned yet")
assert(a.professionIDs[129])
assert(a.hearthReadyAt == clock)
assert(a.talents.specs[2].trees[1].groups[1].nodes[1].rank == 1)
assert(a.talents.specs[1].trees[1].groups[2].title == "Fire")
assert(a.talents.specs[1].trees[1].groups[1].nodes[2].conditions[1] == "Requires 5 points spent")
fire("BANKFRAME_OPENED"); runTimers()
assert(a.bank.count == 1 and a.bank.bags[1].name == "Materials" and #a.bank.bags == 1)
local bank = a.bank
slots[6] = 0
fire("PLAYERBANKSLOTS_CHANGED"); runTimers()
assert(a.bank == bank)
slots[6] = 2
fire("BANKFRAME_CLOSED")
dish[6] = {}
fire("PLAYERBANKSLOTS_CHANGED"); runTimers()
assert(a.bank == bank)
dish[6] = { [1] = 1 }

fire("TRADE_SKILL_SHOW"); runTimers()
assert(a.recipes[171].entries[700].reagents[1].count == 2)
local book = a.recipes[171]
recipesReady = false
fire("TRADE_SKILL_LIST_UPDATE"); runTimers()
assert(a.recipes[171] == book)
recipesReady = true
linked = true
fire("TRADE_SKILL_LIST_UPDATE"); runTimers()
assert(a.recipes[171] == book)
linked = false
fire("TRADE_SKILL_CLOSE")

SlashCmdList.ALTREGISTRY("")
local UI = AL.UI
assert(UI.root:IsShown() and UI.page == "Roster")
UI.Select(a, "Overview")
UI.note:SetText("A note for Alpha")
UI.note.scripts.OnTextChanged(UI.note, true)
fire("TIME_PLAYED_MSG", 14326)
fire("PLAYER_LOGOUT")
assert(a.note == "A note for Alpha" and a.played == 14326)

AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
name, realm, clock = "Beta", "Other Realm", clock + 20
AL = boot()
local b = AL.me
a = AL.db.realms["First Realm"].Alpha
assert(a.note == "A note for Alpha" and a.bank.count == 1 and a.recipes[171].entries[700].learned)
assert(b.note == "" and not b.bank)
assert(AL.ItemRows(1, true) == 5 and AL.ItemRows(1, false) == 4)
local results = AL.FindItems("linen")
assert(#results == 3 and results[1].slot == 1 and results[1].location == "bank")
assert(#AL.FindRecipes("healing") == 1 and AL.FindRecipes("healing")[1].char == a)
assert(#AL.MissingRecipe(2) == 0)
fire("TRADE_SKILL_SHOW"); runTimers()
assert(#AL.MissingRecipe(2) == 1 and AL.MissingRecipe(2)[1] == b)
dish[6] = {}
fire("BANKFRAME_OPENED"); runTimers()
assert(b.bank.count == 0 and b.bank.bags[1].size == 2)
assert(AL.ScanLabel(b.bank):match("^Last scanned"))

local settings = AL.db.settings
local function tipHas(text)
    return table.concat(GameTooltip.lines, "\n"):find(text, 1, true) ~= nil
end
GameTooltip:SetItemByID(1)
assert(tipHas("Native tooltip") and tipHas("Total 5") and tipHas("1 bank"))
settings.includeBank = false
AL.RefreshTooltips(true)
assert(tipHas("Total 4") and not tipHas("bank"))
for _, key in ipairs({ { "Hold Shift", "shift" }, { "Hold Alt", "alt" }, { "Hold Ctrl", "ctrl" } }) do
    settings.modifier = key[1]
    AL.RefreshTooltips(true)
    assert(not tipHas("Alt Registry"))
    down[key[2]] = true
    fire("MODIFIER_STATE_CHANGED"); runTimers()
    assert(tipHas("Alt Registry"))
    down[key[2]] = false
    fire("MODIFIER_STATE_CHANGED"); runTimers()
    assert(not tipHas("Alt Registry"))
end
settings.itemTooltips = false
GameTooltip:SetItemByID(2)
assert(tipHas("Beta") and tipHas("Recipe not learned by"))
settings.recipeTooltips = false
AL.RefreshTooltips(true)
assert(not tipHas("Alt Registry"))
GameTooltip:Hide()

settings.minimap = false
AL.UpdateMinimap()
SlashCmdList.ALTREGISTRY("")
UI = AL.UI
assert(UI.root:IsShown())
local function clearSearch()
    for _, widget in ipairs(UI.groups.chrome) do
        if widget[1] == "LedgerSearch" then
            local edit = widget[2]
            assert(edit.clear:IsShown() and not edit.hint:IsShown())
            edit.clear:Click()
            assert(edit:GetText() == "" and not edit.clear:IsShown() and edit.hint:IsShown())
            return
        end
    end
    error("Search field missing")
end
UI.rosterQuery = "alpha"
UI.Render()
clearSearch()
assert(UI.rosterQuery == "")
for _, tab in ipairs({ "Overview", "Items", "Professions", "Gear", "Talents" }) do
    UI.Select(a, tab)
    if tab == "Overview" then assert(UI.note and not UI.note.clear) end
    UI.Select(b)
    assert(UI.tab == tab and UI.char == b)
end
UI.Select(a, "Items")
UI.items.all, UI.items.query = true, "linen"
UI.Render()
clearSearch()
assert(UI.items.query == "" and UI.items.all)
UI.Select(a, "Professions")
UI.professions.all, UI.professions.query = true, "healing"
UI.Render()
clearSearch()
assert(UI.professions.query == "" and UI.professions.all)
UI.page = "Settings"
UI.Render()

local function inside(frame, parent)
    while frame and frame.shown do
        if frame == parent then return true end
        frame = frame.parent
    end
    return false
end

local function findText(parent, label)
    for _, child in ipairs(objects) do
        if child.kind == "FontString" and child.text == label and inside(child, parent) then return child end
    end
end

-- The class dropdown uses the addon theme even when the stock menu API exists.
MenuUtil = { CreateContextMenu = function() error("Stock menu opened") end }
assert(findText(UI.root, "Roster")).parent:Click()
local classFilter = assert(findText(UI.root, "All classes  v")).parent
classFilter:Click()
local dropdown = assert(UI.dropdown)
local currentClass = assert(findText(dropdown, "All classes"))
assert(dropdown.skin.grain.texture == AL.media .. "Leather" and dropdown:GetWidth() == classFilter:GetWidth())
assert(currentClass.justifyH == "LEFT" and currentClass.textColor[1] == UI.gold[1])
dropdown.mouseOver = true
fire("GLOBAL_MOUSE_DOWN", "LeftButton")
assert(dropdown:IsShown())
dropdown.mouseOver = false
fire("GLOBAL_MOUSE_DOWN", "LeftButton")
assert(not dropdown:IsShown())
classFilter:Click()
classFilter:Click()
assert(not dropdown:IsShown())
classFilter.bottom = 20
classFilter:Click()
assert(dropdown.point[1] == "BOTTOMLEFT")
dropdown.scripts.OnKeyDown(dropdown, "ESCAPE")
assert(not dropdown.propagatesKeyboard)
dropdown.scripts.OnKeyUp(dropdown, "ESCAPE")
assert(not dropdown:IsShown())
classFilter:Click()
assert(dropdown.propagatesKeyboard)
assert(findText(dropdown, "Mage")).parent:Click()
assert(not dropdown:IsShown() and UI.classFilter == "MAGE")
assert(findText(UI.root, "Mage  v")).parent:Click()
assert(findText(dropdown, "All classes")).parent:Click()
assert(not dropdown:IsShown() and not UI.classFilter)
MenuUtil = nil

UI.items.all, UI.items.query = false, ""
local bag = a.inventory.bags[2]
bag.size = 2
UI.Select(a, "Items")
assert(not findText(UI.body, "Backpack") and not findText(UI.body, bag.name))
local bagRows = {}
for _, child in ipairs(objects) do
    if child.kind == "Button" and child.icon and inside(child, UI.body) and child.parent.parent.kind == "ScrollFrame" then
        local scroll = child.parent.parent
        if scroll.parent.point[2] == 0 then bagRows[#bagRows + 1] = -child.point[3] end
    end
end
table.sort(bagRows)
assert(#bagRows == 6 and bagRows[1] == 1 and bagRows[5] - bagRows[4] == 46)

for i = 1, 24 do
    local id = 800 + i
    a.recipes[171].entries[id] = { id = id, name = ("Recipe %02d"):format(i), learned = true }
end
UI.professions.query = ""
UI.Select(a, "Professions")
local row = assert(findText(UI.body, "Recipe 20")).parent
local scroll = row.parent.parent
scroll:SetVerticalScroll(500)
local click = row.scripts.OnClick
row:Click()
assert(UI.recipe == 820 and row.scripts.OnClick == click and scroll.scrollChild.renderedOffset == 500)
assert(findText(UI.body, "Recipe 20") and #UI.groups.recipeDetail > 0)
fire("PLAYER_MONEY"); runTimers()
assert(row.scripts.OnClick == click and scroll.scrollChild.renderedOffset == 500)
fire("SKILL_LINES_CHANGED"); runTimers()
scroll = assert(findText(UI.body, "Recipe 20")).parent.parent.parent
assert(scroll:GetVerticalScroll() == 500 and scroll.scrollChild.renderedOffset == 500)
assert(UI.recipe == 820)

local track
for _, entry in ipairs(UI.groups.body) do
    if entry[1] == "ScrollTrack" and entry[2].parent == scroll.parent then track = entry[2]; break end
end
assert(track and track.thumb:IsShown())
local function dragCursor(y)
    cursorScreenY = (track:GetTop() - y) * track:GetEffectiveScale()
end
leftDown = true
dragCursor(-track.thumb.point[3] + 4)
track.scripts.OnMouseDown(track, "LeftButton")
assert(scroll:GetVerticalScroll() == 500 and UI.scrollDrag == track)
dragCursor(track:GetHeight() + 20)
track.scripts.OnUpdate(track)
local bottom = scroll:GetVerticalScrollRange()
assert(scroll:GetVerticalScroll() == bottom and UI.scroll.recipeList == bottom)
fire("SKILL_LINES_CHANGED"); runTimers()
assert(UI.scrollRefresh and UI.scrollDrag == track)
dragCursor(-20)
track.scripts.OnUpdate(track)
assert(scroll:GetVerticalScroll() == 0 and UI.scroll.recipeList == 0)
leftDown = false
track.scripts.OnUpdate(track)
assert(not UI.scrollDrag and not UI.scrollRefresh)
scroll = assert(findText(UI.body, "Recipe 20")).parent.parent.parent
assert(scroll:GetVerticalScroll() == 0)
scroll.scripts.OnMouseWheel(scroll, -1)
assert(scroll:GetVerticalScroll() == 42)
for _, entry in ipairs(UI.groups.body) do
    if entry[1] == "ScrollTrack" and entry[2].parent == scroll.parent then track = entry[2]; break end
end
leftDown = true
dragCursor(track:GetHeight() - 6)
track.scripts.OnMouseDown(track, "LeftButton")
assert(scroll:GetVerticalScroll() == scroll:GetVerticalScrollRange())
leftDown = false
track.scripts.OnMouseUp(track, "LeftButton")
assert(not UI.scrollDrag)

UI.Select(b, "Gear")
local model = assert(UI.playerModel)
local loads, hides = model.unitLoads, model.hideCalls
fire("BAG_UPDATE_DELAYED"); runTimers()
fire("UNIT_STATS", "player"); runTimers()
fire("UPDATE_INVENTORY_DURABILITY"); runTimers()
assert(model:IsShown() and model.unitLoads == loads and model.hideCalls == hides)
fire("PLAYER_EQUIPMENT_CHANGED"); runTimers()
assert(model.unitLoads == loads + 1)
UI.Select(a, "Gear")
assert(not model:IsShown())

local function talentNode(id, x, y, spell)
    return { id = id, x = x, y = y, spell = spell, name = "Talent " .. spell,
        rank = 0, spent = 0, max = 5, options = {}, edges = {}, conditions = {} }
end
local holyGrid = {
    talentNode(105865, 9280, 21300, 14889), talentNode(110855, 6220, 2130, 14889),
    talentNode(105867, 5020, 2130, 14891), talentNode(105864, 5620, 2730, 14892),
    talentNode(105860, 6820, 3330, 14893), talentNode(105852, 6220, 5130, 14894),
    talentNode(105851, 5620, 5730, 14895),
}
local cleanHoly = AL.TalentDisplayNodes(holyGrid, {})
assert(#cleanHoly == #holyGrid - 1 and cleanHoly[1].id == 110855 and #holyGrid == 7)
assert(#AL.TalentDisplayNodes(holyGrid, { [105865] = true }) == #holyGrid)
holyGrid[1].spell = 14900
assert(#AL.TalentDisplayNodes(holyGrid, {}) == #holyGrid)

local surname = "One"
UnitNameUnmodified = function() return "Shared", surname end
local first = AL.Login()
surname = "Two"
local second = AL.Login()
assert(first ~= second and first.name == "Shared One" and second.name == "Shared Two")

GetRealmName = function() return "" end
GetNormalizedRealmName = function() return "" end
local playerGUID = "Player-0-first"
UnitGUID = function() return playerGUID end
local hiddenRealm = boot()
local firstHidden = assert(hiddenRealm.me, "A hidden realm must not prevent character registration")
assert(firstHidden.name == "Shared Two" and hiddenRealm.DisplayName(firstHidden) == "Shared Two")
assert(firstHidden.inventory.free == 3)
firstHidden.note = "Keep this across reload"
AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
hiddenRealm = boot()
assert(hiddenRealm.me.note == "Keep this across reload")
playerGUID = "Player-0-second"
assert(hiddenRealm.Login().note == "")
GetRealmName = function() return "Visible Realm" end
playerGUID = "Player-0-first"
local visibleRealm = hiddenRealm.Login()
assert(visibleRealm.note == "Keep this across reload" and visibleRealm.realm == "Visible Realm")
GetRealmName = function() return "" end
assert(hiddenRealm.Login() == visibleRealm)

do
    UnitNameUnmodified, UnitGUID = nil, nil
    GetRealmName = function() return realm end
    name, realm = "Mail Test", "Activity Realm"

    local unread, inboxTotal, incomplete = true, 0, false
    local mail = {}
    function HasNewMail() return unread end
    function GetInboxNumItems() return #mail, inboxTotal end
    function GetInboxHeaderInfo(index)
        local entry = mail[index]
        if not entry or (incomplete and index == 2) then return end
        return nil, nil, entry.sender, entry.subject, entry.money, entry.cod, entry.days, entry.attachments, entry.read
    end
    function GetInboxInvoiceInfo(index) return mail[index].invoice end
    function GetInboxItem(index, slot)
        if index == 2 and slot == 2 then return "Linen Cloth", 1, 123, 12 end
    end

    local requested, savedInstances = 0, {}
    function RequestRaidInfo() requested = requested + 1 end
    function GetNumSavedInstances() return #savedInstances end
    function GetSavedInstanceInfo(index)
        local instance = savedInstances[index]
        return instance.name, index, instance.remaining, 1, instance.locked, instance.extended, 0, instance.raid, 5, "Normal"
    end

    local cooldownData = { [17187] = 4500, [17559] = 3600, [9000] = 900, [9001] = 3600 }
    C_TradeSkillUI.GetAllRecipeIDs = function() return { 17187, 17559, 17560, 9000, 9001, 9002 } end
    C_TradeSkillUI.GetRecipeInfo = function(id)
        local names = { [17187] = "Transmute: Arcanite", [17559] = "Transmute: Air to Fire" }
        return { name = names[id] or ("Recipe " .. id), learned = true }
    end
    C_TradeSkillUI.GetRecipeCooldown = function(id)
        if id == 9001 then return cooldownData[id], false, 1, 2 end
        return cooldownData[id]
    end

    local activity = boot()
    local owner = activity.me
    assert(requested == 1 and owner.lockouts == nil)
    assert(owner.mail == nil and activity.ActivityMail(owner, clock).new)
    assert(not activity.CraftingActivity(owner, clock).at)

    fire("MAIL_SHOW")
    runTimers()
    assert(owner.mail == nil)
    fire("MAIL_INBOX_UPDATE")
    runTimers()
    assert(owner.mail and owner.mail.total == 0)
    mail = {
        { sender = "Auction House", subject = "Sale", money = 10567, days = 4, read = true, invoice = "seller" },
        { sender = "Auction House", subject = "Auction canceled: Linen Cloth.", attachments = 1, days = 4, read = true },
        { sender = "Fixture", subject = "Expiring letter", days = .01, read = false },
        { sender = "Fixture", subject = "Payment required", cod = 99, attachments = 1, days = 4, read = true },
    }
    inboxTotal = 5
    fire("MAIL_INBOX_UPDATE")
    runTimers()
    local inbox = owner.mail
    local summary = activity.ActivityMail(owner, clock)
    assert(inbox.total == 5 and summary.active == 4 and summary.unseen == 1 and summary.new)
    assert(summary.gold == 10567 and summary.saleGold == 10567 and summary.sales == 1)
    assert(summary.returned == 1 and summary.attachments == 1 and summary.cod == 1)
    assert(inbox.messages[2].items[1].count == 12 and summary.soon[1].subject == "Expiring letter")
    incomplete = true
    fire("MAIL_INBOX_UPDATE")
    runTimers()
    assert(owner.mail == inbox)
    fire("MAIL_CLOSED")
    mail, inboxTotal, unread = {}, 0, false
    fire("MAIL_INBOX_UPDATE")
    runTimers()
    assert(owner.mail == inbox)

    fire("UPDATE_INSTANCE_INFO")
    runTimers()
    assert(owner.lockouts and #owner.lockouts.entries == 0)
    savedInstances = {
        { name = "Molten Core", remaining = 9000, locked = true, raid = true },
        { name = "Stratholme", remaining = 2700, locked = true, raid = false },
        { name = "Old instance", remaining = 0, locked = false },
    }
    fire("UPDATE_INSTANCE_INFO")
    runTimers()
    local locks = activity.ActiveLockouts(owner, clock)
    assert(#locks == 2 and locks[1].name == "Stratholme" and locks[2].raid)
    assert(locks[1].resetAt == clock + 2700)

    fire("TRADE_SKILL_SHOW")
    runTimers()
    local crafts = activity.CraftingActivity(owner, clock)
    assert(#crafts.rows == 5 and crafts.ready == 2)
    local arcanite = owner.craftCooldowns[171].entries[17187]
    assert(arcanite.readyAt == clock + 4500)
    cooldownData[17187] = nil
    fire("TRADE_SKILL_LIST_UPDATE")
    runTimers()
    assert(owner.craftCooldowns[171].entries[17187] == arcanite)
    cooldownData[17187] = 7200
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17187)
    runTimers()
    assert(owner.craftCooldowns[171].entries[17187].readyAt == clock + 7200)
    fire("TRADE_SKILL_CLOSE")

    AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
    clock, name = clock + 5000, "New Alt"
    activity = boot()
    owner = activity.db.realms[realm]["Mail Test"]
    assert(activity.me.mail == nil and activity.me.lockouts == nil and not activity.me.craftCooldowns)
    assert(#activity.ActiveLockouts(owner, clock) == 1)
    assert(#activity.ActivityMail(owner, clock).soon == 0 and activity.ActivityMail(owner, clock).active == 3)
    crafts = activity.CraftingActivity(owner, clock)
    assert(crafts.ready == 4 and crafts.rows[5].entry.readyAt - clock == 2200)

    SlashCmdList.ALTREGISTRY("")
    local window = activity.UI
    assert(findText(window.root, "Activity")).parent:Click()
    assert(window.page == "Activity" and findText(window.body, "Not checked yet"))
    assert(findText(window.body, "Mail Test")).parent:Click()
    assert(window.activityChar == owner and window.char == activity.me)
    assert(findText(window.body, "Auction proceeds") and findText(window.body, "Molten Core"))
    assert(not findText(window.body, "Payment required"))
    assert(findText(window.body, "Transmute: Arcanite"))
    local ticker = assert(window.activityTicker)
    clock = clock + 2201
    ticker.tick()
    assert(findText(window.body, "Alchemy  ·  Ready"))
    assert(findText(window.root, "Roster")).parent:Click()
    assert(ticker.canceled and not window.activityTicker)
end

print("PASS: Activity mail, lockouts, crafting timers, reload, character changes and tab navigation.")

do
    local sendHook, readHook, outgoing, inbox = nil, nil, {}, {}
    local money, unread = 0, false
    local altSendGuid = "Player-100-00000001"
    local receiverGuid = "Player-100-00000002"
    name, realm = "Receiver Stone", "Delivery Realm"
    UnitGUID = function() return name == "Receiver Stone" and receiverGuid or altSendGuid end
    function hooksecurefunc(fn, callback)
        if fn == "SendMail" then sendHook = callback end
        if fn == "GetInboxText" then readHook = callback end
    end
    function SendMail(recipient, subject) sendHook(recipient, subject) end
    function GetInboxText(index)
        inbox[index].read = true
        readHook()
    end
    function GetSendMailItem(slot)
        local item = outgoing[slot]
        if item then return item.name, item.id, 123, item.count end
    end
    function GetSendMailMoney() return money end
    function GetInboxNumItems() return #inbox, #inbox end
    function GetInboxHeaderInfo(index)
        local message = inbox[index]
        return nil, nil, message.from, message.subject, message.money, 0, (message.expires - clock) / 86400,
            (message.items or message.firstLink) and 1 or 0, message.read, nil, nil, nil, nil,
            message.firstCount, message.firstLink
    end
    function GetInboxItem(index, slot)
        local item = inbox[index].items
        if item and slot == 3 then return item.name, item.id, 123, item.count end
    end
    function GetInboxInvoiceInfo(index)
        local message = inbox[index]
        if message.read then
            return message.invoice, message.saleItem, nil, message.bid, nil, 100, 1100, 0, 0, 7, 9
        end
    end
    function HasNewMail() return unread end
    function GetGameTime() return 23, 55 end

    local queryCount = 0
    C_AuctionHouse = {
        GetOwnedAuctions = function() queryCount = queryCount + 1 end,
        QueryOwnedAuctions = function() queryCount = queryCount + 1 end,
    }
    Enum.AuctionHouseNotification = { AuctionSold = 0, AuctionExpired = 1 }

    local cloth = { name = "Linen Cloth", id = 1, count = 9 }
    local oldLetter = { from = "Sender Stone", subject = "Craft materials", money = 1234, items = cloth,
        read = true, expires = clock + 86400 }
    inbox = { oldLetter }
    local activity = boot()
    fire("MAIL_SHOW")
    fire("MAIL_INBOX_UPDATE")
    assert(activity.me.mail.messages[1].items[1].count == 9)
    fire("MAIL_CLOSED")
    runTimers()

    clock, name = clock + 30, "Sender Stone"
    activity = boot()
    local sender = activity.me
    local receiver = activity.db.realms[realm][receiverGuid]
    outgoing, money = { [2] = cloth }, 1234

    SendMail("Receiver-Stone", "Rejected")
    fire("MAIL_FAILED")
    fire("MAIL_SEND_SUCCESS")
    assert(not sender.sentMail)
    SendMail("Someone Else", "External letter")
    fire("MAIL_SEND_SUCCESS")
    assert(not sender.sentMail)
    SendMail("Receiver-Stone", "Craft materials")
    outgoing, money = {}, 0
    fire("MAIL_SEND_SUCCESS")
    assert(#sender.sentMail == 1)
    assert(sender.sentMail[1].money == 1234 and sender.sentMail[1].items[1].count == 9)
    local delivery = activity.ActivityMail(receiver, clock)
    assert(#delivery.transfers == 1 and delivery.active == 1 and delivery.gold == 1234)
    assert(#activity.ActivityMail(receiver, clock + 86400).transfers == 0)

    fire("AUCTION_HOUSE_SHOW")
    fire("AUCTION_HOUSE_AUCTION_CREATED", 51)
    fire("OWNED_AUCTIONS_UPDATED")
    runTimers()
    assert(queryCount == 0 and not sender.auctions)
    sender.auctions = { entries = { [52] = { state = "active", name = "Old active listing", at = clock } }, notifications = {} }
    fire("AUCTION_HOUSE_CLOSED")
    fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", Enum.AuctionHouseNotification.AuctionSold,
        "|Hitem:1|h[Linen Cloth]|h", 51)
    fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", Enum.AuctionHouseNotification.AuctionSold, "Linen Cloth", 51)
    fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", Enum.AuctionHouseNotification.AuctionExpired, "Copper Ore")
    runTimers()
    assert(#activity.AuctionSaleAlerts(sender, clock) == 1)
    assert(#activity.AuctionSaleAlerts(sender, clock + 86400) == 0)
    assert(sender.auctions.entries[51].state == "sold" and #sender.auctions.notifications == 0)
    sender.pastAuctionMail = { { auction = "sale", auctionItem = "Legacy Sale", money = 456, at = clock - 900 } }
    SlashCmdList.ALTREGISTRY("")
    local window = activity.UI
    assert(findText(window.root, "Activity")).parent:Click()
    assert(findText(window.body, "Awaiting auction mail") and findText(window.body, "Linen Cloth"))
    assert(findText(window.body, "To Receiver Stone"))
    assert(not findText(window.body, "Old active listing") and not findText(window.body, "Legacy Sale"))

    clock = clock - clock % 60 + 20
    inbox = {
        { from = "Auction House", subject = "Sale Pending: Linen Cloth", money = 0,
            expires = clock + 850, invoice = "seller_temp_invoice", saleItem = "Linen Cloth", bid = 20000 },
        { from = "Auction House", subject = "Auction expired: Copper Ore", items = cloth, expires = clock + 4000 },
    }
    fire("MAIL_SHOW")
    fire("MAIL_INBOX_UPDATE")
    delivery = activity.ActivityMail(sender, clock)
    assert(delivery.gold == 0 and delivery.sales == 0 and delivery.pendingAuctions[1].settling and delivery.returned == 1)
    assert(delivery.nextPayout == clock + 850 and #activity.AuctionSaleAlerts(sender, clock) == 0)
    GetInboxText(1)
    runTimers()
    delivery = activity.ActivityMail(sender, clock)
    local payoutAt = clock - clock % 60 + 12 * 60
    assert(delivery.nextPayout == payoutAt)
    assert(delivery.pendingAuctions[1].payout == 19000 and delivery.pendingAuctions[1].salePrice == 20000)
    assert(findText(window.body, "Awaiting auction mail") and findText(window.body, "11m left"))
    fire("MAIL_CLOSED")
    AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
    clock = clock + 180
    activity = boot()
    sender = activity.me
    assert(activity.ActivityMail(sender, clock).nextPayout == payoutAt)
    assert(#activity.ActivityMail(sender, payoutAt + 200).pendingAuctions == 1)

    fire("MAIL_SHOW")
    inbox[1].subject, inbox[1].invoice, inbox[1].money = "Auction successful: Linen Cloth", "seller", 19000
    fire("MAIL_INBOX_UPDATE")
    assert(activity.ActivityMail(sender, clock).saleGold == 19000)
    table.remove(inbox, 1)
    fire("MAIL_INBOX_UPDATE")
    assert(#sender.pastAuctionMail == 1 and sender.pastAuctionMail[1].auctionItem == "Legacy Sale")
    assert(activity.ActivityMail(sender, clock).saleGold == 0)
    fire("MAIL_CLOSED")
    runTimers()

    AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
    clock, name, inbox = clock + 30, "Receiver Stone", { oldLetter }
    activity = boot()
    sender = activity.db.realms[realm][altSendGuid]
    receiver = activity.me
    assert(sender.auctions.entries[51].state == "sold")
    assert(activity.ActivityMail(sender, clock).saleGold == 0 and sender.pastAuctionMail[1].auctionItem == "Legacy Sale")
    fire("MAIL_SHOW")
    fire("MAIL_INBOX_UPDATE")
    assert(not sender.sentMail[1].seenAt)
    local expires = clock + 901
    inbox[2] = { from = "Sender Stone", subject = "Craft materials", money = 1234, items = cloth, expires = expires }
    fire("MAIL_INBOX_UPDATE")
    delivery = activity.ActivityMail(receiver, clock)
    assert(delivery.active == 2 and delivery.gold == 2468 and #delivery.transfers == 0)
    assert(sender.sentMail[1].seenAt == clock and sender.sentMail[1].expiresAt == expires)
    assert(delivery.soon[1].expiresAt == expires and delivery.soon[1].items[1].name == "Linen Cloth")
    SlashCmdList.ALTREGISTRY("")
    local window = activity.UI
    assert(findText(window.root, "Activity")).parent:Click()
    assert(not findText(window.body, "From Sender Stone"))
    assert(findText(window.body, "Expiring soon") and findText(window.body, "Craft materials"))
    assert(findText(window.body, "15m left"))
    inbox[3] = { from = "Sender Stone", subject = "Header attachment", expires = expires,
        firstCount = 3, firstLink = "|Hitem:1|h[Linen Cloth]|h" }
    fire("MAIL_INBOX_UPDATE")
    assert(receiver.mail.messages[3].items[1].count == 3 and receiver.mail.messages[3].items[1].id == 1)
    for _, child in ipairs(objects) do
        if child.kind == "FontString" and child.text == "Sender Stone" and inside(child, window.body)
            and child.parent.scripts.OnClick then
            child.parent:Click()
            break
        end
    end
    assert(window.activityChar == sender)
    assert(not findText(window.body, "Previous sales") and not findText(window.body, "Legacy Sale"))
    fire("MAIL_CLOSED")
    runTimers()
    clock = expires + 1
    assert(activity.ActivityMail(receiver, clock).active == 1)
end

print("PASS: compact mail, in-transit delivery and sale alerts, payout ETA, and expiry across reload.")
print("PASS: search, bags, recipe scrollbar dragging and wheel, Gear, Talents, character identity and tooltips.")

do
    -- Forever can return the login level and zero XP while logging out.
    AltRegistryDB, UnitGUID = nil, nil
    name, realm = "Flipside Moonshade", "Level Test"
    local level, xp, maximum, rested = 16, 75, 100, 12
    function UnitLevel() return level end
    function UnitXP() return xp end
    function UnitXPMax() return maximum end
    function GetXPExhaustion() return rested end
    local session = boot()
    local char = session.me
    assert(not session.UI.root and char.level == 16)
    for nextLevel = 17, 19 do
        fire("PLAYER_LEVEL_UP", tostring(nextLevel))
        assert(char.level == nextLevel, "Save the level before UnitLevel catches up")
        runTimers()
        assert(char.level == nextLevel and not char.xpMax, "Ignore previous-level XP")
        level, xp, maximum, rested = nextLevel, 42, 200, 18
        fire("UNIT_LEVEL", "player")
        fire("PLAYER_XP_UPDATE", "player")
        runTimers()
    end
    assert(not session.UI.root and char.xp == 42 and char.rested == 18)
    xp, maximum, rested = 0, 0, nil
    fire("PLAYER_XP_UPDATE", "player")
    runTimers()
    assert(char.xp == 42 and char.xpMax == 200 and char.rested == 18)
    level, clock = 16, clock + 60
    fire("BAG_UPDATE_DELAYED")
    fire("PLAYER_LOGOUT")
    timers = {} -- A new UI session discards outstanding callbacks.
    AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
    name, level, xp, maximum = "Other", 20, 13, 150
    session = boot()
    local saved = session.db.realms[realm]["Flipside Moonshade"]
    assert(saved.lastSeen == clock and saved.level == 19 and saved.xp == 42)
    assert(saved.xpMax == 200 and saved.rested == 18 and session.me.level == 20)
    SlashCmdList.ALTREGISTRY("")
    local row = assert(findText(session.UI.body, saved.name)).parent
    assert(findText(row, 19) and findText(row, "9%"))

    -- A missed level-up event can be recovered by a player unit update.
    level = 21
    fire("UNIT_LEVEL", "target")
    assert(session.me.level == 20)
    fire("UNIT_LEVEL", "player")
    assert(session.me.level == 21)
    -- The last level-up may happen before the next scheduled scan.
    fire("PLAYER_LEVEL_UP", 22)
    fire("PLAYER_LOGOUT")
    runTimers()
    assert(session.me.level == 22 and not session.me.xpMax)
end
print("PASS: background leveling, stale logout data, XP and offline roster after switching characters.")

do
    local insertHook
    ChatFrameUtil = { InsertLink = noop }
    function hooksecurefunc(target, method, callback)
        if target == ChatFrameUtil and method == "InsertLink" then insertHook = callback end
    end
    local potion = "|cnIQ2:|Hitem:118::::::::19|h[Healing Potion]|h|r"
    local cloth = "|cff00ff00|Hitem:1|h[Linen Cloth]|h|r"
    local getItem = C_Item.GetItemInfo
    function C_Item.GetItemInfo(id)
        if id == 118 then return "Healing Potion", potion, 2 end
        return getItem(id)
    end
    local getSchematic = C_TradeSkillUI.GetRecipeSchematic
    function C_TradeSkillUI.GetAllRecipeIDs() return { 700, 701 } end
    function C_TradeSkillUI.GetRecipeInfo(id)
        return { name = id == 700 and "Healing Potion" or "Enchant Boots", learned = true, icon = 111 }
    end
    function C_TradeSkillUI.GetRecipeSchematic(id)
        local data = getSchematic(id)
        if id == 700 then data.outputItemID = 118 end
        return data
    end
    name, realm = "Alpha", "First Realm"
    AltRegistryDB = { settings = { minimap = false } }
    local session = boot()
    local char = session.me
    char.note = "Private overview note"
    assert(AltRegistryDB.notes == "" and insertHook)
    fire("TRADE_SKILL_SHOW"); runTimers(); fire("TRADE_SKILL_CLOSE")
    local recipe = char.recipes[171].entries[700]
    assert(recipe.outputID == 118)
    local window = session.UI
    SlashCmdList.ALTREGISTRY("")
    local function openNotes()
        assert(findText(window.root, "Notes")).parent:Click()
        assert(window.page == "Notes" and window.notesEditor.multiline and window.notesEditor.hyperlinks)
        return window.notesEditor
    end
    local edit = openNotes()
    edit:SetFocus()
    edit:Insert("For my alt\nMake 2 today")
    assert(AltRegistryDB.notes == "For my alt\nMake 2 today" and findText(window.body, "Saved"))
    edit:SetCursorPosition(#"For my alt\nMake 2 ")
    down.shift = true
    insertHook("|Hitem:1|h[Linen Cloth]|h")
    local draft = "For my alt\nMake 2 " .. cloth .. "today"
    assert(AltRegistryDB.notes == draft and edit:GetText() == draft)
    edit.scripts.OnHyperlinkEnter(edit, "item:1")
    assert(GameTooltip:IsShown() and GameTooltip:GetOwner() == edit and GameTooltip.id == 1)
    edit.scripts.OnHyperlinkLeave(edit)
    assert(not GameTooltip:IsShown())
    edit:ClearFocus()
    insertHook(potion)
    assert(AltRegistryDB.notes == draft)
    down.shift = false
    assert(findText(window.root, "Friz Quadrata  v")).parent:Click()
    assert(findText(window.dropdown, "Arial Narrow")).parent:Click()
    assert(findText(window.root, "14  v")).parent:Click()
    assert(findText(window.dropdown, "18")).parent:Click()
    assert(edit.font:find("ARIALN", 1, true) and edit.fontSize == 18 and edit:GetText() == draft)
    local scroll = edit.parent.parent
    edit:SetFocus()
    edit:SetHeight(950)
    edit.scripts.OnSizeChanged(edit)
    edit.scripts.OnCursorChanged(edit, 0, -920, 1, 18)
    assert(scroll:GetVerticalScroll() > 0)
    edit.scripts.OnCursorChanged(edit, 0, 0, 1, 18)
    assert(scroll:GetVerticalScroll() == 0)
    window.Select(char, "Professions")
    assert(not window.notesEditor and not edit:HasFocus())
    local function addRecipe(label)
        local row = assert(findText(window.body, label)).parent
        assert(row.clicks[2] == "RightButtonUp")
        row:Click("RightButton")
        assert(findText(window.dropdown, "Add to Notes")).parent:Click()
        assert(window.tab == "Professions" and not window.dropdown:IsShown())
        assert(findText(window.root, "Added to Notes"))
    end
    addRecipe("Healing Potion")
    assert(AltRegistryDB.notes == draft .. "\n" .. potion)
    window.professions.query, window.professions.all = "healing", true
    recipe.outputID = nil -- pre-1.4 book
    window.Render()
    addRecipe("Healing Potion")
    assert(recipe.outputID == 118)
    local saved = draft .. "\n" .. potion .. "\n" .. potion
    assert(AltRegistryDB.notes == saved)
    -- An uncached profession output may have a valid ID and color but empty brackets.
    local emptyLink = "|cnIQ1:|Hitem:8949::::::::19:1488:::::::::|h[]|h|r"
    local elixirLink = emptyLink:gsub("%[%]", "[Elixir of Agility]")
    char.recipes[171].entries[11449] = { id = 11449, name = "Elixir of Agility", learned = true }
    function C_TradeSkillUI.GetRecipeItemLink(id) if id == 11449 then return emptyLink end end
    local cachedInfo = C_Item.GetItemInfo
    function C_Item.GetItemInfo(id)
        if id == 8949 then return "", emptyLink, 1 end
        return cachedInfo(id)
    end
    window.professions.query = "agility"
    window.Render()
    addRecipe("Elixir of Agility")
    assert(AltRegistryDB.notes == saved .. "\n" .. elixirLink, "Empty recipe link label")
    addRecipe("Elixir of Agility")
    assert(AltRegistryDB.notes == saved .. "\n" .. elixirLink .. "\n" .. elixirLink)
    edit = openNotes()
    saved = saved .. "\n" .. elixirLink .. "\n" .. elixirLink
    assert(edit:GetText() == saved)
    edit.scripts.OnHyperlinkEnter(edit, "item:8949::::::::19:1488:::::::::")
    assert(GameTooltip.id == 8949)
    window.Select(char, "Professions")
    window.professions.query = "enchant"
    window.Render()
    addRecipe("Enchant Boots")
    saved = saved .. "\n|cffffd080|Hspell:701|h[Enchant Boots]|h|r"
    assert(AltRegistryDB.notes == saved)
    window.Select(char, "Items")
    down.shift = true
    insertHook(potion)
    assert(AltRegistryDB.notes == saved)
    local bagButton
    for _, entry in ipairs(window.groups.body) do
        local button = entry[2]
        if button.altRegistryItem and button.altRegistryItem.id == 1 then bagButton = button end
    end
    assert(bagButton):Click()
    down.shift = false
    saved = saved .. "\n" .. cloth
    assert(AltRegistryDB.notes == saved)
    runTimers()
    fire("PLAYER_LOGOUT")
    AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
    name, realm = "Beta", "Other Realm"
    session = boot()
    window = session.UI
    SlashCmdList.ALTREGISTRY("")
    edit = openNotes()
    assert(edit:GetText() == saved and edit.fontSize == 18 and edit.font:find("ARIALN", 1, true))
    assert(session.me.note == "" and session.db.realms["First Realm"].Alpha.note == "Private overview note")
    -- A delayed item lookup must never restore a link deleted on another alt.
    local loaded, loadedLink = nil, potion
    Item = { CreateFromItemID = function()
        return { ContinueOnItemLoad = function(_, fn) loaded = fn end, GetItemLink = function() return loadedLink end }
    end }
    C_Item.GetItemInfo = noop
    window.Select(session.db.realms["First Realm"].Alpha, "Professions")
    window.professions.query = "healing"
    window.Render()
    addRecipe("Healing Potion")
    assert(AltRegistryDB.notes == saved .. "\n|Hitem:118|h[Healing Potion]|h")
    loaded()
    assert(AltRegistryDB.notes == saved .. "\n" .. potion)
    loadedLink = potion:gsub("%[Healing Potion%]", "[]")
    addRecipe("Healing Potion")
    loaded()
    assert(AltRegistryDB.notes == saved .. "\n" .. potion .. "\n" .. potion, "Keep the name on delayed loads")
    addRecipe("Healing Potion")
    edit = openNotes()
    edit:SetText("")
    loaded()
    assert(AltRegistryDB.notes == "")
    fire("PLAYER_LOGOUT")
    AltRegistryDB = assert(loadstring("return " .. dump(AltRegistryDB)))()
    name, realm = "Alpha", "First Realm"
    session = boot()
    assert(session.me.note == "Private overview note" and session.db.notes == "")
end
print("PASS: shared Notes, fonts, scrolling, links, recipe menus, autosave and deletion across realms.")
