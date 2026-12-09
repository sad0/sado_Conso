-- sado_Conso_Editor.lua
-- The list editor (/sconso): every list on the left (the one of the current spec is marked
-- "active"), the consumables of the selected list on the right.
--   lists:   new, copy, rename, delete, export / import (item-ID string, any client
--            language), reset to its preset, use for my current spec
--   entries: wanted quantity, on the bar or not, warning time in minutes (empty = default),
--            reorder by dragging a row (live preview of the new order), remove
--   add:     shift-click an item (bags, chat, AH), drop it on the add box, type its ID or a
--            part of its name, or pick it from the catalog (grouped by category)
--   options: default warning, bar icon size, icons per row, show mode, bar mode (several specs),
--            lock/unlock button, AH auto-open, setup wizard button

local _, NS = ...
local Core, L = NS.Core, NS.L
local Ed = {}
NS.Editor = Ed

local W, H = 760, 572
local LEFT_W = 210
local ROW_H = 26
local frame, listButtons, entryRows = nil, {}, {}
local selectedKey
local listScroll, listContent, entryScroll, entryContent, addBox
local catalogFrame
local drag -- { from = index }

local function M() return NS.Main end
local function SelectedList() return selectedKey and M().GetList(selectedKey) or nil end

-------------------------------------------------------------------------------
-- Popups (text input / copy box / confirm)
-------------------------------------------------------------------------------
local textPopup
local function TextPopup(title, text, multiline, onAccept)
    if not textPopup then
        local p = CreateFrame("Frame", "sado_ConsoTextPopup", UIParent, "BackdropTemplate")
        p:SetSize(460, 200)
        p:SetPoint("CENTER")
        p:SetFrameStrata("DIALOG")
        p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        p:SetBackdropColor(0.06, 0.06, 0.08, 1)   -- opaque windows (author, 2026-12-08)
        p:EnableMouse(true)
        p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        p.title:SetPoint("TOPLEFT", 12, -10)
        p.title:SetPoint("RIGHT", -30, 0)
        p.title:SetJustifyH("LEFT")
        local close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        p.scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
        p.scroll:SetPoint("TOPLEFT", 12, -32)
        p.scroll:SetPoint("BOTTOMRIGHT", -30, 40)
        p.edit = CreateFrame("EditBox", nil, p.scroll)
        p.edit:SetFontObject(ChatFontNormal)
        p.edit:SetWidth(400)
        p.edit:SetAutoFocus(false)
        p.edit:SetScript("OnEscapePressed", function() p:Hide() end)
        p.scroll:SetScrollChild(p.edit)
        p.ok = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        p.ok:SetSize(90, 22)
        p.ok:SetPoint("BOTTOMRIGHT", -12, 10)
        p.ok:SetText(OKAY or "OK")
        p.cancel = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        p.cancel:SetSize(90, 22)
        p.cancel:SetPoint("RIGHT", p.ok, "LEFT", -6, 0)
        p.cancel:SetText(CANCEL or "Cancel")
        p.cancel:SetScript("OnClick", function() p:Hide() end)
        NS.CloseOnEscape(p)
        textPopup = p
    end
    local p = textPopup
    p.title:SetText(title)
    p.edit:SetMultiLine(multiline and true or false)
    p.edit:SetHeight(multiline and 140 or 24)
    p.edit:SetText(text or "")
    local function accept()
        local v = p.edit:GetText()
        p:Hide()
        if onAccept then onAccept(v) end
    end
    p.ok:SetScript("OnClick", accept)
    p.edit:SetScript("OnEnterPressed", function()
        if multiline and not onAccept then p:Hide() else accept() end
    end)
    p.ok:SetShown(onAccept ~= nil)
    p:Show()
    p.edit:SetFocus()
    p.edit:HighlightText()
end

-- Delete asks for a second click (author, 2026-12-09): no StaticPopupDialogs entry, since writing
-- to that Blizzard table taints the popup code that reads it.
local deleteArmed, deleteTimer
local function DisarmDelete(btn)
    deleteArmed = nil
    if deleteTimer then deleteTimer:Cancel(); deleteTimer = nil end
    if btn then btn:SetText(L.ED_DELETE) end
end

-------------------------------------------------------------------------------
-- Adding items
-------------------------------------------------------------------------------
local function ItemIDFromText(text)
    if not text or text == "" then return nil end
    local id = text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$")
    if id then return tonumber(id) end
    -- name: catalog first (localized names from the client), then any cached item
    local needle = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    local best
    for cid in pairs(NS.Data.Catalog or {}) do
        local n = NS.Env.ItemName(cid)
        if n then
            local ln = n:lower()
            if ln == needle then return cid end
            if not best and ln:find(needle, 1, true) then best = cid end
        end
    end
    if best then return best end
    if GetItemInfoInstant then
        local iid = GetItemInfoInstant(text)
        if iid then return iid end
    end
    return nil
end

function Ed.AddItem(itemID)
    local l = SelectedList()
    if not l or not itemID then NS.Print(L.UNKNOWN_ITEM); return end
    local ce = Core.CatalogEntry(itemID)
    local defaultBar = ce and ce.bar ~= false and ce.cat ~= "explosive" and ce.cat ~= "kit" and ce.cat ~= "ammo"
    local _, isNew = Core.AddEntry(l, itemID, nil, defaultBar) -- wanted: max stack size
    if isNew then
        NS.Print(string.format(L.ADDED, NS.ItemLabel(itemID), l.name))
        M().Touch(selectedKey)
    else
        NS.Print(string.format(L.ALREADY, NS.ItemLabel(itemID)))
    end
end

-- shift-click on an item while the add box has focus
local function OnInsertLink(link)
    if addBox and addBox:HasFocus() and type(link) == "string" then
        local id = link:match("item:(%d+)")
        if id then
            addBox:SetText("")
            addBox:ClearFocus()
            Ed.AddItem(tonumber(id))
        end
    end
end
-- Retail moved the function around over the years: hook whichever exists.
if rawget(_G, "ChatEdit_InsertLink") then hooksecurefunc("ChatEdit_InsertLink", OnInsertLink) end
local CFU = rawget(_G, "ChatFrameUtil")
if type(CFU) == "table" and CFU.InsertLink then hooksecurefunc(CFU, "InsertLink", OnInsertLink) end

local function ReceiveCursorItem()
    local kind, id = GetCursorInfo()
    if kind == "item" and id then
        ClearCursor()
        Ed.AddItem(id)
        return true
    end
    return false
end

-------------------------------------------------------------------------------
-- Left: lists
-------------------------------------------------------------------------------
local function ListButton(i)
    local b = CreateFrame("Button", nil, listContent)
    b:SetHeight(22)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * 23)
    b:SetPoint("RIGHT", listContent, "RIGHT", 0, 0)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 0.82, 0, 0.18)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b:SetScript("OnClick", function(self) selectedKey = self.key; Ed.Refresh() end)
    listButtons[i] = b
    return b
end

-------------------------------------------------------------------------------
-- Right: entries
-------------------------------------------------------------------------------
local function EntryIndexAtCursor()
    local _, y = GetCursorPosition()
    local scale = entryContent:GetEffectiveScale()
    y = y / scale
    local top = entryContent:GetTop()
    if not top then return nil end
    return math.floor((top - y) / ROW_H) + 1
end

local function EntryRow(i)
    local r = CreateFrame("Button", nil, entryContent)
    r:SetHeight(ROW_H - 2)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", entryContent, "RIGHT", 0, 0)
    r:RegisterForDrag("LeftButton")
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.05 or 0)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.10)
    r.dropMark = r:CreateTexture(nil, "BORDER")
    r.dropMark:SetAllPoints()
    r.dropMark:SetColorTexture(1, 0.82, 0, 0.30)
    r.dropMark:Hide()

    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ROW_H - 4, ROW_H - 4)
    r.icon:SetPoint("LEFT", 2, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetWidth(196)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)

    r.qty = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
    r.qty:SetSize(40, 18)
    r.qty:SetPoint("LEFT", r, "LEFT", 236, 0)
    r.qty:SetAutoFocus(false)
    r.qty:SetNumeric(true)
    r.qty:SetMaxLetters(4)
    local function commitQty(self)
        local l = SelectedList()
        -- empty box: back to automatic (max stack size)
        local v = self:GetText() ~= "" and self:GetNumber() or nil
        if l and r.itemID then Core.SetQty(l, r.itemID, v); M().Touch(selectedKey) end
        self:ClearFocus()
    end
    r.qty:SetScript("OnEnterPressed", commitQty)
    r.qty:SetScript("OnEditFocusLost", function(self)
        local l = SelectedList()
        local e = l and r.itemID and Core.FindEntry(l, r.itemID)
        local v = self:GetText() ~= "" and self:GetNumber() or nil
        if e and v ~= nil and v ~= Core.WantOf(e) then Core.SetQty(l, r.itemID, v); M().Touch(selectedKey)
        elseif e and v == nil and e.qty ~= nil then Core.SetQty(l, r.itemID, nil); M().Touch(selectedKey) end
    end)

    -- shown in the AH panel and searched (unticked: bar only, e.g. bind-on-pickup trinkets)
    r.ah = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.ah:SetSize(22, 22)
    r.ah:SetPoint("LEFT", r, "LEFT", 288, 0)
    r.ah:SetScript("OnClick", function(self)
        if not r.itemID then return end
        local l = M().GetList(selectedKey)
        if l and Core.SetAtAH(l, r.itemID, self:GetChecked() and true or false) then M().Touch(selectedKey) end
    end)
    r.ah:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.ED_AH_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r.ah:SetScript("OnLeave", function() GameTooltip:Hide() end)

    r.bar = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.bar:SetSize(22, 22)
    r.bar:SetPoint("LEFT", r, "LEFT", 330, 0)
    r.bar:SetScript("OnClick", function(self)
        local l = SelectedList()
        if l and r.itemID then Core.SetBar(l, r.itemID, self:GetChecked()); M().Touch(selectedKey) end
    end)

    r.warn = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
    r.warn:SetSize(40, 18)
    r.warn:SetPoint("LEFT", r, "LEFT", 380, 0)
    r.warn:SetAutoFocus(false)
    r.warn:SetMaxLetters(4)
    local function commitWarn(self)
        local l = SelectedList()
        if not (l and r.itemID) then return end
        local t = self:GetText()
        local sec = (t ~= "" and Core.ParseTime(t)) or nil
        local e = Core.FindEntry(l, r.itemID)
        if e and e.warn ~= sec then Core.SetWarn(l, r.itemID, sec); M().Touch(selectedKey) end
    end
    r.warn:SetScript("OnEnterPressed", function(self) commitWarn(self); self:ClearFocus() end)
    r.warn:SetScript("OnEditFocusLost", commitWarn)

    r.del = CreateFrame("Button", nil, r, "UIPanelCloseButton")
    r.del:SetSize(24, 24)
    r.del:SetPoint("LEFT", r, "LEFT", 432, 0)
    r.del:SetScript("OnClick", function()
        local l = SelectedList()
        if l and r.itemID and Core.RemoveEntry(l, r.itemID) then M().Touch(selectedKey) end
    end)

    r:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetItemByID(self.itemID)
        if self.conflicts and #self.conflicts > 0 then
            local names = {}
            for _, id in ipairs(self.conflicts) do names[#names + 1] = NS.ItemLabel(id) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format(L.ED_CONFLICT, table.concat(names, ", ")), 1, 0.6, 0.2, true)
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnDragStart", function(self) Ed.BeginDrag(self) end)
    r:SetScript("OnDragStop", function() Ed.EndDrag() end)
    r:SetScript("OnReceiveDrag", ReceiveCursorItem)
    entryRows[i] = r
    return r
end


-- Places entry row i in display slot `slot` (1-based).
local function PlaceRow(r, slot)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", entryContent, "TOPLEFT", 0, -(slot - 1) * ROW_H)
    r:SetPoint("RIGHT", entryContent, "RIGHT", 0, 0)
end

-- Drag and drop with a live preview (author, 2026-12-07): while dragging, the other rows slide
-- to where they will end up, the dragged row sits in its future slot with a gold frame, and a
-- ghost (icon + name) follows the cursor. Nothing changes in the list until the drop.
local ghost
local function Ghost()
    if ghost then return ghost end
    ghost = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    ghost:SetSize(260, ROW_H)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    ghost:SetBackdropColor(0.1, 0.1, 0.1, 0.85)
    ghost:SetBackdropBorderColor(1, 0.82, 0, 1)
    ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
    ghost.icon:SetSize(ROW_H - 4, ROW_H - 4)
    ghost.icon:SetPoint("LEFT", 2, 0)
    ghost.text = ghost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ghost.text:SetPoint("LEFT", ghost.icon, "RIGHT", 6, 0)
    ghost:Hide()
    return ghost
end

local function ApplyPreview()
    if not drag then return end
    local n = 0
    for _, r in ipairs(entryRows) do if r:IsShown() and r.itemID then n = n + 1 end end
    local to = EntryIndexAtCursor() or drag.from
    to = math.max(1, math.min(n, to))
    if to == drag.to then return end
    drag.to = to
    local slots = Core.PreviewSlots(n, drag.from, to)
    for i = 1, n do
        local r = entryRows[i]
        PlaceRow(r, slots[i])
        r.dropMark:SetShown(i == drag.from)
    end
end

function Ed.BeginDrag(row)
    drag = { from = row.index, to = nil }
    row:SetAlpha(0.6)
    local g = Ghost()
    g.icon:SetTexture(NS.ItemIcon(row.itemID) or 134400)
    g.text:SetText(NS.ItemLabel(row.itemID))
    g:Show()
    g:SetScript("OnUpdate", function(self)
        local x, y = GetCursorPosition()
        local sc = UIParent:GetEffectiveScale()
        self:ClearAllPoints()
        self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / sc + 12, y / sc)
        ApplyPreview()
    end)
    ApplyPreview()
end

function Ed.EndDrag()
    if ghost then ghost:Hide(); ghost:SetScript("OnUpdate", nil) end
    if not drag then return end
    local from, to = drag.from, drag.to or drag.from
    drag = nil
    for i, r in ipairs(entryRows) do
        r:SetAlpha(1)
        r.dropMark:Hide()
        PlaceRow(r, i)
    end
    local l = SelectedList()
    if l and Core.MoveEntry(l, from, to) then M().Touch(selectedKey) end
end

-------------------------------------------------------------------------------
-- Catalog picker
-------------------------------------------------------------------------------

local function BuildCatalog()
    if catalogFrame then return end
    local c = CreateFrame("Frame", "sado_ConsoCatalog", frame, "BackdropTemplate")
    c:SetSize(330, H)
    c:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, 0)
    c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    c:SetBackdropColor(0.06, 0.06, 0.08, 1)
    c:EnableMouse(true)
    c.title = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.title:SetPoint("TOPLEFT", 10, -10)
    c.title:SetText(L.ED_CATALOG)
    local close = CreateFrame("Button", nil, c, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    c.filter = CreateFrame("EditBox", nil, c, "InputBoxTemplate")
    c.filter:SetSize(200, 20)
    c.filter:SetPoint("TOPLEFT", 16, -32)
    c.filter:SetAutoFocus(false)
    c.filter:SetScript("OnTextChanged", function() Ed.RefreshCatalog() end)
    c.filter:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    c.scroll = CreateFrame("ScrollFrame", nil, c, "UIPanelScrollFrameTemplate")
    c.scroll:SetPoint("TOPLEFT", 8, -58)
    c.scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    c.content = CreateFrame("Frame", nil, c.scroll)
    c.content:SetSize(290, 10)
    c.scroll:SetScrollChild(c.content)
    c.rows = {}
    catalogFrame = c
end

function Ed.RefreshCatalog()
    local c = catalogFrame
    if not c or not c:IsShown() then return end
    local needle = (c.filter:GetText() or ""):lower()
    local l = SelectedList()
    -- one block per stacking slot (author, 2026-12-07): items of a block do not add up
    local lines = {}
    for _, line in ipairs(Core.CatalogLines(function(id, ce)
        local n = NS.Env.ItemName(id) or ce.en or tostring(id)
        if needle == "" or n:lower():find(needle, 1, true) then return n end
    end)) do
        if line.section then
            lines[#lines + 1] = { header = "|cffffd100" .. (L["SEC_" .. line.section] or line.section) .. "|r" }
            -- rawget: L answers its own key name for a missing text (only some sections have a note)
            local note = rawget(L, "SEC_" .. line.section .. "_NOTE")
            if note and needle == "" then lines[#lines + 1] = { header = "|cff8899aa" .. note .. "|r", note = note } end
        elseif line.slot then
            local t = "   |cffeeeeee" .. (L["SLOT_" .. line.slot] or line.slot) .. "|r"
            if line.count > 1 and not Core.NO_CONFLICT[line.slot] then t = t .. " |cff999999(" .. L.SLOT_ONE_OF .. ")|r" end
            lines[#lines + 1] = { header = t }
        else
            lines[#lines + 1] = line
        end
    end
    for i, line in ipairs(lines) do
        local r = c.rows[i]
        if not r then
            r = CreateFrame("Button", nil, c.content)
            r:SetHeight(20)
            r:SetPoint("TOPLEFT", 0, -(i - 1) * 21)
            r:SetPoint("RIGHT", c.content, "RIGHT", 0, 0)
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints()
            r.hl:SetColorTexture(1, 1, 1, 0.08)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", 2, 0)
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.text:SetPoint("LEFT", 24, 0)
            r.text:SetPoint("RIGHT", -4, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r:SetScript("OnClick", function(self) if self.itemID then Ed.AddItem(self.itemID) end end)
            r:SetScript("OnEnter", function(self)
                if self.note then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(self.note, 1, 1, 1, 1, true)
                    GameTooltip:Show()
                    return
                end
                if not self.itemID then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.itemID)
                local ce = Core.CatalogEntry(self.itemID)
                if ce and ce.note then GameTooltip:AddLine(NS.CatalogText(ce, "note"), 0.5, 0.8, 1, true) end
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
            c.rows[i] = r
        end
        if line.header then
            r.itemID = nil
            r.icon:Hide()
            r.text:SetPoint("LEFT", 4, 0)
            r.text:SetText(line.header)
            r.note = line.note
        else
            r.itemID = line.id
            r.icon:Show()
            r.icon:SetTexture(NS.ItemIcon(line.id) or 134400)
            r.text:SetPoint("LEFT", 24, 0)
            r.note = nil
            r.text:SetPoint("LEFT", 24, 0)
            local inList = l and Core.FindEntry(l, line.id)
            local also = ""
            if line.also and #line.also > 0 then
                local names = {}
                for _, x in ipairs(line.also) do names[#names + 1] = L["SLOT_" .. x] or x end
                also = " |cff999999(" .. string.format(L.SLOT_ALSO, table.concat(names, ", ")) .. ")|r"
            end
            r.text:SetText(NS.ItemLabel(line.id) .. also .. (inList and " |cff33ff33(+)|r" or ""))
        end
        r:Show()
    end
    for i = #lines + 1, #c.rows do c.rows[i]:Hide() end
    c.content:SetHeight(math.max(10, #lines * 21))
end

-------------------------------------------------------------------------------
-- Frame
-------------------------------------------------------------------------------
local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 96, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function Label(parent, text, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormalSmall")
    fs:SetText(text)
    return fs
end

local function NumberBox(parent, w, get, set)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(w, 18)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(3)
    e.Load = function(self) self:SetText(tostring(get() or "")) end
    local function commit(self)
        local v = self:GetNumber()
        if v and v > 0 then set(v) end
        self:Load()
    end
    e:SetScript("OnEnterPressed", function(self) commit(self); self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", commit)
    return e
end

-------------------------------------------------------------------------------
-- Bar transparency submenu (author, 2026-12-08): default opacity plus one per zone context,
-- applied while the mouse is not over the bar. An empty context box = same as default.
-------------------------------------------------------------------------------

local alphaFrame
local ALPHA_ROWS = { { "default", "ALPHA_DEFAULT" }, { "world", "ALPHA_WORLD" }, { "rest", "ALPHA_REST" },
    { "dungeon", "ALPHA_DUNGEON" }, { "raid", "ALPHA_RAID" } }

-- commits one opacity box: "" = nil (default: back to 100), else clamped to 0..100
function Ed.SetAlphaValue(key, text)
    local b = M().CharDB().bar
    b.alpha = b.alpha or { default = 100 }
    local v = tonumber(text)
    if not v then
        b.alpha[key] = (key == "default") and 100 or nil
    else
        b.alpha[key] = math.max(0, math.min(100, math.floor(v)))
    end
    if NS.Bar and NS.Bar.UpdateAlpha then NS.Bar.UpdateAlpha(true) end
end

local function PlaceAlphaFrame()
    alphaFrame:ClearAllPoints()
    -- left of the editor (the catalog opens on its right); on the right when no room on the left
    local left = frame:GetLeft()
    if left and left < alphaFrame:GetWidth() + 4 then
        if catalogFrame then catalogFrame:Hide() end
        alphaFrame:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 2, 0)
    else
        alphaFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -2, 0)
    end
end

local function BuildAlpha()
    if alphaFrame then return end
    local a = CreateFrame("Frame", "sado_ConsoAlpha", frame, "BackdropTemplate")
    a:SetSize(250, 214)
    a:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    a:SetBackdropColor(0.06, 0.06, 0.08, 1)
    a:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    a:EnableMouse(true)
    a.title = a:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    a.title:SetPoint("TOPLEFT", 10, -10)
    a.title:SetText(L.ALPHA_TITLE)
    local close = CreateFrame("Button", nil, a, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    a.hint = a:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    a.hint:SetPoint("TOPLEFT", 10, -30)
    a.hint:SetWidth(230)
    a.hint:SetJustifyH("LEFT")
    a.hint:SetText(L.ALPHA_HINT)
    a.boxes = {}
    for i, r in ipairs(ALPHA_ROWS) do
        local key = r[1]
        local y = -70 - (i - 1) * 26
        local lab = a:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lab:SetPoint("TOPLEFT", 14, y - 3)
        lab:SetText(L[r[2]])
        local e = CreateFrame("EditBox", nil, a, "InputBoxTemplate")
        e:SetSize(40, 18)
        e:SetPoint("TOPLEFT", 150, y)
        e:SetAutoFocus(false)
        e:SetNumeric(true)
        e:SetMaxLetters(3)
        e.key = key
        e.Load = function(self)
            local al = M().CharDB().bar.alpha or {}
            local v = al[key]
            if key == "default" then v = v or 100 end
            self:SetText(v and tostring(v) or "")
        end
        local function commit(self) Ed.SetAlphaValue(key, self:GetText()); self:Load() end
        e:SetScript("OnEnterPressed", function(self) commit(self); self:ClearFocus() end)
        e:SetScript("OnEditFocusLost", commit)
        e:SetScript("OnEscapePressed", function(self) self:Load(); self:ClearFocus() end)
        local pct = a:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pct:SetPoint("LEFT", e, "RIGHT", 4, 0)
        pct:SetText("%")
        a.boxes[i] = e
    end
    a:Hide()
    alphaFrame = a
end

function Ed.ToggleAlpha()
    BuildAlpha()
    if alphaFrame:IsShown() then alphaFrame:Hide(); return end
    PlaceAlphaFrame()
    for _, e in ipairs(alphaFrame.boxes) do e:Load() end
    alphaFrame:Show()
end

-- test hooks
function Ed.AlphaFrame() return alphaFrame end
function Ed.AlphaButton() return frame and frame.alphaBtn end

local SHOW_MODES = { "always", "instance", "nocombat", "never" }
local SHOW_LABEL = { always = "ED_SHOW_ALWAYS", instance = "ED_SHOW_INSTANCE", nocombat = "ED_SHOW_NOCOMBAT", never = "ED_SHOW_NEVER" }

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "sado_ConsoEditor", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    frame:SetBackdropColor(0.06, 0.06, 0.08, 1)
    frame:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    NS.CloseOnEscape(frame)

    local title = Label(frame, L.ED_TITLE, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)

    -- left column: lists
    local lh = Label(frame, L.ED_LISTS)
    lh:SetPoint("TOPLEFT", 14, -38)
    listScroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 10, -54)
    listScroll:SetSize(LEFT_W - 26, 200)
    listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(LEFT_W - 30, 10)
    listScroll:SetScrollChild(listContent)

    local bx, by = 12, -262
    local function place(b, col, row) b:SetPoint("TOPLEFT", frame, "TOPLEFT", bx + col * 98, by - row * 25) end
    local bNew = Button(frame, L.ED_NEW, 94, function()
        TextPopup(L.ED_RENAME_TIP, L.ED_NEW_NAME, false, function(v)
            if v and v ~= "" then selectedKey = M().AddList(Core.NewList(v)); Ed.Refresh() end
        end)
    end)
    place(bNew, 0, 0)
    local bCopy = Button(frame, L.ED_COPY, 94, function()
        local l = SelectedList()
        if l then selectedKey = M().AddList(Core.CopyList(l, l.name .. L.ED_COPY_SUFFIX)); Ed.Refresh() end
    end)
    place(bCopy, 1, 0)
    local bRename = Button(frame, L.ED_RENAME, 94, function()
        local l = SelectedList()
        if not l then return end
        TextPopup(L.ED_RENAME_TIP, l.name, false, function(v)
            if v and v ~= "" then l.name = v; M().Touch(selectedKey) end
        end)
    end)
    place(bRename, 0, 1)
    local bDelete = Button(frame, L.ED_DELETE, 94, function()
        local l = SelectedList()
        if not l then return end
        if deleteArmed ~= selectedKey then
            -- first click: the button asks to confirm for 4 s
            DisarmDelete()
            deleteArmed = selectedKey
            frame.deleteBtn:SetText(L.ED_DELETE_CONFIRM)
            NS.Print(string.format(L.ED_CONFIRM_DELETE, l.name))
            deleteTimer = C_Timer.NewTimer(4, function() deleteTimer = nil; DisarmDelete(frame.deleteBtn) end)
            return
        end
        DisarmDelete(frame.deleteBtn)
        local ok, err = M().DeleteList(selectedKey)
        if not ok then NS.Print(err) end
        selectedKey = nil
        Ed.Refresh()
    end)
    frame.deleteBtn = bDelete
    place(bDelete, 1, 1)
    local bExport = Button(frame, L.ED_EXPORT, 94, function()
        local l = SelectedList()
        if l then TextPopup(L.ED_EXPORT_TIP, Core.Export(l), true, nil) end
    end)
    place(bExport, 0, 2)
    local bImport = Button(frame, L.ED_IMPORT, 94, function()
        TextPopup(L.ED_IMPORT_TIP, "", true, function(v)
            local list, err = Core.Import(v)
            if not list then NS.Print(L[err] or err); return end
            selectedKey = M().AddList(list)
            NS.Print(string.format(L.IMPORT_OK, list.name, #list.entries))
            Ed.Refresh()
        end)
    end)
    place(bImport, 1, 2)
    local bReset = Button(frame, L.ED_RESET, 192, function()
        if selectedKey then M().ResetToPreset(selectedKey) end
    end)
    place(bReset, 0, 3)
    local bUse = Button(frame, L.ED_USE_FOR_SPEC, 192, function()
        if selectedKey then M().SetActiveForSpec(selectedKey) end
    end)
    place(bUse, 0, 4)

    -- options (left, bottom)
    local oy = -400
    local o1 = Label(frame, L.ED_DEFAULT_WARN); o1:SetPoint("TOPLEFT", 14, oy)
    frame.warnBox = NumberBox(frame, 34, function() return math.floor((M().Options().defaultWarn or 300) / 60) end,
        function(v) M().Options().defaultWarn = v * 60; NS.Bar.UpdateAll() end)
    frame.warnBox:SetPoint("TOPLEFT", 160, oy + 3)
    local o2 = Label(frame, L.ED_BAR_SIZE); o2:SetPoint("TOPLEFT", 14, oy - 20)
    frame.sizeBox = NumberBox(frame, 34, function() return M().CharDB().bar.size end,
        function(v) M().CharDB().bar.size = math.max(16, math.min(64, v)); NS.Bar.Rebuild() end)
    frame.sizeBox:SetPoint("TOPLEFT", 160, oy - 17)
    local o3 = Label(frame, L.ED_BAR_PERROW); o3:SetPoint("TOPLEFT", 14, oy - 40)
    frame.rowBox = NumberBox(frame, 34, function() return M().CharDB().bar.perRow end,
        function(v) M().CharDB().bar.perRow = math.max(1, math.min(40, v)); NS.Bar.Rebuild() end)
    frame.rowBox:SetPoint("TOPLEFT", 160, oy - 37)
    -- reagents are bought unless crafting them saves at least this % of the finished cost (author, 2026-12-07)
    local o4 = Label(frame, L.ED_REAGENT_PCT); o4:SetPoint("TOPLEFT", 14, oy - 60)
    o4:SetWidth(142); o4:SetJustifyH("LEFT"); o4:SetWordWrap(false)
    frame.pctBox = NumberBox(frame, 34, function() return M().Options().reagentCraftPct or Core.REAGENT_CRAFT_PCT end,
        function(v) M().Options().reagentCraftPct = math.min(100, v); if NS.AH then NS.AH.Refresh() end
            if NS.Plan then NS.Plan.Refresh() end end)
    frame.pctBox:SetPoint("TOPLEFT", 160, oy - 57)
    frame.pctBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.ED_REAGENT_PCT_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame.pctBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.showBtn = Button(frame, "", 192, function()
        local b = M().CharDB().bar
        local idx = 1
        for i, m in ipairs(SHOW_MODES) do if m == b.show then idx = i end end
        b.show = SHOW_MODES[idx % #SHOW_MODES + 1]
        NS.Bar.Rebuild()
        Ed.Refresh()
    end)
    frame.showBtn:SetPoint("TOPLEFT", 12, oy - 78)
    -- with several specs: current spec only / one merged bar / one bar per spec (author, 2026-12-08)
    frame.modeBtn = Button(frame, "", 192, function()
        local b = M().CharDB().bar
        local modes = NS.Setup.MODES
        local idx = 1
        for i, m in ipairs(modes) do if m == (b.mode or "active") then idx = i end end
        M().SetBarMode(modes[idx % #modes + 1])
        Ed.Refresh()
    end)
    frame.modeBtn:SetPoint("TOPLEFT", 12, oy - 102)
    frame.alphaBtn = Button(frame, L.ED_ALPHA_BTN, 192, function() Ed.ToggleAlpha() end)
    frame.alphaBtn:SetPoint("TOPLEFT", 12, oy - 126)

    -- lock/unlock toggle for the bar (author, 2026-12-07); label shows the action it performs
    frame.lockBtn = Button(frame, "", 150, function()
        M().SetBarLocked(not M().CharDB().bar.locked)
    end)
    frame.lockBtn:SetPoint("TOPLEFT", LEFT_W + 10, -(H - 34))
    frame.ahAuto = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.ahAuto:SetSize(22, 22)
    frame.ahAuto:SetPoint("LEFT", frame.lockBtn, "RIGHT", 16, 0)
    frame.ahAuto:SetScript("OnClick", function(self) M().Options().ahAuto = self:GetChecked() and true or false end)
    local ahL = Label(frame, L.ED_AH_AUTO, "GameFontHighlightSmall"); ahL:SetPoint("LEFT", frame.ahAuto, "RIGHT", 2, 0)
    frame.setupBtn = Button(frame, L.ED_SETUP_BTN, 120, function() NS.Setup.Show() end)
    frame.setupBtn:SetPoint("BOTTOMRIGHT", -12, 12)

    -- right column: entries
    local rx = LEFT_W + 12
    frame.listTitle = Label(frame, "", "GameFontNormal")
    frame.listTitle:SetPoint("TOPLEFT", rx, -38)
    frame.listTitle:SetPoint("RIGHT", -120, 0)
    frame.listTitle:SetJustifyH("LEFT")
    local bCat = Button(frame, L.ED_CATALOG, 96, function()
        BuildCatalog()
        catalogFrame:SetShown(not catalogFrame:IsShown())
        Ed.RefreshCatalog()
    end)
    bCat:SetPoint("TOPRIGHT", -14, -34)

    addBox = CreateFrame("EditBox", "sado_ConsoAddBox", frame, "InputBoxTemplate")
    addBox:SetSize(330, 20)
    addBox:SetPoint("TOPLEFT", rx + 6, -62)
    addBox:SetAutoFocus(false)
    addBox.hint = addBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    addBox.hint:SetPoint("LEFT", 2, 0)
    addBox.hint:SetText(L.ED_ADD_HINT)
    addBox:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    addBox:SetScript("OnEnterPressed", function(self)
        local id = ItemIDFromText(self:GetText())
        self:SetText("")
        self:ClearFocus()
        Ed.AddItem(id)
    end)
    addBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    addBox:SetScript("OnReceiveDrag", ReceiveCursorItem)
    addBox:SetScript("OnMouseDown", function() ReceiveCursorItem() end)
    local bAdd = Button(frame, L.ED_ADD, 80, function()
        if not ReceiveCursorItem() then
            local id = ItemIDFromText(addBox:GetText())
            addBox:SetText("")
            Ed.AddItem(id)
        end
    end)
    bAdd:SetPoint("LEFT", addBox, "RIGHT", 6, 0)

    local hy = -88
    local c1 = Label(frame, L.ED_COL_ITEM); c1:SetPoint("TOPLEFT", rx + 30, hy)
    local c2 = Label(frame, L.ED_COL_QTY); c2:SetPoint("TOPLEFT", rx + 232, hy)
    local c5 = Label(frame, L.ED_COL_AH); c5:SetPoint("TOPLEFT", rx + 290, hy)
    local c3 = Label(frame, L.ED_COL_BAR); c3:SetPoint("TOPLEFT", rx + 328, hy)
    local c4 = Label(frame, L.ED_COL_WARN); c4:SetPoint("TOPLEFT", rx + 372, hy)

    entryScroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    entryScroll:SetPoint("TOPLEFT", rx, -104)
    entryScroll:SetPoint("BOTTOMRIGHT", -30, 42)
    entryContent = CreateFrame("Frame", nil, entryScroll)
    entryContent:SetSize(W - rx - 40, 10)
    entryScroll:SetScrollChild(entryContent)
    entryContent:EnableMouse(true)
    entryContent:SetScript("OnReceiveDrag", ReceiveCursorItem)

    frame:SetScript("OnShow", function() Ed.Refresh() end)
    frame:Hide()
end

function Ed.Refresh()
    if not frame or not frame:IsShown() then return end
    local activeKey = M().ActiveKey()
    if not selectedKey or not M().GetList(selectedKey) then selectedKey = activeKey end
    -- lists
    local keys = M().SortedKeys()
    for i, k in ipairs(keys) do
        local b = listButtons[i] or ListButton(i)
        local l = M().GetList(k)
        b.key = k
        b.text:SetText((l.name or "?") .. (k == activeKey and (" |cff33ff33(" .. L.ED_ACTIVE .. ")|r") or ""))
        b.bg:SetShown(k == selectedKey)
        b:Show()
    end
    for i = #keys + 1, #listButtons do listButtons[i]:Hide() end
    listContent:SetHeight(math.max(10, #keys * 23))
    -- entries
    local l = SelectedList()
    frame.listTitle:SetText(l and l.name or "")
    local entries = l and l.entries or {}
    for i, e in ipairs(entries) do
        local r = entryRows[i] or EntryRow(i)
        r.index, r.itemID = i, e.id
        r.icon:SetTexture(NS.ItemIcon(e.id) or 134400)
        -- items of the list that do not stack with this one (same slot): orange + tooltip
        r.conflicts = Core.SlotConflicts(l, e.id)
        r.name:SetText((#r.conflicts > 0 and "|cffff9933!|r " or "") .. NS.ItemLabel(e.id))
        if not r.qty:HasFocus() then
            r.qty:SetText(tostring(Core.WantOf(e)))
            -- grey = automatic (max stack size), white = the player's number
            if e.qty then r.qty:SetTextColor(1, 1, 1) else r.qty:SetTextColor(0.6, 0.6, 0.6) end
        end
        r.bar:SetChecked(e.bar and true or false)
        r.ah:SetChecked(Core.AtAH(e))
        if not r.warn:HasFocus() then r.warn:SetText(e.warn and tostring(math.floor(e.warn / 60)) or "") end
        r:Show()
    end
    for i = #entries + 1, #entryRows do entryRows[i]:Hide(); entryRows[i].itemID = nil end
    entryContent:SetHeight(math.max(10, #entries * ROW_H))
    -- options
    frame.warnBox:Load(); frame.sizeBox:Load(); frame.rowBox:Load(); frame.pctBox:Load()
    frame.showBtn:SetText(L.ED_BAR_SHOW .. ": " .. L[SHOW_LABEL[M().CharDB().bar.show] or "ED_SHOW_ALWAYS"])
    frame.lockBtn:SetText(M().CharDB().bar.locked and L.ED_BAR_UNLOCK_BTN or L.ED_BAR_LOCK_BTN)
    frame.modeBtn:SetText(L.ED_BAR_MODE .. ": " .. L[NS.Setup.MODE_LABEL[M().CharDB().bar.mode or "active"] or "BAR_MODE_ACTIVE"])
    frame.ahAuto:SetChecked(M().Options().ahAuto)
    Ed.RefreshCatalog()
end

function Ed.ShowCatalog()
    BuildCatalog()
    catalogFrame:Show()
    Ed.RefreshCatalog()
end

-- test hook: texts of the catalog lines shown
function Ed.CatalogTexts()
    local out = {}
    if catalogFrame then
        for _, r in ipairs(catalogFrame.rows) do if r:IsShown() then out[#out + 1] = r.text:GetText() end end
    end
    return out
end

-- test hook: the lock/unlock toggle button (nil before the editor is built)
-- test hook: select a list
function Ed.Select(key) selectedKey = key; Ed.Refresh() end

function Ed.LockButton() return frame and frame.lockBtn end
function Ed.ModeButton() return frame and frame.modeBtn end

function Ed.Show(itemID)
    Build()
    -- never on top of the setup wizard (author, 2026-12-08)
    local wiz = rawget(_G, "sado_ConsoSetup")
    if wiz and wiz:IsShown() then
        if NS.Setup then NS.Setup.reopenEditor = false end
        wiz:Hide()
    end
    frame:Show()
    if itemID then
        selectedKey = M().ActiveKey()
    end
    Ed.Refresh()
end

function Ed.Toggle()
    Build()
    if frame:IsShown() then frame:Hide() else Ed.Show() end
end
