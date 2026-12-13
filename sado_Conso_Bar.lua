-- sado_Conso_Bar.lua
-- The clickable consumable bar: one secure button per entry of the active list that has
-- "bar" ticked. Each icon shows the count in bags (red under the wanted quantity, grey icon
-- at 0), the remaining time of its buff, the item cooldown, and a red border: in raid when the
-- buff is missing or ends in less than its warning time (per consumable, default 5 min), in a
-- rested area when the stack is empty (Core.BarAlert).
--
-- Buttons: SecureActionButtonTemplate, type "item", item "item:<id>" (the pattern of
-- sado_QoL_Cons / sado_SpellBars, proven on this client). Attributes, positions and show /
-- hide change OUT OF COMBAT only; in combat counts, times and cooldowns keep updating and the
-- layout catches up at PLAYER_REGEN_ENABLED.
--
-- Buff time, in order:
--   1. aura spell IDs of the item: learned in game (first new buff after using it) or from
--      the catalog (the item's use spell, read from the client by sado_ConsoProbe)
--   2. C_UnitAuras.GetPlayerAuraBySpellID: plain numbers -> our own text
--   3. secret numbers (Midnight engine, in combat) -> C_UnitAuras.GetAuraDuration +
--      C_DurationUtil.CreateDurationTextBinding writes the text itself; red border from the
--      last plain reading (cache)
--   weapon oils and stones: GetWeaponEnchantInfo (main / off hand), enchant ID learned.

local _, NS = ...
local Core, L = NS.Core, NS.L
local Bar = {}
NS.Bar = Bar

local bar, handle
local zoneCtx, lastAlpha
local buttons = {}
local pendingRebuild = false
local IsSecret = function(v) return NS.IsSecret(v) end

local BUFF_CATS = { flask = true, elixir = true, food = true, drink = true, juju = true, weapon = true }

-------------------------------------------------------------------------------
-- Buff reading
-------------------------------------------------------------------------------
local expCache = {} -- spellID -> last plain expiration time (GetTime clock)

local function AuraIDs(itemID)
    local out = {}
    local DB = NS.Main.DB()
    local learned = DB.learnedAura[itemID]
    if learned then out[#out + 1] = learned end
    local ce = Core.CatalogEntry(itemID)
    if ce and ce.aura then
        if type(ce.aura) == "table" then
            for _, a in ipairs(ce.aura) do out[#out + 1] = a end
        else
            out[#out + 1] = ce.aura
        end
    end
    return out
end

local function PlayerAura(spellID)
    local U = rawget(_G, "C_UnitAuras")
    if not (U and U.GetPlayerAuraBySpellID) then return nil end
    local ok, a = pcall(U.GetPlayerAuraBySpellID, spellID)
    if ok then return a end
    return nil
end

-- Weapon enchant of an oil / stone / poison on each hand: mh, oh = remaining seconds, or false
-- when that hand does not carry it; nil, nil when the client cannot tell. Without a learned
-- enchant ID, only the main hand is read (any enchant there).
function Bar.WeaponTimes(itemID)
    if not GetWeaponEnchantInfo then return nil, nil end
    local ok, hasMH, mhExp, _, mhID, hasOH, ohExp, _, ohID = pcall(GetWeaponEnchantInfo)
    if not ok then return nil, nil end
    local want = NS.Main.DB().learnedEnchant[itemID]
    if want then
        return (hasMH and mhID == want) and (mhExp or 0) / 1000 or false,
               (hasOH and ohID == want) and (ohExp or 0) / 1000 or false
    end
    return hasMH and (mhExp or 0) / 1000 or false, false
end

-- Weapon enchant remaining (seconds) for an oil / stone, or nil: the shorter hand when both
-- carry it (the border warns for the first one to run out).
local function WeaponRemaining(itemID)
    local mh, oh = Bar.WeaponTimes(itemID)
    if mh == nil then return nil end
    if mh and oh then return math.min(mh, oh) end
    return mh or oh or false
end

-- Returns state, value:
--   "none"          not a buff consumable (potion, explosive...)
--   "missing"       buff absent
--   "time", sec     plain remaining seconds (math.huge = no expiry)
--   "secret", aura  numbers are secret; aura carries auraInstanceID (maybe secret too)
function Bar.BuffState(itemID)
    local ce = Core.CatalogEntry(itemID)
    local cat = ce and ce.cat
    if cat == "weapon" then
        local r = WeaponRemaining(itemID)
        if r == nil then return "none" end
        if r == false or r <= 0 then return "missing" end
        return "time", r
    end
    local ids = AuraIDs(itemID)
    if #ids == 0 then
        if cat and BUFF_CATS[cat] then return "missing_unknown" end
        return "none"
    end
    for _, sid in ipairs(ids) do
        local a = PlayerAura(sid)
        if a then
            local exp = a.expirationTime
            if IsSecret(exp) then
                return "secret", a, sid
            end
            if not exp or exp == 0 then return "time", math.huge end
            expCache[sid] = exp
            return "time", exp - GetTime()
        elseif not InCombatLockdown() then
            expCache[sid] = nil
        end
    end
    if not (cat and BUFF_CATS[cat]) then return "none" end
    -- In combat the client hides or blurs auras (author, 2026-12-07: buff time not readable in
    -- combat). Keep counting down from the last plain reading taken out of combat.
    if InCombatLockdown() then
        local now = GetTime()
        for _, sid in ipairs(ids) do
            local exp = expCache[sid]
            if exp and exp > now then return "time", exp - now end
        end
    end
    return "missing"
end

-------------------------------------------------------------------------------
-- Learning which buff / enchant an item gives
-------------------------------------------------------------------------------
local pending -- { id, t, before = {spellID=true}, use = spellID, enchMH, enchOH }

local function CurrentAuraSet()
    local set = {}
    local U = rawget(_G, "C_UnitAuras")
    if not (U and U.GetAuraDataByIndex) then return set end
    for i = 1, 60 do
        local ok, a = pcall(U.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not a then break end
        if not IsSecret(a.spellId) and a.spellId then
            local dur, exp = a.duration, a.expirationTime
            if IsSecret(dur) then dur = nil end
            if IsSecret(exp) then exp = nil end
            -- who cast it (author, 2026-12-13: a priest's Prayer of Fortitude landing during
            -- the meal was learned as Well Fed): false = someone else, nil = unknown
            local mine = a.isFromPlayerOrPlayerPet
            if IsSecret(mine) or type(mine) ~= "boolean" then
                mine = nil
                local src = a.sourceUnit
                if type(src) == "string" and not IsSecret(src) then
                    mine = src == "player" or src == "pet" or src == "vehicle"
                end
            end
            set[a.spellId] = { dur = dur, exp = exp, mine = mine }
        end
    end
    return set
end

local function ItemUseSpell(itemID)
    local fn = (C_Item and C_Item.GetItemSpell) or rawget(_G, "GetItemSpell")
    if not fn then return nil end
    local ok, _, sid = pcall(fn, itemID)
    if ok and not IsSecret(sid) then return tonumber(sid) end
    return nil
end

function Bar.BeginLearn(itemID)
    local ce = Core.CatalogEntry(itemID)
    local cat = ce and ce.cat
    if not (cat and BUFF_CATS[cat]) then return end
    local p = { id = itemID, t = GetTime(), before = CurrentAuraSet(), use = ItemUseSpell(itemID), cat = cat }
    if cat == "weapon" and GetWeaponEnchantInfo then
        local ok, _, _, _, mhID, _, _, _, ohID = pcall(GetWeaponEnchantInfo)
        if ok then p.mh, p.oh = mhID, ohID end
    end
    pending = p
end

local function TryLearn()
    local p = pending
    if not p then return end
    -- food: up to 30 s of eating before Well Fed shows
    local window = (p.cat == "food" or p.cat == "drink") and 60 or 25
    if GetTime() - p.t > window then pending = nil; return end
    local DB = NS.Main.DB()
    if p.cat == "weapon" then
        if not GetWeaponEnchantInfo then pending = nil; return end
        local ok, hasMH, _, _, mhID, hasOH, _, _, ohID = pcall(GetWeaponEnchantInfo)
        if not ok then return end
        if hasMH and mhID and mhID ~= p.mh then DB.learnedEnchant[p.id] = mhID; pending = nil
        elseif hasOH and ohID and ohID ~= p.oh then DB.learnedEnchant[p.id] = ohID; pending = nil end
        return
    end
    local now = CurrentAuraSet()
    local food = p.cat == "food" or p.cat == "drink"
    for sid, a in pairs(now) do
        local b = p.before[sid]
        -- a new aura, or (food) a Well Fed already up and refreshed by this meal
        local refreshed = food and b and a.exp and b.exp and a.exp - b.exp > Core.WELL_FED_MIN
        -- a consumable's buff is always cast by the player: buffs from others are skipped
        if (not b or refreshed) and a.mine ~= false then
            -- food: the eating aura comes first and is skipped; wait for Well Fed
            if not food or Core.IsFoodBuff(sid, a.dur, p.use) then
                DB.learnedAura[p.id] = sid
                pending = nil
                return
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Weapon picker (author, 2026-12-07): clicking a weapon consumable (sharpening stone, oil,
-- poison) opens two buttons above it with the icons of the equipped main-hand and off-hand
-- weapons, tagged MH / OH. Clicking one applies the item to that weapon: macro
-- "/use item:ID" then "/use 16" (or 17), the classic way to put a pending weapon enchant on
-- an inventory slot. Opening, filling and closing run in restricted (secure) snippets, so the
-- picker also works in combat. Without the secure handler (old client) the button keeps the
-- default behaviour: use the item, then click the weapon in the character pane.
-------------------------------------------------------------------------------
local header, picker, pickButtons = nil, nil, {}
local WEAPON_SLOTS = { { slot = 16, tag = "MH" }, { slot = 17, tag = "OH" } }
local pendingPicker = false

function Bar.IsWeaponItem(itemID)
    local ce = Core.CatalogEntry(itemID)
    if ce then return ce.cat == "weapon" end
    -- items added by the player and not in the catalog: poisons by name (English client)
    local name = NS.Env.ItemName(itemID)
    return type(name) == "string" and name:find("Poison", 1, true) ~= nil
end

-- true when the off-hand slot holds a weapon (a shield or held item takes no weapon enchant)
local function OffhandIsWeapon()
    local id = GetInventoryItemID and GetInventoryItemID("player", 17)
    if not id then return false end
    local fn = (C_Item and C_Item.GetItemInfoInstant) or rawget(_G, "GetItemInfoInstant")
    if not fn then return true end
    local ok, _, _, _, _, _, classID = pcall(fn, id)
    if not ok or classID == nil then return true end
    return classID == 2
end

local function UpdatePickIcons()
    if not picker then return end
    local okW, hasMH, mhExp, _, _, hasOH, ohExp = false
    if GetWeaponEnchantInfo then okW, hasMH, mhExp, _, _, hasOH, ohExp = pcall(GetWeaponEnchantInfo) end
    for i, b in ipairs(pickButtons) do
        local tex = GetInventoryItemTexture and GetInventoryItemTexture("player", b.slot)
        b.icon:SetTexture(tex or 134400)
        b.icon:SetDesaturated(tex == nil)
        local has, exp = hasMH, mhExp
        if i == 2 then has, exp = hasOH, ohExp end
        if okW and has and exp and not IsSecret(exp) then
            b.time:SetText(Core.ShortTime(exp / 1000))
        else
            b.time:SetText("")
        end
    end
end

-- layout + which slots exist; protected frames: out of combat only
function Bar.LayoutPicker()
    if not picker then return end
    if InCombatLockdown() then pendingPicker = true; return end
    pendingPicker = false
    local size = NS.Main.CharDB().bar.size or 36
    local showOH = OffhandIsWeapon()
    local n = showOH and 2 or 1
    picker:SetSize(n * size + (n - 1) * 4, size)
    for i, b in ipairs(pickButtons) do
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("LEFT", picker, "LEFT", (i - 1) * (size + 4), 0)
        b.tag:SetFont(b.tag:GetFont(), math.max(10, math.floor(size * 0.38)), "OUTLINE")
        b:SetShown(i == 1 or showOH)
    end
    UpdatePickIcons()
end

local PICK_POST = [[
    if not down then owner:GetFrameRef("picker"):Hide() end
]]

-- runs before a bar button's click: weapon items open the picker instead of being used
local BAR_PRE = [[
    if not self:GetAttribute("sconsoWeapon") then return end
    if down then return false end
    local picker = owner:GetFrameRef("picker")
    if picker:IsShown() and picker:GetAttribute("forButton") == self:GetName() then
        picker:Hide()
        return false
    end
    local id = self:GetAttribute("sconsoItem")
    for i = 1, 2 do
        local p = owner:GetFrameRef("pick" .. i)
        p:SetAttribute("macrotext", "/use item:" .. id .. "\n/use " .. (15 + i))
        p:SetAttribute("sconsoItem", id)
    end
    picker:SetAttribute("forButton", self:GetName())
    picker:ClearAllPoints()
    picker:SetPoint("BOTTOM", self, "TOP", 0, 4)
    picker:Show()
    return false
]]

local function BuildPicker()
    local okH, h = pcall(CreateFrame, "Frame", "sado_ConsoBarHeader", bar, "SecureHandlerBaseTemplate")
    if not okH or not h or not h.WrapScript then return end
    local okP, f = pcall(CreateFrame, "Frame", "sado_ConsoWeaponPicker", bar, "SecureHandlerBaseTemplate")
    if not okP or not f then return end
    header, picker = h, f
    picker:SetFrameStrata("DIALOG")
    picker:Hide()
    for i, ws in ipairs(WEAPON_SLOTS) do
        local okB, b = pcall(CreateFrame, "Button", "sado_ConsoWeaponPick" .. i, picker, "SecureActionButtonTemplate")
        if not okB or not b then header, picker = nil, nil; return end
        pcall(b.RegisterForClicks, b, "AnyUp", "AnyDown")
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("type", "macro")
        b.slot = ws.slot
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b.edges = {}
        for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local t = b:CreateTexture(nil, "OVERLAY")
            if side == "TOP" or side == "BOTTOM" then
                t:SetPoint(side .. "LEFT", 0, 0); t:SetPoint(side .. "RIGHT", 0, 0); t:SetHeight(2)
            else
                t:SetPoint("TOP" .. side, 0, 0); t:SetPoint("BOTTOM" .. side, 0, 0); t:SetWidth(2)
            end
            t:SetColorTexture(0.9, 0.7, 0.1, 1)
            b.edges[#b.edges + 1] = t
        end
        b.tag = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        b.tag:SetPoint("CENTER", 0, 0)
        b.tag:SetText(L["BAR_TAG_" .. ws.tag])
        b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        b.time:SetPoint("BOTTOM", 0, 2)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.2)
        b:HookScript("PostClick", function(self)
            local id = tonumber(self:GetAttribute("sconsoItem"))
            if id then Bar.BeginLearn(id) end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if not GameTooltip:SetInventoryItem("player", self.slot) then GameTooltip:SetText(L["BAR_TAG_" .. ws.tag]) end
            local id = tonumber(self:GetAttribute("sconsoItem"))
            if id then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(string.format(L.BAR_PICK_APPLY, NS.ItemLabel(id)), 0.5, 0.8, 1, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        header:WrapScript(b, "OnClick", "", PICK_POST)
        header:SetFrameRef("pick" .. i, b)
        pickButtons[i] = b
    end
    header:SetFrameRef("picker", picker)
    picker:SetScript("OnShow", UpdatePickIcons)
end

-------------------------------------------------------------------------------
-- Buttons
-------------------------------------------------------------------------------
local function Border(b, r, g, bl, a)
    for _, t in ipairs(b.edges) do t:SetColorTexture(r, g, bl, a) end
end

local function MakeButton(i)
    local name = "sado_ConsoBarButton" .. i
    local ok, b = pcall(CreateFrame, "Button", name, bar, "SecureActionButtonTemplate")
    if not ok or not b then return nil end
    pcall(b.RegisterForClicks, b, "AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "item")

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    local okC, cd = pcall(CreateFrame, "Cooldown", name .. "Cooldown", b, "CooldownFrameTemplate")
    if not okC or not cd then okC, cd = pcall(CreateFrame, "Cooldown", nil, b) end
    if okC and cd then
        cd:SetAllPoints()
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
        b.cd = cd
    end

    b.edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = b:CreateTexture(nil, "OVERLAY")
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT", 0, 0); t:SetPoint(side .. "RIGHT", 0, 0); t:SetHeight(2)
        else
            t:SetPoint("TOP" .. side, 0, 0); t:SetPoint("BOTTOM" .. side, 0, 0); t:SetWidth(2)
        end
        b.edges[#b.edges + 1] = t
    end
    Border(b, 0, 0, 0, 0)

    -- text sits above the cooldown swipe
    b.textFrame = CreateFrame("Frame", nil, b)
    b.textFrame:SetAllPoints()
    b.textFrame:SetFrameLevel(b:GetFrameLevel() + 5)
    b.time = b.textFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.time:SetPoint("CENTER", 0, 0)   -- centred on the icon (author, 2026-12-08)
    -- off-hand time when the same stone / oil / poison is on both hands (author, 2026-12-08)
    b.time2 = b.textFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.time2:SetPoint("BOTTOMLEFT", 2, 2)
    b.count = b.textFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", -1, 2)

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)

    b:HookScript("PostClick", function(self)
        -- a weapon item opens the picker: nothing used yet, the pick button learns
        if self.itemID and not (self.weapon and header) then Bar.BeginLearn(self.itemID) end
    end)
    if header then header:WrapScript(b, "OnClick", BAR_PRE) end
    b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetItemByID(self.itemID)
        if self.entry then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format(L.TIP_IN_BAGS, NS.Env.ItemCount(self.itemID), Core.WantOf(self.entry)), 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    buttons[i] = b
    return b
end

local function SecondsFormatterBinding(b)
    if b.binding ~= nil then return b.binding end
    b.binding = false
    local D = rawget(_G, "C_DurationUtil")
    if not (D and D.CreateDurationTextBinding) then return false end
    local ok, binding = pcall(D.CreateDurationTextBinding)
    if not ok or not binding then return false end
    pcall(binding.SetFontString, binding, b.time)
    local S = rawget(_G, "C_StringUtil")
    if S and S.CreateSecondsFormatter then
        local okF, fmt = pcall(S.CreateSecondsFormatter)
        if okF and fmt then pcall(binding.SetFormatter, binding, fmt) end
    end
    pcall(binding.SetUpdateInterval, binding, 0.5)
    pcall(binding.SetEnabled, binding, false)
    b.binding = binding
    return binding
end

local function UpdateButtonInner(b)
    local id, e = b.itemID, b.entry
    if not id then return end
    local n = NS.Env.ItemCount(id)
    if b.gadget then
        -- reusable: show whether it is equipped (green border) instead of a count
        local equipped = C_Item and C_Item.IsEquippedItem and C_Item.IsEquippedItem(id)
        if equipped and n == 0 then n = 1 end
        b.count:SetText("")
        b.time:SetText("")
        b.icon:SetDesaturated(n == 0)
        Border(b, 0.2, 0.9, 0.2, equipped and 0.9 or 0)
        if b.cd then
            local ok, start, dur = false, nil, nil
            if C_Container and C_Container.GetItemCooldown then ok, start, dur = pcall(C_Container.GetItemCooldown, id) end
            if ok and start and not IsSecret(start) and dur and dur > 1.5 then b.cd:SetCooldown(start, dur) else b.cd:Clear() end
        end
        return
    end
    b.icon:SetDesaturated(n == 0)
    b.icon:SetVertexColor(n == 0 and 0.6 or 1, n == 0 and 0.6 or 1, n == 0 and 0.6 or 1)
    b.count:SetText(n)
    -- count: white, red only at 0 (author, 2026-12-08: no red for a stack that is not full)
    if n == 0 then b.count:SetTextColor(1, 0.3, 0.3) else b.count:SetTextColor(1, 1, 1) end
    -- red border by zone (author, 2026-12-08): buff missing / ending soon in raid only, empty
    -- stack in a rested area only, nothing elsewhere
    local ctx = NS.Main.ZoneContext()
    local function Alert(buffAlert)
        Border(b, 1, 0.1, 0.1, Core.BarAlert(ctx, buffAlert, n) and 1 or 0)
    end

    if b.cd then
        local start, dur, enable
        if C_Container and C_Container.GetItemCooldown then
            local ok, s, d, en = pcall(C_Container.GetItemCooldown, id)
            if ok then start, dur, enable = s, d, en end
        elseif GetItemCooldown then
            start, dur, enable = GetItemCooldown(id)
        end
        b.onCd = false
        if start and not IsSecret(start) and not IsSecret(dur) and dur and dur > 1.5 then
            b.cd:SetCooldown(start, dur)
            b.onCd = true
        elseif start and IsSecret(start) then
            pcall(b.cd.SetCooldown, b.cd, start, dur)
        else
            b.cd:Clear()
        end
    end

    local warn = Core.WarnOf(e, NS.Main.Options().defaultWarn)
    local state, v, sid = Bar.BuffState(id)
    local binding = b.binding
    if state == "secret" then
        binding = SecondsFormatterBinding(b)
        local U = rawget(_G, "C_UnitAuras")
        local done = false
        if binding and U and U.GetAuraDuration and v and v.auraInstanceID then
            local okD, d = pcall(U.GetAuraDuration, "player", v.auraInstanceID)
            if okD and d then
                pcall(binding.SetDuration, binding, d)
                pcall(binding.SetEnabled, binding, true)
                done = true
            end
        end
        if not done then
            local exp = sid and expCache[sid]
            b.time:SetText(exp and Core.ShortTime(exp - GetTime()) or "")
        end
        local exp = sid and expCache[sid]
        local low = exp and (exp - GetTime()) < warn
        Alert(low)
        return
    end
    if binding then pcall(binding.SetEnabled, binding, false) end
    if state == "time" then
        if v == math.huge then
            b.time:SetText("")
            Alert(false)
        else
            b.time:SetText(Core.ShortTime(v))
            if v < warn then
                b.time:SetTextColor(1, 0.3, 0.3)
                Alert(true)
            else
                b.time:SetTextColor(1, 1, 1)
                Alert(false)
            end
        end
    elseif state == "missing" or state == "missing_unknown" then
        b.time:SetText("")
        Alert(true)
    else
        b.time:SetText("")
        Alert(false)
    end
end

-- Timers sit in the centre of the icon (author, 2026-12-08). The cooldown's own countdown is
-- centred too: when an item shows both (a potion with a buff on cooldown), the buff time
-- moves to the top so they do not overlap.
-- Same stone / oil / poison on both hands: main-hand time on top, off-hand time bottom left
-- (author, 2026-12-08), each red under the warning time.
local function UpdateButton(b)
    b.onCd = false
    UpdateButtonInner(b)
    local top = b.onCd and (b.time:GetText() or "") ~= ""
    local mh, oh
    if b.weapon and b.itemID and not b.gadget then mh, oh = Bar.WeaponTimes(b.itemID) end
    if mh and oh and mh > 0 and oh > 0 then
        local warn = Core.WarnOf(b.entry, NS.Main.Options().defaultWarn)
        b.time:SetText(Core.ShortTime(mh))
        b.time:SetTextColor(1, mh < warn and 0.3 or 1, mh < warn and 0.3 or 1)
        b.time2:SetText(Core.ShortTime(oh))
        b.time2:SetTextColor(1, oh < warn and 0.3 or 1, oh < warn and 0.3 or 1)
        top = true
    elseif b.time2 then
        b.time2:SetText("")
    end
    if b.timeTop ~= top then
        b.timeTop = top
        b.time:ClearAllPoints()
        if top then b.time:SetPoint("TOP", 0, -2) else b.time:SetPoint("CENTER", 0, 0) end
    end
end
Bar.UpdateButton = UpdateButton

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------
local function Settings() return NS.Main.CharDB().bar end

local function SavePoint()
    local p, _, rp, x, y = bar:GetPoint(1)
    Settings().point = { p, rp, x, y }
end

local function VisibilityExpr()
    -- an unlocked bar is always shown so it can be dragged, whatever the show mode
    if not Settings().locked then return "show" end
    local s = Settings().show
    if s == "never" then return "hide" end
    if s == "nocombat" then return "[combat] hide; show" end
    if s == "instance" then
        local inInst = IsInInstance and IsInInstance()
        return inInst and "show" or "hide"
    end
    return "show"
end

function Bar.ApplyLock()
    if not bar then return end
    local unlocked = not Settings().locked
    handle:SetShown(unlocked)
end

function Bar.Rebuild()
    if not bar then return end
    if InCombatLockdown() then pendingRebuild = true; return end
    pendingRebuild = false
    local s = Settings()
    -- consumables first, gadgets (trinkets, boots, dragonling...) on their own row(s) snapped
    -- right under them (author, 2026-12-07); with several specs, one block of rows per spec
    -- or one merged block (bar mode, setup wizard 2026-12-08)
    local blocks, gadgets = Core.BarBlocks(NS.Main.BarLists(), s.mode or "active")
    local size, perRow, gap = s.size or 36, math.max(1, s.perRow or 10), 4
    local slots = {}
    local row, extra, cols = 0, 0, 0
    for bi, entries in ipairs(blocks) do
        for i, e in ipairs(entries) do
            slots[#slots + 1] = { e = e, col = (i - 1) % perRow, row = row + math.floor((i - 1) / perRow), extra = extra }
        end
        row = row + math.ceil(#entries / perRow)
        cols = math.max(cols, #entries)
    end
    local mainRows = row
    -- same gap between every row, gadget rows and spec blocks included (author, 2026-12-08)
    local gapRow = 0
    for i, e in ipairs(gadgets) do
        slots[#slots + 1] = { e = e, col = (i - 1) % perRow, row = mainRows + math.floor((i - 1) / perRow), extra = extra + gapRow }
    end
    for i, slot in ipairs(slots) do
        local e = slot.e
        local b = buttons[i] or MakeButton(i)
        if b then
            b:SetSize(size, size)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", bar, "TOPLEFT", slot.col * (size + gap), -(slot.row * (size + gap) + (slot.extra or 0)))
            b:SetAttribute("item", "item:" .. e.id)
            b.itemID, b.entry = e.id, e
            b.weapon = Bar.IsWeaponItem(e.id)
            b:SetAttribute("sconsoWeapon", (b.weapon and header) and 1 or nil)
            b:SetAttribute("sconsoItem", tostring(e.id))
            local ce = Core.CatalogEntry(e.id)
            b.gadget = ce and ce.cat == "gadget" or false
            b.icon:SetTexture(NS.ItemIcon(e.id) or 134400)
            b.time:SetFont(b.time:GetFont(), math.max(9, math.floor(size * 0.36)), "OUTLINE")
            b:Show()
            UpdateButton(b)
        end
    end
    local entries = slots
    for i = #entries + 1, #buttons do
        buttons[i]:Hide()
        buttons[i]:SetAttribute("item", nil)
        buttons[i]:SetAttribute("sconsoWeapon", nil)
        buttons[i].itemID, buttons[i].entry = nil, nil
    end
    cols = math.max(1, math.min(math.max(cols, #gadgets), perRow))
    local rowsN = math.max(1, mainRows + math.ceil(#gadgets / perRow))
    bar:SetSize(cols * (size + gap) - gap, rowsN * (size + gap) - gap + extra + gapRow)
    bar:ClearAllPoints()
    if s.point then
        bar:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    if RegisterStateDriver then
        RegisterStateDriver(bar, "visibility", #entries > 0 and VisibilityExpr() or "hide")
    else
        bar:SetShown(#entries > 0 and VisibilityExpr() ~= "hide")
    end
    if picker then picker:Hide(); Bar.LayoutPicker() end
    Bar.ApplyLock()
end

-- Opacity (author, 2026-12-08): checked every frame for the mouse, zone context every 0.5 s.
-- SetAlpha is not protected, so it also works in combat. Only called when the value changes.
function Bar.UpdateAlpha(force)
    if not bar then return end
    if force or not zoneCtx then zoneCtx = NS.Main.ZoneContext() end
    local b = NS.Main.CharDB().bar
    local hover = bar:IsMouseOver() or (picker and picker:IsShown()) or false
    local a = Core.BarAlpha(b.alpha, zoneCtx, hover, not b.locked)
    if force or a ~= lastAlpha then
        lastAlpha = a
        bar:SetAlpha(a)
    end
    return a
end

function Bar.UpdateAll()
    for _, b in ipairs(buttons) do
        if b:IsShown() and b.itemID then UpdateButton(b) end
    end
end

function Bar.Init()
    if bar then return end
    bar = CreateFrame("Frame", "sado_ConsoBar", UIParent)
    bar:SetSize(36, 36)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)

    handle = CreateFrame("Frame", nil, bar, "BackdropTemplate")
    handle:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 2)
    handle:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 2)
    handle:SetHeight(14)
    if handle.SetBackdrop then
        handle:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        handle:SetBackdropColor(0.9, 0.7, 0.1, 0.6)
    end
    handle.text = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    handle.text:SetPoint("CENTER")
    handle.text:SetText(L.BAR_TITLE)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if not InCombatLockdown() then bar:StartMoving() end
    end)
    handle:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SavePoint()
    end)
    handle:Hide()
    BuildPicker()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterEvent("BAG_UPDATE_COOLDOWN")
    ev:RegisterEvent("UNIT_INVENTORY_CHANGED")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterUnitEvent("UNIT_AURA", "player")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    ev:SetScript("OnEvent", function(_, event, _, _, spellID)
        if event == "PLAYER_REGEN_ENABLED" then
            if pendingRebuild then Bar.Rebuild() end
            if pendingPicker then Bar.LayoutPicker() end
        elseif event == "PLAYER_EQUIPMENT_CHANGED" then
            Bar.LayoutPicker()
            Bar.UpdateAll()
        elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            if Settings().show == "instance" then Bar.Rebuild() end
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            -- consumed from the bags (not the bar): find the item by its use spell
            if spellID and not IsSecret(spellID) and not pending then
                local item = NS.Data.UseSpell and NS.Data.UseSpell[spellID]
                if item then Bar.BeginLearn(item) end
            end
        else
            if pending then TryLearn() end
            Bar.UpdateAll()
        end
    end)

    local acc = 0
    bar:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        Bar.UpdateAlpha(false)
        if acc >= 0.5 then
            acc = 0
            zoneCtx = NS.Main.ZoneContext()
            if pending then TryLearn() end
            Bar.UpdateAll()
            if picker and picker:IsShown() then UpdatePickIcons() end
        end
    end)
    Bar.Rebuild()
end
