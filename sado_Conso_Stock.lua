-- sado_Conso_Stock.lua
-- What the player owns (author, 2026-12-13, asked by a guild member): bags + bank + mailbox +
-- AH purchases on their way to the mailbox. The "Cheapest way" window and the AH searches take
-- the reagents from it before buying anything (Core.CheapestPlan).
-- Bags: C_Item.GetItemCount. Bank and mailbox (author, 2026-12-13): cached per character,
-- read every time the bank / mailbox is open (the client only knows them then); the last
-- snapshot is used, no date shown. AH purchases: an item bought at the AH goes to the mailbox; until the next mailbox
-- snapshot it is counted from the purchase itself (commodity: ConfirmCommoditiesPurchase then
-- COMMODITY_PURCHASE_SUCCEEDED; item: PlaceBid then AUCTION_HOUSE_PURCHASE_COMPLETED).
-- Per character data: sado_ConsoCharDB.stock = { mail = { [itemID] = n }, bank = { [itemID] = n },
--   pending = { { id = itemID, n = count, t = time() }, ... } }

local _, NS = ...
local Core, L = NS.Core, NS.L
local Stock = {}
NS.Stock = Stock

-- A purchase older than this when the mailbox is read is in that snapshot (hypothesis: AH
-- mail is delivered at once, as on Retail; the margin covers the server round trip).
Stock.PENDING_GRACE = 5
-- AH mail expires after 30 days: a purchase never seen in a snapshot is dropped then.
Stock.PENDING_MAX_AGE = 30 * 24 * 3600

local function DB()
    local c = NS.Main and NS.Main.CharDB and NS.Main.CharDB()
    if not c then return nil end
    c.stock = c.stock or {}
    c.stock.mail = c.stock.mail or {}
    c.stock.bank = c.stock.bank or {}
    c.stock.pending = c.stock.pending or {}
    return c.stock
end

-------------------------------------------------------------------------------
-- Pure helpers (tested)
-------------------------------------------------------------------------------
-- Mailbox counts from an inbox reader: numItems mails, getItem(i, a) -> name, itemID, texture,
-- count (GetInboxItem), maxAttach attachments per mail.
function Stock.MailCounts(numItems, getItem, maxAttach)
    local out = {}
    for i = 1, numItems or 0 do
        for a = 1, maxAttach or 16 do
            local ok, _, id, _, count = pcall(getItem, i, a)
            id, count = ok and tonumber(id), ok and tonumber(count)
            if id and count and count > 0 then out[id] = (out[id] or 0) + count end
        end
    end
    return out
end

-- Purchases left after a mailbox snapshot taken at `now`: those older than PENDING_GRACE are
-- in the mailbox (or were taken out of it), the others are kept.
function Stock.PruneAfterSnapshot(pending, now)
    local out = {}
    for _, p in ipairs(pending or {}) do
        if now - (p.t or 0) < Stock.PENDING_GRACE then out[#out + 1] = p end
    end
    return out
end

-- Purchases older than PENDING_MAX_AGE are dropped (mail expired).
function Stock.PruneOld(pending, now)
    local out = {}
    for _, p in ipairs(pending or {}) do
        if now - (p.t or 0) < Stock.PENDING_MAX_AGE then out[#out + 1] = p end
    end
    return out
end

function Stock.PendingCount(pending, id)
    local n = 0
    for _, p in ipairs(pending or {}) do
        if p.id == id then n = n + (p.n or 0) end
    end
    return n
end

-- Bank container IDs: every Enum.BagIndex entry naming a bank (bank, bank bags, reagent bank,
-- character / account bank tabs, whatever this client has); without the enum, the classic
-- layout: main bank -1, reagent bank -3, bank bags after the bags and the reagent bag.
function Stock.BankContainers(bagIndex)
    local out, seen = {}, {}
    local function add(v) if type(v) == "number" and not seen[v] then seen[v] = true; out[#out + 1] = v end end
    if type(bagIndex) == "table" then
        for k, v in pairs(bagIndex) do
            if type(k) == "string" and k:lower():find("bank") then add(v) end
        end
    end
    if #out == 0 then
        add(-1); add(-3)
        for b = 6, 12 do add(b) end
    end
    table.sort(out)
    return out
end

-- Counts in containers: numSlots(bag) -> n, slotInfo(bag, slot) -> { itemID, stackCount }
function Stock.ContainerCounts(bags, numSlots, slotInfo)
    local out = {}
    for _, bag in ipairs(bags) do
        local okN, n = pcall(numSlots, bag)
        for slot = 1, (okN and tonumber(n)) or 0 do
            local ok, info = pcall(slotInfo, bag, slot)
            if ok and type(info) == "table" and info.itemID then
                local c = tonumber(info.stackCount) or 1
                out[info.itemID] = (out[info.itemID] or 0) + c
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Counts
-------------------------------------------------------------------------------
local function ItemCount(id)
    local fn = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
    if not fn then return 0 end
    local ok, n = pcall(fn, id, false, false)
    return ok and tonumber(n) or 0
end

-- { bags, bank, mail, pending, total }
function Stock.Count(id)
    local db = DB()
    local bags = ItemCount(id)
    local bank = db and tonumber(db.bank[id]) or 0
    local mail = db and tonumber(db.mail[id]) or 0
    local pending = db and Stock.PendingCount(db.pending, id) or 0
    return { bags = bags, bank = bank, mail = mail, pending = pending,
        total = bags + bank + mail + pending }
end

NS.Env.OwnedCount = function(id)
    if not id then return 0 end
    return Stock.Count(id).total
end

-- "Owned: 12 (bags 4, bank 6, mailbox 2)" when something is outside the bags
function Stock.AddTooltip(tt, id)
    local c = Stock.Count(id)
    if c.bank + c.mail + c.pending == 0 then return end
    local parts = {}
    if c.bags > 0 then parts[#parts + 1] = string.format(L.STOCK_BAGS, c.bags) end
    if c.bank > 0 then parts[#parts + 1] = string.format(L.STOCK_BANK, c.bank) end
    if c.mail + c.pending > 0 then parts[#parts + 1] = string.format(L.STOCK_MAIL, c.mail + c.pending) end
    tt:AddLine(string.format(L.STOCK_OWNED, c.total, table.concat(parts, ", ")), 0.8, 0.8, 0.8)
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local refreshTimer
local function Changed()
    if refreshTimer then refreshTimer:Cancel() end
    refreshTimer = C_Timer.NewTimer(0.3, function()
        refreshTimer = nil
        if NS.AH and NS.AH.Refresh then NS.AH.Refresh() end
        if NS.Plan and NS.Plan.Refresh then NS.Plan.Refresh() end
    end)
end
Stock.Changed = Changed

local mailOpen, bankOpen = false, false

function Stock.ScanBank()
    local db = DB()
    if not db or not C_Container or not C_Container.GetContainerNumSlots then return end
    db.bank = Stock.ContainerCounts(Stock.BankContainers(Enum and Enum.BagIndex),
        C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo)
    Changed()
end

function Stock.ScanMail()
    local db = DB()
    if not db or not GetInboxNumItems or not GetInboxItem then return end
    local num = GetInboxNumItems()
    db.mail = Stock.MailCounts(num, GetInboxItem, rawget(_G, "ATTACHMENTS_MAX_RECEIVE") or 16)
    db.pending = Stock.PruneAfterSnapshot(db.pending, time())
    Changed()
end

function Stock.AddPending(id, n)
    local db = DB()
    id, n = tonumber(id), tonumber(n)
    if not db or not id or not n or n <= 0 then return end
    db.pending[#db.pending + 1] = { id = id, n = n, t = time() }
    Changed()
end

-- commodity being confirmed, item auctions being bought, last item search
local confirming
local bids = {}
local lastItemKey

local function OnConfirmCommodities(itemID, quantity)
    confirming = { id = itemID, n = quantity }
end

-- PlaceBid gives only the auction: its item and quantity come from the item search results
-- the player bought from.
local function OnPlaceBid(auctionID, bid)
    if not auctionID or not lastItemKey or not C_AuctionHouse then return end
    local okN, num = pcall(C_AuctionHouse.GetNumItemSearchResults, lastItemKey)
    if not okN or not tonumber(num) then return end
    for i = 1, num do
        local ok, info = pcall(C_AuctionHouse.GetItemSearchResultInfo, lastItemKey, i)
        if ok and type(info) == "table" and info.auctionID == auctionID then
            -- only a buyout ends in AUCTION_HOUSE_PURCHASE_COMPLETED
            bids[auctionID] = { id = lastItemKey.itemID, n = info.quantity or 1 }
            return
        end
    end
end

local hooked = false
function Stock.Hook()
    if hooked or not C_AuctionHouse or not hooksecurefunc then return end
    hooked = true
    -- post-hooks on the C_AuctionHouse table: Blizzard's and Auctionator's calls are untouched
    if C_AuctionHouse.ConfirmCommoditiesPurchase then
        hooksecurefunc(C_AuctionHouse, "ConfirmCommoditiesPurchase", OnConfirmCommodities)
    end
    if C_AuctionHouse.PlaceBid then
        hooksecurefunc(C_AuctionHouse, "PlaceBid", OnPlaceBid)
    end
end

local f = CreateFrame("Frame")
-- some events may be missing on a client: registering one it does not know raises an error
for _, e in ipairs({ "PLAYER_LOGIN", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED",
    "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
    "AUCTION_HOUSE_PURCHASE_COMPLETED", "ITEM_SEARCH_RESULTS_UPDATED", "BAG_UPDATE_DELAYED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED" }) do
    pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        Stock.Hook()
        local db = DB()
        if db then db.pending = Stock.PruneOld(db.pending, time()) end
    elseif event == "MAIL_SHOW" then
        mailOpen = true
    elseif event == "MAIL_INBOX_UPDATE" then
        if mailOpen then Stock.ScanMail() end
    elseif event == "MAIL_CLOSED" then
        -- no scan here: the inbox may read as empty once closed
        mailOpen = false
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        if confirming then Stock.AddPending(confirming.id, confirming.n) end
        confirming = nil
    elseif event == "COMMODITY_PURCHASE_FAILED" then
        confirming = nil
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        local b = arg1 and bids[arg1]
        if b then bids[arg1] = nil; Stock.AddPending(b.id, b.n) end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        if type(arg1) == "table" and arg1.itemID then lastItemKey = arg1 end
    elseif event == "BANKFRAME_OPENED" then
        bankOpen = true
        Stock.ScanBank()
    elseif event == "BANKFRAME_CLOSED" then
        -- no scan here: the bank may read as empty once closed
        bankOpen = false
    elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERREAGENTBANKSLOTS_CHANGED" then
        if bankOpen then Stock.ScanBank() end
    elseif event == "BAG_UPDATE_DELAYED" then
        -- items moved to / from the bank while it is open
        if bankOpen then Stock.ScanBank(); return end
        -- items taken from the mailbox: the plan follows
        if NS.Plan and NS.Plan.IsShown and NS.Plan.IsShown() then Changed() end
    end
end)

-- /sconso stock <itemID or link>: where the count comes from (to check in game)
function Stock.Report(id)
    local c = Stock.Count(id)
    NS.Print(string.format(L.STOCK_REPORT, NS.ItemLabel and NS.ItemLabel(id) or tostring(id),
        c.bags, c.bank, c.mail, c.pending, c.total))
end
