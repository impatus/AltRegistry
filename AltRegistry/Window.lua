local _, AL = ...
local UI = { gold = { .95, .78, .48 }, paper = { .96, .89, .76 }, muted = { .72, .61, .48 },
    bronze = { .54, .35, .17 }, dark = { .18, .10, .055 }, width = 1000, height = 650,
    page = "Roster", tab = "Overview", scroll = {}, pool = {}, groups = {} }
AL.UI = UI

local font = "Fonts\\FRIZQT__.TTF"
local leather = AL.media .. "Leather"
local iconRoot = "Interface\\Icons\\"
local subTabs = { "Overview", "Items", "Professions", "Gear", "Talents" }
local fallbackIcon = iconRoot .. "INV_Misc_QuestionMark"
local steel = { .22, .14, .08 }

local function add(kind, parent, factory)
    local list = UI.pool[kind]
    local object = UI.group and list and table.remove(list)
    object = object or factory(parent)
    if UI.group then
        UI.groups[UI.group] = UI.groups[UI.group] or {}
        local group = UI.groups[UI.group]
        group[#group + 1] = { kind, object }
    end
    object:ClearAllPoints()
    object:SetParent(parent)
    object:Show()
    return object
end

function UI.Clear(group)
    local list = UI.groups[group]
    if not list then return end
    local tooltipOwner = GameTooltip and GameTooltip:GetOwner()
    for i = #list, 1, -1 do
        local kind, object = list[i][1], list[i][2]
        if object == UI.menuOwner then UI.CloseMenu() end
        if object == tooltipOwner then GameTooltip:Hide() end
        if object.recipeMenu then
            object:RegisterForClicks("LeftButtonUp")
            object.recipeMenu = nil
        end
        if kind == "ScrollFrame" then object:SetScript("OnVerticalScroll", nil) end
        object:Hide()
        object:ClearAllPoints()
        if object:GetObjectType() == "FontString" then object:SetText("") end
        UI.pool[kind] = UI.pool[kind] or {}
        table.insert(UI.pool[kind], object)
        list[i] = nil
    end
end

function UI.Place(object, x, y, width, height)
    object:SetPoint("TOPLEFT", x, -y)
    object:SetSize(width, height)
    return object
end

function UI.Frame(parent, x, y, w, h, frameType)
    local kind = frameType or "Frame"
    local frame = add(kind, parent, function(p) return CreateFrame(kind, nil, p) end)
    frame:SetFrameLevel(parent:GetFrameLevel() + 1)
    return UI.Place(frame, x, y, w, h)
end

local function tint(texture, color, alpha)
    texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
end

local function fill(parent, layer, inset)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetPoint("TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", -inset, inset)
    return texture
end

local function skin(frame, style)
    if not frame.skin then
        frame.skin = { rim = fill(frame, "BACKGROUND", 0), shade = fill(frame, "BACKGROUND", 1),
            grain = fill(frame, "BORDER", 2) }
        frame.skin.grain:SetTexture(leather, "REPEAT", "REPEAT", "LINEAR")
    end
    local parts = frame.skin
    local tones = {
        root = { .87, .73, .60 }, panel = { .66, .54, .43 }, sunken = { .44, .36, .30 },
        selected = { 1, .75, .40 }, button = { .73, .59, .46 },
    }
    local color = tones[style] or tones.panel
    tint(parts.rim, style == "selected" and { .91, .61, .25 } or UI.bronze)
    tint(parts.shade, steel)
    parts.grain:SetVertexColor(color[1], color[2], color[3])
    parts.grain:SetTexCoord(0, frame:GetWidth() / 256, 0, frame:GetHeight() / 256)
end

function UI.Panel(parent, x, y, w, h, style)
    local frame = add("Panel", parent, function(p) return CreateFrame("Frame", nil, p) end)
    UI.Place(frame, x, y, w, h)
    frame:SetFrameLevel(parent:GetFrameLevel() + 1)
    if frame.bar then frame.bar:Hide() end
    skin(frame, style)
    return frame
end

function UI.Text(parent, value, size, x, y, w, h, color, align)
    local text = add("Text", parent, function(p) return p:CreateFontString(nil, "OVERLAY") end)
    UI.Place(text, x, y, w, h or size + 5)
    text:SetFont(font, size)
    text:SetJustifyH(align or "LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetWordWrap(true)
    text:SetTextColor(unpack(color or UI.paper))
    text:SetText(value or "")
    return text
end

function UI.Line(parent, x, y, w)
    local line = add("Line", parent, function(p) return p:CreateTexture(nil, "ARTWORK") end)
    UI.Place(line, x, y, w, 1)
    tint(line, UI.bronze, .76)
end

function UI.Connection(parent, x1, y1, x2, y2, invested)
    local function draw(a, b, c, d)
        local line = add("Connection", parent, function(p) return p:CreateLine(nil, "ARTWORK") end)
        line:SetStartPoint("TOPLEFT", parent, a, -b)
        line:SetEndPoint("TOPLEFT", parent, c, -d)
        line:SetThickness(2)
        local color = invested and UI.gold or UI.bronze
        line:SetColorTexture(color[1], color[2], color[3], invested and 1 or .74)
    end
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 20 then return end
    local ux, uy = dx / length, dy / length
    local tipX, tipY = x2 - ux * 23, y2 - uy * 23
    draw(x1, y1, tipX, tipY)
    draw(tipX, tipY, tipX - ux * 7 + uy * 4, tipY - uy * 7 - ux * 4)
    draw(tipX, tipY, tipX - ux * 7 - uy * 4, tipY - uy * 7 + ux * 4)
end

function UI.Button(parent, label, x, y, w, h, action, selected)
    local button = add("LedgerButton", parent, function(p)
        local frame = CreateFrame("Button", nil, p)
        frame.label = frame:CreateFontString(nil, "OVERLAY")
        frame.label:SetFont(font, 14)
        frame.label:SetPoint("TOPLEFT", 6, 0)
        frame.label:SetPoint("BOTTOMRIGHT", -6, 0)
        local highlight = fill(frame, "HIGHLIGHT", 2)
        tint(highlight, UI.gold, .14)
        return frame
    end)
    UI.Place(button, x, y, w, h)
    button:SetFrameLevel(parent:GetFrameLevel() + 2)
    skin(button, selected and "selected" or "button")
    button.label:SetText(label or "")
    button.label:SetTextColor(unpack(UI.paper))
    button.label:SetJustifyH("CENTER")
    button:SetScript("OnClick", action)
    return button
end

function UI.SelectButton(button, selected)
    skin(button, selected and "selected" or "button")
end

function UI.Hover(frame, draw)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        draw(GameTooltip)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.ItemHover(frame, item)
    frame.altRegistryItem = item
    UI.Hover(frame, function(tooltip)
        if item.link then
            tooltip:SetHyperlink(item.link)
        elseif tooltip.SetItemByID then
            tooltip:SetItemByID(item.id)
        else
            tooltip:SetHyperlink("item:" .. item.id)
        end
    end)
end

function UI.Icon(parent, x, y, size, icon, corner, quality, dimmed)
    local button = add("Icon", parent, function(p)
        local frame = CreateFrame("Button", nil, p)
        frame.icon = fill(frame, "ARTWORK", 3)
        frame.corner = frame:CreateFontString(nil, "OVERLAY")
        frame.corner:SetFont(font, 11, "OUTLINE")
        frame.corner:SetPoint("BOTTOMRIGHT", -3, 3)
        return frame
    end)
    UI.Place(button, x, y, size, size)
    button:SetFrameLevel(parent:GetFrameLevel() + 3)
    skin(button, "sunken")
    button.icon:SetTexCoord(.06, .94, .06, .94)
    button.icon:SetTexture(icon)
    button.icon:SetDesaturated(dimmed and true or false)
    button.icon:SetAlpha(dimmed and .4 or 1)
    button.corner:SetText(corner or "")
    button.corner:SetTextColor(unpack(UI.paper))
    button.corner:SetAlpha(1)
    button.altRegistryItem = nil
    if quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
        local color = ITEM_QUALITY_COLORS[quality]
        tint(button.skin.rim, { color.r, color.g, color.b })
    end
    button:SetScript("OnEnter", nil)
    button:SetScript("OnLeave", nil)
    button:SetScript("OnClick", nil)
    button:EnableMouse(false)
    return button
end

function UI.ItemIcon(parent, x, y, size, item, emptyIcon)
    if not item then return UI.Icon(parent, x, y, size, emptyIcon, nil, nil, true) end
    local _, icon, quality = AL.ItemDetails(item.id)
    local button = UI.Icon(parent, x, y, size, item.icon or icon or fallbackIcon,
        item.count > 1 and item.count or nil, item.quality or quality)
    UI.ItemHover(button, item)
    button:SetScript("OnClick", function() UI.NoteItemClick(item) end)
    return button
end

function UI.ClassColor(char)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[char.class]
    return color and { color.r, color.g, color.b } or UI.paper
end

function UI.ClassIcon(texture, char)
    local coords = CLASS_ICON_TCOORDS and char.class and CLASS_ICON_TCOORDS[char.class]
    texture:SetTexture(coords and "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES" or fallbackIcon)
    texture:SetTexCoord(unpack(coords or { 0, 1, 0, 1 }))
end

function UI.Portrait(parent, char, x, y, size)
    local frame = UI.Icon(parent, x, y, size)
    local texture = frame.icon
    texture:SetTexCoord(0, 1, 0, 1)
    if char == AL.me and SetPortraitTexture then
        SetPortraitTexture(texture, "player")
    elseif char.race and (char.sex == 2 or char.sex == 3) then
        local sex = char.sex == 3 and "Female" or "Male"
        texture:SetTexture("Interface\\CharacterFrame\\TemporaryPortrait-" .. sex .. "-" .. char.race)
    else
        UI.ClassIcon(texture, char)
    end
    return frame
end

function UI.Edit(parent, x, y, w, h, value, hint, onChange, maxLetters, clearable)
    local edit = add(clearable and "LedgerSearch" or "LedgerEdit", parent, function(p)
        local frame = CreateFrame("EditBox", nil, p)
        frame:SetAutoFocus(false)
        frame:SetFont(font, 14, "")
        frame:SetTextInsets(10, clearable and 32 or 10, 0, 0)
        frame:SetTextColor(unpack(UI.paper))
        frame.hint = frame:CreateFontString(nil, "OVERLAY")
        frame.hint:SetFont(font, 14)
        frame.hint:SetPoint("LEFT", 10, 0)
        frame.hint:SetTextColor(unpack(UI.muted))
        frame:SetScript("OnEscapePressed", frame.ClearFocus)
        frame:SetScript("OnEnterPressed", frame.ClearFocus)
        if clearable then
            local clear = CreateFrame("Button", nil, frame)
            clear:SetSize(26, 26)
            clear:SetPoint("RIGHT", -4, 0)
            local mark = clear:CreateFontString(nil, "OVERLAY")
            mark:SetFont(font, 22, "")
            mark:SetPoint("CENTER")
            mark:SetText("×")
            mark:SetTextColor(unpack(UI.muted))
            clear:SetScript("OnEnter", function() mark:SetTextColor(unpack(UI.gold)) end)
            clear:SetScript("OnLeave", function() mark:SetTextColor(unpack(UI.muted)) end)
            frame.clear = clear
        end
        return frame
    end)
    UI.Place(edit, x, y, w, h)
    edit:SetFrameLevel(parent:GetFrameLevel() + 2)
    skin(edit, "sunken")
    edit:SetScript("OnTextChanged", nil)
    edit:SetMaxLetters(maxLetters or 100)
    edit:SetText(value or "")
    edit:SetCursorPosition(0)
    edit.hint:SetText(hint)
    local function updateHint(text)
        edit.hint:SetShown(text == "")
        if edit.clear then edit.clear:SetShown(text ~= "") end
    end
    updateHint(edit:GetText())
    if edit.clear then
        edit.clear:SetFrameLevel(edit:GetFrameLevel() + 1)
        edit.clear:SetScript("OnClick", function()
            edit:SetText("")
            onChange("")
        end)
    end
    edit:SetScript("OnTextChanged", function(self, user)
        local text = self:GetText()
        updateHint(text)
        if user then onChange(text) end
    end)
    return edit
end

function UI.Search(parent, x, y, w, h, value, hint, onChange)
    return UI.Edit(parent, x, y, w, h, value, hint, onChange, nil, true)
end

function UI.Scroll(parent, x, y, w, h, key)
    local savedOffset = UI.scroll[key] or 0
    local scroll = UI.Frame(parent, x, y, w, h, "ScrollFrame")
    local area = scroll.area
    if area then
        scroll:SetVerticalScroll(0)
    else
        area = CreateFrame("Frame", nil, scroll)
        area:SetPoint("TOPLEFT")
        scroll.area = area
        scroll:SetScrollChild(area)
    end
    area:SetWidth(w - 14)
    area:SetFrameLevel(scroll:GetFrameLevel() + 1)
    scroll:EnableMouseWheel(true)
    scroll:SetClipsChildren(true)
    local track = add("ScrollTrack", parent, function(p)
        local frame = CreateFrame("Frame", nil, p)
        frame:EnableMouse(true)
        frame:EnableMouseWheel(true)
        frame.thumb = frame:CreateTexture(nil, "ARTWORK")
        tint(frame.thumb, UI.bronze)
        return frame
    end)
    UI.Place(track, x + w - 12, y, 11, h)
    track:SetFrameLevel(scroll:GetFrameLevel() + 2)
    skin(track, "sunken")
    local thumb = track.thumb
    local thumbSize, thumbTravel, thumbTop, grabOffset
    local function update(_, value)
        UI.scroll[key] = value
        local range = scroll:GetVerticalScrollRange()
        thumbSize = math.min(h - 2, math.max(16, h * h / (h + range) - 2))
        thumbTravel = h - thumbSize - 2
        thumbTop = 1 + (range > 0 and thumbTravel * value / range or 0)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPLEFT", 2, -thumbTop)
        thumb:SetSize(7, thumbSize)
        thumb:SetShown(range > 0)
        track:EnableMouse(range > 0)
    end
    local function wheel(_, delta)
        local position = math.max(0, math.min(scroll:GetVerticalScrollRange(), scroll:GetVerticalScroll() - delta * 42))
        scroll:SetVerticalScroll(position)
    end
    scroll:SetScript("OnMouseWheel", wheel)
    track:SetScript("OnMouseWheel", wheel)
    local function cursorY()
        local _, y = GetCursorPosition()
        return track:GetTop() - y / track:GetEffectiveScale()
    end
    local function scrollToCursor(y)
        local fraction = math.max(0, math.min(1, (y - grabOffset - 1) / thumbTravel))
        scroll:SetVerticalScroll(fraction * scroll:GetVerticalScrollRange())
    end
    local function stopDrag(refresh)
        track:SetScript("OnUpdate", nil)
        if UI.scrollDrag ~= track then return end
        UI.scrollDrag = nil
        local deferred = UI.scrollRefresh
        UI.scrollRefresh = nil
        if refresh and deferred then UI.Refresh() end
    end
    track:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or scroll:GetVerticalScrollRange() == 0 or thumbTravel <= 0 then return end
        local y = cursorY()
        local insideThumb = y >= thumbTop and y <= thumbTop + thumbSize
        grabOffset = insideThumb and (y - thumbTop) or thumbSize / 2
        UI.scrollDrag = track
        if not insideThumb then scrollToCursor(y) end
        track:SetScript("OnUpdate", function()
            if IsMouseButtonDown("LeftButton") then scrollToCursor(cursorY()) else stopDrag(true) end
        end)
    end)
    track:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and UI.scrollDrag == track then
            scrollToCursor(cursorY())
            stopDrag(true)
        end
    end)
    track:SetScript("OnHide", function() stopDrag(false) end)
    return area, function(height, jump)
        local value = jump or savedOffset
        area:SetHeight(math.max(h, height))
        scroll:UpdateScrollChildRect()
        value = math.max(0, math.min(scroll:GetVerticalScrollRange(), value))
        scroll:SetVerticalScroll(value)
        scroll:SetScript("OnVerticalScroll", update)
        update(scroll, value)
    end
end

function UI.Bar(parent, x, y, w, value, maximum, color)
    local plate = UI.Panel(parent, x, y, w, 12, "sunken")
    local fillBar = plate.bar or plate:CreateTexture(nil, "ARTWORK")
    plate.bar = fillBar
    fillBar:ClearAllPoints()
    fillBar:SetPoint("LEFT", 2, 0)
    fillBar:SetSize(math.max(1, (w - 4) * math.min(1, value / math.max(1, maximum))), 8)
    tint(fillBar, color or UI.gold)
    fillBar:SetShown(value > 0)
end

function UI.Menu(owner, options, menuWidth)
    local sameOwner = UI.menuOwner == owner
    UI.CloseMenu()
    if sameOwner or #options == 0 then return end

    local menu = UI.dropdown
    if not menu then
        menu = CreateFrame("Frame", nil, UI.root)
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
        menu:SetScript("OnEvent", function(self)
            local anchor = UI.menuOwner
            if anchor and not self:IsMouseOver() and not anchor:IsMouseOver() then UI.CloseMenu() end
        end)
        menu:SetScript("OnKeyDown", function(self, key)
            if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(key ~= "ESCAPE") end
        end)
        menu:SetScript("OnKeyUp", function(_, key)
            if key == "ESCAPE" then UI.CloseMenu() end
        end)
        UI.dropdown = menu
    end

    local old = UI.group
    UI.group = "menu"
    local rowHeight, count = 26, math.min(#options, 12)
    local width, height = menuWidth or math.max(164, owner:GetWidth()), count * rowHeight + 12
    menu:SetSize(width, height)
    skin(menu, "root")
    menu:ClearAllPoints()
    if (owner:GetBottom() or height + 4) < height + 4 then
        menu:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 4)
    else
        menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -4)
    end
    local area, finish
    local rowWidth = width - 12
    if #options > count then
        UI.scroll.menu = 0
        area, finish = UI.Scroll(menu, 6, 6, rowWidth, count * rowHeight, "menu")
        rowWidth = rowWidth - 14
    else
        area = UI.Frame(menu, 6, 6, rowWidth, count * rowHeight)
    end
    for i, option in ipairs(options) do
        local row = UI.Button(area, option[1], 0, (i - 1) * rowHeight, rowWidth, rowHeight - 2, function()
            UI.CloseMenu()
            option[2]()
        end, option[3])
        row.label:SetJustifyH("LEFT")
        if option[3] then row.label:SetTextColor(unpack(UI.gold)) end
    end
    if finish then finish(#options * rowHeight) end
    UI.group = old
    UI.menuOwner = owner
    local keyboard = not (InCombatLockdown and InCombatLockdown())
    menu:EnableKeyboard(keyboard)
    if keyboard then menu:SetPropagateKeyboardInput(true) end
    menu:Show()
end

function UI.CloseMenu()
    UI.menuOwner = nil
    if UI.dropdown then UI.dropdown:Hide() end
    UI.Clear("menu")
end

function UI.Select(char, tab)
    if UI.char ~= char then
        UI.profession, UI.recipe, UI.spec, UI.itemTarget = nil, nil, nil, nil
        UI.scroll = {}
    end
    UI.char, UI.page, UI.tab = char, "Character", tab or UI.tab
    UI.Render()
end

local function shiftCharacter(delta)
    local chars = AL.Characters()
    for i, char in ipairs(chars) do
        if char == UI.char then
            UI.Select(chars[(i - 1 + delta) % #chars + 1])
            return
        end
    end
end

function UI.ActiveView()
    return UI.page == "Character" and UI.tab or UI.page
end

local function activityClock(active)
    if active then
        if not UI.activityTicker and C_Timer.NewTicker then UI.activityTicker = C_Timer.NewTicker(5, UI.Refresh) end
    elseif UI.activityTicker then
        UI.activityTicker:Cancel()
        UI.activityTicker = nil
    end
end

function UI.DisplayPlayerModel(stage)
    local model = UI.playerModel
    if not model then
        model = CreateFrame("DressUpModel", nil, UI.root)
        UI.playerModel = model
    end
    if not model.ready or model.needsUnit then
        model.ready = model.SetUnit and pcall(model.SetUnit, model, "player")
        model.needsUnit = nil
        if not model.ready then model:Hide(); return end
        if model.SetPortraitZoom then model:SetPortraitZoom(0) end
        if model.SetFacing then model:SetFacing(.14) end
    end
    if model.stage ~= stage then
        model:ClearAllPoints()
        model:SetPoint("TOPLEFT", stage, "TOPLEFT", 18, -6)
        model.stage = stage
    end
    local width, height = stage:GetWidth() - 36, stage:GetHeight() - 18
    if model:GetWidth() ~= width or model:GetHeight() ~= height then model:SetSize(width, height) end
    model:SetFrameLevel(stage:GetFrameLevel() + 1)
    model:Show()
    return true
end

function UI.Refresh()
    if not UI.root or not UI.root:IsShown() then return end
    if UI.scrollDrag then UI.scrollRefresh = true; return end
    if UI.note and UI.note:HasFocus() then return end
    UI.note = nil
    UI.Clear("recipeDetail")
    UI.Clear("body")
    UI.group = "body"
    local view, char = UI.ActiveView(), UI.char or AL.me
    if UI.playerModel and (view ~= "Gear" or char ~= AL.me) then UI.playerModel:Hide() end
    if UI.views[view] then UI.views[view](UI.body, char) end
    UI.group = nil
end

function UI.Render()
    if not UI.root or not UI.root:IsShown() then return end
    UI.CloseMenu()
    UI.Clear("recipeDetail")
    UI.Clear("body")
    UI.Clear("chrome")
    UI.noteMessage, UI.noteStamp = nil, nil
    UI.note = nil
    UI.group = "chrome"
    local root = UI.root
    UI.Button(root, "Roster", 16, 59, 94, 31, function() UI.page = "Roster"; UI.Render() end, UI.page == "Roster")
    UI.Button(root, "Character", 117, 59, 111, 31, function() UI.Select(UI.char or AL.me) end, UI.page == "Character")
    UI.Button(root, "Activity", 235, 59, 95, 31, function() UI.page = "Activity"; UI.Render() end, UI.page == "Activity")
    UI.Button(root, "Notes", 337, 59, 82, 31, function() UI.page = "Notes"; UI.Render() end, UI.page == "Notes")
    UI.Line(root, 14, 92, 972)
    local view = UI.ActiveView()
    local start = 104
    if UI.page == "Character" then
        UI.Button(root, "<", 16, 102, 32, 32, function() shiftCharacter(-1) end)
        UI.Button(root, ">", 278, 102, 32, 32, function() shiftCharacter(1) end)
        local picker = UI.Button(root, "", 55, 102, 216, 32, function(owner)
            local options = {}
            for _, char in ipairs(AL.Characters()) do
                options[#options + 1] = { AL.DisplayName(char), function() UI.Select(char) end, char == UI.char }
            end
            UI.Menu(owner, options)
        end)
        if UI.char then
            picker.label:SetText(AL.DisplayName(UI.char) .. "  v")
            picker.label:SetTextColor(unpack(UI.ClassColor(UI.char)))
        end
        for i, name in ipairs(subTabs) do
            UI.Button(root, name, 334 + (i - 1) * 131, 102, 126, 32, function()
                UI.tab = name
                UI.Render()
            end, UI.tab == name)
        end
        UI.Line(root, 14, 141, 972)
        start = 151
    end
    if UI.controls[view] then
        UI.controls[view](root, start)
        start = start + 40
    end
    UI.body = UI.Frame(root, 14, start, 972, UI.height - start - 14)
    UI.group = nil
    UI.Refresh()
    activityClock(view == "Activity")
end

function UI.Toggle()
    if not AL.db then return end
    if not AL.me and AL.Login() then AL.IndexItems() end
    if not UI.root then
        local root = CreateFrame("Frame", "AltRegistryWindow", UIParent)
        UI.root = root
        root:SetSize(UI.width, UI.height)
        root:SetPoint("CENTER")
        root:SetFrameStrata("HIGH")
        root:SetMovable(true)
        root:SetClampedToScreen(true)
        root:EnableMouse(true)
        local function scale()
            root:SetScale(math.min(1, (UIParent:GetWidth() - 24) / UI.width, (UIParent:GetHeight() - 24) / UI.height))
        end
        scale()
        root:RegisterEvent("UI_SCALE_CHANGED")
        root:RegisterEvent("DISPLAY_SIZE_CHANGED")
        root:SetScript("OnEvent", scale)
        skin(root, "root")
        local header = UI.Frame(root, 3, 3, 895, 52)
        header:EnableMouse(true)
        header:SetMovable(true)
        header:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then root:StartMoving() end end)
        header:SetScript("OnMouseUp", function() root:StopMovingOrSizing() end)
        local book = UI.Icon(header, 8, 5, 42, AL.media .. "ALTIkon")
        book.icon:SetTexCoord(0, 1, 0, 1)
        UI.Text(header, "Alt Registry", 29, 59, 5, 330, 42)
        local banner = root:CreateTexture(nil, "ARTWORK")
        banner:SetTexture(AL.media .. "ALTBanner")
        banner:SetTexCoord(0, 1, 0, 180 / 256)
        UI.Place(banner, 440, 9, 440, 440 * 180 / 1024)
        local settings = UI.Button(root, "", 900, 13, 36, 35, function()
            if UI.page == "Settings" then UI.page = UI.beforeSettings or "Roster"
            else UI.beforeSettings, UI.page = UI.page, "Settings" end
            UI.Render()
        end)
        local cog = settings:CreateTexture(nil, "ARTWORK")
        cog:SetSize(42, 42)
        cog:SetPoint("CENTER")
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("GM-icon-settings") then
            cog:SetAtlas("GM-icon-settings")
            cog:SetVertexColor(unpack(UI.gold))
        else
            settings.label:SetText("⚙")
            settings.label:SetFont(font, 24, "")
        end
        UI.Hover(settings, function(tooltip) tooltip:SetText("Settings") end)
        local close = UI.Button(root, "×", 945, 13, 36, 35, function() root:Hide() end)
        close.label:SetFont(font, 32, "")
        root:SetScript("OnHide", function()
            activityClock(false)
            UI.CloseMenu()
            GameTooltip:Hide()
        end)
        table.insert(UISpecialFrames, "AltRegistryWindow")
    elseif UI.root:IsShown() then
        UI.root:Hide()
        return
    end
    UI.char = UI.char or AL.me
    UI.root:Show()
    UI.Render()
end
