-- sado_Conso_Setup.lua
-- Setup wizard (author, 2026-12-08), shown at the first load of each character and by
-- /sconso setup:
--   specs     the class specs to prepare (current one ticked); each ticked spec gets its list
--             from its preset
--   speedrun  adds every run-speed item to the lists (bar)
--   engineer  Engineering explosives, else the EZ-Thro / SAF-T ones (detected from the
--             professions, the player can change it)
--   bar mode  with several specs: current spec only, one merged bar, or one bar per spec
-- "Create my lists" rebuilds the ticked specs' lists; "Keep my lists" (players who already had
-- lists) only saves the choices for lists made later. Closing it shows it again next login.
-- After the first "Create my lists" of a character, a short tour (5 steps, next to the bar).

local _, NS = ...
local Core, L = NS.Core, NS.L
local Setup = {}
NS.Setup = Setup

local MODES = { "active", "merged", "all" }
local MODE_LABEL = { active = "BAR_MODE_ACTIVE", merged = "BAR_MODE_MERGED", all = "BAR_MODE_ALL" }
Setup.MODES, Setup.MODE_LABEL = MODES, MODE_LABEL

local frame
local specs = {}        -- from Main.ClassSpecs()
local specChecks = {}
local modeChecks = {}
local mode = "active"

local function M() return NS.Main end

local function Label(parent, text, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetText(text)
    fs:SetJustifyH("LEFT")
    return fs
end

local function Check(parent, text)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c.label = Label(parent, text)
    c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
    return c
end

local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 120, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- The choices as ticked now: { specs = { spec, ... }, speedrun, eng, mode }
function Setup.Choices()
    local out = { specs = {}, speedrun = false, eng = false, mode = mode }
    if not frame then return out end
    for i, c in ipairs(specChecks) do
        if c:IsShown() and c:GetChecked() and specs[i] then out.specs[#out.specs + 1] = specs[i] end
    end
    out.speedrun = frame.speedrun:GetChecked() and true or false
    out.eng = frame.eng:GetChecked() and true or false
    return out
end

local function UpdateState()
    if not frame then return end
    local ch = Setup.Choices()
    for _, m in ipairs(MODES) do modeChecks[m]:SetChecked(m == mode) end
    -- the bar mode only matters with several specs
    local several = #ch.specs > 1
    for _, m in ipairs(MODES) do
        local c = modeChecks[m]
        if c.SetEnabled then c:SetEnabled(several) end
        c.label:SetAlpha(several and 1 or 0.5)
    end
    -- warn when a ticked spec already has a list (it will be replaced)
    local cdb = M().CharDB()
    local replaces = false
    for _, sp in ipairs(ch.specs) do
        local k = cdb.specList[sp.key]
        if k and M().GetList(k) then replaces = true end
    end
    frame.warn:SetShown(replaces)
    frame.need:SetShown(#ch.specs == 0)
    if frame.create.SetEnabled then frame.create:SetEnabled(#ch.specs > 0) end
end

local function Build()
    frame = CreateFrame("Frame", "sado_ConsoSetup", UIParent, "BackdropTemplate")
    frame:SetSize(400, 420)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    end
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    tinsert(UISpecialFrames, "sado_ConsoSetup")

    frame.title = Label(frame, L.SETUP_TITLE, "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 14, -12)
    frame.intro = Label(frame, L.SETUP_INTRO)
    frame.intro:SetPoint("TOPLEFT", 14, -38)
    frame.intro:SetWidth(372)
    frame.intro:SetWordWrap(true)

    frame.specTitle = Label(frame, L.SETUP_SPECS, "GameFontNormal")
    frame.specTitle:SetPoint("TOPLEFT", 14, -72)
    -- up to 4 specs per class: one check per spec, filled at Show
    for i = 1, 4 do
        local c = Check(frame, "")
        c:SetPoint("TOPLEFT", 20, -90 - (i - 1) * 24)
        c:SetScript("OnClick", UpdateState)
        specChecks[i] = c
    end

    local y = -192
    frame.speedrun = Check(frame, L.SETUP_SPEEDRUN)
    frame.speedrun:SetPoint("TOPLEFT", 14, y)
    frame.eng = Check(frame, L.SETUP_ENG)
    frame.eng:SetPoint("TOPLEFT", 14, y - 26)
    frame.eng:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.SETUP_ENG_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame.eng:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.engState = Label(frame, "", "GameFontDisableSmall")
    frame.engState:SetPoint("LEFT", frame.eng.label, "RIGHT", 6, 0)

    frame.modeTitle = Label(frame, L.SETUP_MODE, "GameFontNormal")
    frame.modeTitle:SetPoint("TOPLEFT", 14, y - 62)
    for i, m in ipairs(MODES) do
        local c = Check(frame, L[MODE_LABEL[m]])
        c:SetPoint("TOPLEFT", 20, y - 80 - (i - 1) * 24)
        c:SetScript("OnClick", function() mode = m; UpdateState() end)
        modeChecks[m] = c
    end

    frame.warn = Label(frame, "|cffff8020" .. L.SETUP_OVERWRITE .. "|r")
    frame.warn:SetPoint("BOTTOMLEFT", 14, 44)
    frame.need = Label(frame, "|cffff4040" .. L.SETUP_NEED_SPEC .. "|r")
    frame.need:SetPoint("BOTTOMLEFT", 14, 44)

    frame.create = Button(frame, L.SETUP_CREATE, 150, function() Setup.Create() end)
    frame.create:SetPoint("BOTTOMRIGHT", -14, 12)
    frame.keep = Button(frame, L.SETUP_KEEP, 150, function() Setup.Keep() end)
    frame.keep:SetPoint("RIGHT", frame.create, "LEFT", -8, 0)
end

-- Fills the wizard from the character: class specs (current or previously ticked ones
-- ticked), saved choices, Engineering read from the professions.
function Setup.Show()
    if not frame then Build() end
    local cdb = M().CharDB()
    specs = M().ClassSpecs()
    local prev = {}
    for _, k in ipairs(cdb.setup.specs or {}) do prev[k] = true end
    local cur = M().CurrentSpecKey()
    local anyPrev = next(prev) ~= nil
    for i, c in ipairs(specChecks) do
        local sp = specs[i]
        c:SetShown(sp ~= nil)
        c.label:SetShown(sp ~= nil)
        if sp then
            local icon = sp.icon and ("|T" .. sp.icon .. ":16|t ") or ""
            c.label:SetText(icon .. (sp.name ~= "" and sp.name or "?"))
            if anyPrev then c:SetChecked(prev[sp.key] == true) else c:SetChecked(sp.key == cur) end
        end
    end
    local opts = cdb.setup.opts or {}
    frame.speedrun:SetChecked(opts.speedrun == true)
    local eng = M().HasEngineering()
    if cdb.setup.done then
        frame.eng:SetChecked(opts.eng == true)
    else
        frame.eng:SetChecked(eng == true)
    end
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
function Setup.SpecChecks() return specChecks end
function Setup.ModeChecks() return modeChecks end

function Setup.Create()
    local ch = Setup.Choices()
    if #ch.specs == 0 then UpdateState(); return false end
    local first = not M().CharDB().setup.done
    M().ApplySetup(ch)
    frame:Hide()
    NS.Print(L.SETUP_DONE)
    if first and not M().CharDB().tutoDone then Setup.ShowTutorial() end
    return true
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
            tuto:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        end
        tuto.title = Label(tuto, "", "GameFontNormal")
        tuto.title:SetPoint("TOPLEFT", 10, -8)
        tuto.text = Label(tuto, "")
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
