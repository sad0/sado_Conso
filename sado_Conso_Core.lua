-- sado_Conso_Core.lua
-- Pure logic, no frames: prices, crafting cost (recursive), margins, Auctionator search
-- terms, lists and their entries, export / import strings, spec -> list resolution.
-- Every client call goes through NS.Env (filled by sado_Conso_Main.lua in game, by the
-- test harness out of game), so this file runs unchanged in tools/test_sado_Conso.lua.

local _, NS = ...
NS = NS or {}
local Core = {}
NS.Core = Core

Core.DEFAULT_WARN = 300          -- seconds: red border when a buff ends in less than this
Core.REAGENT_CRAFT_PCT = 5        -- craft a reagent only if it saves >= 5 % of the finished item's cost
Core.MAX_DEPTH = 6               -- recipe recursion guard (no Forever recipe chain is deeper than 3)
Core.EXPORT_PREFIX = "SCONSO1"

-------------------------------------------------------------------------------
-- Environment (injected)
-------------------------------------------------------------------------------
-- NS.Env.AHPrice(itemID)   -> copper or nil (Auctionator, last scan)
-- NS.Env.AHAge(itemID)     -> days since that price, or nil
-- NS.Env.VendorPrice(id)   -> copper the merchant SELLS it for, or nil (learned at merchants)
-- NS.Env.ItemName(id)      -> localized name or nil (not cached yet)
-- NS.Env.ItemCount(id)     -> count in bags
-- NS.Env.OwnedCount(id)    -> count owned: bags + bank + mailbox + AH purchases on their way
NS.Env = NS.Env or {}
local function Env(name, ...)
    local fn = NS.Env[name]
    if not fn then return nil end
    return fn(...)
end

local function Data() return NS.Data or {} end

-------------------------------------------------------------------------------
-- Money
-------------------------------------------------------------------------------
local GOLD, SILVER, COPPER = "|cffffd100", "|cffc7c7cf", "|cffeda55f"

-- Money(12345) -> "1g 23s 45c" with colored unit letters. Short form drops copper above 1g.
function Core.Money(copper, short)
    if copper == nil then return "?" end
    local neg = copper < 0
    copper = math.floor(math.abs(copper) + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. GOLD .. "g|r" end
    if s > 0 or (g > 0 and c > 0 and not short) then parts[#parts + 1] = s .. SILVER .. "s|r" end
    if (c > 0 or (g == 0 and s == 0)) and not (short and g > 0) then parts[#parts + 1] = c .. COPPER .. "c|r" end
    if #parts == 0 then parts[1] = "0" .. COPPER .. "c|r" end
    return (neg and "-" or "") .. table.concat(parts, " ")
end

-- Plain text, no color codes (tests, export, chat).
function Core.MoneyPlain(copper)
    return (Core.Money(copper):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-------------------------------------------------------------------------------
-- Items, recipes, prices
-------------------------------------------------------------------------------
function Core.Recipe(itemID)
    local R = Data().Recipes
    return R and R[itemID] or nil
end

-- Quest turn-in "recipe" (author, 2026-12-08: Blasted Lands buffs): { q = quest ID, npc, n, r }.
-- The buff item is bind on pickup; its quest items are what is bought at the AH.
function Core.QuestRecipe(itemID)
    local r = Core.Recipe(itemID)
    return (r and r.q) and r or nil
end

function Core.CatalogEntry(itemID)
    local C = Data().Catalog
    return C and C[itemID] or nil
end

-- Vendor price: what a merchant sells it for (unlimited stock). Learned price first, then
-- the static table (Forever client data via CraftersJournal), never the item's sell price.
function Core.VendorPrice(itemID)
    local p = Env("VendorPrice", itemID)
    if p and p > 0 then return p end
    local V = Data().Vendor
    return V and V[itemID] or nil
end

function Core.IsVendorItem(itemID)
    return Core.VendorPrice(itemID) ~= nil
end

-- Crafting an intermediate reagent (e.g. Stonescale Oil for Flask of the Titans) is tedious
-- and usually done by someone else. So a reagent that can be bought is crafted only when the
-- money saved by crafting it is at least REAGENT_CRAFT_PCT % of the finished item's crafting
-- cost (author, 2026-12-07: "if it is under 5 % of the total cost, buy the crafted reagent").
-- A reagent with no buy price is crafted. The finished item itself is always compared as is.
-- ctx = { mult = units of this item per ONE finished item, minSave = copper per finished item }
Core.REAGENT_CRAFT_PCT = Core.REAGENT_CRAFT_PCT or 5

function Core.ReagentCraftPct()
    local pct = tonumber(Env("ReagentCraftPct")) or Core.REAGENT_CRAFT_PCT
    return math.max(0, math.min(100, pct))
end

-- Best way to obtain ONE unit of an item: cheapest of AH, merchant, and crafting it (for a
-- reagent, crafting must also pass the saving rule above).
-- Returns cost (copper or nil), source ("ah" | "vendor" | "craft" | nil), and a breakdown
-- node for tooltips. depth/visiting guard recursion and cycles.
function Core.UnitCost(itemID, depth, visiting, isReagent, ctx)
    depth = depth or 0
    visiting = visiting or {}
    ctx = ctx or { mult = 1, minSave = 0 }
    local best, source, node = nil, nil, { id = itemID }
    local vendor = Core.VendorPrice(itemID)
    if vendor then best, source = vendor, "vendor" end
    local ah = Env("AHPrice", itemID)
    node.ah = ah
    if ah and (best == nil or ah < best) then best, source = ah, "ah" end
    if Core.Recipe(itemID) and depth < Core.MAX_DEPTH and not visiting[itemID] then
        local craft, sub = Core.CraftCost(itemID, depth + 1, visiting, ctx)
        node.craft = craft
        node.children = sub and sub.children or nil
        node.complete = sub and sub.complete or false
        if craft and (best == nil or craft < best) then
            local saved = best and (best - craft) * (ctx.mult or 1) or nil
            if isReagent and saved and saved < (ctx.minSave or 0) then
                node.craftSkipped = true -- cheaper to craft, but not worth the trouble
            else
                best, source = craft, "craft"
            end
        end
    end
    node.cost, node.source = best, source
    return best, source, node
end

-- Cost to craft ONE unit of itemID from its reagents, each obtained the cheapest way.
-- Returns perUnit (nil if any reagent has no price), and a node:
--   { id, perUnit, total, complete, children = { {id, qty, cost, source, ...}, ... } }
-- Called without ctx (a finished item): first the pure cheapest cost, then again with the
-- reagent saving rule measured against that cost.
local function CraftCostIn(itemID, depth, visiting, ctx)
    local r = Core.Recipe(itemID)
    if not r then return nil, nil end
    visiting[itemID] = true
    local outQty = r.n or 1
    local total, complete, children = 0, true, {}
    for _, re in ipairs(r.r) do
        local rid, qty = re[1], re[2]
        local sub = { mult = (ctx.mult or 1) * qty / outQty, minSave = ctx.minSave }
        local cost, source, child = Core.UnitCost(rid, depth, visiting, true, sub)
        child.qty = qty
        children[#children + 1] = child
        if cost then total = total + cost * qty else complete = false end
    end
    visiting[itemID] = nil
    local perUnit = complete and (total / outQty) or nil
    return perUnit, { id = itemID, perUnit = perUnit, total = complete and total or nil,
        outQty = outQty, complete = complete, children = children }
end

-- Minimum saving (copper per finished item) for crafting a reagent of itemID.
function Core.ReagentMinSave(itemID)
    local pct = Core.ReagentCraftPct()
    if pct <= 0 then return 0 end
    local pure = CraftCostIn(itemID, 0, {}, { mult = 1, minSave = 0 })
    return pure and pure * pct / 100 or 0
end

function Core.CraftCost(itemID, depth, visiting, ctx)
    if not Core.Recipe(itemID) then return nil, nil end
    if ctx == nil then
        ctx = { mult = 1, minSave = Core.ReagentMinSave(itemID) }
    end
    return CraftCostIn(itemID, depth or 0, visiting or {}, ctx)
end

-- What the AH row shows for a finished consumable.
-- { ah = AH price, ahAge, craft = craft cost per unit, margin = ah - craft (positive: crafting
--   is cheaper), verdict = "craft" | "buy" | "even" | nil, node = breakdown }
function Core.Evaluate(itemID)
    local ah = Env("AHPrice", itemID)
    local craft, node = Core.CraftCost(itemID)
    local res = { id = itemID, ah = ah, ahAge = Env("AHAge", itemID), craft = craft, node = node,
        vendor = Core.VendorPrice(itemID), craftable = Core.Recipe(itemID) ~= nil }
    if ah and craft then
        res.margin = ah - craft
        local tol = math.max(1, ah * 0.02) -- within 2 %: no real difference
        if res.margin > tol then res.verdict = "craft"
        elseif res.margin < -tol then res.verdict = "buy"
        else res.verdict = "even" end
    end
    return res
end

-- Cheapest way to get qty units of itemID (the "Cheapest way" window next to the AH panel).
-- Every item, the finished one included, is obtained by its cheapest source as Core.UnitCost
-- decides it (AH, merchant, or crafted from reagents that are themselves obtained the cheapest
-- way). Crafts are whole: ceil(need / makes); the surplus of an intermediate craft is used
-- before crafting it again. An item with no price anywhere and no recipe is bought at the AH
-- with an unknown price and listed in `missing`.
-- Returns {
--   id, qty, method = "ah" | "vendor" | "craft" | nil (top item's source),
--   total = sum of the shopping list (nil if a price is missing), partial = total so far,
--   buys = { { id, qty, source = "ah"|"vendor", unit, total }, ... } (aggregated, dearest first),
--   crafts = { { id, crafts, makes, qty }, ... } (reagents before what they make),
--   missing = { id, ... },
--   owned = { { id, qty }, ... } (taken from what the player owns, reagents only),
--   buyFinished = cheapest price of qty finished items (AH or merchant, nil if none),
--   craftAll = qty * craft cost per unit (nil if not craftable or a price is missing),
-- }
-- forceCraft: craft the finished item even when buying it is cheaper (quantities to buy
-- for a craft, used by the AH search).
-- Owned items (author, 2026-12-13): every reagent and intermediate below the finished item is
-- first taken from what the player owns (NS.Env.OwnedCount: bags, bank, mailbox, AH purchases
-- on their way); only the rest is bought or crafted. The finished item itself is not deducted:
-- its quantity is the one asked for. Those are listed in `owned` = { { id, qty }, ... }.
-- pool: optional map itemID -> owned count still free, shared by several plans (a list search)
-- so that one stack is not counted twice.
function Core.CheapestPlan(itemID, qty, forceCraft, pool)
    qty = math.max(1, math.floor(tonumber(qty) or 1))
    local buys, buyIdx, crafts, craftIdx = {}, {}, {}, {}
    local missing, missSeen, stock = {}, {}, {}
    local ownPool, owned, ownedIdx = pool or {}, {}, {}
    local function fromOwned(id, n)
        local have = ownPool[id]
        if have == nil then
            have = math.max(0, math.floor(tonumber(Env("OwnedCount", id)) or 0))
            ownPool[id] = have
        end
        if have <= 0 then return n end
        local used = math.min(have, n)
        ownPool[id] = have - used
        local o = ownedIdx[id]
        if not o then
            o = { id = id, qty = 0 }
            ownedIdx[id] = o
            owned[#owned + 1] = o
        end
        o.qty = o.qty + used
        return n - used
    end
    local function buy(id, n, source, unit)
        local b = buyIdx[id]
        if not b then
            b = { id = id, qty = 0, source = source, unit = unit }
            buyIdx[id] = b
            buys[#buys + 1] = b
        end
        b.qty = b.qty + n
        if unit == nil and not missSeen[id] then missSeen[id] = true; missing[#missing + 1] = id end
    end
    local minSave = Core.ReagentMinSave(itemID)
    local function need(id, n, depth, visiting, mult)
        local have = stock[id] or 0
        if have > 0 then
            local used = math.min(have, n)
            stock[id] = have - used
            n = n - used
            if n == 0 then return nil end
        end
        if depth > 0 then
            n = fromOwned(id, n)
            if n == 0 then return "owned" end
        end
        local cost, source = Core.UnitCost(id, depth, visiting, depth > 0, { mult = mult, minSave = minSave })
        local r = Core.Recipe(id)
        local canCraft = r and depth < Core.MAX_DEPTH and not visiting[id]
        if source == "craft" or (cost == nil and canCraft) or (forceCraft and depth == 0 and canCraft) then
            local makes = r.n or 1
            local times = math.ceil(n / makes)
            stock[id] = (stock[id] or 0) + times * makes - n
            visiting[id] = true
            for _, re in ipairs(r.r) do need(re[1], re[2] * times, depth + 1, visiting, mult * re[2] / makes) end
            visiting[id] = nil
            local c = craftIdx[id]
            if not c then
                c = { id = id, crafts = 0, makes = makes, qty = 0 }
                craftIdx[id] = c
                crafts[#crafts + 1] = c
            end
            c.crafts, c.qty = c.crafts + times, c.qty + n
            return "craft"
        elseif source == "vendor" then
            buy(id, n, "vendor", cost)
            return "vendor"
        else
            buy(id, n, "ah", cost)
            return cost and "ah" or nil
        end
    end
    local method = need(itemID, qty, 0, {}, 1)
    local total, partial = 0, 0
    for _, b in ipairs(buys) do
        if b.unit then b.total = b.unit * b.qty; partial = partial + b.total else total = nil end
    end
    if total then total = partial end
    table.sort(buys, function(a, b) return (a.total or math.huge) > (b.total or math.huge) end)
    local ah, vendor = Env("AHPrice", itemID), Core.VendorPrice(itemID)
    local finished = ah
    if vendor and (finished == nil or vendor < finished) then finished = vendor end
    local craft = Core.CraftCost(itemID)
    return { id = itemID, qty = qty, method = method, total = total, partial = partial,
        buys = buys, crafts = crafts, missing = missing, owned = owned,
        buyFinished = finished and finished * qty or nil, craftAll = craft and craft * qty or nil }
end

-- Item IDs to search at the AH, in display order: the item, then every reagent of its recipe
-- tree, depth first, each once. Merchant-only reagents are skipped (never on the AH), and so
-- are items flagged noAH in the catalog (bind on pickup). withReagents=false: the item alone.
function Core.SearchIDs(itemID, withReagents)
    local out, seen = {}, {}
    local function add(id)
        if seen[id] then return end
        seen[id] = true
        local ce = Core.CatalogEntry(id)
        if ce and ce.noAH then return end
        local bind = Env("ItemBind", id)
        if bind == 1 or bind == 4 then return end
        if Core.IsVendorItem(id) and not Env("AHPrice", id) then return end
        out[#out + 1] = id
    end
    local function walk(id, depth)
        local r = Core.Recipe(id)
        if not r or depth > Core.MAX_DEPTH then return end
        for _, re in ipairs(r.r) do
            add(re[1])
            walk(re[1], depth + 1)
        end
    end
    -- a quest buff is never on the AH: its quest items are searched, even on Shift-click
    if Core.QuestRecipe(itemID) then walk(itemID, 0); return out end
    add(itemID)
    if withReagents ~= false then walk(itemID, 0) end
    return out
end

-- Search IDs minus the reagents the player already owns in full (author, 2026-12-13): an ID
-- with no quantity in qtyMap that is not a finished item searched for itself is covered by
-- owned items (or is a reagent of an owned intermediate), so there is nothing to buy.
function Core.DropOwned(ids, qtyMap)
    if not qtyMap then return ids end
    local out = {}
    for _, id in ipairs(ids) do
        if qtyMap[id] then out[#out + 1] = id end
    end
    return out
end

-- Same, for a whole list (the "search everything" button): every entry, then reagents.
-- Stacking slots (author, 2026-12-07): items of the same slot do not add up. NS.Data.Slots is
-- the ordered { slot, section } list; catalog entries carry slot (+ also = second stats).
-- Slots where "not cumulative" means nothing for a list (shared cooldown, one per weapon,
-- tools) never raise a conflict.
Core.NO_CONFLICT = { potion = true, rune = true, explosive = true, ammo = true, gadget = true,
    misc = true, weapon = true, poison = true }

function Core.SlotsOf(itemID)
    local ce = Core.CatalogEntry(itemID)
    if not ce or not ce.slot then return {} end
    local out = { ce.slot }
    for _, x in ipairs(ce.also or {}) do out[#out + 1] = x end
    return out
end

-- Other entries of the list that do not stack with itemID (same slot, main or second stat).
function Core.SlotConflicts(list, itemID)
    local mine = {}
    for _, sl in ipairs(Core.SlotsOf(itemID)) do
        if not Core.NO_CONFLICT[sl] then mine[sl] = true end
    end
    local out = {}
    if not next(mine) then return out end
    for _, e in ipairs(list and list.entries or {}) do
        if e.id ~= itemID then
            for _, sl in ipairs(Core.SlotsOf(e.id)) do
                if mine[sl] then out[#out + 1] = e.id; break end
            end
        end
    end
    return out
end

-- Catalog picker lines grouped by section then slot, in NS.Data.Slots order.
-- filter(id, ce) -> name or nil (nil hides the item). Returns { {section=key}, {slot=key,
-- count=n}, {id=, name=, also={...}}, ... }; a slot header only when the section has items
-- in more than one slot.
function Core.CatalogLines(filter)
    local D = Data()
    local bySlot = {}
    for id, ce in pairs(D.Catalog or {}) do
        local name = filter(id, ce)
        if name then
            local sl = ce.slot or "misc"
            bySlot[sl] = bySlot[sl] or {}
            bySlot[sl][#bySlot[sl] + 1] = { id = id, name = name, also = ce.also }
        end
    end
    local sections, order = {}, {}
    for _, def in ipairs(D.Slots or {}) do
        local sl, sec = def[1], def[2]
        if bySlot[sl] then
            if not sections[sec] then sections[sec] = {}; order[#order + 1] = sec end
            local t = sections[sec]
            t[#t + 1] = sl
        end
    end
    local lines = {}
    for _, sec in ipairs(order) do
        lines[#lines + 1] = { section = sec }
        local slots = sections[sec]
        for _, sl in ipairs(slots) do
            local items = bySlot[sl]
            table.sort(items, function(a, b) return a.name < b.name end)
            -- a lone slot repeats its section title: no sub-header then
            if #slots > 1 then lines[#lines + 1] = { slot = sl, count = #items } end
            for _, it in ipairs(items) do lines[#lines + 1] = it end
        end
    end
    return lines
end

-- Items that cannot be bought at the AH (author, 2026-12-07: trinkets and other bind-on-pickup
-- items wanted on the bar only): flagged noAH in the catalog, or bind on pickup / quest item
-- according to the client.
function Core.IsNoAH(itemID)
    local ce = Core.CatalogEntry(itemID)
    if ce and ce.noAH then return true end
    -- quest buffs: bound, but their quest items are bought at the AH (author, 2026-12-08)
    if Core.QuestRecipe(itemID) then return false end
    local bind = Env("ItemBind", itemID)
    return bind == 1 or bind == 4
end

-- Shown in the AH panel and searched? entry.ah: nil = automatic, true / false = player's choice.
function Core.AtAH(entry)
    if entry.ah ~= nil then return entry.ah and true or false end
    return not Core.IsNoAH(entry.id)
end

function Core.SetAtAH(list, itemID, on)
    local e = Core.FindEntry(list, itemID)
    if not e then return false end
    if on == nil then e.ah = nil else e.ah = on and true or false end
    return true
end

-- Entries of the list shown in the AH panel.
function Core.AHEntries(list)
    local out = {}
    for _, e in ipairs(list and list.entries or {}) do
        if Core.AtAH(e) then out[#out + 1] = e end
    end
    return out
end

function Core.SearchIDsForList(list, withReagents)
    local out, seen = {}, {}
    for _, e in ipairs(Core.AHEntries(list)) do
        for _, id in ipairs(Core.SearchIDs(e.id, withReagents)) do
            if not seen[id] then seen[id] = true; out[#out + 1] = id end
        end
    end
    return out
end

-- IDs -> Auctionator search terms (localized names). Items whose name is not cached yet are
-- returned in `missing` so the caller can request them and retry.
function Core.SearchTerms(ids)
    local terms, missing = {}, {}
    for _, id in ipairs(ids) do
        local n = Env("ItemName", id)
        if n and n ~= "" then terms[#terms + 1] = n else missing[#missing + 1] = id end
    end
    return terms, missing
end

-- Quantity wanted for a list entry: what is missing (bags, bank, mailbox) for its wanted
-- quantity, else the wanted quantity, else 1.
function Core.DefaultQty(entry)
    local want = Core.WantOf(entry)
    local missing = want - (tonumber(Env("OwnedCount", entry and entry.id)) or 0)
    if missing > 0 then return missing end
    if want > 0 then return want end
    return 1
end

-- Quantities to buy for the AH search (author, 2026-12-07: clicking a reagent in Auctionator's
-- results must offer to buy what the craft needs). itemID itself: qty; its reagents, when
-- withReagents: what crafting qty needs (Core.CheapestPlan with the finished item crafted;
-- bought items at their total, crafted intermediates at the quantity crafted). Items left out
-- get no quantity. into: optional map to add to (list searches). pool: owned counts shared
-- by the plans of one search (see Core.CheapestPlan); owned reagents are not searched for.
function Core.SearchQuantities(itemID, qty, withReagents, into, pool)
    local out = into or {}
    qty = math.max(1, math.floor(tonumber(qty) or 1))
    local quest = Core.QuestRecipe(itemID) ~= nil
    if not quest then out[itemID] = (out[itemID] or 0) + qty end
    if (withReagents ~= false or quest) and Core.Recipe(itemID) then
        local p = Core.CheapestPlan(itemID, qty, true, pool)
        for _, b in ipairs(p.buys) do
            if b.id ~= itemID then out[b.id] = (out[b.id] or 0) + b.qty end
        end
        for _, c in ipairs(p.crafts) do
            if c.id ~= itemID then out[c.id] = (out[c.id] or 0) + c.qty end
        end
    end
    return out
end

-- each: quantity per entry (1 for the AH panel's "Search all"); nil = what is missing in bags
function Core.SearchQuantitiesForList(list, withReagents, each)
    local out, pool = {}, {}
    for _, e in ipairs(Core.AHEntries(list)) do
        Core.SearchQuantities(e.id, each or Core.DefaultQty(e), withReagents, out, pool)
    end
    return out
end

-- Auctionator API v1 MultiSearchAdvanced terms: exact name + quantity. Returns terms, missing
-- (names not cached yet), ok (false when a name holds a character the API refuses: ; ^ ").
function Core.SearchTermsAdvanced(ids, qtyMap)
    local terms, missing, ok = {}, {}, true
    for _, id in ipairs(ids) do
        local n = Env("ItemName", id)
        if n and n ~= "" then
            if n:find('[;%^"]') then ok = false end
            terms[#terms + 1] = { searchString = n, isExact = true, quantity = qtyMap and qtyMap[id] or nil }
        else
            missing[#missing + 1] = id
        end
    end
    return terms, missing, ok
end

-------------------------------------------------------------------------------
-- Lists
-------------------------------------------------------------------------------
-- A list: { name = "...", entries = { { id = itemID, qty = n, bar = bool, warn = seconds|nil }, ... },
--           preset = "archetype key it was made from" | nil }

function Core.NewList(name, preset)
    return { name = name or "List", entries = {}, preset = preset }
end

function Core.FindEntry(list, itemID)
    for i, e in ipairs(list.entries) do
        if e.id == itemID then return e, i end
    end
    return nil
end

-- Adds itemID (once). Returns the entry and true if it was new.
function Core.AddEntry(list, itemID, qty, bar, warn, pos)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then return nil, false end
    local e = Core.FindEntry(list, itemID)
    if e then return e, false end
    -- qty nil = automatic: the item's max stack size (author, 2026-12-08), see Core.WantOf
    local q = tonumber(qty)
    e = { id = itemID, qty = q and math.max(0, math.floor(q)) or nil, bar = bar and true or false,
        warn = warn and math.max(0, math.floor(warn)) or nil }
    if pos and pos >= 1 and pos <= #list.entries + 1 then
        table.insert(list.entries, pos, e)
    else
        list.entries[#list.entries + 1] = e
    end
    return e, true
end

function Core.RemoveEntry(list, itemID)
    local _, i = Core.FindEntry(list, itemID)
    if i then table.remove(list.entries, i); return true end
    return false
end

-- Moves the entry at index `from` to index `to` (drag and drop, up / down buttons).
function Core.MoveEntry(list, from, to)
    local n = #list.entries
    if from < 1 or from > n then return false end
    to = math.max(1, math.min(n, to))
    if from == to then return false end
    local e = table.remove(list.entries, from)
    table.insert(list.entries, to, e)
    return true
end

-- Display slot of each of n rows if row `from` is dropped at `to` (live drag preview).
-- slots[i] = where row i is drawn; the dragged row takes slot `to`.
function Core.PreviewSlots(n, from, to)
    local slots = {}
    for i = 1, n do
        if i == from then slots[i] = to
        elseif from < to and i > from and i <= to then slots[i] = i - 1
        elseif from > to and i >= to and i < from then slots[i] = i + 1
        else slots[i] = i end
    end
    return slots
end

-- qty nil: back to automatic (max stack size)
function Core.SetQty(list, itemID, qty)
    local e = Core.FindEntry(list, itemID)
    if not e then return false end
    local q = tonumber(qty)
    e.qty = q and math.max(0, math.min(9999, math.floor(q))) or nil
    return true
end

-- Wanted quantity of an entry: the player's number, else the item's max stack size (client),
-- else 1 while the item is not cached.
function Core.WantOf(entry)
    if not entry then return 0 end
    if entry.qty then return entry.qty end
    local stack = tonumber(Env("StackSize", entry.id))
    return (stack and stack > 0) and stack or 1
end

function Core.SetBar(list, itemID, on)
    local e = Core.FindEntry(list, itemID)
    if not e then return false end
    e.bar = on and true or false
    return true
end

-- warn: seconds, or nil for the default
function Core.SetWarn(list, itemID, warn)
    local e = Core.FindEntry(list, itemID)
    if not e then return false end
    e.warn = warn and math.max(0, math.floor(warn)) or nil
    return true
end

function Core.WarnOf(entry, default)
    if entry.warn then return entry.warn end
    return default or Core.DEFAULT_WARN
end

function Core.CopyList(list, newName)
    local c = Core.NewList(newName or list.name, list.preset)
    for _, e in ipairs(list.entries) do
        c.entries[#c.entries + 1] = { id = e.id, qty = e.qty, bar = e.bar, warn = e.warn, ah = e.ah }
    end
    return c
end

-- Setup choices (wizard, author 2026-12-08): { speedrun = bool, eng = bool }.
--   speedrun: add every run-speed item (Data.Extras.speedrun);
--   eng:      presets with boom = "melee" / "ranged" get the Engineering explosives, else the
--             EZ-Thro / SAF-T ones that need no Engineering (Data.Extras.boom).
function Core.CopyOpts(opts)
    opts = opts or {}
    return { speedrun = opts.speedrun and true or false, eng = opts.eng and true or false }
end

-- Items of a preset with the setup extras, in order, without duplicates: { {id, qty, bar}, ... }
function Core.PresetItems(preset, opts)
    local out, seen = {}, {}
    local function add(items)
        for _, it in ipairs(items or {}) do
            if not seen[it[1]] then
                seen[it[1]] = true
                out[#out + 1] = it
            end
        end
    end
    add(preset and preset.items)
    local X = Data().Extras or {}
    opts = opts or {}
    if preset and preset.boom and X.boom then
        local set = X.boom[opts.eng and "eng" or "safe"]
        add(set and set[preset.boom])
    end
    if opts.speedrun then add(X.speedrun) end
    return out
end

-- Builds a list from a preset definition: { name, boom, items = { {id, qty, bar}, ... } }
-- and the setup choices (remembered on the list for "Reset to preset").
function Core.ListFromPreset(key, preset, name, opts)
    local l = Core.NewList(name or preset.name, key)
    l.qtyAuto = true
    l.opts = Core.CopyOpts(opts)
    for _, it in ipairs(Core.PresetItems(preset, l.opts)) do
        -- wanted quantity: max stack size by default (author, 2026-12-08); the preset's
        -- number is not used
        Core.AddEntry(l, it[1], nil, it[3] ~= false)
    end
    return l
end

-- One-time move to "max stack by default" (author, 2026-12-08) for lists made before it: an
-- entry whose number is still the one its preset gave becomes automatic; numbers the player
-- changed are kept. Returns true when the list was migrated now.
function Core.MigrateStackQty(list)
    if not list or list.qtyAuto then return false end
    list.qtyAuto = true
    local preset = list.preset and Data().Presets and Data().Presets[list.preset]
    if not preset then return true end
    local old = {}
    for _, it in ipairs(preset.items) do old[it[1]] = it[2] or 1 end
    -- lists of that time carried the Engineering explosives in the preset itself
    local legacy = preset.boom and Data().Extras and Data().Extras.legacyBoom
    for _, it in ipairs(legacy and legacy[preset.boom] or {}) do old[it[1]] = it[2] end
    for _, e in ipairs(list.entries) do
        if e.qty ~= nil and old[e.id] == e.qty then e.qty = nil end
    end
    return true
end

-- Engineering from the client: GetProfessions / GetProfessionInfo (7th value = skill line,
-- 202 = Engineering), else the skill list (C_SkillInfo, skillID or parent 202, rank > 0).
-- true / false, or nil when the client answers neither way. api = table of the functions
-- (the real globals by default; tests pass mocks).
Core.ENGINEERING_SKILL_LINE = 202
function Core.HasEngineering(api)
    api = api or {}
    local GP, GPI, SI = api.GetProfessions, api.GetProfessionInfo, api.C_SkillInfo
    local answered = false
    if type(GP) == "function" and type(GPI) == "function" then
        local ok, a, b, c, d, e = pcall(GP)
        if ok then
            answered = true
            for _, idx in ipairs({ a or false, b or false, c or false, d or false, e or false }) do
                if idx then
                    local okI, _, _, _, _, _, _, line = pcall(GPI, idx)
                    if okI and tonumber(line) == Core.ENGINEERING_SKILL_LINE then return true end
                end
            end
        end
    end
    if type(SI) == "table" and type(SI.GetNumSkillLines) == "function" and type(SI.GetSkillLineInfo) == "function" then
        local ok, n = pcall(SI.GetNumSkillLines)
        if ok and tonumber(n) then
            answered = true
            for i = 1, tonumber(n) do
                local okI, info = pcall(SI.GetSkillLineInfo, i)
                if okI and type(info) == "table" and (tonumber(info.rank) or 0) > 0
                    and (info.skillID == Core.ENGINEERING_SKILL_LINE
                         or info.parentSkillLineID == Core.ENGINEERING_SKILL_LINE) then
                    return true
                end
            end
        end
    end
    if answered then return false end
    return nil
end

-- Entries shown on the consumable bar, in list order.
function Core.BarEntries(list)
    local out = {}
    if not list then return out end
    for _, e in ipairs(list.entries) do
        if e.bar then out[#out + 1] = e end
    end
    return out
end

-- Bar entries split in two blocks: consumables (first rows) and gadgets (reusable items
-- with a cooldown: trinkets, rocket boots, dragonling...), snapped under them.
function Core.SplitBarEntries(list)
    local main, gadgets = {}, {}
    for _, e in ipairs(Core.BarEntries(list)) do
        local ce = Core.CatalogEntry(e.id)
        if ce and ce.cat == "gadget" then gadgets[#gadgets + 1] = e else main[#main + 1] = e end
    end
    return main, gadgets
end

-- Bar layout for one or several lists (setup wizard, author 2026-12-08). mode:
--   "active": the first list only (the active spec);
--   "merged": one bar with every list's items, the first list's order first, no duplicates;
--   "all":    one block of rows per list, in order.
-- Gadgets are gathered once, without duplicates, under the blocks. Empty blocks are dropped.
-- Returns blocks = { {entry, ...}, ... }, gadgets = {entry, ...}
-- Bar opacity (author, 2026-12-08): full while the mouse is over the bar (or the bar is unlocked
-- for moving), else the value set for the zone context ("world", "rest", "dungeon", "raid"),
-- else the default. Values are opacity in percent (0..100); nil = same as default.
Core.BAR_ALPHA_CONTEXTS = { "world", "rest", "dungeon", "raid" }

function Core.BarAlpha(settings, ctx, hover, unlocked)
    if hover or unlocked then return 1 end
    local v = settings and ((ctx and settings[ctx]) or settings.default) or 100
    v = tonumber(v) or 100
    if v < 0 then v = 0 elseif v > 100 then v = 100 end
    return v / 100
end

-- Red border of a bar button (author, 2026-12-08): in raid, buff missing or ending soon; in a
-- rested area, nothing left in the bags; elsewhere (world, dungeon) never.
-- Learning the buff of a food or drink (author, 2026-12-11: the eating "Food" aura was learned
-- instead of Well Fed). The eating / drinking aura lasts 30 s at most; Well Fed and alcohol
-- buffs last 15 min or more. aura = { spellId, duration } (duration nil or secret: unknown).
-- Unknown duration: the item's own use spell is taken for the eating aura.
Core.WELL_FED_MIN = 60
function Core.IsFoodBuff(spellId, duration, useSpell)
    if type(duration) == "number" and duration > 0 then return duration >= Core.WELL_FED_MIN end
    return spellId ~= useSpell
end

function Core.BarAlert(ctx, buffAlert, count)
    if ctx == "raid" then return buffAlert and true or false end
    if ctx == "rest" then return (count or 0) == 0 end
    return false
end

function Core.BarBlocks(lists, mode)
    local blocks, gadgets, seenG, merged, seenM = {}, {}, {}, {}, {}
    for i, list in ipairs(lists or {}) do
        if mode == "active" and i > 1 then break end
        local main, gad = Core.SplitBarEntries(list)
        for _, e in ipairs(gad) do
            if not seenG[e.id] then seenG[e.id] = true; gadgets[#gadgets + 1] = e end
        end
        if mode == "all" then
            if #main > 0 then blocks[#blocks + 1] = main end
        else
            for _, e in ipairs(main) do
                if not seenM[e.id] then seenM[e.id] = true; merged[#merged + 1] = e end
            end
        end
    end
    if mode ~= "all" and #merged > 0 then blocks[1] = merged end
    return blocks, gadgets
end

-------------------------------------------------------------------------------
-- Export / import
-------------------------------------------------------------------------------
-- SCONSO1:<name>:<id>*<qty|s>[*b][*w<sec>][*a|*h],<id>*...   (a / h: forced shown / hidden at the AH)
-- The name is percent-escaped for ":" "," "*" "%" and line breaks. Item IDs only: the string
-- works in every client language.
local function Esc(s)
    return (s:gsub("[%%:,%*\r\n|]", function(ch) return string.format("%%%02X", ch:byte()) end))
end
local function Unesc(s)
    return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

function Core.Export(list)
    local parts = {}
    for _, e in ipairs(list.entries) do
        local p = e.id .. "*" .. (e.qty or "s")
        if e.bar then p = p .. "*b" end
        if e.warn then p = p .. "*w" .. e.warn end
        if e.ah == true then p = p .. "*a" elseif e.ah == false then p = p .. "*h" end
        parts[#parts + 1] = p
    end
    return Core.EXPORT_PREFIX .. ":" .. Esc(list.name or "List") .. ":" .. table.concat(parts, ",")
end

-- Returns a new list, or nil and an error key.
function Core.Import(str)
    if type(str) ~= "string" then return nil, "IMPORT_EMPTY" end
    str = str:gsub("^%s+", ""):gsub("%s+$", "")
    if str == "" then return nil, "IMPORT_EMPTY" end
    local prefix, name, body = str:match("^([^:]+):([^:]*):(.*)$")
    if prefix ~= Core.EXPORT_PREFIX then return nil, "IMPORT_BAD_PREFIX" end
    local list = Core.NewList(Unesc(name))
    if list.name == "" then list.name = "Import" end
    for item in body:gmatch("[^,]+") do
        local fields = {}
        for f in item:gmatch("[^%*]+") do fields[#fields + 1] = f end
        local id, qty = tonumber(fields[1]), tonumber(fields[2])
        if not id or id <= 0 or id > 10000000 then return nil, "IMPORT_BAD_ITEM" end
        local bar, warn, ah = false, nil, nil
        for i = 3, #fields do
            if fields[i] == "b" then bar = true
            elseif fields[i] == "a" then ah = true
            elseif fields[i] == "h" then ah = false
            elseif fields[i]:match("^w%d+$") then warn = tonumber(fields[i]:sub(2)) end
        end
        local e = Core.AddEntry(list, id, qty, bar, warn) -- "s" (or none): max stack
        if e and ah ~= nil then e.ah = ah end
    end
    return list
end

-------------------------------------------------------------------------------
-- Spec -> preset
-------------------------------------------------------------------------------
-- Picks the preset key for a class + spec. NS.Data.SpecPreset maps specID -> preset key;
-- fallback by class file + role (TANK / HEALER / DAMAGER), then by class alone.
function Core.PresetKeyFor(classFile, specID, role)
    local D = Data()
    if specID and D.SpecPreset and D.SpecPreset[specID] then return D.SpecPreset[specID] end
    local byRole = D.ClassRolePreset and D.ClassRolePreset[classFile or ""]
    if byRole then
        if role and byRole[role] then return byRole[role] end
        if byRole.DAMAGER then return byRole.DAMAGER end
    end
    return "generic"
end

-- Spec key used to remember which list a spec uses: the specID when known, else the index.
function Core.SpecKey(specID, specIndex)
    if specID and specID > 0 then return "s" .. specID end
    return "i" .. tostring(specIndex or 1)
end

-------------------------------------------------------------------------------
-- Durations
-------------------------------------------------------------------------------
-- 7260 -> "2h", 2580 -> "43m", 59 -> "59s". Compact for 36 px icons.
function Core.ShortTime(sec)
    if not sec or sec <= 0 then return "" end
    if sec >= 3600 then return math.floor(sec / 3600 + 0.5) .. "h" end
    if sec >= 60 then return math.floor(sec / 60 + 0.5) .. "m" end
    return math.floor(sec) .. "s"
end

-- "5m" / "90s" / "1h" / "300" -> seconds (editor input). nil if unreadable.
function Core.ParseTime(s)
    if type(s) == "number" then return s end
    if type(s) ~= "string" then return nil end
    s = s:lower():gsub("%s", "")
    local n, u = s:match("^(%d+%.?%d*)([hms]?)$")
    n = tonumber(n)
    if not n then return nil end
    if u == "h" then return math.floor(n * 3600) end
    if u == "m" or u == "" then
        -- a bare number is minutes (the editor's unit), except "0"
        return math.floor(n * 60)
    end
    return math.floor(n)
end

return Core
