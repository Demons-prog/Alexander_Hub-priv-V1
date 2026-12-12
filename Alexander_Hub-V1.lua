--==================================================
-- ALEXANDER HUB PRIV (ELERIUM)
-- UI: Elerium v2 | Créditos: Alexander
--==================================================

local env = (getgenv and getgenv()) or _G
if env.AlexanderHubDestroy then pcall(env.AlexanderHubDestroy) end -- evita cargas duplicadas

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local VU = game:GetService("VirtualUser")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local TeleportService = game:GetService("TeleportService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer

-- === WHITELIST ===
local MUSCLE_LEGENDS_PLACE_ID = 3623096087
local Whitelist = { UserIds = { 11726368616, 11564446057 } } -- UserIds autorizados, separados por coma

if game.PlaceId ~= MUSCLE_LEGENDS_PLACE_ID then
    return warn("[Hub] Solo funciona en Muscle Legends.")
end

local isWhitelisted = false
for _, id in ipairs(Whitelist.UserIds) do
    if player.UserId == id then
        isWhitelisted = true
        break
    end
end
if not isWhitelisted then
    return warn("[Hub] No autorizado.")
end

-- === ESTADO ===
local State = {
    Alive = true,
    AutoRepFarm = false, FastRep = false, UltraFastRep = false,
    AutoSell = { Enabled = false, SelectedPets = {}, KeepOnePerType = false },
    AutoEvo = { Enabled = false, SelectedPets = {}, KeepOneBase = false },
    AutoFarmBoss = false,
    BossSelection = { Boss1 = true, Boss2 = true, Boss3 = true, Boss4 = true, Boss5 = true, RainbowBoss = true },
    AutoFarmingNormal = false, AutoFarmingRebirth = false, FastRebirth = false,
    AutoKill = false, AutoWhitelistFriends = true,
    AutoKillWhitelist = {}, -- por UserId
    KillTarget = nil, KillTargetEnabled = false,
    AutoSpinWheel = false, AntiAFK = true,
    Noclip = false, InfJump = false,
    AutoEquipWeight = false, ReequipWeightAfterRebirth = true,
    WalkSpeed = nil, JumpPower = nil, LowGraphics = false,
}

local Connections = {}
local function Track(c) table.insert(Connections, c); return c end

-- === CARGAR ELERIUM ===
local library
for _, url in ipairs({
    "https://raw.githubusercontent.com/memejames/elerium-v2-ui-library/main/Library",
    "https://raw.githubusercontent.com/memejames/elerium-v2-ui-library//main/Library",
}) do
    local ok, lib = pcall(function() return loadstring(game:HttpGet(url, true))() end)
    if ok and lib then library = lib; break end
end
if not library then
    return warn("[Hub] No se pudo cargar Elerium.")
end

local function Notify(titulo, texto)
    pcall(function()
        StarterGui:SetCore("SendNotification", { Title = titulo, Text = texto, Duration = 4 })
    end)
end

-- === UTILIDADES ===
local function GetCharacter() return player.Character end
local function GetHRP() local c = GetCharacter(); return c and c:FindFirstChild("HumanoidRootPart") end
local function GetHum() local c = GetCharacter(); return c and c:FindFirstChildOfClass("Humanoid") end

local function GetStats()
    local ls = player:FindFirstChild("leaderstats")
    local s = ls and ls:FindFirstChild("Strength")
    local r = ls and ls:FindFirstChild("Rebirths")
    return { Str = s and tonumber(s.Value) or 0, Reb = r and tonumber(r.Value) or 0 }
end
local function GetRequiredStrength() return math.floor(5000 + 2500 * GetStats().Reb) end

local function FirePunch()
    local ev = player:FindFirstChild("muscleEvent")
    if ev then pcall(function() ev:FireServer("punch", "leftHand"); ev:FireServer("punch", "rightHand") end) end
end
local function FireRep(n)
    local ev = player:FindFirstChild("muscleEvent")
    if ev then for _ = 1, n or 1 do pcall(function() ev:FireServer("rep") end) end end
end

local function EquipWeightOnce()
    local bp = player:FindFirstChild("Backpack")
    local char = GetCharacter()
    if not bp or not char then return end
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and string.find(string.lower(t.Name), "weight") then
            t.Parent = char
        end
    end
end

-- Convierte "a, b, c" en un set { ["a"]=true, ["b"]=true, ["c"]=true } (minúsculas)
local function ParseNames(text)
    local set = {}
    for name in string.gmatch(text or "", "[^,]+") do
        local clean = string.lower((name:gsub("^%s+", ""):gsub("%s+$", "")))
        if clean ~= "" then set[clean] = true end
    end
    return set
end

-- === AUTO REP ===
local repThread = nil
local function StopAutoRep()
    State.AutoRepFarm = false
    if repThread then
        pcall(task.cancel, repThread)
        repThread = nil
    end
end

local function StartAutoRep()
    if repThread then pcall(task.cancel, repThread); repThread = nil end
    State.AutoRepFarm = true
    repThread = task.spawn(function()
        local lag = false
        while State.Alive and State.AutoRepFarm do
            local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
            ping = (ok and ping) or 999
            if ping > 500 then lag = true elseif ping <= 250 then lag = false end
            if not lag then
                if State.UltraFastRep then FireRep(100); task.wait(0.01)
                elseif State.FastRep then FireRep(100); task.wait(0.05)
                else FireRep(55); task.wait(0.05) end
            else
                task.wait(0.1)
            end
        end
        repThread = nil
    end)
end

-- === PETS ===
local function GetAllPets()
    local out = {}
    local f = player:FindFirstChild("petsFolder")
    if not f then return out end
    for _, s in ipairs(f:GetChildren()) do
        if not string.find(string.lower(s.Name), "aura") then
            if s:IsA("Folder") then
                for _, p in ipairs(s:GetChildren()) do table.insert(out, p) end
            else
                table.insert(out, s)
            end
        end
    end
    return out
end

local function IsPetEquipped(pet)
    local eq = player:FindFirstChild("equippedPets")
    if not eq then return false end
    for _, h in ipairs(eq:GetChildren()) do
        if h == pet then return true end
        for _, d in ipairs(h:GetDescendants()) do
            if d:IsA("ObjectValue") and d.Value == pet then return true end
        end
    end
    return false
end

local function FindRemoteIn(folder, names)
    if not folder then return nil end
    for _, n in ipairs(names) do
        local o = folder:FindFirstChild(n)
        if o and (o:IsA("RemoteEvent") or o:IsA("RemoteFunction")) then return o end
    end
    return nil
end

local function CallRemote(remote, action, arg)
    return pcall(function()
        if remote:IsA("RemoteFunction") then remote:InvokeServer(action, arg)
        else remote:FireServer(action, arg) end
    end)
end

local function FindSellRemote()
    return FindRemoteIn(RS:FindFirstChild("rEvents"), {"sellPetEvent","sellPetRemote","sellPet","sellPetsEvent","sellPetFunction"})
end
local function FindEvoRemote()
    return FindRemoteIn(RS:FindFirstChild("rEvents"), {"evolvePetEvent","evolvePetRemote","evoPetEvent","evoPetRemote","petEvolutionEvent"})
end
local function FindEquipRemote()
    return FindRemoteIn(RS:FindFirstChild("rEvents"), {"equipPetEvent","equipPetRemote","equipPet","EquipPet","equipPetsEvent"})
        or FindRemoteIn(RS:FindFirstChild("Remotes"), {"EquipPet","equipPet","EquipPetEvent"})
end

local function StartAutoSell()
    if State.AutoSell.Enabled then return end
    State.AutoSell.Enabled = true
    task.spawn(function()
        local remote = FindSellRemote()
        if not remote then
            State.AutoSell.Enabled = false
            return Notify("Auto Sell", "Remote de venta no encontrado.")
        end
        while State.Alive and State.AutoSell.Enabled do
            local groups = {}
            for _, p in ipairs(GetAllPets()) do
                if State.AutoSell.SelectedPets[string.lower(p.Name)] and not IsPetEquipped(p) then
                    groups[p.Name] = groups[p.Name] or {}
                    table.insert(groups[p.Name], p)
                end
            end
            for _, list in pairs(groups) do
                local limit = State.AutoSell.KeepOnePerType and (#list - 1) or #list
                for i = 1, math.max(0, limit) do
                    if not State.AutoSell.Enabled then break end
                    if list[i] and list[i].Parent then CallRemote(remote, "sellPet", list[i]) end
                    task.wait(0.03)
                end
            end
            task.wait(0.3)
        end
    end)
end

local function StartAutoEvo()
    if State.AutoEvo.Enabled then return end
    State.AutoEvo.Enabled = true
    task.spawn(function()
        local remote = FindEvoRemote()
        if not remote then
            State.AutoEvo.Enabled = false
            return Notify("Auto Evo", "Remote de evolución no encontrado.")
        end
        while State.Alive and State.AutoEvo.Enabled do
            local groups = {}
            for _, p in ipairs(GetAllPets()) do
                if State.AutoEvo.SelectedPets[string.lower(p.Name)] then
                    groups[p.Name] = groups[p.Name] or {}
                    table.insert(groups[p.Name], p)
                end
            end
            for _, list in pairs(groups) do
                local keep = State.AutoEvo.KeepOneBase and 1 or 0
                for i = 1, #list - keep do
                    if not State.AutoEvo.Enabled then break end
                    if list[i] and list[i].Parent then CallRemote(remote, "evolvePet", list[i]) end
                    task.wait(0.08)
                end
            end
            task.wait(0.5)
        end
    end)
end

local function EquipPetsByName(names, count)
    local folder = player:FindFirstChild("petsFolder")
    local eq = FindEquipRemote()
    if not folder or not eq then return end
    local n = 0
    for _, want in ipairs(names) do
        for _, sub in ipairs(folder:GetChildren()) do
            if sub:IsA("Folder") then
                for _, pet in ipairs(sub:GetChildren()) do
                    if pet.Name == want then
                        CallRemote(eq, "equipPet", pet)
                        n = n + 1
                        if n >= count then return end
                    end
                end
            elseif sub.Name == want then
                CallRemote(eq, "equipPet", sub)
                n = n + 1
                if n >= count then return end
            end
        end
    end
end

-- === CHAOS PACK ===
local CHAOS_HEALTH = { "Mighty Monster" }
local CHAOS_DAMAGE = { "Wild Wizard" }

local function EquipChaosPack(tipo)
    if tipo == "vida" then EquipPetsByName(CHAOS_HEALTH, 12)
    elseif tipo == "dano" then EquipPetsByName(CHAOS_DAMAGE, 12) end
end

-- === BOSSES ===
local BOSS_DISPLAY = { Boss1 = "Common", Boss2 = "Rare", Boss3 = "Epic", Boss4 = "Legendary", Boss5 = "Mythical", RainbowBoss = "Rainbow" }
local ChestSeen = setmetatable({}, { __mode = "k" })

local function MakeHitbox(boss)
    if not boss then return nil end
    local e = boss:FindFirstChild("Hitbox")
    if e and e:IsA("BasePart") then return e end
    local base = boss:FindFirstChild("BossDamageHitbox", true) or boss:FindFirstChild("HumanoidRootPart", true) or boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart")
    if not base then return nil end
    local hb = Instance.new("Part")
    hb.Name = "Hitbox"; hb.Size = Vector3.new(12, 12, 12); hb.Transparency = 1
    hb.CanCollide = false; hb.CanTouch = true; hb.Massless = true; hb.Anchored = false
    hb.CFrame = base.CFrame
    local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = hb; w.Parent = hb
    hb.Parent = boss
    return hb
end

local function GetBossList()
    local list, seen = {}, {}
    local function add(c)
        if not seen[c] and State.BossSelection[c.Name] then
            seen[c] = true
            table.insert(list, c)
        end
    end
    local ev = Workspace:FindFirstChild("Events")
    local arena = ev and ev:FindFirstChild("BossArena")
    if arena then
        for _, c in ipairs(arena:GetChildren()) do
            if c:IsA("Model") then add(c) end
        end
    end
    for _, c in ipairs(CollectionService:GetTagged("BossEventBoss")) do add(c) end
    return list
end

local function GetBossHealth(boss)
    local s = boss:FindFirstChild("stats")
    local hp = s and s:FindFirstChild("Health")
    if hp and hp:IsA("ValueBase") and type(hp.Value) == "number" then return hp.Value end
    local hum = boss:FindFirstChildOfClass("Humanoid")
    if hum then return hum.Health end
    return nil
end

local function AttackTarget(target, hitbox)
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end
    local bp = player:FindFirstChild("Backpack")
    local punch = char:FindFirstChild("Punch") or (bp and bp:FindFirstChild("Punch"))
    if punch and bp and punch.Parent == bp then hum:EquipTool(punch) end
    local head = target:FindFirstChild("Head", true)
    local pos = head and head.Position or (hitbox.Position + Vector3.new(0, hitbox.Size.Y * 0.35, 0))
    hrp.CFrame = CFrame.lookAt(pos + Vector3.new(0, 8, 0), pos)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    local lh, rh = char:FindFirstChild("LeftHand"), char:FindFirstChild("RightHand")
    if lh and rh and type(firetouchinterest) == "function" then
        pcall(function()
            firetouchinterest(hitbox, rh, 0); firetouchinterest(hitbox, rh, 1)
            firetouchinterest(hitbox, lh, 0); firetouchinterest(hitbox, lh, 1)
        end)
    end
    FirePunch()
    if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
end

local function ClaimChest(boss, prompt, part)
    ChestSeen[boss] = true
    task.wait(0.3)
    local hrp = GetHRP()
    if hrp and part.Parent then
        pcall(function()
            hrp.CFrame = CFrame.lookAt(part.Position + Vector3.new(0, 3, 4), part.Position)
            hrp.AssemblyLinearVelocity = Vector3.zero
        end)
    end
    task.wait(0.2)
    for _ = 1, 6 do
        if not State.AutoFarmBoss or not boss.Parent then break end
        local ok = false
        if prompt and prompt.Parent and type(fireproximityprompt) == "function" then
            ok = pcall(fireproximityprompt, prompt)
        end
        if not ok then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                task.wait(0.1)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
            end)
        end
        task.wait(0.5)
    end
end

local function FindChest()
    for _, c in ipairs(CollectionService:GetTagged("BossEventChest")) do
        if c:IsDescendantOf(Workspace) and not ChestSeen[c] then
            local p = c:FindFirstChild("bossChestPrompt", true)
            local part = p and p.Parent or c:FindFirstChildWhichIsA("BasePart", true)
            if part and part:IsA("BasePart") then return c, p, part end
        end
    end
    return nil
end

local bossRunning = false
local function StartBossFarm()
    if bossRunning then return end
    bossRunning = true
    task.spawn(function()
        while State.Alive and State.AutoFarmBoss do
            pcall(function()
                local chest, prompt, part = FindChest()
                if chest and part then ClaimChest(chest, prompt, part); return end
                local hrp = GetHRP()
                local best, bestD = nil, math.huge
                for _, b in ipairs(GetBossList()) do
                    local hp = GetBossHealth(b)
                    if hp == nil or hp > 0 then
                        local base = b:FindFirstChild("BossDamageHitbox", true) or b.PrimaryPart or b:FindFirstChildWhichIsA("BasePart", true)
                        local d = (hrp and base) and (hrp.Position - base.Position).Magnitude or 0
                        if d < bestD then best = b; bestD = d end
                    end
                end
                if not best then return end
                local hb = best:FindFirstChild("BossDamageHitbox", true)
                if not (hb and hb:IsA("BasePart")) then hb = MakeHitbox(best) end
                if hb then AttackTarget(best, hb) end
            end)
            task.wait(0.02)
        end
        bossRunning = false
    end)
end

-- === REBIRTH ===
local REBIRTH_PACK_PETS = {"Swift Samurai","Omega Overlord","Mythic Boss Pet","Legendary Boss Pet","Rainbow Boss Pet","Zeus Spark","Epic Boss Pet"}
local rebirthRunning = {}

local function DoRebirthLoop(flagKey, usePacks, fast)
    if rebirthRunning[flagKey] then return end
    rebirthRunning[flagKey] = true
    task.spawn(function()
        while State.Alive and State[flagKey] do
            if usePacks then pcall(EquipPetsByName, REBIRTH_PACK_PETS, 12) end
            task.wait(fast and 0.1 or 0.5)
            local need = GetRequiredStrength()
            while State.Alive and GetStats().Str < need and State[flagKey] do
                FireRep(fast and 100 or 31)
                task.wait(fast and 0.01 or 0.05)
            end
            if not (State.Alive and State[flagKey]) then break end

            local before = GetStats().Reb
            local rEvents = RS:FindFirstChild("rEvents")
            local rr = rEvents and rEvents:FindFirstChild("rebirthRemote")
            if not rr then
                Notify("Rebirth", "rebirthRemote no encontrado.")
                State[flagKey] = false
                break
            end

            local attempts = 0
            repeat
                pcall(function()
                    if rr:IsA("RemoteFunction") then rr:InvokeServer("rebirthRequest")
                    else rr:FireServer("rebirthRequest") end
                end)
                task.wait(fast and 0.1 or 0.3)
                attempts = attempts + 1
            until GetStats().Reb > before or not State[flagKey] or attempts > 20

            if State.ReequipWeightAfterRebirth then
                task.wait(0.5)
                pcall(EquipWeightOnce)
            end
            task.wait(fast and 0.3 or 1)
        end
        rebirthRunning[flagKey] = nil
    end)
end

-- === JUGADORES / KILL ===
local function IsFriend(plr)
    local ok, r = pcall(function() return player:IsFriendsWith(plr.UserId) end)
    return ok and r
end

local function AddFriendsToWhitelist()
    local n = 0
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player and IsFriend(plr) and not State.AutoKillWhitelist[plr.UserId] then
            State.AutoKillWhitelist[plr.UserId] = true
            n = n + 1
        end
    end
    return n
end

Track(Players.PlayerAdded:Connect(function(plr)
    if State.AutoWhitelistFriends and IsFriend(plr) then
        State.AutoKillWhitelist[plr.UserId] = true
    end
end))

local function FindPlayerByName(txt)
    if not txt or txt == "" then return nil end
    local exact = Players:FindFirstChild(txt)
    if exact then return exact end
    local low = string.lower(txt)
    for _, p in ipairs(Players:GetPlayers()) do
        if string.sub(string.lower(p.Name), 1, #low) == low or string.sub(string.lower(p.DisplayName), 1, #low) == low then
            return p
        end
    end
    return nil
end

local function HitPlayer(plr)
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp or not plr or not plr.Character then return false end
    local tchar = plr.Character
        local thrp = tchar:FindFirstChild("HumanoidRootPart")
    local hum = tchar:FindFirstChildOfClass("Humanoid")
    if not (thrp and hum and hum.Health > 0) then return false end
    if tchar:FindFirstChildOfClass("ForceField") then return false end -- zona segura
    hrp.CFrame = thrp.CFrame * CFrame.new(0, 0, 2)
    task.wait(0.05)
    if hum.Health > 0 then
        FirePunch()
        local bp = player:FindFirstChild("Backpack")
        local punch = char:FindFirstChild("Punch") or (bp and bp:FindFirstChild("Punch"))
        if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
    end
    return true
end

-- === UI (Elerium) ===
local window = library:AddWindow("Alexander Hub Priv", {
    main_color = Color3.fromRGB(170, 20, 20),
    min_size = Vector2.new(520, 430),
    can_resize = true,
})

local function Switch(tab, titulo, default, cb)
    local sw = tab:AddSwitch(titulo, cb)
    if default then
        pcall(function() sw:Set(true) end) -- marca el interruptor en la interfaz
        pcall(cb, true)                    -- y aplica el estado por si Set no dispara el callback
    end
    return sw
end

-- 1. FARM (Reps)
local TabFarm = window:AddTab("Farm")
TabFarm:AddLabel("— REPS —")
local repDD = TabFarm:AddDropdown("Velocidad de Reps", function(o)
    State.FastRep = (o == "Fast Rep (100 r/s)")
    State.UltraFastRep = (o == "Ultra Fast (1000 r/s)")
end)
-- La lista queda seleccionada en la última opción agregada, así que se agrega Normal al final
for _, o in ipairs({ "Ultra Fast (1000 r/s)", "Fast Rep (100 r/s)", "Normal (55 r/s)" }) do
    pcall(function() repDD:Add(o) end)
end
pcall(function() repDD:Set("Normal (55 r/s)") end)
State.FastRep = false
State.UltraFastRep = false
TabFarm:AddSwitch("Auto Rep Farm", function(e)
    if e then StartAutoRep() else StopAutoRep() end
end)
TabFarm:AddSwitch("Auto Equipar Pesa", function(e)
    local wasOn = State.AutoEquipWeight
    State.AutoEquipWeight = e
    if e and not wasOn then
        task.spawn(function()
            while State.Alive and State.AutoEquipWeight do
                pcall(EquipWeightOnce)
                task.wait(1)
            end
        end)
    end
end)
Switch(TabFarm, "Reequipar pesa al renacer", true, function(e) State.ReequipWeightAfterRebirth = e end)

-- 2. REBIRTHS
local TabReb = window:AddTab("Rebirths")
TabReb:AddLabel("— Un modo a la vez —")
local rebToggles = {}
local function RebirthSwitch(titulo, key, packs, fast)
    rebToggles[key] = TabReb:AddSwitch(titulo, function(e)
        State[key] = e
        if e then
            for k, other in pairs(rebToggles) do
                if k ~= key and State[k] then
                    State[k] = false
                    pcall(function() other:Set(false) end)
                end
            end
            DoRebirthLoop(key, packs, fast)
        end
    end)
end
RebirthSwitch("Auto Rebirth Normal", "AutoFarmingNormal", false, false)
RebirthSwitch("Auto Rebirth Packs", "AutoFarmingRebirth", true, false)
RebirthSwitch("Fast Rebirth", "FastRebirth", true, true)

-- 3. BOSSES
local TabBoss = window:AddTab("Bosses")
TabBoss:AddSwitch("Auto Farm Boss Arena", function(e)
    State.AutoFarmBoss = e
    if e then StartBossFarm() end
end)
TabBoss:AddLabel("— Bosses a farmear —")
for _, boss in ipairs({ "Boss1", "Boss2", "Boss3", "Boss4", "Boss5", "RainbowBoss" }) do
    Switch(TabBoss, "Farmear " .. (BOSS_DISPLAY[boss] or boss), true, function(e) State.BossSelection[boss] = e end)
end

-- 4. PETS
local TabPets = window:AddTab("Pets")
TabPets:AddLabel("— Nombres separados por coma —")
TabPets:AddTextBox("Pets a vender", function(t) State.AutoSell.SelectedPets = ParseNames(t) end)
Switch(TabPets, "Conservar 1 por tipo (vender)", false, function(e) State.AutoSell.KeepOnePerType = e end)
TabPets:AddSwitch("Auto Sell", function(e)
    if e then StartAutoSell() else State.AutoSell.Enabled = false end
end)
TabPets:AddTextBox("Pets a evolucionar", function(t) State.AutoEvo.SelectedPets = ParseNames(t) end)
Switch(TabPets, "Conservar 1 base (evo)", false, function(e) State.AutoEvo.KeepOneBase = e end)
TabPets:AddSwitch("Auto Evo", function(e)
    if e then StartAutoEvo() else State.AutoEvo.Enabled = false end
end)
TabPets:AddLabel("— Chaos Pack —")
TabPets:AddButton("Equipar pack Vida", function() pcall(EquipChaosPack, "vida") end)
TabPets:AddButton("Equipar pack Daño", function() pcall(EquipChaosPack, "dano") end)

-- 5. JUGADORES
local TabPly = window:AddTab("Jugadores")
Switch(TabPly, "Auto whitelist de amigos", true, function(e)
    State.AutoWhitelistFriends = e
    if e then AddFriendsToWhitelist() end
end)
TabPly:AddSwitch("Auto Kill (todos menos whitelist)", function(e) State.AutoKill = e end)
TabPly:AddTextBox("Jugador objetivo", function(t) State.KillTarget = t end)
TabPly:AddSwitch("Kill al objetivo", function(e) State.KillTargetEnabled = e end)

-- 6. MISC
local TabMisc = window:AddTab("Misc")
TabMisc:AddSwitch("Noclip", function(e) State.Noclip = e end)
TabMisc:AddSwitch("Salto infinito", function(e) State.InfJump = e end)
Switch(TabMisc, "Anti AFK", true, function(e) State.AntiAFK = e end)
TabMisc:AddSwitch("Auto Spin Wheel", function(e) State.AutoSpinWheel = e end)
TabMisc:AddTextBox("WalkSpeed", function(t)
    local n = tonumber(t)
    State.WalkSpeed = n
    local h = GetHum()
    if n and h then h.WalkSpeed = n end
end)
TabMisc:AddTextBox("JumpPower", function(t)
    local n = tonumber(t)
    State.JumpPower = n
    local h = GetHum()
    if n and h then h.UseJumpPower = true; h.JumpPower = n end
end)

-- 7. AJUSTES
local TabSet = window:AddTab("Ajustes")
TabSet:AddSwitch("Modo bajos gráficos", function(e)
    State.LowGraphics = e
    pcall(function()
        Lighting.GlobalShadows = not e
        settings().Rendering.QualityLevel = e and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
    end)
end)
TabSet:AddButton("Reconectar al servidor", function()
    pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
end)

local function RemoveGui()
    pcall(function()
        local parents = { game:GetService("CoreGui") }
        if gethui then table.insert(parents, gethui()) end
        for _, parent in ipairs(parents) do
            local g = parent and parent:FindFirstChild("imgui")
            if g then g:Destroy() end
        end
    end)
end

local function Destroy()
    State.Alive = false
    for k, v in pairs(State) do
        if type(v) == "boolean" and k ~= "Alive" then State[k] = false end
    end
    State.AutoSell.Enabled = false
    State.AutoEvo.Enabled = false
    StopAutoRep()
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
    RemoveGui()
    env.AlexanderHubDestroy = nil
end
env.AlexanderHubDestroy = Destroy
TabSet:AddButton("Cerrar y detener todo", Destroy)

TabFarm:Show()

-- === CONEXIONES ===
Track(RunService.Stepped:Connect(function()
    local char = GetCharacter()
    if State.Noclip and char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end
end))
Track(UIS.JumpRequest:Connect(function()
    local h = GetHum()
    if State.InfJump and h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end))
Track(player.Idled:Connect(function()
    if State.AntiAFK then VU:CaptureController(); VU:ClickButton2(Vector2.new()) end
end))
Track(player.CharacterAdded:Connect(function(char)
    local hum = char:WaitForChild("Humanoid", 10)
    if not hum then return end
    if State.WalkSpeed then hum.WalkSpeed = State.WalkSpeed end
    if State.JumpPower then hum.UseJumpPower = true; hum.JumpPower = State.JumpPower end
end))

-- === AUTO KILL + TARGET KILL ===
task.spawn(function()
    while State.Alive do
        if State.AutoKill or State.KillTargetEnabled then
            pcall(function()
                if not GetHRP() then return end
                if State.KillTargetEnabled and State.KillTarget then
                    local tp = FindPlayerByName(State.KillTarget)
                    if tp and tp ~= player and HitPlayer(tp) then return end
                end
                if State.AutoKill then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= player and not State.AutoKillWhitelist[plr.UserId] then
                            if HitPlayer(plr) then break end
                        end
                    end
                end
            end)
        end
        task.wait(0.1)
    end
end)

-- === AUTO SPIN WHEEL ===
task.spawn(function()
    while State.Alive do
        if State.AutoSpinWheel then
            pcall(function()
                local r = RS:FindFirstChild("rEvents")
                local rf = r and r:FindFirstChild("openFortuneWheelRemote")
                if rf then rf:InvokeServer("openFortuneWheel") end
            end)
        end
        task.wait(0.5)
    end
end)

-- Amigos que ya estaban en el servidor
if State.AutoWhitelistFriends then AddFriendsToWhitelist() end

Notify("Alexander Hub Priv", "Cargado correctamente. Créditos: Alexander.")
print("[Hub Priv] Cargado correctamente. Créditos: Alexander.")
