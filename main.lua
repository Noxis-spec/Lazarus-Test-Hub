--[[
    Lazarus Test Hub (Rayfield Edition)
    Based on Open Source V3.5
    
    Features:
    - Anti-Cheat Bypass
    - Weapon Mods (Rapid Fire, No Spread, etc.)
    - Instant Kill All Zombies
    - ESP (Zombies, Names, Health, Distance)
    - Speed Hack, Jump Hack, Noclip
    - Custom Keybinds
]]

if not game:IsLoaded() then game.Loaded:Wait() end

-- ==========================================
-- 1. LOAD RAYFIELD
-- ==========================================
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- ==========================================
-- 2. CONFIG & SERVICES
-- ==========================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local Config = {
    WeaponModsEnabled = false, InfiniteAmmo = false, AlwaysAuto = false,
    NoRecoil = false, NoSpread = false, NoSway = false, InstantReload = false,
    InfPenetration = false, RapidFire = false, RapidFireVal = 0.08,
    DamageMode = "Normal", CustomDamageVal = 100,
    EspEnabled = false, EspBoxes = true, EspNames = false, EspHealth = false, EspDistance = false,
    EspColor = Color3.fromRGB(255, 60, 60),
    KillAllActive = false, AutoKillDelay = 0.2,
    SpeedHackEnabled = false, WalkSpeedValue = 45,
    JumpHackEnabled = false, JumpPowerValue = 70,
    InfJumpEnabled = false, NoclipEnabled = false
}

-- ==========================================
-- 3. CORE LOGIC (BYPASS & HOOKS)
-- ==========================================
local SendData = ReplicatedStorage:WaitForChild("ClientRemotes"):WaitForChild("SendData")
local UpdateDamageKey = ReplicatedStorage:WaitForChild("UpdateDamageKey")

local originalStats = {}
local damageKey = nil
local activeWeaponTable = nil
local ammoUpvalues = {}

local function cacheWeapon(wp)
    if wp:IsA("ModuleScript") and wp.Name:sub(1,6) == "Weapon" then
        local ok, data = pcall(require, wp)
        if ok and data and not originalStats[wp.Name] then
            originalStats[wp.Name] = {
                WeaponName = data.WeaponName or "Beretta M9", Ammo = data.Ammo or 8, StoredAmmo = data.StoredAmmo or 32,
                MagSize = data.MagSize or 8, MaxAmmo = data.MaxAmmo or 32,
                DamageMax = data.Damage and data.Damage.Max or 20, DamageMin = data.Damage and data.Damage.Min or 20,
                FireTime = data.FireTime or 0.1, Semi = (data.Semi ~= nil) and data.Semi or true,
                ReloadTime = data.ReloadTime or 1.8, Penetration = data.Penetration or 1,
                GunKick = data.GunKick or 0.05, Sway = data.Sway or 0.01,
                Spread = data.Spread and {Min = data.Spread.Min or 0, Max = data.Spread.Max or 0, Movement = data.Spread.Movement or 0} or {Min=0,Max=0,Movement=0},
                ViewKick = data.ViewKick and {Pitch = data.ViewKick.Pitch and {Min = data.ViewKick.Pitch.Min or 0, Max = data.ViewKick.Pitch.Max or 0} or {Min=0,Max=0}, Yaw = data.ViewKick.Yaw and {Min = data.ViewKick.Yaw.Min or 0, Max = data.ViewKick.Yaw.Max or 0} or {Min=0,Max=0}} or nil
            }
        end
    end
end

for _, item in ipairs(LocalPlayer.Backpack:GetChildren()) do cacheWeapon(item) end
if LocalPlayer.Character then for _, item in ipairs(LocalPlayer.Character:GetChildren()) do cacheWeapon(item) end end

-- Bypass Hooks
local oldInvokeServer
oldInvokeServer = hookfunction(UpdateDamageKey.InvokeServer, newcclosure(function(self, ...)
    damageKey = ({...})[1]
    return oldInvokeServer(self, ...)
end))

local oldNewIndex
oldNewIndex = hookmetamethod(game, "__newindex", newcclosure(function(self, idx, val)
    if not checkcaller() and self:IsA("Humanoid") then
        if idx == "WalkSpeed" and Config.SpeedHackEnabled then return oldNewIndex(self, idx, Config.WalkSpeedValue)
        elseif idx == "JumpPower" and Config.JumpHackEnabled then return oldNewIndex(self, idx, Config.JumpPowerValue)
        elseif idx == "JumpHeight" and Config.JumpHackEnabled then return oldNewIndex(self, idx, Config.JumpPowerValue / 7.84) end
    end
    return oldNewIndex(self, idx, val)
end))

local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local method = getnamecallmethod()
    local args = {...}
    
    if self == SendData and (method == "FireServer" or method == "fireServer") then
        local eventName = args[1]
        if type(eventName) == "string" then
            if eventName == "AC Tamper" or eventName == "MemCheck" or eventName == "ZombieBox" or eventName == "ESP" then return end
            if eventName:sub(1,1) == "W" then
                local default = originalStats[eventName]
                if default and type(args[2]) == "table" then
                    args[2].WeaponName = default.WeaponName; args[2].Ammo = default.Ammo
                    args[2].StoredAmmo = default.StoredAmmo; args[2].DamageMax = default.DamageMax
                    args[2].DamageMin = default.DamageMin; args[2].FireTime = default.FireTime
                end
                return oldNamecall(self, unpack(args))
            end
        end
    end
    
    if self.Name == "Damage" and (method == "FireServer" or method == "fireServer") then
        local key = args[2]
        if key and type(key) == "number" and key >= 0 and key < 1 then damageKey = key end
    end
    return oldNamecall(self, ...)
end))

local function getDamageKeyFromGC()
    if not getgc then return end
    local getinfo = debug.getinfo or getinfo
    if not getinfo then return end
    for _, f in ipairs(getgc()) do
        if type(f) == "function" then
            local infoOk, info = pcall(getinfo, f)
            if infoOk and info and info.source and info.source:find("WeaponScript") then
                for i = 1, 30 do
                    local ok, name, val = pcall(debug.getupvalue, f, i)
                    if ok and type(val) == "number" and val >= 0 and val < 1 then damageKey = val; return val end
                end
            end
        end
    end
end
getDamageKeyFromGC()

-- Weapon Mod Logic
local function makeAmmoStatic(t)
    local mt = getmetatable(t)
    if mt and mt.__isStaticAmmo then return end
    local oldIndex = mt and mt.__index
    local oldNewIndex = mt and mt.__newindex
    setmetatable(t, {
        __isStaticAmmo = true,
        __index = function(self, key)
            if key == "Ammo" or key == "MagSize" then
                if Config.WeaponModsEnabled and Config.InfiniteAmmo then return 67
                else local default = originalStats[rawget(self, "WeaponName")]; return default and default[key] or 8 end
            end
            if type(oldIndex) == "function" then return oldIndex(self, key) elseif type(oldIndex) == "table" then return oldIndex[key] end
            return rawget(self, key)
        end,
        __newindex = function(self, key, val)
            if key == "Ammo" or key == "MagSize" then
                if Config.WeaponModsEnabled and Config.InfiniteAmmo then return
                else rawset(self, key, val); return end
            end
            if type(oldNewIndex) == "function" then oldNewIndex(self, key, val) elseif type(oldNewIndex) == "table" then oldNewIndex[key] = val else rawset(self, key, val) end
        end
    })
end

local function modifyWeaponTable(t, default)
    if not t or not default then return end
    makeAmmoStatic(t)
    if Config.WeaponModsEnabled then
        if Config.InfiniteAmmo then rawset(t, "Ammo", nil); rawset(t, "MagSize", nil); t.StoredAmmo = 9999; t.MaxAmmo = 9999; t.ReloadTime = 0.02
        else rawset(t, "Ammo", default.Ammo); rawset(t, "MagSize", default.MagSize); t.StoredAmmo = default.StoredAmmo; t.MaxAmmo = default.MaxAmmo; t.ReloadTime = default.ReloadTime end
        if Config.RapidFire then t.FireTime = Config.RapidFireVal else t.FireTime = default.FireTime end
        if Config.AlwaysAuto then t.Semi = false else t.Semi = default.Semi end
        if Config.NoRecoil then if t.ViewKick then t.ViewKick.Pitch = {Min=0,Max=0}; t.ViewKick.Yaw = {Min=0,Max=0} end; t.GunKick = 0
        else if default.ViewKick and t.ViewKick then t.ViewKick.Pitch = {Min=default.ViewKick.Pitch.Min,Max=default.ViewKick.Pitch.Max}; t.ViewKick.Yaw = {Min=default.ViewKick.Yaw.Min,Max=default.ViewKick.Yaw.Max} end; t.GunKick = default.GunKick end
        if Config.NoSpread then if t.Spread then t.Spread.Min = 0; t.Spread.Max = 0; t.Spread.Movement = 0 end
        else if default.Spread and t.Spread then t.Spread.Min = default.Spread.Min; t.Spread.Max = default.Spread.Max; t.Spread.Movement = default.Spread.Movement end end
        if Config.DamageMode == "One-Shot" then t.Damage = {Max=99999, Min=99999}
        elseif Config.DamageMode == "Custom" then t.Damage = {Max=Config.CustomDamageVal, Min=Config.CustomDamageVal}
        else if t.Damage then t.Damage.Max = default.DamageMax; t.Damage.Min = default.DamageMin end end
        if Config.InstantReload then t.ReloadTime = 0.02 else if not Config.InfiniteAmmo then t.ReloadTime = default.ReloadTime end end
        if Config.InfPenetration then t.Penetration = 99 else t.Penetration = default.Penetration end
        if Config.NoSway then t.Sway = 0 else t.Sway = default.Sway end
    else
        t.Ammo = default.Ammo; t.StoredAmmo = default.StoredAmmo; t.MagSize = default.MagSize; t.MaxAmmo = default.MaxAmmo; t.FireTime = default.FireTime; t.Semi = default.Semi
        if default.ViewKick and t.ViewKick then t.ViewKick.Pitch = {Min=default.ViewKick.Pitch.Min,Max=default.ViewKick.Pitch.Max}; t.ViewKick.Yaw = {Min=default.ViewKick.Yaw.Min,Max=default.ViewKick.Yaw.Max} end
        t.GunKick = default.GunKick
        if default.Spread and t.Spread then t.Spread.Min = default.Spread.Min; t.Spread.Max = default.Spread.Max; t.Spread.Movement = default.Spread.Movement end
        if t.Damage then t.Damage.Max = default.DamageMax; t.Damage.Min = default.DamageMin end
        t.ReloadTime = default.ReloadTime; t.Penetration = default.Penetration; t.Sway = default.Sway
    end
end

local function scanAndModifyGC()
    if not getgc then return end
    local getinfo = debug.getinfo or getinfo
    if not getinfo then return end
    local tempAmmoUpvalues = {}
    for _, f in ipairs(getgc()) do
        if type(f) == "function" then
            local infoOk, info = pcall(getinfo, f)
            if infoOk and info and info.source and info.source:find("WeaponScript") then
                for i = 1, 60 do
                    local ok, name, val = pcall(debug.getupvalue, f, i)
                    if not ok or not name then break end
                    if type(val) == "table" and val.WeaponName and (val.FireTime or val.Semi ~= nil) then
                        activeWeaponTable = val
                        local default = originalStats[val.WeaponName]
                        if default then modifyWeaponTable(val, default) end
                    end
                    if name == "Ammo" or name == "MagSize" then table.insert(tempAmmoUpvalues, {func=f, index=i}) end
                    if Config.WeaponModsEnabled then
                        if name == "FireTime" and Config.RapidFire then pcall(debug.setupvalue, f, i, Config.RapidFireVal)
                        elseif name == "Semi" and Config.AlwaysAuto then pcall(debug.setupvalue, f, i, false)
                        elseif name == "ReloadTime" and Config.InstantReload then pcall(debug.setupvalue, f, i, 0.02)
                        elseif name == "Spread" and Config.NoSpread then pcall(debug.setupvalue, f, i, {Min=0,Max=0,Movement=0})
                        elseif name == "Ammo" and Config.InfiniteAmmo then pcall(debug.setupvalue, f, i, 67)
                        elseif name == "MagSize" and Config.InfiniteAmmo then pcall(debug.setupvalue, f, i, 67) end
                    end
                end
            end
        end
    end
    if #tempAmmoUpvalues > 0 then ammoUpvalues = tempAmmoUpvalues end
end

local function updateAllWeapons()
    for _, item in ipairs(LocalPlayer.Backpack:GetChildren()) do
        if item:IsA("ModuleScript") and item.Name:sub(1,6) == "Weapon" then cacheWeapon(item); local ok, data = pcall(require, item); if ok and data then modifyWeaponTable(data, originalStats[item.Name]) end end
    end
    if LocalPlayer.Character then for _, item in ipairs(LocalPlayer.Character:GetChildren()) do
        if item:IsA("ModuleScript") and item.Name:sub(1,6) == "Weapon" then cacheWeapon(item); local ok, data = pcall(require, item); if ok and data then modifyWeaponTable(data, originalStats[item.Name]) end end
    end end
    if _G.Equipped and type(_G.Equipped) == "table" then local default = originalStats[_G.Equipped.WeaponName]; if default then modifyWeaponTable(_G.Equipped, default) end end
    scanAndModifyGC()
end

task.spawn(function() while true do task.wait(0.3); updateAllWeapons() end end)
LocalPlayer.Backpack.ChildAdded:Connect(function(child) task.wait(0.2); cacheWeapon(child); updateAllWeapons() end)

RunService.RenderStepped:Connect(function()
    if LocalPlayer.Character then
        if Config.WeaponModsEnabled and Config.NoRecoil then
            local RotCam = LocalPlayer.Character:FindFirstChild("RotCam")
            if RotCam then if RotCam:IsA("Vector3Value") then RotCam.Value = Vector3.new(0,0,0) elseif RotCam:IsA("NumberValue") then RotCam.Value = 0 elseif RotCam:IsA("CFrameValue") then RotCam.Value = CFrame.new() end end
        end
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            if Config.SpeedHackEnabled then hum.WalkSpeed = Config.WalkSpeedValue end
            if Config.JumpHackEnabled then if hum.UseJumpPower then hum.JumpPower = Config.JumpPowerValue else hum.JumpHeight = Config.JumpPowerValue / 7.84 end end
        end
    end
    if Config.WeaponModsEnabled and Config.InfiniteAmmo then
        if activeWeaponTable then activeWeaponTable.Ammo = 67; activeWeaponTable.MagSize = 67 end
        if _G.Equipped and type(_G.Equipped) == "table" then _G.Equipped.Ammo = 67; _G.Equipped.MagSize = 67 end
        for _, loc in ipairs(ammoUpvalues) do pcall(debug.setupvalue, loc.func, loc.index, 67) end
    end
end)

UserInputService.JumpRequest:Connect(function()
    if Config.InfJumpEnabled and LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then LocalPlayer.Character:FindFirstChildOfClass("Humanoid"):ChangeState(Enum.HumanoidStateType.Jumping) end
end)

local NoclipConnection = nil
local function toggleNoclip(state)
    if state then NoclipConnection = RunService.Stepped:Connect(function() if LocalPlayer.Character then for _, part in ipairs(LocalPlayer.Character:GetDescendants()) do if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end end end end)
    else if NoclipConnection then NoclipConnection:Disconnect(); NoclipConnection = nil end end
end

-- ESP Logic
local function applyESP(zombie)
    if not Config.EspEnabled then return end
    local hl = zombie:FindFirstChild("ESPHighlight")
    if Config.EspBoxes then
        if not hl then hl = Instance.new("Highlight"); hl.Name = "ESPHighlight"; hl.FillColor = Config.EspColor; hl.OutlineColor = Color3.fromRGB(255,255,255); hl.FillTransparency = 0.6; hl.OutlineTransparency = 0.1; hl.Adornee = zombie; hl.Parent = zombie
        else hl.FillColor = Config.EspColor end
    else if hl then hl:Destroy() end end
    
    local billboard = zombie:FindFirstChild("ESPBillboard")
    if Config.EspNames or Config.EspDistance or Config.EspHealth then
        if not billboard then
            billboard = Instance.new("BillboardGui"); billboard.Name = "ESPBillboard"; billboard.AlwaysOnTop = true; billboard.Size = UDim2.new(0,200,0,50); billboard.ExtentsOffset = Vector3.new(0,3.5,0); billboard.Adornee = zombie:FindFirstChild("Head") or zombie:FindFirstChild("Torso") or zombie
            local container = Instance.new("Frame"); container.Size = UDim2.new(1,0,1,0); container.BackgroundTransparency = 1; container.Parent = billboard
            local list = Instance.new("UIListLayout"); list.HorizontalAlignment = Enum.HorizontalAlignment.Center; list.VerticalAlignment = Enum.VerticalAlignment.Bottom; list.Padding = UDim.new(0,2); list.Parent = container
            local nameLabel = Instance.new("TextLabel"); nameLabel.Name = "NameLabel"; nameLabel.Size = UDim2.new(1,0,0,14); nameLabel.BackgroundTransparency = 1; nameLabel.TextColor3 = Color3.fromRGB(255,255,255); nameLabel.TextStrokeTransparency = 0; nameLabel.TextStrokeColor3 = Color3.fromRGB(0,0,0); nameLabel.Font = Enum.Font.GothamBold; nameLabel.TextSize = 11; nameLabel.Text = zombie.Name; nameLabel.Parent = container
            local hpLabel = Instance.new("TextLabel"); hpLabel.Name = "HPLabel"; hpLabel.Size = UDim2.new(1,0,0,12); hpLabel.BackgroundTransparency = 1; hpLabel.TextStrokeTransparency = 0; hpLabel.TextStrokeColor3 = Color3.fromRGB(0,0,0); hpLabel.Font = Enum.Font.GothamSemibold; hpLabel.TextSize = 10; hpLabel.Parent = container
            local distLabel = Instance.new("TextLabel"); distLabel.Name = "DistLabel"; distLabel.Size = UDim2.new(1,0,0,12); distLabel.BackgroundTransparency = 1; distLabel.TextColor3 = Color3.fromRGB(200,200,200); distLabel.TextStrokeTransparency = 0; distLabel.TextStrokeColor3 = Color3.fromRGB(0,0,0); distLabel.Font = Enum.Font.Gotham; distLabel.TextSize = 9; distLabel.Parent = container
            billboard.Parent = zombie
        end
        local container = billboard:FindFirstChildOfClass("Frame")
        if container then
            local nameL = container:FindFirstChild("NameLabel"); local hpL = container:FindFirstChild("HPLabel"); local distL = container:FindFirstChild("DistLabel")
            local hum = zombie:FindFirstChildOfClass("Humanoid"); local root = zombie:FindFirstChild("HumanoidRootPart") or zombie:FindFirstChild("Torso")
            if nameL then nameL.Visible = Config.EspNames end
            if hpL and hum then hpL.Visible = Config.EspHealth; hpL.Text = math.floor(hum.Health).." / "..math.floor(hum.MaxHealth).." HP"; local pct = math.clamp(hum.Health/hum.MaxHealth,0,1); hpL.TextColor3 = Color3.fromHSV(pct*0.33,1,1) end
            if distL and root and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then distL.Visible = Config.EspDistance; local dist = math.floor((LocalPlayer.Character.HumanoidRootPart.Position - root.Position).Magnitude); distL.Text = dist.." studs" end
        end
    else if billboard then billboard:Destroy() end end
end

local function removeESP(zombie)
    local hl = zombie:FindFirstChild("ESPHighlight"); if hl then hl:Destroy() end
    local billboard = zombie:FindFirstChild("ESPBillboard"); if billboard then billboard:Destroy() end
end

task.spawn(function()
    while true do
        task.wait(0.1)
        if Config.EspEnabled then
            local Baddies = workspace:FindFirstChild("Baddies")
            if Baddies then for _, z in ipairs(Baddies:GetChildren()) do applyESP(z) end end
        end
    end
end)

workspace:WaitForChild("Baddies").ChildAdded:Connect(function(child) task.wait(0.1); if Config.EspEnabled then applyESP(child) end end)

-- Kill All
local function killAllZombies()
    if not damageKey then getDamageKeyFromGC() end
    if not damageKey then return false, "No damage key captured yet." end
    local Baddies = workspace:FindFirstChild("Baddies")
    if not Baddies then return false, "No zombies container!" end
    local count = 0
    for _, z in ipairs(Baddies:GetChildren()) do
        local hum = z:FindFirstChildOfClass("Humanoid"); local head = z:FindFirstChild("Head") or z:FindFirstChild("Torso")
        if hum and head and hum.Health > 0 then
            local damageEvent = hum:FindFirstChild("Damage")
            if damageEvent then pcall(function() damageEvent:FireServer({Damage = hum.MaxHealth + 1000, BodyPart = head, GibPower = 3, Force = 15, Source = head.Position, WeaponName = "Beretta M9"}, damageKey); count = count + 1 end) end
        end
    end
    return true, "Killed "..count.." zombies!"
end

task.spawn(function() while true do if Config.KillAllActive then killAllZombies() end; task.wait(Config.AutoKillDelay) end end)

-- ==========================================
-- 4. RAYFIELD UI
-- ==========================================
local Window = Rayfield:CreateWindow({
    Name = "Lazarus Test Hub",
    LoadingTitle = "Lazarus Test Hub",
    LoadingSubtitle = "by Noxis-spec",
    Theme = "Default",
    ToggleUIKeybind = Enum.KeyCode.Insert, -- Исправлено на Enum
    DisableRayfieldPrompts = true,
    ConfigurationSaving = { Enabled = false }
})

-- Combat Tab
local CombatTab = Window:CreateTab("Combat", 4483362458)
CombatTab:CreateSection("Zombies")
CombatTab:CreateToggle({ Name = "Loop Kill All Zombies", CurrentValue = false, Callback = function(val) Config.KillAllActive = val end })
CombatTab:CreateSlider({ Name = "Auto Kill Delay (Secs)", Range = {0.05, 1.5}, Increment = 0.05, Suffix = "s", CurrentValue = 0.2, Callback = function(val) Config.AutoKillDelay = val end })
CombatTab:CreateButton({ Name = "Instant Kill All Zombies", Callback = function() local ok, res = killAllZombies(); Rayfield:Notify({Title="Combat", Content=res, Duration=3}) end })

-- Weapons Tab
local WeaponTab = Window:CreateTab("Weapons", 4483362458)
WeaponTab:CreateSection("Master Switch")
WeaponTab:CreateToggle({ Name = "Enable Weapon Mods", CurrentValue = false, Callback = function(val) Config.WeaponModsEnabled = val; updateAllWeapons() end })
WeaponTab:CreateSection("Stats")
WeaponTab:CreateToggle({ Name = "Infinite Clip & Ammo", CurrentValue = false, Callback = function(val) Config.InfiniteAmmo = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "Rapid Fire", CurrentValue = false, Callback = function(val) Config.RapidFire = val; updateAllWeapons() end })
WeaponTab:CreateSlider({ Name = "Rapid Fire Rate", Range = {0.01, 0.25}, Increment = 0.01, CurrentValue = 0.08, Callback = function(val) Config.RapidFireVal = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "Force Always Automatic", CurrentValue = false, Callback = function(val) Config.AlwaysAuto = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "No Weapon Recoil", CurrentValue = false, Callback = function(val) Config.NoRecoil = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "No Weapon Spread", CurrentValue = false, Callback = function(val) Config.NoSpread = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "No Scope Sway", CurrentValue = false, Callback = function(val) Config.NoSway = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "Instant Reload", CurrentValue = false, Callback = function(val) Config.InstantReload = val; updateAllWeapons() end })
WeaponTab:CreateToggle({ Name = "Infinite Penetration", CurrentValue = false, Callback = function(val) Config.InfPenetration = val; updateAllWeapons() end })
WeaponTab:CreateDropdown({ Name = "Damage Preset", Options = {"Normal", "Custom", "One-Shot"}, CurrentOption = {"Normal"}, Callback = function(opt) Config.DamageMode = opt[1]; updateAllWeapons() end })
WeaponTab:CreateSlider({ Name = "Custom Damage Value", Range = {20, 1000}, Increment = 10, CurrentValue = 100, Callback = function(val) Config.CustomDamageVal = val; if Config.DamageMode == "Custom" then updateAllWeapons() end end })

-- Visuals Tab
local VisualTab = Window:CreateTab("Visuals", 4483362458)
VisualTab:CreateSection("Zombie ESP")
VisualTab:CreateToggle({ Name = "Zombie ESP (Master)", CurrentValue = false, Callback = function(val) Config.EspEnabled = val end })
VisualTab:CreateToggle({ Name = "ESP Show Outlines", CurrentValue = true, Callback = function(val) Config.EspBoxes = val end })
VisualTab:CreateToggle({ Name = "ESP Show Names", CurrentValue = false, Callback = function(val) Config.EspNames = val end })
VisualTab:CreateToggle({ Name = "ESP Show Health", CurrentValue = false, Callback = function(val) Config.EspHealth = val end })
VisualTab:CreateToggle({ Name = "ESP Show Distance", CurrentValue = false, Callback = function(val) Config.EspDistance = val end })
VisualTab:CreateColorPicker({ Name = "ESP Color", Color = Color3.fromRGB(255, 60, 60), Callback = function(color) Config.EspColor = color end })

-- Player Tab
local PlayerTab = Window:CreateTab("Player", 4483362458)
PlayerTab:CreateSection("Movement")
PlayerTab:CreateToggle({ Name = "Speed Hack", CurrentValue = false, Callback = function(val) Config.SpeedHackEnabled = val; if not val and LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then LocalPlayer.Character:FindFirstChildOfClass("Humanoid").WalkSpeed = 16 end end })
PlayerTab:CreateSlider({ Name = "WalkSpeed Limit", Range = {16, 150}, Increment = 1, CurrentValue = 45, Callback = function(val) Config.WalkSpeedValue = val end })
PlayerTab:CreateToggle({ Name = "Jump Hack", CurrentValue = false, Callback = function(val) Config.JumpHackEnabled = val; if not val and LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid"); if hum.UseJumpPower then hum.JumpPower = 50 else hum.JumpHeight = 7.2 end end end })
PlayerTab:CreateSlider({ Name = "JumpPower Limit", Range = {50, 250}, Increment = 10, CurrentValue = 70, Callback = function(val) Config.JumpPowerValue = val end })
PlayerTab:CreateToggle({ Name = "Infinite Jump", CurrentValue = false, Callback = function(val) Config.InfJumpEnabled = val end })
PlayerTab:CreateSection("Utility")
PlayerTab:CreateToggle({ Name = "Noclip (Wall Hack)", CurrentValue = false, Callback = function(val) Config.NoclipEnabled = val; toggleNoclip(val) end })

-- Settings Tab (Keybinds)
local SettingsTab = Window:CreateTab("Settings", 4483362458)
SettingsTab:CreateSection("Keybinds")
SettingsTab:CreateKeybind({ Name = "Toggle Menu GUI", CurrentKeybind = "Insert", Callback = function(key) end })
SettingsTab:CreateKeybind({ Name = "Toggle ESP", CurrentKeybind = "G", Callback = function(key) if key then Config.EspEnabled = not Config.EspEnabled end end })
SettingsTab:CreateKeybind({ Name = "Toggle Weapon Mods", CurrentKeybind = "V", Callback = function(key) if key then Config.WeaponModsEnabled = not Config.WeaponModsEnabled; updateAllWeapons() end end })
SettingsTab:CreateKeybind({ Name = "Toggle Speed Hack", CurrentKeybind = "F", Callback = function(key) if key then Config.SpeedHackEnabled = not Config.SpeedHackEnabled end end })
SettingsTab:CreateKeybind({ Name = "Toggle Noclip", CurrentKeybind = "N", Callback = function(key) if key then Config.NoclipEnabled = not Config.NoclipEnabled; toggleNoclip(Config.NoclipEnabled) end end })
SettingsTab:CreateKeybind({ Name = "Instant Kill All", CurrentKeybind = "C", Callback = function(key) if key then killAllZombies() end end })

Rayfield:Notify({ Title = "Lazarus Test Hub", Content = "Loaded successfully!", Duration = 4, Image = 4483362458 })