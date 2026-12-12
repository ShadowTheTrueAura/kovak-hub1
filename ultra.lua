-- Kovak HUB v19 - ultra (modo Ultra)
-- Pacote extra de funções. Tudo é CLIENT-SIDE e feito só com o que existe no Roblox
-- (Humanoid, Lighting, Highlight...). Nada aqui usa remotes inventados.
-- Não testado no Roblox: cada função é independente e desliga em Parar tudo.

local K = shared.Kovak
local S = {}
K.mods.ultra = S

local CFG = K.CFG
local Players = game:GetService("Players")
local RS = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local WS = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

-- ===================== Defaults (precisam existir antes de loadConfig) =====================
local DEFAULTS = {
    U_BHop = false, U_InfJump = false, U_LongJump = false, U_LongJumpPower = 1.6,
    U_AirStrafe = false, U_AirSpeed = 40, U_AntiVoid = false, U_VoidY = -80,
    U_AntiFling = false, U_AntiRagdoll = false, U_Hitbox = false, U_HitboxSize = 9,
    U_Combo = false, U_Cooldowns = false, U_LowHP = false, U_LowHPPct = 35,
    U_AutoCounter = false, U_CounterRange = 24, U_NoEffects = false, U_LagReducer = false,
    U_FPSCap = 0, U_Crosshair = false, U_Nearby = false, U_SpinBot = false, U_SpinSpeed = 18,
    U_LockSpeed = false, U_Speed = 16, U_LockJump = false, U_Jump = 50,
    U_AutoReexec = false, U_Brightness = false, U_BrightValue = 2,
    U_HeadFloat = false, U_FloatHeight = 4,
    U_InvisBlock = false, U_NoAnimUlt = false, U_BlockLock = false, U_DeathTP = false,
    U_NoDashCD = false, U_NoStun = false, U_NoSlow = false, U_KeepJump = false,
}
for k, v in pairs(DEFAULTS) do if CFG[k] == nil then CFG[k] = v end end
pcall(K.loadConfig) -- reaplica valores salvos para as chaves acima

local conns = {}
local function bind(name, signal, fn)
    if conns[name] then conns[name]:Disconnect() end
    conns[name] = signal:Connect(fn)
end
local function unbind(name)
    if conns[name] then conns[name]:Disconnect() conns[name] = nil end
end
local function hum() return K.getHum() end
local function root() return K.getRoot() end

-- ===================== Movimento =====================

function S.setBHop(on)
    CFG.U_BHop = on
    if not on then unbind("bhop") return end
    bind("bhop", RS.Heartbeat, function()
        local h = hum()
        if h and h.MoveDirection.Magnitude > 0 and h.FloorMaterial ~= Enum.Material.Air
            and h:GetState() ~= Enum.HumanoidStateType.Jumping then
            h.Jump = true
        end
    end)
end

function S.setInfJump(on)
    CFG.U_InfJump = on
    if not on then unbind("infjump") return end
    bind("infjump", UIS.JumpRequest, function()
        local h = hum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end)
end

function S.setLongJump(on)
    CFG.U_LongJump = on
    if not on then unbind("longjump") return end
    local boosting = false
    bind("longjump", RS.Heartbeat, function()
        local h, r = hum(), root()
        if not h or not r then return end
        if h:GetState() == Enum.HumanoidStateType.Jumping and not boosting and h.MoveDirection.Magnitude > 0 then
            boosting = true
            local v = r.AssemblyLinearVelocity
            local flat = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z).Unit * (h.WalkSpeed * CFG.U_LongJumpPower)
            r.AssemblyLinearVelocity = Vector3.new(flat.X, v.Y, flat.Z)
            task.delay(0.35, function() boosting = false end)
        end
    end)
end

function S.setAirStrafe(on)
    CFG.U_AirStrafe = on
    if not on then unbind("airstrafe") return end
    bind("airstrafe", RS.Heartbeat, function(dt)
        local h, r = hum(), root()
        if not h or not r or h.FloorMaterial ~= Enum.Material.Air then return end
        if K.actionBusy and K.actionBusy() then return end
        local md = h.MoveDirection
        if md.Magnitude < 0.1 then return end
        local v = r.AssemblyLinearVelocity
        local want = Vector3.new(md.X, 0, md.Z) * CFG.U_AirSpeed
        local flat = Vector3.new(v.X, 0, v.Z):Lerp(want, math.clamp(dt * 4, 0, 1))
        r.AssemblyLinearVelocity = Vector3.new(flat.X, v.Y, flat.Z)
    end)
end

local lastSafe = nil
function S.setAntiVoid(on)
    CFG.U_AntiVoid = on
    if not on then unbind("antivoid") return end
    local acc = 0
    bind("antivoid", RS.Heartbeat, function(dt)
        local h, r = hum(), root()
        if not h or not r then return end
        acc = acc + dt
        if h.FloorMaterial ~= Enum.Material.Air and acc > 0.4 then
            acc = 0
            lastSafe = r.CFrame
        end
        if r.Position.Y < CFG.U_VoidY and lastSafe then
            r.AssemblyLinearVelocity = Vector3.zero
            r.CFrame = lastSafe + Vector3.new(0, 4, 0)
            K.notify("Anti-Void", "Resgatado para a última posição segura.", 3)
        end
    end)
end

local savedSpot = nil
function S.saveSpot()
    local r = root()
    if r then savedSpot = r.CFrame K.notify("Local salvo", "Posição guardada.", 2) end
end
function S.goSpot()
    local r = root()
    if r and savedSpot then r.CFrame = savedSpot + Vector3.new(0, 3, 0) else K.notify("Local", "Nenhum local salvo.", 2) end
end

function S.setSpinBot(on)
    CFG.U_SpinBot = on
    if not on then
        unbind("spinbot")
        local r = root()
        if r then r.AssemblyAngularVelocity = Vector3.zero end
        return
    end
    bind("spinbot", RS.Heartbeat, function()
        if K.actionBusy and K.actionBusy() then return end
        local r = root()
        if r then r.AssemblyAngularVelocity = Vector3.new(0, CFG.U_SpinSpeed, 0) end
    end)
end

function S.setLockSpeed(on)
    CFG.U_LockSpeed = on
    if not on then unbind("lockspeed") return end
    bind("lockspeed", RS.Heartbeat, function()
        local h = hum()
        if h and h.WalkSpeed ~= CFG.U_Speed then h.WalkSpeed = CFG.U_Speed end
    end)
end

function S.setLockJump(on)
    CFG.U_LockJump = on
    if not on then unbind("lockjump") return end
    bind("lockjump", RS.Heartbeat, function()
        local h = hum()
        if h then
            if h.UseJumpPower then
                if h.JumpPower ~= CFG.U_Jump then h.JumpPower = CFG.U_Jump end
            elseif h.JumpHeight ~= CFG.U_Jump / 7 then
                h.JumpHeight = CFG.U_Jump / 7
            end
        end
    end)
end

local floatPart
function S.setHeadFloat(on)
    CFG.U_HeadFloat = on
    if floatPart then floatPart:Destroy() floatPart = nil end
    if not on then unbind("headfloat") return end
    bind("headfloat", RS.Heartbeat, function()
        local h, r = hum(), root()
        if not h or not r then return end
        local ray = WS:Raycast(r.Position, Vector3.new(0, -60, 0), (function()
            local p = RaycastParams.new()
            p.FilterType = Enum.RaycastFilterType.Exclude
            p.FilterDescendantsInstances = {LP.Character}
            return p
        end)())
        if ray then
            local want = ray.Position.Y + h.HipHeight + r.Size.Y / 2 + CFG.U_FloatHeight
            if r.Position.Y < want then
                local v = r.AssemblyLinearVelocity
                r.AssemblyLinearVelocity = Vector3.new(v.X, math.clamp((want - r.Position.Y) * 10, 0, 60), v.Z)
            end
        end
    end)
end

-- ===================== Status do personagem / dash =====================

-- O jogo marca o personagem com objetos "Freeze" (stun), "Slowed" e "NoJump"; apagar do lado do cliente
-- libera o movimento. O cooldown do dash é lido do atributo NoDashCooldown do Workspace.
local function statusKiller(name, cfgKey)
    return function(on)
        CFG[cfgKey] = on
        unbind("st_" .. name)
        if not on then return end
        local function kill(c)
            local o = c and c:FindFirstChild(name)
            if o then pcall(function() o:Destroy() end) end
        end
        bind("st_" .. name, RS.Heartbeat, function() kill(LP.Character) end)
    end
end
local stunKill = statusKiller("Freeze", "U_NoStun")
function S.setNoStun(on)
    stunKill(on)
    unbind("st_Stunned")
    if on then
        bind("st_Stunned", RS.Heartbeat, function()
            local c = LP.Character
            local o = c and c:FindFirstChild("Stunned")
            if o then pcall(function() o:Destroy() end) end
            local h = c and K.getHum(c)
            if h and h.PlatformStand and not CFG.U_SpinBot then h.PlatformStand = false end
        end)
    end
end
S.setNoSlow = statusKiller("Slowed", "U_NoSlow")
S.setKeepJump = statusKiller("NoJump", "U_KeepJump")

function S.setNoDashCD(on)
    CFG.U_NoDashCD = on
    unbind("nodashcd")
    pcall(function()
        WS:SetAttribute("EffectAffects", 1)
        WS:SetAttribute("NoDashCooldown", on and true or false)
    end)
    if on then
        -- reaplica caso o jogo reescreva o atributo
        local acc = 0
        bind("nodashcd", RS.Heartbeat, function(dt)
            acc = acc + dt
            if acc < 1 then return end
            acc = 0
            if WS:GetAttribute("NoDashCooldown") ~= true then pcall(function() WS:SetAttribute("NoDashCooldown", true) end) end
        end)
    end
end

-- ===================== Animações / bloqueio =====================
local BLOCK_ANIM = "10470389827"
local ULT_ANIMS = {"12447707844", "12342141464", "12772543293"}

local function animKiller(name, match)
    return function(on)
        unbind(name)
        if not on then return end
        bind(name, RS.Stepped, function()
            local h = hum()
            local an = h and h:FindFirstChildOfClass("Animator")
            if not an then return end
            for _, tr in ipairs(an:GetPlayingAnimationTracks()) do
                local id = K.animIdOf(tr)
                if id and match(id) then
                    pcall(function() tr:Stop(0) end)
                end
            end
        end)
    end
end
local invis = animKiller("invisblock", function(id) return id == BLOCK_ANIM end)
function S.setInvisBlock(on) CFG.U_InvisBlock = on invis(on) end
local noUlt = animKiller("noanimult", function(id)
    for _, v in ipairs(ULT_ANIMS) do if id == v then return true end end
    return false
end)
function S.setNoAnimUlt(on) CFG.U_NoAnimUlt = on noUlt(on) end

-- Trava no inimigo mais próximo (corpo e câmera) enquanto a sua animação de block toca
function S.setBlockLock(on)
    CFG.U_BlockLock = on
    unbind("blocklock")
    if not on then return end
    bind("blocklock", RS.RenderStepped, function()
        local h, r = hum(), root()
        if not h or not r then return end
        local blocking = false
        for _, tr in ipairs(h:GetPlayingAnimationTracks()) do
            if K.animIdOf(tr) == BLOCK_ANIM then blocking = true break end
        end
        if not blocking then return end
        local e = K.closestEnemy(80)
        local er = e and K.getRoot(e)
        if not er then return end
        local flat = Vector3.new(er.Position.X, r.Position.Y, er.Position.Z)
        if (flat - r.Position).Magnitude > 0.1 then r.CFrame = CFrame.lookAt(r.Position, flat) end
        local cam = WS.CurrentCamera
        if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, er.Position + Vector3.new(0, 1.5, 0)) end
    end)
end

-- Volta para onde você morreu
local deathCF
function S.setDeathTP(on)
    CFG.U_DeathTP = on
    unbind("deathtp") unbind("deathtp2")
    if not on then return end
    local function watch(char)
        local h = char:WaitForChild("Humanoid", 5)
        if h then h.Died:Connect(function()
            local r = K.getRoot(char)
            if r then deathCF = r.CFrame end
        end) end
    end
    if LP.Character then task.spawn(watch, LP.Character) end
    bind("deathtp", LP.CharacterAdded, function(char)
        task.spawn(watch, char)
        local r = char:WaitForChild("HumanoidRootPart", 8)
        if r and deathCF then task.wait(0.6) r.CFrame = deathCF + Vector3.new(0, 3, 0) end
    end)
end

-- ===================== Defesa =====================

function S.setAntiFling(on)
    CFG.U_AntiFling = on
    if not on then unbind("antifling") unbind("antifling2") return end
    bind("antifling", RS.Heartbeat, function()
        local r = root()
        if not r then return end
        local v = r.AssemblyLinearVelocity
        if v.Magnitude > 350 then r.AssemblyLinearVelocity = Vector3.zero end
        if r.AssemblyAngularVelocity.Magnitude > 80 and not CFG.U_SpinBot then r.AssemblyAngularVelocity = Vector3.zero end
    end)
    local acc = 0
    bind("antifling2", RS.Stepped, function(_, dt)
        acc = acc + dt
        if acc < 0.3 then return end
        acc = 0
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                for _, part in ipairs(p.Character:GetChildren()) do
                    if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
                end
            end
        end
    end)
end

function S.setAntiRagdoll(on)
    CFG.U_AntiRagdoll = on
    if not on then unbind("antiragdoll") return end
    bind("antiragdoll", RS.Heartbeat, function()
        local h = hum()
        if not h then return end
        local st = h:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown
            or st == Enum.HumanoidStateType.PlatformStanding then
            h:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        if h.PlatformStand then h.PlatformStand = false end
    end)
end

local counterSeen = setmetatable({}, {__mode = "k"})
local lastCounter = 0
function S.setAutoCounter(on)
    CFG.U_AutoCounter = on
    if not on then unbind("autocounter") return end
    local acc = 0
    bind("autocounter", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.08 then return end
        acc = 0
        if tick() - lastCounter < 1.2 then return end
        for _, e in ipairs(K.getEnemiesInRange(CFG.U_CounterRange)) do
            if e.hum then
                for _, tr in ipairs(e.hum:GetPlayingAnimationTracks()) do
                    if tr.Length >= (CFG.SkillAnimMin or 0.7) and tr.TimePosition < 0.3 and not counterSeen[tr] then
                        counterSeen[tr] = true
                        lastCounter = tick()
                        K.counter()
                        return
                    end
                end
            end
        end
    end)
end

-- ===================== Combate =====================

local hbOrig = {}
local function hbRestore()
    for part, size in pairs(hbOrig) do
        if part and part.Parent then
            pcall(function() part.Size = size part.Transparency = 1 end)
        end
    end
    hbOrig = {}
end
function S.setHitbox(on)
    CFG.U_Hitbox = on
    if not on then unbind("hitbox") hbRestore() return end
    local acc = 0
    bind("hitbox", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.25 then return end
        acc = 0
        for _, e in ipairs(K.getEnemiesInRange(80)) do
            local r = e.root
            if r and not r.Anchored then
                if not hbOrig[r] then hbOrig[r] = r.Size end
                local s = CFG.U_HitboxSize
                r.Size = Vector3.new(s, s, s)
                r.Transparency = 0.8
                r.CanCollide = false
            end
        end
    end)
end

-- ===================== HUDs =====================
local hudGui
local function ensureHud()
    if hudGui and hudGui.Parent then return hudGui end
    hudGui = Instance.new("ScreenGui")
    hudGui.Name = "KovakUltraHUD"
    hudGui.ResetOnSpawn = false
    hudGui.Parent = K.getGuiParent()
    return hudGui
end
local function mkLabel(name, pos, size)
    local g = ensureHud()
    local l = g:FindFirstChild(name)
    if l then l:Destroy() end
    l = Instance.new("TextLabel")
    l.Name = name
    l.Size = size
    l.Position = pos
    l.BackgroundColor3 = Color3.fromRGB(16, 12, 28)
    l.BackgroundTransparency = 0.3
    l.TextColor3 = Color3.fromRGB(235, 230, 255)
    l.Font = Enum.Font.GothamMedium
    l.TextSize = 12
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Top
    l.Text = ""
    l.Parent = g
    Instance.new("UICorner", l).CornerRadius = UDim.new(0, 8)
    local pad = Instance.new("UIPadding", l)
    pad.PaddingLeft, pad.PaddingTop = UDim.new(0, 8), UDim.new(0, 6)
    return l
end

local comboCount, comboLast, lastUse = 0, 0, {}
local comboLabel, cdLabel
local function onAction(id)
    lastUse[id] = tick()
    if id == "M1" then
        if tick() - comboLast > 2 then comboCount = 0 end
        comboCount = comboCount + 1
        comboLast = tick()
    end
end
local actionRefs = 0
local function needActions(delta)
    actionRefs = math.max(0, actionRefs + delta)
    if actionRefs > 0 then
        K.setActionHandler("ultra", onAction)
    else
        K.setActionHandler("ultra", function() end)
    end
end

local function removeHud(name)
    if hudGui then
        local l = hudGui:FindFirstChild(name)
        if l then l:Destroy() end
    end
end

function S.setCombo(on)
    local was = CFG.U_Combo
    CFG.U_Combo = on
    if on then
        if not was then needActions(1) end
        comboLabel = mkLabel("Combo", UDim2.new(0.5, -60, 0.72, 0), UDim2.fromOffset(120, 34))
        comboLabel.TextXAlignment = Enum.TextXAlignment.Center
        comboLabel.TextSize = 16
        bind("combohud", RS.Heartbeat, function()
            if not comboLabel then return end
            if tick() - comboLast > 2 then comboCount = 0 end
            comboLabel.Visible = comboCount > 0
            comboLabel.Text = "COMBO x" .. comboCount
        end)
    else
        if was then needActions(-1) end
        unbind("combohud") removeHud("Combo") comboLabel = nil
    end
end

local CD_IDS = {"Skill1", "Skill2", "Skill3", "Skill4", "Ult", "Counter", "Dash"}
function S.setCooldowns(on)
    local was = CFG.U_Cooldowns
    CFG.U_Cooldowns = on
    if on then
        if not was then needActions(1) end
        cdLabel = mkLabel("Cooldowns", UDim2.new(0, 10, 0.4, 0), UDim2.fromOffset(150, 128))
        local acc = 0
        bind("cdhud", RS.Heartbeat, function(dt)
            acc = acc + dt
            if acc < 0.1 or not cdLabel then return end
            acc = 0
            local lines = {}
            for _, id in ipairs(CD_IDS) do
                local t = lastUse[id]
                lines[#lines + 1] = string.format("%-8s %s", id, t and string.format("%.1fs atrás", tick() - t) or "-")
            end
            cdLabel.Text = table.concat(lines, "\n")
        end)
    else
        if was then needActions(-1) end
        unbind("cdhud") removeHud("Cooldowns") cdLabel = nil
    end
end

function S.setNearby(on)
    CFG.U_Nearby = on
    if not on then unbind("nearby") removeHud("Nearby") return end
    local lab = mkLabel("Nearby", UDim2.new(0, 10, 0.2, 0), UDim2.fromOffset(190, 92))
    local acc = 0
    bind("nearby", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.3 then return end
        acc = 0
        local lines = {}
        for i, e in ipairs(K.getEnemiesInRange(200)) do
            if i > 5 then break end
            local h = e.hum
            local pct = h and h.MaxHealth > 0 and math.floor(h.Health / h.MaxHealth * 100) or 0
            lines[#lines + 1] = string.format("%s  %d%%  %dm", e.player and e.player.DisplayName or e.char.Name, pct, math.floor(e.dist))
        end
        lab.Text = #lines > 0 and table.concat(lines, "\n") or "Ninguém perto"
    end)
end

function S.setCrosshair(on)
    CFG.U_Crosshair = on
    removeHud("XhairH") removeHud("XhairV")
    if not on then return end
    local g = ensureHud()
    for _, d in ipairs({{"XhairH", UDim2.fromOffset(16, 2)}, {"XhairV", UDim2.fromOffset(2, 16)}}) do
        local f = Instance.new("Frame")
        f.Name = d[1]
        f.AnchorPoint = Vector2.new(0.5, 0.5)
        f.Position = UDim2.fromScale(0.5, 0.5)
        f.Size = d[2]
        f.BorderSizePixel = 0
        f.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
        f.Parent = g
    end
end

-- ===================== Visual / desempenho =====================
local lowHL = {}
function S.setLowHP(on)
    CFG.U_LowHP = on
    if not on then
        unbind("lowhp")
        for _, h in pairs(lowHL) do pcall(function() h:Destroy() end) end
        lowHL = {}
        return
    end
    local acc = 0
    bind("lowhp", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.3 then return end
        acc = 0
        local seen = {}
        for _, e in ipairs(K.getEnemiesInRange(500)) do
            local h = e.hum
            if h and h.MaxHealth > 0 and h.Health / h.MaxHealth * 100 <= CFG.U_LowHPPct then
                seen[e.char] = true
                if not lowHL[e.char] then
                    local hl = Instance.new("Highlight")
                    hl.FillColor = Color3.fromRGB(255, 50, 70)
                    hl.OutlineColor = Color3.new(1, 1, 1)
                    hl.FillTransparency = 0.45
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Adornee = e.char
                    hl.Parent = e.char
                    lowHL[e.char] = hl
                end
            end
        end
        for ch, hl in pairs(lowHL) do
            if not seen[ch] or not ch.Parent then hl:Destroy() lowHL[ch] = nil end
        end
    end)
end

local fxOff = {}
function S.setNoEffects(on)
    CFG.U_NoEffects = on
    if on then
        for _, o in ipairs(Lighting:GetChildren()) do
            if o:IsA("PostEffect") or o:IsA("Atmosphere") then
                if fxOff[o] == nil then fxOff[o] = o.Enabled ~= nil and o.Enabled or true end
                if o:IsA("PostEffect") then o.Enabled = false end
            end
        end
        local cam = WS.CurrentCamera
        if cam then
            for _, o in ipairs(cam:GetChildren()) do
                if o:IsA("PostEffect") then fxOff[o] = o.Enabled o.Enabled = false end
            end
        end
    else
        for o, was in pairs(fxOff) do
            if o and o.Parent and o:IsA("PostEffect") then o.Enabled = was end
        end
        fxOff = {}
    end
end

local lagOff = {}
function S.setLagReducer(on)
    CFG.U_LagReducer = on
    if not on then
        unbind("lagadd")
        for o, was in pairs(lagOff) do if o and o.Parent then pcall(function() o.Enabled = was end) end end
        lagOff = {}
        return
    end
    local function kill(o)
        if (o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Smoke") or o:IsA("Fire") or o:IsA("Sparkles"))
            and lagOff[o] == nil then
            local ch = o:FindFirstAncestorOfClass("Model")
            if ch and ch == LP.Character then return end
            lagOff[o] = o.Enabled
            o.Enabled = false
        end
    end
    task.spawn(function()
        local n = 0
        for _, o in ipairs(WS:GetDescendants()) do
            kill(o)
            n = n + 1
            if n % 400 == 0 then task.wait() end
        end
    end)
    bind("lagadd", WS.DescendantAdded, kill)
end

function S.setFPSCap(v)
    CFG.U_FPSCap = v
    if v and v > 0 and typeof(setfpscap) == "function" then pcall(setfpscap, v) end
end

local oldLight
function S.setBrightness(on)
    CFG.U_Brightness = on
    if on then
        oldLight = oldLight or {Lighting.Brightness, Lighting.GlobalShadows, Lighting.OutdoorAmbient}
        bind("bright", RS.Heartbeat, function()
            Lighting.Brightness = CFG.U_BrightValue
            Lighting.GlobalShadows = false
            Lighting.OutdoorAmbient = Color3.fromRGB(160, 160, 160)
        end)
    else
        unbind("bright")
        if oldLight then
            Lighting.Brightness, Lighting.GlobalShadows, Lighting.OutdoorAmbient = oldLight[1], oldLight[2], oldLight[3]
            oldLight = nil
        end
    end
end

-- ===================== Servidor / sessão =====================

function S.hopSmall()
    local placeId = game.PlaceId
    local ok, body = pcall(function()
        return game:HttpGet("https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100")
    end)
    if not ok then K.notify("Server Hop", "Falha ao listar servidores.", 4) return end
    local okD, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not okD or type(data) ~= "table" or not data.data then K.notify("Server Hop", "Resposta inválida.", 4) return end
    for _, sv in ipairs(data.data) do
        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers - 1 and sv.playing >= 2 then
            K.notify("Server Hop", "Indo para servidor com " .. sv.playing .. " jogadores.", 3)
            pcall(function() game:GetService("TeleportService"):TeleportToPlaceInstance(placeId, sv.id, LP) end)
            return
        end
    end
    K.notify("Server Hop", "Nenhum servidor adequado.", 4)
end

function S.setAutoReexec(on)
    CFG.U_AutoReexec = on
    if on and typeof(queue_on_teleport) == "function" and shared.KovakBaseUrl then
        pcall(queue_on_teleport, 'loadstring(game:HttpGet("' .. shared.KovakBaseUrl .. 'loader.lua"))()')
    end
end

-- ===================== Perfis =====================
local function profileFile(name) return "KovakHUB_Profile_" .. tostring(name):gsub("[^%w_%-]", "") .. ".json" end
function S.saveProfile(name)
    if not name or name == "" then K.notify("Perfil", "Digite um nome.", 3) return false end
    local data = K.buildConfigData()
    local ok, json = pcall(function() return HttpService:JSONEncode(data) end)
    if ok and pcall(writefile, profileFile(name), json) then K.notify("Perfil", "Salvo: " .. name, 3) return true end
    K.notify("Perfil", "Falha ao salvar.", 3)
    return false
end
function S.loadProfile(name)
    local ok, raw = pcall(readfile, profileFile(name))
    if not ok then K.notify("Perfil", "Não encontrado: " .. tostring(name), 3) return false end
    local okD, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if okD and type(data) == "table" then K.applyConfigData(data) K.notify("Perfil", "Carregado: " .. name .. " (reabra a UI p/ refletir)", 4) return true end
    return false
end
function S.listProfiles()
    local out = {}
    local ok, files = pcall(listfiles, ".")
    if ok and type(files) == "table" then
        for _, f in ipairs(files) do
            local n = tostring(f):match("KovakHUB_Profile_([%w_%-]+)%.json$")
            if n then table.insert(out, n) end
        end
    end
    return out
end

-- ===================== Registro para a UI =====================
-- {grupo, cfg, título pt, título en, setter, descrição}
S.FEATURES = {
    {"Defesa", "U_BlockLock", "Travar no inimigo ao bloquear", "Lock on while blocking", S.setBlockLock, "Enquanto sua animação de block toca, corpo e câmera miram o inimigo mais próximo."},
    {"Visual", "U_InvisBlock", "Block invisível", "Invisible block", S.setInvisBlock, "Esconde a animação do seu block (só no seu cliente)."},
    {"Visual", "U_NoAnimUlt", "Sem animação de ult", "No ult animation", S.setNoAnimUlt, "Para as animações de ult conhecidas no seu cliente."},
    {"Movimento", "U_DeathTP", "Voltar onde morreu", "Death TP", S.setDeathTP, "Ao renascer, teleporta para o local da morte."},
    {"Status", "U_NoDashCD", "Dash sem cooldown", "No dash cooldown", S.setNoDashCD, "Liga o atributo NoDashCooldown do mapa (dash sem esperar)."},
    {"Status", "U_NoStun", "Sem stun", "No stun", S.setNoStun, "Remove o marcador Freeze do seu personagem."},
    {"Status", "U_NoSlow", "Sem lentidão", "No slow", S.setNoSlow, "Remove o marcador Slowed."},
    {"Status", "U_KeepJump", "Pular sempre", "Keep jumping", S.setKeepJump, "Remove o marcador NoJump."},
    {"Movimento", "U_BHop", "Bunny Hop automático", "Auto Bunny Hop", S.setBHop, "Pula sozinho ao tocar o chão enquanto você anda."},
    {"Movimento", "U_InfJump", "Pulo infinito", "Infinite Jump", S.setInfJump, "Cada toque no pulo vale no ar."},
    {"Movimento", "U_LongJump", "Long Jump", "Long Jump", S.setLongJump, "Impulso horizontal ao pular."},
    {"Movimento", "U_AirStrafe", "Controle no ar", "Air Control", S.setAirStrafe, "Muda de direção no ar com o analógico."},
    {"Movimento", "U_AntiVoid", "Anti-Void (resgate)", "Anti-Void rescue", S.setAntiVoid, "Volta à última posição segura se cair no vazio."},
    {"Movimento", "U_SpinBot", "Spin Bot", "Spin Bot", S.setSpinBot, "Gira o personagem rápido (atrapalha a mira inimiga)."},
    {"Movimento", "U_LockSpeed", "Travar velocidade", "Lock WalkSpeed", S.setLockSpeed, "Mantém o WalkSpeed escolhido mesmo se o jogo resetar."},
    {"Movimento", "U_LockJump", "Travar pulo", "Lock Jump", S.setLockJump, "Mantém a força do pulo escolhida."},
    {"Movimento", "U_HeadFloat", "Flutuar sobre o chão", "Hover over ground", S.setHeadFloat, "Mantém você a X studs acima do chão."},
    {"Defesa", "U_AntiFling", "Anti-Fling", "Anti-Fling", S.setAntiFling, "Zera velocidade absurda e desliga colisão de outros jogadores."},
    {"Defesa", "U_AntiRagdoll", "Anti-Ragdoll (cliente)", "Anti-Ragdoll (client)", S.setAntiRagdoll, "Tenta levantar o personagem de Ragdoll/FallingDown."},
    {"Defesa", "U_AutoCounter", "Auto Counter", "Auto Counter", S.setAutoCounter, "Usa o Counter quando um inimigo próximo inicia uma animação longa (skill)."},
    {"Combate", "U_Hitbox", "Hitbox maior (cliente)", "Bigger hitbox (client)", S.setHitbox, "Aumenta o HumanoidRootPart dos inimigos localmente."},
    {"Combate", "U_Combo", "Contador de combo", "Combo counter", S.setCombo, "Mostra COMBO xN dos seus M1."},
    {"Combate", "U_Cooldowns", "Painel de uso das skills", "Skill use panel", S.setCooldowns, "Mostra há quantos segundos você usou cada ação."},
    {"Combate", "U_LowHP", "Destacar inimigo com pouca vida", "Highlight low-HP enemies", S.setLowHP, "Highlight vermelho abaixo da % escolhida."},
    {"Visual", "U_Nearby", "Lista de inimigos próximos", "Nearby enemies list", S.setNearby, "Top 5 com vida e distância."},
    {"Visual", "U_Crosshair", "Mira no centro", "Crosshair", S.setCrosshair, "Cruz roxa no centro da tela."},
    {"Visual", "U_Brightness", "Mais brilho", "Extra brightness", S.setBrightness, "Clareia o mapa sem mexer em outras configs."},
    {"Desempenho", "U_NoEffects", "Remover efeitos de tela", "Remove screen effects", S.setNoEffects, "Desliga Blur/Bloom/ColorCorrection/SunRays."},
    {"Desempenho", "U_LagReducer", "Reduzir lag (partículas)", "Lag reducer (particles)", S.setLagReducer, "Desliga partículas, trails e beams de todos exceto você."},
    {"Sessão", "U_AutoReexec", "Reexecutar após teleporte", "Re-execute after teleport", S.setAutoReexec, "Reexecuta o Kovak ao trocar de servidor."},
}
S.SLIDERS = {
    {"U_LongJumpPower", "Força do Long Jump", "Long Jump power", 1, 3, 0.1},
    {"U_AirSpeed", "Velocidade no ar", "Air speed", 10, 120, 1},
    {"U_VoidY", "Altura do vazio (Y)", "Void height (Y)", -500, 0, 5},
    {"U_SpinSpeed", "Velocidade do Spin Bot", "Spin Bot speed", 2, 60, 1},
    {"U_Speed", "WalkSpeed travado", "Locked WalkSpeed", 8, 200, 1},
    {"U_Jump", "Pulo travado", "Locked jump", 20, 200, 1},
    {"U_FloatHeight", "Altura do hover (studs)", "Hover height (studs)", 1, 15, 0.5},
    {"U_CounterRange", "Alcance do Auto Counter", "Auto Counter range", 8, 60, 1},
    {"U_HitboxSize", "Tamanho da hitbox", "Hitbox size", 4, 30, 1},
    {"U_LowHPPct", "% de vida baixa", "Low HP %", 5, 80, 1},
    {"U_BrightValue", "Brilho", "Brightness", 1, 6, 0.1},
}

function S.reapply()
    for _, f in ipairs(S.FEATURES) do
        if CFG[f[2]] then pcall(f[5], true) end
    end
    if CFG.U_FPSCap and CFG.U_FPSCap > 0 then S.setFPSCap(CFG.U_FPSCap) end
end

function S.stopAll()
    for _, f in ipairs(S.FEATURES) do pcall(f[5], false) end
    for n in pairs(conns) do unbind(n) end
end
