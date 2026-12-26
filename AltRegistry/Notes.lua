local _, AL = ...
local UI, call = AL.UI, AL.Call
local fonts = {
    { "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
    { "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "Morpheus", "Fonts\\MORPHEUS.TTF" },
}
local sizes = { 12, 14, 16, 18, 20, 24 }

local function hasName(value)
    return value and value:find("%S") and not value:match("^%[%s*%]$")
end

-- Forever can return a fully colored link with a valid item ID but an empty label.
-- Replace just the caption so the tooltip still describes the exact item variant.
local function withLabel(link, fallback)
    local caption = link:match("|h([^|]*)|h")
    if not caption or hasName(caption) then return link end
    return (link:gsub("|h[^|]*|h", function() return "|h[" .. fallback .. "]|h" end, 1))
end

local function itemLink(item)
    local name, link, quality = call(C_Item and C_Item.GetItemInfo, item.id)
    local label = (hasName(name) and name) or (hasName(item.name) and item.name) or ("Item " .. item.id)
    -- Prefer the exact variant (random suffixes, enchants, etc.) saved on this alt.
    local saved = item.link
    if saved and saved:find("|Hitem:", 1, true) then
        link = saved
    elseif not link or not link:find("|Hitem:", 1, true) then
        link = "|Hitem:" .. item.id .. "|h[" .. label .. "]|h"
    end
    link = withLabel(link, label)
    if link:match("^|c") then return link end
    quality = item.quality or quality or call(C_Item and C_Item.GetItemQualityByID, item.id)
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color then
        local function byte(n) return math.floor(n * 255 + .5) end
        return ("|cff%02x%02x%02x%s|r"):format(byte(color.r), byte(color.g), byte(color.b), link)
    end
    return link
end

local function craftLink(recipe)
    local id, trade = recipe.outputID, C_TradeSkillUI
    local link
    -- Books saved before 1.4 have only the recipe spell ID.
    if not id and trade then
        link = call(trade.GetRecipeItemLink, recipe.id)
        id = AL.ItemID(link)
        if not id then
            local data = call(trade.GetRecipeOutputItemData, recipe.id, {})
            link = data and AL.Public(data.hyperlink)
            id = AL.ItemID(link) or (data and AL.Public(data.itemID))
        end
        if not id then
            local schematic = call(trade.GetRecipeSchematic, recipe.id, false)
            id = schematic and AL.Public(schematic.outputItemID)
        end
    end
    if id and id > 0 then
        recipe.outputID = id
        return itemLink({ id = id, name = recipe.name, link = link })
    end
    -- Enchants and other crafts without an output item still have a spell tooltip.
    return call(C_Spell and C_Spell.GetSpellLink, recipe.id)
        or ("|cffffd080|Hspell:%d|h[%s]|h|r"):format(recipe.id, recipe.name)
end

local function append(link)
    local notes = AL.db.notes
    local separator = (notes == "" or notes:sub(-1) == "\n") and "" or "\n"
    AL.db.notes = notes .. separator .. link
    UI.notesJump = true
    -- A newly discovered craft can be missing from the local item cache.
    -- Save its link immediately and only enrich the same, untouched line.
    local id = link:match("^|Hitem:(%d+)")
    if id and Item and Item.CreateFromItemID then
        local item = Item:CreateFromItemID(tonumber(id))
        local start = #notes + #separator + 1
        item:ContinueOnItemLoad(function()
            local text, edit = AL.db.notes, UI.notesEditor
            local last = start + #link - 1
            if text:sub(start, last) ~= link or (edit and edit:HasFocus()) then return end
            local loaded = item:GetItemLink()
            if not loaded or not loaded:find("|Hitem:", 1, true) then return end
            loaded = withLabel(loaded, link:match("|h%[(.-)%]|h") or ("Item " .. id))
            AL.db.notes = text:sub(1, start - 1) .. loaded .. text:sub(last + 1)
            if edit then edit:SetText(AL.db.notes) end
        end)
    end
    -- Keep the recipe list and scroll position available for the next addition.
    local message = UI.noteMessage
    if not message then return end
    message:SetText("Added to Notes")
    local stamp = {}
    UI.noteStamp = stamp
    C_Timer.After(1.8, function()
        if UI.noteStamp == stamp and UI.noteMessage == message then message:SetText("") end
    end)
end

function UI.NoteItemClick(item)
    if not IsShiftKeyDown() then return end
    append(itemLink(item))
    return true
end

function UI.RecipeMenu(button, recipe)
    local click = button:GetScript("OnClick")
    button.recipeMenu = true
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
            UI.Menu(self, { { "Add to Notes", function() append(craftLink(recipe)) end } }, 174)
        elseif click then
            click(self, mouse)
        end
    end)
end

-- Use the normal link insertion path only while this editor owns keyboard focus.
function AL.SetupNoteLinks()
    if not hooksecurefunc then return end
    local function insert(link)
        local edit = UI.notesEditor
        if not edit or not edit:HasFocus() or not UI.root:IsShown() or UI.page ~= "Notes" then return end
        local id = AL.ItemID(link)
        if not IsShiftKeyDown() or not id then return end
        edit:Insert(itemLink({ id = id, link = link }))
    end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        hooksecurefunc(ChatFrameUtil, "InsertLink", insert)
    elseif ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", insert)
    end
end

local function applyFont(edit)
    local settings = AL.db.settings
    local font = fonts[settings.notesFont] or fonts[1]
    if edit:SetFont(font[2], settings.notesSize or 14, "") == false then
        edit:SetFont(fonts[1][2], settings.notesSize or 14, "")
    end
end

function UI.controls.Notes(root, y)
    local settings = AL.db.settings
    UI.Text(root, "Shared across all characters", 15, 20, y, 475, 31, UI.gold)
    local function selector(x, width, key, values, current, label)
        UI.Button(root, label(current) .. "  v", x, y, width, 31, function(owner)
            local choices = {}
            for _, value in ipairs(values) do
                choices[#choices + 1] = { label(value), function()
                    settings[key] = value
                    current = value
                    owner.label:SetText(label(value) .. "  v")
                    applyFont(UI.notesEditor)
                end, value == current }
            end
            UI.Menu(owner, choices, width)
        end)
    end
    UI.Text(root, "Font", 13, 605, y, 47, 31, UI.muted, "RIGHT")
    selector(663, 173, "notesFont", { 1, 2, 3 }, settings.notesFont or 1, function(i) return fonts[i][1] end)
    UI.Text(root, "Size", 13, 846, y, 45, 31, UI.muted, "RIGHT")
    selector(902, 82, "notesSize", sizes, settings.notesSize or 14, tostring)
end

local function hideTooltip(self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

function UI.views.Notes(root)
    local height = root:GetHeight()
    local panel = UI.Panel(root, 0, 0, 972, height - 31, "sunken")
    local viewport = panel:GetHeight() - 24
    local area, finish = UI.Scroll(panel, 14, 12, 946, viewport, "notes")
    local background = UI.Frame(area, 0, 0, area:GetWidth(), viewport, "Button")
    local edit = UI.Frame(area, 0, 0, area:GetWidth(), 1, "EditBox")
    UI.notesEditor = edit
    edit:SetFrameLevel(background:GetFrameLevel() + 1)
    edit:SetAutoFocus(false)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(0)
    edit:SetCountInvisibleLetters(false)
    edit:SetTextColor(unpack(UI.paper))
    edit:SetJustifyH("LEFT")
    edit:EnableMouse(true)
    applyFont(edit)
    edit:SetHyperlinksEnabled(true)
    edit:SetScript("OnHyperlinkEnter", function(self, link)
        if not (link:match("^item:%d+") or link:match("^spell:%d+")) then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() else GameTooltip:Hide() end
    end)
    edit:SetScript("OnHyperlinkLeave", hideTooltip)
    edit:SetScript("OnEscapePressed", edit.ClearFocus)
    edit:SetScript("OnHide", function(self)
        self:ClearFocus()
        hideTooltip(self)
        self:SetScript("OnTextChanged", nil)
        self:SetScript("OnSizeChanged", nil)
        self:SetScript("OnCursorChanged", nil)
        UI.notesEditor = nil
    end)
    background:SetScript("OnClick", function()
        edit:SetFocus()
        edit:SetCursorPosition(#edit:GetText())
    end)
    local hint = UI.Text(area, "Write a note…", 14, 0, 0, 480, 20, UI.muted)
    UI.Text(root, "Shift-click items in your bags while typing, or right-click a recipe in Professions.", 12,
        5, height - 27, 800, 26, UI.muted)
    local status = UI.Text(root, "Autosave on", 12, 805, height - 27, 162, 26, { .57, .83, .39 }, "RIGHT")
    edit:SetText(AL.db.notes)
    edit:SetCursorPosition(UI.notesJump and #AL.db.notes or 0)
    hint:SetShown(AL.db.notes == "")
    edit:SetScript("OnTextChanged", function(self)
        AL.db.notes = self:GetText()
        hint:SetShown(AL.db.notes == "")
        status:SetText("Saved")
    end)
    -- The multiline EditBox grows with wrapped text. Keep the same scrollbar as the other views.
    local function resize()
        finish(edit:GetHeight() + 6, UI.scroll.notes or 0)
    end
    edit:SetScript("OnSizeChanged", resize)
    edit:SetScript("OnCursorChanged", function(self, _, y, _, lineHeight)
        if not self:HasFocus() then return end
        local offset = UI.scroll.notes or 0
        local top = -y
        if top < offset or top + lineHeight > offset + viewport then
            finish(self:GetHeight() + 6, top < offset and top or top + lineHeight - viewport + 3)
        end
    end)
    if UI.notesJump then
        UI.notesJump = nil
        finish(edit:GetHeight() + 6, edit:GetHeight())
    else
        resize()
    end
end
