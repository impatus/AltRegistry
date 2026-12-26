local addonName, AL = ...
local UI = AL.UI
local events = CreateFrame("Frame")
local handlers, pending = {}, {}
local optionChangeQueued, recipeGeneration, bankGeneration = false, 0, 0
local lastLockoutRequest

local function requestLockouts()
    local now = AL.Now()
    if not lastLockoutRequest or now - lastLockoutRequest >= 5 then
        lastLockoutRequest = now
        AL.Call(RequestRaidInfo)
    end
end

local function refresh(view)
    if UI.ActiveView() ~= view then return end
    if view == "Talents" then
        UI.Render()
    else
        UI.Refresh()
    end
end

local function flush()
    if not next(pending) then return end
    local work = pending
    pending = {}
    local newCharacter = not AL.me and AL.Login()
    if newCharacter then AL.IndexItems() end
    if not AL.me then return end
    if work.overview then AL.CaptureOverview(work.money) end
    local itemsChanged = work.inventory and AL.CaptureInventory()
    if work.bank and AL.CaptureBank() then itemsChanged = true end
    if work.professions then AL.CaptureProfessions() end
    if work.gear then AL.CaptureGear() end
    if work.talents then AL.CaptureTalents() end
    if work.mailNotice then AL.CaptureMailNotice() end
    if work.mailRetry and AL.CaptureMail() then work.activity = true end
    if work.model and UI.playerModel then UI.playerModel.needsUnit = true end
    if itemsChanged then AL.IndexItems(); AL.RefreshTooltips(true) end
    if newCharacter then
        UI.char = UI.char or newCharacter
        UI.Render()
        return
    end
    local changed = {
        Roster = work.overview or itemsChanged or work.professions,
        Overview = work.overview or itemsChanged or work.gear,
        Items = itemsChanged or work.itemInfo,
        Professions = work.professions or work.itemInfo,
        Gear = work.gear or work.model or work.itemInfo,
        Talents = work.talents,
        Activity = work.activity or work.mailNotice or work.professions or work.overview or work.itemInfo,
    }
    local view = UI.ActiveView()
    if changed[view] then refresh(view) end
end

local function schedule(...)
    if not next(pending) then C_Timer.After(.12, flush) end
    for i = 1, select("#", ...) do pending[(select(i, ...))] = true end
end

local function scanRecipes()
    recipeGeneration = recipeGeneration + 1
    local generation = recipeGeneration
    local function attempt(number)
        if generation ~= recipeGeneration or not AL.tradeOpen then return end
        AL.CaptureProfessions()
        local captured, cooldowns = AL.CaptureRecipes(number >= 4)
        if captured then
            refresh("Professions")
            if cooldowns then refresh("Activity") end
            AL.RefreshTooltips(true)
        elseif number < 5 then
            C_Timer.After(.4, function() attempt(number + 1) end)
        end
    end
    C_Timer.After(.25, function() attempt(1) end)
end

local function scanBank()
    bankGeneration = bankGeneration + 1
    local generation = bankGeneration
    local function attempt(number)
        if generation ~= bankGeneration or not AL.bankOpen then return end
        if AL.CaptureBank() then
            AL.IndexItems()
            refresh("Items")
            AL.RefreshTooltips(true)
        elseif number < 5 then
            C_Timer.After(.3, function() attempt(number + 1) end)
        end
    end
    C_Timer.After(.12, function() attempt(1) end)
end

local minimap
function AL.UpdateMinimap()
    if not minimap then
        minimap = CreateFrame("Button", "AltRegistryMinimapButton", Minimap)
        minimap:SetSize(32, 32)
        minimap:SetFrameLevel(Minimap:GetFrameLevel() + 7)
        minimap:RegisterForDrag("RightButton")
        local seal = AL.media .. "MinimapButton"
        local art = minimap:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints()
        art:SetTexture(seal)
        minimap:SetHighlightTexture(seal, "ADD")
        minimap:GetHighlightTexture():SetAlpha(.2)
        minimap:SetScript("OnClick", UI.Toggle)
        local function place()
            local angle = AL.db.settings.minimapAngle or 2.25
            minimap:ClearAllPoints()
            minimap:SetPoint("CENTER", Minimap, "CENTER",
                math.cos(angle) * (Minimap:GetWidth() / 2 + 2), math.sin(angle) * (Minimap:GetHeight() / 2 + 2))
        end
        Minimap:HookScript("OnSizeChanged", place)
        minimap:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local x, y = GetCursorPosition()
                local scale = Minimap:GetEffectiveScale()
                local centerX, centerY = Minimap:GetCenter()
                AL.db.settings.minimapAngle = math.atan2(y / scale - centerY, x / scale - centerX)
                place()
            end)
        end)
        minimap:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
        minimap:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
        UI.Hover(minimap, function(tip)
            tip:SetText("Alt Registry")
            tip:AddLine("Left-click to open  ·  Right-drag to move", .95, .79, .52)
        end)
        place()
    end
    minimap:SetShown(AL.db.settings.minimap)
end

local function status()
    local version, build, _, interface = GetBuildInfo()
    print(("Alt Registry  ·  WoW %s (%s), interface %s"):format(version, build, interface))
    local checks = {
        { "Inventory", C_Container and C_Container.GetContainerItemInfo },
        { "Bank", C_Bank and C_Bank.FetchPurchasedBankTabIDs },
        { "Recipes", C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs },
        { "Talents", C_Traits and C_Traits.GetTreeNodes },
        { "Spec groups", C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup },
        { "Item tooltips", TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall },
        { "Mailbox", GetInboxNumItems and GetInboxHeaderInfo },
        { "Sent mail", SendMail and hooksecurefunc and GetSendMailItem },
        { "Auction sale alerts", Enum and Enum.AuctionHouseNotification and Enum.AuctionHouseNotification.AuctionSold },
        { "Auction invoices", GetInboxInvoiceInfo },
        { "Lockouts", RequestRaidInfo and GetSavedInstanceInfo },
        { "Craft timers", C_TradeSkillUI and C_TradeSkillUI.GetRecipeCooldown or C_Spell and C_Spell.GetSpellCooldown },
    }
    local list = {}
    for _, check in ipairs(checks) do list[#list + 1] = check[1] .. (check[2] and " OK" or " unavailable") end
    print(table.concat(list, "  ·  "))
    print(("Alt Registry  ·  %d recorded characters  ·  %s"):format(#AL.Characters(),
        AL.me and ("Current character: " .. AL.DisplayName(AL.me)) or "Waiting for character identity"))
end

function handlers.ADDON_LOADED(name)
    if name ~= addonName then return end
    AL.Init()
    AL.SetupMailTracking()
    if type(hooksecurefunc) == "function" and type(GetInboxText) == "function" then
        hooksecurefunc("GetInboxText", function()
            if AL.mailOpen and AL.mailReady then schedule("mailRetry") end
        end)
    end
    SLASH_ALTREGISTRY1 = "/altregistry"
    SlashCmdList.ALTREGISTRY = function(command)
        if command:match("^%s*status%s*$") then status() else UI.Toggle() end
    end
end

function handlers.PLAYER_LOGIN()
    if not AL.db then return end
    AL.Login()
    AL.IndexItems()
    AL.UpdateMinimap()
    AL.SetupTooltips()
    AL.SetupNoteLinks()
end

local function all()
    schedule("overview", "inventory", "bank", "professions", "gear", "talents")
end

function handlers.PLAYER_ENTERING_WORLD(initialLogin, reloading)
    if not AL.db then return end
    if not AL.me then AL.Login() end
    AL.CaptureProgress()
    all()
    requestLockouts()
    if not initialLogin and not reloading then return end
    C_Timer.After(1.2, function()
        all()
        schedule("mailNotice")
    end)
    C_Timer.After(3, function()
        all()
        if RequestTimePlayed then RequestTimePlayed() end
    end)
end

function handlers.PLAYER_LOGOUT()
    -- Forever can already be returning stale player data and empty XP here.
    pending = {}
    if AL.me then
        AL.me.lastSeen = AL.Now()
        if AL.me.played and AL.playedAt then
            AL.me.played = AL.me.played + math.max(0, AL.me.lastSeen - AL.playedAt)
        end
    end
end

function handlers.TIME_PLAYED_MSG(total)
    local seconds = AL.Public(total)
    if AL.me and type(seconds) == "number" then
        AL.me.played, AL.playedAt = seconds, AL.Now()
        refresh("Overview")
    end
end

function handlers.BANKFRAME_OPENED()
    AL.bankOpen = true
    scanBank()
end

function handlers.BANKFRAME_CLOSED()
    AL.bankOpen = false
end

function handlers.MAIL_SHOW()
    AL.mailOpen, AL.mailReady = true, false
end

function handlers.MAIL_INBOX_UPDATE()
    if not AL.mailOpen then return end
    AL.mailReady = true
    if AL.CaptureMail() then schedule("activity") else schedule("mailRetry") end
end

function handlers.MAIL_CLOSED()
    AL.mailOpen, AL.mailReady = false, false
end

function handlers.UPDATE_PENDING_MAIL()
    if AL.CaptureMailNotice() then schedule("activity") end
end

function handlers.MAIL_SEND_SUCCESS()
    if AL.FinishMailSend(true) then schedule("activity") end
end

function handlers.MAIL_FAILED()
    AL.FinishMailSend(false)
end

function handlers.AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION(kind, item, id)
    local types = Enum and Enum.AuctionHouseNotification
    kind = AL.Public(kind)
    if not types or kind == nil then return end
    if kind == types.AuctionSold and AL.NoteAuctionSale(item, id) then schedule("activity") end
end

function handlers.UPDATE_INSTANCE_INFO()
    if AL.CaptureLockouts() then schedule("activity") end
end

function handlers.ENCOUNTER_END(_, _, _, _, success)
    if success == 1 then C_Timer.After(.6, requestLockouts) end
end

function handlers.BOSS_KILL()
    C_Timer.After(.6, requestLockouts)
end

function handlers.PLAYERBANKSLOTS_CHANGED()
    if AL.bankOpen then schedule("bank") end
end

handlers.BANK_TABS_CHANGED = handlers.PLAYERBANKSLOTS_CHANGED
handlers.BANK_TAB_SETTINGS_UPDATED = handlers.PLAYERBANKSLOTS_CHANGED
handlers.PLAYERBANKBAGSLOTS_CHANGED = handlers.PLAYERBANKSLOTS_CHANGED

function handlers.TRADE_SKILL_SHOW()
    AL.tradeOpen = true
    scanRecipes()
end

function handlers.TRADE_SKILL_CLOSE()
    AL.tradeOpen = false
end

function handlers.TRADE_SKILL_LIST_UPDATE()
    if AL.tradeOpen then scanRecipes() end
end

handlers.TRADE_SKILL_DATA_SOURCE_CHANGED = handlers.TRADE_SKILL_LIST_UPDATE
handlers.TRADE_SKILL_DATA_SOURCE_CHANGING = handlers.TRADE_SKILL_LIST_UPDATE
handlers.NEW_RECIPE_LEARNED = handlers.TRADE_SKILL_LIST_UPDATE
handlers.TRADE_SKILL_ITEM_CRAFTED_RESULT = handlers.TRADE_SKILL_LIST_UPDATE

function handlers.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    if AL.Public(unit) ~= "player" or not AL.tradeOpen or not AL.me then return end
    local id = AL.Public(spellID)
    if type(id) ~= "number" then return end
    for _, book in pairs(AL.me.recipes) do
        local recipe = book.entries[id]
        if recipe and recipe.learned then scanRecipes(); return end
    end
end

function handlers.SKILL_LINES_CHANGED()
    schedule("professions")
end

function handlers.SPELLS_CHANGED()
    schedule("professions", "talents")
end

function handlers.BAG_UPDATE_DELAYED() schedule("inventory", "overview", "bank") end
function handlers.PLAYER_REGEN_ENABLED()
    all()
    if AL.tradeOpen then scanRecipes() end
end

function handlers.PLAYER_MONEY() schedule("overview", "money") end
function handlers.PLAYER_LEVEL_UP(newLevel)
    AL.RecordLevel(tonumber(AL.Public(newLevel)))
    schedule("overview", "talents", "gear")
end

function handlers.PLAYER_XP_UPDATE()
    AL.CaptureProgress()
    schedule("overview")
end

function handlers.UNIT_LEVEL(unit)
    if AL.Public(unit) == "player" then handlers.PLAYER_XP_UPDATE() end
end

function handlers.UNIT_STATS(unit) if unit == "player" then schedule("gear") end end
function handlers.PLAYER_EQUIPMENT_CHANGED() schedule("gear", "model") end
function handlers.UPDATE_INVENTORY_DURABILITY() schedule("gear") end
function handlers.UNIT_MODEL_CHANGED(unit) if unit == "player" then schedule("model") end end

handlers.UNIT_RESISTANCES = handlers.UNIT_STATS
handlers.UNIT_MAXHEALTH = handlers.UNIT_STATS

for _, event in ipairs({ "UPDATE_EXHAUSTION", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA",
    "ZONE_CHANGED_INDOORS", "PLAYER_UPDATE_RESTING", "HEARTHSTONE_BOUND", "BAG_UPDATE_COOLDOWN" }) do
    handlers[event] = function() schedule("overview") end
end

for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_SPECIALIZATION_CHANGED" }) do
    handlers[event] = function() schedule("talents") end
end

function handlers.MODIFIER_STATE_CHANGED()
    if not AL.db or optionChangeQueued then return end
    optionChangeQueued = true
    C_Timer.After(0, function()
        optionChangeQueued = false
        AL.RefreshTooltips()
    end)
end

function handlers.GET_ITEM_INFO_RECEIVED(id, success)
    if not AL.pendingItems or not AL.pendingItems[id] or not success then return end
    AL.pendingItems[id] = nil
    schedule("itemInfo")
end

events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
for event in pairs(handlers) do pcall(events.RegisterEvent, events, event) end
