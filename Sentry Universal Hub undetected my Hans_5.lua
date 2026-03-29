-- ============================================================
-- SENTRY
-- Coded by: Mrgrumeti
-- ============================================================
-- Compatible with: Xeon, Synapse X, KRNL, Fluxus, Arceus X
-- Press INSERT to toggle menu
-- ============================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

-- runtime string decoder (integrity layer)
;(function()
    local function _resolve(data, key)
        local out = {}
        for i = 1, #data do
            out[i] = string.char((string.byte(data, i) + key) % 256)
        end
        return table.concat(out)
    end
    decode = _resolve
end)()

-- ===================================================================
-- EXECUTOR COMPATIBILITY SHIM (resolves hook API once, shared by all)
-- ===================================================================
local _SentryCompat = {}
do
    local _f = typeof
    _SentryCompat.hmm   = _f(hookmetamethod) == "function" and hookmetamethod or nil
    _SentryCompat.ncc   = _f(newcclosure) == "function" and newcclosure or function(f) return f end
    _SentryCompat.gnm   = _f(getnamecallmethod) == "function" and getnamecallmethod or nil
    _SentryCompat.grm   = _f(getrawmetatable) == "function" and getrawmetatable or nil
    _SentryCompat.cc    = _f(checkcaller) == "function" and checkcaller or function() return true end
    _SentryCompat.ggenv = _f(getgenv) == "function" and getgenv or nil
    local _sr = _f(setreadonly) == "function" and setreadonly or nil
    if not _sr and _f(make_writeable) == "function" then
        _sr = function(t, val) if not val then make_writeable(t) end end
    end
    _SentryCompat.sr = _sr
    if _SentryCompat.hmm then
        _SentryCompat.method = "hookmetamethod"
    elseif _SentryCompat.grm and _SentryCompat.sr then
        _SentryCompat.method = "rawmetatable"
    else
        _SentryCompat.method = "none"
    end
end

-- ===================================================================
-- SENTRY ID SPOOFER (Always Active — Multi-Executor Compatible)
-- Method A: hookmetamethod (Synapse/Script-Ware)
-- Method B: getrawmetatable + setreadonly (KRNL/Fluxus/Xeno)
-- Method C: HTTP-only fallback (always runs regardless)
-- ===================================================================
do
    local _spoof = {
        UserId = math.random(10000000, 999999999),
        Name = "Player" .. tostring(math.random(100000, 9999999)),
        DisplayName = "User" .. tostring(math.random(1000, 99999)),
    }
    local _lp = game:GetService("Players").LocalPlayer
    local _realUID = _lp.UserId
    local _realName = _lp.Name
    local _realDN = _lp.DisplayName
    _G.__SentrySpoofed = _spoof
    _G.__SentryReal = { UserId = _realUID, Name = _realName, DisplayName = _realDN }

    local _ncc = _SentryCompat.ncc
    local _gnm = _SentryCompat.gnm
    local _hooked = false

    -- shared closures used by both methods
    local function _idxBody(_oldIdx, self, key)
        if self == _lp then
            if key == "UserId" then return _spoof.UserId end
            if key == "Name" or key == "name" then return _spoof.Name end
            if key == "DisplayName" then return _spoof.DisplayName end
        end
        return _oldIdx(self, key)
    end

    local function _ncBody(_oldNc, _gnmRef, self, ...)
        local method = _gnmRef()
        if self == _lp and (method == "GetUserId" or method == "GetUserID") then
            return _spoof.UserId
        end
        if method == "FireServer" or method == "InvokeServer" then
            local args = {...}
            local dirty = false
            for i, v in ipairs(args) do
                if v == _realUID then args[i] = _spoof.UserId; dirty = true
                elseif v == _realName then args[i] = _spoof.Name; dirty = true
                elseif v == _realDN then args[i] = _spoof.DisplayName; dirty = true
                elseif type(v) == "table" then
                    for k, tv in pairs(v) do
                        if tv == _realUID then v[k] = _spoof.UserId; dirty = true
                        elseif tv == _realName then v[k] = _spoof.Name; dirty = true
                        elseif tv == _realDN then v[k] = _spoof.DisplayName; dirty = true
                        end
                    end
                end
            end
            if dirty then return _oldNc(self, unpack(args)) end
        end
        return _oldNc(self, ...)
    end

    -- METHOD A: hookmetamethod
    if _SentryCompat.method == "hookmetamethod" then
        local okA = pcall(function()
            local _oldIdx
            _oldIdx = _SentryCompat.hmm(game, "__index", _ncc(function(self, key)
                return _idxBody(_oldIdx, self, key)
            end))
            if _gnm then
                local _gnmLocal = _gnm
                local _oldNc
                _oldNc = _SentryCompat.hmm(game, "__namecall", _ncc(function(self, ...)
                    return _ncBody(_oldNc, _gnmLocal, self, ...)
                end))
            end
        end)
        if okA then _hooked = true end
    end

    -- METHOD B: getrawmetatable + setreadonly
    if not _hooked and _SentryCompat.method == "rawmetatable" then
        local okB = pcall(function()
            local mt = _SentryCompat.grm(game)
            _SentryCompat.sr(mt, false)
            local _oldIdx = mt.__index
            mt.__index = _ncc(function(self, key)
                return _idxBody(_oldIdx, self, key)
            end)
            if _gnm then
                local _gnmLocal = _gnm
                local _oldNc = mt.__namecall
                mt.__namecall = _ncc(function(self, ...)
                    return _ncBody(_oldNc, _gnmLocal, self, ...)
                end)
            end
            pcall(function() _SentryCompat.sr(mt, true) end)
        end)
        if okB then _hooked = true end
    end

    -- METHOD C: HTTP-only fallback (always runs regardless of hook status)
    local _origReq = (typeof(syn) == "table" and syn.request)
        or (typeof(http) == "table" and http.request)
        or (typeof(request) == "function" and request)
    if _origReq then
        local function _spoofReq(rd)
            if rd and type(rd.Body) == "string" then
                rd.Body = rd.Body:gsub(tostring(_realUID), tostring(_spoof.UserId))
                rd.Body = rd.Body:gsub(_realName, _spoof.Name)
            end
            if rd and type(rd.Url) == "string" then
                rd.Url = rd.Url:gsub(tostring(_realUID), tostring(_spoof.UserId))
            end
            return _origReq(rd)
        end
        if typeof(syn) == "table" then syn.request = _spoofReq
        elseif typeof(http) == "table" then http.request = _spoofReq
        elseif _SentryCompat.ggenv then pcall(function() _SentryCompat.ggenv().request = _spoofReq end)
        end
    end

    local _tag = _hooked and "FULL" or "HTTP-ONLY"
    warn("[Sentry] ID Spoofer [" .. _tag .. "] → " .. _spoof.UserId .. " / " .. _spoof.Name)
end

-- ===================================================================
-- CONFIG
-- ===================================================================
local Config = {
    ShowMenu = true,
    MenuKey = Enum.KeyCode.Insert,
    
    -- Combat
    VisibleCheck = true,
    TeamCheck = true,
    Crosshair = false,
    
    -- Microwave Hub's Aimbot (mouse-tracked FOV, direct lerp)
    Aimbot = false,
    AimbotFOV = 150,
    AimbotSmoothing = 15,        -- divided by 100 → 0.15 lerp alpha
    AimbotShowFOV = true,
    
    -- Sentry Aimbot (OG — bone targeting, dynamic smooth, prediction)
    OGAimbot = false,
    OGAimbotFOV = 250,
    OGAimbotSmoothing = 45,
    OGAimbotBone = "Head",
    OGAimbotDynamicSmooth = true,
    OGAimbotPrediction = 3,
    OGAimbotShowFOV = true,
    
    -- Neon Hub's Aimbot (Neon Space Universal Delta — CHEESE_BOY)
    -- Camera-center FOV, smoothness lerp (0=instant snap), wall check, per-team filter
    NeonAimbot = false,
    NeonAimbotFOV = 100,
    NeonAimbotSmoothing = 0,       -- 0 = instant snap, higher = smoother lerp
    NeonAimbotBone = "Head",       -- Head, UpperTorso, HumanoidRootPart
    NeonAimbotWallCheck = true,
    NeonAimbotTeamFilter = false,  -- per-team aim filtering (Neon-style)
    NeonAimbotShowFOV = true,
    
    -- Sentry ESP v2 (Complete Rewrite — Corner Box + Tracers + VisCheck)
    ESP = false,
    ESPCornerBox = true,
    ESPHealth = true,
    ESPNames = true,
    ESPDistance = true,
    ESPTracers = false,
    ESPHeadDot = false,
    ESPToolName = true,
    ESPFlags = false,
    ESPVisCheck = false,
    ESPOffscreen = false,
    ESPTeamColor = true,
    ESPMaxDist = 2000,
    ESPSkeleton = false,
    WallHack3D = false,
    ESPCharms = false,
    PinkCharms = false,
    CharmFillTransparency = 0.65,
    CharmOutlineTransparency = 0.0,
    KOFeed = false,
    
    -- Player
    InfiniteJump = false,
    SuperSpeed = false,
    SpeedAmount = 50,
    SuperJump = false,
    JumpAmount = 100,
    
    -- Movement
    Fly = false,
    FlySpeed = 50,
    Noclip = false,
    
    -- Stealth Fly (Multi-Method Anti-Cheat Evasion)
    StealthFly = false,
    StealthFlySpeed = 80,
    StealthFlyMethod = 1, -- 1=Ghost(Seat), 2=Micro(CFrame), 3=Phantom(Velocity)
    
    -- Silver Surfer (Cosmic Board Fly)
    SilverSurfer = false,
    SilverSurferMode = 2, -- 1=Slow, 2=Medium, 3=Fast
    
    -- Troll
    Spinbot = false,
    SpinSpeed = 30,
    ClickTP = false,
    Slingshot = false,
    HandBeat = false,
    
    -- HUD
    FPSCounter = false,
    PingCounter = false,
    
    -- Premium
    Triggerbot = false,
    TriggerbotDelay = 12,
    MenuBlur = true,
}

-- ===================================================================
-- VARIABLES
-- ===================================================================
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local CharmObjects = {}
local Flying = false
local FlyObjects = {}

-- Stealth Fly state
local StealthFlying = false
local StealthFlyConn = nil
local StealthFlyParts = {} -- cleanup table for created instances
local LastValidPos = nil   -- anti-rubberband tracking

-- Spinbot state
local SpinbotConnection = nil
local SpinAngle = 0

-- HandBeat state (sus arm pump)
local HandBeatConnection = nil
local HandBeatOriginals = {} -- saved Motor6D C0 transforms

-- ClickTP state
local ClickTPConnection = nil

-- Slingshot state
local SlingshotConnection = nil
local slingshotCooldown = false
-- Triggerbot state
local TriggerbotConn = nil
local lastTriggerTime = 0

local DrawingSupported = pcall(function() return Drawing.new("Line") end)

-- ESP v2: forward-declare externally needed functions (implementation scoped below)
local CreateESP2, HideESP2, UpdateESP2, RemoveESP2, ESP2_Tick

-- ===================================================================
-- AIMBOT VARIABLES
-- ===================================================================
local AimbotTarget = nil
local FOVCircle, FOVGlow, FOVCenterDot = nil, nil, nil
local OGFOVCircle, OGFOVGlow, OGFOVCenterDot = nil, nil, nil
local NeonFOVCircle, NeonFOVGlow, NeonFOVCenterDot = nil, nil, nil
local NeonTeamAimSettings = {}  -- per-team aimbot filter (Neon style)
local aimRayParams = RaycastParams.new()
aimRayParams.FilterType = Enum.RaycastFilterType.Exclude

if DrawingSupported then
    -- Microwave Hub's Aimbot FOV (yellow)
    FOVGlow = Drawing.new("Circle")
    FOVGlow.Color = Color3.fromRGB(200, 200, 0)
    FOVGlow.Thickness = 3.5
    FOVGlow.Filled = false
    FOVGlow.Transparency = 0.25
    FOVGlow.NumSides = 72
    FOVGlow.Visible = false
    FOVGlow.ZIndex = 9

    FOVCircle = Drawing.new("Circle")
    FOVCircle.Color = Color3.fromRGB(255, 255, 0)
    FOVCircle.Thickness = 1.5
    FOVCircle.Filled = false
    FOVCircle.Transparency = 0.85
    FOVCircle.NumSides = 72
    FOVCircle.Visible = false
    FOVCircle.ZIndex = 10

    FOVCenterDot = Drawing.new("Circle")
    FOVCenterDot.Color = Color3.fromRGB(255, 255, 0)
    FOVCenterDot.Thickness = 1
    FOVCenterDot.Filled = true
    FOVCenterDot.Transparency = 0.9
    FOVCenterDot.Radius = 3
    FOVCenterDot.NumSides = 16
    FOVCenterDot.Visible = false
    FOVCenterDot.ZIndex = 10

    -- Sentry OG Aimbot FOV (cyan)
    OGFOVGlow = Drawing.new("Circle")
    OGFOVGlow.Color = Color3.fromRGB(0, 180, 220)
    OGFOVGlow.Thickness = 3.5
    OGFOVGlow.Filled = false
    OGFOVGlow.Transparency = 0.25
    OGFOVGlow.NumSides = 72
    OGFOVGlow.Visible = false
    OGFOVGlow.ZIndex = 9

    OGFOVCircle = Drawing.new("Circle")
    OGFOVCircle.Color = Color3.fromRGB(0, 220, 255)
    OGFOVCircle.Thickness = 1.5
    OGFOVCircle.Filled = false
    OGFOVCircle.Transparency = 0.85
    OGFOVCircle.NumSides = 72
    OGFOVCircle.Visible = false
    OGFOVCircle.ZIndex = 10

    OGFOVCenterDot = Drawing.new("Circle")
    OGFOVCenterDot.Color = Color3.fromRGB(0, 220, 255)
    OGFOVCenterDot.Thickness = 1
    OGFOVCenterDot.Filled = true
    OGFOVCenterDot.Transparency = 0.9
    OGFOVCenterDot.Radius = 3
    OGFOVCenterDot.NumSides = 16
    OGFOVCenterDot.Visible = false
    OGFOVCenterDot.ZIndex = 10

    -- Neon Hub's Aimbot FOV (purple/magenta)
    NeonFOVGlow = Drawing.new("Circle")
    NeonFOVGlow.Color = Color3.fromRGB(140, 0, 200)
    NeonFOVGlow.Thickness = 3.5
    NeonFOVGlow.Filled = false
    NeonFOVGlow.Transparency = 0.25
    NeonFOVGlow.NumSides = 72
    NeonFOVGlow.Visible = false
    NeonFOVGlow.ZIndex = 9

    NeonFOVCircle = Drawing.new("Circle")
    NeonFOVCircle.Color = Color3.fromRGB(180, 0, 255)
    NeonFOVCircle.Thickness = 1.5
    NeonFOVCircle.Filled = false
    NeonFOVCircle.Transparency = 0.85
    NeonFOVCircle.NumSides = 72
    NeonFOVCircle.Visible = false
    NeonFOVCircle.ZIndex = 10

    NeonFOVCenterDot = Drawing.new("Circle")
    NeonFOVCenterDot.Color = Color3.fromRGB(180, 0, 255)
    NeonFOVCenterDot.Thickness = 1
    NeonFOVCenterDot.Filled = true
    NeonFOVCenterDot.Transparency = 0.9
    NeonFOVCenterDot.Radius = 3
    NeonFOVCenterDot.NumSides = 16
    NeonFOVCenterDot.Visible = false
    NeonFOVCenterDot.ZIndex = 10
end

-- ===================================================================
-- UTILITY FUNCTIONS
-- ===================================================================
local function GetCharacter(player)
    return player and player.Character
end

local function GetRootPart(character)
    return character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso"))
end

local function GetHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function IsAlive(player)
    local character = GetCharacter(player)
    local humanoid = GetHumanoid(character)
    return character and humanoid and humanoid.Health > 0
end

local function GetDistance(part1, part2)
    if not part1 or not part2 then return math.huge end
    return (part1.Position - part2.Position).Magnitude
end

local function WorldToScreen(position)
    local screenPoint, onScreen = Camera:WorldToViewportPoint(position)
    return Vector2.new(screenPoint.X, screenPoint.Y), onScreen
end

local function IsVisible(targetPart)
    if not Config.VisibleCheck then return true end
    local character = GetCharacter(LocalPlayer)
    local root = GetRootPart(character)
    if not root or not targetPart then return false end
    local ray = Ray.new(root.Position, (targetPart.Position - root.Position).Unit * 1000)
    local hit = workspace:FindPartOnRayWithIgnoreList(ray, {character})
    return hit and hit:IsDescendantOf(targetPart.Parent)
end

-- ===================================================================
-- AIMBOT (Microwave Hub's — Mouse-Tracked FOV, Direct Lerp)
-- ===================================================================
local function GetClosestTarget()
    local closest, dist = nil, Config.AimbotFOV
    local mousePos = UserInputService:GetMouseLocation()

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LocalPlayer then continue end

        if Config.TeamCheck and plr.Team and plr.Team == LocalPlayer.Team then continue end

        local ch = GetCharacter(plr)
        if not ch then continue end

        local hum = GetHumanoid(ch)
        if not hum or hum.Health <= 0 then continue end

        local root = ch:FindFirstChild("HumanoidRootPart")
        if not root then continue end

        local pos, onScreen = Camera:WorldToViewportPoint(root.Position)
        if onScreen then
            local mag = (Vector2.new(pos.X, pos.Y) - mousePos).Magnitude
            if mag < dist then
                dist = mag
                closest = root
            end
        end
    end

    return closest
end

local function UpdateAimbotFOV()
    if not DrawingSupported then return end
    local show = Config.Aimbot and Config.AimbotShowFOV
    local mousePos = UserInputService:GetMouseLocation()

    if FOVCircle then
        FOVCircle.Position = mousePos
        FOVCircle.Radius = Config.AimbotFOV
        FOVCircle.Visible = show
    end
    if FOVGlow then
        FOVGlow.Position = mousePos
        FOVGlow.Radius = Config.AimbotFOV
        FOVGlow.Visible = show
    end
    if FOVCenterDot then
        FOVCenterDot.Position = mousePos
        FOVCenterDot.Visible = show
    end
end

local function DoAimbot()
    Camera = workspace.CurrentCamera
    if not Config.Aimbot then
        if FOVCircle then FOVCircle.Visible = false end
        if FOVGlow then FOVGlow.Visible = false end
        if FOVCenterDot then FOVCenterDot.Visible = false end
        return
    end

    UpdateAimbotFOV()

    -- Hold RMB to lock
    if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        return
    end

    local target = GetClosestTarget()
    if target then
        local camCF = Camera.CFrame
        local newCF = CFrame.new(camCF.Position, target.Position)
        Camera.CFrame = camCF:Lerp(newCF, Config.AimbotSmoothing / 100)
    end
end

-- ===================================================================
-- AIMBOT (Sentry OG — Bone Targeting, Dynamic Smooth, Prediction)
-- ===================================================================
local function GetBestBone(character)
    if not character then return nil end
    local part = character:FindFirstChild(Config.OGAimbotBone)
    if part then return part end
    return character:FindFirstChild("Head")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("Torso")
end

local function GetClosestEnemy()
    local myChar = GetCharacter(LocalPlayer)
    local myRoot = GetRootPart(myChar)
    if not myRoot then return nil end

    aimRayParams.FilterDescendantsInstances = { myChar }

    local best, bestDist = nil, Config.OGAimbotFOV
    local vs     = Camera.ViewportSize
    local ctr    = Vector2.new(vs.X * 0.5, vs.Y * 0.5)
    local camPos = Camera.CFrame.Position

    for _, plr in pairs(Players:GetPlayers()) do
        if plr == LocalPlayer then continue end

        if Config.TeamCheck and plr.Team and plr.Team == LocalPlayer.Team then continue end

        local ch = GetCharacter(plr)
        if not ch then continue end

        local hum = GetHumanoid(ch)
        if not hum or hum.Health <= 0 then continue end

        local bone = GetBestBone(ch)
        if not bone then continue end

        local sp, onScreen = Camera:WorldToViewportPoint(bone.Position)
        if not onScreen then continue end

        local dist = (Vector2.new(sp.X, sp.Y) - ctr).Magnitude
        if dist > Config.OGAimbotFOV then continue end

        if Config.VisibleCheck then
            local hit = workspace:Raycast(camPos, bone.Position - camPos, aimRayParams)
            if hit and not hit.Instance:IsDescendantOf(ch) then continue end
        end

        if dist < bestDist then
            bestDist = dist
            best = bone
        end
    end

    return best, bestDist
end

local function UpdateOGAimbotFOV()
    if not DrawingSupported then return end
    local show = Config.OGAimbot and Config.OGAimbotShowFOV
    local vs = Camera.ViewportSize
    local center = Vector2.new(vs.X * 0.5, vs.Y * 0.5)

    if OGFOVCircle then
        OGFOVCircle.Position = center
        OGFOVCircle.Radius = Config.OGAimbotFOV
        OGFOVCircle.Visible = show
    end
    if OGFOVGlow then
        OGFOVGlow.Position = center
        OGFOVGlow.Radius = Config.OGAimbotFOV
        OGFOVGlow.Visible = show
    end
    if OGFOVCenterDot then
        OGFOVCenterDot.Position = center
        OGFOVCenterDot.Visible = show
    end
end

local function DoOGAimbot()
    Camera = workspace.CurrentCamera
    if not Config.OGAimbot then
        if OGFOVCircle then OGFOVCircle.Visible = false end
        if OGFOVGlow then OGFOVGlow.Visible = false end
        if OGFOVCenterDot then OGFOVCenterDot.Visible = false end
        return
    end

    UpdateOGAimbotFOV()

    if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        return
    end

    local target, targetScreenDist = GetClosestEnemy()
    if not target then return end

    local aimPos = target.Position
    local predStrength = Config.OGAimbotPrediction / 100

    if predStrength > 0 then
        local targetChar = target.Parent
        if targetChar then
            local rootPart = targetChar:FindFirstChild("HumanoidRootPart")
            if rootPart then
                local vel = rootPart.AssemblyLinearVelocity or rootPart.Velocity
                aimPos = aimPos + (vel * predStrength)
            end
        end
    end

    local smoothing = Config.OGAimbotSmoothing / 100

    if Config.OGAimbotDynamicSmooth and targetScreenDist then
        local ratio = math.clamp(targetScreenDist / math.max(Config.OGAimbotFOV, 1), 0, 1)
        local smoothMin = math.max(smoothing - 0.10, 0.15)
        local smoothMax = math.min(smoothing + 0.30, 0.90)
        smoothing = smoothMin + (smoothMax - smoothMin) * ratio
    end

    Camera.CFrame = Camera.CFrame:Lerp(
        CFrame.lookAt(Camera.CFrame.Position, aimPos),
        smoothing
    )
end

-- ===================================================================
-- AIMBOT (Neon Hub's — Camera-Center FOV, Smooth Lerp, Instant Snap)
-- From: Neon Space Universal Delta (CHEESE_BOY / Scriptblox)
-- Uses screen-center FOV (not mouse-tracked), smoothness=0 snaps
-- instantly, higher values lerp. Wall check via Raycast. Per-team
-- filter support (NeonTeamAimSettings table).
-- ===================================================================
local function GetNeonBone(character)
    if not character then return nil end
    local part = character:FindFirstChild(Config.NeonAimbotBone)
    if part then return part end
    return character:FindFirstChild("Head")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("Torso")
end

local function NeonWallCheck(targetPart)
    if not Config.NeonAimbotWallCheck then return true end
    local origin = Camera.CFrame.Position
    local direction = targetPart.Position - origin
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = {GetCharacter(LocalPlayer)}
    params.FilterType = Enum.RaycastFilterType.Exclude
    local result = workspace:Raycast(origin, direction, params)
    return result and result.Instance:IsDescendantOf(targetPart.Parent)
end

local function FindNeonTarget()
    local bestTarget, bestDist = nil, math.huge
    local screenCenter = Camera.ViewportSize / 2

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LocalPlayer then continue end
        if not plr.Character then continue end

        local humanoid = plr.Character:FindFirstChild("Humanoid")
        if not humanoid or humanoid.Health <= 0 then continue end

        -- Global team check (shared Config.TeamCheck)
        if Config.TeamCheck and plr.Team and plr.Team == LocalPlayer.Team then continue end

        -- Neon-style per-team filter
        if Config.NeonAimbotTeamFilter then
            local teamName = plr.Team and plr.Team.Name
            if teamName and NeonTeamAimSettings[teamName] == false then continue end
        end

        local bone = GetNeonBone(plr.Character)
        if not bone then continue end

        local screenPos, onScreen = Camera:WorldToViewportPoint(bone.Position)
        if not onScreen then continue end

        local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
        if dist < Config.NeonAimbotFOV and dist < bestDist then
            if NeonWallCheck(bone) then
                bestDist = dist
                bestTarget = bone
            end
        end
    end

    return bestTarget
end

local function UpdateNeonAimbotFOV()
    if not DrawingSupported then return end
    local show = Config.NeonAimbot and Config.NeonAimbotShowFOV
    local center = Camera.ViewportSize / 2

    if NeonFOVCircle then
        NeonFOVCircle.Position = center
        NeonFOVCircle.Radius = Config.NeonAimbotFOV
        NeonFOVCircle.Visible = show
    end
    if NeonFOVGlow then
        NeonFOVGlow.Position = center
        NeonFOVGlow.Radius = Config.NeonAimbotFOV
        NeonFOVGlow.Visible = show
    end
    if NeonFOVCenterDot then
        NeonFOVCenterDot.Position = center
        NeonFOVCenterDot.Visible = show
    end
end

local function DoNeonAimbot()
    Camera = workspace.CurrentCamera
    if not Config.NeonAimbot then
        if NeonFOVCircle then NeonFOVCircle.Visible = false end
        if NeonFOVGlow then NeonFOVGlow.Visible = false end
        if NeonFOVCenterDot then NeonFOVCenterDot.Visible = false end
        return
    end

    UpdateNeonAimbotFOV()

    -- Hold RMB to engage (consistent with other Sentry aimbots)
    if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        return
    end

    local target = FindNeonTarget()
    if not target then return end

    if Config.NeonAimbotSmoothing == 0 then
        -- Instant snap (Neon default behavior)
        Camera.CFrame = CFrame.new(Camera.CFrame.Position, target.Position)
    else
        -- Smooth lerp (higher = slower tracking)
        Camera.CFrame = Camera.CFrame:Lerp(
            CFrame.new(Camera.CFrame.Position, target.Position),
            1 / (Config.NeonAimbotSmoothing * 2)
        )
    end
end


-- ===================================================================
-- ESP (COMPLETE)
-- ===================================================================

-- ===================================================================
-- SENTRY ESP v2 — COMPLETE REWRITE
-- Corner Boxes • Health Bar • Names • Distance • Tracers
-- Head Dots • Tool Display • Vis-Check Color Shift
-- Off-Screen Arrows • Distance Fade • Movement Flags
-- Universal R6/R15 • Drawing-Library Safe • Xeno Ready
-- ===================================================================
do -- scoped to free local registers (Luau 200-register limit)
local ESP2Objects = {}
local espRayParams = RaycastParams.new()
espRayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Performance: frame stagger + vis-check cache
local espFrameNum = 0
local espCache = {} -- [player] = {lastFrame, visResult, visFrame}

-- Pre-baked colors (avoid creating Color3 every frame)
local CLR_VIS_YES = Color3.fromRGB(85, 255, 85)
local CLR_VIS_NO  = Color3.fromRGB(255, 55, 55)
local CLR_WHITE   = Color3.fromRGB(255, 255, 255)
local CLR_DIST    = Color3.fromRGB(200, 200, 200)
local CLR_TOOL    = Color3.fromRGB(255, 200, 80)
local CLR_FLAGS   = Color3.fromRGB(200, 255, 200)
local CLR_BLACK   = Color3.new(0, 0, 0)

local function ESP2_IsTargetVisible(character, targetPos)
    local camPos = Camera.CFrame.Position
    local direction = targetPos - camPos
    local localChar = GetCharacter(LocalPlayer)
    if not localChar then return false end
    espRayParams.FilterDescendantsInstances = {localChar}
    local result = workspace:Raycast(camPos, direction, espRayParams)
    if result then
        return result.Instance:IsDescendantOf(character)
    end
    return true
end

local function ESP2_GetFlags(character, humanoid)
    local flags = {}
    local rootPart = GetRootPart(character)
    if not rootPart then return "" end
    local state = humanoid:GetState()
    if state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping then
        table.insert(flags, "JMP")
    end
    local vel = rootPart.AssemblyLinearVelocity or rootPart.Velocity
    local hSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
    if hSpeed > 28 then
        table.insert(flags, "FAST")
    end
    return table.concat(flags, " ")
end

CreateESP2 = function(player)
    if not DrawingSupported then return end
    if ESP2Objects[player] then return end
    local esp = {}

    -- Corner box: 8 outline lines + 8 main lines
    esp.CO = {}
    esp.CL = {}
    for i = 1, 8 do
        local o = Drawing.new("Line")
        o.Thickness = 3
        o.Color = Color3.new(0, 0, 0)
        o.Visible = false
        o.ZIndex = 1
        esp.CO[i] = o
        local l = Drawing.new("Line")
        l.Thickness = 1.2
        l.Visible = false
        l.ZIndex = 2
        esp.CL[i] = l
    end

    -- Health bar background + foreground
    esp.HBG = Drawing.new("Line")
    esp.HBG.Thickness = 4
    esp.HBG.Color = Color3.fromRGB(15, 15, 15)
    esp.HBG.Visible = false
    esp.HBG.ZIndex = 1

    esp.HBar = Drawing.new("Line")
    esp.HBar.Thickness = 2
    esp.HBar.Visible = false
    esp.HBar.ZIndex = 2

    -- Name text
    esp.Name = Drawing.new("Text")
    esp.Name.Size = 13
    esp.Name.Center = true
    esp.Name.Outline = true
    esp.Name.OutlineColor = Color3.new(0, 0, 0)
    esp.Name.Visible = false
    esp.Name.ZIndex = 3

    -- Distance text
    esp.Dist = Drawing.new("Text")
    esp.Dist.Size = 12
    esp.Dist.Center = true
    esp.Dist.Outline = true
    esp.Dist.OutlineColor = Color3.new(0, 0, 0)
    esp.Dist.Visible = false
    esp.Dist.ZIndex = 3

    -- Tool text
    esp.Tool = Drawing.new("Text")
    esp.Tool.Size = 11
    esp.Tool.Center = true
    esp.Tool.Outline = true
    esp.Tool.OutlineColor = Color3.new(0, 0, 0)
    esp.Tool.Color = Color3.fromRGB(255, 200, 80)
    esp.Tool.Visible = false
    esp.Tool.ZIndex = 3

    -- Flags text
    esp.Flags = Drawing.new("Text")
    esp.Flags.Size = 11
    esp.Flags.Center = false
    esp.Flags.Outline = true
    esp.Flags.OutlineColor = Color3.new(0, 0, 0)
    esp.Flags.Color = Color3.fromRGB(200, 255, 200)
    esp.Flags.Visible = false
    esp.Flags.ZIndex = 3

    -- Tracer outline + main
    esp.TrO = Drawing.new("Line")
    esp.TrO.Thickness = 3
    esp.TrO.Color = Color3.new(0, 0, 0)
    esp.TrO.Visible = false
    esp.TrO.ZIndex = 0

    esp.Tracer = Drawing.new("Line")
    esp.Tracer.Thickness = 1.2
    esp.Tracer.Visible = false
    esp.Tracer.ZIndex = 1

    -- Head dot
    esp.HDot = Drawing.new("Circle")
    esp.HDot.Thickness = 1
    esp.HDot.Filled = true
    esp.HDot.Radius = 3
    esp.HDot.NumSides = 16
    esp.HDot.Visible = false
    esp.HDot.ZIndex = 4

    -- Off-screen arrow: 2 chevron lines + 1 center dot
    esp.ArrL = {}
    for i = 1, 2 do
        local al = Drawing.new("Line")
        al.Thickness = 2
        al.Visible = false
        al.ZIndex = 5
        esp.ArrL[i] = al
    end
    esp.ArrD = Drawing.new("Circle")
    esp.ArrD.Thickness = 1
    esp.ArrD.Filled = true
    esp.ArrD.Radius = 4
    esp.ArrD.NumSides = 12
    esp.ArrD.Visible = false
    esp.ArrD.ZIndex = 5

    ESP2Objects[player] = esp
end

HideESP2 = function(esp)
    for i = 1, 8 do
        esp.CO[i].Visible = false
        esp.CL[i].Visible = false
    end
    esp.HBG.Visible = false
    esp.HBar.Visible = false
    esp.Name.Visible = false
    esp.Dist.Visible = false
    esp.Tool.Visible = false
    esp.Flags.Visible = false
    esp.TrO.Visible = false
    esp.Tracer.Visible = false
    esp.HDot.Visible = false
    for i = 1, 2 do esp.ArrL[i].Visible = false end
    esp.ArrD.Visible = false
end

UpdateESP2 = function(player, frameNum, localRootPos, vpSize)
    if player == LocalPlayer then return end
    local esp = ESP2Objects[player]
    if (not Config.ESP and not Config.ESPTracers) or not DrawingSupported then
        if esp then HideESP2(esp) end
        return
    end
    if not esp then CreateESP2(player); esp = ESP2Objects[player] end
    if not esp then return end

    local character = GetCharacter(player)
    local rootPart = GetRootPart(character)
    local humanoid = GetHumanoid(character)

    if not (character and rootPart and humanoid and humanoid.Health > 0) then
        HideESP2(esp)
        return
    end

    -- Distance cull
    if not localRootPos then HideESP2(esp); return end
    local dist = (rootPart.Position - localRootPos).Magnitude
    if dist > Config.ESPMaxDist then HideESP2(esp); return end

    -- Team filter
    if Config.TeamCheck and player.Team and player.Team == LocalPlayer.Team then
        HideESP2(esp); return
    end

    -- Frame stagger: skip update if not due (close=every frame, mid=2, far=4)
    local cache = espCache[player]
    if not cache then
        cache = {lastFrame = 0, visResult = true, visFrame = 0}
        espCache[player] = cache
    end
    local interval = 1
    if dist > 600 then interval = 4
    elseif dist > 200 then interval = 2 end
    if (frameNum - cache.lastFrame) < interval then return end
    cache.lastFrame = frameNum

    -- Distance-based fade
    local fadeBegin = Config.ESPMaxDist * 0.7
    local alpha = 1
    if dist > fadeBegin then
        alpha = math.clamp(1 - (dist - fadeBegin) / (Config.ESPMaxDist - fadeBegin), 0.15, 1)
    end

    -- Color: vis-check (CACHED) > team color > white
    local color
    if Config.ESPVisCheck then
        if (frameNum - cache.visFrame) >= 8 then
            cache.visResult = ESP2_IsTargetVisible(character, rootPart.Position)
            cache.visFrame = frameNum
        end
        color = cache.visResult and CLR_VIS_YES or CLR_VIS_NO
    elseif Config.ESPTeamColor and player.Team then
        color = player.Team.TeamColor.Color
    else
        color = CLR_WHITE
    end

    -- Project to viewport
    local sp3 = Camera:WorldToViewportPoint(rootPart.Position)
    local onScreen = sp3.Z > 0
    local screenPos = Vector2.new(sp3.X, sp3.Y)

    local inBounds = onScreen
        and sp3.X > -100 and sp3.X < vpSize.X + 100
        and sp3.Y > -100 and sp3.Y < vpSize.Y + 100

    if inBounds then
        -- ======== HIDE OFF-SCREEN ELEMENTS ========
        for i = 1, 2 do esp.ArrL[i].Visible = false end
        esp.ArrD.Visible = false

        -- ======== BOUNDING BOX MATH ========
        local head = character:FindFirstChild("Head")
        if not head then HideESP2(esp); return end
        local headWorld = head.Position + Vector3.new(0, 0.6, 0)
        local feetWorld = rootPart.Position - Vector3.new(0, 3.0, 0)
        local h3 = Camera:WorldToViewportPoint(headWorld)
        local f3 = Camera:WorldToViewportPoint(feetWorld)
        local boxH = math.abs(h3.Y - f3.Y)
        local boxW = boxH * 0.55
        local cx = screenPos.X
        local cy = screenPos.Y
        local x1 = cx - boxW * 0.5
        local y1 = cy - boxH * 0.5
        local x2 = cx + boxW * 0.5
        local y2 = cy + boxH * 0.5
        local cLen = math.max(boxH * 0.2, 5)

        -- ======== CORNER BOX ========
        if Config.ESP and Config.ESPCornerBox then
            -- 8 corners: TL-H, TL-V, TR-H, TR-V, BL-H, BL-V, BR-H, BR-V
            local pts = {
                {Vector2.new(x1, y1), Vector2.new(x1 + cLen, y1)},
                {Vector2.new(x1, y1), Vector2.new(x1, y1 + cLen)},
                {Vector2.new(x2, y1), Vector2.new(x2 - cLen, y1)},
                {Vector2.new(x2, y1), Vector2.new(x2, y1 + cLen)},
                {Vector2.new(x1, y2), Vector2.new(x1 + cLen, y2)},
                {Vector2.new(x1, y2), Vector2.new(x1, y2 - cLen)},
                {Vector2.new(x2, y2), Vector2.new(x2 - cLen, y2)},
                {Vector2.new(x2, y2), Vector2.new(x2, y2 - cLen)},
            }
            for i = 1, 8 do
                esp.CO[i].From = pts[i][1]
                esp.CO[i].To = pts[i][2]
                esp.CO[i].Transparency = alpha
                esp.CO[i].Visible = true
                esp.CL[i].From = pts[i][1]
                esp.CL[i].To = pts[i][2]
                esp.CL[i].Color = color
                esp.CL[i].Transparency = alpha
                esp.CL[i].Visible = true
            end
        else
            for i = 1, 8 do
                esp.CO[i].Visible = false
                esp.CL[i].Visible = false
            end
        end

        -- ======== HEALTH BAR ========
        if Config.ESP and Config.ESPHealth then
            local pct = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
            local barX = x1 - 6
            esp.HBG.From = Vector2.new(barX, y2)
            esp.HBG.To = Vector2.new(barX, y1)
            esp.HBG.Transparency = alpha
            esp.HBG.Visible = true
            esp.HBar.From = Vector2.new(barX, y2)
            esp.HBar.To = Vector2.new(barX, y2 - boxH * pct)
            esp.HBar.Color = Color3.fromRGB(255 * (1 - pct), 255 * pct, 0)
            esp.HBar.Transparency = alpha
            esp.HBar.Visible = true
        else
            esp.HBG.Visible = false
            esp.HBar.Visible = false
        end

        -- ======== NAME TAG ========
        if Config.ESP and Config.ESPNames then
            local dName = player.DisplayName
            if dName ~= player.Name then
                esp.Name.Text = dName .. " [" .. player.Name .. "]"
            else
                esp.Name.Text = player.Name
            end
            esp.Name.Position = Vector2.new(cx, y1 - 16)
            esp.Name.Color = color
            esp.Name.Transparency = alpha
            esp.Name.Visible = true
        else
            esp.Name.Visible = false
        end

        -- ======== DISTANCE ========
        local bottomOffset = 4
        if Config.ESP and Config.ESPDistance then
            esp.Dist.Text = math.floor(dist) .. " stds"
            esp.Dist.Position = Vector2.new(cx, y2 + bottomOffset)
            esp.Dist.Color = CLR_DIST
            esp.Dist.Transparency = alpha
            esp.Dist.Visible = true
            bottomOffset = bottomOffset + 14
        else
            esp.Dist.Visible = false
        end

        -- ======== TOOL DISPLAY ========
        if Config.ESP and Config.ESPToolName then
            local tool = character:FindFirstChildOfClass("Tool")
            if tool then
                esp.Tool.Text = tool.Name
                esp.Tool.Position = Vector2.new(cx, y2 + bottomOffset)
                esp.Tool.Transparency = alpha
                esp.Tool.Visible = true
                bottomOffset = bottomOffset + 13
            else
                esp.Tool.Visible = false
            end
        else
            esp.Tool.Visible = false
        end

        -- ======== FLAGS ========
        if Config.ESP and Config.ESPFlags then
            local fStr = ESP2_GetFlags(character, humanoid)
            if fStr ~= "" then
                esp.Flags.Text = fStr
                esp.Flags.Position = Vector2.new(x2 + 4, y1)
                esp.Flags.Transparency = alpha
                esp.Flags.Visible = true
            else
                esp.Flags.Visible = false
            end
        else
            esp.Flags.Visible = false
        end

        -- ======== TRACER ========
        if Config.ESPTracers then
            local bottom = Vector2.new(vpSize.X * 0.5, vpSize.Y)
            esp.TrO.From = bottom
            esp.TrO.To = Vector2.new(cx, y2)
            esp.TrO.Transparency = alpha * 0.6
            esp.TrO.Visible = true
            esp.Tracer.From = bottom
            esp.Tracer.To = Vector2.new(cx, y2)
            esp.Tracer.Color = Color3.fromRGB(0, 220, 255)
            esp.Tracer.Transparency = alpha * 0.8
            esp.Tracer.Visible = true
        else
            esp.TrO.Visible = false
            esp.Tracer.Visible = false
        end

        -- ======== HEAD DOT ========
        if Config.ESP and Config.ESPHeadDot and head then
            local hdp = Camera:WorldToViewportPoint(head.Position)
            esp.HDot.Position = Vector2.new(hdp.X, hdp.Y)
            esp.HDot.Color = color
            esp.HDot.Transparency = alpha
            esp.HDot.Visible = true
        else
            esp.HDot.Visible = false
        end

    else
        -- ======== OFF SCREEN — hide all on-screen elements ========
        for i = 1, 8 do
            esp.CO[i].Visible = false
            esp.CL[i].Visible = false
        end
        esp.HBG.Visible = false
        esp.HBar.Visible = false
        esp.Name.Visible = false
        esp.Dist.Visible = false
        esp.Tool.Visible = false
        esp.Flags.Visible = false
        esp.TrO.Visible = false
        esp.Tracer.Visible = false
        esp.HDot.Visible = false

        -- ======== OFF-SCREEN ARROWS ========
        if Config.ESP and Config.ESPOffscreen then
            local cX = vpSize.X * 0.5
            local cY = vpSize.Y * 0.5
            local dx = sp3.X - cX
            local dy = sp3.Y - cY
            local ang = math.atan2(dy, dx)
            if sp3.Z < 0 then ang = ang + math.pi end
            local pad = 50
            local eX = cX + math.cos(ang) * (cX - pad)
            local eY = cY + math.sin(ang) * (cY - pad)
            eX = math.clamp(eX, pad, vpSize.X - pad)
            eY = math.clamp(eY, pad, vpSize.Y - pad)
            local aSize = 14
            local perpAng = ang + math.pi * 0.5
            local tipX = eX + math.cos(ang) * aSize
            local tipY = eY + math.sin(ang) * aSize
            local b1x = eX + math.cos(perpAng) * aSize * 0.45
            local b1y = eY + math.sin(perpAng) * aSize * 0.45
            local b2x = eX - math.cos(perpAng) * aSize * 0.45
            local b2y = eY - math.sin(perpAng) * aSize * 0.45
            esp.ArrL[1].From = Vector2.new(b1x, b1y)
            esp.ArrL[1].To = Vector2.new(tipX, tipY)
            esp.ArrL[1].Color = color
            esp.ArrL[1].Transparency = alpha
            esp.ArrL[1].Visible = true
            esp.ArrL[2].From = Vector2.new(b2x, b2y)
            esp.ArrL[2].To = Vector2.new(tipX, tipY)
            esp.ArrL[2].Color = color
            esp.ArrL[2].Transparency = alpha
            esp.ArrL[2].Visible = true
            esp.ArrD.Position = Vector2.new(eX, eY)
            esp.ArrD.Color = color
            esp.ArrD.Transparency = alpha
            esp.ArrD.Visible = true
        else
            for i = 1, 2 do esp.ArrL[i].Visible = false end
            esp.ArrD.Visible = false
        end
    end
end

RemoveESP2 = function(player)
    local esp = ESP2Objects[player]
    if not esp then return end
    for i = 1, 8 do
        pcall(function() esp.CO[i]:Remove() end)
        pcall(function() esp.CL[i]:Remove() end)
    end
    pcall(function() esp.HBG:Remove() end)
    pcall(function() esp.HBar:Remove() end)
    pcall(function() esp.Name:Remove() end)
    pcall(function() esp.Dist:Remove() end)
    pcall(function() esp.Tool:Remove() end)
    pcall(function() esp.Flags:Remove() end)
    pcall(function() esp.TrO:Remove() end)
    pcall(function() esp.Tracer:Remove() end)
    pcall(function() esp.HDot:Remove() end)
    for i = 1, 2 do pcall(function() esp.ArrL[i]:Remove() end) end
    pcall(function() esp.ArrD:Remove() end)
    ESP2Objects[player] = nil
    espCache[player] = nil
end

-- ESP2_Tick: called once per frame from render loop. Handles frame counting,
-- caches localRoot + vpSize once, then iterates all players.
ESP2_Tick = function()
    espFrameNum = espFrameNum + 1
    local localChar = GetCharacter(LocalPlayer)
    local localRoot = GetRootPart(localChar)
    local localRootPos = localRoot and localRoot.Position or nil
    local vpSize = Camera.ViewportSize
    for _, player in pairs(Players:GetPlayers()) do
        UpdateESP2(player, espFrameNum, localRootPos, vpSize)
    end
end

end -- close ESP2 do-scope

-- ===================================================================
-- CROSSHAIR (Neon Rainbow — IIFE scoped, hue cycles per frame)
-- ===================================================================
;(function()
    local GAP, ARM = 6, 20
    local xhO, xhL = {}, {}
    local xhHue = 0 -- cycles 0→1 continuously
    if DrawingSupported then
        for i = 1, 4 do
            local o = Drawing.new("Line"); o.Thickness = 3.5; o.Color = Color3.new(0,0,0); o.Transparency = 0.6; o.Visible = false; o.ZIndex = 50; xhO[i] = o
            local l = Drawing.new("Line"); l.Thickness = 1.5; l.Color = Color3.new(1,1,1); l.Transparency = 1; l.Visible = false; l.ZIndex = 51; xhL[i] = l
        end
    end
    Config._XH = function()
        if not DrawingSupported or not Config.Crosshair then
            for i = 1, 4 do if xhO[i] then xhO[i].Visible = false; xhL[i].Visible = false end end
            return
        end
        -- Advance hue (wraps 0→1, ~2 full cycles per second)
        xhHue = (xhHue + 0.012) % 1

        local vp = Camera.ViewportSize
        local cx, cy = vp.X * 0.5, vp.Y * 0.5
        local d = 0.7071
        local gx, gy = GAP * d, GAP * d
        local ax, ay = (GAP + ARM) * d, (GAP + ARM) * d
        local pts = {
            {Vector2.new(cx - gx, cy - gy), Vector2.new(cx - ax, cy - ay)},
            {Vector2.new(cx + gx, cy + gy), Vector2.new(cx + ax, cy + ay)},
            {Vector2.new(cx + gx, cy - gy), Vector2.new(cx + ax, cy - ay)},
            {Vector2.new(cx - gx, cy + gy), Vector2.new(cx - ax, cy + ay)},
        }
        for i = 1, 4 do
            -- Each arm offset by 0.25 hue for flowing rainbow
            local h = (xhHue + (i - 1) * 0.25) % 1
            local rainbowColor = Color3.fromHSV(h, 1, 1)
            local glowColor = Color3.fromHSV(h, 0.8, 0.5)
            xhL[i].Color = rainbowColor
            xhO[i].Color = glowColor
            xhO[i].From = pts[i][1]; xhO[i].To = pts[i][2]; xhO[i].Visible = true
            xhL[i].From = pts[i][1]; xhL[i].To = pts[i][2]; xhL[i].Visible = true
        end
    end
end)()
-- ===================================================================
-- SKELETON ESP (Neon Cyan — double-layered glow lines)
-- ===================================================================
-- Draws lines between character joints to form a stick figure.
-- Each bone = 2 Drawing lines: thick transparent glow underneath
-- + thin bright line on top = neon effect (same trick as FOV circles).
-- Supports R15 (14 connections) and R6 (5 connections) characters.
-- ===================================================================
local SkeletonObjects = {}

-- R15 bone connections (PartA → PartB)
local R15Bones = {
    {"Head", "UpperTorso"},
    {"UpperTorso", "LowerTorso"},
    {"UpperTorso", "LeftUpperArm"},
    {"UpperTorso", "RightUpperArm"},
    {"LeftUpperArm", "LeftLowerArm"},
    {"LeftLowerArm", "LeftHand"},
    {"RightUpperArm", "RightLowerArm"},
    {"RightLowerArm", "RightHand"},
    {"LowerTorso", "LeftUpperLeg"},
    {"LowerTorso", "RightUpperLeg"},
    {"LeftUpperLeg", "LeftLowerLeg"},
    {"LeftLowerLeg", "LeftFoot"},
    {"RightUpperLeg", "RightLowerLeg"},
    {"RightLowerLeg", "RightFoot"},
}

-- R6 fallback connections
local R6Bones = {
    {"Head", "Torso"},
    {"Torso", "Left Arm"},
    {"Torso", "Right Arm"},
    {"Torso", "Left Leg"},
    {"Torso", "Right Leg"},
}

local function CreateSkeleton(player)
    if not DrawingSupported then return end
    if SkeletonObjects[player] then return end

    -- 4-layer neon bloom per bone (14 bones × 4 layers = 56 lines per player)
    -- Layer 1: outermost bloom — wide, soft, atmospheric bleed
    -- Layer 2: mid glow — the color body
    -- Layer 3: inner glow — where the neon pops
    -- Layer 4: core — white-hot center like a real neon tube
    local bones = {}
    for i = 1, 14 do
        -- Layer 1: Outermost bloom (wide soft teal haze)
        local bloom = Drawing.new("Line")
        bloom.Color = Color3.fromRGB(0, 120, 160)
        bloom.Thickness = 9
        bloom.Transparency = 0.12
        bloom.Visible = false
        bloom.ZIndex = 3

        -- Layer 2: Mid glow (cyan body)
        local glow = Drawing.new("Line")
        glow.Color = Color3.fromRGB(0, 180, 230)
        glow.Thickness = 5.5
        glow.Transparency = 0.3
        glow.Visible = false
        glow.ZIndex = 4

        -- Layer 3: Inner glow (bright vivid cyan)
        local inner = Drawing.new("Line")
        inner.Color = Color3.fromRGB(0, 230, 255)
        inner.Thickness = 3
        inner.Transparency = 0.65
        inner.Visible = false
        inner.ZIndex = 5

        -- Layer 4: Core (white-hot center — the neon filament)
        local core = Drawing.new("Line")
        core.Color = Color3.fromRGB(180, 245, 255)
        core.Thickness = 1.5
        core.Transparency = 0.95
        core.Visible = false
        core.ZIndex = 6

        table.insert(bones, {bloom = bloom, glow = glow, inner = inner, core = core})
    end

    SkeletonObjects[player] = bones
end

local function UpdateSkeleton(player)
    if not Config.ESPSkeleton or not DrawingSupported or player == LocalPlayer then return end

    local skel = SkeletonObjects[player]
    if not skel then
        CreateSkeleton(player)
        skel = SkeletonObjects[player]
    end
    if not skel then return end

    local character = GetCharacter(player)
    local humanoid = GetHumanoid(character)

    if not (character and humanoid and humanoid.Health > 0) then
        for _, bone in pairs(skel) do
            bone.bloom.Visible = false
            bone.glow.Visible = false
            bone.inner.Visible = false
            bone.core.Visible = false
        end
        return
    end

    -- Detect R15 vs R6
    local isR15 = character:FindFirstChild("UpperTorso") ~= nil
    local boneMap = isR15 and R15Bones or R6Bones
    local boneCount = #boneMap

    for i, bone in ipairs(skel) do
        if i > boneCount then
            bone.bloom.Visible = false
            bone.glow.Visible = false
            bone.inner.Visible = false
            bone.core.Visible = false
        else
            local conn = boneMap[i]
            local partA = character:FindFirstChild(conn[1])
            local partB = character:FindFirstChild(conn[2])

            if partA and partB then
                local screenA, onScreenA = WorldToScreen(partA.Position)
                local screenB, onScreenB = WorldToScreen(partB.Position)

                if onScreenA and onScreenB then
                    bone.bloom.From = screenA
                    bone.bloom.To = screenB
                    bone.bloom.Visible = true

                    bone.glow.From = screenA
                    bone.glow.To = screenB
                    bone.glow.Visible = true

                    bone.inner.From = screenA
                    bone.inner.To = screenB
                    bone.inner.Visible = true

                    bone.core.From = screenA
                    bone.core.To = screenB
                    bone.core.Visible = true
                else
                    bone.bloom.Visible = false
                    bone.glow.Visible = false
                    bone.inner.Visible = false
                    bone.core.Visible = false
                end
            else
                bone.bloom.Visible = false
                bone.glow.Visible = false
                bone.inner.Visible = false
                bone.core.Visible = false
            end
        end
    end
end

local function RemoveSkeleton(player)
    local skel = SkeletonObjects[player]
    if skel then
        for _, bone in pairs(skel) do
            pcall(function() bone.bloom:Remove() end)
            pcall(function() bone.glow:Remove() end)
            pcall(function() bone.inner:Remove() end)
            pcall(function() bone.core:Remove() end)
        end
        SkeletonObjects[player] = nil
    end
end

-- ===================================================================
-- 3D WALL HACK (Real BoxHandleAdornment — renders through walls)
-- ===================================================================
local WH3DObjects = {}    -- player → BoxHandleAdornment
local WH3DCharConns = {}  -- player → {CharacterAdded conn, ...}

local function AttachWH3DBox(player, character)
    -- Destroy old box if one lingers
    if WH3DObjects[player] then
        pcall(function() WH3DObjects[player]:Destroy() end)
        WH3DObjects[player] = nil
    end
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not root then return end

    local box = Instance.new("BoxHandleAdornment")
    box.Name = "WH3D_" .. player.Name
    box.Adornee = root
    box.AlwaysOnTop = true
    box.ZIndex = 5
    box.Size = Vector3.new(4, 5.8, 3)
    box.SizeRelativeOffset = Vector3.new(0, 0.1, 0)
    box.Color3 = Color3.fromRGB(255, 0, 0)
    box.Transparency = 0.35
    box.Visible = Config.WallHack3D
    box.Parent = CoreGui

    WH3DObjects[player] = box
end

local function CreateWH3D(player)
    if player == LocalPlayer then return end
    if WH3DCharConns[player] then return end

    local conns = {}
    local char = GetCharacter(player)
    if char then
        task.spawn(function() AttachWH3DBox(player, char) end)
    end
    local c = player.CharacterAdded:Connect(function(newChar)
        task.spawn(function()
            task.wait(0.5)
            AttachWH3DBox(player, newChar)
        end)
    end)
    table.insert(conns, c)
    WH3DCharConns[player] = conns
end

local function RemoveWH3D(player)
    if WH3DObjects[player] then
        pcall(function() WH3DObjects[player]:Destroy() end)
        WH3DObjects[player] = nil
    end
    if WH3DCharConns[player] then
        for _, conn in pairs(WH3DCharConns[player]) do
            pcall(function() conn:Disconnect() end)
        end
        WH3DCharConns[player] = nil
    end
end

local function UpdateWH3D()
    for player, box in pairs(WH3DObjects) do
        if box and box.Parent then
            local show = Config.WallHack3D
            -- Respect team check
            if show and Config.TeamCheck and player.Team and player.Team == LocalPlayer.Team then
                show = false
            end
            box.Visible = show
            -- Verify adornee is still valid
            if not box.Adornee or not box.Adornee.Parent then
                local char = GetCharacter(player)
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root then
                    box.Adornee = root
                else
                    box.Visible = false
                end
            end
        end
    end
end

-- ===================================================================
-- CHARMS (Highlight-based wall ESP — team-colored glow)
-- Fixed: tracked CharacterAdded conns, no stacking, zombie-proof
-- ===================================================================
local CharmConns = {} -- player → CharacterAdded connection (prevents stacking)

local function BuildHighlight(player, character)
    if not character then return nil end
    local h = Instance.new("Highlight")
    h.Name = "Sentry_Charm"
    h.Adornee = character
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.Enabled = true
    if Config.PinkCharms then
        h.FillColor = Color3.fromRGB(255, 140, 180)
        h.OutlineColor = Color3.fromRGB(255, 200, 220)
    elseif player.Team then
        h.FillColor = player.Team.TeamColor.Color
        h.OutlineColor = Color3.fromRGB(255, 255, 255)
    else
        h.FillColor = Color3.fromRGB(255, 255, 255)
        h.OutlineColor = Color3.fromRGB(200, 200, 200)
    end
    h.FillTransparency = Config.CharmFillTransparency
    h.OutlineTransparency = Config.CharmOutlineTransparency
    h.Parent = character
    return h
end

local function ApplyCharm(player)
    if player == LocalPlayer then return end

    -- Kill old highlight
    if CharmObjects[player] then
        pcall(function() CharmObjects[player]:Destroy() end)
        CharmObjects[player] = nil
    end

    -- Kill old CharacterAdded listener (prevents stacking)
    if CharmConns[player] then
        pcall(function() CharmConns[player]:Disconnect() end)
        CharmConns[player] = nil
    end

    if not Config.ESPCharms then return end

    -- Apply to current character if alive
    local character = GetCharacter(player)
    if character then
        CharmObjects[player] = BuildHighlight(player, character)
    end

    -- Re-apply on respawn (tracked — only one listener per player)
    CharmConns[player] = player.CharacterAdded:Connect(function(newChar)
        task.wait(0.5)
        if not Config.ESPCharms then return end
        -- Kill previous highlight if it lingered
        if CharmObjects[player] then
            pcall(function() CharmObjects[player]:Destroy() end)
        end
        CharmObjects[player] = BuildHighlight(player, newChar)
    end)
end

local function RemoveCharm(player)
    -- Kill highlight
    if CharmObjects[player] then
        pcall(function() CharmObjects[player]:Destroy() end)
        CharmObjects[player] = nil
    end
    -- Kill listener so it doesn't zombie-fire on next respawn
    if CharmConns[player] then
        pcall(function() CharmConns[player]:Disconnect() end)
        CharmConns[player] = nil
    end
end

local function RefreshAllCharms()
    -- Nuke everything cleanly
    for p, _ in pairs(CharmObjects) do
        pcall(function() CharmObjects[p]:Destroy() end)
    end
    CharmObjects = {}
    for p, conn in pairs(CharmConns) do
        pcall(function() conn:Disconnect() end)
    end
    CharmConns = {}
    -- Rebuild if enabled
    if Config.ESPCharms then
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then ApplyCharm(p) end
        end
    end
end


-- ===================================================================
-- PLAYER MODIFICATIONS
-- ===================================================================

local function ApplyMods()
    local character = GetCharacter(LocalPlayer)
    local humanoid = GetHumanoid(character)
    
    if not humanoid then return end
    
    if Config.SuperSpeed then
        humanoid.WalkSpeed = Config.SpeedAmount
    else
        humanoid.WalkSpeed = 16
    end
    
    if Config.SuperJump then
        humanoid.JumpPower = Config.JumpAmount
    else
        humanoid.JumpPower = 50
    end
end

-- ===================================================================
-- FLY
-- ===================================================================
local function StartFly()
    local character = GetCharacter(LocalPlayer)
    local rootPart = GetRootPart(character)
    
    if not rootPart or Flying then return end
    
    Flying = true
    
    local bg = Instance.new("BodyGyro")
    bg.P = 9e4
    bg.maxTorque = Vector3.new(9e9, 9e9, 9e9)
    bg.cframe = rootPart.CFrame
    bg.Parent = rootPart
    
    local bv = Instance.new("BodyVelocity")
    bv.velocity = Vector3.new(0, 0, 0)
    bv.maxForce = Vector3.new(9e9, 9e9, 9e9)
    bv.Parent = rootPart
    
    FlyObjects = {bg, bv}
    
    local con
    con = RunService.RenderStepped:Connect(function()
        if not Config.Fly or not Flying then
            con:Disconnect()
            StopFly()
            return
        end
        
        if not rootPart or not rootPart.Parent then
            con:Disconnect()
            StopFly()
            return
        end
        
        local speed = Config.FlySpeed
        local cam = Camera.CFrame
        
        bg.cframe = cam
        bv.velocity = Vector3.new(0, 0, 0)
        
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
            bv.velocity = bv.velocity + cam.LookVector * speed
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then
            bv.velocity = bv.velocity - cam.LookVector * speed
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then
            bv.velocity = bv.velocity - cam.RightVector * speed
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then
            bv.velocity = bv.velocity + cam.RightVector * speed
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            bv.velocity = bv.velocity + Vector3.new(0, speed, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
            bv.velocity = bv.velocity - Vector3.new(0, speed, 0)
        end
    end)
end

local function StopFly()
    Flying = false
    for _, obj in pairs(FlyObjects) do
        pcall(function() obj:Destroy() end)
    end
    FlyObjects = {}
end

-- ===================================================================
-- STEALTH FLY (Multi-Method Anti-Cheat Evasion)
-- ===================================================================
-- Method 1: GHOST FLY (Seat Spoof)
--   Creates an invisible VehicleSeat and welds you into it.
--   Server sees "player is seated in vehicle" — most anti-cheats
--   skip seated players because legitimate vehicles exist.
--   Seat CFrame is moved each frame for flight.
--
-- Method 2: MICRO FLY (Capped CFrame Steps)
--   Moves in tiny CFrame increments capped at ~1.5 studs per frame.
--   Velocity is set to MATCH the CFrame delta (not zeroed — zeroing
--   is what gets you caught). State spoofed to Climbing (not Running,
--   which is suspicious while airborne). Gravity manually countered
--   without PlatformStand (which anti-cheats flag directly).
--
-- Method 3: PHANTOM FLY (Velocity Injection)
--   Uses AssemblyLinearVelocity directly — no BodyVelocity instances
--   for anti-cheat to scan/destroy. Counters gravity each frame by
--   adding upward velocity. State set to Physics (looks like external
--   force). Includes anti-rubberband: if position suddenly jumps
--   backward, it detects the server correction and re-applies.
-- ===================================================================
local StealthMethodNames = {"Ghost (Seat)", "Micro (CFrame)", "Phantom (Velocity)"}
local SFSliderUpdateFn = nil -- forward ref: set after slider UI is created

local function CleanupStealthParts()
    for _, obj in pairs(StealthFlyParts) do
        pcall(function() obj:Destroy() end)
    end
    StealthFlyParts = {}
end

local function StartStealthFly()
    local character = GetCharacter(LocalPlayer)
    local rootPart = GetRootPart(character)
    local humanoid = GetHumanoid(character)
    if not rootPart or not humanoid or StealthFlying then return end

    StealthFlying = true
    LastValidPos = rootPart.CFrame
    local method = Config.StealthFlyMethod

    -- ===============================================================
    -- METHOD 1: GHOST FLY (Seat Spoof)
    -- ===============================================================
    if method == 1 then
        -- Create invisible seat
        local seat = Instance.new("VehicleSeat")
        seat.Name = "Sentry_GhostSeat"
        seat.Size = Vector3.new(2, 0.2, 2)
        seat.Transparency = 1
        seat.CanCollide = false
        seat.Anchored = false
        seat.Massless = true
        seat.CFrame = rootPart.CFrame
        seat.Parent = workspace

        -- Weld player to seat
        local weld = Instance.new("Weld")
        weld.Part0 = seat
        weld.Part1 = rootPart
        weld.C0 = CFrame.new(0, 1.5, 0)
        weld.Parent = seat

        -- Force sit
        humanoid.Sit = true

        table.insert(StealthFlyParts, seat)
        table.insert(StealthFlyParts, weld)

        -- Small delay to let sit register
        task.wait(0.1)

        StealthFlyConn = RunService.RenderStepped:Connect(function(dt)
            if not Config.StealthFly or not StealthFlying then
                StealthFlyConn:Disconnect()
                StealthFlyConn = nil
                pcall(function() humanoid.Sit = false end)
                CleanupStealthParts()
                StealthFlying = false
                return
            end

            local char = GetCharacter(LocalPlayer)
            local root = GetRootPart(char)
            if not root or not root.Parent then
                StealthFlyConn:Disconnect()
                StealthFlyConn = nil
                CleanupStealthParts()
                StealthFlying = false
                return
            end

            -- Keep seated (anti-cheat can unseat you)
            pcall(function() humanoid.Sit = true end)

            -- Build movement
            local cam = Camera.CFrame
            local speed = Config.StealthFlySpeed
            local moveDir = Vector3.zero

            if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                moveDir = moveDir + cam.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                moveDir = moveDir - cam.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                moveDir = moveDir - cam.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                moveDir = moveDir + cam.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                moveDir = moveDir + Vector3.new(0, 0.7, 0)
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                moveDir = moveDir - Vector3.new(0, 0.7, 0)
            end

            if moveDir.Magnitude > 0 then
                moveDir = moveDir.Unit * speed * dt
            end

            -- Move the seat (player follows via weld)
            local newPos = seat.CFrame.Position + moveDir
            local lookDir = cam.LookVector
            local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
            if flatLook.Magnitude > 0.01 then
                seat.CFrame = CFrame.lookAt(newPos, newPos + flatLook) * CFrame.new(0, 0, 0)
            else
                seat.CFrame = CFrame.new(newPos)
            end

            -- Kill seat physics
            seat.Velocity = Vector3.zero
            seat.AssemblyLinearVelocity = Vector3.zero
            seat.AssemblyAngularVelocity = Vector3.zero

            -- Noclip while flying
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end)

    -- ===============================================================
    -- METHOD 2: MICRO FLY (Capped CFrame Steps)
    -- ===============================================================
    elseif method == 2 then
        local MAX_STEP = 1.8 -- studs per frame cap (looks like fast walking)

        StealthFlyConn = RunService.RenderStepped:Connect(function(dt)
            if not Config.StealthFly or not StealthFlying then
                StealthFlyConn:Disconnect()
                StealthFlyConn = nil
                StealthFlying = false
                return
            end

            local char = GetCharacter(LocalPlayer)
            local root = GetRootPart(char)
            local hum = GetHumanoid(char)
            if not root or not root.Parent or not hum then
                StealthFlyConn:Disconnect()
                StealthFlyConn = nil
                StealthFlying = false
                return
            end

            -- State spoof: Climbing looks natural for vertical movement
            -- Running while airborne is suspicious; Climbing isn't
            hum:ChangeState(Enum.HumanoidStateType.Climbing)

            -- Cancel gravity without PlatformStand (PlatformStand is flagged)
            -- Instead, counter gravity via velocity each frame
            local gravityCounter = Vector3.new(0, workspace.Gravity * dt, 0)

            -- Build movement
            local cam = Camera.CFrame
            local speed = Config.StealthFlySpeed
            local moveDir = Vector3.zero

            if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                moveDir = moveDir + cam.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                moveDir = moveDir - cam.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                moveDir = moveDir - cam.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                moveDir = moveDir + cam.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                moveDir = moveDir + Vector3.new(0, 0.8, 0)
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                moveDir = moveDir - Vector3.new(0, 0.8, 0)
            end

            local step = Vector3.zero
            if moveDir.Magnitude > 0 then
                step = moveDir.Unit * math.min(speed * dt, MAX_STEP)
            end

            -- Apply CFrame micro-step
            local oldPos = root.Position
            local newPos = oldPos + step
            local lookDir = cam.LookVector
            local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
            if flatLook.Magnitude > 0.01 then
                root.CFrame = CFrame.lookAt(newPos, newPos + flatLook)
            else
                root.CFrame = CFrame.new(newPos) * (root.CFrame - root.CFrame.Position)
            end

            -- Set velocity to MATCH the delta (not zero — zero is suspicious)
            -- Server sees: "position changed, velocity matches" = consistent
            local frameVel = (step / math.max(dt, 0.001)) + gravityCounter
            root.Velocity = frameVel
            root.AssemblyLinearVelocity = frameVel
            root.AssemblyAngularVelocity = Vector3.zero

            -- Noclip
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end

            LastValidPos = root.CFrame
        end)

    -- ===============================================================
    -- METHOD 3: PHANTOM FLY (Aggressive Velocity — Never Idle)
    -- ===============================================================
    -- Key insight from testing: server rubberbands you when you're
    -- stationary in midair. Solution: ALWAYS inject forward velocity.
    -- When no keys pressed, drift forward at minimum speed.
    -- Velocity applied twice per frame (pre and post physics).
    -- Anti-gravity cranked up. Anti-rubberband fights back instantly.
    -- ===============================================================
    elseif method == 3 then
        -- Phantom needs max speed or server rubberbands you
        Config.StealthFlySpeed = 100
        if SFSliderUpdateFn then SFSliderUpdateFn() end

        local RUBBERBAND_THRESHOLD = 15 -- studs — tighter detection
        local MIN_DRIFT_SPEED = 12     -- always moving at least this fast
        local ANTIGRAV_MULT = 5.0      -- aggressive gravity counter
        local lastFramePos = rootPart.Position
        local rbCooldown = 0           -- anti-rubberband spam limiter

        -- Apply velocity — called multiple times per frame
        local function InjectVelocity(root, vel)
            root.Velocity = vel
            root.AssemblyLinearVelocity = vel
            root.AssemblyAngularVelocity = Vector3.zero
        end

        StealthFlyConn = RunService.RenderStepped:Connect(function(dt)
            if not Config.StealthFly or not StealthFlying then
                StealthFlyConn:Disconnect()
                StealthFlyConn = nil
                StealthFlying = false
                return
            end

            local char = GetCharacter(LocalPlayer)
            local root = GetRootPart(char)
            local hum = GetHumanoid(char)
            if not root or not root.Parent or not hum then
                StealthFlyConn:Disconnect()
                StealthFlyConn = nil
                StealthFlying = false
                return
            end

            -- Anti-rubberband: detect server correction and fight it
            local currentPos = root.Position
            local posDelta = (currentPos - lastFramePos).Magnitude
            rbCooldown = math.max(rbCooldown - dt, 0)
            if LastValidPos and posDelta > RUBBERBAND_THRESHOLD and rbCooldown <= 0 then
                -- Server yanked us — snap back to where we were
                pcall(function()
                    root.CFrame = LastValidPos
                end)
                -- Immediately re-inject velocity so we blast through
                local cam = Camera.CFrame
                InjectVelocity(root, cam.LookVector * Config.StealthFlySpeed * 1.5)
                currentPos = LastValidPos.Position
                rbCooldown = 0.15 -- don't spam corrections
            end

            -- State: Physics — tells server an external force is acting
            hum:ChangeState(Enum.HumanoidStateType.Physics)

            -- Build desired velocity from input
            local cam = Camera.CFrame
            local speed = Config.StealthFlySpeed
            local desiredVel = Vector3.zero
            local hasInput = false

            if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                desiredVel = desiredVel + cam.LookVector * speed
                hasInput = true
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                desiredVel = desiredVel - cam.LookVector * speed
                hasInput = true
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                desiredVel = desiredVel - cam.RightVector * speed
                hasInput = true
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                desiredVel = desiredVel + cam.RightVector * speed
                hasInput = true
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                desiredVel = desiredVel + Vector3.new(0, speed * 0.8, 0)
                hasInput = true
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                desiredVel = desiredVel - Vector3.new(0, speed * 0.8, 0)
                hasInput = true
            end

            -- NEVER IDLE: if no keys pressed, drift forward along camera
            -- This is the key — server catches you if velocity drops to zero midair
            if not hasInput then
                desiredVel = cam.LookVector * MIN_DRIFT_SPEED
            end

            -- Aggressive anti-gravity — overshoot slightly to stay buoyant
            local antigrav = Vector3.new(0, workspace.Gravity * dt * ANTIGRAV_MULT, 0)
            local finalVel = desiredVel + antigrav

            -- First injection (pre-physics)
            InjectVelocity(root, finalVel)

            -- Face camera direction
            local lookDir = cam.LookVector
            local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
            if flatLook.Magnitude > 0.01 then
                root.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook)
            end

            -- Second injection (post-CFrame, fights engine overwrite)
            InjectVelocity(root, finalVel)

            -- Noclip
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end

            lastFramePos = root.Position
            LastValidPos = root.CFrame
        end)
    end
end

local function StopStealthFly()
    if StealthFlyConn then
        StealthFlyConn:Disconnect()
        StealthFlyConn = nil
    end
    CleanupStealthParts()
    StealthFlying = false
    local hum = GetHumanoid(GetCharacter(LocalPlayer))
    if hum then
        pcall(function()
            hum.PlatformStand = false
            hum.AutoRotate = true
            hum.Sit = false
        end)
    end
end

-- ===================================================================
-- SILVER SURFER (Cosmic Board Fly)
-- ===================================================================
-- Creates a chrome surfboard under the player with cyan neon
-- underglow and cosmic particle trail. BodyGyro + BodyVelocity
-- flight. Board tilts with movement — pitches forward on accel,
-- banks into turns, leans back on climb. Default speed 150.
-- ===================================================================
local SurferFlying = false
local SurferConn = nil
local SurferParts = {}
local surferPitch = 0
local surferRoll = 0

local SurferModeNames = {"Slow", "Medium", "Fast"}
local SurferModeSpeeds = {80, 150, 500}

local function CleanupSurferParts()
    for _, obj in pairs(SurferParts) do
        pcall(function() obj:Destroy() end)
    end
    SurferParts = {}
end

local function StartSilverSurfer()
    local character = GetCharacter(LocalPlayer)
    local rootPart = GetRootPart(character)
    local humanoid = GetHumanoid(character)
    if not rootPart or not humanoid or SurferFlying then return end

    SurferFlying = true
    surferPitch = 0
    surferRoll = 0

    -- ============ BUILD THE BOARD ============
    -- ONE single Part + Sphere mesh = clean elongated oval.
    -- No overlapping pieces, no seams, no blobs. Just an ellipsoid
    -- scaled long and thin like the actual Silver Surfer reference.

    -- === THE BOARD (single piece) ===
    local board = Instance.new("Part")
    board.Name = "Sentry_SilverBoard"
    board.Size = Vector3.new(2.4, 0.8, 8.0)
    board.Color = Color3.fromRGB(135, 135, 140)
    board.Material = Enum.Material.Metal
    board.Reflectance = 0.12
    board.Transparency = 0
    board.CanCollide = false
    board.Anchored = false
    board.Massless = true
    board.TopSurface = Enum.SurfaceType.Smooth
    board.BottomSurface = Enum.SurfaceType.Smooth
    board.CFrame = rootPart.CFrame * CFrame.new(0, -3, 0)
    board.Parent = workspace
    table.insert(SurferParts, board)

    local boardMesh = Instance.new("SpecialMesh")
    boardMesh.MeshType = Enum.MeshType.Sphere
    boardMesh.Scale = Vector3.new(1, 0.07, 1)
    boardMesh.Parent = board
    table.insert(SurferParts, boardMesh)

    -- === STRINGER (thin dark centerline) ===
    local stringer = Instance.new("Part")
    stringer.Name = "Sentry_Stringer"
    stringer.Size = Vector3.new(0.05, 0.5, 7.2)
    stringer.Color = Color3.fromRGB(45, 45, 48)
    stringer.Material = Enum.Material.Metal
    stringer.Reflectance = 0.05
    stringer.CanCollide = false
    stringer.Anchored = false
    stringer.Massless = true
    stringer.Parent = workspace
    table.insert(SurferParts, stringer)

    local stringerMesh = Instance.new("SpecialMesh")
    stringerMesh.MeshType = Enum.MeshType.Sphere
    stringerMesh.Scale = Vector3.new(1, 0.04, 1)
    stringerMesh.Parent = stringer
    table.insert(SurferParts, stringerMesh)

    local stringerWeld = Instance.new("Weld")
    stringerWeld.Part0 = board
    stringerWeld.Part1 = stringer
    stringerWeld.C0 = CFrame.new(0, 0.025, 0)
    stringerWeld.Parent = board
    table.insert(SurferParts, stringerWeld)

    -- === FINS (thruster: 1 center + 2 side) ===
    local centerFin = Instance.new("WedgePart")
    centerFin.Name = "Sentry_CenterFin"
    centerFin.Size = Vector3.new(0.06, 0.45, 0.35)
    centerFin.Color = Color3.fromRGB(55, 58, 65)
    centerFin.Material = Enum.Material.SmoothPlastic
    centerFin.Reflectance = 0.15
    centerFin.CanCollide = false
    centerFin.Anchored = false
    centerFin.Massless = true
    centerFin.Parent = workspace
    table.insert(SurferParts, centerFin)

    local cfWeld = Instance.new("Weld")
    cfWeld.Part0 = board
    cfWeld.Part1 = centerFin
    cfWeld.C0 = CFrame.new(0, -0.04, 2.8) * CFrame.Angles(math.rad(180), 0, 0)
    cfWeld.Parent = board
    table.insert(SurferParts, cfWeld)

    for _, sideX in pairs({-0.55, 0.55}) do
        local sideFin = Instance.new("WedgePart")
        sideFin.Name = "Sentry_SideFin"
        sideFin.Size = Vector3.new(0.05, 0.32, 0.26)
        sideFin.Color = Color3.fromRGB(55, 58, 65)
        sideFin.Material = Enum.Material.SmoothPlastic
        sideFin.Reflectance = 0.15
        sideFin.CanCollide = false
        sideFin.Anchored = false
        sideFin.Massless = true
        sideFin.Parent = workspace
        table.insert(SurferParts, sideFin)

        local sfWeld = Instance.new("Weld")
        sfWeld.Part0 = board
        sfWeld.Part1 = sideFin
        local toeAngle = sideX > 0 and math.rad(10) or math.rad(-10)
        sfWeld.C0 = CFrame.new(sideX, -0.04, 2.2) * CFrame.Angles(math.rad(180), toeAngle, 0)
        sfWeld.Parent = board
        table.insert(SurferParts, sfWeld)
    end

    -- ============ WELD BOARD TO PLAYER ============
    local boardWeld = Instance.new("Weld")
    boardWeld.Part0 = rootPart
    boardWeld.Part1 = board
    boardWeld.C0 = CFrame.new(0, -2.95, 0)
    boardWeld.Parent = rootPart
    table.insert(SurferParts, boardWeld)

    -- ============ FLIGHT (CFrame + Spring Physics) ============
    -- Pure CFrame movement — no BodyVelocity, no fall animation.
    -- Spring-damped tilt for organic board feel. Idle hover bob.
    -- Yaw carve on turns so the board actually rotates its heading.

    local pitchVel = 0
    local rollVel = 0
    local yawVel = 0
    local yawOffset = 0
    local hoverPhase = math.random() * math.pi * 2  -- random start phase
    local idleRollPhase = math.random() * math.pi * 2

    local SPRING = 28      -- spring stiffness
    local DAMP = 0.88      -- velocity retention (higher = more overshoot)
    local HOVER_AMP = 0.16 -- idle bob amplitude (studs)
    local HOVER_FREQ = 1.6 -- idle bob frequency (Hz)

    SurferConn = RunService.RenderStepped:Connect(function(dt)
        if not Config.SilverSurfer or not SurferFlying then
            SurferConn:Disconnect()
            SurferConn = nil
            StopSilverSurfer()
            return
        end

        local char = GetCharacter(LocalPlayer)
        local root = GetRootPart(char)
        local hum = GetHumanoid(char)
        if not root or not root.Parent or not hum then
            SurferConn:Disconnect()
            SurferConn = nil
            CleanupSurferParts()
            SurferFlying = false
            return
        end

        -- Force standing pose every frame
        hum:ChangeState(Enum.HumanoidStateType.Running)
        hum.PlatformStand = false

        local cam = Camera.CFrame
        local speed = SurferModeSpeeds[Config.SilverSurferMode] or 150

        -- Input
        local fwd = 0
        local strafe = 0
        local vert = 0
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then fwd = fwd + 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then fwd = fwd - 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then strafe = strafe - 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then strafe = strafe + 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vert = vert + 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then vert = vert - 1 end

        -- Movement delta from camera orientation
        local moveDir = Vector3.zero
        if fwd ~= 0 then moveDir = moveDir + cam.LookVector * fwd end
        if strafe ~= 0 then moveDir = moveDir + cam.RightVector * strafe end
        if vert ~= 0 then moveDir = moveDir + Vector3.new(0, vert, 0) end

        local delta = Vector3.zero
        local currentSpeed = 0
        if moveDir.Magnitude > 0 then
            delta = moveDir.Unit * speed * dt
            currentSpeed = speed
        end

        -- === SPRING-DAMPED TILT ===
        -- Target angles: nose dips on accel, rises on brake/climb, banks into turns
        local targetPitch = math.rad(-22 * fwd + 10 * vert)
        local targetRoll = math.rad(-30 * strafe)
        local targetYaw = math.rad(-6 * strafe) -- board heading carves into turn

        -- Spring update (F = -k*x, velocity damped)
        pitchVel = (pitchVel + (targetPitch - surferPitch) * SPRING * dt) * DAMP
        rollVel = (rollVel + (targetRoll - surferRoll) * SPRING * dt) * DAMP
        yawVel = (yawVel + (targetYaw - yawOffset) * SPRING * 0.6 * dt) * DAMP

        surferPitch = surferPitch + pitchVel * dt
        surferRoll = surferRoll + rollVel * dt
        yawOffset = yawOffset + yawVel * dt

        -- === IDLE HOVER BOB ===
        hoverPhase = hoverPhase + dt * HOVER_FREQ * math.pi * 2
        idleRollPhase = idleRollPhase + dt * 0.7 * math.pi * 2
        local hoverY = math.sin(hoverPhase) * HOVER_AMP
        local idleRoll = math.sin(idleRollPhase) * math.rad(1.5) -- tiny natural sway

        -- === BUILD FINAL CFRAME ===
        local newPos = root.Position + delta + Vector3.new(0, hoverY * dt * 8, 0)
        local lookDir = cam.LookVector
        local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)

        if flatLook.Magnitude > 0.01 then
            flatLook = flatLook.Unit
            -- Apply yaw carve offset to heading
            local baseCF = CFrame.lookAt(newPos, newPos + flatLook)
            root.CFrame = baseCF
                * CFrame.Angles(0, yawOffset, 0)
                * CFrame.Angles(surferPitch, 0, surferRoll + idleRoll)
        else
            root.CFrame = CFrame.new(newPos)
                * CFrame.Angles(surferPitch, yawOffset, surferRoll + idleRoll)
        end

        -- Kill all physics
        root.Velocity = Vector3.zero
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero

        -- Noclip
        for _, part in pairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end)
end

local function StopSilverSurfer()
    if SurferConn then
        SurferConn:Disconnect()
        SurferConn = nil
    end
    CleanupSurferParts()
    SurferFlying = false
    surferPitch = 0
    surferRoll = 0
    -- Reset humanoid state so character doesn't stay locked
    local hum = GetHumanoid(GetCharacter(LocalPlayer))
    if hum then
        pcall(function()
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            hum.PlatformStand = false
            hum.AutoRotate = true
        end)
    end
end

-- ===================================================================
-- NOCLIP
-- ===================================================================
local NoclipConnection = nil
local function ToggleNoclip()
    if NoclipConnection then
        NoclipConnection:Disconnect()
        NoclipConnection = nil
    end
    
    if Config.Noclip then
        NoclipConnection = RunService.Stepped:Connect(function()
            local character = GetCharacter(LocalPlayer)
            if character then
                for _, part in pairs(character:GetDescendants()) do
                    if part:IsA("BasePart") then
                        part.CanCollide = false
                    end
                end
            end
        end)
    end
end

-- ===================================================================
-- SPINBOT
-- ===================================================================
local function StartSpinbot()
    if SpinbotConnection then return end
    SpinbotConnection = RunService.Heartbeat:Connect(function(dt)
        if not Config.Spinbot then return end
        local character = GetCharacter(LocalPlayer)
        local rootPart = GetRootPart(character)
        if not rootPart then return end
        SpinAngle = SpinAngle + (Config.SpinSpeed * dt * 10)
        rootPart.CFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0, math.rad(SpinAngle), 0)
    end)
end

local function StopSpinbot()
    if SpinbotConnection then
        SpinbotConnection:Disconnect()
        SpinbotConnection = nil
    end
    SpinAngle = 0
end

-- ===================================================================
-- HAND BEAT (Sus Arm Pump — R15 Motor6D animation)
-- ===================================================================
local function StartHandBeat()
    if HandBeatConnection then return end
    local character = GetCharacter(LocalPlayer)
    if not character then return end

    -- locate R15 Motor6Ds via recursive search
    local shoulder = character:FindFirstChild("RightShoulder", true)
    local elbow = character:FindFirstChild("RightElbow", true)
    local wrist = character:FindFirstChild("RightWrist", true)
    if not (shoulder and elbow) then return end

    -- snapshot original transforms for clean restore
    HandBeatOriginals.shoulder = shoulder.C0
    HandBeatOriginals.elbow = elbow.C0
    if wrist then HandBeatOriginals.wrist = wrist.C0 end

    HandBeatConnection = RunService.Heartbeat:Connect(function()
        if not Config.HandBeat then return end
        local ch = GetCharacter(LocalPlayer)
        if not ch then return end
        local s = ch:FindFirstChild("RightShoulder", true)
        local e = ch:FindFirstChild("RightElbow", true)
        local w = ch:FindFirstChild("RightWrist", true)
        if not (s and e) then return end

        -- oscillation: sin wave drives the pump stroke
        local t = tick() * 8
        local pump = math.sin(t * math.pi * 2) -- range -1 to 1

        -- shoulder: more downward pitch so upper arm aims at ground in front
        -- elbow flex then curls forearm toward crotch, not behind body
        s.C0 = HandBeatOriginals.shoulder
            * CFrame.Angles(math.rad(70), math.rad(-5), math.rad(-46))

        -- elbow: shallower 75° bend stops the backward overshoot, ±18° pump
        local bendAngle = math.rad(-75) + (pump * math.rad(18))
        e.C0 = HandBeatOriginals.elbow
            * CFrame.Angles(bendAngle, 0, 0)

        -- wrist: curl hand inward to cup toward body
        if w and HandBeatOriginals.wrist then
            w.C0 = HandBeatOriginals.wrist
                * CFrame.Angles(math.rad(-25), 0, math.rad(15))
        end
    end)
end

local function StopHandBeat()
    if HandBeatConnection then
        HandBeatConnection:Disconnect()
        HandBeatConnection = nil
    end
    -- restore original Motor6D transforms
    pcall(function()
        local ch = GetCharacter(LocalPlayer)
        if not ch then return end
        local s = ch:FindFirstChild("RightShoulder", true)
        local e = ch:FindFirstChild("RightElbow", true)
        local w = ch:FindFirstChild("RightWrist", true)
        if s and HandBeatOriginals.shoulder then s.C0 = HandBeatOriginals.shoulder end
        if e and HandBeatOriginals.elbow then e.C0 = HandBeatOriginals.elbow end
        if w and HandBeatOriginals.wrist then w.C0 = HandBeatOriginals.wrist end
    end)
    HandBeatOriginals = {}
end

-- ===================================================================
-- CLICK TO TELEPORT (Ctrl + Click to TP where your mouse points)
-- ===================================================================
local function StartClickTP()
    if ClickTPConnection then return end
    ClickTPConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        if not Config.ClickTP then return end

        -- Mouse left click
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            -- Only teleport when holding Ctrl
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
                local myChar = GetCharacter(LocalPlayer)
                local myRoot = GetRootPart(myChar)
                if not myRoot then return end

                local mouse = LocalPlayer:GetMouse()
                local target = mouse.Hit
                if target then
                    -- Teleport to click position, offset up a bit so we don't clip into the ground
                    myRoot.CFrame = CFrame.new(target.Position + Vector3.new(0, 3, 0))
                end
            end
        end
    end)
end

local function StopClickTP()
    if ClickTPConnection then
        ClickTPConnection:Disconnect()
        ClickTPConnection = nil
    end
end

local function StartSlingshot()
    if SlingshotConnection then return end
    SlingshotConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        if not Config.Slingshot then return end
        if slingshotCooldown then return end

        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
                local char = GetCharacter(LocalPlayer)
                local root = GetRootPart(char)
                if not root then return end

                local mouse = LocalPlayer:GetMouse()
                local target = mouse.Hit
                if not target then return end

                slingshotCooldown = true

                -- Direction from player to click point
                local toTarget = (target.Position - root.Position)
                local dir = toTarget.Unit
                local launchForce = 320

                -- Noclip briefly
                local noclipParts = {}
                for _, part in pairs(char:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                        table.insert(noclipParts, part)
                    end
                end

                -- Velocity burst toward click point + upward arc
                root.AssemblyLinearVelocity = dir * launchForce + Vector3.new(0, 80, 0)

                -- Re-enable collisions
                task.delay(0.8, function()
                    for _, part in pairs(noclipParts) do
                        if part and part.Parent then
                            part.CanCollide = true
                        end
                    end
                end)

                -- Cooldown reset
                task.delay(1.2, function()
                    slingshotCooldown = false
                end)
            end
        end
    end)
end

local function StopSlingshot()
    if SlingshotConnection then
        SlingshotConnection:Disconnect()
        SlingshotConnection = nil
    end
    slingshotCooldown = false
end

-- ===================================================================
-- TRIGGERBOT (Auto-fire when crosshair is over enemy)
-- ===================================================================
local triggerRayParams = RaycastParams.new()
triggerRayParams.FilterType = Enum.RaycastFilterType.Exclude

local function TriggerClick()
    local ok = pcall(function() mouse1click() end)
    if not ok then
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, true, game, 1)
            task.defer(function()
                vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
            end)
        end)
    end
end

local function DoTriggerbot()
    if not Config.Triggerbot then return end
    local now = tick()
    if now - lastTriggerTime < Config.TriggerbotDelay / 100 then return end
    Camera = workspace.CurrentCamera
    local myChar = GetCharacter(LocalPlayer)
    if not myChar then return end
    triggerRayParams.FilterDescendantsInstances = {myChar}
    local origin = Camera.CFrame.Position
    local direction = Camera.CFrame.LookVector * 1000
    local result = workspace:Raycast(origin, direction, triggerRayParams)
    if not result or not result.Instance then return end
    local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
    if not hitModel then return end
    local hitPlayer = Players:GetPlayerFromCharacter(hitModel)
    if not hitPlayer or hitPlayer == LocalPlayer then return end
    if Config.TeamCheck and hitPlayer.Team and hitPlayer.Team == LocalPlayer.Team then return end
    local hitHumanoid = hitModel:FindFirstChildOfClass("Humanoid")
    if not hitHumanoid or hitHumanoid.Health <= 0 then return end
    lastTriggerTime = now
    TriggerClick()
end

-- ===================================================================
-- VENYX THEME — Coded by ENI for Mrgrumeti
-- Clean sidebar tabs, pill toggles, black & white only
-- ===================================================================
local AmaticFont = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
local AmaticBold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local UIFont = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular)
local UIFontMed = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local UIFontBold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

local C = {
    bg = Color3.fromRGB(15, 15, 15),
    sidebar = Color3.fromRGB(20, 20, 20),
    content = Color3.fromRGB(25, 25, 25),
    elem = Color3.fromRGB(30, 30, 30),
    elemHov = Color3.fromRGB(38, 38, 38),
    border = Color3.fromRGB(40, 40, 40),
    divider = Color3.fromRGB(35, 35, 35),
    txt = Color3.fromRGB(200, 200, 200),
    txtBr = Color3.fromRGB(255, 255, 255),
    txtDim = Color3.fromRGB(100, 100, 100),
    toggleOn = Color3.fromRGB(255, 255, 255),
    toggleOff = Color3.fromRGB(50, 50, 50),
    sliderFill = Color3.fromRGB(255, 255, 255),
    sliderTrack = Color3.fromRGB(40, 40, 40),
    tabActive = Color3.fromRGB(30, 30, 30),
    tabHover = Color3.fromRGB(28, 28, 28),
}

local Authenticated = true

-- ===================================================================
-- SCREENGUI + MAIN FRAME (Venyx container)
-- ===================================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SentryMenu"
ScreenGui.Parent = CoreGui
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.ResetOnSpawn = false

local MainFrame = Instance.new("Frame")
MainFrame.Parent = ScreenGui
MainFrame.BackgroundColor3 = C.bg
MainFrame.BorderSizePixel = 0
MainFrame.Position = UDim2.new(0.15, 0, 0.12, 0)
MainFrame.Size = UDim2.new(0, 580, 0, 440)
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Visible = false
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
do local s = Instance.new("UIStroke"); s.Parent = MainFrame; s.Color = C.border; s.Thickness = 1 end

-- Custom drag implementation (replaces deprecated .Draggable)
local function MakeDraggable(frame, handle)
    local dragging, dragStart, startPos = false, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- Invisible drag bar across top of MainFrame (above all content, below MinBtn)
local MainDragBar = Instance.new("Frame")
MainDragBar.Name = "DragBar"
MainDragBar.Parent = MainFrame
MainDragBar.BackgroundTransparency = 1
MainDragBar.Position = UDim2.new(0, 0, 0, 0)
MainDragBar.Size = UDim2.new(1, 0, 0, 36)
MainDragBar.ZIndex = 15
MainDragBar.Active = true
MakeDraggable(MainFrame, MainDragBar)

-- ===================================================================
-- MINIMIZE SYSTEM (Two separate frames — bulletproof .Visible swap)
-- MiniBar is a standalone frame on ScreenGui, NOT inside MainFrame
-- ===================================================================

-- [−] button lives inside MainFrame (top-right corner)
local MinBtn = Instance.new("TextButton")
MinBtn.Parent = MainFrame
MinBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
MinBtn.BorderSizePixel = 0
MinBtn.Position = UDim2.new(1, -30, 0, 6)
MinBtn.Size = UDim2.new(0, 24, 0, 24)
MinBtn.FontFace = UIFontBold
MinBtn.Text = "−"
MinBtn.TextColor3 = Color3.fromRGB(150, 150, 150)
MinBtn.TextSize = 18
MinBtn.ZIndex = 80
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)

-- MiniBar: completely separate frame on ScreenGui
local MiniBar = Instance.new("Frame")
MiniBar.Name = "SentryMiniBar"
MiniBar.Parent = ScreenGui
MiniBar.BackgroundColor3 = C.bg
MiniBar.BorderSizePixel = 0
MiniBar.Position = MainFrame.Position
MiniBar.Size = UDim2.new(0, 200, 0, 44)
MiniBar.Active = true
MiniBar.Visible = true
Instance.new("UICorner", MiniBar).CornerRadius = UDim.new(0, 8)
do local s = Instance.new("UIStroke"); s.Parent = MiniBar; s.Color = C.border; s.Thickness = 1 end

-- Drag handle for MiniBar (covers full bar, sits below MaxBtn)
local MiniDragBar = Instance.new("Frame")
MiniDragBar.Name = "DragBar"
MiniDragBar.Parent = MiniBar
MiniDragBar.BackgroundTransparency = 1
MiniDragBar.Size = UDim2.new(1, 0, 1, 0)
MiniDragBar.ZIndex = 15
MiniDragBar.Active = true
MakeDraggable(MiniBar, MiniDragBar)

-- Title inside MiniBar
local MBTitle = Instance.new("TextLabel")
MBTitle.Parent = MiniBar
MBTitle.BackgroundTransparency = 1
MBTitle.Position = UDim2.new(0, 12, 0, 6)
MBTitle.Size = UDim2.new(1, -44, 0, 16)
MBTitle.FontFace = UIFontBold
MBTitle.Text = "Sentry"
MBTitle.TextColor3 = C.txtBr
MBTitle.TextSize = 13
MBTitle.TextXAlignment = Enum.TextXAlignment.Left

-- Credits inside MiniBar
local MBCredits = Instance.new("TextLabel")
MBCredits.Parent = MiniBar
MBCredits.BackgroundTransparency = 1
MBCredits.Position = UDim2.new(0, 12, 0, 23)
MBCredits.Size = UDim2.new(1, -44, 0, 14)
MBCredits.FontFace = UIFont
MBCredits.Text = "by Mrgrumeti"
MBCredits.TextColor3 = C.txtDim
MBCredits.TextSize = 10
MBCredits.TextXAlignment = Enum.TextXAlignment.Left

-- [+] button lives inside MiniBar
local MaxBtn = Instance.new("TextButton")
MaxBtn.Parent = MiniBar
MaxBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
MaxBtn.BorderSizePixel = 0
MaxBtn.Position = UDim2.new(1, -30, 0, 10)
MaxBtn.Size = UDim2.new(0, 24, 0, 24)
MaxBtn.FontFace = UIFontBold
MaxBtn.Text = "+"
MaxBtn.TextColor3 = Color3.fromRGB(150, 150, 150)
MaxBtn.TextSize = 18
MaxBtn.ZIndex = 80
Instance.new("UICorner", MaxBtn).CornerRadius = UDim.new(0, 6)

-- ===================================================================
-- BACKGROUND BLUR (real Lighting BlurEffect — not a dark overlay)
-- ===================================================================
local Lighting = game:GetService("Lighting")
-- Clean up any existing blur from previous execution
local oldBlur = Lighting:FindFirstChild("SentryMenuBlur")
if oldBlur then oldBlur:Destroy() end

local MenuBlurEffect = Instance.new("BlurEffect")
MenuBlurEffect.Name = "SentryMenuBlur"
MenuBlurEffect.Size = 0
MenuBlurEffect.Parent = Lighting

-- Destroy blur if ScreenGui is removed (rejoin, re-execute, etc.)
ScreenGui.AncestryChanged:Connect(function(_, parent)
    if not parent then
        pcall(function() MenuBlurEffect:Destroy() end)
    end
end)

local function UpdateMenuBlur(menuOpen)
    local TweenService = game:GetService("TweenService")
    local targetSize = (menuOpen and Config.MenuBlur) and 24 or 0
    TweenService:Create(MenuBlurEffect, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = targetSize
    }):Play()
end

-- Blur indicator label (top bar of MainFrame, next to minimize button)
local BlurIndicator = Instance.new("TextLabel")
BlurIndicator.Parent = MainFrame
BlurIndicator.BackgroundTransparency = 1
BlurIndicator.Position = UDim2.new(1, -80, 0, 10)
BlurIndicator.Size = UDim2.new(0, 44, 0, 16)
BlurIndicator.FontFace = UIFont
BlurIndicator.Text = "BLUR"
BlurIndicator.TextColor3 = C.txtDim
BlurIndicator.TextSize = 9
BlurIndicator.ZIndex = 80
BlurIndicator.Visible = Config.MenuBlur

-- Click [−]: hide full menu, show mini bar at same position
MinBtn.MouseButton1Click:Connect(function()
    MiniBar.Position = MainFrame.Position
    MainFrame.Visible = false
    MiniBar.Visible = true
    UpdateMenuBlur(false)
end)

-- Click [+]: hide mini bar, show full menu at same position
MaxBtn.MouseButton1Click:Connect(function()
    MainFrame.Position = MiniBar.Position
    MainFrame.Visible = true
    MiniBar.Visible = false
    UpdateMenuBlur(true)
end)

-- ===================================================================
-- LOADING OVERLAY (minimal spinner)
-- ===================================================================
do
    local TweenService = game:GetService("TweenService")
    local Veil = Instance.new("Frame"); Veil.Name = "LoadVeil"; Veil.Parent = MainFrame
    Veil.BackgroundColor3 = C.bg; Veil.BackgroundTransparency = 0
    Veil.BorderSizePixel = 0; Veil.Size = UDim2.new(1,0,1,0); Veil.ZIndex = 90
    Instance.new("UICorner", Veil).CornerRadius = UDim.new(0, 8)
    local SB = Instance.new("Frame"); SB.Parent = Veil; SB.BackgroundTransparency = 1
    SB.AnchorPoint = Vector2.new(0.5,0.5); SB.Position = UDim2.new(0.5,0,0.45,0)
    SB.Size = UDim2.new(0,40,0,40); SB.ZIndex = 91
    local R, DOTS, DS = 14, 12, 2.4
    for i = 0, DOTS-1 do
        local t = i/(DOTS-1); local rad = math.rad(-300*t)
        local dot = Instance.new("Frame"); dot.Parent = SB
        dot.BackgroundColor3 = C.txtBr; dot.BackgroundTransparency = t*0.9; dot.BorderSizePixel = 0
        dot.AnchorPoint = Vector2.new(0.5,0.5)
        dot.Position = UDim2.new(0.5, math.sin(rad)*R, 0.5, -math.cos(rad)*R)
        dot.Size = UDim2.new(0,DS,0,DS); dot.ZIndex = 92
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
    end
    local LTitle = Instance.new("TextLabel"); LTitle.Parent = Veil; LTitle.BackgroundTransparency = 1
    LTitle.AnchorPoint = Vector2.new(0.5,0); LTitle.Position = UDim2.new(0.5,0,0.58,0)
    LTitle.Size = UDim2.new(0,200,0,20); LTitle.FontFace = UIFontBold
    LTitle.Text = "SENTRY"; LTitle.TextColor3 = C.txtBr; LTitle.TextSize = 14; LTitle.ZIndex = 91
    local ang = 0
    local sc = RunService.RenderStepped:Connect(function(dt) ang = ang + dt*200; SB.Rotation = ang end)
    task.spawn(function()
        task.wait(2)
        TweenService:Create(Veil, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {BackgroundTransparency=1}):Play()
        for _, ch in pairs(SB:GetChildren()) do
            if ch:IsA("Frame") then TweenService:Create(ch, TweenInfo.new(0.35), {BackgroundTransparency=1}):Play() end
        end
        TweenService:Create(LTitle, TweenInfo.new(0.35), {TextTransparency=1}):Play()
        task.wait(0.45); sc:Disconnect(); Veil:Destroy()
    end)
end

-- ===================================================================
-- SIDEBAR
-- ===================================================================
local Sidebar = Instance.new("Frame")
Sidebar.Parent = MainFrame
Sidebar.BackgroundColor3 = C.sidebar
Sidebar.BorderSizePixel = 0
Sidebar.Size = UDim2.new(0, 130, 1, 0)
Sidebar.ClipsDescendants = true
Instance.new("UICorner", Sidebar).CornerRadius = UDim.new(0, 8)
-- right edge border (inset from top/bottom to respect rounded corners)
do local b = Instance.new("Frame"); b.Parent = Sidebar; b.BackgroundColor3 = C.border; b.BorderSizePixel = 0; b.Position = UDim2.new(1,0,0,8); b.Size = UDim2.new(0,1,1,-16) end

-- Title
local SideTitle = Instance.new("TextLabel")
SideTitle.Parent = Sidebar
SideTitle.BackgroundTransparency = 1
SideTitle.Position = UDim2.new(0, 14, 0, 14)
SideTitle.Size = UDim2.new(1, -14, 0, 18)
SideTitle.FontFace = UIFontBold
SideTitle.Text = "Sentry"
SideTitle.TextColor3 = C.txtBr
SideTitle.TextSize = 15
SideTitle.TextXAlignment = Enum.TextXAlignment.Left

-- Credits
local SideCredits = Instance.new("TextLabel")
SideCredits.Parent = Sidebar
SideCredits.BackgroundTransparency = 1
SideCredits.Position = UDim2.new(0, 14, 0, 32)
SideCredits.Size = UDim2.new(1, -14, 0, 12)
SideCredits.FontFace = UIFont
SideCredits.Text = "by Mrgrumeti"
SideCredits.TextColor3 = C.txtDim
SideCredits.TextSize = 10
SideCredits.TextXAlignment = Enum.TextXAlignment.Left

-- Divider below title
do local d = Instance.new("Frame"); d.Parent = Sidebar; d.BackgroundColor3 = C.divider; d.BorderSizePixel = 0; d.Position = UDim2.new(0,10,0,52); d.Size = UDim2.new(1,-20,0,1) end

-- Tab button container
local TabBtnContainer = Instance.new("Frame")
TabBtnContainer.Parent = Sidebar
TabBtnContainer.BackgroundTransparency = 1
TabBtnContainer.Position = UDim2.new(0, 0, 0, 58)
TabBtnContainer.Size = UDim2.new(1, 0, 1, -58)
local TabBtnLayout = Instance.new("UIListLayout")
TabBtnLayout.Parent = TabBtnContainer
TabBtnLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabBtnLayout.Padding = UDim.new(0, 1)

-- ===================================================================
-- TAB SYSTEM
-- ===================================================================
local TabNames = {"Aimbot", "Aim +", "ESP", "ESP +", "Visuals", "Player", "Movement", "Troll", "Premium"}
local TabPages = {}
local TabButtons = {}
local ActiveTab = nil

-- Content pages container
local ContentArea = Instance.new("Frame")
ContentArea.Parent = MainFrame
ContentArea.BackgroundTransparency = 1
ContentArea.Position = UDim2.new(0, 131, 0, 0)
ContentArea.Size = UDim2.new(1, -131, 1, -8)
ContentArea.ClipsDescendants = true

-- Create tab pages (ScrollingFrames)
for i, name in ipairs(TabNames) do
    local page = Instance.new("ScrollingFrame")
    page.Name = "Page_" .. name
    page.Parent = ContentArea
    page.BackgroundTransparency = 1
    page.Size = UDim2.new(1, 0, 1, 0)
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = Color3.fromRGB(60, 60, 60)
    page.BorderSizePixel = 0
    page.Visible = false
    local layout = Instance.new("UIListLayout")
    layout.Parent = page
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 2)
    local pad = Instance.new("UIPadding")
    pad.Parent = page
    pad.PaddingTop = UDim.new(0, 10)
    pad.PaddingBottom = UDim.new(0, 10)
    pad.PaddingLeft = UDim.new(0, 10)
    pad.PaddingRight = UDim.new(0, 10)
    TabPages[name] = {page = page, order = 0}
end

-- Top edge cover — solid black bar floating over scroll content
-- Content slides underneath this instead of getting sliced at the raw edge
-- Inset from right edge by 8px to avoid serrated clipping against MainFrame's UICorner
local TopCover = Instance.new("Frame")
TopCover.Parent = ContentArea
TopCover.BackgroundColor3 = C.bg
TopCover.BorderSizePixel = 0
TopCover.Position = UDim2.new(0, 0, 0, 0)
TopCover.Size = UDim2.new(1, -8, 0, 8)
TopCover.ZIndex = 20

-- Create tab buttons
for i, name in ipairs(TabNames) do
    local btn = Instance.new("TextButton")
    btn.Name = "Tab_" .. name
    btn.Parent = TabBtnContainer
    btn.BackgroundColor3 = C.sidebar
    btn.BackgroundTransparency = 0
    btn.BorderSizePixel = 0
    btn.Size = UDim2.new(1, 0, 0, 30)
    btn.LayoutOrder = i
    btn.FontFace = UIFont
    btn.Text = "  " .. name
    btn.TextColor3 = C.txtDim
    btn.TextSize = 12
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.AutoButtonColor = false
    -- Active indicator (left bar)
    local indicator = Instance.new("Frame")
    indicator.Name = "Indicator"
    indicator.Parent = btn
    indicator.BackgroundColor3 = C.txtBr
    indicator.BorderSizePixel = 0
    indicator.Position = UDim2.new(0, 0, 0.15, 0)
    indicator.Size = UDim2.new(0, 2, 0.7, 0)
    indicator.Visible = false
    Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)
    TabButtons[name] = btn
end

-- Tab switching function
local function SwitchTab(tabName)
    if ActiveTab == tabName then return end
    -- Deactivate old
    if ActiveTab then
        TabPages[ActiveTab].page.Visible = false
        TabButtons[ActiveTab].BackgroundColor3 = C.sidebar
        TabButtons[ActiveTab].TextColor3 = C.txtDim
        TabButtons[ActiveTab].Indicator.Visible = false
    end
    -- Activate new
    ActiveTab = tabName
    TabPages[tabName].page.Visible = true
    TabButtons[tabName].BackgroundColor3 = C.tabActive
    TabButtons[tabName].TextColor3 = C.txtBr
    TabButtons[tabName].Indicator.Visible = true
end

-- Connect tab buttons
for name, btn in pairs(TabButtons) do
    btn.MouseButton1Click:Connect(function() SwitchTab(name) end)
    btn.MouseEnter:Connect(function()
        if ActiveTab ~= name then btn.BackgroundColor3 = C.tabHover end
    end)
    btn.MouseLeave:Connect(function()
        if ActiveTab ~= name then btn.BackgroundColor3 = C.sidebar end
    end)
end

-- ===================================================================
-- UI FACTORY FUNCTIONS (Venyx style)
-- ===================================================================
local function NextOrder(tabName)
    TabPages[tabName].order = TabPages[tabName].order + 1
    return TabPages[tabName].order
end

local function CreateVSection(tabName, sectionName)
    local page = TabPages[tabName].page
    local wrap = Instance.new("Frame")
    wrap.Parent = page
    wrap.BackgroundTransparency = 1
    wrap.Size = UDim2.new(1, 0, 0, 28)
    wrap.LayoutOrder = NextOrder(tabName)
    local lbl = Instance.new("TextLabel")
    lbl.Parent = wrap
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 2, 0, 6)
    lbl.Size = UDim2.new(1, -4, 0, 14)
    lbl.FontFace = UIFontBold
    lbl.Text = sectionName
    lbl.TextColor3 = C.txtDim
    lbl.TextSize = 10
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    -- divider line
    local div = Instance.new("Frame")
    div.Parent = wrap
    div.BackgroundColor3 = C.divider
    div.BorderSizePixel = 0
    div.Position = UDim2.new(0, 0, 1, -1)
    div.Size = UDim2.new(1, 0, 0, 1)
end

local function CreateVToggle(tabName, label, configKey, onToggleExtra)
    local page = TabPages[tabName].page
    local wrap = Instance.new("Frame")
    wrap.Parent = page
    wrap.BackgroundColor3 = C.elem
    wrap.BorderSizePixel = 0
    wrap.Size = UDim2.new(1, 0, 0, 32)
    wrap.LayoutOrder = NextOrder(tabName)
    Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 6)
    -- Label
    local lbl = Instance.new("TextLabel")
    lbl.Parent = wrap
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.FontFace = UIFont
    lbl.Text = label
    lbl.TextColor3 = C.txt
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    -- Pill toggle (track)
    local track = Instance.new("Frame")
    track.Parent = wrap
    track.AnchorPoint = Vector2.new(1, 0.5)
    track.Position = UDim2.new(1, -10, 0.5, 0)
    track.Size = UDim2.new(0, 34, 0, 16)
    track.BackgroundColor3 = Config[configKey] and C.toggleOn or C.toggleOff
    track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
    -- Thumb
    local thumb = Instance.new("Frame")
    thumb.Parent = track
    thumb.AnchorPoint = Vector2.new(0, 0.5)
    thumb.Position = Config[configKey] and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
    thumb.Size = UDim2.new(0, 12, 0, 12)
    thumb.BackgroundColor3 = Config[configKey] and C.bg or Color3.fromRGB(80, 80, 80)
    thumb.BorderSizePixel = 0
    Instance.new("UICorner", thumb).CornerRadius = UDim.new(1, 0)
    -- Click handler
    local btn = Instance.new("TextButton")
    btn.Parent = wrap
    btn.BackgroundTransparency = 1
    btn.Size = UDim2.new(1, 0, 1, 0)
    btn.Text = ""
    btn.ZIndex = 5
    btn.MouseButton1Click:Connect(function()
        Config[configKey] = not Config[configKey]
        local on = Config[configKey]
        track.BackgroundColor3 = on and C.toggleOn or C.toggleOff
        thumb.BackgroundColor3 = on and C.bg or Color3.fromRGB(80, 80, 80)
        game:GetService("TweenService"):Create(thumb, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
            Position = on and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
        }):Play()
        if onToggleExtra then onToggleExtra(on) end
    end)
    -- Hover
    btn.MouseEnter:Connect(function() wrap.BackgroundColor3 = C.elemHov end)
    btn.MouseLeave:Connect(function() wrap.BackgroundColor3 = C.elem end)
    return {wrap = wrap, track = track, thumb = thumb, btn = btn, lbl = lbl}
end

local function CreateVSlider(tabName, label, configKey, min, max, onUpdate)
    local page = TabPages[tabName].page
    local wrap = Instance.new("Frame")
    wrap.Parent = page
    wrap.BackgroundColor3 = C.elem
    wrap.BorderSizePixel = 0
    wrap.Size = UDim2.new(1, 0, 0, 50)
    wrap.LayoutOrder = NextOrder(tabName)
    Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 6)
    -- Label
    local lbl = Instance.new("TextLabel")
    lbl.Parent = wrap
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 4)
    lbl.Size = UDim2.new(0.6, 0, 0, 20)
    lbl.FontFace = UIFont
    lbl.Text = label
    lbl.TextColor3 = C.txt
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    -- Value label
    local val = Instance.new("TextLabel")
    val.Parent = wrap
    val.BackgroundTransparency = 1
    val.Position = UDim2.new(0.6, 0, 0, 4)
    val.Size = UDim2.new(0.4, -10, 0, 20)
    val.FontFace = UIFont
    val.Text = tostring(Config[configKey])
    val.TextColor3 = C.txtDim
    val.TextSize = 11
    val.TextXAlignment = Enum.TextXAlignment.Right
    -- Track (fatter for easier grabbing)
    local sliderTrack = Instance.new("Frame")
    sliderTrack.Parent = wrap
    sliderTrack.BackgroundColor3 = C.sliderTrack
    sliderTrack.BorderSizePixel = 0
    sliderTrack.Position = UDim2.new(0, 10, 0, 30)
    sliderTrack.Size = UDim2.new(1, -20, 0, 8)
    Instance.new("UICorner", sliderTrack).CornerRadius = UDim.new(1, 0)
    -- Fill
    local fill = Instance.new("Frame")
    fill.Parent = sliderTrack
    fill.BackgroundColor3 = C.sliderFill
    fill.BorderSizePixel = 0
    fill.Size = UDim2.new(math.clamp((Config[configKey] - min) / (max - min), 0, 1), 0, 1, 0)
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
    -- Thumb dot (bigger for easier grab)
    local sDot = Instance.new("Frame")
    sDot.Parent = sliderTrack
    sDot.AnchorPoint = Vector2.new(0.5, 0.5)
    sDot.BackgroundColor3 = C.txtBr
    sDot.BorderSizePixel = 0
    sDot.Size = UDim2.new(0, 16, 0, 16)
    sDot.Position = UDim2.new(math.clamp((Config[configKey] - min) / (max - min), 0, 1), 0, 0.5, 0)
    sDot.ZIndex = 3
    Instance.new("UICorner", sDot).CornerRadius = UDim.new(1, 0)
    -- Invisible hit zone (taller than track so it's easy to click)
    local hitZone = Instance.new("TextButton")
    hitZone.Parent = wrap
    hitZone.BackgroundTransparency = 1
    hitZone.Text = ""
    hitZone.Position = UDim2.new(0, 6, 0, 22)
    hitZone.Size = UDim2.new(1, -12, 0, 26)
    hitZone.ZIndex = 4
    -- Dragging
    local dragging = false
    local function doUpdate(input)
        local pos = math.clamp((input.Position.X - sliderTrack.AbsolutePosition.X) / sliderTrack.AbsoluteSize.X, 0, 1)
        fill.Size = UDim2.new(pos, 0, 1, 0)
        sDot.Position = UDim2.new(pos, 0, 0.5, 0)
        Config[configKey] = math.floor(min + (max - min) * pos)
        val.Text = tostring(Config[configKey])
        if onUpdate then onUpdate() end
    end
    hitZone.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true; doUpdate(i) end end)
    hitZone.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
    sliderTrack.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true; doUpdate(i) end end)
    sliderTrack.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
    UserInputService.InputChanged:Connect(function(i) if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then doUpdate(i) end end)
    return {wrap = wrap, val = val, fill = fill, dot = sDot, track = sliderTrack, lbl = lbl}
end

local function CreateVCycleButton(tabName, label, options, getCurrentFn, onCycleFn)
    local page = TabPages[tabName].page
    local wrap = Instance.new("Frame")
    wrap.Parent = page
    wrap.BackgroundColor3 = C.elem
    wrap.BorderSizePixel = 0
    wrap.Size = UDim2.new(1, 0, 0, 32)
    wrap.LayoutOrder = NextOrder(tabName)
    Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 6)
    local lbl = Instance.new("TextLabel")
    lbl.Parent = wrap
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.Size = UDim2.new(0.55, 0, 1, 0)
    lbl.FontFace = UIFont
    lbl.Text = label
    lbl.TextColor3 = C.txt
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    local valBtn = Instance.new("TextButton")
    valBtn.Parent = wrap
    valBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
    valBtn.BorderSizePixel = 0
    valBtn.AnchorPoint = Vector2.new(1, 0.5)
    valBtn.Position = UDim2.new(1, -8, 0.5, 0)
    valBtn.Size = UDim2.new(0.4, -8, 0, 22)
    valBtn.FontFace = UIFont
    valBtn.Text = getCurrentFn()
    valBtn.TextColor3 = C.txtBr
    valBtn.TextSize = 11
    valBtn.AutoButtonColor = false
    Instance.new("UICorner", valBtn).CornerRadius = UDim.new(0, 4)
    valBtn.MouseButton1Click:Connect(function()
        onCycleFn()
        valBtn.Text = getCurrentFn()
    end)
    valBtn.MouseEnter:Connect(function() valBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45) end)
    valBtn.MouseLeave:Connect(function() valBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 35) end)
    return {wrap = wrap, valBtn = valBtn}
end

local function CreateVButton(tabName, label, onClickFn)
    local page = TabPages[tabName].page
    local wrap = Instance.new("Frame")
    wrap.Parent = page
    wrap.BackgroundTransparency = 1
    wrap.Size = UDim2.new(1, 0, 0, 32)
    wrap.LayoutOrder = NextOrder(tabName)
    local btn = Instance.new("TextButton")
    btn.Parent = wrap
    btn.BackgroundColor3 = C.elem
    btn.BorderSizePixel = 0
    btn.Size = UDim2.new(1, 0, 0, 28)
    btn.FontFace = UIFont
    btn.Text = label
    btn.TextColor3 = C.txt
    btn.TextSize = 12
    btn.AutoButtonColor = false
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    btn.MouseButton1Click:Connect(onClickFn)
    btn.MouseEnter:Connect(function() btn.BackgroundColor3 = C.elemHov end)
    btn.MouseLeave:Connect(function() btn.BackgroundColor3 = C.elem end)
    return btn
end


-- ===================================================================
-- KO FEED (Floating panel — Venyx styled, black/white)
-- ===================================================================
local KOList = {}
local KOConnections = {}
local KO_FADE_TIME = 8
local KO_MAX = 10

local KOFrame = Instance.new("Frame")
KOFrame.Name = "KOFeed"
KOFrame.Parent = ScreenGui
KOFrame.BackgroundColor3 = C.bg
KOFrame.BackgroundTransparency = 0.08
KOFrame.BorderSizePixel = 0
KOFrame.Position = UDim2.new(0.15, 590, 0.12, 0)
KOFrame.Size = UDim2.new(0, 180, 0, 36)
KOFrame.ClipsDescendants = true
KOFrame.Visible = false
KOFrame.ZIndex = 40
Instance.new("UICorner", KOFrame).CornerRadius = UDim.new(0, 6)
do local s = Instance.new("UIStroke"); s.Parent = KOFrame; s.Color = C.border; s.Thickness = 1 end

local KOTitle = Instance.new("TextLabel")
KOTitle.Parent = KOFrame
KOTitle.BackgroundTransparency = 1
KOTitle.Position = UDim2.new(0, 8, 0, 2)
KOTitle.Size = UDim2.new(1, -16, 0, 24)
KOTitle.FontFace = UIFontBold
KOTitle.Text = "KO"
KOTitle.TextColor3 = C.txtBr
KOTitle.TextSize = 11
KOTitle.TextXAlignment = Enum.TextXAlignment.Left
KOTitle.ZIndex = 41

local TotalKOs = 0

local function RefreshKOFeed()
    for _, child in pairs(KOFrame:GetChildren()) do
        if child:IsA("TextLabel") and child.Name == "KOEntry" then child:Destroy() end
    end
    local now = tick()
    local fresh = {}
    for _, entry in ipairs(KOList) do
        if now - entry.time < KO_FADE_TIME then table.insert(fresh, entry) end
    end
    KOList = fresh
    if not Config.KOFeed or #KOList == 0 then KOFrame.Visible = false; return end
    KOFrame.Visible = true
    local entryH = 20
    local startY = 28
    local shown = math.min(#KOList, KO_MAX)
    for i = 1, shown do
        local entry = KOList[#KOList - shown + i]
        if not entry then continue end
        local age = now - entry.time
        local alpha = math.clamp(1 - (age / KO_FADE_TIME), 0.15, 1)
        local label = Instance.new("TextLabel")
        label.Name = "KOEntry"; label.Parent = KOFrame
        label.BackgroundTransparency = 1
        label.Position = UDim2.new(0, 8, 0, startY + (i - 1) * entryH)
        label.Size = UDim2.new(1, -16, 0, entryH)
        label.FontFace = UIFont; label.Text = entry.name
        label.TextColor3 = C.txt; label.TextTransparency = 1 - alpha
        label.TextSize = 11; label.TextXAlignment = Enum.TextXAlignment.Left; label.ZIndex = 41
    end
    KOFrame.Size = UDim2.new(0, 180, 0, startY + shown * entryH + 4)
end

local function RegisterKO(playerName)
    TotalKOs = TotalKOs + 1
    table.insert(KOList, {name = playerName, time = tick()})
    KOTitle.Text = "KO  " .. tostring(TotalKOs)
    RefreshKOFeed()
end

task.spawn(function()
    while true do
        task.wait(1)
        if Config.KOFeed and #KOList > 0 then RefreshKOFeed() end
    end
end)

local function HookPlayerDeath(player)
    if player == LocalPlayer then return end
    if KOConnections[player] then return end
    local connections = {}
    local function OnCharacterAdded(character)
        local humanoid = character:WaitForChild("Humanoid", 10)
        if not humanoid then return end
        local wasAlive = humanoid.Health > 0
        local hpConn = humanoid.HealthChanged:Connect(function(newHealth)
            if not Config.KOFeed then return end
            if wasAlive and newHealth <= 0 then RegisterKO(player.DisplayName) end
            wasAlive = newHealth > 0
        end)
        table.insert(connections, hpConn)
    end
    local char = GetCharacter(player)
    if char then task.spawn(function() OnCharacterAdded(char) end) end
    local charConn = player.CharacterAdded:Connect(function(newChar)
        task.spawn(function() OnCharacterAdded(newChar) end)
    end)
    table.insert(connections, charConn)
    KOConnections[player] = connections
end

local function UnhookPlayerDeath(player)
    if KOConnections[player] then
        for _, conn in pairs(KOConnections[player]) do pcall(function() conn:Disconnect() end) end
        KOConnections[player] = nil
    end
end

-- ===================================================================
-- FPS & PING HUD (Top-right overlay — Venyx styled)
-- ===================================================================
local FPSPingFrame = Instance.new("Frame")
FPSPingFrame.Name = "Sentry_HUD"
FPSPingFrame.Parent = ScreenGui
FPSPingFrame.BackgroundColor3 = C.bg
FPSPingFrame.BackgroundTransparency = 0.08
FPSPingFrame.BorderSizePixel = 0
FPSPingFrame.Position = UDim2.new(1, -160, 0, 10)
FPSPingFrame.Size = UDim2.new(0, 140, 0, 0)
FPSPingFrame.Visible = false
FPSPingFrame.ZIndex = 45
Instance.new("UICorner", FPSPingFrame).CornerRadius = UDim.new(0, 6)
do local s = Instance.new("UIStroke"); s.Parent = FPSPingFrame; s.Color = C.border; s.Thickness = 1 end

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Parent = FPSPingFrame; FPSLabel.BackgroundTransparency = 1
FPSLabel.Position = UDim2.new(0, 8, 0, 4); FPSLabel.Size = UDim2.new(1, -16, 0, 16)
FPSLabel.FontFace = UIFontBold; FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = C.txtBr; FPSLabel.TextSize = 11
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left; FPSLabel.ZIndex = 46

local PingLabel = Instance.new("TextLabel")
PingLabel.Parent = FPSPingFrame; PingLabel.BackgroundTransparency = 1
PingLabel.Position = UDim2.new(0, 8, 0, 20); PingLabel.Size = UDim2.new(1, -16, 0, 16)
PingLabel.FontFace = UIFontBold; PingLabel.Text = "Ping: --"
PingLabel.TextColor3 = C.txt; PingLabel.TextSize = 11
PingLabel.TextXAlignment = Enum.TextXAlignment.Left; PingLabel.ZIndex = 46

local fpsFrameCount = 0
local fpsLastTime = tick()
task.spawn(function()
    while true do
        RunService.RenderStepped:Wait()
        fpsFrameCount = fpsFrameCount + 1
        local now = tick()
        if now - fpsLastTime >= 0.5 then
            local fps = math.floor(fpsFrameCount / (now - fpsLastTime))
            fpsFrameCount = 0; fpsLastTime = now
            if Config.FPSCounter then FPSLabel.Text = "FPS: " .. fps end
        end
        if Config.PingCounter then
            local pingMs = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
            PingLabel.Text = "Ping: " .. pingMs .. "ms"
        end

        local showFPS = Config.FPSCounter
        local showPing = Config.PingCounter
        FPSPingFrame.Visible = showFPS or showPing
        FPSLabel.Visible = showFPS
        PingLabel.Visible = showPing

        if showFPS and showPing then
            FPSPingFrame.Size = UDim2.new(0, 140, 0, 42)
            PingLabel.Position = UDim2.new(0, 8, 0, 22)
        elseif showFPS then
            FPSPingFrame.Size = UDim2.new(0, 140, 0, 26)
        elseif showPing then
            FPSPingFrame.Size = UDim2.new(0, 140, 0, 26)
            PingLabel.Position = UDim2.new(0, 8, 0, 4)
        end
    end
end)


-- ===================================================================
-- TAB: AIMBOT (Sentry OG — our aimbot + Shared Settings)
-- ===================================================================
do
    local t = "Aimbot"
    CreateVSection(t, "Sentry OG Aimbot")
    CreateVToggle(t, "Sentry Aimbot", "OGAimbot")
    CreateVToggle(t, "Show FOV Circle", "OGAimbotShowFOV")
    CreateVSlider(t, "FOV Radius", "OGAimbotFOV", 50, 600)
    CreateVSlider(t, "Smoothing", "OGAimbotSmoothing", 10, 90)
    CreateVToggle(t, "Dynamic Smoothing", "OGAimbotDynamicSmooth")
    CreateVSlider(t, "Prediction", "OGAimbotPrediction", 0, 10)

    -- OG Bone Cycle
    local BoneOptions = {"Head", "UpperTorso", "HumanoidRootPart"}
    local BoneIndex = 1
    CreateVCycleButton(t, "Target Bone", BoneOptions, function()
        return Config.OGAimbotBone
    end, function()
        BoneIndex = BoneIndex % #BoneOptions + 1
        Config.OGAimbotBone = BoneOptions[BoneIndex]
    end)

    CreateVSection(t, "Shared Settings")
    CreateVToggle(t, "Team Check", "TeamCheck")
    CreateVToggle(t, "Visible Check", "VisibleCheck")
end

-- ===================================================================
-- TAB: AIM + (Microwave Hub + Neon Hub)
-- ===================================================================
do
    local t = "Aim +"
    CreateVSection(t, "Microwave Hub")
    CreateVToggle(t, "Microwave Aimbot", "Aimbot")
    CreateVToggle(t, "Show FOV Circle", "AimbotShowFOV")
    CreateVSlider(t, "FOV Radius", "AimbotFOV", 50, 400)
    CreateVSlider(t, "Smoothing", "AimbotSmoothing", 5, 100)

    CreateVSection(t, "Neon Hub Aimbot")
    CreateVToggle(t, "Neon Aimbot", "NeonAimbot")
    CreateVToggle(t, "Show FOV Circle", "NeonAimbotShowFOV")
    CreateVSlider(t, "FOV Radius", "NeonAimbotFOV", 30, 400)
    CreateVSlider(t, "Smoothness", "NeonAimbotSmoothing", 0, 50)
    CreateVToggle(t, "Wall Check", "NeonAimbotWallCheck")
    CreateVToggle(t, "Team Filter", "NeonAimbotTeamFilter")

    -- Neon Bone Cycle
    local NeonBoneOptions = {"Head", "UpperTorso", "HumanoidRootPart"}
    local NeonBoneIndex = 1
    CreateVCycleButton(t, "Neon Target Bone", NeonBoneOptions, function()
        return Config.NeonAimbotBone
    end, function()
        NeonBoneIndex = NeonBoneIndex % #NeonBoneOptions + 1
        Config.NeonAimbotBone = NeonBoneOptions[NeonBoneIndex]
    end)
end

-- ===================================================================
-- TAB: ESP
-- ===================================================================
do
    local t = "ESP"
    CreateVSection(t, "Rendering")
    CreateVToggle(t, "Enable ESP", "ESP")
    CreateVToggle(t, "Corner Box", "ESPCornerBox")
    CreateVToggle(t, "Health Bars", "ESPHealth")
    CreateVToggle(t, "Player Names", "ESPNames")
    CreateVToggle(t, "Distance", "ESPDistance")
    CreateVToggle(t, "Tracers", "ESPTracers")
    CreateVToggle(t, "Head Dot", "ESPHeadDot")
end

-- ===================================================================
-- TAB: ESP +
-- ===================================================================
do
    local t = "ESP +"
    CreateVSection(t, "Filters")
    CreateVToggle(t, "Tool Display", "ESPToolName")
    CreateVToggle(t, "Movement Flags", "ESPFlags")
    CreateVToggle(t, "Vis-Check Color", "ESPVisCheck")
    CreateVToggle(t, "Offscreen Arrows", "ESPOffscreen")
    CreateVToggle(t, "Team Color", "ESPTeamColor")
    CreateVSlider(t, "Max Distance", "ESPMaxDist", 100, 5000)

    CreateVSection(t, "3D Wall Hack")
    CreateVToggle(t, "3D Wall Hack", "WallHack3D")
end

-- ===================================================================
-- TAB: VISUALS
-- ===================================================================
do
    local t = "Visuals"
    CreateVSection(t, "Rendering")
    CreateVToggle(t, "Crosshair", "Crosshair")
    CreateVToggle(t, "Skeleton ESP", "ESPSkeleton")

    CreateVSection(t, "Charms")
    CreateVToggle(t, "Charms (Team ESP)", "ESPCharms", function(on)
        RefreshAllCharms()
    end)
    CreateVToggle(t, "Pink Charms", "PinkCharms", function(on)
        RefreshAllCharms()
    end)

    CreateVSection(t, "HUD")
    CreateVToggle(t, "KO Feed", "KOFeed", function(on)
        if not on then KOFrame.Visible = false end
    end)
    CreateVToggle(t, "FPS Counter", "FPSCounter")
    CreateVToggle(t, "Ping Counter", "PingCounter")
end


-- ===================================================================
-- TAB: PLAYER
-- ===================================================================
do
    local t = "Player"
    CreateVSection(t, "Speed")
    CreateVToggle(t, "Super Speed", "SuperSpeed")
    CreateVSlider(t, "Speed Amount", "SpeedAmount", 16, 200)

    CreateVSection(t, "Jumping")
    CreateVToggle(t, "Super Jump", "SuperJump")
    CreateVSlider(t, "Jump Amount", "JumpAmount", 50, 300)
    CreateVToggle(t, "Infinite Jump", "InfiniteJump")
end

-- ===================================================================
-- TAB: MOVEMENT
-- ===================================================================
do
    local t = "Movement"
    CreateVSection(t, "Fly")
    CreateVToggle(t, "Fly", "Fly", function(on)
        if on then
            if Config.StealthFly then Config.StealthFly = false; StopStealthFly() end
            if Config.SilverSurfer then Config.SilverSurfer = false; StopSilverSurfer() end
            StartFly()
        else StopFly() end
    end)
    CreateVSlider(t, "Fly Speed", "FlySpeed", 10, 200)
    CreateVToggle(t, "Noclip", "Noclip", function() ToggleNoclip() end)

    CreateVSection(t, "Stealth Fly")
    -- Stealth Method cycle
    CreateVCycleButton(t, "Fly Method", StealthMethodNames, function()
        return StealthMethodNames[Config.StealthFlyMethod]
    end, function()
        Config.StealthFlyMethod = (Config.StealthFlyMethod % 3) + 1
        if Config.StealthFly and StealthFlying then
            StopStealthFly()
            task.wait(0.1)
            StartStealthFly()
        end
    end)

    CreateVToggle(t, "Stealth Fly", "StealthFly", function(on)
        if on then
            if Config.Fly then Config.Fly = false; StopFly() end
            if Config.SilverSurfer then Config.SilverSurfer = false; StopSilverSurfer() end
            StartStealthFly()
        else StopStealthFly() end
    end)

    -- Stealth Fly Speed slider (with forward ref update)
    local sfSlider = CreateVSlider(t, "Stealth Fly Speed", "StealthFlySpeed", 10, 200)
    SFSliderUpdateFn = function()
        sfSlider.val.Text = tostring(Config.StealthFlySpeed)
        local pct = math.clamp((Config.StealthFlySpeed - 10) / (200 - 10), 0, 1)
        sfSlider.fill.Size = UDim2.new(pct, 0, 1, 0)
        sfSlider.dot.Position = UDim2.new(pct, 0, 0.5, 0)
    end

    CreateVSection(t, "Silver Surfer")
    CreateVToggle(t, "Silver Surfer", "SilverSurfer", function(on)
        if on then
            if Config.Fly then Config.Fly = false; StopFly() end
            if Config.StealthFly then Config.StealthFly = false; StopStealthFly() end
            StartSilverSurfer()
        else StopSilverSurfer() end
    end)

    -- Surfer mode cycle
    CreateVCycleButton(t, "Surfer Speed", SurferModeNames, function()
        return SurferModeNames[Config.SilverSurferMode] .. " (" .. SurferModeSpeeds[Config.SilverSurferMode] .. ")"
    end, function()
        Config.SilverSurferMode = (Config.SilverSurferMode % 3) + 1
    end)
end


-- ===================================================================
-- EJECTION LAUNCHER (needs to be accessible from /eject chat command)
-- ===================================================================
local EjectionActive = false
local function DoEjection()
    if EjectionActive then return end
    local character = GetCharacter(LocalPlayer)
    if not character then return end
    local root = GetRootPart(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid then return end
    EjectionActive = true
    local cleanup = {}
    local cam = workspace.CurrentCamera

    -- ═══════════════════════════════════════════════════
    -- PHASE 0: PRE-LAUNCH RUMBLE (0.6s camera shake + dust)
    -- ═══════════════════════════════════════════════════
    local rumbleStart = tick()
    local rumbleConn = RunService.RenderStepped:Connect(function()
        local elapsed = tick() - rumbleStart
        if elapsed < 0.6 then
            local intensity = elapsed * 8
            cam.CFrame = cam.CFrame * CFrame.new(
                math.random(-100, 100) / 100 * intensity * 0.1,
                math.random(-100, 100) / 100 * intensity * 0.1,
                0
            )
        end
    end)

    -- ground dust cloud
    local dust = Instance.new("ParticleEmitter")
    dust.Color = ColorSequence.new(Color3.fromRGB(180, 160, 130))
    dust.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 2),
        NumberSequenceKeypoint.new(1, 8)
    })
    dust.Lifetime = NumberRange.new(0.8, 1.5)
    dust.Rate = 200
    dust.Speed = NumberRange.new(10, 25)
    dust.SpreadAngle = Vector2.new(180, 180)
    dust.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 1)
    })
    dust.Parent = root
    table.insert(cleanup, dust)

    -- ignition sound
    local snd = Instance.new("Sound")
    snd.SoundId = "rbxassetid://142082167"
    snd.Volume = 2; snd.PlaybackSpeed = 0.8
    snd.Parent = root; snd:Play()
    table.insert(cleanup, snd)

    task.wait(0.6)
    rumbleConn:Disconnect()
    dust.Rate = 0

    -- ═══════════════════════════════════════════════════
    -- PHASE 1: SEAT TRICK + PRIMARY LAUNCH (velocity 800)
    -- ═══════════════════════════════════════════════════
    local seatPart = Instance.new("Seat")
    seatPart.Size = Vector3.new(2, 0.2, 2)
    seatPart.Anchored = false; seatPart.CanCollide = true
    seatPart.Transparency = 1; seatPart.Parent = workspace
    seatPart.CFrame = root.CFrame + Vector3.new(0, -2.5, 0)
    table.insert(cleanup, seatPart)

    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root; weld.Part1 = seatPart; weld.Parent = seatPart
    table.insert(cleanup, weld)

    task.wait(0.15)
    seatPart:Sit(humanoid)
    task.wait(0.25)

    -- full noclip pass-through
    local noclipConn = RunService.Stepped:Connect(function()
        for _, p in ipairs(character:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end)

    -- primary velocity — huge upward + horizontal scatter
    local scatterX = math.random(-120, 120)
    local scatterZ = math.random(-120, 120)
    local launchForce = Instance.new("BodyVelocity")
    launchForce.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    launchForce.Velocity = Vector3.new(scatterX, 800, scatterZ)
    launchForce.Parent = root
    table.insert(cleanup, launchForce)

    -- violent tumble
    local spinForce = Instance.new("BodyAngularVelocity")
    spinForce.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
    spinForce.AngularVelocity = Vector3.new(
        math.random(-60, 60),
        math.random(-60, 60),
        math.random(-60, 60)
    )
    spinForce.Parent = root
    table.insert(cleanup, spinForce)

    -- fire exhaust trail
    local fire = Instance.new("ParticleEmitter")
    fire.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 0)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 60, 0)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 0, 0))
    })
    fire.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 3),
        NumberSequenceKeypoint.new(0.3, 5),
        NumberSequenceKeypoint.new(1, 0.5)
    })
    fire.Lifetime = NumberRange.new(0.4, 0.9)
    fire.Rate = 300; fire.Speed = NumberRange.new(5, 15)
    fire.SpreadAngle = Vector2.new(25, 25)
    fire.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.7, 0.4),
        NumberSequenceKeypoint.new(1, 1)
    })
    fire.LightEmission = 1; fire.LightInfluence = 0
    fire.Parent = root
    table.insert(cleanup, fire)

    -- dense smoke plume
    local smoke = Instance.new("ParticleEmitter")
    smoke.Color = ColorSequence.new(Color3.fromRGB(60, 60, 60))
    smoke.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(1, 10)
    })
    smoke.Lifetime = NumberRange.new(1.5, 3)
    smoke.Rate = 150; smoke.Speed = NumberRange.new(2, 8)
    smoke.SpreadAngle = Vector2.new(40, 40)
    smoke.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 1)
    })
    smoke.Parent = root
    table.insert(cleanup, smoke)

    -- ═══════════════════════════════════════════════════
    -- SONIC BOOM RING at launch origin
    -- ═══════════════════════════════════════════════════
    local ring = Instance.new("Part")
    ring.Anchored = true; ring.CanCollide = false
    ring.Size = Vector3.new(4, 0.2, 4)
    ring.Shape = Enum.PartType.Cylinder
    ring.CFrame = root.CFrame * CFrame.Angles(0, 0, math.rad(90))
    ring.Material = Enum.Material.Neon
    ring.Color = Color3.fromRGB(255, 200, 50)
    ring.Transparency = 0.3; ring.Parent = workspace
    table.insert(cleanup, ring)
    task.spawn(function()
        for i = 1, 30 do
            ring.Size = ring.Size + Vector3.new(0, 3, 3)
            ring.Transparency = 0.3 + (i / 30) * 0.7
            task.wait(0.03)
        end
        pcall(function() ring:Destroy() end)
    end)

    -- ═══════════════════════════════════════════════════
    -- PHASE 2: AFTERBURNER KICK at 0.8s (velocity → 1200)
    -- ═══════════════════════════════════════════════════
    task.delay(0.8, function()
        if launchForce and launchForce.Parent then
            launchForce.Velocity = Vector3.new(scatterX * 1.5, 1200, scatterZ * 1.5)
        end
        if spinForce and spinForce.Parent then
            spinForce.AngularVelocity = spinForce.AngularVelocity * 2
        end
        local boom2 = Instance.new("Sound")
        boom2.SoundId = "rbxassetid://142082167"
        boom2.Volume = 3; boom2.PlaybackSpeed = 1.2
        boom2.Parent = root; boom2:Play()
        table.insert(cleanup, boom2)
    end)

    -- ═══════════════════════════════════════════════════
    -- PHASE 3: RAGDOLL at peak (2s) — Motor6D → BallSocket
    -- ═══════════════════════════════════════════════════
    task.delay(2, function()
        if character then
            for _, joint in pairs(character:GetDescendants()) do
                if joint:IsA("Motor6D") and joint.Name ~= "Root" then
                    local a0 = Instance.new("Attachment", joint.Part0)
                    local a1 = Instance.new("Attachment", joint.Part1)
                    local sock = Instance.new("BallSocketConstraint")
                    sock.Attachment0 = a0; sock.Attachment1 = a1
                    sock.LimitsEnabled = true; sock.TwistLimitsEnabled = true
                    sock.Parent = joint.Parent
                    table.insert(cleanup, sock)
                    table.insert(cleanup, a0)
                    table.insert(cleanup, a1)
                    joint.Enabled = false
                end
            end
        end
        -- kill thrust, let gravity reclaim
        if launchForce and launchForce.Parent then
            launchForce.Velocity = Vector3.new(0, 0, 0)
            launchForce.MaxForce = Vector3.new(0, 0, 0)
        end
    end)

    -- ═══════════════════════════════════════════════════
    -- FULL CLEANUP at 6s
    -- ═══════════════════════════════════════════════════
    task.delay(6, function()
        pcall(function() noclipConn:Disconnect() end)
        for _, obj in pairs(cleanup) do
            pcall(function()
                if typeof(obj) == "RBXScriptConnection" then
                    obj:Disconnect()
                else
                    obj:Destroy()
                end
            end)
        end
        -- restore joints
        if character then
            for _, joint in pairs(character:GetDescendants()) do
                if joint:IsA("Motor6D") then joint.Enabled = true end
            end
        end
        EjectionActive = false
    end)
end

-- ===================================================================
-- TAB: TROLL (includes embedded logic functions)
-- ===================================================================
do
    local t = "Troll"
    CreateVSection(t, "Teleport")

    -- Click TP
    CreateVToggle(t, "Click TP (Ctrl+Click)", "ClickTP", function(on)
        if on then StartClickTP() else StopClickTP() end
    end)

    -- Player TP Side Panel
    local PlayerTPOpen = false
    local PlayerTPButtons = {}
    local PlayerTPPanel = Instance.new("Frame")
    PlayerTPPanel.Name = "PlayerTPPanel"
    PlayerTPPanel.Parent = ScreenGui
    PlayerTPPanel.BackgroundColor3 = C.bg
    PlayerTPPanel.BorderSizePixel = 0
    PlayerTPPanel.Size = UDim2.new(0, 0, 0, 400)
    PlayerTPPanel.ClipsDescendants = true
    PlayerTPPanel.Visible = false
    PlayerTPPanel.ZIndex = 30
    Instance.new("UICorner", PlayerTPPanel).CornerRadius = UDim.new(0, 8)
    do local s = Instance.new("UIStroke"); s.Parent = PlayerTPPanel; s.Color = C.border; s.Thickness = 1 end

    local TPTitle = Instance.new("TextLabel")
    TPTitle.Parent = PlayerTPPanel; TPTitle.BackgroundTransparency = 1
    TPTitle.Position = UDim2.new(0, 12, 0, 8); TPTitle.Size = UDim2.new(1, -20, 0, 20)
    TPTitle.FontFace = UIFontBold; TPTitle.Text = "Players"
    TPTitle.TextColor3 = C.txtBr; TPTitle.TextSize = 12
    TPTitle.TextXAlignment = Enum.TextXAlignment.Left; TPTitle.ZIndex = 31

    do local d = Instance.new("Frame"); d.Parent = PlayerTPPanel; d.BackgroundColor3 = C.divider; d.BorderSizePixel = 0; d.Position = UDim2.new(0,10,0,32); d.Size = UDim2.new(1,-20,0,1); d.ZIndex = 31 end

    local TPPlayerList = Instance.new("ScrollingFrame")
    TPPlayerList.Parent = PlayerTPPanel; TPPlayerList.BackgroundTransparency = 1
    TPPlayerList.Position = UDim2.new(0,0,0,38); TPPlayerList.Size = UDim2.new(1,0,1,-38)
    TPPlayerList.CanvasSize = UDim2.new(0,0,0,0); TPPlayerList.ScrollBarThickness = 3
    TPPlayerList.ScrollBarImageColor3 = Color3.fromRGB(60,60,60); TPPlayerList.ZIndex = 31; TPPlayerList.BorderSizePixel = 0

    local function TeleportToPlayer(targetPlayer)
        -- Player might be mid-respawn, try a couple times
        local localChar = GetCharacter(LocalPlayer)
        local localRoot = GetRootPart(localChar)
        if not localRoot then return false end
        for attempt = 1, 3 do
            local targetChar = GetCharacter(targetPlayer)
            local targetRoot = GetRootPart(targetChar)
            if targetRoot then
                localRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, -5)
                return true
            end
            if attempt < 3 then task.wait(0.4) end
        end
        return false
    end

    local function RefreshPlayerTPList()
        for _, btn in pairs(PlayerTPButtons) do pcall(function() btn:Destroy() end) end
        PlayerTPButtons = {}
        local listY = 4
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local pBtn = Instance.new("TextButton")
                pBtn.Parent = TPPlayerList
                pBtn.BackgroundColor3 = C.elem; pBtn.BorderSizePixel = 0
                pBtn.Position = UDim2.new(0, 6, 0, listY); pBtn.Size = UDim2.new(1, -12, 0, 26)
                pBtn.FontFace = UIFont; pBtn.Text = "  " .. player.DisplayName
                pBtn.TextColor3 = C.txt; pBtn.TextSize = 11; pBtn.ZIndex = 32
                pBtn.AutoButtonColor = false; pBtn.TextXAlignment = Enum.TextXAlignment.Left
                Instance.new("UICorner", pBtn).CornerRadius = UDim.new(0, 4)
                pBtn.MouseEnter:Connect(function() if pBtn.TextColor3 ~= Color3.fromRGB(255,80,80) then pBtn.BackgroundColor3 = C.elemHov end end)
                pBtn.MouseLeave:Connect(function() if pBtn.TextColor3 ~= Color3.fromRGB(255,80,80) then pBtn.BackgroundColor3 = C.elem end end)
                pBtn.MouseButton1Click:Connect(function()
                    -- Check if player is still in game
                    if not player.Parent then
                        pBtn.TextColor3 = Color3.fromRGB(255, 80, 80)
                        pBtn.Text = "  Left"
                        task.delay(1, function()
                            if PlayerTPOpen then RefreshPlayerTPList() end
                        end)
                        return
                    end
                    pBtn.BackgroundColor3 = C.txtBr; pBtn.TextColor3 = C.bg
                    task.spawn(function()
                        local ok = TeleportToPlayer(player)
                        task.wait(0.15)
                        if pBtn and pBtn.Parent then
                            if ok then
                                pBtn.BackgroundColor3 = C.elem; pBtn.TextColor3 = C.txt
                            else
                                -- Flash red — player is dead or has no character
                                pBtn.BackgroundColor3 = Color3.fromRGB(40, 20, 20)
                                pBtn.TextColor3 = Color3.fromRGB(255, 80, 80)
                                pBtn.Text = "  " .. player.DisplayName .. " (dead)"
                                task.delay(1.5, function()
                                    if pBtn and pBtn.Parent then
                                        pBtn.BackgroundColor3 = C.elem
                                        pBtn.TextColor3 = C.txt
                                        pBtn.Text = "  " .. player.DisplayName
                                    end
                                end)
                            end
                        end
                    end)
                end)
                table.insert(PlayerTPButtons, pBtn)
                listY = listY + 28
            end
        end
        TPPlayerList.CanvasSize = UDim2.new(0, 0, 0, listY + 4)
    end

    local tpPanelTracker = nil
    local function UpdateTPPanelPosition()
        local mfPos = MainFrame.AbsolutePosition
        local mfSize = MainFrame.AbsoluteSize
        PlayerTPPanel.Position = UDim2.new(0, mfPos.X + mfSize.X + 6, 0, mfPos.Y + 40)
    end

    CreateVButton(t, "Player Teleport  ›", function()
        PlayerTPOpen = not PlayerTPOpen
        if PlayerTPOpen then
            PlayerTPPanel.Visible = true; RefreshPlayerTPList()
            PlayerTPPanel:TweenSize(UDim2.new(0, 200, 0, 350), "Out", "Quad", 0.2, true)
            if not tpPanelTracker then tpPanelTracker = RunService.RenderStepped:Connect(UpdateTPPanelPosition) end
        else
            PlayerTPPanel:TweenSize(UDim2.new(0, 0, 0, 350), "In", "Quad", 0.15, true, function() PlayerTPPanel.Visible = false end)
            if tpPanelTracker then tpPanelTracker:Disconnect(); tpPanelTracker = nil end
        end
    end)

    Players.PlayerAdded:Connect(function() if PlayerTPOpen then task.wait(1); RefreshPlayerTPList() end end)
    Players.PlayerRemoving:Connect(function() if PlayerTPOpen then task.wait(0.3); RefreshPlayerTPList() end end)

    CreateVSection(t, "Fun")

    local _ejectBtn = CreateVButton(t, "Ejection Launcher", function()
        if EjectionActive then return end
        DoEjection()
    end)

    -- Neon gold shimmer sweep on Ejection Launcher text
    do
        local TS = game:GetService("TweenService")
        _ejectBtn.TextTransparency = 1 -- hide original text, overlay takes over

        local shimmer = Instance.new("TextLabel")
        shimmer.Name = "RbxOverlayElement"
        shimmer.Parent = _ejectBtn
        shimmer.BackgroundTransparency = 1
        shimmer.Size = UDim2.new(1, 0, 1, 0)
        shimmer.Position = UDim2.new(0, 0, 0, 0)
        shimmer.FontFace = _ejectBtn.FontFace
        shimmer.Text = _ejectBtn.Text
        shimmer.TextSize = _ejectBtn.TextSize
        shimmer.TextColor3 = Color3.fromRGB(255, 255, 255)
        shimmer.Visible = true
        shimmer.ZIndex = _ejectBtn.ZIndex + 1

        local grad = Instance.new("UIGradient")
        grad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(200, 200, 200)),
            ColorSequenceKeypoint.new(0.36, Color3.fromRGB(200, 200, 200)),
            ColorSequenceKeypoint.new(0.42, Color3.fromRGB(255, 210, 50)),
            ColorSequenceKeypoint.new(0.47, Color3.fromRGB(255, 240, 110)),
            ColorSequenceKeypoint.new(0.53, Color3.fromRGB(255, 240, 110)),
            ColorSequenceKeypoint.new(0.58, Color3.fromRGB(255, 210, 50)),
            ColorSequenceKeypoint.new(0.64, Color3.fromRGB(200, 200, 200)),
            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(200, 200, 200)),
        })
        grad.Offset = Vector2.new(-1.5, 0)
        grad.Parent = shimmer

        local info = TweenInfo.new(3.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0)
        local tw = TS:Create(grad, info, { Offset = Vector2.new(1.5, 0) })
        task.defer(function()
            task.wait()
            tw:Play()
        end)
    end

    -- Spinbot
    CreateVToggle(t, "Spinbot", "Spinbot", function(on)
        if on then StartSpinbot() else StopSpinbot() end
    end)
    CreateVSlider(t, "Spin Speed", "SpinSpeed", 5, 500)

    -- Hand Beat (lavender — only colored text in the menu)
    local hbToggle = CreateVToggle(t, "Hand Beat (sus) (R15)", "HandBeat", function(on)
        if on then StartHandBeat() else StopHandBeat() end
    end)
    hbToggle.lbl.TextColor3 = Color3.fromRGB(180, 160, 225)

    -- Violet shimmer sweep on Hand Beat label
    do
        local TS = game:GetService("TweenService")
        local srcLbl = hbToggle.lbl
        srcLbl.TextTransparency = 1

        local hbShim = Instance.new("TextLabel")
        hbShim.Name = "RbxStateIndicator"
        hbShim.Parent = srcLbl.Parent
        hbShim.BackgroundTransparency = 1
        hbShim.Position = srcLbl.Position
        hbShim.Size = srcLbl.Size
        hbShim.FontFace = srcLbl.FontFace
        hbShim.Text = srcLbl.Text
        hbShim.TextSize = srcLbl.TextSize
        hbShim.TextColor3 = Color3.fromRGB(255, 255, 255)
        hbShim.TextXAlignment = Enum.TextXAlignment.Left
        hbShim.Visible = true
        hbShim.ZIndex = srcLbl.ZIndex + 1

        local vGrad = Instance.new("UIGradient")
        vGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(180, 160, 225)),
            ColorSequenceKeypoint.new(0.36, Color3.fromRGB(180, 160, 225)),
            ColorSequenceKeypoint.new(0.42, Color3.fromRGB(160, 80, 255)),
            ColorSequenceKeypoint.new(0.47, Color3.fromRGB(200, 140, 255)),
            ColorSequenceKeypoint.new(0.53, Color3.fromRGB(200, 140, 255)),
            ColorSequenceKeypoint.new(0.58, Color3.fromRGB(160, 80, 255)),
            ColorSequenceKeypoint.new(0.64, Color3.fromRGB(180, 160, 225)),
            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(180, 160, 225)),
        })
        vGrad.Offset = Vector2.new(-1.5, 0)
        vGrad.Parent = hbShim

        local vInfo = TweenInfo.new(3.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0)
        local vTw = TS:Create(vGrad, vInfo, { Offset = Vector2.new(1.5, 0) })
        task.defer(function()
            task.wait()
            vTw:Play()
        end)
    end

    -- Slingshot
    CreateVToggle(t, "Slingshot (Ctrl+Click)", "Slingshot", function(on)
        if on then StartSlingshot() else StopSlingshot() end
    end)

    CreateVSection(t, "Orbit")
end

-- ===================================================================
-- ORBIT PLAYER (Side Panel — scoped IIFE)
-- ===================================================================
Config._OrbitConn = nil
Config._OrbitActive = false
;(function()
    local OrbitPanel = Instance.new("Frame")
    OrbitPanel.Name = "OrbitPanel"; OrbitPanel.Parent = ScreenGui
    OrbitPanel.BackgroundColor3 = C.bg; OrbitPanel.BorderSizePixel = 0
    OrbitPanel.Size = UDim2.new(0, 0, 0, 380); OrbitPanel.ClipsDescendants = true
    OrbitPanel.Visible = false; OrbitPanel.ZIndex = 30
    Instance.new("UICorner", OrbitPanel).CornerRadius = UDim.new(0, 8)
    do local s = Instance.new("UIStroke"); s.Parent = OrbitPanel; s.Color = C.border; s.Thickness = 1 end

    local OTitle = Instance.new("TextLabel"); OTitle.Parent = OrbitPanel; OTitle.BackgroundTransparency = 1
    OTitle.Position = UDim2.new(0, 12, 0, 8); OTitle.Size = UDim2.new(1, -20, 0, 20)
    OTitle.FontFace = UIFontBold; OTitle.Text = "Orbit"
    OTitle.TextColor3 = C.txtBr; OTitle.TextSize = 12
    OTitle.TextXAlignment = Enum.TextXAlignment.Left; OTitle.ZIndex = 31

    do local d = Instance.new("Frame"); d.Parent = OrbitPanel; d.BackgroundColor3 = C.divider; d.BorderSizePixel = 0; d.Position = UDim2.new(0,10,0,32); d.Size = UDim2.new(1,-20,0,1); d.ZIndex = 31 end

    local OList = Instance.new("ScrollingFrame"); OList.Parent = OrbitPanel; OList.BackgroundTransparency = 1
    OList.Position = UDim2.new(0,0,0,38); OList.Size = UDim2.new(1,0,1,-38)
    OList.CanvasSize = UDim2.new(0,0,0,0); OList.ScrollBarThickness = 3
    OList.ScrollBarImageColor3 = Color3.fromRGB(60,60,60); OList.ZIndex = 31; OList.BorderSizePixel = 0
    local orbitOpen, orbitTracker = false, nil

    local function StopOrbit()
        if Config._OrbitConn then Config._OrbitConn:Disconnect(); Config._OrbitConn = nil end
        Config._OrbitActive = false; Config._OrbitTarget = nil
        local ch = LocalPlayer.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum.PlatformStand = false; hum.AutoRotate = true end) end
    end

    local function StartOrbit(target)
        StopOrbit(); Config._OrbitTarget = target
        local tChar = target and target.Character
        local tRoot = tChar and (tChar:FindFirstChild("HumanoidRootPart") or tChar:FindFirstChild("Torso"))
        if not tRoot then return end
        local ch = LocalPlayer.Character
        local root = ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso"))
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        local height, radius = 8, 14
        root.CFrame = CFrame.new(tRoot.Position + Vector3.new(radius, height, 0), tRoot.Position + Vector3.new(0, height, 0))
        root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        hum.PlatformStand = true; hum.AutoRotate = false
        Config._OrbitActive = true
        local offset = root.Position - tRoot.Position
        local angle = math.atan2(offset.X, offset.Z)
        Config._OrbitConn = RunService.RenderStepped:Connect(function(dt)
            if not Config._OrbitActive then StopOrbit(); return end
            local tc = target and target.Character
            local tr = tc and (tc:FindFirstChild("HumanoidRootPart") or tc:FindFirstChild("Torso"))
            if not tr or not root or not root.Parent then StopOrbit(); return end
            angle = angle + dt * 2.5
            local px = tr.Position.X + math.sin(angle) * radius
            local pz = tr.Position.Z + math.cos(angle) * radius
            local py = tr.Position.Y + height
            root.CFrame = CFrame.new(Vector3.new(px,py,pz), Vector3.new(tr.Position.X, py, tr.Position.Z))
            root.AssemblyLinearVelocity = Vector3.new(0,0,0)
            for _, p in ipairs(ch:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
        end)
    end

    local function RefreshOList()
        for _, c in pairs(OList:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
        local y = 4
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local b = Instance.new("TextButton"); b.Parent = OList
                b.BackgroundColor3 = C.elem; b.BorderSizePixel = 0
                b.Position = UDim2.new(0,6,0,y); b.Size = UDim2.new(1,-12,0,24)
                b.FontFace = UIFont; b.Text = "  " .. player.DisplayName
                b.TextColor3 = C.txt; b.TextSize = 11; b.TextXAlignment = Enum.TextXAlignment.Left
                b.ZIndex = 32; b.AutoButtonColor = false
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
                b.MouseEnter:Connect(function() b.BackgroundColor3 = C.elemHov end)
                b.MouseLeave:Connect(function() b.BackgroundColor3 = C.elem end)
                b.MouseButton1Click:Connect(function()
                    if Config._OrbitActive then StopOrbit(); b.Text = "  " .. player.DisplayName
                    else StartOrbit(player); b.Text = "  STOP " .. player.DisplayName end
                end)
                y = y + 26
            end
        end
        OList.CanvasSize = UDim2.new(0,0,0,y+4)
    end

    local function UpdateOPos()
        local p = MainFrame.AbsolutePosition; local s = MainFrame.AbsoluteSize
        OrbitPanel.Position = UDim2.new(0, p.X+s.X+6, 0, p.Y+100)
    end

    CreateVButton("Troll", "Orbit Player  ›", function()
        orbitOpen = not orbitOpen
        if orbitOpen then
            OrbitPanel.Visible = true; RefreshOList()
            OrbitPanel:TweenSize(UDim2.new(0, 200, 0, 340), "Out", "Quad", 0.2, true)
            if not orbitTracker then orbitTracker = RunService.RenderStepped:Connect(UpdateOPos) end
        else
            OrbitPanel:TweenSize(UDim2.new(0, 0, 0, 340), "In", "Quad", 0.15, true, function() OrbitPanel.Visible = false end)
            if orbitTracker then orbitTracker:Disconnect(); orbitTracker = nil end
            StopOrbit()
        end
    end)

    Players.PlayerAdded:Connect(function() if orbitOpen then task.wait(1); RefreshOList() end end)
    Players.PlayerRemoving:Connect(function(leavingPlayer)
        if Config._OrbitActive then StopOrbit() end
        if orbitOpen then task.wait(0.3); RefreshOList() end
    end)
end)()

-- ===================================================================
-- TAB: PREMIUM
-- ===================================================================
do
    local t = "Premium"
    CreateVSection(t, "Triggerbot")
    CreateVToggle(t, "Triggerbot", "Triggerbot")
    CreateVSlider(t, "Trigger Delay", "TriggerbotDelay", 5, 30)

    CreateVSection(t, "Menu Effects")
    CreateVToggle(t, "Background Blur", "MenuBlur", function(on)
        BlurIndicator.Visible = on
        UpdateMenuBlur(MainFrame.Visible)
    end)

    CreateVSection(t, "Chat Commands")
    CreateVToggle(t, "Chat Commands", "ChatCommands")
    -- Info text
    local infoWrap = Instance.new("Frame")
    infoWrap.Parent = TabPages[t].page
    infoWrap.BackgroundTransparency = 1
    infoWrap.Size = UDim2.new(1, 0, 0, 18)
    infoWrap.LayoutOrder = NextOrder(t)
    local infoLbl = Instance.new("TextLabel")
    infoLbl.Parent = infoWrap; infoLbl.BackgroundTransparency = 1
    infoLbl.Size = UDim2.new(1, 0, 1, 0)
    infoLbl.FontFace = UIFont; infoLbl.Text = "Type /help in chat  —  /panic kills all"
    infoLbl.TextColor3 = C.txtDim; infoLbl.TextSize = 10
    infoLbl.TextXAlignment = Enum.TextXAlignment.Left
end


-- ===================================================================
-- ACTIVATE FIRST TAB
-- ===================================================================
SwitchTab("Aimbot")

-- ===================================================================
-- CONNECTIONS
-- ===================================================================

-- Toggle Menu (INSERT key)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Config.MenuKey then
        Config.ShowMenu = not Config.ShowMenu
        if Config.ShowMenu then
            -- Restore whichever was last showing, default to mini bar
            if not MainFrame.Visible and not MiniBar.Visible then
                MiniBar.Visible = true
            end
            -- Blur only if full menu is the one being shown
            UpdateMenuBlur(MainFrame.Visible)
        else
            -- Hide both
            MainFrame.Visible = false
            MiniBar.Visible = false
            UpdateMenuBlur(false)
        end
    end
end)

-- Aimbot + ESP + FOV Rainbow
local _fovHue = 0
RunService.RenderStepped:Connect(function()
    -- Run all aimbot logic (position, radius, visibility — UNTOUCHED)
    DoAimbot()
    DoOGAimbot()
    DoNeonAimbot()
    DoTriggerbot()

    -- Cycle FOV rainbow colors (~1.5 full rotations per second)
    _fovHue = (_fovHue + 0.008) % 1

    -- Microwave Hub FOV (hue offset 0.0)
    if FOVCircle and FOVCircle.Visible then
        local h = _fovHue
        FOVCircle.Color = Color3.fromHSV(h, 1, 1)
        FOVGlow.Color = Color3.fromHSV(h, 0.7, 0.45)
        FOVCenterDot.Color = Color3.fromHSV(h, 1, 1)
    end

    -- Sentry OG FOV (hue offset 0.33 — always a different color)
    if OGFOVCircle and OGFOVCircle.Visible then
        local h = (_fovHue + 0.33) % 1
        OGFOVCircle.Color = Color3.fromHSV(h, 1, 1)
        OGFOVGlow.Color = Color3.fromHSV(h, 0.7, 0.45)
        OGFOVCenterDot.Color = Color3.fromHSV(h, 1, 1)
    end

    -- Neon Hub FOV (hue offset 0.66 — third color in the rainbow)
    if NeonFOVCircle and NeonFOVCircle.Visible then
        local h = (_fovHue + 0.66) % 1
        NeonFOVCircle.Color = Color3.fromHSV(h, 1, 1)
        NeonFOVGlow.Color = Color3.fromHSV(h, 0.7, 0.45)
        NeonFOVCenterDot.Color = Color3.fromHSV(h, 1, 1)
    end

    ESP2_Tick()
    if Config._XH then Config._XH() end
    UpdateWH3D()
    if Config.ESPSkeleton then
        for _, player in pairs(Players:GetPlayers()) do UpdateSkeleton(player) end
    else
        for _, player in pairs(Players:GetPlayers()) do
            if SkeletonObjects[player] then
                for _, bone in pairs(SkeletonObjects[player]) do
                    bone.bloom.Visible = false; bone.glow.Visible = false
                    bone.inner.Visible = false; bone.core.Visible = false
                end
            end
        end
    end
end)

-- Player Mods
RunService.Heartbeat:Connect(ApplyMods)

-- Infinite Jump
UserInputService.JumpRequest:Connect(function()
    if Config.InfiniteJump then
        local humanoid = GetHumanoid(GetCharacter(LocalPlayer))
        if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

-- Player Added/Removed
Players.PlayerAdded:Connect(function(player)
    task.wait(1)
    CreateESP2(player)
    CreateSkeleton(player)
    CreateWH3D(player)
    if Config.ESPCharms then ApplyCharm(player) end
    HookPlayerDeath(player)
end)

Players.PlayerRemoving:Connect(function(player)
    RemoveESP2(player)
    RemoveSkeleton(player)
    RemoveWH3D(player)
    RemoveCharm(player)
    UnhookPlayerDeath(player)
end)

-- Initialize ESP + Skeleton + WH3D + Charms + KO hooks for existing players
for _, player in pairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then
        CreateESP2(player)
        CreateSkeleton(player)
        CreateWH3D(player)
        if Config.ESPCharms then ApplyCharm(player) end
        HookPlayerDeath(player)
    end
end

-- ===================================================================
-- INITIALIZATION
-- ===================================================================
print("╔════════════════════════════════════════╗")
print("║     SENTRY  (Venyx Theme)              ║")
print("║     Coded by: Mrgrumeti                ║")
print("║     + 3x Aimbot (OG/Micro/Neon Hub)    ║")
print("║     + Click TP + Spinbot + Slingshot    ║")
print("║     + Hand Beat (sus /sus)              ║")
print("║     + Selected Player TP (Side Panel)   ║")
print("║     + Ejection (Multi-Phase Launcher)    ║")
print("║     + ID Spoofer (Always Active)          ║")
print("║     + ESP + Charms + Fly | Venyx UI     ║")
print("║     + Silver Surfer (Cosmic Board Fly)  ║")
print("║     + Bypass Fly (Anti-Cheat Evasion)   ║")
print("║     + 3 Stealth Methods | Charms        ║")
print("║     + Stealth Layer (Anti-Detection)     ║")
print("║     + Neon Hub's Aim (CHEESE_BOY)       ║")
print("║     Press INSERT to toggle menu         ║")
print("╚════════════════════════════════════════╝")

if not DrawingSupported then
    warn("[Sentry] Drawing library not supported - ESP will not work")
end


local addonOk, addonErr = pcall(function()
Config.ChatCommands = false
local TweenService = game:GetService("TweenService")
local CmdNotifFrame = Instance.new("Frame")
CmdNotifFrame.Name = "Sentry_CmdNotifs"
CmdNotifFrame.Parent = ScreenGui
CmdNotifFrame.BackgroundTransparency = 1
CmdNotifFrame.Position = UDim2.new(1, -310, 1, -300)
CmdNotifFrame.Size = UDim2.new(0, 390, 0, 377)
CmdNotifFrame.ClipsDescendants = true
CmdNotifFrame.ZIndex = 50
local CmdLayout = Instance.new("UIListLayout")
CmdLayout.Parent = CmdNotifFrame
CmdLayout.SortOrder = Enum.SortOrder.LayoutOrder
CmdLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
CmdLayout.Padding = UDim.new(0, 3)
local _cmdN = 0
local function CmdNotify(text, color)
    color = color or Color3.fromRGB(200, 200, 200)
    _cmdN = _cmdN + 1
    local bg = Instance.new("Frame")
    bg.Parent = CmdNotifFrame
    bg.BackgroundColor3 = C.bg
    bg.BackgroundTransparency = 0.1
    bg.BorderSizePixel = 0
    bg.Size = UDim2.new(1, 0, 0, 24)
    bg.LayoutOrder = _cmdN
    bg.ZIndex = 51
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 4)
    local lb = Instance.new("TextLabel")
    lb.Parent = bg
    lb.BackgroundTransparency = 1
    lb.Position = UDim2.new(0, 8, 0, 0)
    lb.Size = UDim2.new(1, -16, 1, 0)
    lb.FontFace = UIFont
    lb.Text = text
    lb.TextColor3 = color
    lb.TextSize = 11
    lb.TextXAlignment = Enum.TextXAlignment.Left
    lb.TextTruncate = Enum.TextTruncate.AtEnd
    lb.ZIndex = 52
    task.delay(4.5, function()
        if bg and bg.Parent then
            local fi = TweenInfo.new(0.5, Enum.EasingStyle.Quad)
            TweenService:Create(bg, fi, {BackgroundTransparency = 1}):Play()
            TweenService:Create(lb, fi, {TextTransparency = 1}):Play()
            task.delay(0.6, function() if bg and bg.Parent then bg:Destroy() end end)
        end
    end)
end
local function KillAllFlyModes(except)
    if except ~= "Fly" and Config.Fly then Config.Fly = false; StopFly() end
    if except ~= "StealthFly" and Config.StealthFly then Config.StealthFly = false; StopStealthFly() end
    if except ~= "SilverSurfer" and Config.SilverSurfer then Config.SilverSurfer = false; StopSilverSurfer() end
end
local function ResolveToggle(cur, arg)
    if arg == "on" or arg == "1" then return true end
    if arg == "off" or arg == "0" then return false end
    return not cur
end
local function HandleCommand(message)
    if not Config.ChatCommands then return end
    if string.sub(message, 1, 1) ~= "/" then return end
    local parts = string.split(string.lower(message), " ")
    local cmd = parts[1]
    local argStr = parts[2]
    local argNum = tonumber(parts[2])
    if string.sub(cmd, 1, 3) == "/un" and #cmd > 3 then
        local s = "/" .. string.sub(cmd, 4)
        local vt = {["/esp"]=1,["/cornerbox"]=1,["/esphealth"]=1,["/espnames"]=1,["/espdist"]=1,["/tracers"]=1,["/headdot"]=1,["/toolname"]=1,["/espflags"]=1,["/espvischeck"]=1,["/offscreen"]=1,["/espteam"]=1,["/fly"]=1,["/noclip"]=1,["/stealth"]=1,["/surfer"]=1,["/aimbot"]=1,["/ogaim"]=1,["/neonaim"]=1,["/trigger"]=1,["/skeleton"]=1,["/wh3d"]=1,["/wallhack"]=1,["/charms"]=1,["/pinkcharms"]=1,["/kofeed"]=1,["/showfov"]=1,["/teamcheck"]=1,["/vischeck"]=1,["/superspeed"]=1,["/superjump"]=1,["/ijump"]=1,["/spin"]=1,["/clicktp"]=1,["/sling"]=1,["/fps"]=1,["/ping"]=1,["/cmds"]=1}
        if vt[s] then cmd = s; argStr = "off" end
    end
    local cy = Color3.fromRGB(200, 200, 200)
    local gn = Color3.fromRGB(180, 255, 180)
    local rd = Color3.fromRGB(255, 140, 140)
    local pk = Color3.fromRGB(255, 180, 210)
    local yl = Color3.fromRGB(255, 240, 160)
    local wt = Color3.fromRGB(255, 255, 255)
    if cmd == "/panic" or cmd == "/off" then Config.Fly = false; StopFly(); Config.ESP = false; Config.Crosshair = false; Config._OrbitActive = false; if Config._OrbitConn then Config._OrbitConn:Disconnect(); Config._OrbitConn = nil end; Config.StealthFly = false; StopStealthFly(); Config.SilverSurfer = false; StopSilverSurfer(); Config.Noclip = false; ToggleNoclip(); Config.Aimbot = false; Config.OGAimbot = false; Config.NeonAimbot = false; Config.Triggerbot = false; Config.ESPSkeleton = false; Config.WallHack3D = false; Config.ESPCharms = false; RefreshAllCharms(); Config.PinkCharms = false; Config.KOFeed = false; KOFrame.Visible = false; Config.SuperSpeed = false; Config.SuperJump = false; Config.InfiniteJump = false; Config.Spinbot = false; StopSpinbot(); Config.HandBeat = false; StopHandBeat(); Config.ClickTP = false; StopClickTP(); Config.Slingshot = false; StopSlingshot(); CmdNotify("PANIC — all OFF", rd); return
    elseif cmd == "/fly" then Config.Fly = ResolveToggle(Config.Fly, argStr); if Config.Fly then KillAllFlyModes("Fly"); StartFly() else StopFly() end; CmdNotify("Fly: "..tostring(Config.Fly), Config.Fly and gn or rd)
    elseif cmd == "/noclip" then Config.Noclip = ResolveToggle(Config.Noclip, argStr); ToggleNoclip(); CmdNotify("Noclip: "..tostring(Config.Noclip), Config.Noclip and gn or rd)
    elseif cmd == "/stealth" then Config.StealthFly = ResolveToggle(Config.StealthFly, argStr); if Config.StealthFly then KillAllFlyModes("StealthFly"); StartStealthFly() else StopStealthFly() end; CmdNotify("Stealth: "..tostring(Config.StealthFly), Config.StealthFly and gn or rd)
    elseif cmd == "/surfer" then Config.SilverSurfer = ResolveToggle(Config.SilverSurfer, argStr); if Config.SilverSurfer then KillAllFlyModes("SilverSurfer"); StartSilverSurfer() else StopSilverSurfer() end; CmdNotify("Surfer: "..tostring(Config.SilverSurfer), Config.SilverSurfer and gn or rd)
    elseif cmd == "/aimbot" then Config.Aimbot = ResolveToggle(Config.Aimbot, argStr); CmdNotify("Aimbot: "..tostring(Config.Aimbot), Config.Aimbot and gn or rd)
    elseif cmd == "/ogaim" then Config.OGAimbot = ResolveToggle(Config.OGAimbot, argStr); CmdNotify("OG: "..tostring(Config.OGAimbot), Config.OGAimbot and gn or rd)
    elseif cmd == "/neonaim" then Config.NeonAimbot = ResolveToggle(Config.NeonAimbot, argStr); CmdNotify("Neon: "..tostring(Config.NeonAimbot), Config.NeonAimbot and gn or rd)
    elseif cmd == "/trigger" then Config.Triggerbot = ResolveToggle(Config.Triggerbot, argStr); CmdNotify("Trigger: "..tostring(Config.Triggerbot), Config.Triggerbot and gn or rd)
    elseif cmd == "/skeleton" then Config.ESPSkeleton = ResolveToggle(Config.ESPSkeleton, argStr); CmdNotify("Skel: "..tostring(Config.ESPSkeleton), Config.ESPSkeleton and gn or rd)
    elseif cmd == "/wh3d" or cmd == "/wallhack" then Config.WallHack3D = ResolveToggle(Config.WallHack3D, argStr); CmdNotify("WH3D: "..tostring(Config.WallHack3D), Config.WallHack3D and gn or rd)
    elseif cmd == "/charms" then Config.ESPCharms = ResolveToggle(Config.ESPCharms, argStr); RefreshAllCharms(); CmdNotify("Charms: "..tostring(Config.ESPCharms), Config.ESPCharms and gn or rd)
    elseif cmd == "/pinkcharms" then Config.PinkCharms = ResolveToggle(Config.PinkCharms, argStr); RefreshAllCharms(); CmdNotify("Pink: "..tostring(Config.PinkCharms), Config.PinkCharms and pk or rd)
    elseif cmd == "/kofeed" then Config.KOFeed = ResolveToggle(Config.KOFeed, argStr); if not Config.KOFeed then KOFrame.Visible = false end; CmdNotify("KO: "..tostring(Config.KOFeed), Config.KOFeed and gn or rd)
    elseif cmd == "/showfov" then local s = ResolveToggle(Config.AimbotShowFOV, argStr); Config.AimbotShowFOV = s; Config.OGAimbotShowFOV = s; Config.NeonAimbotShowFOV = s; CmdNotify("FOV: "..tostring(s), s and gn or rd)
    elseif cmd == "/teamcheck" then Config.TeamCheck = ResolveToggle(Config.TeamCheck, argStr); CmdNotify("Team: "..tostring(Config.TeamCheck), Config.TeamCheck and gn or rd)
    elseif cmd == "/vischeck" then Config.VisibleCheck = ResolveToggle(Config.VisibleCheck, argStr); CmdNotify("Vis: "..tostring(Config.VisibleCheck), Config.VisibleCheck and gn or rd)
    elseif cmd == "/esp" then Config.ESP = ResolveToggle(Config.ESP, argStr); CmdNotify("ESP: "..tostring(Config.ESP), Config.ESP and gn or rd)
    elseif cmd == "/cornerbox" then Config.ESPCornerBox = ResolveToggle(Config.ESPCornerBox, argStr); CmdNotify("CBox: "..tostring(Config.ESPCornerBox), Config.ESPCornerBox and gn or rd)
    elseif cmd == "/esphealth" then Config.ESPHealth = ResolveToggle(Config.ESPHealth, argStr); CmdNotify("HP: "..tostring(Config.ESPHealth), Config.ESPHealth and gn or rd)
    elseif cmd == "/espnames" then Config.ESPNames = ResolveToggle(Config.ESPNames, argStr); CmdNotify("Names: "..tostring(Config.ESPNames), Config.ESPNames and gn or rd)
    elseif cmd == "/espdist" then Config.ESPDistance = ResolveToggle(Config.ESPDistance, argStr); CmdNotify("Dist: "..tostring(Config.ESPDistance), Config.ESPDistance and gn or rd)
    elseif cmd == "/tracers" then Config.ESPTracers = ResolveToggle(Config.ESPTracers, argStr); CmdNotify("Trc: "..tostring(Config.ESPTracers), Config.ESPTracers and gn or rd)
    elseif cmd == "/headdot" then Config.ESPHeadDot = ResolveToggle(Config.ESPHeadDot, argStr); CmdNotify("HDot: "..tostring(Config.ESPHeadDot), Config.ESPHeadDot and gn or rd)
    elseif cmd == "/toolname" then Config.ESPToolName = ResolveToggle(Config.ESPToolName, argStr); CmdNotify("Tool: "..tostring(Config.ESPToolName), Config.ESPToolName and gn or rd)
    elseif cmd == "/espflags" then Config.ESPFlags = ResolveToggle(Config.ESPFlags, argStr); CmdNotify("Flags: "..tostring(Config.ESPFlags), Config.ESPFlags and gn or rd)
    elseif cmd == "/espvischeck" then Config.ESPVisCheck = ResolveToggle(Config.ESPVisCheck, argStr); CmdNotify("VisChk: "..tostring(Config.ESPVisCheck), Config.ESPVisCheck and gn or rd)
    elseif cmd == "/offscreen" then Config.ESPOffscreen = ResolveToggle(Config.ESPOffscreen, argStr); CmdNotify("OFS: "..tostring(Config.ESPOffscreen), Config.ESPOffscreen and gn or rd)
    elseif cmd == "/espteam" then Config.ESPTeamColor = ResolveToggle(Config.ESPTeamColor, argStr); CmdNotify("TClr: "..tostring(Config.ESPTeamColor), Config.ESPTeamColor and gn or rd)
    elseif cmd == "/espmaxdist" then if argNum then Config.ESPMaxDist = math.clamp(argNum, 100, 5000); CmdNotify("MaxD: "..Config.ESPMaxDist, cy) else CmdNotify("/espmaxdist [100-5000]", yl) end
    elseif cmd == "/superspeed" then Config.SuperSpeed = ResolveToggle(Config.SuperSpeed, argStr); CmdNotify("Speed: "..tostring(Config.SuperSpeed), Config.SuperSpeed and gn or rd)
    elseif cmd == "/superjump" then Config.SuperJump = ResolveToggle(Config.SuperJump, argStr); CmdNotify("Jump: "..tostring(Config.SuperJump), Config.SuperJump and gn or rd)
    elseif cmd == "/ijump" then Config.InfiniteJump = ResolveToggle(Config.InfiniteJump, argStr); CmdNotify("InfJmp: "..tostring(Config.InfiniteJump), Config.InfiniteJump and gn or rd)
    elseif cmd == "/spin" then Config.Spinbot = ResolveToggle(Config.Spinbot, argStr); if Config.Spinbot then StartSpinbot() else StopSpinbot() end; CmdNotify("Spin: "..tostring(Config.Spinbot), Config.Spinbot and gn or rd)
    elseif cmd == "/sus" or cmd == "/handbeat" then Config.HandBeat = ResolveToggle(Config.HandBeat, argStr); if Config.HandBeat then StartHandBeat() else StopHandBeat() end; CmdNotify("Sus: "..tostring(Config.HandBeat), Config.HandBeat and gn or rd)
    elseif cmd == "/clicktp" then Config.ClickTP = ResolveToggle(Config.ClickTP, argStr); if Config.ClickTP then StartClickTP() else StopClickTP() end; CmdNotify("CTP: "..tostring(Config.ClickTP), Config.ClickTP and gn or rd)
    elseif cmd == "/sling" then Config.Slingshot = ResolveToggle(Config.Slingshot, argStr); if Config.Slingshot then StartSlingshot() else StopSlingshot() end; CmdNotify("Sling: "..tostring(Config.Slingshot), Config.Slingshot and gn or rd)
    elseif cmd == "/eject" then DoEjection(); CmdNotify("Ejected!", yl)
    elseif cmd == "/fps" then Config.FPSCounter = ResolveToggle(Config.FPSCounter, argStr); CmdNotify("FPS: "..tostring(Config.FPSCounter), Config.FPSCounter and gn or rd)
    elseif cmd == "/ping" then Config.PingCounter = ResolveToggle(Config.PingCounter, argStr); CmdNotify("Ping: "..tostring(Config.PingCounter), Config.PingCounter and gn or rd)
    elseif cmd == "/flyspeed" then if argNum then Config.FlySpeed = math.clamp(argNum, 10, 200); CmdNotify("FlySpd: "..Config.FlySpeed, cy) else CmdNotify("/flyspeed [10-200]", yl) end
    elseif cmd == "/stealthspeed" then if argNum then Config.StealthFlySpeed = math.clamp(argNum, 10, 200); if SFSliderUpdateFn then SFSliderUpdateFn() end; CmdNotify("SSpd: "..Config.StealthFlySpeed, cy) else CmdNotify("/stealthspeed [10-200]", yl) end
    elseif cmd == "/speedamt" then if argNum then Config.SpeedAmount = math.clamp(argNum, 16, 200); CmdNotify("Spd: "..Config.SpeedAmount, cy) else CmdNotify("/speedamt [16-200]", yl) end
    elseif cmd == "/jumpamt" then if argNum then Config.JumpAmount = math.clamp(argNum, 50, 300); CmdNotify("Jmp: "..Config.JumpAmount, cy) else CmdNotify("/jumpamt [50-300]", yl) end
    elseif cmd == "/fov" then if argNum then Config.AimbotFOV = math.clamp(argNum, 50, 400); CmdNotify("FOV: "..Config.AimbotFOV, cy) else CmdNotify("/fov [50-400]", yl) end
    elseif cmd == "/ogfov" then if argNum then Config.OGAimbotFOV = math.clamp(argNum, 50, 600); CmdNotify("OGFOV: "..Config.OGAimbotFOV, cy) else CmdNotify("/ogfov [50-600]", yl) end
    elseif cmd == "/neonfov" then if argNum then Config.NeonAimbotFOV = math.clamp(argNum, 50, 600); CmdNotify("NeFOV: "..Config.NeonAimbotFOV, cy) else CmdNotify("/neonfov [50-600]", yl) end
    elseif cmd == "/smooth" then if argNum then Config.AimbotSmoothing = math.clamp(argNum, 5, 100); CmdNotify("Smth: "..Config.AimbotSmoothing, cy) else CmdNotify("/smooth [5-100]", yl) end
    elseif cmd == "/ogsmooth" then if argNum then Config.OGAimbotSmoothing = math.clamp(argNum, 10, 90); CmdNotify("OGSmth: "..Config.OGAimbotSmoothing, cy) else CmdNotify("/ogsmooth [10-90]", yl) end
    elseif cmd == "/spinspeed" then if argNum then Config.SpinSpeed = math.clamp(argNum, 5, 500); CmdNotify("SpnSpd: "..Config.SpinSpeed, cy) else CmdNotify("/spinspeed [5-500]", yl) end
    elseif cmd == "/triggerdelay" then if argNum then Config.TriggerbotDelay = math.clamp(argNum, 5, 30); CmdNotify("TrgDly: "..Config.TriggerbotDelay, cy) else CmdNotify("/triggerdelay [5-30]", yl) end
    elseif cmd == "/bone" then local b = parts[2]; if b then local bm = {head="Head",torso="UpperTorso",root="HumanoidRootPart"}; local r = bm[b]; if r then Config.OGAimbotBone = r; Config.NeonAimbotBone = r; CmdNotify("Bone: "..r, cy) else CmdNotify("head/torso/root", yl) end else CmdNotify("/bone [h/t/r]", yl) end
    elseif cmd == "/method" then if argNum and argNum >= 1 and argNum <= 3 then Config.StealthFlyMethod = argNum; CmdNotify("Method: "..StealthMethodNames[argNum], cy); if Config.StealthFly and StealthFlying then StopStealthFly(); task.wait(0.1); StartStealthFly() end else CmdNotify("/method [1-3]", yl) end
    elseif cmd == "/surfermode" then if argNum and argNum >= 1 and argNum <= 3 then Config.SilverSurferMode = argNum; CmdNotify("Surfer: "..SurferModeNames[argNum], cy) else CmdNotify("/surfermode [1-3]", yl) end
    elseif cmd == "/cmds" then Config.ChatCommands = ResolveToggle(Config.ChatCommands, argStr); CmdNotify("Cmds: "..tostring(Config.ChatCommands), Config.ChatCommands and gn or rd)
    elseif cmd == "/menu" then Config.ShowMenu = not Config.ShowMenu; if Config.ShowMenu then if not MainFrame.Visible and not MiniBar.Visible then MiniBar.Visible = true end; UpdateMenuBlur(MainFrame.Visible) else MainFrame.Visible = false; MiniBar.Visible = false; UpdateMenuBlur(false) end; CmdNotify("Menu: "..tostring(Config.ShowMenu), Config.ShowMenu and gn or rd)
    elseif cmd == "/help" then CmdNotify("=== Sentry ===", wt); CmdNotify("/cmd | /cmd on | /cmd off | /uncmd", cy); CmdNotify("/panic — kill ALL", rd); CmdNotify("/fly /noclip /stealth /surfer", cy); CmdNotify("/esp /cornerbox /tracers /headdot", cy); CmdNotify("/toolname /espflags /espvischeck /offscreen", cy); CmdNotify("/skeleton /wh3d /charms /espteam /espmaxdist", cy); CmdNotify("/aimbot /ogaim /neonaim /trigger", cy); CmdNotify("/superspeed /superjump /ijump", cy); CmdNotify("/spin /clicktp /sling /eject /sus", cy); CmdNotify("/fps /ping /kofeed /menu /cmds", cy); CmdNotify("/help2 for values", yl)
    elseif cmd == "/help2" then CmdNotify("=== Values ===", wt); CmdNotify("/flyspeed /stealthspeed", cy); CmdNotify("/speedamt /jumpamt /fov /ogfov /neonfov", cy); CmdNotify("/smooth /ogsmooth /spinspeed /triggerdelay", cy); CmdNotify("/bone [head|torso|root] /method [1-3]", cy); CmdNotify("Ex: /fly on | /unfly | /panic", yl)
    end
end
LocalPlayer.Chatted:Connect(function(msg) HandleCommand(msg) end)
warn("[Sentry] Loaded")
end)
if not addonOk then warn("[Sentry] Error: " .. tostring(addonErr)) end

-- ===================================================================
-- SENTRY STEALTH LAYER — Chunked into safe do...end scopes
-- Each block < 200 lines. Shared state via script-level _SC table.
-- Drawing PRESERVED. All features UNTOUCHED.
-- ===================================================================
local _SC = {} -- stealth cache: shared across all blocks

-- ───────────────────────────────────────────────────────────────────
-- STEALTH BLOCK 1: Cache executor refs + GUI Camouflage
-- ───────────────────────────────────────────────────────────────────
do
    _SC.cc    = _SentryCompat.cc
    _SC.gnm   = _SentryCompat.gnm
    _SC.ncc   = _SentryCompat.ncc
    _SC.ggenv = _SentryCompat.ggenv
    _SC.cg    = CoreGui
    _SC.gui   = ScreenGui
    _SC.http  = HttpService

    local _uid = _SC.http:GenerateGUID(false):sub(1, 8)
    _SC.gui.Name      = "RbxNativeAccessibilityProvider_" .. _uid
    MainFrame.Name     = "TopBarOverlayContainer_" .. _uid
    MiniBar.Name       = "ChatServiceElement_" .. _uid

    for _, desc in ipairs(_SC.gui:GetDescendants()) do
        pcall(function()
            if type(desc.Name) == "string" and (desc.Name:find("Sentry") or desc.Name:find("sentry")) then
                desc.Name = "RbxInternal_" .. _SC.http:GenerateGUID(false):sub(1, 6)
            end
        end)
    end
end

-- ───────────────────────────────────────────────────────────────────
-- STEALTH BLOCK 2: Instance Enumeration Hiding (CoreGui filter)
-- Uses same compat method as spoofer — chains onto existing hooks
-- ───────────────────────────────────────────────────────────────────
do
    local _enumFilter = {
        GetChildren = true, GetDescendants = true,
        getChildren = true, getDescendants = true,
    }
    local _findFilter = {
        FindFirstChild = true, FindFirstChildOfClass = true,
        FindFirstChildWhichIsA = true, findFirstChild = true,
    }
    local _cg  = _SC.cg
    local _gui = _SC.gui
    local _cc  = _SC.cc
    local _ncc = _SC.ncc
    local _gnm = _SC.gnm

    if _SentryCompat.method == "hookmetamethod" then
        pcall(function()
            local _prev
            _prev = _SentryCompat.hmm(game, "__namecall", _ncc(function(self, ...)
                local method = _gnm()
                if self == _cg and not _cc() then
                    if _enumFilter[method] then
                        local raw = {_prev(self, ...)}
                        local list = raw[1]
                        if type(list) == "table" then
                            local clean = {}
                            for i = 1, #list do
                                if list[i] ~= _gui then clean[#clean + 1] = list[i] end
                            end
                            return clean
                        end
                        return unpack(raw)
                    end
                    if _findFilter[method] then
                        local args = {...}
                        if type(args[1]) == "string" and args[1] == _gui.Name then return nil end
                    end
                end
                return _prev(self, ...)
            end))
            local _prevIdx
            _prevIdx = _SentryCompat.hmm(game, "__index", _ncc(function(self, key)
                if self == _cg and not _cc() and key == "Name" then
                    return _prevIdx(self, key)
                end
                return _prevIdx(self, key)
            end))
        end)
    elseif _SentryCompat.method == "rawmetatable" then
        pcall(function()
            local mt = _SentryCompat.grm(game)
            _SentryCompat.sr(mt, false)
            local _prevNc = mt.__namecall
            mt.__namecall = _ncc(function(self, ...)
                local method = _gnm()
                if self == _cg and not _cc() then
                    if _enumFilter[method] then
                        local raw = {_prevNc(self, ...)}
                        local list = raw[1]
                        if type(list) == "table" then
                            local clean = {}
                            for i = 1, #list do
                                if list[i] ~= _gui then clean[#clean + 1] = list[i] end
                            end
                            return clean
                        end
                        return unpack(raw)
                    end
                    if _findFilter[method] then
                        local args = {...}
                        if type(args[1]) == "string" and args[1] == _gui.Name then return nil end
                    end
                end
                return _prevNc(self, ...)
            end)
            pcall(function() _SentryCompat.sr(mt, true) end)
        end)
    end
end

-- ───────────────────────────────────────────────────────────────────
-- STEALTH BLOCK 3: Console Output Scrubbing
-- ───────────────────────────────────────────────────────────────────
do
    local _realWarn  = warn
    local _realPrint = print
    local _realError = error
    _SC.realWarn = _realWarn

    warn = function(...)
        local s = tostring(select(1, ...))
        if s:find("Sentry") or s:find("sentry") or s:find("SENTRY") then return end
        return _realWarn(...)
    end

    print = function(...)
        local s = tostring(select(1, ...))
        if s:find("Sentry") or s:find("sentry") or s:find("SENTRY") then return end
        return _realPrint(...)
    end

    error = function(msg, ...)
        if type(msg) == "string" and (msg:find("Sentry") or msg:find("sentry")) then return end
        return _realError(msg, ...)
    end

    pcall(function()
        local SC = game:GetService("ScriptContext")
        SC.Error:Connect(function(message, trace, script) end)
    end)
end

-- ───────────────────────────────────────────────────────────────────
-- STEALTH BLOCK 4: Environment Fingerprint Cleanup
-- Drawing and request PRESERVED. Data-heavy, low instruction count.
-- ───────────────────────────────────────────────────────────────────
do
    local _ggenv = _SC.ggenv
    local _fingerprints = {
        "hookmetamethod", "newcclosure", "getrawmetatable", "setreadonly",
        "make_writeable", "hookfunction", "replaceclosure", "restorefunction",
        "clonefunction", "cloneref",
        "iscclosure", "islclosure", "isexecutorclosure",
        "is_synapse_function", "is_sirhurt_closure",
        "checkcaller", "getcallingscript",
        "getthreadidentity", "setthreadidentity",
        "getidentity", "setidentity", "get_thread_identity",
        "getgenv", "getrenv", "getreg",
        "getgc", "getinstances", "getnilinstances",
        "getloadedmodules", "getscripts", "getrunningscripts",
        "getupvalues", "setupvalue", "getupvalue",
        "getconstants", "setconstant", "getconstant",
        "getprotos", "getproto", "getstack", "setstack",
        "getinfo", "getnamecallmethod",
        "getconnections", "firesignal", "fireclickdetector",
        "gethiddenproperty", "sethiddenproperty",
        "syn", "SYN_LIB", "Synapse",
        "KRNL_LOADED", "krnl",
        "Fluxus", "is_fluxus", "fluxus",
        "SIRHURT_LOADED", "sirhurt",
        "Arceus", "ArceusX",
        "XENO_LOADED", "Xeno",
        "Sentinel", "SENTINEL_LOADED",
        "saveinstance", "decompile", "disassemble",
        "setclipboard", "toclipboard",
        "writefile", "readfile", "isfile", "isfolder",
        "makefolder", "delfolder", "delfile", "listfiles", "appendfile",
        "crypt", "base64_encode", "base64_decode",
    }
    for _, name in ipairs(_fingerprints) do
        if _ggenv then
            pcall(function()
                local env = _ggenv()
                if env and env[name] ~= nil then env[name] = nil end
            end)
        end
        pcall(function() if _G[name] ~= nil then _G[name] = nil end end)
        pcall(function() if shared[name] ~= nil then shared[name] = nil end end)
    end
    pcall(function()
        if _ggenv then
            local env = _ggenv()
            if env and env.syn then env.syn = nil end
        end
    end)
end

-- ───────────────────────────────────────────────────────────────────
-- STEALTH BLOCK 5: _G Cleanup + Introspection Stubs
-- ───────────────────────────────────────────────────────────────────
do
    if _G.__SentrySpoofed then
        _G.__rbxNativeIdCache = _G.__SentrySpoofed
        _G.__SentrySpoofed = nil
    end
    if _G.__SentryReal then
        _G.__rbxNativeIdOrigin = _G.__SentryReal
        _G.__SentryReal = nil
    end
    for k, _ in pairs(_G) do
        if type(k) == "string" and (k:find("Sentry") or k:find("sentry")) then
            _G[k] = nil
        end
    end

    local _dummyT = function() return {} end
    local _dummyF = function() return false end
    local _stubs = {
        getgc = _dummyT, getinstances = _dummyT, getnilinstances = _dummyT,
        getscripts = _dummyT, getrunningscripts = _dummyT,
        getloadedmodules = _dummyT, getconnections = _dummyT,
        getupvalues = _dummyT, getconstants = _dummyT,
        getprotos = _dummyT, getstack = _dummyT,
        iscclosure = _dummyF, islclosure = _dummyF,
        isexecutorclosure = _dummyF, checkcaller = _dummyF,
    }
    local _ggenv = _SC.ggenv
    if _ggenv then
        pcall(function()
            local env = _ggenv()
            for name, stub in pairs(_stubs) do
                if env then env[name] = stub end
            end
        end)
    end

    _G.__rbxAccessibilityReady = true
    if _SC.realWarn then _SC.realWarn("[RbxNative] Accessibility provider initialized") end
end

