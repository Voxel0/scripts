-- Load Slate
local Slate = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/PulseZax/Slate/refs/heads/main/.lua"
))()

pcall(function()
    if Slate and Slate.PreloadIcons then
        Slate:PreloadIcons({ "lucide" })
    end
end)

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local PlayersFolder = workspace:WaitForChild("Players")
local LocalPlayer = Players.LocalPlayer

Slate.Theme.Preset("Graphite")

-- ========== Color State ==========
local COLORS = {
    Box = Color3.fromRGB(255, 255, 255),
    Name = Color3.fromRGB(255, 255, 255),
    Health = Color3.fromRGB(120, 255, 120),
    Distance = Color3.fromRGB(255, 220, 120),
    Weapon = Color3.fromRGB(180, 200, 255),
    Zombie = Color3.fromRGB(255, 80, 80),
    Corpse = Color3.fromRGB(0, 255, 255),
    Vehicle = Color3.fromRGB(255, 170, 60),
    FOVCircle = Color3.fromRGB(255, 255, 255),
    FOVLabel = Color3.fromRGB(255, 255, 255),
}

-- ========== State ==========
local ESPEnabled = false
local SHOW_NAME = true
local SHOW_HEALTH = true
local SHOW_DISTANCE = true
local SHOW_WEAPON = true
local MAX_DISTANCE = 2000

local ZOMBIE_ESP_ENABLED = false
local ZOMBIE_MAX_DISTANCE = 2000

local CORPSE_ESP_ENABLED = false
local CORPSE_MAX_DISTANCE = 2000

local VEHICLE_ESP_ENABLED = false
local VEHICLE_MAX_DISTANCE = 2000

local SM_ENABLED = true
local TARGET_PART = "Head"
local FOV = 85
local TARGET_PLAYERS = true
local TARGET_ZOMBIES = true
local REQUIRE_VISIBLE = true

local FOV_CIRCLE_ENABLED = true

local MENU_KEY = Enum.KeyCode.RightShift
local menuKeyConnection = nil

-- ========== Gun Mods State ==========
local GUNMODS = {
    NoSpread = false,
    NoRecoil = false,
    NoFeelStep = false,
    NoAdsWeight = false,
}

-- ========== Player ESP Logic ==========
local Data = {}

local function isGuidLike(s)
    return type(s) == "string" and s:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

local function validName(s)
    return type(s) == "string" and s ~= "" and not isGuidLike(s)
end

local function getToolName(plr, folder)
    local function resolve(tool)
        if not tool then return nil end
        if validName(tool.ToolTip) then return tool.ToolTip end
        for _, attr in ipairs({"Name", "WeaponName", "DisplayName", "ItemName"}) do
            local v = tool:GetAttribute(attr)
            if validName(v) then return v end
        end
        for _, child in ipairs(tool:GetChildren()) do
            if child:IsA("StringValue") and (child.Name == "Name" or child.Name == "WeaponName" or child.Name == "DisplayName") then
                if validName(child.Value) then return child.Value end
            end
        end
        if validName(tool.Name) then return tool.Name end
        return nil
    end

    local char = (plr and plr.Character) or folder
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then return resolve(child) end
    end

    if plr then
        local backpack = plr:FindFirstChildOfClass("Backpack")
        if backpack then
            for _, child in ipairs(backpack:GetChildren()) do
                if child:IsA("Tool") then return resolve(child) end
            end
        end
    end
    return nil
end

local function hideAll(d)
    d.box.Visible = false
    d.name.Visible = false
    d.health.Visible = false
    d.dist.Visible = false
    d.weapon.Visible = false
end

local function ensureDrawing(folderName)
    local d = Data[folderName]
    if d then return d end
    d = {
        box = Drawing.new("Square"),
        name = Drawing.new("Text"),
        health = Drawing.new("Text"),
        dist = Drawing.new("Text"),
        weapon = Drawing.new("Text"),
    }
    d.box.Color = COLORS.Box
    d.box.Thickness = 1
    d.name.Size = 14
    d.name.Center = true
    d.name.Outline = true
    d.name.Color = COLORS.Name
    d.health.Size = 13
    d.health.Center = true
    d.health.Outline = true
    d.health.Color = COLORS.Health
    d.dist.Size = 13
    d.dist.Center = true
    d.dist.Outline = true
    d.dist.Color = COLORS.Distance
    d.weapon.Size = 13
    d.weapon.Center = true
    d.weapon.Outline = true
    d.weapon.Color = COLORS.Weapon
    Data[folderName] = d
    return d
end

local espConnection = nil

local function startESP()
    if espConnection then return end

    espConnection = RunService.RenderStepped:Connect(function()
        if not ESPEnabled then
            for _, d in pairs(Data) do hideAll(d) end
            return
        end

        local myPos
        local char = LocalPlayer and LocalPlayer.Character
        local myRoot = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
        myPos = myRoot and myRoot.Position or Camera.CFrame.Position

        local seen = {}

        for _, folder in ipairs(PlayersFolder:GetChildren()) do
            local d = Data[folder.Name]

            if LocalPlayer and folder.Name == LocalPlayer.Name then
                seen[folder.Name] = true
                if d then hideAll(d) end
                continue
            end

            if isGuidLike(folder.Name) then
                seen[folder.Name] = true
                if d then hideAll(d) end
                continue
            end

            seen[folder.Name] = true

            local root = folder:FindFirstChild("HumanoidRootPart", true)
            local head = folder:FindFirstChild("Head", true)
            local hum = folder:FindFirstChildOfClass("Humanoid") or folder:FindFirstChildOfClass("Humanoid", true)

            if not root or not head then
                if d then hideAll(d) end
                continue
            end

            d = d or ensureDrawing(folder.Name)

            local dist = (root.Position - myPos).Magnitude
            if dist <= MAX_DISTANCE then
                local rp, rv = Camera:WorldToViewportPoint(root.Position)
                local hp, hv = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))

                if rv and hv and rp.Z > 0 then
                    local height = math.abs(rp.Y - hp.Y) * 2
                    local width = height * 0.6
                    d.box.Size = Vector2.new(width, height)
                    d.box.Position = Vector2.new(rp.X - width / 2, hp.Y)
                    d.box.Visible = true

                    local plr = Players:FindFirstChild(folder.Name)
                    local weaponName = getToolName(plr, folder)

                    d.name.Text = folder.Name
                    d.name.Position = Vector2.new(rp.X, hp.Y - 50)
                    d.name.Visible = SHOW_NAME

                    d.dist.Text = string.format("[%.0f studs]", dist)
                    d.dist.Position = Vector2.new(rp.X, hp.Y - 34)
                    d.dist.Visible = SHOW_DISTANCE

                    d.weapon.Text = weaponName or ""
                    d.weapon.Position = Vector2.new(rp.X, hp.Y - 18)
                    d.weapon.Visible = SHOW_WEAPON and weaponName ~= nil

                    if hum then
                        d.health.Text = string.format("%d/%d", math.floor(hum.Health), math.floor(hum.MaxHealth))
                        d.health.Position = Vector2.new(rp.X, hp.Y + height + 2)
                        d.health.Visible = SHOW_HEALTH
                    else
                        d.health.Visible = false
                    end

                    continue
                end
            end

            hideAll(d)
        end

        for name, d in pairs(Data) do
            if not seen[name] then
                hideAll(d)
            end
        end
    end)
end

-- ========== Zombie ESP Logic ==========
local ZombieData = {}

local function getZombieDrawings(name)
    local d = ZombieData[name]
    if d then return d end

    d = {
        name = Drawing.new("Text"),
        dist = Drawing.new("Text"),
    }
    d.name.Size = 14
    d.name.Center = true
    d.name.Outline = true
    d.name.Color = COLORS.Zombie
    d.name.Text = "Zombie"
    d.name.Visible = false

    d.dist.Size = 12
    d.dist.Center = true
    d.dist.Outline = true
    d.dist.Color = COLORS.Distance
    d.dist.Text = ""
    d.dist.Visible = false

    ZombieData[name] = d
    return d
end

local function hideZombie(d)
    d.name.Visible = false
    d.dist.Visible = false
end

local zombieConnection = nil

local function startZombieESP()
    if zombieConnection then return end

    zombieConnection = RunService.RenderStepped:Connect(function()
        if not ZOMBIE_ESP_ENABLED then
            for _, d in pairs(ZombieData) do hideZombie(d) end
            return
        end

        local zf = workspace:FindFirstChild("Zombies")
        if not zf then
            for _, d in pairs(ZombieData) do hideZombie(d) end
            return
        end

        local myPos
        local char = LocalPlayer and LocalPlayer.Character
        local myRoot = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
        myPos = myRoot and myRoot.Position or Camera.CFrame.Position

        local seen = {}

        for _, model in ipairs(zf:GetChildren()) do
            if not model:IsA("Model") then continue end
            seen[model.Name] = true

            local part = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
            local d = getZombieDrawings(model.Name)

            if not part then
                hideZombie(d)
                continue
            end

            local dist = (part.Position - myPos).Magnitude
            if dist > ZOMBIE_MAX_DISTANCE then
                hideZombie(d)
                continue
            end

            local sp, onScreen = Camera:WorldToViewportPoint(part.Position + Vector3.new(0, 1, 0))
            if onScreen and sp.Z > 0 then
                d.name.Position = Vector2.new(sp.X, sp.Y)
                d.name.Visible = true

                d.dist.Text = string.format("[%.0f studs]", dist)
                d.dist.Position = Vector2.new(sp.X, sp.Y + 16)
                d.dist.Visible = true
            else
                hideZombie(d)
            end
        end

        for name, d in pairs(ZombieData) do
            if not seen[name] then
                hideZombie(d)
            end
        end
    end)
end

-- ========== Corpse ESP Logic ==========
local CorpseData = {}

local function corpseDisplayName(modelName)
    local base = (modelName:gsub("'s corpse$", ""))
    return base .. " Corpse"
end

local function getCorpseDrawings(name)
    local d = CorpseData[name]
    if d then return d end

    d = {
        name = Drawing.new("Text"),
        dist = Drawing.new("Text"),
    }
    d.name.Size = 14
    d.name.Center = true
    d.name.Outline = true
    d.name.Color = COLORS.Corpse
    d.name.Text = corpseDisplayName(name)
    d.name.Visible = false

    d.dist.Size = 12
    d.dist.Center = true
    d.dist.Outline = true
    d.dist.Color = COLORS.Distance
    d.dist.Text = ""
    d.dist.Visible = false

    CorpseData[name] = d
    return d
end

local function hideCorpse(d)
    d.name.Visible = false
    d.dist.Visible = false
end

local function findCorpsePart(model)
    return model:FindFirstChild("Head", true)
        or model:FindFirstChild("HumanoidRootPart", true)
        or model:FindFirstChildWhichIsA("BasePart", true)
end

local corpseConnection = nil

local function startCorpseESP()
    if corpseConnection then return end

    corpseConnection = RunService.RenderStepped:Connect(function()
        if not CORPSE_ESP_ENABLED then
            for _, d in pairs(CorpseData) do hideCorpse(d) end
            return
        end

        local cf = workspace:FindFirstChild("PlayerCorpses")
        if not cf then
            for _, d in pairs(CorpseData) do hideCorpse(d) end
            return
        end

        local myPos
        local char = LocalPlayer and LocalPlayer.Character
        local myRoot = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
        myPos = myRoot and myRoot.Position or Camera.CFrame.Position

        local seen = {}

        for _, model in ipairs(cf:GetChildren()) do
            seen[model.Name] = true
            local d = getCorpseDrawings(model.Name)

            local part = findCorpsePart(model)
            if not part then
                hideCorpse(d)
                continue
            end

            local dist = (part.Position - myPos).Magnitude
            if dist > CORPSE_MAX_DISTANCE then
                hideCorpse(d)
                continue
            end

            local sp, onScreen = Camera:WorldToViewportPoint(part.Position + Vector3.new(0, 1, 0))
            if onScreen and sp.Z > 0 then
                d.name.Text = corpseDisplayName(model.Name)
                d.name.Position = Vector2.new(sp.X, sp.Y)
                d.name.Visible = true

                d.dist.Text = string.format("[%.0f studs]", dist)
                d.dist.Position = Vector2.new(sp.X, sp.Y + 16)
                d.dist.Visible = true
            else
                hideCorpse(d)
            end
        end

        for name, d in pairs(CorpseData) do
            if not seen[name] then
                hideCorpse(d)
            end
        end
    end)
end

-- ========== Vehicle ESP Logic ==========
local VehicleData = {}

local function getVehicleDrawings(uid)
    local d = VehicleData[uid]
    if d then return d end

    d = {
        name = Drawing.new("Text"),
        dist = Drawing.new("Text"),
    }
    d.name.Size = 14
    d.name.Center = true
    d.name.Outline = true
    d.name.Color = COLORS.Vehicle
    d.name.Text = ""
    d.name.Visible = false

    d.dist.Size = 12
    d.dist.Center = true
    d.dist.Outline = true
    d.dist.Color = COLORS.Distance
    d.dist.Text = ""
    d.dist.Visible = false

    VehicleData[uid] = d
    return d
end

local function hideVehicle(d)
    d.name.Visible = false
    d.dist.Visible = false
end

local vehicleConnection = nil

local function startVehicleESP()
    if vehicleConnection then return end

    vehicleConnection = RunService.RenderStepped:Connect(function()
        if not VEHICLE_ESP_ENABLED then
            for _, d in pairs(VehicleData) do hideVehicle(d) end
            return
        end

        local vf = workspace:FindFirstChild("Vehicles")
        if not vf then
            for _, d in pairs(VehicleData) do hideVehicle(d) end
            return
        end

        local myPos
        local char = LocalPlayer and LocalPlayer.Character
        local myRoot = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
        myPos = myRoot and myRoot.Position or Camera.CFrame.Position

        local seen = {}

        for _, model in ipairs(vf:GetChildren()) do
            local uid = tostring(model:GetDebugId(0))
            seen[uid] = true
            local d = getVehicleDrawings(uid)

            local part = model:FindFirstChild("HumanoidRootPart", true)
                or model:FindFirstChildWhichIsA("BasePart", true)
            if not part then
                hideVehicle(d)
                continue
            end

            local dist = (part.Position - myPos).Magnitude
            if dist > VEHICLE_MAX_DISTANCE then
                hideVehicle(d)
                continue
            end

            local sp, onScreen = Camera:WorldToViewportPoint(part.Position + Vector3.new(0, 2, 0))
            if onScreen and sp.Z > 0 then
                d.name.Text = model.Name
                d.name.Position = Vector2.new(sp.X, sp.Y)
                d.name.Visible = true

                d.dist.Text = string.format("[%.0f studs]", dist)
                d.dist.Position = Vector2.new(sp.X, sp.Y + 16)
                d.dist.Visible = true
            else
                hideVehicle(d)
            end
        end

        for uid, d in pairs(VehicleData) do
            if not seen[uid] then
                hideVehicle(d)
            end
        end
    end)
end

-- ========== Silent Aim Logic ==========
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = true

local function getClosestTarget(origin)
    if not SM_ENABLED then return nil end

    local closestDist = FOV
    local closestPos = nil
    local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

    local function check(model)
        if not model or model:GetAttribute("Dead") or model:GetAttribute("TutorialHidden") then return end
        local attrHealth = model:GetAttribute("Health")
        local hum = model:FindFirstChildOfClass("Humanoid")
        if (type(attrHealth) == "number" and attrHealth <= 0) or (hum and hum.Health <= 0) then return end

        local part = model:FindFirstChild(TARGET_PART) or model:FindFirstChild("HumanoidRootPart")
        if not part then return end

        local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
        if onScreen then
            local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
            if dist < closestDist then
                if REQUIRE_VISIBLE then
                    local myChar = (PlayersFolder and PlayersFolder:FindFirstChild(LocalPlayer.Name)) or LocalPlayer.Character
                    ray.FilterDescendantsInstances = {myChar, Camera, model}
                    if workspace:Raycast(origin, part.Position - origin, ray) ~= nil then return end
                end
                closestDist = dist
                closestPos = part.Position
            end
        end
    end

    if TARGET_PLAYERS then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                check((PlayersFolder and PlayersFolder:FindFirstChild(p.Name)) or p.Character)
            end
        end
    end

    if TARGET_ZOMBIES then
        local zf = workspace:FindFirstChild("Zombies")
        if zf then
            for _, z in ipairs(zf:GetChildren()) do
                if z:IsA("Model") then check(z) end
            end
        end
    end

    return closestPos
end

-- ========== Gun System Modules ==========
local GunSystem = LocalPlayer:WaitForChild("PlayerScripts")
    :WaitForChild("Client")
    :WaitForChild("Systems")
    :WaitForChild("GunSystem")

local WVC = GunSystem:WaitForChild("WeaponViewmodelController")

local function safeRequire(parent, name)
    if not parent then return nil end
    local m = parent:FindFirstChild(name)
    if not m or not m:IsA("ModuleScript") then return nil end
    local ok, res = pcall(require, m)
    if ok then return res end
    return nil
end

local WeaponShotBuilder = safeRequire(WVC, "WeaponShotBuilder")
local WeaponFeel = safeRequire(WVC, "WeaponFeel")
local ThirdPersonCamera = safeRequire(GunSystem, "ThirdPersonCamera")

-- ========== Silent Aim + No Spread Hooks ==========
local aimDir = nil
local okHook, hookErr = pcall(function()
    if not WeaponShotBuilder then
        error("WeaponShotBuilder module not found")
    end

    local origResolve
    origResolve = hookfunction(WeaponShotBuilder.ResolveBaseDirection, function(data, ...)
        aimDir = nil
        if SM_ENABLED and type(data) == "table" then
            local origin = data.shotOrigin or data.serverShotOrigin
            if typeof(origin) == "Vector3" then
                local tpos = getClosestTarget(origin)
                if tpos then
                    local dir = tpos - origin
                    if dir.Magnitude > 0 then
                        aimDir = dir.Unit
                    end
                end
            end
        end
        return aimDir or origResolve(data, ...)
    end)

    local origSpread
    origSpread = hookfunction(WeaponShotBuilder.GetSpreadDirection, function(dir, stats, ...)
        if aimDir and typeof(dir) == "Vector3" then
            return aimDir
        end
        if GUNMODS.NoSpread and typeof(dir) == "Vector3" then
            return dir.Unit
        end
        return origSpread(dir, stats, ...)
    end)
end)

if not okHook then
    warn("[Hooks] silent aim hook failed:", hookErr)
end

-- ========== Gun Mod Hooks (previous working setup) ==========
local okGunHooks, gunHookErr = pcall(function()
    if WeaponFeel then
        if type(WeaponFeel.FovPunch) == "function" then
            local orig = WeaponFeel.FovPunch
            WeaponFeel.FovPunch = function(...)
                if GUNMODS.NoRecoil then return end
                return orig(...)
            end
        end
        if type(WeaponFeel.Reset) == "function" then
            local orig = WeaponFeel.Reset
            WeaponFeel.Reset = function(...)
                if GUNMODS.NoRecoil then return end
                return orig(...)
            end
        end
        if type(WeaponFeel.Step) == "function" then
            local orig = WeaponFeel.Step
            WeaponFeel.Step = function(self, dt, ...)
                if GUNMODS.NoFeelStep then return end
                return orig(self, dt, ...)
            end
        end
        if type(WeaponFeel.AdsWeight) == "function" then
            local orig = WeaponFeel.AdsWeight
            WeaponFeel.AdsWeight = function(...)
                if GUNMODS.NoAdsWeight then return 0 end
                return orig(...)
            end
        end
    end

    if ThirdPersonCamera then
        if type(ThirdPersonCamera.SetWeaponSpreadState) == "function" then
            local orig = ThirdPersonCamera.SetWeaponSpreadState
            ThirdPersonCamera.SetWeaponSpreadState = function(self, ...)
                if GUNMODS.NoSpread then return end
                return orig(self, ...)
            end
        end
    end
end)

if not okGunHooks then
    warn("[GunMods] hook failed:", gunHookErr)
end

-- ========== FOV Circle Drawing ==========
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.NumSides = 64
fovCircle.Filled = false
fovCircle.Color = COLORS.FOVCircle
fovCircle.Visible = false

local fovLabel = Drawing.new("Text")
fovLabel.Size = 12
fovLabel.Center = true
fovLabel.Outline = true
fovLabel.Color = COLORS.FOVLabel
fovLabel.Visible = false

RunService.RenderStepped:Connect(function()
    local visible = FOV_CIRCLE_ENABLED and SM_ENABLED
    fovCircle.Visible = visible
    fovLabel.Visible = visible

    if not visible then return end

    local center = Camera.ViewportSize / 2
    fovCircle.Position = center
    fovCircle.Radius = FOV

    fovLabel.Position = Vector2.new(center.X, center.Y + FOV + 6)
    fovLabel.Text = string.format("FOV %d", FOV)
end)

-- ========== Color Appliers ==========
local function applyPlayerColor(field, color)
    COLORS[field] = color
    for _, d in pairs(Data) do
        if field == "Box" then d.box.Color = color
        elseif field == "Name" then d.name.Color = color
        elseif field == "Health" then d.health.Color = color
        elseif field == "Distance" then d.dist.Color = color
        elseif field == "Weapon" then d.weapon.Color = color
        end
    end
end

local function applyZombieColor(color)
    COLORS.Zombie = color
    for _, d in pairs(ZombieData) do d.name.Color = color end
end

local function applyCorpseColor(color)
    COLORS.Corpse = color
    for _, d in pairs(CorpseData) do d.name.Color = color end
end

local function applyVehicleColor(color)
    COLORS.Vehicle = color
    for _, d in pairs(VehicleData) do d.name.Color = color end
end

local function applyDistanceColor(color)
    COLORS.Distance = color
    for _, d in pairs(Data) do d.dist.Color = color end
    for _, d in pairs(ZombieData) do d.dist.Color = color end
    for _, d in pairs(CorpseData) do d.dist.Color = color end
    for _, d in pairs(VehicleData) do d.dist.Color = color end
end

local function applyFOVColors()
    fovCircle.Color = COLORS.FOVCircle
    fovLabel.Color = COLORS.FOVLabel
end

-- ========== Slate Window ==========
local Window = Slate:CreateWindow({
    Name = "Infected Lands",
    Subtitle = "v5x",
    Size = Vector2.new(560, 560),
    Mode = "Normal",
    Resizable = true,
    Icon = "shield"
})

-- 1) Silent Aim tab
local AimTab = Window:CreateTab({ Name = "Silent Aim", Icon = "target" })
local AimSection = AimTab:CreateSection({ Name = "Silent Aim" })

AimSection:Toggle({
    Name = "Enable Silent Aim",
    Default = true,
    Callback = function(Value) SM_ENABLED = Value; refreshStats() end
})

AimSection:Slider({
    Name = "FOV",
    Default = 85,
    Min = 10,
    Max = 1000,
    Decimals = 0,
    Callback = function(Value) FOV = Value end
})

AimSection:Toggle({
    Name = "Target Players",
    Default = true,
    Callback = function(Value) TARGET_PLAYERS = Value end
})

AimSection:Toggle({
    Name = "Target Zombies",
    Default = true,
    Callback = function(Value) TARGET_ZOMBIES = Value end
})

AimSection:Toggle({
    Name = "Require Visible",
    Default = true,
    Callback = function(Value) REQUIRE_VISIBLE = Value end
})

local FOVSection = AimTab:CreateSection({ Name = "FOV Circle" })

FOVSection:Toggle({
    Name = "Show FOV Circle",
    Default = true,
    Callback = function(Value) FOV_CIRCLE_ENABLED = Value end
})

FOVSection:Colorpicker({
    Name = "FOV Circle Color",
    Default = COLORS.FOVCircle,
    Callback = function(Color)
        COLORS.FOVCircle = Color
        fovCircle.Color = Color
    end
})

FOVSection:Colorpicker({
    Name = "FOV Label Color",
    Default = COLORS.FOVLabel,
    Callback = function(Color)
        COLORS.FOVLabel = Color
        fovLabel.Color = Color
    end
})

-- 2) ESP tab
local ESPTab = Window:CreateTab({ Name = "ESP", Icon = "eye" })

local PlayerESPSection = ESPTab:CreateSection({ Name = "Player ESP" })

PlayerESPSection:Toggle({
    Name = "Enable ESP",
    Default = false,
    Callback = function(Value)
        ESPEnabled = Value
        if Value then startESP() else
            for _, d in pairs(Data) do hideAll(d) end
        end
        refreshStats()
    end
})

PlayerESPSection:Toggle({
    Name = "Show Name", Default = true,
    Callback = function(Value) SHOW_NAME = Value end
})

PlayerESPSection:Toggle({
    Name = "Show Health", Default = true,
    Callback = function(Value) SHOW_HEALTH = Value end
})

PlayerESPSection:Toggle({
    Name = "Show Distance", Default = true,
    Callback = function(Value) SHOW_DISTANCE = Value end
})

PlayerESPSection:Toggle({
    Name = "Show Weapon", Default = true,
    Callback = function(Value) SHOW_WEAPON = Value end
})

PlayerESPSection:Slider({
    Name = "Max Distance",
    Default = 2000, Min = 100, Max = 2000, Decimals = 0,
    Callback = function(Value) MAX_DISTANCE = Value end
})

local ZombieESPSection = ESPTab:CreateSection({ Name = "Zombie ESP" })

ZombieESPSection:Toggle({
    Name = "Enable Zombie ESP",
    Default = false,
    Callback = function(Value)
        ZOMBIE_ESP_ENABLED = Value
        if Value then startZombieESP() else
            for _, d in pairs(ZombieData) do hideZombie(d) end
        end
        refreshStats()
    end
})

ZombieESPSection:Slider({
    Name = "Zombie Max Distance",
    Default = 2000, Min = 100, Max = 2000, Decimals = 0,
    Callback = function(Value) ZOMBIE_MAX_DISTANCE = Value end
})

local CorpseESPSection = ESPTab:CreateSection({ Name = "Corpse ESP" })

CorpseESPSection:Toggle({
    Name = "Enable Corpse ESP",
    Default = false,
    Callback = function(Value)
        CORPSE_ESP_ENABLED = Value
        if Value then startCorpseESP() else
            for _, d in pairs(CorpseData) do hideCorpse(d) end
        end
        refreshStats()
    end
})

CorpseESPSection:Slider({
    Name = "Max Distance",
    Default = 2000, Min = 100, Max = 2000, Decimals = 0,
    Callback = function(Value) CORPSE_MAX_DISTANCE = Value end
})

local VehicleESPSection = ESPTab:CreateSection({ Name = "Vehicle ESP" })

VehicleESPSection:Toggle({
    Name = "Enable Vehicle ESP",
    Default = false,
    Callback = function(Value)
        VEHICLE_ESP_ENABLED = Value
        if Value then startVehicleESP() else
            for _, d in pairs(VehicleData) do hideVehicle(d) end
        end
        refreshStats()
    end
})

VehicleESPSection:Slider({
    Name = "Vehicle Max Distance",
    Default = 2000, Min = 100, Max = 2000, Decimals = 0,
    Callback = function(Value) VEHICLE_MAX_DISTANCE = Value end
})

local ColorsSection = ESPTab:CreateSection({ Name = "Colors" })

ColorsSection:Colorpicker({
    Name = "Player Box", Default = COLORS.Box,
    Callback = function(Color) applyPlayerColor("Box", Color) end
})

ColorsSection:Colorpicker({
    Name = "Player Name", Default = COLORS.Name,
    Callback = function(Color) applyPlayerColor("Name", Color) end
})

ColorsSection:Colorpicker({
    Name = "Player Health", Default = COLORS.Health,
    Callback = function(Color) applyPlayerColor("Health", Color) end
})

ColorsSection:Colorpicker({
    Name = "Player Weapon", Default = COLORS.Weapon,
    Callback = function(Color) applyPlayerColor("Weapon", Color) end
})

ColorsSection:Colorpicker({
    Name = "Distance", Default = COLORS.Distance,
    Callback = function(Color) applyDistanceColor(Color) end
})

ColorsSection:Colorpicker({
    Name = "Zombie", Default = COLORS.Zombie,
    Callback = function(Color) applyZombieColor(Color) end
})

ColorsSection:Colorpicker({
    Name = "Corpse", Default = COLORS.Corpse,
    Callback = function(Color) applyCorpseColor(Color) end
})

ColorsSection:Colorpicker({
    Name = "Vehicle", Default = COLORS.Vehicle,
    Callback = function(Color) applyVehicleColor(Color) end
})

-- 3) Gun Mods tab
local GunModsTab = Window:CreateTab({ Name = "Gun Mods", Icon = "sword" })
local GunModsSection = GunModsTab:CreateSection({ Name = "Gun Mods" })

GunModsSection:Toggle({
    Name = "No Recoil",
    Default = false,
    Callback = function(Value)
        GUNMODS.NoRecoil = Value
        refreshStats()
    end
})

GunModsSection:Toggle({
    Name = "No Camera Bob (Feel Step)",
    Default = false,
    Callback = function(Value)
        GUNMODS.NoFeelStep = Value
        refreshStats()
    end
})

GunModsSection:Toggle({
    Name = "No ADS Weight",
    Default = false,
    Callback = function(Value)
        GUNMODS.NoAdsWeight = Value
        refreshStats()
    end
})

GunModsSection:Toggle({
    Name = "No Spread",
    Default = false,
    Callback = function(Value)
        GUNMODS.NoSpread = Value
        refreshStats()
    end
})

-- 4) Settings tab
local SettingsTab = Window:CreateTab({ Name = "Settings", Icon = "settings" })

local InfoSection = SettingsTab:CreateSection({ Name = "Info" })

InfoSection:Paragraph({
    Name = "About",
    Text = "Infected Lands v5x - Silent Aim, ESP (Player / Zombie / Corpse / Vehicle), Gun Mods, and color customization."
})

local StatsStat = InfoSection:Stat({
    Name = "Active",
    Value = "Idle"
})

function refreshStats()
    local active = {}
    if SM_ENABLED then table.insert(active, "Silent Aim") end
    if ESPEnabled then table.insert(active, "Player ESP") end
    if ZOMBIE_ESP_ENABLED then table.insert(active, "Zombie ESP") end
    if CORPSE_ESP_ENABLED then table.insert(active, "Corpse ESP") end
    if VEHICLE_ESP_ENABLED then table.insert(active, "Vehicle ESP") end
    local gm = {}
    for k, v in pairs(GUNMODS) do if v then table.insert(gm, k) end end
    if #gm > 0 then table.insert(active, "Mods: " .. table.concat(gm, ",")) end
    local label = #active > 0 and table.concat(active, ", ") or "Idle"
    pcall(function() StatsStat:Set(label) end)
end

local MenuSection = SettingsTab:CreateSection({ Name = "Menu" })

local function toggleWindow()
    pcall(function()
        if Window.Visible == false then
            if Window.Show then Window:Show() else Window.Visible = true end
        else
            if Window.Hide then Window:Hide() else Window.Visible = false end
        end
    end)
end

local function setMenuKey(keyCode)
    MENU_KEY = keyCode or Enum.KeyCode.RightShift
    if menuKeyConnection then
        menuKeyConnection:Disconnect()
        menuKeyConnection = nil
    end
    menuKeyConnection = UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == MENU_KEY then
            toggleWindow()
        end
    end)
end

setMenuKey(Enum.KeyCode.RightShift)

MenuSection:Keybind({
    Name = "Menu Key",
    Default = Enum.KeyCode.RightShift,
    Mode = "Toggle",
    Callback = function(Value)
        if typeof(Value) == "EnumItem" and Value.EnumType == Enum.KeyCode then
            setMenuKey(Value)
        end
    end
})

refreshStats()

Slate:Notify({
    Title = "Infected Lands",
    Description = "Loaded.",
    Duration = 3,
    Tone = "Success"
})

wait(2)
Slate:Notify({
    Title = "Infected Lands - Update",
    Description = "Added Gunmods section may be a little buggy but still works",
    Duration = 8,
    Tone = "Success"
})
