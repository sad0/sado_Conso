-- sado_Conso_Plan.lua
-- "Cheapest way" window, docked to the right of the AH panel (author, 2026-12-07). Clicking a
-- consumable in the AH panel searches it with Auctionator and opens this window for it: the
-- cheapest way to get the wanted quantity (buy finished, from a merchant, or craft), with the
-- shopping list (each item at its cheapest source, aggregated) and the crafts to do, from
-- Core.CheapestPlan. Prices come from Auctionator's last scan, so the window refreshes when
-- Auctionator's database changes (the search that was just started updates it).
-- Quantity: 1 by default, editable in the window (clicking a line then searches the
-- quantities for that many). Reagents the player owns (bags, bank, mailbox, AH purchases on
-- their way) are taken first and listed under "Already owned".

local _, NS = ...
local Core, L = NS.Core, NS.L
local Plan = {}
NS.Plan = Plan

local WIDTH, LINE_H = 320, 20
local win, content, lines, current = nil, nil, {}, nil

local SRC = { ah = "TIP_AH", vendor = "TIP_VENDOR", craft = "TIP_CRAFT" }
local METHOD = { ah = "PLAN_M_AH", vendor = "PLAN_M_VENDOR", craft = "PLAN_M_CRAFT" }

-- Default quantity: 1 (author, 2026-12-08); the player changes it in the window.
function Plan.DefaultQty()
    return 1
end

local function Line(i)
    local l = lines[i]
    if l then return l end
    l = CreateFrame("Button", nil, content)
    l:SetHeight(LINE_H)
    l:SetPoint("TOPLEFT", 0, -(i - 1) * LINE_H)
    l:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    l.hl = l:CreateTexture(nil, "HIGHLIGHT")
    l.hl:SetAllPoints()
    l.hl:SetColorTexture(1, 0.82, 0, 0.12)
    l.icon = l:CreateTexture(nil, "ARTWORK")
    l.icon:SetSize(LINE_H - 4, LINE_H - 4)
    l.icon:SetPoint("LEFT", 2, 0)
    l.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    l.left = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.left:SetJustifyH("LEFT")
    l.left:SetWordWrap(false)
    l.right = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.right:SetPoint("RIGHT", -4, 0)
    l.right:SetJustifyH("RIGHT")
    l.left:SetPoint("RIGHT", l.right, "LEFT", -6, 0)
    l:SetScript("OnClick", function(self)
        -- that item alone, with the quantity the plan needs
        if self.itemID and NS.AH then NS.AH.SearchItem(self.itemID, false, self.qty) end
    end)
    l:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        if NS.Stock then NS.Stock.AddTooltip(GameTooltip, self.itemID) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.PLAN_CLICK, 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
    end)
    l:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lines[i] = l
    return l
end

-- kind: "head" (section title), "text" (plain line), "item" (icon + clickable)
local function SetLine(i, kind, left, right, itemID, qty)
    local l = Line(i)
    l.itemID = (kind == "item") and itemID or nil
    l.qty = (kind == "item") and qty or nil
    l:EnableMouse(kind == "item")
    l.left:ClearAllPoints()
    if kind == "item" then
        l.icon:SetTexture(NS.ItemIcon(itemID) or 134400)
        l.icon:SetPoint("LEFT", 2, 0)
        l.icon:Show()
        l.left:SetPoint("LEFT", l.icon, "RIGHT", 4, 0)
        l.left:SetFontObject("GameFontHighlightSmall")
    else
        l.icon:Hide()
        l.left:SetPoint("LEFT", 2, 0)
        l.left:SetFontObject(kind == "head" and "GameFontNormal" or "GameFontHighlightSmall")
    end
    l.left:SetPoint("RIGHT", l.right, "LEFT", -6, 0)
    l.left:SetText(left or "")
    l.right:SetText(right or "")
    l:Show()
end

local function Gold(v) return v and Core.Money(v, true) or ("|cffff5555" .. L.AH_NO_PRICE .. "|r") end

function Plan.Refresh()
    if not win or not win:IsShown() or not current then return end
    local id, qty = current.id, current.qty
    win.icon:SetTexture(NS.ItemIcon(id) or 134400)
    win.name:SetText(NS.ItemLabel(id))
    if not win.qty:HasFocus() then win.qty:SetText(tostring(qty)) end

    local p = Core.CheapestPlan(id, qty)
    local n = 0
    local function add(...) n = n + 1; SetLine(n, ...) end

    -- verdict
    local quest = Core.QuestRecipe(id)
    local how = p.method and L[METHOD[p.method]] or ("|cffff5555" .. L.PLAN_M_NONE .. "|r")
    if quest and p.method == "craft" then how = string.format(L.PLAN_M_QUEST, quest.npc) end
    add("head", string.format(L.PLAN_BEST, how), p.total and Core.Money(p.total, true)
        or (p.partial > 0 and ("|cffff5555" .. Core.Money(p.partial, true) .. "+|r") or ""))
    add("text", L.PLAN_BUY_FINISHED, Gold(p.buyFinished))
    if Core.Recipe(id) then
        add("text", quest and L.PLAN_QUEST_ALL or L.PLAN_CRAFT_ALL, Gold(p.craftAll))
        if p.buyFinished and p.craftAll then
            local diff = p.buyFinished - p.craftAll
            if math.abs(diff) > math.max(1, p.buyFinished * 0.02) then
                local col = diff > 0 and "|cff33ff33" or "|cffff5555"
                add("text", diff > 0 and L.PLAN_CRAFT_SAVES or L.PLAN_BUY_SAVES,
                    col .. Core.Money(math.abs(diff), true) .. "|r")
            end
        end
    end
    if #p.missing > 0 then add("text", "|cffff5555" .. L.PLAN_INCOMPLETE .. "|r", "") end

    -- shopping list
    if #p.buys > 0 then
        add("text", " ", "")
        add("head", L.PLAN_SHOPPING, "")
        for _, b in ipairs(p.buys) do
            local src = "|cff999999" .. L[SRC[b.source] or "TIP_AH"] .. "|r"
            local right = b.total and (Core.Money(b.total, true) .. " " .. src)
                or ("|cffff5555" .. L.TIP_NOPRICE .. "|r")
            add("item", b.qty .. "x " .. NS.ItemLabel(b.id), right, b.id, b.qty)
        end
    end
    -- reagents taken from what the player owns (author, 2026-12-13)
    if #p.owned > 0 then
        add("text", " ", "")
        add("head", L.PLAN_OWNED, "")
        for _, o in ipairs(p.owned) do
            add("item", o.qty .. "x " .. NS.ItemLabel(o.id), "|cff33ff33" .. L.PLAN_OWNED_SRC .. "|r", o.id, o.qty)
        end
    end
    -- crafts, reagents first
    if #p.crafts > 0 then
        add("text", " ", "")
        add("head", quest and L.PLAN_QUESTS or L.PLAN_CRAFTS, "")
        for _, c in ipairs(p.crafts) do
            local right = c.makes > 1 and string.format(L.PLAN_CRAFT_TIMES, c.crafts, c.crafts * c.makes) or ""
            local cq = Core.QuestRecipe(c.id)
            if cq then right = string.format(L.PLAN_QUEST_TIMES, c.crafts, cq.npc) end
            add("item", c.qty .. "x " .. NS.ItemLabel(c.id), "|cff999999" .. right .. "|r", c.id, c.qty)
        end
    end
    local age = NS.Env.AHAge and NS.Env.AHAge(id)
    add("text", " ", "")
    add("text", "|cff777777" .. (age == nil and L.PLAN_PRICES or (age == 0 and L.AH_AGE_TODAY
        or string.format(L.AH_AGE, age))) .. "|r", "")
    for i = n + 1, #lines do lines[i]:Hide(); lines[i].itemID = nil end
    content:SetHeight(math.max(10, n * LINE_H))
end

local function Build(parent)
    if win then return end
    win = CreateFrame("Frame", "sado_ConsoPlan", parent, "BackdropTemplate")
    win:SetWidth(WIDTH)
    win:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    win:SetBackdropColor(0.06, 0.06, 0.08, 1)
    win:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    win:EnableMouse(true)
    win:SetPoint("TOPLEFT", parent, "TOPRIGHT", 2, 0)
    win:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", 2, 0)

    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    win.title:SetPoint("TOPLEFT", 10, -9)
    win.title:SetText(L.PLAN_TITLE)
    win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    win.close:SetPoint("TOPRIGHT", 0, 0)
    win.close:SetScript("OnClick", function() win:Hide() end)

    win.icon = win:CreateTexture(nil, "ARTWORK")
    win.icon:SetSize(22, 22)
    win.icon:SetPoint("TOPLEFT", 10, -32)
    win.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    win.qty = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    win.qty:SetSize(36, 18)
    win.qty:SetPoint("TOPRIGHT", -12, -34)
    win.qty:SetAutoFocus(false)
    win.qty:SetNumeric(true)
    win.qty:SetMaxLetters(4)
    local function commit(self)
        local v = self:GetNumber()
        if current and v and v > 0 then current.qty = v end
        self:ClearFocus()
        Plan.Refresh()
    end
    win.qty:SetScript("OnEnterPressed", commit)
    win.qty:SetScript("OnEditFocusLost", function(self)
        local v = self:GetNumber()
        if current and v and v > 0 then current.qty = v end
        Plan.Refresh()
    end)
    win.qtyL = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    win.qtyL:SetPoint("RIGHT", win.qty, "LEFT", -6, 0)
    win.qtyL:SetText(L.PLAN_QTY)
    win.name = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.name:SetPoint("LEFT", win.icon, "RIGHT", 6, 0)
    win.name:SetPoint("RIGHT", win.qtyL, "LEFT", -6, 0)
    win.name:SetJustifyH("LEFT")
    win.name:SetWordWrap(false)

    local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -60)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 36, 10)
    scroll:SetScrollChild(content)
    win:Hide()
end

-- Open the window for itemID, docked to the AH panel (parent).
function Plan.Show(parent, itemID, entry)
    Build(parent)
    current = { id = itemID, qty = Plan.DefaultQty(itemID, entry) }
    win:Show()
    Plan.Refresh()
end

function Plan.Hide() if win then win:Hide() end end
function Plan.IsShown() return win ~= nil and win:IsShown() end
function Plan.Current() return current end
function Plan.SetQty(q) if current then current.qty = math.max(1, math.floor(q)); Plan.Refresh() end end
function Plan.LineCount()
    local n = 0
    for _, l in ipairs(lines) do if l:IsShown() then n = n + 1 end end
    return n
end
