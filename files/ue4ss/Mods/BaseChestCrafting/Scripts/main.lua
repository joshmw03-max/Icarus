-- Base Chest Crafting: benches, hand crafting and repairs use what is stored in the chests nearby (needs UE4SS 4.0.0).
-- The crafting functions of the game already receive a list of extra inventories, where it puts the backpack.
-- This mod only adds the nearby chests to the end of that list. Counting, lighting up the recipes and spending
-- the materials is still done by the game itself, and the backpack is always used first.
-- A repair has no such list: the game only looks in the inventories of the player. While it checks or makes a repair,
-- and only then, chests with the missing material take the place of the suit and module slots, which hold no materials.
-- In multiplayer the server (or the host) takes the orders and spends the materials, and the PC of each player only
-- lights up the recipes. So both need the mod, and the players follow the settings that the server sends them.
local HERE = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("/", "\\"):match("^(.*)\\[^\\]+\\[^\\]+$")
local CHEST = "BP_DeployableContainerBase_C"
local NOT_CHESTS = { "Trough", "Silo", "Sink", "Armour", "IceBox_Ice" }
local COLD = { Refrigerator = true, IceBox = true, Deep_Freeze = true }
local STACK = 7                                                          -- EDynamicItemProperties::ItemableStack

local function log(t) print("[BaseChestCrafting] " .. t .. "\n") end
local said = {}
local function logOnce(t) if not said[t] then said[t] = true; log(t) end end
local function valid(o) return o ~= nil and o:IsValid() end

---------------------------------------------------------------- settings
local range, fridges, repairs = 50, true, true
do
  local h = io.open(HERE .. "\\settings.txt", "rb")
  local t = h and h:read("a") or ""; if h then h:close() end
  for line in t:gmatch("[^\r\n]+") do
    local k, v = line:match("^%s*([%w_]+)%s*=%s*(%S+)")
    if k == "range_meters" then
      local n = tonumber((v:gsub(",", ".")))
      if n then range = math.max(1, math.min(500, n)) else log("range_meters is not a number, using " .. range) end
    elseif k == "use_fridges" then fridges = v:lower():sub(1, 1) ~= "n"
    elseif k == "use_for_repairs" then repairs = v:lower():sub(1, 1) ~= "n" end
  end
end

---------------------------------------------------------------- multiplayer
-- The server tells each player, every few seconds, that it has the mod and which settings it uses. It goes in a text
-- message that the engine already has; a player without the mod sees nothing.
local TAG, EVERY, EXPIRES = "BaseChestCrafting", 10, 35                  -- seconds
local server = nil                                                       -- what the server said, on the PC of a player

local function tellPlayers()
  local text = string.format("%g %s %s", range, fridges and "yes" or "no", repairs and "repairs" or "-")
  for _, c in ipairs(FindAllOf("PlayerController") or {}) do
    if valid(c) and c:HasAuthority() and not c:IsLocalController() then c:ClientMessage(text, FName(TAG), 0) end
  end
end

local function hearServer(_, text, kind)
  if kind:get():ToString() ~= TAG then return end
  local r, f, x = text:get():ToString():match("^(%S+) (%S+) ?(%S*)")
  r = tonumber(r); if not r then return end
  server = { range = r, fridges = f ~= "no", repairs = x == "repairs", at = os.time() }
  logOnce(string.format("the server has the mod: range %g m, fridges %s", r, f))
end

-- The settings that count for this bench or player, or nil when the server does not have the mod.
local function rules(owner)
  if owner:HasAuthority() then return range, fridges, repairs end
  if server and os.time() - server.at <= EXPIRES then return server.range, server.fridges, server.repairs end
  logOnce("waiting for the server. If it does not have the mod, chests are not used there")
end

---------------------------------------------------------------- chests nearby
local system, inventoryClass
local function counts(name, cold)
  if COLD[name] then return cold end
  for _, f in ipairs(NOT_CHESTS) do if name:find(f, 1, true) then return false end end
  return true
end

-- The list is only kept for one frame: holding objects for longer would be dangerous, because the game
-- can delete them (a demolished chest, for example).
local frame, all, near = -1, nil, {}
local function allChests(cold)
  local list, loose = {}, nil
  for _, chest in ipairs(FindAllOf(CHEST) or {}) do
    if valid(chest) and not chest:IsActorBeingDestroyed() then
      local comp = chest:GetComponentByClass(inventoryClass)
      if valid(comp) then
        local p = chest:K2_GetActorLocation()
        local found = false
        local function take(inv)
          if not valid(inv) then return end
          found = true
          if counts(inv.InventoryInfoRowHandle.RowName:ToString(), cold) then list[#list + 1] = { inv = inv, x = p.X, y = p.Y, z = p.Z } end
        end
        comp.OwnedBehaviours:ForEach(function(_, e) take(e:get()) end)
        -- The server does not send that list, only the inventories, so on the PC of a player it may be empty.
        if not found and not chest:HasAuthority() then
          if not loose then
            loose = {}
            for _, inv in ipairs(FindAllOf("Inventory") or {}) do if valid(inv) then local a = inv:GetOuter():GetAddress(); loose[a] = loose[a] or {}; table.insert(loose[a], inv) end end
          end
          for _, inv in ipairs(loose[chest:GetAddress()] or {}) do take(inv) end
          if found then logOnce("chests found by their inventories") end
        end
      end
    end
  end
  return list
end

-- The chests in range of a bench or of a player, the closest first.
local function chestsNear(owner)
  if not valid(system) then system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary") end
  if not valid(inventoryClass) then inventoryClass = StaticFindObject("/Script/Icarus.InventoryComponent") end
  local f = system:GetFrameCount()
  if f ~= frame then frame, all, near = f, nil, {} end
  if not valid(owner) then return {} end
  local id = owner:GetAddress()
  if near[id] then return near[id] end
  local list = {}
  local reach, cold = rules(owner)
  if reach then
    all = all or allChests(cold)
    local c, limit = owner:K2_GetActorLocation(), (reach * 100) ^ 2
    for _, b in ipairs(all) do
      local d = (b.x - c.X) ^ 2 + (b.y - c.Y) ^ 2 + (b.z - c.Z) ^ 2
      if d <= limit then list[#list + 1] = { inv = b.inv, d = d } end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    if not owner:HasAuthority() then logOnce(string.format("playing on a server: %d of the %d chests received are in range", #list, #all)) end
  end
  near[id] = list
  return list
end

---------------------------------------------------------------- protection for stacks above the limit
-- If a chest has a stack above the current limit (the stack limit was lowered later) and the order would
-- take more than a normal stack from it, the game throws the rest away. That chest is left out of the order.
local tables = {}
local function rowOf(class, name)
  if not tables[class] then
    for _, t in ipairs(FindAllOf(class) or {}) do if valid(t) and #t > 0 then tables[class] = t:GetFullName():match("^%S+%s+(.+)$"); break end end
  end
  local t = tables[class] and StaticFindObject(tables[class])
  return valid(t) and t:FindRow(name) or nil
end
local function limitOf(item)
  local ok, n = pcall(function() return rowOf("ItemableTable", rowOf("ItemsStaticTable", item).Itemable.RowName:ToString()).MaxStack end)
  return ok and type(n) == "number" and n > 0 and n or nil
end
-- What the recipe asks for: of each item, and the largest "any wood" kind of request (which is checked for every item).
local function orderOf(recipe, times)
  local items, any, row = {}, 0, rowOf("ProcessorRecipesTable", recipe)
  if not row then return items, math.huge end
  row.Inputs:ForEach(function(_, e) local i = e:get(); items[i.Element.RowName:ToString()] = i.Count * times end)
  row.QueryInputs:ForEach(function(_, e) any = math.max(any, e:get().Count * times) end)
  return items, any
end
local function riskyStack(inv, items, any)
  local bad = nil
  inv.Slots.Slots:ForEach(function(_, e)
    if bad then return end
    local data = e:get().ItemData
    local item = data.ItemStaticData.RowName:ToString()
    local wants = math.max(items[item] or 0, any)
    if item == "None" or wants <= 1 then return end
    local limit = limitOf(item)
    if not limit or wants <= limit then return end
    data.ItemDynamicData:ForEach(function(_, p)
      local prop = p:get()
      if prop.PropertyType == STACK and prop.Value > limit then bad = item end
    end)
  end)
  return bad
end

---------------------------------------------------------------- hooks
local function add(param, list)
  local extras = param:get()
  local n = #extras
  for i, b in ipairs(list) do extras[n + i] = b.inv end
end

local function hook(name, position)
  local ok, err = pcall(RegisterHook, "/Script/Icarus.ProcessingComponent:" .. name, function(context, ...)
    local fine, e = pcall(function(...) add(select(position, ...), chestsNear(context:get():GetOwner())) end, ...)
    if not fine then logOnce("error in " .. name .. ": " .. tostring(e)) end
  end)
  if not ok then log("could not hook " .. name .. ": " .. tostring(err)) end
  return ok
end

local function hookOrder()
  return pcall(RegisterHook, "/Script/Icarus.ProcessingComponent:OnServer_AddProcessingRecipe", function(context, recipe, times, extras, player)
    local fine, e = pcall(function()
      if not valid(player:get()) then return end          -- only orders made by a player
      local use, items, any = {}, orderOf(recipe:get().RowName:ToString(), times:get())
      for _, b in ipairs(chestsNear(context:get():GetOwner())) do
        local bad = riskyStack(b.inv, items, any)
        if bad then log("chest left out of this order: a stack of " .. bad .. " is above the limit. Split the stack.") else use[#use + 1] = b end
      end
      add(extras, use)
    end)
    if not fine then logOnce("error in the order: " .. tostring(e)) end
  end)
end

---------------------------------------------------------------- repairs
local LENT = { "VisionSlot", "UpgradeSlots", "Suit" }                    -- slots of the player that never hold materials
-- What the game asks for to repair this item, no matter how worn it is.
local function costOf(item)
  local ok, name, amount = pcall(function()
    local list = rowOf("DurableTable", rowOf("ItemsStaticTable", item).Durable.RowName:ToString()).ItemsForRepair
    if #list ~= 1 then return nil end                                    -- every item of the game uses a single material
    return list[1].Item.RowName:ToString(), list[1].Amount
  end)
  if ok and name and amount > 0 then return name, amount end
end
local function handle(item) return { RowName = FName(item), DataTableName = FName("D_ItemsStatic") } end
local function ownedBy(player, item)
  local n, comp = 0, player:GetComponentByClass(inventoryClass)
  comp.Inventories:ForEach(function(_, v) local inv = v:get(); if valid(inv) then n = n + inv:FindItemCountByType(handle(item), false) end end)
  return n, comp
end
local function repairsAllowed(player)
  if not valid(player) then return false end
  if not valid(inventoryClass) then inventoryClass = StaticFindObject("/Script/Icarus.InventoryComponent") end
  local reach, _, yes = rules(player)
  return reach ~= nil and yes
end

local lent = nil                                                         -- what has to go back to its place
local function giveBack()
  local l = lent; lent = nil
  if l then l.comp.Inventories:ForEach(function(_, v) local old = l.old[v:get():GetAddress()]; if old then v:set(old) end end) end
end
local function lend(_, source, slot, target)
  if lent then return end                                                -- one repair inside another
  local player, from = target:get(), source:get()
  if not repairsAllowed(player) or not valid(from) then return end
  local at = slot:get() + 1
  if at < 1 or at > #from.Slots.Slots then return end
  local item, amount = costOf(from.Slots.Slots[at].ItemData.ItemStaticData.RowName:ToString())
  if not item then return end
  local have, comp = ownedBy(player, item)
  if have >= amount then return end                                      -- the backpack is enough
  local use = {}
  for _, b in ipairs(chestsNear(player)) do
    if have >= amount or #use == #LENT then break end
    local n = b.inv:FindItemCountByType(handle(item), false)
    if n > 0 then use[#use + 1] = b.inv; have = have + n end
  end
  if have < amount then return end
  local l = { comp = comp, old = {} }
  lent = l
  comp.Inventories:ForEach(function(_, v)
    local inv = v:get()
    if #use == 0 or not valid(inv) or inv:GetAddress() == from:GetAddress() then return end
    local name = inv.InventoryInfoRowHandle.RowName:ToString()
    for _, s in ipairs(LENT) do
      if s == name then local chest = table.remove(use, 1); l.old[chest:GetAddress()] = inv; v:set(chest); return end
    end
  end)
end

-- The repair bench makes its own list of what can be repaired. Items that the chests can pay for are marked there.
local CAN, MISSING = 0, 1                                                -- ECanRepair
local function markBench(_, list)
  local items, player = list:get(), nil
  for _, c in ipairs(FindAllOf("PlayerController") or {}) do if valid(c) and c:IsLocalController() then player = c.Pawn end end
  if #items == 0 or not repairsAllowed(player) then return end
  local left, paid = {}, {}
  local function stock(item)
    if not left[item] then
      left[item] = ownedBy(player, item)
      for _, b in ipairs(chestsNear(player)) do left[item] = left[item] + b.inv:FindItemCountByType(handle(item), false) end
    end
    return left[item]
  end
  for _, status in ipairs({ CAN, MISSING }) do
    for i = 1, #items do
      if items[i].Status == status then
        local item, amount = costOf(items[i].Item.ItemStaticData.RowName:ToString())
        if item and (status == CAN or stock(item) >= amount) then left[item] = stock(item) - amount; if status == MISSING then paid[#paid + 1] = i end end
      end
    end
  end
  for _, i in ipairs(paid) do items[i].Status = CAN end
end

local function hookRepairs()
  local function safe(f, name) return function(...) local fine, e = pcall(f, ...); if not fine then logOnce("error in " .. name .. ": " .. tostring(e)) end end end
  for _, name in ipairs({ "RepairItem", "CanRepairItem" }) do
    local ok, err = pcall(RegisterHook, "/Script/Icarus.ItemManipulationComponent:" .. name, safe(lend, name), safe(giveBack, name))
    if not ok then log("repairs do not use the chests: " .. tostring(err)); return end
  end
  local ok, err = pcall(RegisterHook, "/Script/Icarus.RepairFunctionLibrary:SortAndTagRepairableItems", function() end, safe(markBench, "the repair bench"))
  if not ok then log("the repair bench does not use the chests: " .. tostring(err)) end
end

-- The order goes first: without it, the other hooks would show recipes as craftable when they are not.
local ok, err = hookOrder()
if not ok then log("this game version is not supported, mod is off: " .. tostring(err)); return end
for _, g in ipairs({ { "CanSatisfyRecipeInput", 3 }, { "CanSatisfyRecipeQueryInput", 3 }, { "CanQueueItem", 2 },
  { "GetMaxCraftableStack", 2 }, { "HasSufficientResource", 4 }, { "GetResourceRecipeValidity", 3 } }) do hook(g[1], g[2]) end
hookRepairs()
-- Without these two the mod still works, but only for who plays alone or hosts the game.
local heard, why = pcall(RegisterHook, "/Script/Engine.PlayerController:ClientMessage", function(...)
  local fine, e = pcall(hearServer, ...); if not fine then logOnce("error in the server message: " .. tostring(e)) end
end)
if not heard then log("could not listen to the server: " .. tostring(why)) end
LoopInGameThreadWithDelay(EVERY * 1000, function()
  local fine, e = pcall(tellPlayers); if not fine then logOnce("error when telling the players: " .. tostring(e)) end
end)
log(string.format("on: range %g m, fridges %s, repairs %s", range, fridges and "yes" or "no", repairs and "yes" or "no"))
