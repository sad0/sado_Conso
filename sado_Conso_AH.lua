-- sado_Conso_AH.lua
-- The panel docked to the right of the auction house: one row per consumable of the active
-- list. Row = icon (have / wanted), name, AH price of the finished item, crafting cost from
-- its reagents (recursive, each reagent at its cheapest: AH, merchant or crafted), and the
-- difference, green when crafting is cheaper, red when buying is.
-- Click: Auctionator searches the item + every reagent (API v1 MultiSearchExact, localized
-- names from the client). Shift-click: the item alone. Right-click: open the list editor.
-- Clicking also opens the "Cheapest way" window (sado_Conso_Plan.lua) docked to its right.
-- The panel can be dragged by its background; it goes back to its docked place each time it
-- opens (author, 2026-12-07).
-- Prices refresh when Auctionator's database changes (RegisterForDBUpdate) and every 2 s
-- while the panel is shown.

local _, NS = ...
local Core, L = NS.Core, NS.L
local AH = {}
NS.AH = AH

local WIDTH, ROW_H, HEADER_H = 340, 38, 58
local panel, rows, content, scroll = nil, {}, nil, nil
local dbHooked = false

local function AHFrame()
    local f = rawget(_G, "AuctionHouseFrame")
    if f and f:IsShown() then return f end
    local g = rawget(_G, "AuctionFrame")
    if g and g:IsShown() then return g end
    return f or g
end

-------------------------------------------------------------------------------
-- Search
-------------------------------------------------------------------------------
local pendingSearch
-- qtyMap: { [itemID] = quantity } -> Auctionator's buy dialog opens with that quantity
-- (MultiSearchAdvanced "quantity" field, Auctionator 358 Source/Search/Advanced.lua). Without
-- it, or with an older Auctionator: plain exact search.
local function RunSearch(ids, qtyMap)
    local A = NS.AuctionatorAPI()
    if not A or not A.MultiSearchExact then NS.Print(L.AH_NEED_AUCTIONATOR); return end
    local _, missing = Core.SearchTerms(ids)
    if #missing > 0 then
        -- names not cached yet: they were requested, retry once shortly
        if pendingSearch ~= ids then
            pendingSearch = ids
            C_Timer.After(0.7, function()
                if pendingSearch == ids then pendingSearch = nil; RunSearch(ids, qtyMap) end
            end)
            return
        end
        NS.Print(L.AH_NAMES_LOADING)
    end
    local ok, err
    local adv, _, clean = Core.SearchTermsAdvanced(ids, qtyMap)
    if qtyMap and A.MultiSearchAdvanced and clean then
        if #adv == 0 then return end
        ok, err = pcall(A.MultiSearchAdvanced, NS.Main.CALLER, adv)
    else
        local terms = Core.SearchTerms(ids)
        if #terms == 0 then return end
        ok, err = pcall(A.MultiSearchExact, NS.Main.CALLER, terms)
    end
    if not ok then NS.Print(tostring(err)) end
end

-- qty: how many of itemID are wanted (default 1); reagents get what crafting them needs
-- reagents the player already owns in full are left out (Core.DropOwned)
function AH.SearchItem(itemID, withReagents, qty)
    local q = Core.SearchQuantities(itemID, qty or 1, withReagents)
    RunSearch(Core.DropOwned(Core.SearchIDs(itemID, withReagents), q), q)
end

function AH.SearchList()
    local l = NS.Main.ActiveList()
    if not l then return end
    local q = Core.SearchQuantitiesForList(l, true, 1)
    RunSearch(Core.DropOwned(Core.SearchIDsForList(l, true), q), q)
end

-------------------------------------------------------------------------------
-- Tooltip: the recipe tree with prices
-------------------------------------------------------------------------------
local SRC = { ah = "TIP_AH", vendor = "TIP_VENDOR", craft = "TIP_CRAFT" }

local function AddNode(tt, node, indent)
    for _, ch in ipairs(node.children or {}) do
        local left = string.rep("   ", indent) .. ch.qty .. "x " .. NS.ItemLabel(ch.id)
        local right
        if ch.cost then
            right = Core.Money(ch.cost * ch.qty, true) .. " |cff999999(" .. L[SRC[ch.source] or "TIP_AH"] .. ")|r"
        else
            right = "|cffff5555" .. L.TIP_NOPRICE .. "|r"
        end
        tt:AddDoubleLine(left, right)
        if ch.craftSkipped then
            tt:AddLine(string.rep("   ", indent + 1) .. string.format(L.TIP_CRAFT_SKIPPED, Core.ReagentCraftPct()), 0.6, 0.6, 0.6)
        end
        if ch.children and ch.source == "craft" then AddNode(tt, ch, indent + 1) end
    end
end

function AH.FillTooltip(tt, itemID, entry)
    local ev = Core.Evaluate(itemID)
    tt:AddLine(" ")
    if entry then
        tt:AddLine(string.format(L.TIP_IN_BAGS, NS.Env.ItemCount(itemID), Core.WantOf(entry)), 0.8, 0.8, 0.8)
    end
    if NS.Stock then NS.Stock.AddTooltip(tt, itemID) end
    tt:AddDoubleLine(L.TIP_AH, ev.ah and Core.Money(ev.ah) or ("|cffff5555" .. L.TIP_NOPRICE .. "|r"))
    if ev.ahAge then
        tt:AddLine(ev.ahAge == 0 and L.AH_AGE_TODAY or string.format(L.AH_AGE, ev.ahAge), 0.6, 0.6, 0.6)
    end
    if ev.node then
        tt:AddDoubleLine(L.TIP_TOTAL, ev.craft and Core.Money(ev.craft) or ("|cffff5555" .. L.TIP_NOPRICE .. "|r"))
        if (ev.node.outQty or 1) > 1 then tt:AddLine(string.format(L.TIP_PER, ev.node.outQty), 0.6, 0.6, 0.6) end
        AddNode(tt, ev.node, 1)
        if ev.margin then
            local col = ev.margin >= 0 and "|cff33ff33" or "|cffff5555"
            tt:AddDoubleLine(L.TIP_MARGIN, col .. Core.MoneyPlain(ev.margin) .. "|r")
        end
    else
        tt:AddLine(L.AH_NOT_CRAFTABLE, 0.6, 0.6, 0.6)
    end
    local ce = Core.CatalogEntry(itemID)
    if ce and ce.src then tt:AddLine(string.format(L.TIP_SOURCE, NS.CatalogText(ce, "src")), 0.6, 0.6, 0.6, true) end
    if ce and ce.note then tt:AddLine(NS.CatalogText(ce, "note"), 0.5, 0.8, 1, true) end
    tt:AddLine(" ")
    tt:AddLine(L.AH_CLICK_TIP, 0.5, 0.5, 0.5, true)
end

-------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------
local function MakeRow(i)
    local r = CreateFrame("Button", nil, content, "BackdropTemplate")
    r:SetHeight(ROW_H - 2)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if r.SetBackdrop then
        r:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        r:SetBackdropColor(1, 1, 1, (i % 2 == 0) and 0.04 or 0.0)
    end
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.12)

    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ROW_H - 6, ROW_H - 6)
    r.icon:SetPoint("LEFT", 3, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.count = r:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, 0)

    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, -1)
    r.name:SetPoint("RIGHT", r, "RIGHT", -96, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)

    r.prices = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.prices:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, 1)
    r.prices:SetPoint("RIGHT", r, "RIGHT", -96, 0)
    r.prices:SetJustifyH("LEFT")
    r.prices:SetWordWrap(false)

    r.margin = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.margin:SetPoint("RIGHT", -6, 0)
    r.margin:SetWidth(92)
    r.margin:SetJustifyH("RIGHT")

    r:SetScript("OnClick", function(self, button)
        if not self.itemID then return end
        if button == "RightButton" then
            if NS.Editor then NS.Editor.Show(self.itemID) end
        else
            -- quantities for ONE item (author, 2026-12-08); the Cheapest way window takes others
            AH.SearchItem(self.itemID, not IsShiftKeyDown(), 1)
            if NS.Plan then NS.Plan.Show(panel, self.itemID, self.entry) end
        end
    end)
    r:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        AH.FillTooltip(GameTooltip, self.itemID, self.entry)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
    return r
end

local function UpdateRow(r, entry)
    local id = entry.id
    r.itemID, r.entry = id, entry
    r.icon:SetTexture(NS.ItemIcon(id) or 134400)
    -- owned: bags + bank + mailbox + AH purchases on their way (author, 2026-12-13)
    local have, want = NS.Env.OwnedCount(id), Core.WantOf(entry)
    r.count:SetText(want > 0 and string.format(L.AH_HAVE, have, want) or (have > 0 and have or ""))
    if want > 0 and have < want then r.count:SetTextColor(1, 0.35, 0.35) else r.count:SetTextColor(1, 1, 1) end
    -- icons always in colour at the AH, even with none in the bags (author, 2026-12-08)
    r.icon:SetDesaturated(false)
    r.name:SetText(NS.ItemLabel(id))

    local ev = Core.Evaluate(id)
    local buy = ev.ah and Core.Money(ev.ah, true) or ("|cff888888" .. L.AH_NO_PRICE .. "|r")
    local txt = L.AH_FINISHED .. " " .. buy
    if ev.craftable then
        local craft = ev.craft and Core.Money(ev.craft, true) or ("|cff888888" .. L.AH_NO_PRICE .. "|r")
        txt = txt .. "   " .. L.AH_REAGENTS .. " " .. craft
    end
    r.prices:SetText(txt)
    local quest = Core.QuestRecipe(id)
    if quest then
        -- quest buff (bind on pickup): the cost of its quest items, no AH price, no margin
        local cost = ev.craft and Core.Money(ev.craft, true) or ("|cff888888" .. L.AH_NO_PRICE .. "|r")
        r.prices:SetText(string.format(L.AH_QUEST, quest.npc) .. " " .. cost)
        r.margin:SetText("")
        r:Show()
        return
    end

    if ev.verdict == "craft" then
        r.margin:SetText("|cff33ff33" .. string.format(L.AH_MARGIN_CRAFT, Core.Money(ev.margin, true)) .. "|r")
    elseif ev.verdict == "buy" then
        r.margin:SetText("|cffff5555" .. string.format(L.AH_MARGIN_BUY, Core.Money(-ev.margin, true)) .. "|r")
    elseif ev.verdict == "even" then
        r.margin:SetText("|cffcccccc" .. L.AH_MARGIN_EVEN .. "|r")
    elseif not ev.craftable then
        r.margin:SetText("|cff777777" .. L.AH_NOT_CRAFTABLE .. "|r")
    else
        r.margin:SetText("")
    end
    r:Show()
end

-------------------------------------------------------------------------------
-- Panel
-------------------------------------------------------------------------------
local function CycleList(dir)
    local keys = NS.Main.SortedKeys()
    local cur = NS.Main.ActiveKey()
    local idx = 1
    for i, k in ipairs(keys) do if k == cur then idx = i end end
    idx = ((idx - 1 + dir) % #keys) + 1
    NS.Main.SetActiveForSpec(keys[idx])
end

local function Build()
    if panel then return end
    panel = CreateFrame("Frame", "sado_ConsoAHPanel", UIParent, "BackdropTemplate")
    panel:SetWidth(WIDTH)
    panel:SetFrameStrata("HIGH")
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    panel:SetBackdropColor(0.06, 0.06, 0.08, 1)
    panel:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    panel:EnableMouse(true)
    -- movable by its background (rows and buttons keep their clicks); not saved: Dock()
    -- puts it back next to the AH each time it opens
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self)
        self:SetHeight(self:GetHeight()) -- keep the docked height once free
        self:StartMoving()
    end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.SetUserPlaced then self:SetUserPlaced(false) end
    end)

    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    panel.title:SetPoint("TOPLEFT", 10, -9)
    panel.title:SetText(L.TITLE)

    panel.close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    panel.close:SetPoint("TOPRIGHT", 0, 0)
    panel.close:SetScript("OnClick", function() panel:Hide() end)

    panel.edit = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.edit:SetSize(74, 20)
    panel.edit:SetPoint("RIGHT", panel.close, "LEFT", -2, 0)
    panel.edit:SetText(L.AH_EDIT)
    panel.edit:SetScript("OnClick", function() if NS.Editor then NS.Editor.Toggle() end end)

    panel.prev = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.prev:SetSize(22, 20)
    panel.prev:SetPoint("TOPLEFT", 8, -32)
    panel.prev:SetText("<")
    panel.prev:SetScript("OnClick", function() CycleList(-1) end)

    panel.next = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.next:SetSize(22, 20)
    panel.next:SetPoint("LEFT", panel.prev, "RIGHT", 2, 0)
    panel.next:SetText(">")
    panel.next:SetScript("OnClick", function() CycleList(1) end)

    panel.listName = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    panel.listName:SetPoint("LEFT", panel.next, "RIGHT", 6, 0)
    panel.listName:SetPoint("RIGHT", panel, "RIGHT", -112, 0)
    panel.listName:SetJustifyH("LEFT")
    panel.listName:SetWordWrap(false)

    panel.searchAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.searchAll:SetSize(100, 20)
    panel.searchAll:SetPoint("TOPRIGHT", -8, -32)
    panel.searchAll:SetText(L.AH_SEARCH_ALL)
    panel.searchAll:SetScript("OnClick", AH.SearchList)
    panel.searchAll:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.AH_SEARCH_ALL_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.searchAll:SetScript("OnLeave", function() GameTooltip:Hide() end)

    scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -HEADER_H)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 36, 10)
    scroll:SetScrollChild(content)

    panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 12, -HEADER_H - 6)
    panel.empty:SetPoint("RIGHT", -12, 0)
    panel.empty:SetJustifyH("LEFT")
    panel.empty:SetText(L.AH_EMPTY)

    local acc = 0
    panel:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc >= 2 then acc = 0; AH.Refresh(); if NS.Plan then NS.Plan.Refresh() end end
    end)
    panel:Hide()
end

local function Dock()
    local ah = AHFrame()
    panel:ClearAllPoints()
    if ah and ah:IsShown() then
        panel:SetPoint("TOPLEFT", ah, "TOPRIGHT", 2, 0)
        panel:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT", 2, 0)
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
        panel:SetHeight(520)
    end
end

function AH.Refresh()
    if not panel or not panel:IsShown() then return end
    local l = NS.Main.ActiveList()
    panel.listName:SetText(l and l.name or "")
    -- bar-only items (bind on pickup, or unticked "AH" in the editor) are not shown here
    local entries = Core.AHEntries(l)
    for i, e in ipairs(entries) do UpdateRow(rows[i] or MakeRow(i), e) end
    for i = #entries + 1, #rows do rows[i]:Hide(); rows[i].itemID = nil end
    content:SetHeight(math.max(10, #entries * ROW_H))
    panel.empty:SetShown(#entries == 0)
end

function AH.Show()
    Build()
    if not dbHooked then
        local A = NS.AuctionatorAPI()
        if A and A.RegisterForDBUpdate then
            dbHooked = pcall(A.RegisterForDBUpdate, NS.Main.CALLER, function()
                AH.Refresh()
                if NS.Plan then NS.Plan.Refresh() end
            end)
        end
    end
    Dock()
    if NS.Plan then NS.Plan.Hide() end
    panel:Show()
    AH.Refresh()
end

function AH.Hide()
    if panel then panel:Hide() end
end

function AH.Toggle()
    if panel and panel:IsShown() then AH.Hide() else AH.Show() end
end

function AH.IsShown() return panel and panel:IsShown() end
function AH.Rows() return rows end
