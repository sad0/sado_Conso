-- test_sado_Conso.lua -- out-of-game tests for sado_Conso (Lua 5.1, like the client).
-- Run from the addon folder:   lua5.1 tools/test_sado_Conso.lua
-- Loads every addon file in .toc order with a mocked WoW API, then checks Core logic, data
-- integrity, profiles / lists / mirror, merchant learning, buff reading and learning, and
-- drives the three UIs (AH panel, bar, editor) to catch nil errors.

local ROOT = (arg and arg[1]) or "."
local passed, failed = 0, 0
local function ok(cond, name)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL: " .. name .. "\n") end
end
local function eq(a, b, name)
    if a == b then passed = passed + 1
    else failed = failed + 1; io.stdout:write("FAIL: " .. name .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")\n") end
end

-------------------------------------------------------------------------------
-- WoW API mock
-------------------------------------------------------------------------------
local W = {}            -- knobs the tests turn
W.time = 1000
W.combat = false
W.auras = {}            -- list of aura tables for player
W.bags = {}             -- itemID -> count
W.secret = {}           -- values considered secret (by identity)
W.spec = { idx = 3, id = 73, name = "Protection", role = "TANK" }
W.group = 1             -- talent group (dual spec): the only spec signal on Forever
W.class = "WARRIOR"
W.ahPrices = {}
W.weapon = { false, 0, 0, nil, false, 0, 0, nil }
W.searches = {}
W.adv = {}
W.prints = {}
W.events = {}

local frames = {}
local Obj = {}
Obj.__index = function(t, k)
    local v = rawget(Obj, k)
    if v ~= nil then return v end
    if type(k) == "string" and k:match("^[A-Z]") then return function() return nil end end
    return nil
end
function Obj:Show() self._shown = true end
function Obj:Hide() self._shown = false end
function Obj:SetShown(v) self._shown = v and true or false end
function Obj:IsShown() return self._shown ~= false end
function Obj:IsVisible() return self._shown ~= false end
function Obj:SetScript(k, fn) self._scripts = self._scripts or {}; self._scripts[k] = fn end
function Obj:GetScript(k) return self._scripts and self._scripts[k] end
function Obj:HookScript(k, fn) self._hooks = self._hooks or {}; self._hooks[k] = fn end
function Obj:SetAttribute(k, v) self._attr = self._attr or {}; self._attr[k] = v end
function Obj:GetAttribute(k) return self._attr and self._attr[k] end
function Obj:SetText(t) self._text = t end
function Obj:GetText() return self._text or "" end
function Obj:GetNumber() return tonumber(self._text) or 0 end
function Obj:SetChecked(v) self._checked = v end
function Obj:GetChecked() return self._checked end
function Obj:HasFocus() return false end
function Obj:SetMovable(v) self._movable = v end
function Obj:WrapScript(frame, script, pre, post) frame._wrap = frame._wrap or {}; frame._wrap[script] = { pre, post } end
function Obj:SetFrameRef(k, f) self._refs = self._refs or {}; self._refs[k] = f end
function Obj:GetFrameRef(k) return self._refs and self._refs[k] end
function Obj:GetName() return self._name end
function Obj:IsMovable() return self._movable == true end
function Obj:GetTop() return 500 end
function Obj:GetEffectiveScale() return 1 end
function Obj:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function Obj:GetFrameLevel() return 1 end
function Obj:GetPoint() return "CENTER", nil, "CENTER", 10, 20 end
function Obj:SetPoint(...) self._point = { ... } end
function Obj:RegisterEvent(e) self._events = self._events or {}; self._events[e] = true end
function Obj:RegisterUnitEvent(e) self._events = self._events or {}; self._events[e] = true end
function Obj:CreateTexture() return setmetatable({ _shown = true }, Obj) end
function Obj:CreateFontString() return setmetatable({ _shown = true }, Obj) end
function Obj:SetDesaturated(v) self._desat = v end
function Obj:SetColorTexture(r, g, b, a) self._color = { r, g, b, a } end
function Obj:SetCooldown(s, d) self._cd = { s, d } end
function Obj:Clear() self._cd = nil end

function CreateFrame(kind, name, parent, template)
    local f = setmetatable({ _kind = kind, _name = name, _parent = parent, _template = template, _shown = true }, Obj)
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
UIParent = CreateFrame("Frame", "UIParent")
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
GameTooltip.lines = {}
function GameTooltip:AddLine(t) self.lines[#self.lines + 1] = tostring(t) end
function GameTooltip:AddDoubleLine(a, b) self.lines[#self.lines + 1] = tostring(a) .. " = " .. tostring(b) end
function GameTooltip:SetItemByID(id) self.lines = { "item " .. id } end
UISpecialFrames = {}
ChatFontNormal = {}
StaticPopupDialogs = {}
function StaticPopup_Show() return {} end
function tinsert(t, v) table.insert(t, v) end
HOOKS = {}
function hooksecurefunc(t, name, fn) if type(t) == "table" then HOOKS[name] = fn end end
function print(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end W.prints[#W.prints + 1] = table.concat(t, " ") end
function GetLocale() return "enUS" end
function GetTime() return W.time end
function GetInboxNumItems() return 0 end
function GetInboxItem() return nil end
function time() return W.time end
function date() return "2026-12-07" end
function InCombatLockdown() return W.combat end
function IsShiftKeyDown() return false end
function IsInInstance() return false end
function UnitClass() return "Warrior", W.class end
function UnitName() return "Tester" end
function GetSpecialization() return W.spec.idx end
C_SpecializationInfo = { GetActiveSpecGroup = function() return W.group end }
function GetSpecializationInfo() return W.spec.id, W.spec.name, "", 1, W.spec.role end
function RegisterStateDriver(f, k, v) f._driver = v end
function GetCursorInfo() return nil end
function ClearCursor() end
function GetCursorPosition() return 0, 470 end
function GetItemInfoInstant(id) return tonumber(id) end
function GetMerchantNumItems() return 2 end
function GetMerchantItemID(i) return ({ 8925, 99999 })[i] end
function GetMerchantItemInfo(i)
    if i == 1 then return "Crystal Vial", 1, 450, 1, -1, true, true, false end
    return "Limited thing", 1, 100, 1, 5, true, true, false
end
function GetWeaponEnchantInfo() return unpack(W.weapon) end
C_Timer = {
    After = function(_, fn) fn() end,
    NewTimer = function(_, fn) fn(); return { Cancel = function() end } end,
}
C_Item = {
    GetItemNameByID = function(id) return "Item" .. id end,
    RequestLoadItemDataByID = function() end,
    GetItemCount = function(id) return W.bags[id] or 0 end,
    GetItemIconByID = function() return 134400 end,
    GetItemQualityByID = function() return 1 end,
    GetItemSpell = function(id) return "Use", 1000000 + id end,
}
C_Container = { GetItemCooldown = function() return 0, 0, 1 end }
C_UnitAuras = {
    GetPlayerAuraBySpellID = function(sid)
        for _, a in ipairs(W.auras) do if a.spellId == sid then return a end end
        return nil
    end,
    GetAuraDataByIndex = function(_, i) return W.auras[i] end,
}
function issecretvalue(v) return W.secret[v] == true end
ITEM_QUALITY_COLORS = { [1] = { hex = "|cffffffff" } }
SlashCmdList = {}

Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function(_, id) return W.ahPrices[id] end,
    GetAuctionAgeByItemID = function() return 0 end,
    MultiSearchExact = function(_, terms) W.searches[#W.searches + 1] = terms end,
    MultiSearchAdvanced = function(_, terms) W.adv[#W.adv + 1] = terms end,
    RegisterForDBUpdate = function(_, cb) W.dbCallback = cb end,
} } }
AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")

-------------------------------------------------------------------------------
-- Load the addon in .toc order
-------------------------------------------------------------------------------
-- every global the addon assigns, even to the value it already had: such a write taints the
-- variable for Blizzard's code (author, 2026-12-09: StaticPopupDialogs = StaticPopupDialogs or {})
local GLOBAL_WRITES = {}
ADDON_ENV = setmetatable({}, { __index = _G, __newindex = function(_, k, v)
    GLOBAL_WRITES[k] = true
    rawset(_G, k, v)
end })
local G_BEFORE = {}
for k, v in pairs(_G) do G_BEFORE[k] = v end
local NS = {}
local toc = {}
for line in io.lines(ROOT .. "/sado_Conso.toc") do
    if line:match("%.lua%s*$") then toc[#toc + 1] = line:gsub("%s+$", "") end
end
for _, file in ipairs(toc) do
    local chunk, err = loadfile(ROOT .. "/" .. file)
    if not chunk then error(err) end
    setfenv(chunk, ADDON_ENV)
    chunk("sado_Conso", NS)
end
local Core, D = NS.Core, NS.Data
local function fire(event, ...)
    for _, f in ipairs(frames) do
        if f._events and f._events[event] and f._scripts and f._scripts.OnEvent then
            f._scripts.OnEvent(f, event, ...)
        end
    end
end

-------------------------------------------------------------------------------
-- Core: money and time
-------------------------------------------------------------------------------
eq(Core.MoneyPlain(12345), "1g 23s 45c", "money full")
eq(Core.MoneyPlain(10000), "1g", "money gold only")
eq(Core.MoneyPlain(5), "5c", "money copper")
eq(Core.MoneyPlain(0), "0c", "money zero")
eq(Core.MoneyPlain(-250), "-2s 50c", "money negative")
eq(Core.Money(12345, true):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), "1g 23s", "money short drops copper")
eq(Core.ShortTime(7200), "2h", "time h")
eq(Core.ShortTime(2580), "43m", "time m")
eq(Core.ShortTime(42), "42s", "time s")
eq(Core.ShortTime(0), "", "time zero")
eq(Core.ParseTime("5"), 300, "parse bare = minutes")
eq(Core.ParseTime("90s"), 90, "parse s")
eq(Core.ParseTime("1h"), 3600, "parse h")
eq(Core.ParseTime("x"), nil, "parse bad")

-------------------------------------------------------------------------------
-- Core: costs with a private recipe book
-------------------------------------------------------------------------------
local realData = NS.Data
NS.Data = {
    Recipes = {
        [100] = { s = 1, p = "Alchemy", n = 1, r = { { 200, 3 }, { 300, 1 } } },  -- elixir: 3 herb + vial
        [400] = { s = 2, p = "Alchemy", n = 2, r = { { 500, 2 }, { 300, 1 } } },  -- makes 2
        [500] = { s = 3, p = "Alchemy", n = 1, r = { { 600, 1 } } },              -- crafted reagent
        [700] = { s = 4, p = "Alchemy", n = 1, r = { { 800, 1 } } },              -- cycle 700 <-> 800
        [800] = { s = 5, p = "Alchemy", n = 1, r = { { 700, 1 } } },
    },
    Vendor = { [300] = 500 },
    Catalog = { [100] = { cat = "elixir" }, [900] = { cat = "juju", noAH = true } },
}
NS.Env.VendorPrice = function() return nil end
W.ahPrices = { [100] = 5000, [200] = 1000 }
local ev = Core.Evaluate(100)
eq(ev.craft, 3500, "craft cost = 3x1000 + vial 500")
eq(ev.margin, 1500, "margin = ah - craft")
eq(ev.verdict, "craft", "crafting cheaper")
W.ahPrices[100] = 3000
eq(Core.Evaluate(100).verdict, "buy", "buying cheaper")
W.ahPrices[100] = 3520
eq(Core.Evaluate(100).verdict, "even", "within 2 % is even")
W.ahPrices[200] = nil
ev = Core.Evaluate(100)
eq(ev.craft, nil, "missing reagent price -> no craft cost")
eq(ev.node.complete, false, "node incomplete")
eq(ev.verdict, nil, "no verdict without craft cost")
-- reagent cheaper to craft than to buy; recipe making 2
W.ahPrices = { [500] = 900, [600] = 100 }
local c400 = Core.CraftCost(400)
eq(c400, (2 * 100 + 500) / 2, "per unit uses crafted reagent and divides by output")
W.ahPrices = { [500] = 50, [600] = 100 }
eq(Core.CraftCost(400), (2 * 50 + 500) / 2, "buys reagent when cheaper than crafting it")
local pl
-- crafted reagent bought when crafting it saves under 5 % of the finished cost (author)
W.ahPrices = { [500] = 105, [600] = 100 }
local c, nd = Core.CraftCost(400)
eq(c, (2 * 105 + 500) / 2, "reagent bought: crafting saves 5c, under 5 % of 350c")
eq(nd.children[1].source, "ah", "reagent source is AH")
eq(nd.children[1].craftSkipped, true, "tooltip flag: craft skipped")
pl = Core.CheapestPlan(400, 2)
eq(#pl.crafts, 1, "plan: only the finished item is crafted")
local b500
for _, b in ipairs(pl.buys) do if b.id == 500 then b500 = b end end
ok(b500 ~= nil, "plan: buys the crafted reagent"); eq(b500 and b500.qty, 2, "plan: 2 reagents")
local savedPct = NS.Env.ReagentCraftPct
NS.Env.ReagentCraftPct = function() return 0 end
eq(Core.CraftCost(400), (2 * 100 + 500) / 2, "threshold 0 %: cheapest always")
eq(#Core.CheapestPlan(400, 2).crafts, 2, "threshold 0 %: plan crafts the reagent")
NS.Env.ReagentCraftPct = savedPct
W.ahPrices = { [500] = 140, [600] = 100 }
eq(Core.CraftCost(400), (2 * 100 + 500) / 2, "reagent crafted: saves 40c >= 5 % of 350c")
W.ahPrices = { [600] = 100 }
eq(Core.CraftCost(400), (2 * 100 + 500) / 2, "reagent without buy price is crafted")
-- vendor price beats AH
W.ahPrices = { [300] = 9999, [200] = 1000 }
eq(Core.CraftCost(100), 3500, "vendor price used over higher AH price")
-- cycle guard
W.ahPrices = {}
local cc = Core.CraftCost(700)
eq(cc, nil, "cycle without prices -> nil, no infinite loop")
W.ahPrices = { [800] = 10 }
eq(Core.CraftCost(700), 10, "cycle with price resolves")
-- search ids
W.ahPrices = {}
local ids = Core.SearchIDs(400, true)
eq(table.concat(ids, ","), "400,500,600", "search: item, reagents depth first, vendor vial skipped")
eq(table.concat(Core.SearchIDs(400, false), ","), "400", "shift: item only")
eq(#Core.SearchIDs(900, true), 0, "noAH items never searched")
local l = Core.NewList("t")
Core.AddEntry(l, 100); Core.AddEntry(l, 400)
eq(table.concat(Core.SearchIDsForList(l, true), ","), "100,200,400,500,600", "list search dedupes")
local terms, missing = Core.SearchTerms({ 100, 200 })
eq(#terms, 2, "terms from names"); eq(#missing, 0, "no missing names")
-- cheapest plan (the "Cheapest way" window)
W.ahPrices = { [100] = 5000, [200] = 1000 }
pl = Core.CheapestPlan(100, 2)
eq(pl.method, "craft", "plan: craft when cheaper")
eq(pl.total, 7000, "plan total = 6 herbs + 2 vials")
eq(pl.buyFinished, 10000, "plan: buy finished x2")
eq(pl.craftAll, 7000, "plan: craft x2")
eq(#pl.buys, 2, "plan: two items to buy")
eq(pl.buys[1].id, 200, "plan: dearest first"); eq(pl.buys[1].qty, 6, "plan: 6 herbs")
eq(pl.buys[2].source, "vendor", "plan: vial from merchant")
eq(#pl.crafts, 1, "plan: one craft"); eq(pl.crafts[1].crafts, 2, "plan: 2 crafts")
W.ahPrices = { [100] = 3000, [200] = 1000 }
pl = Core.CheapestPlan(100, 2)
eq(pl.method, "ah", "plan: buy when cheaper"); eq(pl.total, 6000, "plan: buy total")
eq(#pl.crafts, 0, "plan: nothing to craft when buying")
W.ahPrices = { [500] = 900, [600] = 100 }
pl = Core.CheapestPlan(400, 3)
eq(pl.crafts[#pl.crafts].id, 400, "plan: finished item crafted last")
eq(pl.crafts[1].id, 500, "plan: crafted reagent first")
eq(pl.crafts[#pl.crafts].crafts, 2, "plan: whole crafts (3 needed, makes 2)")
eq(pl.crafts[1].qty, 4, "plan: reagent for 2 crafts")
eq(pl.total, 4 * 100 + 2 * 500, "plan: total with crafted reagent")
W.ahPrices = {}
pl = Core.CheapestPlan(100, 1)
eq(pl.total, nil, "plan: missing price -> no total")
eq(pl.partial, 500, "plan: partial total"); eq(pl.missing[1], 200, "plan: missing herb listed")
eq(pl.method, "craft", "plan: unknown prices still show the recipe")
pl = Core.CheapestPlan(700, 1)
ok(pl ~= nil and #pl.missing == 1, "plan: cycle guarded")
eq(Core.CheapestPlan(100, 0).qty, 1, "plan: qty at least 1")

-- owned items: bags + bank + mailbox + AH purchases on their way (author, 2026-12-13)
do
    local St = NS.Stock
    -- character DB not loaded yet at this point of the tests: a stand-in
    local savedCharDB = NS.Main.CharDB
    local cdb = { stock = { mail = {}, bank = {}, pending = {} } }
    NS.Main.CharDB = function() return cdb end
    W.ahPrices = { [100] = 5000, [200] = 1000 }
    W.bags[200] = 4
    pl = Core.CheapestPlan(100, 2)
    eq(pl.buys[1].id, 200, "owned: herbs still bought"); eq(pl.buys[1].qty, 2, "owned: 6 needed - 4 in bags = 2")
    eq(#pl.owned, 1, "owned: listed"); eq(pl.owned[1].id, 200, "owned: herb"); eq(pl.owned[1].qty, 4, "owned: 4 used")
    eq(pl.total, 2 * 1000 + 2 * 500, "owned: total only counts what is bought")
    W.bags[200], cdb.stock.bank[200], cdb.stock.mail[200] = 1, 2, 1
    cdb.stock.pending = { { id = 200, n = 1, t = W.time } }
    local c = St.Count(200)
    eq(c.bags, 1, "count: bags"); eq(c.bank, 2, "count: bank"); eq(c.mail, 1, "count: mail")
    eq(c.pending, 1, "count: AH purchase on its way"); eq(c.total, 5, "count: total")
    eq(NS.Env.OwnedCount(200), 5, "env owned count")
    pl = Core.CheapestPlan(100, 2)
    eq(pl.buys[1].qty, 1, "owned: bags + bank + mail + purchase deducted")
    W.bags[200], cdb.stock.bank[200], cdb.stock.mail[200], cdb.stock.pending = 9, nil, nil, {}
    pl = Core.CheapestPlan(100, 2)
    eq(#pl.buys, 1, "owned: herbs all owned, only the vial left"); eq(pl.buys[1].id, 300, "owned: vial")
    eq(pl.owned[1].qty, 6, "owned: only what is needed is taken")
    W.bags[200] = nil
    -- the finished item itself is not deducted
    W.bags[100] = 5
    pl = Core.CheapestPlan(100, 2)
    eq(pl.crafts[1].crafts, 2, "owned: finished item not deducted"); eq(#pl.owned, 0, "owned: nothing listed")
    W.bags[100] = nil
    -- owned intermediate: no craft and none of its reagents
    W.ahPrices = { [500] = 900, [600] = 100 }
    W.bags[500] = 4
    pl = Core.CheapestPlan(400, 3)
    eq(#pl.crafts, 1, "owned intermediate: only the finished item is crafted")
    for _, b in ipairs(pl.buys) do ok(b.id ~= 600 and b.id ~= 500, "owned intermediate: nothing bought for it") end
    eq(pl.owned[1].id, 500, "owned intermediate listed"); eq(pl.owned[1].qty, 4, "owned intermediate: 4")
    W.bags[500] = nil
    -- a pool shared by several plans counts one stack once
    W.ahPrices = { [100] = 5000, [200] = 1000 }
    W.bags[200] = 4
    local pool = {}
    pl = Core.CheapestPlan(100, 1, false, pool)
    eq(pl.owned[1].qty, 3, "pool: first plan takes 3")
    pl = Core.CheapestPlan(100, 1, false, pool)
    eq(pl.owned[1].qty, 1, "pool: second plan takes the last one"); eq(pl.buys[1].qty, 2, "pool: buys the rest")
    -- AH search: owned reagents get no quantity and are left out
    W.bags[200] = 6
    local q = Core.SearchQuantities(100, 2, true)
    eq(q[200], nil, "search: owned herbs not searched for"); eq(q[100], 2, "search: finished item kept")
    eq(table.concat(Core.DropOwned({ 100, 200 }, q), ","), "100", "search: owned reagent dropped")
    eq(table.concat(Core.DropOwned({ 100, 200 }, nil), ","), "100,200", "search: no quantities, nothing dropped")
    W.bags[200] = 2
    q = Core.SearchQuantities(100, 2, true)
    eq(q[200], 4, "search: quantity minus owned")
    W.bags[200] = nil
    -- default quantity of a list entry: bank and mail count too
    cdb.stock.bank[100] = 3
    eq(Core.DefaultQty({ id = 100, qty = 5 }), 2, "default qty: bank deducted")
    cdb.stock.bank[100] = nil
    -- bank cache: containers from Enum.BagIndex, snapshot while the bank is open
    local bc = St.BankContainers({ Backpack = 0, Bag_1 = 1, ReagentBag = 5, Bank = -1, Reagentbank = -3,
        CharacterBankTab_1 = 6, AccountBankTab_1 = 12 })
    eq(table.concat(bc, ","), "-3,-1,6,12", "bank containers from the enum")
    eq(table.concat(St.BankContainers(nil), ","), "-3,-1,6,7,8,9,10,11,12", "bank containers without the enum")
    local bankBags = { [-1] = { { itemID = 200, stackCount = 5 }, false, { itemID = 300 } }, [6] = { { itemID = 200, stackCount = 2 } } }
    local savedC = C_Container
    C_Container = {
        GetContainerNumSlots = function(b) return bankBags[b] and #bankBags[b] or 0 end,
        GetContainerItemInfo = function(b, i) local x = bankBags[b][i]; return x or nil end,
    }
    local cc = St.ContainerCounts({ -1, 6, 7 }, C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo)
    eq(cc[200], 7, "container counts summed"); eq(cc[300], 1, "stack count defaults to 1")
    local savedEnum = Enum
    Enum = { BagIndex = { Bank = -1, CharacterBankTab_1 = 6 } }
    fire("PLAYERBANKSLOTS_CHANGED")
    eq(cdb.stock.bank[200], nil, "bank: not read while closed")
    fire("BANKFRAME_OPENED")
    eq(cdb.stock.bank[200], 7, "bank: snapshot at opening")
    bankBags[6] = {}; fire("BAG_UPDATE_DELAYED")
    eq(cdb.stock.bank[200], 5, "bank: follows moves while open")
    fire("BANKFRAME_CLOSED"); bankBags[-1] = {}; fire("BAG_UPDATE_DELAYED")
    eq(cdb.stock.bank[200], 5, "bank: snapshot kept once closed")
    eq(St.Count(200).bank, 5, "count: bank from the cache")
    C_Container, Enum = savedC, savedEnum
    cdb.stock.bank = {}
    -- pure helpers
    local inbox = { { { 200, 3 }, { 300, 1 } }, { { 200, 2 } } }
    local mc = St.MailCounts(2, function(i, a)
        local it = inbox[i][a]
        if it then return "x", it[1], 1, it[2] end
    end, 16)
    eq(mc[200], 5, "mail counts: summed"); eq(mc[300], 1, "mail counts: second item")
    eq(#St.PruneAfterSnapshot({ { id = 1, n = 1, t = 100 }, { id = 2, n = 1, t = 198 } }, 200), 1, "snapshot keeps recent purchases")
    eq(#St.PruneOld({ { id = 1, n = 1, t = 0 }, { id = 2, n = 1, t = 40 * 86400 } }, 40 * 86400 + 1), 1, "old purchases dropped")
    eq(St.PendingCount({ { id = 1, n = 2 }, { id = 1, n = 3 }, { id = 2, n = 9 } }, 1), 5, "pending count")
    -- mailbox snapshot from events
    local savedNum, savedItem = GetInboxNumItems, GetInboxItem
    GetInboxNumItems = function() return 2 end
    GetInboxItem = function(i, a) local it = inbox[i][a]; if it then return "x", it[1], 1, it[2] end end
    fire("MAIL_INBOX_UPDATE")
    eq(cdb.stock.mail[200], nil, "mail: not read while the mailbox is closed")
    fire("MAIL_SHOW"); fire("MAIL_INBOX_UPDATE")
    eq(cdb.stock.mail[200], 5, "mail: snapshot taken")
    fire("MAIL_CLOSED")
    inbox = { {}, {} }; fire("MAIL_INBOX_UPDATE")
    eq(cdb.stock.mail[200], 5, "mail: snapshot kept once closed")
    -- AH purchases
    local itemResults = { { auctionID = 77, quantity = 2 } }
    C_AuctionHouse = {
        ConfirmCommoditiesPurchase = function() end, PlaceBid = function() end,
        GetNumItemSearchResults = function() return #itemResults end,
        GetItemSearchResultInfo = function(_, i) return itemResults[i] end,
    }
    St.Hook()
    ok(HOOKS.ConfirmCommoditiesPurchase ~= nil and HOOKS.PlaceBid ~= nil, "AH purchase hooks")
    cdb.stock.pending = {}
    HOOKS.ConfirmCommoditiesPurchase(200, 3)
    fire("COMMODITY_PURCHASE_FAILED"); fire("COMMODITY_PURCHASE_SUCCEEDED")
    eq(St.Count(200).pending, 0, "commodity: failed purchase not counted")
    HOOKS.ConfirmCommoditiesPurchase(200, 3); fire("COMMODITY_PURCHASE_SUCCEEDED")
    eq(St.Count(200).pending, 3, "commodity: purchase counted until the mailbox is read")
    fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 300 })
    HOOKS.PlaceBid(78, 100); fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 78)
    eq(St.Count(300).pending, 0, "item: unknown auction not counted")
    HOOKS.PlaceBid(77, 100); fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 77)
    eq(St.Count(300).pending, 2, "item: buyout counted")
    W.time = W.time + 10
    fire("MAIL_SHOW"); fire("MAIL_INBOX_UPDATE"); fire("MAIL_CLOSED")
    eq(#cdb.stock.pending, 0, "purchases in the mailbox snapshot are not counted twice")
    -- tooltip line only when something is outside the bags
    local tt = { lines = {}, AddLine = function(self, t) self.lines[#self.lines + 1] = t end }
    W.bags[200] = 2; cdb.stock.mail = {}
    St.AddTooltip(tt, 200); eq(#tt.lines, 0, "tooltip: bags only, no line")
    cdb.stock.bank[200] = 3
    St.AddTooltip(tt, 200); eq(tt.lines[1], "Owned: 5 (bags 2, bank 3)", "tooltip: owned line")
    W.bags[200], C_AuctionHouse = nil, nil
    NS.Main.CharDB = savedCharDB
    GetInboxNumItems, GetInboxItem = savedNum, savedItem
    ok(io.open(ROOT .. "/sado_Conso_Camelot.toc"):read("*a"):find("sado_Conso_Stock.lua", 1, true), "Camelot toc loads the stock file")
end
NS.Data = realData
NS.Env.VendorPrice = function(id) return NS.Main.DB() and NS.Main.DB().vendor[id] or nil end

-------------------------------------------------------------------------------
-- Core: lists, export / import
-------------------------------------------------------------------------------
l = Core.NewList("Raid: Fury, 100%*")
local e, new = Core.AddEntry(l, 13510, 2, true)
ok(new and e.qty == 2 and e.bar, "add entry")
local _, again = Core.AddEntry(l, 13510, 5)
ok(not again and #l.entries == 1, "no duplicate")
Core.AddEntry(l, 250351, 1, false, 600)
Core.AddEntry(l, 13452, 3, true)
ok(Core.MoveEntry(l, 3, 1) and l.entries[1].id == 13452, "move up")
ok(not Core.MoveEntry(l, 9, 1), "move out of range")
ok(Core.MoveEntry(l, 1, 99) and l.entries[3].id == 13452, "move clamps to end")
eq(table.concat(Core.PreviewSlots(5, 2, 4), ","), "1,4,2,3,5", "preview drag down")
eq(table.concat(Core.PreviewSlots(5, 4, 1), ","), "2,3,4,1,5", "preview drag up")
eq(table.concat(Core.PreviewSlots(3, 2, 2), ","), "1,2,3", "preview no move")
-- preview slots match the real move
do
    local t = Core.NewList("p")
    for i = 1, 6 do Core.AddEntry(t, 1000 + i) end
    local slots = Core.PreviewSlots(6, 5, 2)
    local drawn = {}
    for i = 1, 6 do drawn[slots[i]] = t.entries[i].id end
    Core.MoveEntry(t, 5, 2)
    local same = true
    for i = 1, 6 do if drawn[i] ~= t.entries[i].id then same = false end end
    ok(same, "preview == result of the drop")
end
ok(Core.SetQty(l, 13510, -4) and Core.FindEntry(l, 13510).qty == 0, "qty floor 0")
Core.SetQty(l, 13510, 3)
eq(#Core.BarEntries(l), 2, "bar entries")
eq(Core.WarnOf(Core.FindEntry(l, 250351), 300), 600, "per-item warn")
eq(Core.WarnOf(Core.FindEntry(l, 13510), 300), 300, "default warn")
local s = Core.Export(l)
local back = Core.Import(s)
ok(back ~= nil, "import ok")
eq(back.name, "Raid: Fury, 100%*", "name escaped round trip")
eq(#back.entries, 3, "entries round trip")
eq(back.entries[1].id, 13510, "order kept")
eq(back.entries[2].warn, 600, "warn kept")
eq(back.entries[3].bar, true, "bar kept")
eq(back.entries[1].qty, 3, "qty kept")
-- bar-only items (bind on pickup) are kept out of the AH panel and searches
do
    local savedBind = NS.Env.ItemBind
    local binds = { [2820] = 1, [19950] = 1, [13510] = 2 }
    NS.Env.ItemBind = function(id) return binds[id] end
    local t = Core.NewList("bar only")
    Core.AddEntry(t, 13510, 1, true); Core.AddEntry(t, 19950, 1, true); Core.AddEntry(t, 2820, 1, true)
    ok(Core.IsNoAH(19950), "bind on pickup: not at the AH")
    ok(not Core.IsNoAH(13510), "bind on equip: at the AH")
    ok(Core.IsNoAH(2820), "catalog noAH")
    eq(#Core.AHEntries(t), 1, "AH panel: only the flask")
    eq(table.concat(Core.SearchIDsForList(t, false), ","), "13510", "search all skips bar-only items")
    eq(#Core.SearchIDs(19950, true), 0, "bind on pickup never searched")
    eq(#Core.BarEntries(t), 3, "bar keeps every ticked item")
    Core.SetAtAH(t, 19950, true)
    eq(#Core.AHEntries(t), 2, "player can force an item at the AH")
    Core.SetAtAH(t, 13510, false)
    eq(#Core.AHEntries(t), 1, "player can hide an item from the AH")
    local back2 = Core.Import(Core.Export(t))
    eq(back2.entries[1].ah, false, "hidden flag round trip")
    eq(back2.entries[2].ah, true, "forced flag round trip")
    eq(back2.entries[3].ah, nil, "automatic flag round trip")
    eq(Core.CopyList(t).entries[1].ah, false, "copy keeps the AH flag")
    Core.SetAtAH(t, 13510, nil)
    ok(Core.AtAH(Core.FindEntry(t, 13510)), "back to automatic")
    NS.Env.ItemBind = savedBind
end
local bad, err = Core.Import("hello")
ok(bad == nil and err == "IMPORT_BAD_PREFIX", "bad prefix")
bad, err = Core.Import("SCONSO1:x:abc*1")
ok(bad == nil and err == "IMPORT_BAD_ITEM", "bad item")
bad, err = Core.Import("   ")
ok(bad == nil and err == "IMPORT_EMPTY", "empty")
ok(Core.RemoveEntry(back, 13510) and #back.entries == 2, "remove")

-------------------------------------------------------------------------------
-- Data integrity (the generated file)
-------------------------------------------------------------------------------
local nCat = 0
for id, ce in pairs(D.Catalog) do
    nCat = nCat + 1
    ok(type(id) == "number" and ce.cat and ce.en, "catalog entry " .. tostring(id))
    ok(NS.L["CAT_" .. ce.cat] ~= "CAT_" .. ce.cat, "category has a label: " .. ce.cat)
end
ok(nCat >= 80, "catalog size")
for key, p in pairs(D.Presets) do
    for _, it in ipairs(p.items) do
        ok(D.Catalog[it[1]] ~= nil, "preset " .. key .. " item " .. it[1] .. " in catalog")
    end
end
for id, r in pairs(D.Recipes) do
    ok(type(r.r) == "table" and #r.r > 0 and (r.n or 0) >= 1, "recipe " .. id)
end
for sid, key in pairs(D.SpecPreset) do ok(D.Presets[key] ~= nil, "spec " .. sid .. " preset") end
ok(D.Presets.generic ~= nil, "generic preset")
-- every catalog item with a client recipe got it (crafted consumables are compared to reagents)
ok(D.Recipes[13510] and D.Recipes[13510].p == "Alchemy", "flask of the titans recipe")
ok(D.Recipes[13446] and D.Recipes[13446].p == "FirstAid", "Forever: major healing potion is First Aid")
eq(D.Vendor[8925], 500, "crystal vial merchant price")

-------------------------------------------------------------------------------
-- Main: SavedVariables, presets per spec, mirror
-------------------------------------------------------------------------------
fire("ADDON_LOADED", "sado_Conso")
eq(sado_ConsoCharDB.bar.locked, false, "first load: bar unlocked")
eq(sado_ConsoCharDB.bar.point, nil, "first load: default position")
fire("PLAYER_LOGIN")
local M = NS.Main
local active = M.ActiveList()
ok(active ~= nil, "active list created at login")
eq(active.preset, "tank_warrior", "prot warrior spec 73 -> tank preset")
ok(#active.entries > 5, "preset filled")
eq(sado_ConsoCharDB.specList.g1, M.ActiveKey(), "talent group 1 -> list remembered")
ok(sado_ConsoCharDB.mirror[M.ActiveKey()] ~= nil, "list mirrored per character")
-- spec switch
W.spec = { idx = 2, id = 72, name = "Fury", role = "DAMAGER" }
W.group = 2
fire("ACTIVE_TALENT_GROUP_CHANGED")
eq(M.ActiveList().preset, "warrior_dps", "talent group 2 (fury) -> dps preset")
eq(sado_ConsoCharDB.specList.g2, M.ActiveKey(), "talent group 2 -> its own list")
local nLists = 0 for _ in pairs(sado_ConsoDB.lists) do nLists = nLists + 1 end
eq(nLists, 2, "two lists, one per spec")
-- unknown spec id -> class + role fallback
W.spec = { idx = 1, id = 9999, name = "Arms?", role = "DAMAGER" }
eq(Core.PresetKeyFor("WARRIOR", 9999, "DAMAGER"), "warrior_dps", "fallback class+role")
eq(Core.PresetKeyFor("MAGE", nil, nil), "mage", "fallback class only")
eq(Core.PresetKeyFor("UNKNOWN", nil, nil), "generic", "fallback generic")
W.spec = { idx = 2, id = 72, name = "Fury", role = "DAMAGER" }
-- edits stamp and mirror
local key = M.ActiveKey()
W.time = 2000
Core.SetQty(M.ActiveList(), M.ActiveList().entries[1].id, 7)
M.Touch(key)
eq(sado_ConsoDB.lists[key].stamp, 2000, "touch stamps")
-- account SavedVariables not read back: restore from the character mirror
local savedChar = sado_ConsoCharDB
sado_ConsoDB = nil
sado_ConsoCharDB = savedChar
fire("ADDON_LOADED", "sado_Conso")
ok(sado_ConsoDB.lists[key] ~= nil and sado_ConsoDB.lists[key].entries[1].qty == 7, "lists restored from mirror")
ok(sado_ConsoDB.nextId > tonumber(key:match("%d+")), "nextId after restored keys")
-- delete guards
local keys = M.SortedKeys()
ok(M.DeleteList(keys[1]), "delete one list")
-- the spec whose list was deleted gets a fresh one from its preset at the next refresh
ok(M.ActiveList() ~= nil, "active spec always has a list")
local saved = sado_ConsoDB.lists
sado_ConsoDB.lists = { only = Core.NewList("only") }
local okDel = M.DeleteList("only")
ok(not okDel, "cannot delete the last list")
sado_ConsoDB.lists = saved
fire("PLAYER_LOGIN")

-------------------------------------------------------------------------------
-- Merchant learning
-------------------------------------------------------------------------------
eq(_G.sado_ConsoBar._point[1], "CENTER", "default bar position: middle of the screen")
sado_ConsoCharDB.bar.locked = true -- the rest of the tests run with a locked bar

fire("MERCHANT_SHOW")
eq(sado_ConsoDB.vendor[8925], 450, "unlimited merchant item learned")
eq(sado_ConsoDB.vendor[99999], nil, "limited stock not learned")
eq(Core.VendorPrice(8925), 450, "learned price beats static table")

-------------------------------------------------------------------------------
-- Bar: buff states, learning, secret values, combat cache
-------------------------------------------------------------------------------
local Bar = NS.Bar
eq(Bar.BuffState(13446), "none", "potion is not a buff")
eq(Bar.BuffState(13510), "missing_unknown", "flask without known aura and absent")
sado_ConsoDB.learnedAura[13510] = 17626
eq(Bar.BuffState(13510), "missing", "flask aura known, absent")
W.auras = { { spellId = 17626, expirationTime = W.time + 3000, auraInstanceID = 5 } }
local st, v = Bar.BuffState(13510)
ok(st == "time" and v == 3000, "flask remaining 3000 s")
W.auras[1].expirationTime = 0
st, v = Bar.BuffState(13510)
ok(st == "time" and v == math.huge, "no expiry")
-- combat: aura hidden -> countdown from the last plain reading
W.auras = { { spellId = 17626, expirationTime = W.time + 1000, auraInstanceID = 5 } }
Bar.BuffState(13510)
W.combat = true; W.auras = {}; W.time = W.time + 100
st, v = Bar.BuffState(13510)
ok(st == "time" and v == 900, "combat: cached countdown")
-- secret expiration
local secretExp = {}
W.secret[secretExp] = true
W.auras = { { spellId = 17626, expirationTime = secretExp, auraInstanceID = 5 } }
st = Bar.BuffState(13510)
eq(st, "secret", "secret values detected")
W.combat = false; W.auras = {}
eq(Bar.BuffState(13510), "missing", "out of combat, absent -> missing, cache cleared")
-- learning: food eats then Well Fed
W.auras = {}
Bar.BeginLearn(250071)
W.auras = { { spellId = 1000000 + 250071 } }     -- eating buff = the item's spell
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[250071], nil, "eating buff ignored")
W.auras = { { spellId = 1000000 + 250071 }, { spellId = 24799 } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[250071], 24799, "well fed learned")
-- Forever: the eating aura is not the item's spell; told apart by its 30 s duration (2026-12-11)
sado_ConsoDB.learnedAura[13934] = nil
W.auras = {}
Bar.BeginLearn(13934)
W.auras = { { spellId = 433, duration = 30, expirationTime = W.time + 30 } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[13934], nil, "30 s eating aura (other ID) ignored")
W.auras = { { spellId = 433, duration = 30, expirationTime = W.time + 20 }, { spellId = 18192, duration = 900, expirationTime = W.time + 900 } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[13934], 18192, "Well Fed (15 min) learned")
-- Well Fed already up: the new meal refreshes it
sado_ConsoDB.learnedAura[13934] = nil
W.auras = { { spellId = 18192, duration = 900, expirationTime = W.time + 100 } }
Bar.BeginLearn(13934)
W.auras = { { spellId = 433, duration = 30, expirationTime = W.time + 30 }, { spellId = 18192, duration = 900, expirationTime = W.time + 900 } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[13934], 18192, "refreshed Well Fed learned")
-- a priest's buff landing during the meal is not the food's buff (2026-12-13, Prayer of Fortitude)
sado_ConsoDB.learnedAura[20452] = nil
W.auras = {}
Bar.BeginLearn(20452)
W.auras = { { spellId = 433, duration = 30, expirationTime = W.time + 30, sourceUnit = "player" },
    { spellId = 21564, duration = 7200, expirationTime = W.time + 7200, sourceUnit = "party1", isFromPlayerOrPlayerPet = false } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[20452], nil, "buff cast by someone else not learned")
W.auras[3] = { spellId = 24799, duration = 900, expirationTime = W.time + 900, sourceUnit = "player", isFromPlayerOrPlayerPet = true }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[20452], 24799, "own Well Fed learned after it")
sado_ConsoDB.learnedAura[20452] = nil
W.auras = {}
Bar.BeginLearn(20452)
W.auras = { { spellId = 21564, duration = 7200, expirationTime = W.time + 7200, sourceUnit = "raid3" } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[20452], nil, "other caster told by sourceUnit too")
W.auras = {}
-- alcohol: the buff is the item's own spell, long: learned
sado_ConsoDB.learnedAura[21151] = nil
W.auras = {}
Bar.BeginLearn(21151)
W.auras = { { spellId = 1000000 + 21151, duration = 900, expirationTime = W.time + 900 } }
fire("UNIT_AURA", "player")
eq(sado_ConsoDB.learnedAura[21151], 1000000 + 21151, "alcohol buff learned")
ok(not Core.IsFoodBuff(5, 25, 9), "short aura is eating")
ok(Core.IsFoodBuff(5, nil, 9), "unknown duration, not the item spell: buff")
ok(not Core.IsFoodBuff(9, nil, 9), "unknown duration, item spell: eating")
-- old wrong learnings are forgotten once (1.12.2)
sado_ConsoDB.wellFedFix = nil
sado_ConsoDB.learnedAura[13934] = 433
sado_ConsoDB.learnedAura[13510] = 17626
fire("ADDON_LOADED", "sado_Conso")
eq(sado_ConsoDB.learnedAura[13934], nil, "food learning reset")
eq(sado_ConsoDB.learnedAura[13510], 17626, "flask learning kept")
eq(sado_ConsoDB.wellFedFix, true, "reset done once")
sado_ConsoDB.wellFedFix2 = nil
sado_ConsoDB.learnedAura[20452] = 21564
sado_ConsoDB.learnedAura[13510] = 17626
fire("ADDON_LOADED", "sado_Conso")
eq(sado_ConsoDB.learnedAura[20452], nil, "1.13.1: food learning reset again")
eq(sado_ConsoDB.learnedAura[13510], 17626, "1.13.1: flask learning kept")
eq(sado_ConsoDB.wellFedFix2, true, "1.13.1: reset done once")
W.auras = {}
-- weapon enchant learning
W.weapon = { false, 0, 0, nil, false, 0, 0, nil }
Bar.BeginLearn(18262)
W.weapon = { true, 1800000, 0, 2506, false, 0, 0, nil }
fire("UNIT_INVENTORY_CHANGED", "player")
eq(sado_ConsoDB.learnedEnchant[18262], 2506, "enchant learned")
st, v = Bar.BuffState(18262)
ok(st == "time" and v == 1800, "weapon enchant remaining")

-------------------------------------------------------------------------------
-- UIs: drive them (catches nil errors)
-------------------------------------------------------------------------------
W.bags[13510] = 1
Bar.Rebuild()
Bar.UpdateAll()
local shownButtons = 0
for i = 1, 40 do
    local b = _G["sado_ConsoBarButton" .. i]
    if b and b:IsShown() and b.itemID then
        shownButtons = shownButtons + 1
        ok(b:GetAttribute("item") == "item:" .. b.itemID, "button item attribute " .. i)
    end
end
eq(shownButtons, #Core.BarEntries(M.ActiveList()), "one button per bar entry")
W.combat = true
Core.AddEntry(M.ActiveList(), 12404, 1, true)
M.Touch(M.ActiveKey())
W.combat = false
fire("PLAYER_REGEN_ENABLED")
local found = false
for i = 1, 40 do local b = _G["sado_ConsoBarButton" .. i]; if b and b.itemID == 12404 and b:IsShown() then found = true end end
ok(found, "layout deferred to after combat")
-- gadgets: second block snapped under the consumables
sado_ConsoCharDB.bar.perRow = 4
Core.AddEntry(M.ActiveList(), 2820, 1, true, nil, 1)   -- inserted FIRST in the list...
M.Touch(M.ActiveKey())
Bar.Rebuild()
local gadgetY, minMainY, gadgetX
for i = 1, 60 do
    local b = _G["sado_ConsoBarButton" .. i]
    if b and b:IsShown() and b.itemID then
        local y = b._point[5]
        if b.itemID == 2820 then gadgetY, gadgetX = y, b._point[4]
        elseif not minMainY or y < minMainY then minMainY = y end
    end
end
ok(gadgetY and minMainY and gadgetY < minMainY, "...but shown below every consumable")
eq(gadgetX, 0, "gadget row starts at the left")
eq(Bar.BuffState(2820), "none", "gadget has no buff border logic")
local m2, g2 = Core.SplitBarEntries(M.ActiveList())
ok(#g2 == 1 and g2[1].id == 2820 and #m2 > 0, "split bar entries")
sado_ConsoCharDB.bar.perRow = 10
sado_ConsoCharDB.bar.show = "nocombat"; Bar.Rebuild()
eq(_G.sado_ConsoBar._driver, "[combat] hide; show", "hide in combat driver")
sado_ConsoCharDB.bar.show = "always"; Bar.Rebuild()

-- weapon picker: a stone / oil / poison opens MH / OH buttons (secure snippets simulated)
do
    W.inv = { [16] = 1001, [17] = 1002 }
    W.invClass = { [1001] = 2, [1002] = 2 }
    _G.GetInventoryItemID = function(_, slot) return W.inv[slot] end
    _G.GetInventoryItemTexture = function(_, slot) return W.inv[slot] and (500 + slot) or nil end
    local savedInstant = GetItemInfoInstant
    _G.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, W.invClass[id] or 0 end
    ok(Bar.IsWeaponItem(12404), "stone is a weapon item")
    ok(Bar.IsWeaponItem(8928), "poison in the catalog")
    ok(not Bar.IsWeaponItem(13510), "flask is not a weapon item")
    local savedName = NS.Env.ItemName
    NS.Env.ItemName = function(id) return id == 424242 and "Instant Poison VII" or savedName(id) end
    ok(Bar.IsWeaponItem(424242), "unknown poison recognised by name")
    NS.Env.ItemName = savedName
    Bar.Rebuild()
    local stoneBtn
    for i = 1, 60 do local b = _G["sado_ConsoBarButton" .. i]; if b and b.itemID == 12404 and b:IsShown() then stoneBtn = b end end
    ok(stoneBtn ~= nil, "stone on the bar")
    eq(stoneBtn:GetAttribute("sconsoWeapon"), 1, "stone button flagged weapon")
    local picker, header = _G.sado_ConsoWeaponPicker, _G.sado_ConsoBarHeader
    local p1, p2 = _G.sado_ConsoWeaponPick1, _G.sado_ConsoWeaponPick2
    ok(picker and p1 and p2, "picker built")
    eq(p1:GetAttribute("type"), "macro", "pick buttons are macros")
    ok(p2:IsShown(), "OH shown with an off-hand weapon")
    eq(p1.tag:GetText(), "MH", "MH tag"); eq(p2.tag:GetText(), "OH", "OH tag")
    -- run the restricted snippets with the mock frames as handles
    local function run(snippet, selfF, down)
        local f = assert(loadstring("local self, button, down, owner = ...\n" .. snippet))
        return f(selfF, "LeftButton", down, header)
    end
    stoneBtn._name = "sado_ConsoBarButtonX"
    picker:Hide()
    local pre = stoneBtn._wrap.OnClick[1]
    eq(run(pre, stoneBtn, true), false, "mouse down: click cancelled, picker untouched")
    ok(not picker:IsShown(), "down does not open")
    eq(run(pre, stoneBtn, false), false, "weapon click is not a use")
    ok(picker:IsShown(), "picker opened")
    eq(p1:GetAttribute("macrotext"), "/use item:12404\n/use 16", "MH macro")
    eq(p2:GetAttribute("macrotext"), "/use item:12404\n/use 17", "OH macro")
    run(pre, stoneBtn, false)
    ok(not picker:IsShown(), "second click closes")
    run(pre, stoneBtn, false)
    run(p1._wrap.OnClick[2], p1, true)
    ok(picker:IsShown(), "pick: stays open on mouse down")
    run(p1._wrap.OnClick[2], p1, false)
    ok(not picker:IsShown(), "pick: closes after the click")
    local flaskBtn
    for i = 1, 60 do local b = _G["sado_ConsoBarButton" .. i]; if b and b.itemID == 13510 and b:IsShown() then flaskBtn = b end end
    if flaskBtn then eq(run(flaskBtn._wrap.OnClick[1], flaskBtn, false), nil, "flask click goes through") end
    -- shield in the off hand: no OH button
    W.invClass[1002] = 4
    fire("PLAYER_EQUIPMENT_CHANGED")
    ok(not p2:IsShown(), "OH hidden with a shield")
    W.combat = true; W.invClass[1002] = 2
    fire("PLAYER_EQUIPMENT_CHANGED")
    ok(not p2:IsShown(), "no protected change in combat")
    W.combat = false
    fire("PLAYER_REGEN_ENABLED")
    ok(p2:IsShown(), "OH back after combat")
    _G.GetItemInfoInstant = savedInstant
end

fire("AUCTION_HOUSE_SHOW")
ok(NS.AH.IsShown(), "AH panel shown")
NS.AH.Refresh()
NS.AH.SearchItem(13510, true, 2)
ok(#W.adv == 1 and #W.adv[1] >= 4, "flask search: item + reagents")
eq(W.adv[1][1].searchString, "Item13510", "first term is the item")
eq(W.adv[1][1].isExact, true, "exact search")
eq(W.adv[1][1].quantity, 2, "finished item: wanted quantity")
do
    local need = {}
    for _, t in ipairs(W.adv[1]) do need[t.searchString] = t.quantity end
    local r = NS.Data.Recipes[13510]
    eq(need["Item" .. r.r[1][1]], r.r[1][2] * 2, "reagent quantity for 2 flasks (30x Gromsblood each)")
end
NS.AH.SearchItem(13510, false, 3)
eq(#W.adv[2], 1, "shift search: item only"); eq(W.adv[2][1].quantity, 3, "shift search quantity")
NS.AH.SearchList()
ok(#W.adv[3] > 10, "search all")
-- older Auctionator without MultiSearchAdvanced: plain exact search
do
    local A = NS.AuctionatorAPI()
    local saved = A.MultiSearchAdvanced
    A.MultiSearchAdvanced = nil
    NS.AH.SearchItem(13510, false, 3)
    eq(W.searches[#W.searches][1], "Item13510", "fallback to MultiSearchExact")
    A.MultiSearchAdvanced = saved
end
-- names the advanced API refuses fall back too
local savedName = NS.Env.ItemName
NS.Env.ItemName = function(id) return id == 13510 and 'Bad"Name' or savedName(id) end
local nAdv = #W.adv
NS.AH.SearchItem(13510, false, 1)
eq(#W.adv, nAdv, "refused name: no advanced search")
NS.Env.ItemName = savedName
eq(Core.DefaultQty({ id = 13510, qty = 0 }), 1, "default qty 1")
do
    local t = Core.NewList("q1"); Core.AddEntry(t, 13510, 20)
    local q = Core.SearchQuantitiesForList(t, true, 1)
    local r = NS.Data.Recipes[13510]
    eq(q[13510], 1, "search all: 1 flask")
    eq(q[r.r[1][1]], r.r[1][2], "search all: reagents for 1 flask")
end
GameTooltip.lines = {}
NS.AH.FillTooltip(GameTooltip, 13510, M.ActiveList().entries[1])
ok(#GameTooltip.lines > 5, "tooltip filled")
if W.dbCallback then W.dbCallback() end
-- click a row: search + cheapest-way window docked to the panel
do
    local panel = _G.sado_ConsoAHPanel
    ok(panel:IsMovable(), "AH panel movable")
    local onDrag = panel:GetScript("OnDragStart"); ok(onDrag ~= nil, "AH panel drag start")
    ok(panel:GetScript("OnDragStop") ~= nil, "AH panel drag stop")
    local entry = M.ActiveList().entries[1]
    NS.Plan.Show(panel, entry.id, entry)
    ok(NS.Plan.IsShown(), "plan window shown")
    ok(NS.Plan.LineCount() >= 3, "plan window has lines")
    eq(NS.Plan.Current().qty, NS.Plan.DefaultQty(entry.id, entry), "plan default qty")
    NS.Plan.SetQty(7); eq(NS.Plan.Current().qty, 7, "plan qty editable")
    eq(NS.Plan.DefaultQty(), 1, "Cheapest way: qty 1 by default")
    NS.AH.Show()
    ok(not NS.Plan.IsShown(), "plan window closed when the panel reopens")
end
fire("AUCTION_HOUSE_CLOSED")
ok(not NS.AH.IsShown(), "AH panel hidden")

NS.Editor.Toggle()
NS.Editor.Refresh()
NS.Editor.AddItem(13454)
-- drag the 1st row to the 3rd slot with the live preview
do
    local list = M.ActiveList()
    local first = list.entries[1].id
    local rowsMoved = 0
    for i = 1, 60 do
        -- rows are anonymous: reach them through the editor's drag API
    end
    local fakeRow = { index = 1, itemID = first, SetAlpha = function() end }
    NS.Editor.BeginDrag(fakeRow)
    NS.Editor.EndDrag()
    ok(list.entries[1].id ~= nil, "drag without movement keeps the list")
end
ok(Core.FindEntry(M.ActiveList(), 13454) ~= nil, "editor adds to selected (active) list")
do
    NS.Editor.ShowCatalog()
    local texts = NS.Editor.CatalogTexts()
    ok(#texts > 50, "catalog lines drawn")
    local raw = false
    for _, t in ipairs(texts) do if t:find("SEC_") or t:find("SLOT_") then raw = true; io.stdout:write("raw key: " .. t .. "\n") end end
    ok(not raw, "no raw locale key in the catalog")
end
-- lock/unlock toggle button in the editor
do
    local btn = NS.Editor.LockButton()
    ok(btn ~= nil, "editor has a lock button")
    sado_ConsoCharDB.bar.show = "never"
    M.SetBarLocked(true)
    eq(btn:GetText(), NS.L.ED_BAR_UNLOCK_BTN, "locked bar: button offers unlock")
    eq(sado_ConsoBar._driver, "hide", "locked bar in 'never' mode stays hidden")
    btn:GetScript("OnClick")(btn)
    eq(sado_ConsoCharDB.bar.locked, false, "button unlocks the bar")
    eq(btn:GetText(), NS.L.ED_BAR_LOCK_BTN, "unlocked bar: button offers lock")
    eq(sado_ConsoBar._driver, "show", "unlocked bar is shown to be dragged")
    btn:GetScript("OnClick")(btn)
    eq(sado_ConsoCharDB.bar.locked, true, "button locks the bar again")
    eq(sado_ConsoBar._driver, "hide", "relocked bar returns to its show mode")
    sado_ConsoCharDB.bar.show = "always"
    NS.Bar.Rebuild()
end
NS.Editor.Toggle()

SlashCmdList.SADOCONSO("unlock"); eq(sado_ConsoCharDB.bar.locked, false, "unlock")
SlashCmdList.SADOCONSO("lock"); eq(sado_ConsoCharDB.bar.locked, true, "lock")
SlashCmdList.SADOCONSO("debug")
SlashCmdList.SADOCONSO("help")

-- stacking slots (catalog shown one slot at a time)
do
    local known = {}
    for _, def in ipairs(NS.Data.Slots) do
        known[def[1]] = true
        ok(NS.L_EN["SLOT_" .. def[1]] ~= nil, "slot name EN: " .. def[1])
        ok(NS.L_EN["SEC_" .. def[2]] ~= nil, "section name EN: " .. def[2])
    end
    local allSlotted = true
    for id, ce in pairs(NS.Data.Catalog) do
        if not known[ce.slot] then allSlotted = false; io.stdout:write("no slot: " .. id .. "\n") end
    end
    ok(allSlotted, "every catalog item has a known slot")
    local t = Core.NewList("slots")
    Core.AddEntry(t, 250351); Core.AddEntry(t, 9206); Core.AddEntry(t, 13452)
    Core.AddEntry(t, 13446); Core.AddEntry(t, 13444)
    eq(table.concat(Core.SlotConflicts(t, 250351), ","), "9206", "Grizzly vs Greater Strength")
    eq(#Core.SlotConflicts(t, 13452), 0, "Mongoose stacks with Strength elixirs")
    eq(#Core.SlotConflicts(t, 13446), 0, "potions never flagged")
    Core.AddEntry(t, 250350)
    eq(#Core.SlotConflicts(t, 250350), 3, "Ferocity: Agility + its Strength")
    local lines = Core.CatalogLines(function(id, ce) return ce.en end)
    eq(lines[1].section, "flask", "flasks first")
    local inStr, sawStr = {}, false
    local cur
    for _, line in ipairs(lines) do
        if line.slot then cur = line.slot; if line.slot == "str" then sawStr = true end
        elseif line.section then cur = nil
        elseif cur == "str" then inStr[line.id] = true end
    end
    ok(sawStr and inStr[250351] and inStr[9206] and not inStr[13452], "Strength slot block")
    local b = Core.NewList("blasted")
    Core.AddEntry(b, 8412); Core.AddEntry(b, 13452); Core.AddEntry(b, 8410)
    eq(table.concat(Core.SlotConflicts(b, 8412), ","), "8410", "Scorpok stacks with Mongoose, not with ROIDS")
    local filtered = Core.CatalogLines(function(id, ce) if id == 13510 then return ce.en end end)
    eq(#filtered, 2, "filter: section + item, no slot header for a lone item")
end

-- language: French on demand, catalog notes and sources too
do
    for id, ce in pairs(NS.Data.Catalog) do
        if ce.note then ok(ce.note_fr ~= nil, "French note: " .. id) end
        if ce.src then ok(ce.src_fr ~= nil, "French source: " .. id) end
    end
    NS.SetLocale("frFR")
    eq(NS.LOCALE, "frFR", "French client")
    eq(NS.L.ED_COL_BAR, "Barre", "UI string in French")
    eq(NS.CatalogText(Core.CatalogEntry(2820), "note"), NS.Data.Catalog[2820].note_fr, "French catalog note")
    eq(NS.CatalogText(Core.CatalogEntry(2820), "src"), NS.Data.Catalog[2820].src_fr, "French catalog source")
    NS.SetLocale("enUS")
    eq(NS.L.ED_COL_BAR, "Bar", "English client")
    eq(NS.CatalogText(Core.CatalogEntry(2820), "note"), NS.Data.Catalog[2820].note, "English catalog note")
end

-- wanted quantity: max stack size by default (author, 2026-12-08)
do
    local saved = NS.Env.StackSize
    NS.Env.StackSize = function(id) return ({ [13452] = 20, [13510] = 1 })[id] end
    local t = Core.NewList("stack")
    local e = Core.AddEntry(t, 13452)
    eq(e.qty, nil, "no number: automatic")
    eq(Core.WantOf(e), 20, "automatic = max stack")
    eq(Core.WantOf(Core.AddEntry(t, 13510)), 1, "flask stack of 1")
    eq(Core.WantOf(Core.AddEntry(t, 424242)), 1, "unknown stack: 1")
    Core.SetQty(t, 13452, 7); eq(Core.WantOf(e), 7, "player's number wins")
    Core.SetQty(t, 13452, nil); eq(Core.WantOf(e), 20, "back to automatic")
    local back = Core.Import(Core.Export(t))
    eq(back.entries[1].qty, nil, "automatic survives export/import")
    ok(Core.Export(t):find("13452%*s") ~= nil, "export writes s for automatic")
    local pl = Core.ListFromPreset("rogue", NS.Data.Presets.rogue)
    local allAuto = true
    for _, x in ipairs(pl.entries) do if x.qty ~= nil then allAuto = false end end
    ok(allAuto, "presets use the max stack")
    local old = Core.NewList("old", "rogue")
    local items = NS.Data.Presets.rogue.items
    Core.AddEntry(old, items[1][1], items[1][2]); Core.AddEntry(old, items[2][1], 99)
    ok(Core.MigrateStackQty(old), "old list migrated")
    eq(old.entries[1].qty, nil, "preset number -> automatic")
    eq(old.entries[2].qty, 99, "player's number kept")
    ok(not Core.MigrateStackQty(old), "migration runs once")
    NS.Env.StackSize = saved
end

-- setup wizard (author, 2026-12-08): explosives by Engineering, speedrun, several specs
do
    local D = NS.Data
    local function ids(items) local t = {} for _, it in ipairs(items) do t[it[1]] = true end return t end
    local eng = ids(Core.PresetItems(D.Presets.warrior_dps, { eng = true }))
    ok(eng[10646] and eng[18641] and eng[15993], "engineer: Sapper, Dense Dynamite, Thorium Grenade")
    ok(not eng[260817] and not eng[260816], "engineer: no EZ-Thro")
    local safe = ids(Core.PresetItems(D.Presets.warrior_dps, { eng = false }))
    ok(safe[260817] and safe[260814] and safe[260816], "non-engineer: EZ-Thro Dark Bomb, SAF-T Clever Dynamite, EZ-Thro Thorium Grenade")
    ok(not safe[10646] and not safe[18641] and not safe[15993], "non-engineer: no Engineering bomb")
    for _, id in ipairs({ 10646, 18641, 15993 }) do ok(D.Catalog[id].eng == true, "catalog: needs Engineering " .. id) end
    for _, id in ipairs({ 260817, 260814, 260816 }) do ok(not D.Catalog[id].eng, "catalog: anyone can use " .. id) end
    local hunter = ids(Core.PresetItems(D.Presets.hunter, { eng = true }))
    ok(hunter[18641] and not hunter[10646], "hunter: ranged set, no Sapper")
    local mage = ids(Core.PresetItems(D.Presets.mage, { eng = true, speedrun = true }))
    ok(not mage[10646] and not mage[260817], "mage: no explosives")
    ok(mage[2820] and mage[7189] and mage[10724] and mage[4984] and mage[2459], "speedrun: every run-speed item")
    ok(not ids(Core.PresetItems(D.Presets.mage, {}))[2820], "no speedrun: no stopwatch")
    local n, seen, dup = 0, {}, false
    for _, it in ipairs(Core.PresetItems(D.Presets.healer, { speedrun = true })) do
        if seen[it[1]] then dup = true end; seen[it[1]] = true; n = n + 1
    end
    ok(not dup, "Swiftness Potion etc. not twice")
    local l = Core.ListFromPreset("warrior_dps", D.Presets.warrior_dps, "x", { eng = true, speedrun = true })
    eq(l.opts.eng, true, "list remembers eng"); eq(l.opts.speedrun, true, "list remembers speedrun")
    local onBar = {}
    for _, e in ipairs(l.entries) do onBar[e.id] = e.bar end
    eq(onBar[10646], true, "explosives on the bar"); eq(onBar[2820], true, "speedrun items on the bar")
    -- migration of a list made before the wizard: its Engineering bombs had preset numbers
    local old = Core.NewList("old", "warrior_dps")
    Core.AddEntry(old, 10646, 5); Core.AddEntry(old, 18641, 3)
    Core.MigrateStackQty(old)
    eq(old.entries[1].qty, nil, "legacy Sapper 5 -> automatic"); eq(old.entries[2].qty, 3, "changed number kept")

    -- Engineering from the professions
    eq(Core.HasEngineering({ GetProfessions = function() return 3, 4 end,
        GetProfessionInfo = function(i) return "x", 1, 1, 300, 0, 0, i == 4 and 202 or 171 end }), true, "engineering found")
    eq(Core.HasEngineering({ GetProfessions = function() return 3 end,
        GetProfessionInfo = function() return "x", 1, 1, 300, 0, 0, 171 end }), false, "no engineering")
    eq(Core.HasEngineering({}), nil, "client cannot tell")
    eq(Core.HasEngineering({ C_SkillInfo = { GetNumSkillLines = function() return 2 end,
        GetSkillLineInfo = function(i) return i == 2 and { skillID = 202, rank = 150 } or { skillID = 197, rank = 50 } end } }),
        true, "engineering from the skill list")
    eq(Core.HasEngineering({ C_SkillInfo = { GetNumSkillLines = function() return 1 end,
        GetSkillLineInfo = function() return { skillID = 202, rank = 0 } end } }), false, "rank 0 is not engineering")
    eq(Core.HasEngineering({ GetProfessions = function() error("x") end }), nil, "error: cannot tell")

    -- bar blocks
    local a, b = Core.NewList("a"), Core.NewList("b")
    Core.AddEntry(a, 13452, nil, true); Core.AddEntry(a, 13510, nil, true); Core.AddEntry(a, 2820, nil, true)
    Core.AddEntry(b, 13510, nil, true); Core.AddEntry(b, 250351, nil, true); Core.AddEntry(b, 2820, nil, true)
    local bl, gd = Core.BarBlocks({ a, b }, "active")
    eq(#bl, 1, "active: one block"); eq(#bl[1], 2, "active: first list only"); eq(#gd, 1, "active: gadget")
    bl, gd = Core.BarBlocks({ a, b }, "merged")
    eq(#bl, 1, "merged: one block"); eq(#bl[1], 3, "merged: union without duplicates")
    eq(bl[1][3].id, 250351, "merged: first list's order first"); eq(#gd, 1, "merged: gadget once")
    bl, gd = Core.BarBlocks({ a, b }, "all")
    eq(#bl, 2, "all: one block per list"); eq(#bl[2], 2, "all: second block"); eq(#gd, 1, "all: gadget once")
    bl = Core.BarBlocks({ Core.NewList("e"), b }, "all")
    eq(#bl, 1, "all: empty block dropped")

    -- wizard flow on the character (talent groups: Forever gives no spec)
    local M = NS.Main
    local cdb = sado_ConsoCharDB
    cdb.setup.done = false
    cdb.tutoDone = nil
    GetProfessions = function() return 1 end
    GetProfessionInfo = function() return "Engineering", 1, 300, 300, 0, 0, 202 end
    local savedSpec, savedGroup = W.spec, W.group
    W.group = 1
    M.ActiveKey()
    local g1Key = cdb.specList.g1
    NS.Setup.Show()
    local F = NS.Setup.Frame()
    ok(F:IsShown(), "wizard shown")
    local R = NS.Setup.Rows()
    eq(R[1].cards[1].name:GetText(), "Arms", "warrior specs offered: Arms")
    eq(R[1].cards[3].name:GetText(), "Protection", "warrior specs offered: Protection")
    ok(not R[1].cards[4]:IsShown(), "row 1: no None card")
    eq(R[2].cards[4].name:GetText(), NS.L.SETUP_NONE, "row 2: None card")
    ok(R[1].label:GetText():find(NS.L.SETUP_ACTIVE, 1, true) ~= nil, "active group marked")
    eq(NS.Setup.Choices().groups.g1, "prot", "group 1 guessed from its tank list")
    eq(NS.Setup.Choices().groups.g2, "arms", "group 2 guessed from its dps list (first match)")
    eq(F.eng:GetChecked(), true, "engineer detected and ticked")
    ok(F.warn:IsShown(), "warns: existing lists will be replaced")
    R[2].cards[2]:GetScript("OnClick")(R[2].cards[2])           -- Fury for group 2
    ok(NS.Setup.ModeCards().merged:IsShown(), "bar choice shown with two specs")
    NS.Setup.ModeCards().merged:GetScript("OnClick")()
    local ch = NS.Setup.Choices()
    eq(ch.groups.g2, "fury", "fury picked"); eq(ch.mode, "merged", "merged bar chosen")
    R[2].cards[4]:GetScript("OnClick")(R[2].cards[4])           -- None
    ok(not NS.Setup.ModeCards().merged:IsShown(), "no bar choice with one spec")
    eq(NS.Setup.Choices().mode, "active", "one spec: active bar")
    R[2].cards[2]:GetScript("OnClick")(R[2].cards[2])
    ok(NS.Setup.Create(), "lists created")
    eq(cdb.setup.done, true, "wizard done")
    eq(cdb.specList.g1, g1Key, "group 1 list rebuilt in place (no orphan)")
    eq(cdb.setup.groupSpec.g2, "fury", "group 2 spec saved")
    local fury = M.GetList(cdb.specList.g2)
    ok(fury ~= nil, "group 2 list"); eq(fury.preset, "warrior_dps", "Fury preset")
    ok(fury.name:find("Fury", 1, true) == 1, "list named after the spec")
    local has = {}
    for _, e in ipairs(fury.entries) do has[e.id] = true end
    ok(has[10646] and not has[260817], "engineer explosives in the Fury list")
    eq(cdb.bar.mode, "merged", "bar mode saved")
    eq(#M.BarLists(), 2, "merged bar reads both lists")
    M.SetBarMode("active"); eq(#M.BarLists(), 1, "active mode: one list")
    M.SetBarMode("all"); NS.Bar.Rebuild()
    -- a druid gets four specs + None
    W.class = "DRUID"
    NS.Setup.Show()
    eq(R[1].cards[3].name:GetText(), "Feral (bear)", "druid: bear spec")
    ok(R[2].cards[5]:IsShown(), "druid row 2: None after 4 specs")
    NS.SetLocale("frFR"); NS.Setup.Show()
    eq(R[1].cards[2].name:GetText(), "Farouche (félin)", "spec names in French")
    NS.SetLocale("enUS")
    W.class = "WARRIOR"
    NS.Setup.Hide()
    -- tour after the first setup
    local T, step = NS.Setup.Tutorial()
    ok(T and T:IsShown(), "tour shown after the first setup"); eq(step, 1, "tour step 1")
    eq(T.text:GetText(), NS.L.TUTO_1, "tour text")
    for _ = 1, #NS.Setup.TUTO - 1 do T.next:GetScript("OnClick")() end
    _, step = NS.Setup.Tutorial(); eq(step, #NS.Setup.TUTO, "tour last step")
    eq(T.next:GetText(), NS.L.TUTO_DONE, "last button closes")
    -- placement: under the bar, or above it when the bar sits at the bottom of the screen
    local fb = { GetBottom = function() return 600 end }
    local p1, _, p3 = NS.Setup.TutorialAnchor(fb)
    eq(p1 .. ">" .. p3, "TOP>BOTTOM", "tour under a bar with room below")
    fb.GetBottom = function() return 40 end
    p1, _, p3 = NS.Setup.TutorialAnchor(fb)
    eq(p1 .. ">" .. p3, "BOTTOM>TOP", "tour above a bar at the bottom of the screen")
    T.next:GetScript("OnClick")()
    ok(not T:IsShown(), "tour closed"); eq(cdb.tutoDone, true, "tour not shown again")
    -- rerun: previous choices back, no tour, Keep keeps lists
    NS.Setup.Show()
    eq(NS.Setup.Choices().groups.g2, "fury", "rerun: previous specs back")
    ok(F.keep:IsShown(), "rerun: keep button")
    local before = #M.GetList(cdb.specList.g2).entries
    F.speedrun:SetChecked(true)
    NS.Setup.Keep()
    eq(#M.GetList(cdb.specList.g2).entries, before, "keep: lists untouched")
    eq(cdb.setup.opts.speedrun, true, "keep: choice saved for later lists")
    -- lists of 1.8 and before sat under "i1": they become the primary group's
    local c2 = { specList = { i1 = "c9" } }
    sado_ConsoCharDB, c2 = c2, sado_ConsoCharDB
    fire("ADDON_LOADED", "sado_Conso")
    eq(sado_ConsoCharDB.specList.g1, "c9", "i1 migrated to g1"); eq(sado_ConsoCharDB.specList.i1, nil, "i1 removed")
    sado_ConsoCharDB = c2
    fire("ADDON_LOADED", "sado_Conso")
    for _, k in ipairs({ "SETUP_TITLE", "SETUP_ENG_TIP", "BAR_MODE_ALL", "TUTO_1", "TUTO_5", "ED_SETUP_BTN" }) do
        ok(NS.L_FR[k] ~= nil, "French text: " .. k)
    end
    M.SetBarMode("active")
    W.spec, W.group = savedSpec, savedGroup
    GetProfessions, GetProfessionInfo = nil, nil
end

-- AH panel: icons never greyed (author, 2026-12-08)
do
    W.bags = {}
    NS.AH.Show(); NS.AH.Refresh()
    local grey = false
    for _, r in ipairs(NS.AH.Rows and NS.AH.Rows() or {}) do if r.icon._desat then grey = true end end
    ok(#NS.AH.Rows() > 0, "AH rows built")
    ok(not grey, "AH icons not greyed with empty bags")
end

-- bar timers centred on the icon; buff time to the top when the cooldown countdown is there too
do
    local b
    for i = 1, 60 do local x = _G["sado_ConsoBarButton" .. i]; if x and x.itemID and x:IsShown() and not x.gadget then b = x; break end end
    ok(b ~= nil, "a bar button")
    if b then
        local savedCd = C_Container.GetItemCooldown
        C_Container.GetItemCooldown = function() return 0, 0, 1 end
        b.time:SetText("29m"); NS.Bar.UpdateButton(b)
        eq(b.time._point[1], "CENTER", "timer centred")
        C_Container.GetItemCooldown = function() return W.time - 10, 120, 1 end
        local savedState = NS.Bar.BuffState
        NS.Bar.BuffState = function() return "time", 600 end
        NS.Bar.UpdateButton(b)
        eq(b.time._point[1], "TOP", "buff time on top when the cooldown countdown is shown")
        NS.Bar.BuffState = function() return "missing" end
        NS.Bar.UpdateButton(b)
        eq(b.time._point[1], "CENTER", "cooldown only: centre free for its countdown")
        NS.Bar.BuffState = savedState
        C_Container.GetItemCooldown = savedCd
        NS.Bar.UpdateButton(b)
    end
    -- same stone on both hands: two timers, not centred
    local stone
    for i = 1, 60 do local x = _G["sado_ConsoBarButton" .. i]; if x and x.weapon and x:IsShown() then stone = x end end
    ok(stone ~= nil, "a weapon item on the bar")
    if stone then
        local savedW = W.weapon
        NS.Main.DB().learnedEnchant[stone.itemID] = 1643
        W.weapon = { true, 1740000, 0, 1643, true, 200000, 0, 1643 }
        NS.Bar.UpdateButton(stone)
        eq(stone.time:GetText(), "29m", "main-hand time"); eq(stone.time2:GetText(), "3m", "off-hand time")
        eq(stone.time._point[1], "TOP", "main-hand time on top")
        eq(NS.Bar.BuffState(stone.itemID), "time", "weapon state")
        eq(select(2, NS.Bar.BuffState(stone.itemID)), 200, "border follows the shorter hand")
        W.weapon = { true, 1740000, 0, 1643, true, 200000, 0, 9999 }
        NS.Bar.UpdateButton(stone)
        eq(stone.time2:GetText(), "", "one hand only: no second timer")
        eq(stone.time._point[1], "CENTER", "one hand only: centred")
        W.weapon = savedW
        NS.Main.DB().learnedEnchant[stone.itemID] = nil
        NS.Bar.UpdateButton(stone)
    end
end

-- bar rows evenly spaced: gadget rows use the same gap (author, 2026-12-08)
do
    local ys, seen = {}, {}
    for i = 1, 60 do
        local x = _G["sado_ConsoBarButton" .. i]
        if x and x:IsShown() and x._point then
            local y = x._point[5]
            if not seen[y] then seen[y] = true; ys[#ys + 1] = y end
        end
    end
    table.sort(ys, function(a, b) return a > b end)
    ok(#ys >= 2, "bar has several rows")
    local even = true
    for i = 3, #ys do if (ys[i - 1] - ys[i]) ~= (ys[1] - ys[2]) then even = false end end
    ok(even, "same gap between every bar row")
end

-- windows opaque, and the wizard never on top of the editor (author, 2026-12-08)
do
    NS.Editor.Show()
    local ed = _G.sado_ConsoEditor
    ok(ed:IsShown(), "editor open")
    NS.Setup.Show()
    local wiz = NS.Setup.Frame()
    ok(wiz:IsShown() and not ed:IsShown(), "wizard opens: editor hidden")
    wiz:Hide(); wiz:GetScript("OnHide")(wiz)
    ok(ed:IsShown(), "wizard closed: editor back")
    NS.Setup.Show(); NS.Editor.Show()
    ok(ed:IsShown() and not wiz:IsShown(), "editor opens: wizard hidden")
    ed:Hide()
end
for _, f in ipairs({ "sado_Conso_Editor.lua", "sado_Conso_Setup.lua", "sado_Conso_AH.lua", "sado_Conso_Plan.lua" }) do
    local src = io.open(ROOT .. "/" .. f):read("*a")
    ok(not src:find("UI%-DialogBox%-Background%-Dark"), "opaque background in " .. f)
end

-- presets from the WoWSims Forever ranking (2026-12-08)
do
    local P = NS.Data.Presets
    local function has(key, id) for _, it in ipairs(P[key].items) do if it[1] == id then return true end end return false end
    ok(has("warlock_aff", 13603) and has("warlock", 13701), "warlock imbues per spec")
    ok(has("healer", 13511) and has("healer", 20748) and has("healer_disc", 250075), "healer presets")
    ok(has("rogue", 20844) and has("paladin_ret", 3829) and has("tank_druid", 250070), "simmed picks")
    ok(has("paladin_ret", 13512) and not has("paladin_ret", 13510), "Ret: Supreme Power")
    for cls, list in pairs(NS.Data.ClassSpecs) do
        for _, sp in ipairs(list) do ok(P[sp.preset] ~= nil, "spec preset exists: " .. cls .. "/" .. sp.key) end
    end
    eq(NS.Data.Catalog[13603].cat, "misc", "warlock stone: plain use, no weapon picker")
    ok(has("warrior_dps", 8410) and has("rogue", 8412) and has("hunter", 12460), "jujus / Blasted Lands in the presets")
    ok(has("warrior_dps", 274274) and has("warrior_dps", 13510), "Natural flask suggested next to Titans")
    for key in pairs(P) do ok(not has(key, 18262), "no Elemental Sharpening Stone (not obtainable yet): " .. key) end
    ok(has("warrior_dps", 12404), "Dense Sharpening Stone instead")
end

-- stacking rules from wowhead "How consumables stack in WoW Forever" (2026-12-08)
do
    eq(NS.Data.Catalog[18284].slot, "alcohol", "Kreeg's: alcohol slot")
    eq(NS.Data.Catalog[21151].slot, "alcohol", "Rumsey: alcohol slot")
    local l = { entries = { { id = 21151 }, { id = 18284 }, { id = 250071 } } }
    local c = NS.Core.SlotConflicts(l, 18284)
    eq(#c, 1, "one alcohol at a time: Kreeg's vs Rumsey")
    eq(c[1], 21151, "the conflict is Rumsey (not the Well Fed food)")
    eq(NS.Data.Catalog[9421].slot, "rune", "healthstone shares the rune cooldown")
    for _, id in ipairs({ 250351, 13452, 250337, 250338, 250348 }) do
        ok((NS.Data.Catalog[id].note or ""):find("only once") ~= nil, "crit counted once note: " .. id)
    end
    eq(NS.Data.Catalog[8423].slot, "blasted", "Cerebral Cortex: Blasted Lands slot")
    local P = NS.Data.Presets
    for _, k in ipairs({ "shaman_enh", "shaman_ele", "mage", "warlock_aff", "warlock", "priest_shadow", "druid_balance" }) do
        local f = false
        for _, it in ipairs(P[k].items) do if it[1] == 8423 then f = true end end
        ok(f, "Cerebral Cortex in caster preset " .. k)
    end
end

-- recipes patched with the hotfixes of December 11, 2026 (author, 2026-12-13)
do
    local function q(item, re) for _, r in ipairs(NS.Data.Recipes[item].r) do if r[1] == re then return r[2] end end return 0 end
    eq(q(13510, 8846), 20, "Titans: 20 Gromsblood"); eq(q(13510, 13423), 6, "Titans: 6 Stonescale Oil")
    eq(q(13512, 13463), 20, "Supreme Power: 20 Dreamfoil")
    eq(q(250338, 18256), 0, "Sages: no Imbued Vial"); eq(q(250338, 8925), 1, "Sages: Crystal Vial")
    eq(q(13444, 13467), 1, "Major Mana: 1 Icecap")
    eq(q(250329, 8838), 2, "Phalanx: 2 Sungrass")
end

-- Blasted Lands buffs: quest turn-ins at the AH (author, 2026-12-08)
do
    local Core = NS.Core
    local savedBind = NS.Env.ItemBind
    NS.Env.ItemBind = function(id) if id >= 8410 and id <= 8424 then return 1 end end
    ok(Core.QuestRecipe(8410) ~= nil, "R.O.I.D.S. has a quest recipe")
    eq(Core.QuestRecipe(8410).npc, "Bloodmage Drazial", "quest giver")
    eq(Core.QuestRecipe(13452), nil, "an elixir has none")
    ok(not Core.IsNoAH(8410), "quest buff (bind on pickup) still in the AH panel")
    local ids = Core.SearchIDs(8410, true)
    eq(table.concat(ids, ","), "8391,8392,8393", "click: the three quest items, not the buff")
    eq(table.concat(Core.SearchIDs(8410, false), ","), "8391,8392,8393", "Shift-click: quest items too")
    local q = Core.SearchQuantities(8410, 2, true)
    eq(q[8410], nil, "no quantity for the buff itself")
    eq(q[8391], 6, "2 buffs: 6 Snickerfang Jowls")
    eq(q[8392], 4, "2 buffs: 4 Blasted Boar Lungs")
    eq(q[8393], 2, "2 buffs: 2 Scorpok Pincers")
    eq(Core.SearchQuantities(8423, 1, false)[8394], 10, "Cerebral Cortex: 10 Basilisk Brains even on Shift-click")
    for _, key in ipairs({ "warrior_dps", "rogue", "mage", "priest_shadow" }) do
        local l = Core.ListFromPreset(key, NS.Data.Presets[key], key, {})
        local found
        for _, e in ipairs(Core.AHEntries(l)) do if e.id == 8410 or e.id == 8412 or e.id == 8423 then found = true end end
        ok(found, "Blasted Lands buff ticked AH in preset " .. key)
    end
    local savedP = W.ahPrices
    W.ahPrices = { [8391] = 100, [8392] = 200, [8393] = 300 }
    local p = Core.CheapestPlan(8410, 1)
    eq(p.method, "craft", "plan: do the quest")
    eq(p.total, 3 * 100 + 2 * 200 + 300, "plan: cost of the quest items")
    NS.AH.Show()
    NS.Plan.Show(_G.sado_ConsoAHPanel, 8410, { id = 8410 })
    ok(NS.Plan.LineCount() >= 5, "quest plan window filled")
    NS.Plan.Hide()
    NS.AH.Refresh()
    local seen
    for _, r in ipairs(NS.AH.Rows()) do
        if r.itemID == 8410 and r:IsShown() then seen = r.prices:GetText() end
    end
    if seen then ok(seen:find("Bloodmage Drazial") ~= nil, "AH row shows the quest giver") end
    W.ahPrices = savedP
    NS.Env.ItemBind = savedBind
end

-- red border by zone, count colour (author, 2026-12-08)
do
    local BA = NS.Core.BarAlert
    eq(BA("raid", true, 5), true, "raid: missing buff -> border")
    eq(BA("raid", false, 0), false, "raid: buff up, empty stack -> no border")
    eq(BA("rest", true, 3), false, "rest: missing buff -> no border")
    eq(BA("rest", false, 0), true, "rest: empty stack -> border")
    eq(BA("world", true, 0), false, "world: never")
    eq(BA("dungeon", true, 0), false, "dungeon: never")

    local btn
    for i = 1, 60 do
        local x = _G["sado_ConsoBarButton" .. i]
        if x and x:IsShown() and x.itemID and not x.gadget and not x.weapon
            and NS.Bar.BuffState(x.itemID) == "missing" then btn = x; break end
    end
    ok(btn ~= nil, "a bar button with a missing buff")
    if btn then
        local alpha, color
        for _, t in ipairs(btn.edges) do t.SetColorTexture = function(_, r, g, b2, a) alpha = a end end
        btn.count.SetTextColor = function(_, r, g, b2) color = { r, g, b2 } end
        local inst, kind, rest = false, nil, false
        local oldII, oldR = IsInInstance, rawget(_G, "IsResting")
        IsInInstance = function() return inst, kind end
        IsResting = function() return rest end
        local id = btn.itemID
        local savedN = W.bags[id]
        W.bags[id] = 2
        NS.Bar.UpdateButton(btn)
        eq(alpha, 0, "world: no red border on a missing buff")
        eq(color[2], 1, "count white when the stack is not full")
        inst, kind = true, "raid"
        NS.Bar.UpdateButton(btn)
        eq(alpha, 1, "raid: red border on a missing buff")
        inst, kind = true, "party"
        NS.Bar.UpdateButton(btn)
        eq(alpha, 0, "dungeon: no border")
        inst, kind, rest = false, nil, true
        NS.Bar.UpdateButton(btn)
        eq(alpha, 0, "rest: stack not empty, no border")
        W.bags[id] = 0
        NS.Bar.UpdateButton(btn)
        eq(alpha, 1, "rest: empty stack, red border")
        ok(color[2] < 1, "count red at 0")
        W.bags[id] = savedN
        IsInInstance, IsResting = oldII, oldR
        NS.Bar.UpdateButton(btn)
    end
end

-- bar transparency (author, 2026-12-08)
do
    local BA = NS.Core.BarAlpha
    local st = { default = 60, rest = 20, raid = 0 }
    eq(BA(st, "world", false, false), 0.6, "world uses default when unset")
    eq(BA(st, "rest", false, false), 0.2, "rested area value")
    eq(BA(st, "raid", false, false), 0, "raid 0 % allowed")
    eq(BA(st, "raid", true, false), 1, "mouse over: opaque")
    eq(BA(st, "rest", false, true), 1, "unlocked: opaque")
    eq(BA(nil, "world", false, false), 1, "no settings: opaque")
    eq(BA({ default = 250 }, "world", false, false), 1, "clamped to 100 %")

    local inst, kind, rest = false, nil, false
    local oldII, oldR = IsInInstance, rawget(_G, "IsResting")
    IsInInstance = function() return inst, kind end
    IsResting = function() return rest end
    eq(NS.Main.ZoneContext(), "world", "context: world")
    rest = true; eq(NS.Main.ZoneContext(), "rest", "context: rested area")
    inst, kind = true, "party"; eq(NS.Main.ZoneContext(), "dungeon", "context: dungeon (resting ignored)")
    kind = "raid"; eq(NS.Main.ZoneContext(), "raid", "context: raid")
    kind = "pvp"; rest = false; eq(NS.Main.ZoneContext(), "world", "battleground counts as world")

    local bar = _G.sado_ConsoBar
    local hover, setCount = false, 0
    bar.IsMouseOver = function() return hover end
    bar.SetAlpha = function(self, a) self._alpha = a; setCount = setCount + 1 end
    local b = NS.Main.CharDB().bar
    local wasLocked = b.locked
    b.locked = true
    inst, kind = true, "raid"
    b.alpha = { default = 50 }
    NS.Bar.UpdateAlpha(true)
    eq(bar._alpha, 0.5, "bar faded to default in raid")
    NS.Editor.Show()
    ok(NS.Editor.AlphaButton() ~= nil, "Transparency button in the editor")
    NS.Editor.ToggleAlpha()
    ok(NS.Editor.AlphaFrame():IsShown(), "Transparency submenu opens")
    eq(#NS.Editor.AlphaFrame().boxes, 5, "default + 4 contexts")
    NS.Editor.SetAlphaValue("raid", "30")
    eq(b.alpha.raid, 30, "raid value saved")
    eq(bar._alpha, 0.3, "applied at once")
    NS.Editor.SetAlphaValue("raid", "")
    eq(b.alpha.raid, nil, "empty = same as default")
    eq(bar._alpha, 0.5, "back to default")
    NS.Editor.SetAlphaValue("default", "")
    eq(b.alpha.default, 100, "empty default = 100 %")
    NS.Editor.SetAlphaValue("dungeon", "0")
    eq(b.alpha.dungeon, 0, "0 % kept")
    NS.Editor.AlphaFrame().boxes[4]:Load()
    eq(NS.Editor.AlphaFrame().boxes[4]:GetText(), "0", "box shows 0")
    NS.Editor.AlphaFrame().boxes[2]:Load()
    eq(NS.Editor.AlphaFrame().boxes[2]:GetText(), "", "unset context box is empty")
    NS.Editor.SetAlphaValue("default", "40")
    local n = setCount
    bar:GetScript("OnUpdate")(bar, 0.01)
    eq(setCount, n, "no SetAlpha when nothing changed")
    hover = true
    bar:GetScript("OnUpdate")(bar, 0.01)
    eq(bar._alpha, 1, "mouse over the bar: opaque")
    hover = false
    bar:GetScript("OnUpdate")(bar, 0.01)
    eq(bar._alpha, 0.4, "mouse leaves: faded again")
    b.locked = false
    bar:GetScript("OnUpdate")(bar, 0.01)
    eq(bar._alpha, 1, "unlocked bar stays opaque")
    NS.Editor.ToggleAlpha()
    ok(not NS.Editor.AlphaFrame():IsShown(), "submenu closes")
    b.locked = wasLocked; b.alpha = { default = 100 }
    IsInInstance, IsResting = oldII, oldR
    NS.Bar.UpdateAlpha(true)
end

-- every English key has a French text (author: everything in EN + FR)
for k in pairs(NS.L_EN) do ok(NS.L_FR[k] ~= nil, "EN key has a French text: " .. k) end

-- French locale has every key the English one has
-- lower ranks in the catalog (author, 2026-12-19: "Iron Grenade and the other cheaper versions")
do
    local function ce(id) return Core.CatalogEntry(id) end
    ok(ce(4390) ~= nil and ce(4390).cat == "explosive", "Iron Grenade in the catalog")
    local r = Core.Recipe(4390)
    ok(r ~= nil and (r.n or 1) == 3, "Iron Grenade: crafted, 3 per craft")
    ok(ce(260803) ~= nil and ce(6714) ~= nil, "EZ-Thro versions in the catalog")
    eq(ce(8949) and ce(8949).slot, "agi", "Elixir of Agility in the Agility slot")
    eq(ce(3826) and ce(3826).slot, "hp5", "Troll's Blood Elixir in the regen slot")
    eq(ce(2454) and ce(2454).slot, "str", "Elixir of Minor Strength in the Strength slot")
    eq(ce(2871) and ce(2871).cat, "weapon", "Heavy Sharpening Stone")
    eq(ce(12212) and ce(12212).slot, "wellfed", "Jungle Stew is Well Fed")
    eq(ce(250947), nil, "recipe without a known source left out (Greater Mender's Potion)")
    eq(ce(238637), nil, "Prowler Steak left out")
    eq(ce(4593), nil, "fishing food left out")
    eq(ce(285275), nil, "bomb satchels (equipment) left out")
    eq(ce(1710) and ce(1710).src, "drop", "Greater Healing Potion: not crafted, from drops")
    -- presets unchanged: no lower rank in them
    local lower = { [4390] = true, [8949] = true, [2871] = true, [12212] = true, [3826] = true }
    for key, pr in pairs(NS.Data.Presets) do
        for _, it in ipairs(pr.items) do ok(not lower[it[1]], "preset " .. key .. " has no lower rank " .. it[1]) end
    end
end
for k in pairs(NS.L_FR) do ok(NS.L_EN[k] ~= nil, "FR key exists in EN: " .. k) end

for k in pairs(GLOBAL_WRITES) do
    ok(k == "SLASH_SADOCONSO1" or k == "SLASH_SADOCONSO2" or k == "sado_ConsoDB" or k == "sado_ConsoCharDB", "addon writes no global: " .. tostring(k))
end
-- ESC without UISpecialFrames, delete without StaticPopup
do
    for _, f in ipairs({ "sado_Conso_Main.lua", "sado_Conso_Editor.lua", "sado_Conso_Setup.lua", "sado_Conso_AH.lua", "sado_Conso_Plan.lua", "sado_Conso_Bar.lua" }) do
        local src = io.open(ROOT .. "/" .. f):read("*a")
        ok(not src:find("tinsert%(UISpecialFrames") and not src:find("StaticPopup_Show"), "no UISpecialFrames / StaticPopup in " .. f)
    end
    local ed = _G.sado_ConsoEditor
    NS.Editor.Show()
    local kd = ed:GetScript("OnKeyDown")
    ok(kd ~= nil, "editor handles ESC itself")
    local prop
    ed.SetPropagateKeyboardInput = function(_, v) prop = v end
    kd(ed, "W"); eq(prop, true, "other keys go through")
    kd(ed, "ESCAPE"); eq(prop, false, "ESC is taken"); ok(not ed:IsShown(), "ESC closes the editor")
    NS.Editor.Show()
    W.combat = true; prop = nil
    kd(ed, "ESCAPE"); eq(prop, nil, "in combat: no keyboard call"); ok(ed:IsShown(), "in combat ESC is left to the game")
    W.combat = false
    -- delete needs a second click
    local M = NS.Main
    local key = M.AddList(NS.Core.NewList("to delete"))
    NS.Editor.Select(key)
    local btn = ed.deleteBtn
    local savedNT, pendingFn = C_Timer.NewTimer, nil
    C_Timer.NewTimer = function(_, fn) pendingFn = fn; return { Cancel = function() pendingFn = nil end } end
    btn:GetScript("OnClick")(btn)
    ok(M.DB().lists[key] ~= nil, "first click keeps the list")
    eq(btn:GetText(), NS.L.ED_DELETE_CONFIRM, "button asks to confirm")
    pendingFn()  -- 4 s later
    eq(btn:GetText(), NS.L.ED_DELETE, "confirmation expires")
    btn:GetScript("OnClick")(btn)
    btn:GetScript("OnClick")(btn)
    ok(M.DB().lists[key] == nil, "second click deletes it")
    C_Timer.NewTimer = savedNT
    ed:Hide()
end

-- no global leaks (author, 2026-12-09: a write to a global Blizzard reads taints its code)
do
    local allowed = { SLASH_SADOCONSO1 = true, SLASH_SADOCONSO2 = true,
        GetInventoryItemID = true, GetInventoryItemTexture = true }  -- slash names; mocks set by this file
    for k, v in pairs(_G) do
        if type(k) == "string" and not k:match("^sado_Conso") and not allowed[k] then
            if G_BEFORE[k] == nil then ok(false, "new global: " .. k)
            elseif G_BEFORE[k] ~= v and type(v) ~= "table" then io.stdout:write("changed global (check): " .. k .. "\n") end
        end
    end
end

print(string.format("%d passed, %d failed", passed, failed))
io.stdout:write(string.format("%d passed, %d failed\n", passed, failed))
os.exit(failed == 0 and 0 or 1)
