-- sado_Conso_Setup.lua
-- Setup wizard (author, 2026-12-08), shown at the first load of each character and by
-- /sconso setup. A welcome screen in three parts:
--   your specs  one row per talent group (primary, secondary): click the spec card you play in
--               it (WoW Forever does not tell the spec, only the active talent group); the
--               secondary row has "None"
--   options     two toggle cards: speedrun (run-speed items) and engineer (Engineering
--               explosives, else EZ-Thro / SAF-T; detected from the professions)
--   your bar    with two specs: current spec only, one merged bar, or one bar per spec
-- "Create my lists" rebuilds the chosen groups' lists; "Keep my lists" (players who already had
-- lists) only saves the choices for lists made later. Closing it shows it again next login.
-- After the first "Create my lists" of a character, a short tour (5 steps, next to the bar).

local _, NS = ...
local Core, L = NS.Core, NS.L
local Setup = {}
NS.Setup = Setup

local MODES = { "active", "merged", "all" }
local MODE_LABEL = { active = "BAR_MODE_ACTIVE", merged = "BAR_MODE_MERGED", all = "BAR_MODE_ALL" }
Setup.MODES, Setup.MODE_LABEL = MODES, MODE_LABEL

local FW, FH = 500, 490
local CARD = 44
local GOLD = { 1, 0.82, 0 }
local frame
local specs = {}          -- Main.ClassSpecs()
local rows = {}           -- rows[g] = { label, cards = { card, ... } } ; card.specKey (nil = None)
local choice = {}         -- choice["g1"] = spec key | nil
local mode = "active"
local modeCards = {}

local function M() return NS.Main end

local function Text(parent, text, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetText(text)
    fs:SetJustifyH("LEFT")
    return fs
end

local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 120, 24)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- thin coloured frame around a region (selection)
local function Edges(f, size)
    f.edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = f:CreateTexture(nil, "OVERLAY")
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT", -size, side == "TOP" and size or -size)
            t:SetPoint(side .. "RIGHT", size, side == "TOP" and size or -size)
            t:SetHeight(size)
        else
            t:SetPoint("TOP" .. side, side == "LEFT" and -size or size, size)
            t:SetPoint("BOTTOM" .. side, side == "LEFT" and -size or size, -size)
            t:SetWidth(size)
        end
        f.edges[#f.edges + 1] = t
    end
end

local function SetSelected(card, on)
    for _, t in ipairs(card.edges) do t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], on and 1 or 0) end
    card.icon:SetDesaturated(not on)
    card.icon:SetAlpha(on and 1 or 0.55)
    card.name:SetTextColor(on and GOLD[1] or 0.75, on and GOLD[2] or 0.75, on and GOLD[3] or 0.75)
end

-- a square icon card with its name under it (spec cards, bar mode cards)
local function Card(parent, onClick)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(CARD, CARD)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetAllPoints()
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    Edges(c, 2)
    local hl = c:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    c.name = Text(parent, "", "GameFontNormalSmall")
    c.name:SetPoint("TOP", c, "BOTTOM", 0, -3)
    c.name:SetJustifyH("CENTER")
    c.name:SetWidth(CARD + 30)
    c:SetScript("OnClick", onClick)
    return c
end

-- a toggle card: icon, title, one line of description, check mark
local function Toggle(parent, icon, title, desc)
    local t = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    t:SetSize(214, 50)
    if t.SetBackdrop then
        t:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
        t:SetBackdropColor(0, 0, 0, 0.35)
    end
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(32, 32)
    t.icon:SetPoint("LEFT", 9, 0)
    t.icon:SetTexture(icon)
    t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    t.title = Text(t, title, "GameFontNormal")
    t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, 0)
    t.desc = Text(t, desc, "GameFontHighlightSmall")
    t.desc:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, 0)
    t.desc:SetWidth(140)
    t.check = t:CreateTexture(nil, "OVERLAY")
    t.check:SetSize(22, 22)
    t.check:SetPoint("RIGHT", -6, 0)
    t.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    local hl = t:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    t.Refresh = function(self)
        local on = self:GetChecked() and true or false
        self.check:SetShown(on)
        self.icon:SetDesaturated(not on)
        if self.SetBackdropBorderColor then
            if on then self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
            else self:SetBackdropBorderColor(0.5, 0.5, 0.5, 1) end
        end
    end
    return t
end

-- The choices as picked now: { groups = { g1 = spec key, g2 = spec key | nil }, speedrun, eng, mode }
function Setup.Choices()
    local out = { groups = { g1 = choice.g1, g2 = choice.g2 }, speedrun = false, eng = false, mode = mode }
    if not frame then return out end
    out.speedrun = frame.speedrun:GetChecked() and true or false
    out.eng = frame.eng:GetChecked() and true or false
    if not choice.g2 then out.mode = "active" end
    return out
end

local function UpdateState()
    if not frame then return end
    for g = 1, 2 do
        local r = rows[g]
        for _, c in ipairs(r.cards) do
            if c:IsShown() then SetSelected(c, choice["g" .. g] == c.specKey) end
        end
    end
    frame.speedrun:Refresh()
    frame.eng:Refresh()
    -- the bar part only matters with a secondary spec
    local two = choice.g2 ~= nil and rows[2].shown
    frame.modeTitle:SetShown(two)
    for _, m in ipairs(MODES) do
        local c = modeCards[m]
        c:SetShown(two)
        c.name:SetShown(two)
        if two then SetSelected(c, m == mode) end
    end
    -- warn when a chosen group already has a list (it will be replaced)
    local cdb = M().CharDB()
    local replaces = false
    for g = 1, 2 do
        local k = choice["g" .. g] and cdb.specList[M().GroupKey(g)]
        if k and M().GetList(k) then replaces = true end
    end
    frame.need:SetShown(choice.g1 == nil)
    frame.warn:SetShown(choice.g1 ~= nil and replaces)
    if frame.create.SetEnabled then frame.create:SetEnabled(choice.g1 ~= nil) end
end

local function Build()
    frame = CreateFrame("Frame", "sado_ConsoSetup", UIParent, "BackdropTemplate")
    frame:SetSize(FW, FH)
    frame:SetPoint("CENTER", 0, 40)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 32,
            insets = { left = 11, right = 11, top = 11, bottom = 11 } })
        frame:SetBackdropColor(0.06, 0.06, 0.08, 1)   -- opaque (author, 2026-12-08)
    end
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    tinsert(UISpecialFrames, "sado_ConsoSetup")
    -- the wizard never sits on top of the list editor (author, 2026-12-08): the editor is hidden
    -- while it is open and comes back when it closes
    frame:SetScript("OnHide", function()
        if Setup.reopenEditor then
            Setup.reopenEditor = false
            if NS.Editor then NS.Editor.Show() end
        end
    end)

    -- header: addon icon, welcome, one line
    frame.logo = frame:CreateTexture(nil, "ARTWORK")
    frame.logo:SetSize(46, 46)
    frame.logo:SetPoint("TOPLEFT", 24, -22)
    frame.logo:SetTexture("Interface\\Icons\\INV_Potion_97")
    frame.logo:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    frame.title = Text(frame, L.SETUP_WELCOME, "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", frame.logo, "TOPRIGHT", 12, -4)
    frame.intro = Text(frame, L.SETUP_INTRO, "GameFontHighlight")
    frame.intro:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -6)
    frame.intro:SetWidth(FW - 120)
    frame.intro:SetWordWrap(true)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 22, -80)
    line:SetPoint("TOPRIGHT", -22, -80)

    -- your specs: one row per talent group
    frame.specTitle = Text(frame, L.SETUP_SPECS, "GameFontNormal")
    frame.specTitle:SetPoint("TOPLEFT", 24, -92)
    for g = 1, 2 do
        local r = { cards = {} }
        local y = -116 - (g - 1) * 76
        r.label = Text(frame, "", "GameFontHighlight")
        r.label:SetPoint("TOPLEFT", 28, y - 14)
        r.label:SetWidth(110)
        r.label:SetWordWrap(true)
        for i = 1, 5 do   -- up to 4 specs + "None"
            local c = Card(frame, function(self)
                choice["g" .. g] = self.specKey
                UpdateState()
            end)
            c:SetPoint("TOPLEFT", 148 + (i - 1) * 66, y)
            r.cards[i] = c
        end
        rows[g] = r
    end

    -- options
    frame.optTitle = Text(frame, L.SETUP_OPTIONS, "GameFontNormal")
    frame.optTitle:SetPoint("TOPLEFT", 24, -270)
    frame.speedrun = Toggle(frame, NS.ItemIcon(2820) or "Interface\\Icons\\INV_Misc_PocketWatch_01",
        L.SETUP_SPEEDRUN, L.SETUP_SPEEDRUN_DESC)
    frame.speedrun:SetPoint("TOPLEFT", 26, -290)
    frame.eng = Toggle(frame, NS.ItemIcon(10646) or "Interface\\Icons\\INV_Gizmo_Bomb",
        L.SETUP_ENG, L.SETUP_ENG_DESC)
    frame.eng:SetPoint("TOPRIGHT", -26, -290)
    frame.engState = Text(frame.eng, "", "GameFontDisableSmall")
    frame.engState:SetPoint("LEFT", frame.eng.title, "RIGHT", 6, 0)
    for _, t in ipairs({ frame.speedrun, frame.eng }) do
        t:SetScript("OnClick", function() UpdateState() end)
    end
    frame.eng:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.SETUP_ENG_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame.eng:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- your bar (two specs)
    frame.modeTitle = Text(frame, L.SETUP_MODE, "GameFontNormal")
    frame.modeTitle:SetPoint("TOPLEFT", 24, -352)
    local MODE_ICON = { active = "Interface\\Icons\\Ability_Rogue_Sprint",
        merged = "Interface\\Icons\\INV_Misc_Bag_10", all = "Interface\\Icons\\INV_Misc_Book_09" }
    for i, m in ipairs(MODES) do
        local c = Card(frame, function() mode = m; UpdateState() end)
        c:SetSize(30, 30)
        c.icon:SetTexture(MODE_ICON[m])
        c.name:SetText(L[MODE_LABEL[m]])
        c.name:ClearAllPoints()
        c.name:SetPoint("LEFT", c, "RIGHT", 6, 0)
        c.name:SetWidth(110)
        c.name:SetJustifyH("LEFT")
        c:SetPoint("TOPLEFT", 28 + (i - 1) * 156, -372)
        modeCards[m] = c
    end

    -- footer
    frame.need = Text(frame, "|cffff6040" .. L.SETUP_NEED_SPEC .. "|r")
    frame.need:SetPoint("BOTTOMLEFT", 26, 56)
    frame.warn = Text(frame, "|cffff9a30" .. L.SETUP_OVERWRITE .. "|r")
    frame.warn:SetPoint("BOTTOMLEFT", 26, 56)
    frame.create = Button(frame, L.SETUP_CREATE, 170, function() Setup.Create() end)
    frame.create:SetPoint("BOTTOMRIGHT", -24, 22)
    frame.keep = Button(frame, L.SETUP_KEEP, 150, function() Setup.Keep() end)
    frame.keep:SetPoint("RIGHT", frame.create, "LEFT", -10, 0)
end

-- the spec chosen for a group so far: the wizard's earlier choice, else the class spec whose
-- preset the group's list was made from (first match)
local function GuessSpec(gk)
    local cdb = M().CharDB()
    local prev = cdb.setup.groupSpec and cdb.setup.groupSpec[gk]
    if prev and M().ClassSpec(prev) then return prev end
    local k = cdb.specList[gk]
    local l = k and M().GetList(k)
    if l and l.preset then
        for _, sp in ipairs(specs) do if sp.preset == l.preset then return sp.key end end
    end
    return nil
end

-- Fills the wizard from the character: class specs, previous choices, active talent group,
-- Engineering read from the professions.
function Setup.Show()
    if not frame then Build() end
    local ed = rawget(_G, "sado_ConsoEditor")
    if ed and ed:IsShown() then
        Setup.reopenEditor = true
        ed:Hide()
    end
    local cdb = M().CharDB()
    specs = M().ClassSpecs()
    local active = M().ActiveGroup() or 1
    local nGroups = M().NumGroups()
    for g = 1, 2 do
        local r = rows[g]
        r.shown = g <= nGroups
        local label = (g == 1) and L.SETUP_GROUP1 or L.SETUP_GROUP2
        if g == active then label = label .. "\n|cff40ff40" .. L.SETUP_ACTIVE .. "|r" end
        r.label:SetText(label)
        r.label:SetShown(r.shown)
        local n = 0
        for i, c in ipairs(r.cards) do
            local sp = specs[i]
            local isNone = (g == 2 and i == #specs + 1)
            local show = r.shown and (sp ~= nil or isNone)
            c:SetShown(show)
            c.name:SetShown(show)
            if sp then
                c.specKey = sp.key
                c.icon:SetTexture(sp.icon)
                c.name:SetText(sp.name)
            elseif isNone then
                c.specKey = nil
                c.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                c.name:SetText(L.SETUP_NONE)
            end
            if show then n = n + 1 end
        end
        choice["g" .. g] = r.shown and GuessSpec("g" .. g) or nil
    end
    -- a secondary spec is offered as "None" until the player picks one
    local opts = cdb.setup.opts or {}
    frame.speedrun:SetChecked(opts.speedrun == true)
    local eng = M().HasEngineering()
    if cdb.setup.done then frame.eng:SetChecked(opts.eng == true) else frame.eng:SetChecked(eng == true) end
    frame.engState:SetText("(" .. (eng == true and L.SETUP_ENG_YES or eng == false and L.SETUP_ENG_NO
        or L.SETUP_ENG_UNKNOWN) .. ")")
    mode = cdb.bar.mode or "active"
    -- "Keep my lists" only for a character that had lists before this login, or reruns
    frame.keep:SetShown(cdb.setup.done or M().HadLists())
    UpdateState()
    frame:Show()
end

function Setup.Hide() if frame then frame:Hide() end end
function Setup.Frame() return frame end
function Setup.Rows() return rows end
function Setup.ModeCards() return modeCards end

function Setup.Create()
    local ch = Setup.Choices()
    if not ch.groups.g1 then UpdateState(); return false end
    local first = not M().CharDB().setup.done
    M().ApplySetup(ch)
    frame:Hide()
    NS.Print(L.SETUP_DONE)
    if first and not M().CharDB().tutoDone then Setup.ShowTutorial() end
    return true
end

function Setup.Keep()
    M().SkipSetup(Setup.Choices())
    frame:Hide()
end

-------------------------------------------------------------------------------
-- Short tour (author, 2026-12-08: "not too wordy")
-------------------------------------------------------------------------------
local TUTO = { "TUTO_1", "TUTO_2", "TUTO_3", "TUTO_4", "TUTO_5" }
Setup.TUTO = TUTO
local tuto, tutoStep
local TUTO_H, TUTO_GAP = 110, 10

local function TutoRender()
    tuto.title:SetText(string.format(L.TUTO_TITLE, tutoStep, #TUTO))
    tuto.text:SetText(L[TUTO[tutoStep]])
    tuto.next:SetText(tutoStep < #TUTO and L.TUTO_NEXT or L.TUTO_DONE)
    tuto:ClearAllPoints()
    local bar = rawget(_G, "sado_ConsoBar")
    if bar and bar.IsShown and bar:IsShown() then
        tuto:SetPoint(Setup.TutorialAnchor(bar))
    else
        tuto:SetPoint("CENTER", UIParent, "CENTER", 0, -120)
    end
end

-- Under the bar when there is room for the box, else above it (above its drag handle, 14 px):
-- a bar already placed at the bottom of the screen must not push the tour off screen
-- (author, 2026-12-08). The box is also clamped to the screen.
function Setup.TutorialAnchor(bar)
    local bottom = bar.GetBottom and bar:GetBottom()
    local scale = (bar.GetEffectiveScale and bar:GetEffectiveScale() or 1)
        / (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
    if bottom and bottom * scale < TUTO_H + TUTO_GAP * 2 then
        return "BOTTOM", bar, "TOP", 0, TUTO_GAP + 16
    end
    return "TOP", bar, "BOTTOM", 0, -TUTO_GAP
end

function Setup.ShowTutorial()
    if not tuto then
        tuto = CreateFrame("Frame", "sado_ConsoTutorial", UIParent, "BackdropTemplate")
        tuto:SetSize(300, TUTO_H)
        tuto:SetFrameStrata("DIALOG")
        tuto:SetClampedToScreen(true)
        tuto:EnableMouse(true)
        if tuto.SetBackdrop then
            tuto:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            tuto:SetBackdropColor(0.06, 0.06, 0.08, 1)
        end
        tuto.title = Text(tuto, "", "GameFontNormal")
        tuto.title:SetPoint("TOPLEFT", 10, -8)
        tuto.text = Text(tuto, "")
        tuto.text:SetPoint("TOPLEFT", 10, -28)
        tuto.text:SetWidth(280)
        tuto.text:SetWordWrap(true)
        tuto.next = Button(tuto, L.TUTO_NEXT, 90, function()
            if tutoStep < #TUTO then
                tutoStep = tutoStep + 1
                TutoRender()
            else
                Setup.CloseTutorial()
            end
        end)
        tuto.next:SetPoint("BOTTOMRIGHT", -10, 8)
        local close = CreateFrame("Button", nil, tuto, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        close:SetScript("OnClick", function() Setup.CloseTutorial() end)
    end
    tutoStep = 1
    TutoRender()
    tuto:Show()
end

function Setup.CloseTutorial()
    M().CharDB().tutoDone = true
    if tuto then tuto:Hide() end
end
function Setup.Tutorial() return tuto, tutoStep end

function Setup.Keep()
    M().SkipSetup(Setup.Choices())
    frame:Hide()
end
