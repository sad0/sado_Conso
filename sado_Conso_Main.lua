-- sado_Conso_Main.lua
-- Glue: SavedVariables, client environment for Core (prices, names, counts), lists and
-- profiles (one list per spec and per character, made from a preset the first time),
-- merchant price learning, events, slash commands.
--
-- SavedVariables
--   sado_ConsoDB (account):   lists, learned buff / enchant IDs, learned merchant prices, options
--   sado_ConsoCharDB (char):  spec -> list, bar settings, and a MIRROR of the lists it uses
-- The mirror exists because sado_Craft measured (2026-09-20) that account SavedVariables were
-- not read back on this client. If they are, the account copy wins when it is newer.

local ADDON, NS = ...
local Core, L = NS.Core, NS.L
local M = {}
NS.Main = M
M.VERSION = "1.14.0"
M.CALLER = "sado_Conso"

local DB, CDB

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
local issecretvalue = rawget(_G, "issecretvalue")
function NS.IsSecret(v)
    if not issecretvalue then return false end
    local ok, r = pcall(issecretvalue, v)
    return (not ok) or (r and true or false)
end

-- ESC closes our windows without UISpecialFrames (author, 2026-12-09). Blizzard's CloseWindows
-- reads the global of every frame name in that table; reading a global an addon created taints
-- the rest of that Blizzard code (Esc menu: SpellStopCasting blocked; PLAYER_ENTERING_WORLD:
-- secret-value errors in action bars and unit frames for the whole session). The frame takes
-- ESC itself, out of combat only (SetPropagateKeyboardInput is restricted in combat); every
-- other key goes through to the game.
function NS.CloseOnEscape(f)
    if not f.EnableKeyboard or not f.SetPropagateKeyboardInput then return end
    local function arm(self)
        if InCombatLockdown() then
            self:EnableKeyboard(false)
        else
            self:EnableKeyboard(true)
            self:SetPropagateKeyboardInput(true)
        end
    end
    f:HookScript("OnShow", arm)
    f:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            self:Hide()
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)
    if f:IsShown() then arm(f) end
end

function NS.Print(msg)
    print("|cff33ff99sado_Conso|r " .. tostring(msg))
end

local function Now() return time() end

-------------------------------------------------------------------------------
-- Environment for Core
-------------------------------------------------------------------------------
local function Auctionator()
    local A = rawget(_G, "Auctionator")
    return A and A.API and A.API.v1 or nil
end
NS.AuctionatorAPI = Auctionator

NS.Env.AHPrice = function(itemID)
    local A = Auctionator()
    if not A then return nil end
    local ok, p = pcall(A.GetAuctionPriceByItemID, M.CALLER, itemID)
    if ok and type(p) == "number" and p > 0 then return p end
    return nil
end

NS.Env.AHAge = function(itemID)
    local A = Auctionator()
    if not A or not A.GetAuctionAgeByItemID then return nil end
    local ok, a = pcall(A.GetAuctionAgeByItemID, M.CALLER, itemID)
    if ok and type(a) == "number" then return a end
    return nil
end

NS.Env.VendorPrice = function(itemID)
    return DB and DB.vendor and DB.vendor[itemID] or nil
end

local requested = {}
NS.Env.ReagentCraftPct = function() return DB and DB.opt.reagentCraftPct or nil end

NS.Env.ItemName = function(itemID)
    local name
    if C_Item and C_Item.GetItemNameByID then
        name = C_Item.GetItemNameByID(itemID)
    else
        name = GetItemInfo(itemID)
    end
    if not name and not requested[itemID] then
        requested[itemID] = true
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    end
    return name
end

-- Bind type from the client (C_Item.GetItemInfo 14th value): 1 = bind on pickup,
-- 4 = quest item; nil while the item is not cached.
NS.Env.ItemBind = function(itemID)
    local fn = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if not fn then return nil end
    local ok, name, _, _, _, _, _, _, _, _, _, _, _, _, bind = pcall(fn, itemID)
    if not ok or not name then return nil end
    return bind
end

-- Max stack size from the client, nil while the item is not cached.
NS.Env.StackSize = function(itemID)
    if C_Item and C_Item.GetItemMaxStackSizeByID then
        local ok, n = pcall(C_Item.GetItemMaxStackSizeByID, itemID)
        if ok and tonumber(n) then return tonumber(n) end
    end
    local fn = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if not fn then return nil end
    local ok, name, _, _, _, _, _, _, stack = pcall(fn, itemID)
    if ok and name then return tonumber(stack) end
    return nil
end

NS.Env.ItemCount = function(itemID)
    local fn = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
    local ok, n = pcall(fn, itemID, false, false)
    return ok and tonumber(n) or 0
end

function NS.ItemIcon(itemID)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(itemID) end
    return select(5, GetItemInfoInstant(itemID))
end

function NS.ItemQualityColor(itemID)
    local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
    if q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then return ITEM_QUALITY_COLORS[q].hex end
    return "|cffffffff"
end

function NS.ItemLabel(itemID)
    local n = NS.Env.ItemName(itemID)
    local ce = Core.CatalogEntry(itemID)
    n = n or (ce and ce.en) or ("item:" .. itemID)
    return NS.ItemQualityColor(itemID) .. n .. "|r"
end

-------------------------------------------------------------------------------
-- Defaults
-------------------------------------------------------------------------------
local ACCOUNT_DEFAULTS = {
    v = 1, lists = {}, nextId = 1, learnedAura = {}, learnedEnchant = {}, vendor = {},
    opt = { ahAuto = true, defaultWarn = Core.DEFAULT_WARN },
}
local CHAR_DEFAULTS = {
    v = 1, specList = {}, mirror = {},
    -- first load: unlocked in the middle of the screen, ready to be placed (author, 2026-12-07)
    bar = { show = "always", size = 36, perRow = 10, locked = false, point = nil, mode = "active",
        alpha = { default = 100 } },
    -- setup wizard (author, 2026-12-08): done, specs = { spec key, ... } ticked, opts =
    -- { speedrun, eng } used for every list made from a preset on this character
    setup = { done = false, specs = {}, groupSpec = {}, opts = { speedrun = false, eng = false } },
}

local function Fill(t, defaults)
    for k, v in pairs(defaults) do
        if t[k] == nil then
            if type(v) == "table" then
                t[k] = {}
                Fill(t[k], v)
            else
                t[k] = v
            end
        elseif type(v) == "table" and type(t[k]) == "table" then
            Fill(t[k], v)
        end
    end
end

-------------------------------------------------------------------------------
-- Lists and profiles
-------------------------------------------------------------------------------
function M.Lists() return DB.lists end
function M.GetList(key) return key and DB.lists[key] or nil end
function M.Options() return DB.opt end
function M.CharDB() return CDB end
function M.DB() return DB end

-- Marks a list as changed: timestamp + mirror into the character DB, then refresh the UI.
function M.Touch(key)
    local l = DB.lists[key]
    if l then
        l.stamp = Now()
        CDB.mirror[key] = l
    end
    M.Refresh()
end

function M.NewKey()
    local k = "c" .. DB.nextId
    DB.nextId = DB.nextId + 1
    while DB.lists[k] do k = "c" .. DB.nextId; DB.nextId = DB.nextId + 1 end
    return k
end

function M.AddList(list)
    local key = M.NewKey()
    DB.lists[key] = list
    M.Touch(key)
    return key
end

function M.DeleteList(key)
    local n = 0
    for _ in pairs(DB.lists) do n = n + 1 end
    if n <= 1 then return false, L.ED_CANNOT_DELETE_LAST end
    DB.lists[key] = nil
    CDB.mirror[key] = nil
    for sk, lk in pairs(CDB.specList) do
        if lk == key then CDB.specList[sk] = nil end
    end
    M.Refresh()
    return true
end

-- Sorted keys for display: by name.
function M.SortedKeys()
    local keys = {}
    for k in pairs(DB.lists) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        return (DB.lists[a].name or ""):lower() < (DB.lists[b].name or ""):lower()
    end)
    return keys
end

-- Current spec: specID, index, name, role
function M.CurrentSpec()
    local idx = GetSpecialization and GetSpecialization() or nil
    local specID, name, role
    if idx and GetSpecializationInfo then
        local ok, id, n, _, _, r = pcall(GetSpecializationInfo, idx)
        if ok then specID, name, role = id, n, r end
    end
    return specID, idx, name, role
end

-- Talent group (dual spec): 1 = primary, 2 = secondary, nil when the client does not say.
-- On WoW Forever this is the only thing that tells two specs apart: GetSpecialization answers
-- 1 in both talent groups and the global spec functions are absent (sado_Rota, 2026-11-28).
function M.ActiveGroup()
    local C = rawget(_G, "C_SpecializationInfo")
    if C and C.GetActiveSpecGroup then
        local ok, g = pcall(C.GetActiveSpecGroup)
        if ok and tonumber(g) then return tonumber(g) end
    end
    local f = rawget(_G, "GetActiveTalentGroup")
    if f then
        local ok, g = pcall(f)
        if ok and tonumber(g) then return tonumber(g) end
    end
    return nil
end

-- Number of talent groups (1 or 2); 2 when the client does not say, so both can be prepared.
function M.NumGroups()
    local f = rawget(_G, "GetNumSpecGroups") or rawget(_G, "GetNumTalentGroups")
    if f then
        local ok, n = pcall(f)
        if ok and tonumber(n) and tonumber(n) >= 1 then return math.min(2, tonumber(n)) end
    end
    return 2
end

function M.GroupKey(g) return "g" .. tostring(g) end

function M.CurrentSpecKey()
    local g = M.ActiveGroup()
    if g then return M.GroupKey(g) end
    local specID, idx = M.CurrentSpec()
    return Core.SpecKey(specID, idx)
end

-- Specs the wizard offers for this class: { {key, name, icon, preset}, ... } (Data.ClassSpecs).
function M.ClassSpecs()
    local _, classFile = UnitClass("player")
    local out = {}
    for _, sp in ipairs((NS.Data.ClassSpecs or {})[classFile or ""] or {}) do
        out[#out + 1] = { key = sp.key, name = (NS.LOCALE == "frFR" and sp.fr) or sp.en,
            icon = sp.icon, preset = sp.preset }
    end
    return out
end

function M.ClassSpec(key)
    for _, sp in ipairs(M.ClassSpecs()) do if sp.key == key then return sp end end
    return nil
end

-- Preset key and list name for a spec key: the spec picked in the wizard for that talent
-- group, else the class + role fallback (the client gives no spec on Forever).
function M.PresetFor(sk)
    local _, classFile = UnitClass("player")
    local sp = CDB.setup.groupSpec and M.ClassSpec(CDB.setup.groupSpec[sk])
    local char = UnitName("player") or ""
    if sp then return sp.preset, sp.name .. " - " .. char end
    local specID, _, specName, role = M.CurrentSpec()
    local pkey = Core.PresetKeyFor(classFile, specID, role)
    local name = (specName and specName ~= "" and (specName .. " - ") or "") .. char
    return pkey, name
end

-- Key of the list used by the current spec. Creates it from the preset the first time.
function M.ActiveKey()
    local sk = M.CurrentSpecKey()
    local key = CDB.specList[sk]
    if key and DB.lists[key] then return key end
    local pkey, name = M.PresetFor(sk)
    local preset = NS.Data.Presets and NS.Data.Presets[pkey] or NS.Data.Presets.generic
    local list = Core.ListFromPreset(pkey, preset, name, M.SetupOpts())
    key = M.NewKey()
    DB.lists[key] = list
    CDB.specList[sk] = key   -- assigned before Touch: the refresh it triggers reads it back
    M.Touch(key)
    return key
end

function M.ActiveList()
    return DB.lists[M.ActiveKey()]
end

function M.SetActiveForSpec(key)
    if not DB.lists[key] then return end
    CDB.specList[M.CurrentSpecKey()] = key
    CDB.mirror[key] = DB.lists[key]
    M.Refresh()
end

function M.ResetToPreset(key)
    local l = DB.lists[key]
    if not l then return end
    local pkey = l.preset or "generic"
    local preset = NS.Data.Presets[pkey] or NS.Data.Presets.generic
    local fresh = Core.ListFromPreset(pkey, preset, l.name, l.opts or M.SetupOpts())
    l.entries = fresh.entries
    l.preset = pkey
    l.opts = fresh.opts
    M.Touch(key)
end

-------------------------------------------------------------------------------
-- Setup wizard state (author, 2026-12-08)
-------------------------------------------------------------------------------
function M.SetupOpts() return Core.CopyOpts(CDB.setup.opts) end
function M.SetupDone() return CDB.setup.done == true end
function M.HadLists() return M.hadLists == true end

-- Engineering on this character: true / false / nil (client cannot tell yet).
function M.HasEngineering()
    return Core.HasEngineering({
        GetProfessions = rawget(_G, "GetProfessions"),
        GetProfessionInfo = rawget(_G, "GetProfessionInfo"),
        C_SkillInfo = rawget(_G, "C_SkillInfo"),
    })
end

-- Applies the wizard: choices = { groups = { g1 = spec key, g2 = spec key | nil }, speedrun,
-- eng, mode }. Each talent group with a spec gets its list rebuilt from the spec's preset (the
-- list already used by that group is overwritten in place, so no orphan list is left).
local function SaveChoices(choices)
    CDB.setup.opts = Core.CopyOpts(choices)
    CDB.bar.mode = choices.mode or CDB.bar.mode or "active"
    CDB.setup.specs, CDB.setup.groupSpec = {}, {}
    for g = 1, 2 do
        local gk = M.GroupKey(g)
        local spk = choices.groups and choices.groups[gk]
        if spk and M.ClassSpec(spk) then
            CDB.setup.specs[#CDB.setup.specs + 1] = gk
            CDB.setup.groupSpec[gk] = spk
        end
    end
end

function M.ApplySetup(choices)
    SaveChoices(choices)
    for _, gk in ipairs(CDB.setup.specs) do
        local pkey, name = M.PresetFor(gk)
        local preset = NS.Data.Presets and NS.Data.Presets[pkey] or NS.Data.Presets.generic
        local fresh = Core.ListFromPreset(pkey, preset, name, CDB.setup.opts)
        local key = CDB.specList[gk]
        if key and DB.lists[key] then
            local l = DB.lists[key]
            l.entries, l.preset, l.opts, l.qtyAuto, l.name = fresh.entries, pkey, fresh.opts, true, name
        else
            key = M.NewKey()
            DB.lists[key] = fresh
            CDB.specList[gk] = key
        end
        CDB.mirror[key] = DB.lists[key]
        DB.lists[key].stamp = Now()
    end
    CDB.setup.done = true
    M.Refresh()
end

-- "Keep my lists": the wizard is not shown again; the choices still apply to lists made later.
function M.SkipSetup(choices)
    if choices then SaveChoices(choices) end
    CDB.setup.done = true
    M.Refresh()
end

-- Lists shown by the bar: the active spec's first, then the other ticked specs' (bar mode
-- "merged" / "all"; "active" uses the first only).
function M.BarLists()
    local out, seen = {}, {}
    local ak = M.ActiveKey()
    out[1] = DB.lists[ak]; seen[ak] = true
    if (CDB.bar.mode or "active") ~= "active" then
        for _, sk in ipairs(CDB.setup.specs or {}) do
            local k = CDB.specList[sk]
            if k and DB.lists[k] and not seen[k] then
                seen[k] = true
                out[#out + 1] = DB.lists[k]
            end
        end
    end
    return out
end

-- Zone context for the bar opacity (author, 2026-12-08): raid / dungeon (party or scenario
-- instance) / rested area (inn, city) / world (everything else, battlegrounds included).
function M.ZoneContext()
    local inInstance, kind = IsInInstance()
    if inInstance then
        if kind == "raid" then return "raid" end
        if kind == "party" or kind == "scenario" then return "dungeon" end
    end
    if IsResting and IsResting() then return "rest" end
    return "world"
end

function M.SetBarMode(mode)
    CDB.bar.mode = mode
    M.Refresh()
end

-- Restores lists from the character mirror when the account copy is missing or older.
local function MergeMirror()
    for key, ml in pairs(CDB.mirror) do
        local al = DB.lists[key]
        if not al or (ml.stamp or 0) > (al.stamp or 0) then
            DB.lists[key] = ml
        else
            CDB.mirror[key] = al
        end
        local n = tonumber(key:match("^c(%d+)$"))
        if n and n >= DB.nextId then DB.nextId = n + 1 end
    end
end

-------------------------------------------------------------------------------
-- Merchant prices (learned: no API says what a merchant sells)
-------------------------------------------------------------------------------
local function LearnMerchant()
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    for i = 1, n do
        local id = GetMerchantItemID and GetMerchantItemID(i)
        local price, stack, avail, extended
        if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
            local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
            if ok and type(info) == "table" then
                price, stack, avail, extended = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
            end
        end
        if price == nil and GetMerchantItemInfo then
            local ok, _, _, p, s, a, _, _, ext = pcall(GetMerchantItemInfo, i)
            if ok then price, stack, avail, extended = p, s, a, ext end
        end
        if id and price and price > 0 and avail == -1 and not extended then
            DB.vendor[id] = price / math.max(1, stack or 1)
        end
    end
end

-------------------------------------------------------------------------------
-- Refresh fan-out
-------------------------------------------------------------------------------
local refreshPending = false
function M.Refresh()
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        if NS.AH and NS.AH.Refresh then NS.AH.Refresh() end
        if NS.Bar and NS.Bar.Rebuild then NS.Bar.Rebuild() end
        if NS.Editor and NS.Editor.Refresh then NS.Editor.Refresh() end
    end)
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local f = CreateFrame("Frame")
M.frame = f
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("MERCHANT_SHOW")
f:RegisterEvent("MERCHANT_UPDATE")
f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
f:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
f:RegisterEvent("AUCTION_HOUSE_SHOW")
f:RegisterEvent("AUCTION_HOUSE_CLOSED")
f:RegisterEvent("GET_ITEM_INFO_RECEIVED")

local lastSpecKey
local nameTimer
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        sado_ConsoDB = sado_ConsoDB or {}
        sado_ConsoCharDB = sado_ConsoCharDB or {}
        DB, CDB = sado_ConsoDB, sado_ConsoCharDB
        Fill(DB, ACCOUNT_DEFAULTS)
        Fill(CDB, CHAR_DEFAULTS)
        MergeMirror()
        -- before 1.9.0 every list sat under "i1" (no spec from the Forever client): it becomes
        -- the primary talent group's list
        if CDB.specList.i1 and not CDB.specList.g1 then
            CDB.specList.g1, CDB.specList.i1 = CDB.specList.i1, nil
        end
        -- lists from an earlier version: the wizard offers "Keep my lists"
        M.hadLists = next(CDB.specList) ~= nil
        -- before 1.12.3 a food could have learned its eating aura instead of Well Fed: forget
        -- the learned food / drink buffs once, the next meal learns them again
        if not DB.wellFedFix then
            for id in pairs(DB.learnedAura) do
                local ce = Core.CatalogEntry(id)
                if ce and (ce.cat == "food" or ce.cat == "drink") then DB.learnedAura[id] = nil end
            end
            DB.wellFedFix = true
        end
        -- before 1.13.1 a buff cast by someone else during the meal (Prayer of Fortitude)
        -- could be learned as the food's buff: forget the food / drink buffs once more
        if not DB.wellFedFix2 then
            for id in pairs(DB.learnedAura) do
                local ce = Core.CatalogEntry(id)
                if ce and (ce.cat == "food" or ce.cat == "drink") then DB.learnedAura[id] = nil end
            end
            DB.wellFedFix2 = true
        end
        for _, l in pairs(DB.lists) do Core.MigrateStackQty(l) end
        for _, l in pairs(CDB.mirror) do Core.MigrateStackQty(l) end
    elseif event == "PLAYER_LOGIN" then
        lastSpecKey = M.CurrentSpecKey()
        M.ActiveKey()
        if NS.Bar then NS.Bar.Init() end
        M.Refresh()
        -- first load of this character: the setup wizard (professions are read a bit later,
        -- once the client has them)
        if not CDB.setup.done and NS.Setup then
            C_Timer.After(3, function() NS.Setup.Show() end)
        end
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        LearnMerchant()
    elseif event == "PLAYER_SPECIALIZATION_CHANGED" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
        if event == "PLAYER_SPECIALIZATION_CHANGED" and arg1 and arg1 ~= "player" then return end
        C_Timer.After(0.5, function()
            local sk = M.CurrentSpecKey()
            if sk ~= lastSpecKey then
                lastSpecKey = sk
                local l = M.ActiveList()
                NS.Print(string.format(L.SPEC_SWITCH, l and l.name or "?"))
                M.Refresh()
            end
        end)
    elseif event == "AUCTION_HOUSE_SHOW" then
        if NS.AH and DB.opt.ahAuto then NS.AH.Show() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if NS.AH then NS.AH.Hide() end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- names arrive one by one: one refresh after the burst
        if nameTimer then nameTimer:Cancel() end
        nameTimer = C_Timer.NewTimer(0.3, function() nameTimer = nil; M.Refresh() end)
    end
end)

-------------------------------------------------------------------------------
-- Slash
-------------------------------------------------------------------------------
-- Lock or unlock the consumable bar (slash command and editor button share this).
function M.SetBarLocked(locked)
    CDB.bar.locked = locked and true or false
    if NS.Bar then NS.Bar.ApplyLock(); NS.Bar.Rebuild() end
    NS.Print(CDB.bar.locked and L.BAR_LOCKED or L.BAR_UNLOCKED)
    if NS.Editor and NS.Editor.Refresh then NS.Editor.Refresh() end
end

SLASH_SADOCONSO1 = "/sconso"
SLASH_SADOCONSO2 = "/conso"
SlashCmdList.SADOCONSO = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "" or msg == "edit" then
        if NS.Editor then NS.Editor.Toggle() end
    elseif msg == "bar" then
        local b = CDB.bar
        b.show = (b.show == "never") and "always" or "never"
        if NS.Bar then NS.Bar.Rebuild() end
    elseif msg == "lock" then
        M.SetBarLocked(true)
    elseif msg == "unlock" then
        M.SetBarLocked(false)
    elseif msg == "setup" then
        if NS.Setup then NS.Setup.Show() end
    elseif msg == "ah" then
        if NS.AH then NS.AH.Toggle() end
    elseif msg == "reset" then
        CDB.bar.point = nil
        if NS.Bar then NS.Bar.Rebuild() end
    elseif msg:match("^stock") then
        -- /sconso stock <itemID or item link>: bags, bank, mailbox, AH purchases on their way
        local id = tonumber(msg:match("item:(%d+)") or msg:match("^stock%s+(%d+)"))
        if id and NS.Stock then NS.Stock.Report(id) else NS.Print(L.STOCK_USAGE) end
    elseif msg == "debug" then
        local l = M.ActiveList()
        NS.Print(string.format("v%s list=%s entries=%d spec=%s vendorPrices=%d",
            M.VERSION, l and l.name or "?", l and #l.entries or 0, M.CurrentSpecKey(),
            (function() local n = 0 for _ in pairs(DB.vendor) do n = n + 1 end return n end)()))
    else
        NS.Print(L.HELP)
    end
end
