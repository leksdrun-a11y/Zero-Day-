-- Zero Day v3.4 ALL-IN-ONE | MM2 | Delta | alt account only | by @Yeageros (TG) & @CyberZe
-- Pro: ключ во вкладке Key (Zero1/Zero2/Zero3), выдаёт @CyberZe в ТГ за 15 звёзд
-- FILL (не проверено на живом MM2): GetPlayerData/PlayerDataChanged, GunDrop, Gun.Shoot, Knife.Stab/Throw — дампни в Dex
-- ===== ID моделей (меняй тут) =====
local ZD_ASSETS = {
sahur = 138151705692565,      -- Tung Sahur: asset id Model/MeshPart (0 = выкл)
drone = 124994246147928,      -- FPV дрон: asset id Model/MeshPart (0 = встроенная моделька)
sahurHeight = 6,              -- высота морфа, studs
sahurYaw = 0,                 -- FILL: 90/180/-90 если морф смотрит не туда, куда идёшь
droneLength = 3.2,            -- длина дрона по большей горизонтальной оси, studs
droneYaw = 0,                 -- FILL: 90/180/-90 если нос дрона смотрит не вперёд
shahedModel = 16531510943,    -- Shahed: asset id модели
shahedSound = 106621472307027, -- Shahed: asset id звука мотора (0 = без звука)
shahedLength = 5,             -- длина по большей горизонтальной оси, studs
shahedYaw = 180,              -- FILL: 0/90/180/-90 если нос смотрит не вперёд
shahedSpeedMul = 4,           -- множитель топ-скорости относительно Drone Top Speed (слайдер 20-80 -> 80-320 studs/s)
shahedAccel = 2.2,            -- резкость разгона/торможения (больше = резче)
shahedRange = 3000,           -- дальность до потери сигнала, studs (у дрона 450)
shahedHitR = 7,               -- радиус касания игрока, studs
shahedBlasts = 7,             -- доп. взрывов при ударе
shahedFireS = 14,             -- сколько секунд горит огонь
}
-- ===== part 1 =====
do
print("[ZeroDay] core: старт выполнения")
local Players     = game:GetService("Players")
local RS          = game:GetService("RunService")
local WS          = game:GetService("Workspace")
local RepStorage  = game:GetService("ReplicatedStorage")
local LP          = Players.LocalPlayer
local genv        = (getgenv and getgenv()) or _G
local kRolePollS  = 2.5
local kRoleTtlS   = 30
local function publish(v)
genv.ZeroDay = v
pcall(function() _G.ZeroDay = v end)
pcall(function() if shared then shared.ZeroDay = v end end)
end
do
local old = genv.ZeroDay
if not old then pcall(function() old = _G.ZeroDay end) end
if not old then pcall(function() old = shared and shared.ZeroDay end) end
if type(old) == "table" and old.destroy then pcall(old.destroy) end
publish(nil)
end
local api = {ready = false}
publish(api)
local okCore, errCore = xpcall(function()
local CFG = {
Coins = false, GrabGun = false, Silent = false, Aura = false, AutoThrow = false,
FlingAll = false, FlingSheriff = false, FlingMurder = false, FlingRandom = false,
Invis = false, ESP = false, Speed = false, AntiAFK = true, Drone = false, Sahur = false, Shahed = false, ShahedBtn = false, Spin = false,
AuraDist = 12, FlingRange = 5, ShootCooldown = 1.2, Predict = 0.12, WalkSpeed = 28, DroneSpeed = 50, SpinSpeed = 2,
ThrowRange = 60, ThrowCooldown = 1.5,
}
local running = true
local conns = {}
local changeListeners, msgListeners = {}, {}
local seenErr = {}
local function dbg(tag, e)
local k = tag .. tostring(e)
if seenErr[k] then return end
seenErr[k] = true
warn("[ZeroDay] " .. tag .. ": " .. tostring(e))
end
local function connect(sig, fn)
local c = sig:Connect(function(...)
local ok, e = pcall(fn, ...)
if not ok then dbg("conn", e) end
end)
conns[#conns + 1] = c
return c
end
local function loop(dt, tag, fn)
task.spawn(function()
while running do
task.wait(dt)
local ok, e = pcall(fn)
if not ok then dbg(tag, e) end
end
end)
end
local function notify(key, v) for _, f in ipairs(changeListeners) do pcall(f, key, v) end end
api.onChange  = function(fn) changeListeners[#changeListeners + 1] = fn end
api.onMessage = function(fn) msgListeners[#msgListeners + 1] = fn end
api.CFG = CFG
api.set = function(k, v) CFG[k] = v; notify(k, v) end
local function char() return LP.Character end
local function hrp(c) c = c or char(); return c and c:FindFirstChild("HumanoidRootPart") end
local function hum(c) c = c or char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function alive(p) local h = p.Character and hum(p.Character); return h and h.Health > 0 end
local function findTool(plr, name)
local c = plr.Character
return (c and c:FindFirstChild(name)) or (plr == LP and plr:FindFirstChild("Backpack") and plr.Backpack:FindFirstChild(name))
end
local function touch(a, b)
local f = firetouchinterest or firetouchtransmitter
if not f then return end
pcall(function() f(a, b, 0); f(a, b, 1) end)
end
local roleData, seenRole = {}, {}
local getRolesRF
local lastRolePoll = 0
local roleTags = {
murder = {"Murderer", "MURDERER", "Murder"},
sheriff = {"Sheriff", "SHERIFF"},
}
local function mapRole(s)
s = tostring(s or ""):lower()
if s == "" then return nil end
if s:find("murder") then return "murder" end
if s:find("sheriff") or s:find("hero") then return "sheriff" end
return "innocent"
end
local function ingestRoles(data)
if type(data) ~= "table" then return false end
local n = 0
for name, info in pairs(data) do
if type(name) == "string" and type(info) == "table" then
local r = mapRole(info.Role or info.role)
if r then roleData[name] = {r = r, t = tick()}; n = n + 1 end
end
end
return n > 0
end
local function pollRoles(force)
if not force and tick() - lastRolePoll < kRolePollS then return end
lastRolePoll = tick()
if not (getRolesRF and getRolesRF.Parent) then
getRolesRF = RepStorage:FindFirstChild("GetPlayerData", true)
end
if getRolesRF and getRolesRF:IsA("RemoteFunction") then
local ok, d = pcall(function() return getRolesRF:InvokeServer() end)
if ok then ingestRoles(d) end
end
end
do
local pdc = RepStorage:FindFirstChild("PlayerDataChanged", true)
if pdc and pdc:IsA("RemoteEvent") then
connect(pdc.OnClientEvent, function(d) ingestRoles(d) end)
end
end
local function needRoles()
return CFG.ESP or CFG.Silent or CFG.FlingSheriff or CFG.FlingMurder
end
loop(kRolePollS, "roles", function()
if needRoles() then pollRoles(true) end
end)
local function roleByTeamOrValue(p)
local ok, teamName = pcall(function() return p.Team and p.Team.Name end)
if ok and teamName then
for role, names in pairs(roleTags) do
for _, n in ipairs(names) do
if teamName == n then return role end
end
end
end
for _, holder in ipairs({p, p:FindFirstChild("PlayerGui")}) do
if holder then
for role, names in pairs(roleTags) do
for _, n in ipairs(names) do
local v = holder:FindFirstChild(n)
if v and v:IsA("ValueBase") and (v.Value == true or v.Value == n) then return role end
end
end
end
end
return nil
end
local function roleOf(p)
if findTool(p, "Knife") then seenRole[p] = "murder"; return "murder" end
if findTool(p, "Gun") then seenRole[p] = "sheriff"; return "sheriff" end
local d = roleData[p.Name]
if d and tick() - d.t < kRoleTtlS then return d.r end
local byTag = roleByTeamOrValue(p)
if byTag then return byTag end
return seenRole[p] or "innocent"
end
local function watchPlayer(p)
connect(p.CharacterAdded, function() seenRole[p] = nil end)
end
for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
connect(Players.PlayerAdded, watchPlayer)
connect(Players.PlayerRemoving, function(p) seenRole[p] = nil; roleData[p.Name] = nil end)
local function murderer()
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and alive(p) and roleOf(p) == "murder" then return p end
end
end
local function equip(tool)
local h = hum()
if tool and h and tool.Parent ~= char() then h:EquipTool(tool) end
end
local coinCont, coinScan, coinBad = nil, 0, {}
loop(0.2, "coins", function()
if not (CFG.Coins and hrp() and alive(LP)) then return end
if not (coinCont and coinCont.Parent) or tick() - coinScan > 2 then
coinCont = WS:FindFirstChild("CoinContainer", true)
coinScan = tick()
end
if not coinCont then return end
local me = hrp()
local best, bd
for _, coin in ipairs(coinCont:GetChildren()) do
if coin:IsA("BasePart") and (coinBad[coin] or 0) < tick() and coin:FindFirstChildWhichIsA("TouchTransmitter") then
local d = (coin.Position - me.Position).Magnitude
if not bd or d < bd then best, bd = coin, d end
end
end
if not best then return end
coinBad[best] = tick() + 2.5
touch(me, best)
task.wait(0.05)
if best.Parent and hrp() and best:FindFirstChildWhichIsA("TouchTransmitter") then
hrp().CFrame = best.CFrame
end
end)
local grabbing = false
local function partOf(o)
if o:IsA("BasePart") then return o end
if o:IsA("Tool") then return o:FindFirstChild("Handle") end
if o:IsA("Model") then return o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart", true) end
return o:FindFirstChildWhichIsA("BasePart", true)
end
local function findGunDrop()
local gd = WS:FindFirstChild("GunDrop", true)
if gd then return gd end
for _, o in ipairs(WS:GetChildren()) do
local n = o.Name:lower()
if n:find("gundrop") or n:find("gun_drop") then return o end
end
end
local function grabGunOnce()
if grabbing then return false end
local me = hrp()
if not me or not alive(LP) or findTool(LP, "Knife") or findTool(LP, "Gun") then return false end
local gd = findGunDrop()
local part = gd and partOf(gd)
if not part then return false end
grabbing = true
local back = me.CFrame
local ok, e = pcall(function()
for _ = 1, 6 do
if not (part.Parent and hrp()) or findTool(LP, "Gun") then break end
hrp().CFrame = part.CFrame
touch(hrp(), part)
task.wait(0.15)
end
if hrp() then hrp().CFrame = back end
end)
grabbing = false
if not ok then dbg("grabgun", e) end
return true
end
loop(0.25, "grabgun", function()
if CFG.GrabGun then grabGunOnce() end
end)
local lastShot = 0
local gunRF = setmetatable({}, {__mode = "k"})
local function gunRemotes(gun)
local c = gunRF[gun]
if c and ((c.rf and c.rf.Parent) or (c.ev and c.ev.Parent)) then return c end
local kl = gun:FindFirstChild("KnifeLocal")
local cb = kl and kl:FindFirstChild("CreateBeam")
local rf = cb and cb:FindFirstChild("RemoteFunction")
local ev = gun:FindFirstChild("Shoot")
c = {rf = rf, ev = (ev and ev:IsA("RemoteEvent")) and ev or nil}
if c.rf or c.ev then gunRF[gun] = c end
return c
end
-- оба remote уходят параллельно и без WaitForChild: раньше InvokeServer ждал ответ, а до него висел WaitForChild(1с)
local function fireGun(gun, pos)
local c = gunRemotes(gun)
local me = hrp()
if c.rf then task.spawn(function() pcall(function() c.rf:InvokeServer(1, pos, "AH2") end) end) end
if c.ev and me then
local from = me.Position
task.spawn(function() pcall(function() c.ev:FireServer(CFrame.new(from), CFrame.new(pos)) end) end)
end
return c.rf ~= nil or c.ev ~= nil
end
local function equipNow(tool)
if tool.Parent == char() then return true end
equip(tool)
for _ = 1, 8 do
if tool.Parent == char() then return true end
RS.Heartbeat:Wait()
end
return tool.Parent == char()
end
-- lead = Predict + пинг; Y режем, иначе прыжок муррера уводит выстрел вверх
local function aimPos(mr)
local v = mr.AssemblyLinearVelocity
local ok, ping = pcall(function() return LP:GetNetworkPing() end)
local lead = CFG.Predict * 0.5 + ((ok and tonumber(ping)) or 0)
return mr.Position + Vector3.new(v.X, 0, v.Z) * lead
end
local function shoot()
local m = murderer()
if not m and tick() - lastRolePoll > 1 then pollRoles(true); m = murderer() end
local mr = m and m.Character and hrp(m.Character)
if not mr then return false end
local gun = findTool(LP, "Gun")
if not (gun and equipNow(gun)) then return false end
mr = m.Character and hrp(m.Character)
if not mr then return false end
lastShot = tick()
return fireGun(gun, aimPos(mr))
end
api.shoot = function()
if alive(LP) then return shoot() end
return false
end
loop(0.03, "silent", function()
if not (CFG.Silent and tick() - lastShot > CFG.ShootCooldown and alive(LP) and hrp()) then return end
if not findTool(LP, "Gun") then return end
local m = murderer()
local mr = m and m.Character and hrp(m.Character)
if not mr then return end
local params = RaycastParams.new()
params.FilterDescendantsInstances = {char()}
local origin = hrp().Position
local hit = WS:Raycast(origin, mr.Position - origin, params)
if hit and hit.Instance:IsDescendantOf(m.Character) then shoot() end
end)
loop(0.1, "aura", function()
if not (CFG.Aura and alive(LP) and hrp()) then return end
local knife = findTool(LP, "Knife")
if not knife then return end
local near = {}
for _, p in ipairs(Players:GetPlayers()) do
local tr = p ~= LP and alive(p) and hrp(p.Character)
if tr and (tr.Position - hrp().Position).Magnitude <= CFG.AuraDist then near[#near + 1] = p end
end
if #near == 0 then return end
if not equipNow(knife) then return end
local h = knife:FindFirstChild("Handle") or knife:FindFirstChildWhichIsA("BasePart")
local stab = knife:FindFirstChild("Stab") or knife:FindFirstChild("Stab", true)
if not (h and stab) then dbg("aura", "Knife.Handle/Stab не найдены, дампни в Dex"); return end
pcall(function() stab:FireServer("Slash") end)
-- firetouchinterest(toucher, touched): раньше стояло touch(h, tr) = Touched стрелял на HRP жертвы, а Handle.Touched (его слушает сервер) не срабатывал вообще.
-- теперь жертва касается Handle, плюс обратный порядок на случай экзекутора, где он зеркальный
for _, p in ipairs(near) do
local c = p.Character
for _, nm in ipairs({"HumanoidRootPart", "Head"}) do
local part = c and c:FindFirstChild(nm)
if part then touch(part, h); touch(h, part) end
end
end
end)
local lastThrow = 0
loop(0.1, "throw", function()
if not (CFG.AutoThrow and alive(LP) and hrp() and tick() - lastThrow > CFG.ThrowCooldown) then return end
local knife = findTool(LP, "Knife")
if not knife then return end
local params = RaycastParams.new()
params.FilterDescendantsInstances = {char()}
local target, td
for _, p in ipairs(Players:GetPlayers()) do
local tr = p ~= LP and alive(p) and hrp(p.Character)
if tr then
local d = (tr.Position - hrp().Position).Magnitude
if d <= CFG.ThrowRange and (not td or d < td) then
local hit = WS:Raycast(hrp().Position, tr.Position - hrp().Position, params)
if hit and hit.Instance:IsDescendantOf(p.Character) then target, td = p, d end
end
end
end
if not target then return end
local tr = hrp(target.Character)
local pos = tr.Position + tr.AssemblyLinearVelocity * CFG.Predict
if knife.Parent ~= char() then equip(knife); task.wait(0.12) end
local ev = knife:FindFirstChild("Throw")
if not ev then
local evs = knife:FindFirstChild("Events")
ev = evs and evs:FindFirstChild("KnifeThrown")
end
if not ev then return end
local ok = pcall(function() ev:FireServer(CFrame.new(hrp().Position, pos), pos) end)
if ok then lastThrow = tick() end
end)
api.h = {char = char, hrp = hrp, hum = hum, alive = alive, roleOf = roleOf,
connect = connect, loop = loop, msgListeners = msgListeners}
local destroyHooks = {}
api.onDestroy = function(fn) destroyHooks[#destroyHooks + 1] = fn end
api.destroy = function()
running = false
for _, f in ipairs(destroyHooks) do pcall(f) end
for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
table.clear(conns)
pcall(function()
local p = (gethui and gethui()) or game:GetService("CoreGui")
for _, n in ipairs({"ZeroDayGUI", "ZeroDayBtns"}) do
local g = p:FindFirstChild(n)
if g then g:Destroy() end
end
end)
publish(nil)
end
end, function(e) return debug.traceback(tostring(e)) end)
if okCore then
api.ready = true
print("[ZeroDay] core: готов")
else
api.err = tostring(errCore)
warn("[ZeroDay] core упал: " .. api.err)
end
end
-- ===== assets + Tung Sahur morph (client-only) =====
do
local RS  = game:GetService("RunService")
local WS  = game:GetService("Workspace")
local genv = (getgenv and getgenv()) or _G
local api = genv.ZeroDay or _G.ZeroDay or (shared and shared.ZeroDay)
if not (api and api.ready and api.h) then return end
local A, CFG, h = ZD_ASSETS, api.CFG, api.h
local tpl, pending = {}, {}
local function fetch(id)
if tpl[id] then return tpl[id] end
if pending[id] then
while pending[id] do task.wait(0.1) end
return tpl[id]
end
pending[id] = true
local ok, objs = pcall(function() return game:GetObjects("rbxassetid://" .. id) end)
if ok and type(objs) == "table" and objs[1] then
local m = Instance.new("Model")
m.Name = "ZDAsset" .. id
for _, o in ipairs(objs) do o.Parent = m end
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("LuaSourceContainer") then d:Destroy() end
end
tpl[id] = m
else
warn("[ZeroDay] asset " .. id .. " не загрузился (GetObjects недоступен или id не Model/MeshPart)")
end
pending[id] = nil
return tpl[id]
end
-- клон из кэша без yield. byHeight=true: target = высота, иначе target = длина по большей горизонтальной оси
-- возвращает model и rel (pivot относительно центра bbox): pivot = W * rel
api.asset = function(id, target, byHeight)
local t = tpl[id]
if not t then return nil end
local m = t:Clone()
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = true, false, false, false, true end
end
local _, sz = m:GetBoundingBox()
local ref = byHeight and sz.Y or math.max(sz.X, sz.Z)
if ref > 0.01 then m:ScaleTo(target / ref) end
local bbCF = m:GetBoundingBox()
return m, bbCF:ToObjectSpace(m:GetPivot())
end
if A.drone ~= 0 then task.spawn(fetch, A.drone) end
if A.shahedModel ~= 0 then task.spawn(fetch, A.shahedModel) end
api.fetch = fetch
-- запуск/выход Shahed: сперва дожидаемся модели (yield здесь можно, это не Heartbeat), потом Drone off + Shahed on
api.shahed = function()
if CFG.Shahed then api.set("Shahed", false); return end
task.spawn(function()
if A.shahedModel ~= 0 then fetch(A.shahedModel) end
api.set("Drone", false)
api.set("Shahed", true)
end)
end
-- morph: свой персонаж скрыт локально (Transparency на клиенте не реплицируется), модель следует за HRP
local skin, skinRel, skinSize, loading, lastFail = nil, nil, nil, false, 0
local orig = setmetatable({}, {__mode = "k"})
local function restore()
for o, v in pairs(orig) do pcall(function() o.Transparency = v end) end
table.clear(orig)
end
local function dropSkin()
if skin then pcall(function() skin:Destroy() end) end
skin = nil
restore()
end
local function build()
local t = A.sahur ~= 0 and fetch(A.sahur)
loading = false
if not t then lastFail = tick(); CFG.Sahur = false; api.set("Sahur", false); return end
if not CFG.Sahur then return end
local m, rel = api.asset(A.sahur, A.sahurHeight, true)
if not m then lastFail = tick(); api.set("Sahur", false); return end
m.Name = "ZDSahur"
local _, sz = m:GetBoundingBox()
skin, skinRel, skinSize = m, rel, sz
m.Parent = WS
end
h.loop(0.4, "sahur", function()
if not CFG.Sahur then
if skin or next(orig) then dropSkin() end
return
end
if not skin and not loading and tick() - lastFail > 5 then
loading = true
task.spawn(build)
end
local c = h.char()
if not (skin and c) then return end
local root = h.hrp(c)
for _, d in ipairs(c:GetDescendants()) do
if (d:IsA("BasePart") and d ~= root) or d:IsA("Decal") or d:IsA("Texture") then
if orig[d] == nil then orig[d] = d.Transparency end
if d.Transparency < 1 then d.Transparency = 1 end
end
end
end)
h.connect(RS.RenderStepped, function()
if not (CFG.Sahur and skin and skin.Parent) then return end
local me, hu = h.hrp(), h.hum()
if not me then return end
-- R6: ноги ниже HRP на 2 + пол-HRP; R15: HipHeight + пол-HRP
local legs = (hu and hu.RigType == Enum.HumanoidRigType.R15) and (hu.HipHeight + me.Size.Y / 2) or (me.Size.Y / 2 + 2)
local look = me.CFrame.LookVector
local yaw = math.atan2(-look.X, -look.Z) + math.rad(A.sahurYaw)
local W = CFrame.new(me.Position.X, me.Position.Y - legs + skinSize.Y / 2, me.Position.Z) * CFrame.Angles(0, yaw, 0)
skin:PivotTo(W * skinRel)
end)
api.onDestroy(dropSkin)
end
do
local Players     = game:GetService("Players")
local RS          = game:GetService("RunService")
local WS          = game:GetService("Workspace")
local VU          = game:GetService("VirtualUser")
local UIS         = game:GetService("UserInputService")
local LP          = Players.LocalPlayer
local genv        = (getgenv and getgenv()) or _G
local api = genv.ZeroDay or _G.ZeroDay or (shared and shared.ZeroDay)
if not (api and api.ready and api.h) then
warn("[ZeroDay] extras: сначала запусти ZeroDay_1_core.lua", api and api.err)
return
end
local kInvisMode  = "root"
local kHideY      = 9000
local kFlingHoldS = 0.6
local kFlingGroup = "Default" -- FILL: если на карте есть Workspace.PhysicsService с группой типа "Players"/"Characters" и коллизия игрок-игрок там выключена, оставь "Default" (обычно коллизится со всем)
local kFlingVel   = 1e4  -- было 9e5: слишком большое значение режется/отбрасывается при репликации физики; IY walkfling живёт на ~1e4
local kFlingAng   = 1e4
local flingFlip   = 1
local kDroneKey       = Enum.KeyCode.G
local kDroneViewKey   = Enum.KeyCode.V
local kDroneKamikaze  = true
local kDroneRespawnS  = 1.5
local kDroneMaxTilt   = 32
local kDroneAttRate   = 7
local kDroneRadius    = 1.4
local kDroneCrashV    = 38
local kDroneBounce    = 0.3
local kDroneHitR      = 4.2
local kDroneRange     = 450
local kDroneLostS     = 2.5
local kDroneFpvTilt   = 22
local kDroneFpvFov    = 105
local kDroneChaseDist = 11
local kDroneMouseSens = 0.0035
local kDroneTouchSens = 0.006
local kDroneLookMax   = 70
local kDroneYawKeys   = 2.2
local kDroneWind      = 5
local ROLE = {
innocent = Color3.fromRGB(60, 220, 90),
murder   = Color3.fromRGB(255, 50, 50),
sheriff  = Color3.fromRGB(60, 120, 255),
}
local CFG, H = api.CFG, api.h
local char, hrp, hum, alive, roleOf = H.char, H.hrp, H.hum, H.alive, H.roleOf
local connect, loop, msgListeners = H.connect, H.loop, H.msgListeners
local okX, errX = xpcall(function()
local fsaved, flingHome, flingHomeRoot
local flingUntil, flingTarget = 0, nil
local flingPick, flingPickT = nil, 0
local droneLive = false
local function flingOn() return droneLive or CFG.FlingAll or CFG.FlingSheriff or CFG.FlingMurder or CFG.FlingRandom end
local function flingWants(p)
if not (p and p ~= LP and alive(p)) then return false end
if CFG.FlingAll then return true end
local r = roleOf(p)
if CFG.FlingSheriff and r == "sheriff" then return true end
if CFG.FlingMurder and r == "murder" then return true end
if CFG.FlingRandom then
if tick() - flingPickT > 6 or not (flingPick and flingPick.Parent and alive(flingPick)) then
local list = {}
for _, q in ipairs(Players:GetPlayers()) do
if q ~= LP and alive(q) then list[#list + 1] = q end
end
flingPick = #list > 0 and list[math.random(#list)] or nil
flingPickT = tick()
end
return p == flingPick
end
return false
end
local kTouchBox = Vector3.new(4.5, 5.5, 3)
local touchParams = OverlapParams.new()
touchParams.FilterType = Enum.RaycastFilterType.Include
local function playerOfPart(part)
local m = part
while m and m ~= WS do
if m:IsA("Model") then
local p = Players:GetPlayerFromCharacter(m)
if p then return p end
end
m = m.Parent
end
end
local function touchedPlayer(me)
local list = {}
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and p.Character then list[#list + 1] = p.Character end
end
if #list == 0 then return nil end
touchParams.FilterDescendantsInstances = list
for _, part in ipairs(WS:GetPartBoundsInBox(me.CFrame, kTouchBox, touchParams)) do
local p = playerOfPart(part)
if p and flingWants(p) then return p end
end
end
local lastGroupFix = 0
local function forceCollidable(root)
-- на реальных картах часто вырублен player-vs-player collision через CollisionGroup (в лобби его нет -> фраг там заходит).
-- переносим свой root в группу, которая обычно коллизится со всем, и снимаем возможный CanCollide=false.
if not root then return end
pcall(function() root.CollisionGroup = kFlingGroup end)
if not root.CanCollide then root.CanCollide = true end
pcall(function() root:SetNetworkOwner(LP) end) -- noop/ошибка если овнершип не отдаётся, не критично
end
local function flingRelease()
local me = hrp()
if flingHome and me and me == flingHomeRoot then
me.CFrame = flingHome
me.AssemblyLinearVelocity = Vector3.new()
me.AssemblyAngularVelocity = Vector3.new()
end
flingHome, flingHomeRoot, flingTarget, flingUntil = nil, nil, nil, 0
end
-- touch: body already next to the target, CFrame is restored every frame.
-- drone: body is hundreds of studs away, so it parks on the target for the whole hold (only velocity is restored per frame) and goes home once at the end.
connect(RS.Heartbeat, function()
fsaved = nil
local me, on = hrp(), flingOn()
if flingHome and not (on and me and me == flingHomeRoot and tick() <= flingUntil) then flingRelease() end
if not on then return end
if not (me and alive(LP)) then return end
if tick() > flingUntil then
if droneLive then return end
local p = touchedPlayer(me)
if not p then return end
flingTarget, flingUntil = p, tick() + kFlingHoldS
end
local tr = flingTarget and flingTarget.Character and hrp(flingTarget.Character)
if not (tr and alive(flingTarget)) then flingRelease(); return end
if droneLive and not flingHome then flingHome, flingHomeRoot = me.CFrame, me end
if tick() - lastGroupFix > 0.5 then lastGroupFix = tick(); forceCollidable(me) end
fsaved = {me.CFrame, me.AssemblyLinearVelocity, me.AssemblyAngularVelocity}
flingFlip = -flingFlip -- микро-джиттер по Z: контакт каждый кадр заново, а не один раз
me.CFrame = tr.CFrame * CFrame.new(0, 0, 0.5 * flingFlip)
me.AssemblyLinearVelocity  = Vector3.new(kFlingVel, kFlingVel, kFlingVel)
me.AssemblyAngularVelocity = Vector3.new(0, kFlingAng, 0)
end)
connect(RS.RenderStepped, function()
local me, s = hrp(), fsaved
if me and s then
if not flingHome then me.CFrame = s[1] end
me.AssemblyLinearVelocity  = s[2]
me.AssemblyAngularVelocity = s[3]
fsaved = nil
end
end)
local hl = {}
local function clearESP()
for p, h in pairs(hl) do pcall(function() h:Destroy() end); hl[p] = nil end
end
loop(0.25, "esp", function()
if not CFG.ESP then
if next(hl) then clearESP() end
return
end
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and p.Character and alive(p) then
local h = hl[p]
if not h or h.Parent ~= p.Character then
if h then h:Destroy() end
h = Instance.new("Highlight")
h.Name = "ZDESP"
h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
h.FillTransparency, h.OutlineTransparency = 0.5, 0
h.Adornee = p.Character
h.Parent = p.Character
hl[p] = h
end
local c = ROLE[roleOf(p)]
h.FillColor, h.OutlineColor = c, c
elseif hl[p] then
hl[p]:Destroy(); hl[p] = nil
end
end
for p, h in pairs(hl) do
if not p.Parent then h:Destroy(); hl[p] = nil end
end
end)
local inv, seat = nil, nil
local function findRootJoint(c, hr)
for _, j in ipairs(c:GetDescendants()) do
if j:IsA("Motor6D") and j.Part0 == hr and j.Part1 then return j end
end
end
local function camSubject(s)
local cam = WS.CurrentCamera
if cam and s then cam.CameraSubject = s end
end
local function invisRoot(c)
local hr = hrp(c)
local j = hr and findRootJoint(c, hr)
if not j then return false end
local body = j.Part1
inv = {mode = "root", joint = j:Clone(), par = j.Parent, body = body, hr = hr}
j:Destroy()
body.CFrame = CFrame.new(hr.Position.X, kHideY, hr.Position.Z)
body.Anchored = true
camSubject(hr)
return true
end
local function visRoot()
local s = inv
inv = nil
if not s then return end
pcall(function()
if s.hr and s.hr.Parent and s.body and s.body.Parent then
s.body.CFrame = s.hr.CFrame * s.joint.C0 * s.joint.C1:Inverse()
s.joint.Parent = s.par
s.body.Anchored = false
end
end)
camSubject(hum())
end
local function invisSeat(c)
local torso = c:FindFirstChild("Torso") or c:FindFirstChild("UpperTorso")
local hr = hrp(c)
if not (torso and hr) then return false end
local back = hr.CFrame
local s = Instance.new("Seat")
s.Name = "ZDSeat"
s.Anchored = false
s.CanCollide = false
s.Transparency = 1
s.Position = Vector3.new(-25.95, 84, 3537.55)
local w = Instance.new("Weld")
w.Part0, w.Part1 = s, torso
w.Parent = s
s.Parent = WS
task.wait()
s.CFrame = back
seat = s
return true
end
local function visSeat()
local s = seat
seat = nil
if s then pcall(function() s:Destroy() end) end
end
local function setInvis(on)
if on then
if inv or seat then return end
local c = char()
if not (c and alive(LP)) then return end
local ok = false
if kInvisMode == "root" then ok = invisRoot(c) end
if not ok then ok = invisSeat(c) end
if not ok then api.set("Invis", false) end
else
visRoot()
visSeat()
end
end
local invisHold = 0
connect(LP.CharacterAdded, function()
inv = nil
visSeat()
invisHold = tick() + 3
end)
-- серверный тп лобби -> карта двигает только HRP, а тело висит на y=9000: переприклеиваем тело, Invis включится заново через invisHold
connect(RS.Heartbeat, function()
local s = inv
if not (s and s.hr and s.hr.Parent) then return end
if flingHome or tick() <= flingUntil + 0.3 then s.last = nil; return end
local p = s.hr.Position
if s.last and (p - s.last).Magnitude > 60 then
visRoot()
invisHold = tick() + 2
else
s.last = p
end
end)
loop(0.3, "invis", function()
if CFG.Invis and not inv and not seat and tick() > invisHold then
setInvis(true)
elseif not CFG.Invis and (inv or seat) then
setInvis(false)
end
end)
-- FPV drone v2: отдельная client-side моделька (видишь её только ты), тело стоит на старте. своя физика: тяга по оси дрона, гравитация, drag, инерция наклона, ветер, краш о стены, помехи по дистанции/стенам
local drone
local droneUp, droneUpHeld, droneDownHeld, touchDX, touchDY = 0, false, false, 0, 0
local ctl
local function moveVec()
if ctl == nil then
local ok, c = pcall(function() return require(LP.PlayerScripts:WaitForChild("PlayerModule", 2)):GetControls() end)
ctl = ok and c or false
end
if ctl then
local ok, v = pcall(function() return ctl:GetMoveVector() end)
if ok and typeof(v) == "Vector3" then return v.X, -v.Z end
end
end
local function pressed(i)
return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function mkPart(par, size, color, mat, shape)
local p = Instance.new("Part")
p.Size = size; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
if shape then p.Shape = shape end
p.Parent = par
return p
end
local function buildDrone()
local m = Instance.new("Model")
m.Name = "ZDDrone"
local rig, blades, leds = {}, {}, {}
local function add(size, color, mat, shape, off)
rig[#rig + 1] = {mkPart(m, size, color, mat, shape), off}
end
local dark, mid = Color3.fromRGB(22, 22, 26), Color3.fromRGB(45, 45, 52)
add(Vector3.new(1.5, 0.45, 2.4), dark, Enum.Material.Metal, nil, CFrame.new())
add(Vector3.new(0.9, 0.3, 1.2), mid, Enum.Material.Metal, nil, CFrame.new(0, 0.35, 0.3))
add(Vector3.new(0.3, 0.6, 0.6), Color3.new(0, 0, 0), Enum.Material.Glass, Enum.PartType.Cylinder,
CFrame.new(0, 0.05, -1.3) * CFrame.Angles(0, math.pi / 2, 0))
for _, o in ipairs({Vector3.new(1.5, 0, 1.5), Vector3.new(-1.5, 0, 1.5), Vector3.new(1.5, 0, -1.5), Vector3.new(-1.5, 0, -1.5)}) do
add(Vector3.new(0.22, 0.18, 2.2), mid, nil, nil, CFrame.lookAt(o * 0.5, o))
add(Vector3.new(0.45, 0.6, 0.6), Color3.fromRGB(70, 70, 78), Enum.Material.Metal, Enum.PartType.Cylinder,
CFrame.new(o + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2))
for k = 0, 1 do
local b = mkPart(m, Vector3.new(2.5, 0.04, 0.2), Color3.fromRGB(200, 200, 205))
b.Transparency = 0.35
blades[#blades + 1] = {b, o + Vector3.new(0, 0.38, 0), k * math.pi / 2}
end
end
for _, s in ipairs({-1, 1}) do
local r = mkPart(m, Vector3.new(0.3, 0.15, 0.3), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
leds[#leds + 1] = {r, CFrame.new(s * 0.55, -0.05, 1.3), true}
local g = mkPart(m, Vector3.new(0.3, 0.15, 0.3), Color3.fromRGB(60, 255, 90), Enum.Material.Neon)
leds[#leds + 1] = {g, CFrame.new(s * 0.55, -0.05, -1.1), false}
end
return m, rig, blades, leds
end
local function droneModelUpdate(d, now)
local cf = d.cf
if d.custom then
d.custom:PivotTo(cf * CFrame.Angles(0, math.rad(d.shahed and ZD_ASSETS.shahedYaw or ZD_ASSETS.droneYaw), 0) * d.customRel)
return
end
for _, e in ipairs(d.rig) do e[1].CFrame = cf * e[2] end
for _, b in ipairs(d.blades) do b[1].CFrame = cf * CFrame.new(b[2]) * CFrame.Angles(0, d.spin + b[3], 0) end
local on = math.floor(now * 3) % 2 == 0
for _, l in ipairs(d.leds) do
l[1].CFrame = cf * l[2]
l[1].Transparency = (l[3] and not on) and 0.8 or 0
end
end
local function droneHud()
local par = (gethui and gethui()) or game:GetService("CoreGui")
local old = par:FindFirstChild("ZeroDayDrone")
if old then old:Destroy() end
local g = Instance.new("ScreenGui")
g.Name = "ZeroDayDrone"; g.ResetOnSpawn = false; g.DisplayOrder = 48; g.IgnoreGuiInset = true; g.Parent = par
local dim = Instance.new("Frame")
dim.Size = UDim2.fromScale(1, 1); dim.BackgroundColor3 = Color3.new(0, 0, 0); dim.BackgroundTransparency = 1
dim.BorderSizePixel = 0; dim.ZIndex = 1; dim.Parent = g
local lines = {}
for i = 1, 56 do
local f = Instance.new("Frame")
f.BorderSizePixel = 0; f.ZIndex = 2; f.Visible = false; f.Parent = g
lines[i] = f
end
local function lbl(pos, size, ts, xa)
local l = Instance.new("TextLabel")
l.BackgroundTransparency = 1; l.Position = pos; l.Size = size; l.Text = ""; l.TextSize = ts
l.Font = Enum.Font.GothamBold; l.TextColor3 = Color3.new(1, 1, 1); l.TextStrokeTransparency = 0.4
l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.TextYAlignment = Enum.TextYAlignment.Top
l.ZIndex = 5; l.Parent = g
return l
end
local cross = lbl(UDim2.new(0.5, -20, 0.5, -20), UDim2.fromOffset(40, 40), 28, Enum.TextXAlignment.Center)
cross.Text = "+"; cross.TextTransparency = 0.4; cross.TextYAlignment = Enum.TextYAlignment.Center
cross.TextColor3 = Color3.fromRGB(255, 70, 70)
local info = lbl(UDim2.new(0, 12, 0, 12), UDim2.fromOffset(320, 56), 13)
local msg = lbl(UDim2.new(0.5, -150, 0.28, 0), UDim2.fromOffset(300, 30), 22, Enum.TextXAlignment.Center)
msg.TextColor3 = Color3.fromRGB(255, 70, 70)
local function btn(text, idx)
local b = Instance.new("TextButton")
b.AnchorPoint = Vector2.new(0.5, 0); b.Position = UDim2.new(0.5, (idx - 2.5) * 58, 0, 66)
b.Size = UDim2.fromOffset(52, 52); b.BackgroundColor3 = Color3.new(0, 0, 0); b.BackgroundTransparency = 0.25
b.BorderSizePixel = 0; b.Font = Enum.Font.GothamBlack; b.Text = text; b.TextColor3 = Color3.new(1, 1, 1)
b.TextSize = 11; b.AutoButtonColor = false; b.ZIndex = 6; b.Parent = g
Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
return b
end
btn("EXIT", 1).Activated:Connect(function() api.set("Drone", false); api.set("Shahed", false) end)
local boomBtn = btn("BOOM", 5)
boomBtn.Visible = CFG.Shahed == true
boomBtn.Activated:Connect(function() if drone and drone.shahed then drone.boom = true end end)
btn("VIEW", 2).Activated:Connect(function()
if drone then drone.view = drone.view == "fpv" and "chase" or "fpv"; drone.chase = nil end
end)
local up, dn = btn(CFG.Shahed and "FWD" or "UP", 3), btn(CFG.Shahed and "BACK" or "DOWN", 4)
up.InputBegan:Connect(function(i) if pressed(i) then droneUpHeld = true end end)
up.InputEnded:Connect(function(i) if pressed(i) then droneUpHeld = false end end)
dn.InputBegan:Connect(function(i) if pressed(i) then droneDownHeld = true end end)
dn.InputEnded:Connect(function(i) if pressed(i) then droneDownHeld = false end end)
return g, {info = info, msg = msg, dim = dim, lines = lines, cross = cross}
end
local function droneNoise(hud, k, down)
hud.dim.BackgroundTransparency = down and 0.12 or (1 - k * 0.55)
for _, f in ipairs(hud.lines) do
if k <= 0.02 then
f.Visible = false
else
f.Visible = math.random() < math.min(1, k * 1.1)
if f.Visible then
local c = math.random()
f.Position = UDim2.new(math.random(), 0, math.random(), 0)
f.Size = UDim2.new(math.random() * 0.5 + 0.05, 0, 0, math.random(1, 4))
f.BackgroundColor3 = Color3.new(c, c, c)
f.BackgroundTransparency = 0.25 + 0.5 * (1 - k) * math.random()
end
end
end
end
local function droneWind(t)
return Vector3.new(math.noise(t * 0.7, 0, 1), math.noise(t * 0.9, 3, 2) * 0.4, math.noise(t * 0.6, 7, 3)) * kDroneWind * 2
end
local function boom(pos, big)
local function one(at, r)
local e = Instance.new("Explosion")
e.Position = at; e.BlastRadius = r; e.BlastPressure = 0; e.DestroyJointRadiusPercent = 0
e.ExplosionType = Enum.ExplosionType.NoCraters
e.Parent = WS
end
if not big then one(pos, 6); return end
one(pos, 16)
for i = 1, ZD_ASSETS.shahedBlasts do
task.delay(i * 0.12, function()
one(pos + Vector3.new(math.random(-9, 9), math.random(0, 6), math.random(-9, 9)), math.random(8, 14))
end)
end
-- пожар: невидимая якорная часть с огнём и дымом, живёт shahedFireS секунд
local f = Instance.new("Part")
f.Anchored, f.CanCollide, f.CanQuery, f.CanTouch, f.Transparency = true, false, false, false, 1
f.Size = Vector3.new(8, 1, 8); f.CFrame = CFrame.new(pos)
local fire = Instance.new("Fire")
fire.Size = 18; fire.Heat = 12; fire.Color = Color3.fromRGB(255, 120, 20); fire.SecondaryColor = Color3.fromRGB(255, 60, 0); fire.Parent = f
local smoke = Instance.new("Smoke")
smoke.Size = 14; smoke.RiseVelocity = 12; smoke.Opacity = 0.6; smoke.Color = Color3.fromRGB(40, 40, 40); smoke.Parent = f
f.Parent = WS
task.delay(ZD_ASSETS.shahedFireS, function() pcall(function() f:Destroy() end) end)
end
local function droneReset(d)
d.pos = d.home.Position + Vector3.new(0, 2.5, 0)
local _, y = d.home:ToEulerAnglesYXZ()
d.yaw, d.yawT = y, y
d.vel, d.pitch, d.roll, d.climb = Vector3.new(), 0, 0, 0
d.state, d.lost, d.sig, d.chase = "fly", 0, 1, nil
d.cf = CFrame.new(d.pos) * CFrame.Angles(0, d.yaw, 0)
d.model.Parent = WS
if d.shahed then d.lookP, d.bank = 0, 0 end
if d.snd then pcall(function() d.snd:Play() end) end
end
local function droneCrash(d, why)
if d.state ~= "fly" then return end
d.state, d.why, d.respawnAt = "down", why, tick() + kDroneRespawnS
d.vel = Vector3.new()
if d.snd then pcall(function() d.snd:Stop() end) end
boom(d.pos, d.shahed)
d.model.Parent = nil
end
local function nearPlayer(pos, r)
local list = {}
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and p.Character then list[#list + 1] = p.Character end
end
if #list == 0 then return nil end
touchParams.FilterDescendantsInstances = list
for _, part in ipairs(WS:GetPartBoundsInRadius(pos, r or kDroneHitR, touchParams)) do
local p = playerOfPart(part)
if p and alive(p) then return p end
end
end
local function droneStop()
local d = drone
drone, droneLive = nil, false
flingRelease()
droneUpHeld, droneDownHeld = false, false
if not d then return end
pcall(function() d.model:Destroy() end)
pcall(function() d.gui:Destroy() end)
pcall(function()
local h = hum()
if h then h.WalkSpeed = d.ws; h.JumpPower = d.jp; h.JumpHeight = d.jh end
local cam = WS.CurrentCamera
if cam then
cam.CameraType = d.ct
cam.FieldOfView = d.fov
if h then cam.CameraSubject = h end
end
UIS.MouseBehavior = Enum.MouseBehavior.Default
end)
end
local function droneStart()
if drone then return end
if inv or seat then
pcall(setInvis, false)
api.set("Invis", false)
end
local c, me, h = char(), hrp(), hum()
local cam = WS.CurrentCamera
if inv or seat or not (c and me and h and cam and alive(LP)) then
warn("[ZeroDay] drone: не стартанул (" .. ((inv or seat) and "Invis не снялся" or "нет персонажа/камеры или мёртв") .. ")")
api.set("Drone", false); api.set("Shahed", false)
return
end
local model, rig, blades, leds = buildDrone()
local custom, customRel
local sh = CFG.Shahed == true
local mid = sh and ZD_ASSETS.shahedModel or ZD_ASSETS.drone
if mid ~= 0 and api.asset then
custom, customRel = api.asset(mid, sh and ZD_ASSETS.shahedLength or ZD_ASSETS.droneLength, false)
if custom then
model:ClearAllChildren(); rig, blades, leds = {}, {}, {}
custom.Parent = model
else
warn("[ZeroDay] drone: кастомная модель ещё не загрузилась, взял встроенную")
end
end
local gui, hud = droneHud()
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
pcall(function() rp.RespectCanCollide = true end)
local d = {shahed = sh, custom = custom, customRel = customRel, home = me.CFrame, model = model, rig = rig, blades = blades, leds = leds, gui = gui, hud = hud, rp = rp,
view = "fpv", lookP = 0, sig = 1, sigT = 0, infoT = 0, nzT = 0, exT = 0, spin = 0, hitCd = 0, holdUntil = 0, freezeUntil = 0,
last = {0, 0, 0}, ws = h.WalkSpeed, jp = h.JumpPower, jh = h.JumpHeight, fov = cam.FieldOfView, ct = cam.CameraType,
why = "", occ = false}
if sh and ZD_ASSETS.shahedSound ~= 0 then
local host = model:FindFirstChildWhichIsA("BasePart", true)
if host then
local snd = Instance.new("Sound")
snd.SoundId = "rbxassetid://" .. ZD_ASSETS.shahedSound
snd.Looped = true; snd.Volume = 2; snd.RollOffMaxDistance = 400; snd.Parent = host
d.snd = snd
end
end
droneReset(d)
drone = d
droneLive = true
end
connect(RS.Heartbeat, function(dt)
local want = CFG.Drone or CFG.Shahed
if want and drone and drone.shahed ~= (CFG.Shahed == true) then droneStop() end
if want and not drone then droneStart() elseif not want and drone then droneStop() end
local d = drone
if not d then return end
local me, h = hrp(), hum()
if not (me and h and alive(LP)) then api.set("Drone", false); api.set("Shahed", false); droneStop(); return end
dt = math.min(dt, 1 / 20)
local now = tick()
h.WalkSpeed = 0; h.JumpPower = 0; h.JumpHeight = 0
if now - d.exT > 0.25 then
d.exT = now
local ex = {char(), d.model}
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and p.Character then ex[#ex + 1] = p.Character end
end
d.rp.FilterDescendantsInstances = ex
end
local cut = false
if d.state == "down" then
if now >= d.respawnAt then droneReset(d) end
else
-- сигнал: дистанция + стены между оператором и дроном
if now - d.sigT > 0.1 then
d.sigT = now
local eye = d.home.Position + Vector3.new(0, 2, 0)
local dist = (d.pos - d.home.Position).Magnitude
d.occ = not d.shahed and dist > 15 and WS:Raycast(eye, d.pos - eye, d.rp) ~= nil
local base = math.clamp(1 - (dist / (d.shahed and ZD_ASSETS.shahedRange or kDroneRange)) ^ 1.5, 0, 1) * (d.occ and 0.5 or 1)
base = math.clamp(base * (0.96 + 0.08 * math.noise(now * 1.3, 11, 5)), 0, 1)
d.sig += (base - d.sig) * 0.5
end
cut = d.sig < 0.08
if cut then d.lost += dt else d.lost = math.max(0, d.lost - dt) end
if d.lost > kDroneLostS then droneCrash(d, "SIGNAL LOST") end
end
if d.state == "fly" then
-- ввод (с дропаутами при плохом сигнале)
local right, fwd, climb = 0, 0, 0
if cut then
touchDX, touchDY = 0, 0
elseif now < d.holdUntil then
right, fwd, climb = d.last[1], d.last[2], d.last[3]
else
local mx, mz = moveVec()
if not mx then
local cf = WS.CurrentCamera.CFrame
local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
local md = h.MoveDirection
mx, mz = md:Dot(Vector3.new(-flat.Z, 0, flat.X)), md:Dot(flat)
end
right, fwd = math.clamp(mx, -1, 1), math.clamp(mz, -1, 1)
if d.shahed then right = 0; fwd = math.clamp(mz + (droneUpHeld and 1 or 0) - (droneDownHeld and 1 or 0), -1, 1) end
if droneUpHeld or now < droneUp or UIS:IsKeyDown(Enum.KeyCode.Space) then climb += 1 end
if droneDownHeld or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then climb -= 1 end
d.last = {right, fwd, climb}
if d.sig < 0.4 and math.random() < (0.4 - d.sig) * 0.05 then d.holdUntil = now + 0.1 + math.random() * 0.3 end
local md2 = UIS:GetMouseDelta()
d.yawT -= md2.X * kDroneMouseSens + touchDX * kDroneTouchSens
d.lookP = math.clamp(d.lookP - (md2.Y * kDroneMouseSens + touchDY * kDroneTouchSens), -math.rad(d.shahed and 88 or kDroneLookMax), math.rad(d.shahed and 88 or kDroneLookMax))
touchDX, touchDY = 0, 0
d.yawT += ((UIS:IsKeyDown(Enum.KeyCode.Q) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.E) and 1 or 0)) * kDroneYawKeys * dt
end
d.yaw += (d.yawT - d.yaw) * (1 - math.exp(-10 * dt))
-- аттитьюд с инерцией
local maxT = math.rad(kDroneMaxTilt)
local ka = 1 - math.exp(-kDroneAttRate * dt)
d.pitch += (fwd * maxT - d.pitch) * ka
d.roll += (right * maxT - d.roll) * ka
d.climb += (climb - d.climb) * (1 - math.exp(-6 * dt))
local rot = CFrame.Angles(0, d.yaw, 0) * CFrame.Angles(-d.pitch, 0, -d.roll)
if d.shahed then
d.pitch = 0
d.bank = (d.bank or 0) + (math.clamp((d.yawT - d.yaw) * 2, -0.9, 0.9) - (d.bank or 0)) * ka
rot = CFrame.Angles(0, d.yaw, 0) * CFrame.Angles(d.lookP, 0, d.bank)
end
local up = rot.UpVector
-- силы
local g = WS.Gravity
local drag = g * math.tan(maxT) / (CFG.DroneSpeed * (d.shahed and ZD_ASSETS.shahedSpeedMul or 1))
local thrust = cut and 0 or g * (1 + 0.5 * d.climb) * (1 / math.max(up.Y, 0.55)) ^ 0.75
local acc = up * thrust + Vector3.new(0, -g, 0) - d.vel * drag - d.vel * d.vel.Magnitude * (d.shahed and 0.0006 or 0.003) + droneWind(now)
if d.shahed then
d.vel += (rot.LookVector * (fwd * CFG.DroneSpeed * ZD_ASSETS.shahedSpeedMul) - d.vel) * (1 - math.exp(-ZD_ASSETS.shahedAccel * dt))
else
d.vel += acc * dt
end
d.spin += dt * (30 + 45 * (thrust / g))
-- движение + коллизии
local step = d.vel * dt
if d.shahed then d.pos += step elseif step.Magnitude > 0.001 then
local ok, res = pcall(function() return WS:Spherecast(d.pos, kDroneRadius, step, d.rp) end)
if not ok then res = WS:Raycast(d.pos, step + step.Unit * kDroneRadius, d.rp) end
if res then
local n = res.Normal
local center = ok and (d.pos + step.Unit * res.Distance) or (res.Position + n * kDroneRadius)
local vn = d.vel:Dot(n)
if -vn > kDroneCrashV then
d.pos = center
droneCrash(d, "CRASH")
else
d.pos = center + n * 0.05
if -vn < 4 then d.vel -= vn * n else d.vel -= (1 + kDroneBounce) * vn * n end
if n.Y > 0.7 then d.vel = Vector3.new(d.vel.X * 0.85, d.vel.Y, d.vel.Z * 0.85) end
end
else
d.pos += step
end
end
d.cf = CFrame.new(d.pos) * rot
if not d.shahed and d.pos.Y < WS.FallenPartsDestroyHeight + 20 then droneCrash(d, "VOID") end
-- удар по игроку
if d.boom and d.state == "fly" then d.boom = nil; droneCrash(d, "DETONATED") end
if d.state == "fly" and now > d.hitCd then
local p = nearPlayer(d.pos, d.shahed and ZD_ASSETS.shahedHitR or nil)
if p then
d.hitCd = now + 0.8
flingTarget, flingUntil = p, now + kFlingHoldS
if kDroneKamikaze or d.shahed then
droneCrash(d, "TARGET HIT")
else
local away = d.pos - (hrp(p.Character) and hrp(p.Character).Position or d.pos)
d.vel = (away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 1, 0)) * math.max(d.vel.Magnitude * 0.5, 15)
end
end
end
if d.state == "fly" then droneModelUpdate(d, now) end
if d.snd then d.snd.PlaybackSpeed = 0.85 + math.min(d.vel.Magnitude / 120, 1) * 0.5 end
end
-- HUD / помехи
if now - d.infoT > 0.1 then
d.infoT = now
local dist = (d.pos - d.home.Position).Magnitude
d.hud.info.Text = ("%s  %s  [%s]\nRSSI %d%%   DIST %d   ALT %d   SPD %d\nG exit   V view   Q/E yaw"):format(
(d.shahed and "ZD-SHAHED" or "ZD-FPV"), d.state == "fly" and "ARMED" or "DOWN", d.view == "fpv" and "FPV" or "CHASE", math.floor(d.sig * 100),
math.floor(dist), math.floor(d.pos.Y - d.home.Position.Y), math.floor(d.vel.Magnitude))
d.hud.info.TextColor3 = d.sig < 0.35 and Color3.fromRGB(255, 80, 80) or Color3.new(1, 1, 1)
d.hud.msg.Text = d.state == "down" and d.why or (cut and "NO SIGNAL" or (d.sig < 0.35 and "LOW SIGNAL" or ""))
d.hud.cross.Visible = d.view == "fpv" and d.state == "fly"
end
if now - d.nzT > 0.05 then
d.nzT = now
local k = 0
if d.view == "fpv" then k = d.state == "down" and 1 or ((1 - d.sig) ^ 1.4 * 0.9 + 0.03) end
droneNoise(d.hud, k, d.state == "down" and d.view == "fpv")
end
end)
connect(RS.RenderStepped, function(dt)
local d = drone
if not d then return end
local cam = WS.CurrentCamera
if not cam then return end
cam.CameraType = Enum.CameraType.Scriptable
if UIS.MouseEnabled then UIS.MouseBehavior = Enum.MouseBehavior.LockCenter end
local now = tick()
if d.view == "fpv" then
cam.FieldOfView = kDroneFpvFov
local cf = d.cf * (d.shahed and CFrame.new() or CFrame.Angles(math.rad(kDroneFpvTilt) + d.lookP, 0, 0)) * CFrame.new(0, 0.1, -1.2)
local j = (1 - d.sig) ^ 2 * 0.04
if j > 0.001 then
cf = cf * CFrame.Angles((math.random() - 0.5) * j, (math.random() - 0.5) * j, (math.random() - 0.5) * j * 2)
end
if now < d.freezeUntil and d.camLast then
cf = d.camLast
elseif d.sig < 0.3 and math.random() < (0.3 - d.sig) * 0.1 then
d.freezeUntil = now + 0.05 + math.random() * 0.2
end
d.camLast = cf
cam.CFrame = cf
else
cam.FieldOfView = 70
local yawCF = CFrame.new(d.pos) * CFrame.Angles(0, d.yaw, 0)
local want = (yawCF * CFrame.Angles(d.lookP, 0, 0) * CFrame.new(0, 3.2, kDroneChaseDist)).Position
local hit = WS:Raycast(d.pos, want - d.pos, d.rp)
if hit then want = hit.Position + hit.Normal * 0.5 end
d.chase = d.chase and d.chase:Lerp(want, 1 - math.exp(-9 * dt)) or want
cam.CFrame = CFrame.lookAt(d.chase, d.pos + Vector3.new(0, 0.6, 0))
end
end)
connect(UIS.JumpRequest, function() droneUp = tick() + 0.25 end)
connect(UIS.InputChanged, function(i, gp)
if drone and not gp and i.UserInputType == Enum.UserInputType.Touch then touchDX += i.Delta.X; touchDY += i.Delta.Y end
end)
connect(UIS.InputBegan, function(i, gp)
if gp then return end
if i.KeyCode == kDroneKey then
if CFG.Shahed then api.set("Shahed", false) else api.set("Drone", not CFG.Drone) end
elseif i.KeyCode == Enum.KeyCode.H and CFG.ShahedBtn and api.shahed then
api.shahed()
elseif i.KeyCode == Enum.KeyCode.F and drone and drone.shahed then
droneCrash(drone, "DETONATED")
elseif i.KeyCode == kDroneViewKey and drone then
drone.view = drone.view == "fpv" and "chase" or "fpv"
drone.chase = nil
end
end)
api.onDestroy(function()
CFG.Drone = false; CFG.Shahed = false
droneStop()
end)
local wasSpeed = false
loop(0.1, "speed", function()
if droneLive then return end
local h = hum()
if not h then return end
if CFG.Speed then
h.WalkSpeed = CFG.WalkSpeed
wasSpeed = true
elseif wasSpeed then
h.WalkSpeed = 16
wasSpeed = false
end
end)
connect(RS.Heartbeat, function(dt)
if not CFG.Spin then return end
local me = hrp()
if not (me and alive(LP)) then return end
me.CFrame = me.CFrame * CFrame.Angles(0, math.rad(360) * CFG.SpinSpeed * dt, 0)
end)
connect(LP.Idled, function()
if not CFG.AntiAFK then return end
VU:CaptureController()
VU:ClickButton2(Vector2.new())
end)
api.onDestroy(function()
pcall(clearESP)
pcall(function() setInvis(false) end)
pcall(function()
local hh = hum()
if hh and wasSpeed then hh.WalkSpeed = 16 end
end)
end)
end, function(e) return debug.traceback(tostring(e)) end)
if okX then
print("[ZeroDay] extras: готов")
else
api.errExtras = tostring(errX)
warn("[ZeroDay] extras упал: " .. api.errExtras)
end
end

-- ===== part 2 =====
do
local genv = (getgenv and getgenv()) or _G
local UIS = game:GetService("UserInputService")
local TS  = game:GetService("TweenService")
local api
for _ = 1, 100 do
api = genv.ZeroDay or _G.ZeroDay or (shared and shared.ZeroDay)
if api and api.ready then break end
task.wait(0.1)
end
if not (api and api.ready and api.CFG and api.set) then
warn("[ZeroDay] gui: core не готов / нет api.CFG+api.set", api and api.err)
return
end
local kHideKey  = Enum.KeyCode.RightShift
local kWin      = Vector2.new(520, 380)
local kShootSz  = 66
local kZSz      = 34
local kShootPos = UDim2.new(1, -24, 0.55, 0)
local kZPos     = UDim2.new(0, 12, 0.42, 0)
local kFpvPos   = UDim2.new(1, -24, 0.55, -76)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local C_BG, C_PANEL, C_HOVER = Color3.fromRGB(8, 8, 8), Color3.fromRGB(18, 18, 18), Color3.fromRGB(32, 32, 32)
local C_DIM, C_OFF, C_KNOB = Color3.fromRGB(125, 125, 125), Color3.fromRGB(42, 42, 42), Color3.fromRGB(150, 150, 150)
local SINE = Enum.EasingStyle.Sine
local LEFT = Enum.TextXAlignment.Left
local parent = (gethui and gethui()) or game:GetService("CoreGui")
for _, n in ipairs({"ZeroDayGUI", "ZeroDayBtns"}) do
local o = parent:FindFirstChild(n)
if o then o:Destroy() end
end
local function new(class, props, par)
local o = Instance.new(class)
for k, v in pairs(props) do o[k] = v end
o.Parent = par
return o
end
local function corner(o, r) return new("UICorner", {CornerRadius = UDim.new(0, r or 6)}, o) end
local function round(o) return new("UICorner", {CornerRadius = UDim.new(1, 0)}, o) end
local function stroke(o, th, tr)
return new("UIStroke", {Color = WHITE, Thickness = th or 1, Transparency = tr or 0.8,
ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o)
end
local function tw(o, t, props)
TS:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
local guiConns = {}
local function uconn(sig, fn) guiConns[#guiConns + 1] = sig:Connect(fn) end
local orders = {}
local function add(page, class, props)
orders[page] = (orders[page] or 0) + 1
props.LayoutOrder = orders[page]
return new(class, props, page)
end
local function isPress(i)
return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end
local gui = new("ScreenGui", {Name = "ZeroDayGUI", ResetOnSpawn = false,
ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50}, parent)
local root = new("Frame", {Name = "Root", Size = UDim2.fromOffset(kWin.X, kWin.Y),
Position = UDim2.new(0.5, -kWin.X / 2, 0.5, -kWin.Y / 2), BackgroundTransparency = 1}, gui)
local scale = new("UIScale", {Scale = 1}, root)
local body = new("Frame", {Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C_BG,
BorderSizePixel = 0, ZIndex = 1, ClipsDescendants = true}, root)
corner(body, 10)
local edge = stroke(body, 1.5, 0.3)
local header = new("Frame", {Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1}, body)
new("TextLabel", {Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(100, 42), BackgroundTransparency = 1,
Font = Enum.Font.GothamBlack, Text = "ZERO DAY", TextColor3 = WHITE, TextSize = 18, TextXAlignment = LEFT}, header)
new("TextLabel", {Position = UDim2.fromOffset(118, 1), Size = UDim2.fromOffset(40, 42), BackgroundTransparency = 1,
Font = Enum.Font.GothamBold, Text = "v3.3", TextColor3 = C_DIM, TextSize = 11, TextXAlignment = LEFT}, header)
local closeBtn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C_PANEL, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
Text = "×", TextColor3 = WHITE, TextSize = 16, AutoButtonColor = false}, header)
corner(closeBtn, 6); stroke(closeBtn, 1, 0.8)
new("Frame", {Position = UDim2.new(0, 12, 0, 42), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = WHITE,
BackgroundTransparency = 0.88, BorderSizePixel = 0}, body)
do
local drag, off
uconn(header.InputBegan, function(i)
if isPress(i) then
drag = true
off = Vector2.new(i.Position.X, i.Position.Y) - root.AbsolutePosition
end
end)
uconn(UIS.InputChanged, function(i)
if drag and isMove(i) then
root.Position = UDim2.fromOffset(i.Position.X - off.X, i.Position.Y - off.Y)
end
end)
uconn(UIS.InputEnded, function(i) if isPress(i) then drag = false end end)
end
new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -30), Size = UDim2.new(1, -24, 0, 1),
BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, BorderSizePixel = 0}, body)
new("TextLabel", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, 0), Size = UDim2.new(0.6, 0, 0, 30),
BackgroundTransparency = 1, Font = Enum.Font.Gotham, Text = "by @Yeageros (TG) & @CyberZe", TextColor3 = C_DIM,
TextSize = 11, TextXAlignment = LEFT}, body)
local status = new("TextLabel", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, 0),
Size = UDim2.new(0.4, 0, 0, 30), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "",
TextColor3 = WHITE, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right}, body)
local sidebar = new("Frame", {Position = UDim2.fromOffset(12, 52), Size = UDim2.new(0, 112, 1, -92), BackgroundTransparency = 1}, body)
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, sidebar)
local content = new("Frame", {Position = UDim2.fromOffset(136, 52), Size = UDim2.new(1, -148, 1, -92), BackgroundTransparency = 1}, body)
local pages, tabBtns, currentTab = {}, {}, nil
local function showTab(name)
currentTab = name
for n, p in pairs(pages) do p.Visible = (n == name) end
for n, b in pairs(tabBtns) do
local on = n == name
tw(b, 0.15, {BackgroundColor3 = on and WHITE or C_PANEL, TextColor3 = on and BLACK or WHITE})
end
end
local function addTab(name)
local b = add(sidebar, "TextButton", {Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = C_PANEL, BorderSizePixel = 0,
Font = Enum.Font.GothamBold, Text = name, TextColor3 = WHITE, TextSize = 13, AutoButtonColor = false})
corner(b, 7); stroke(b, 1, 0.85)
local p = new("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
ScrollBarThickness = 3, ScrollBarImageColor3 = WHITE, CanvasSize = UDim2.new(),
AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false}, content)
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, p)
uconn(b.MouseEnter, function() if currentTab ~= name then tw(b, 0.1, {BackgroundColor3 = C_HOVER}) end end)
uconn(b.MouseLeave, function() if currentTab ~= name then tw(b, 0.1, {BackgroundColor3 = C_PANEL}) end end)
uconn(b.Activated, function() showTab(name) end)
pages[name], tabBtns[name] = p, b
return p
end
local featureKeys = {"Coins", "GrabGun", "Silent", "Aura", "AutoThrow", "FlingAll", "FlingSheriff",
"FlingMurder", "FlingRandom", "Invis", "ESP", "Speed", "Drone", "Sahur", "Shahed"}
local function refreshStatus()
local n = 0
for _, k in ipairs(featureKeys) do if api.CFG[k] then n = n + 1 end end
status.Text = "•  core ok   |   active: " .. n
end
local toggleSync = {}
local function section(page, text)
add(page, "TextLabel", {Size = UDim2.new(1, -8, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
Text = string.upper(text), TextColor3 = C_DIM, TextSize = 11, TextXAlignment = LEFT})
end
local function toggle(page, key, label, store, setter)
store, setter = store or api.CFG, setter or api.set
local row = add(page, "TextButton", {Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = C_PANEL, BorderSizePixel = 0,
Text = "", AutoButtonColor = false})
corner(row, 7)
local rs = stroke(row, 1, 0.85)
new("TextLabel", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -70, 1, 0), BackgroundTransparency = 1,
Font = Enum.Font.GothamSemibold, Text = label, TextColor3 = WHITE, TextSize = 13, TextXAlignment = LEFT}, row)
local track = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
Size = UDim2.fromOffset(40, 20), BackgroundColor3 = C_OFF, BorderSizePixel = 0}, row)
round(track)
local knob = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
Size = UDim2.fromOffset(14, 14), BackgroundColor3 = C_KNOB, BorderSizePixel = 0}, track)
round(knob)
local function paint(on)
tw(track, 0.15, {BackgroundColor3 = on and WHITE or C_OFF})
tw(knob, 0.15, {Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
BackgroundColor3 = on and BLACK or C_KNOB})
tw(rs, 0.15, {Transparency = on and 0.35 or 0.85})
end
paint(store[key] and true or false)
toggleSync[key] = paint
uconn(row.MouseEnter, function() tw(row, 0.1, {BackgroundColor3 = C_HOVER}) end)
uconn(row.MouseLeave, function() tw(row, 0.1, {BackgroundColor3 = C_PANEL}) end)
uconn(row.Activated, function()
local v = not store[key]
setter(key, v)
paint(v)
refreshStatus()
end)
end
local function slider(page, key, label, lo, hi, step, store, setter)
store, setter = store or api.CFG, setter or api.set
local row = add(page, "Frame", {Size = UDim2.new(1, -8, 0, 46), BackgroundColor3 = C_PANEL, BorderSizePixel = 0})
corner(row, 7); stroke(row, 1, 0.85)
new("TextLabel", {Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -90, 0, 16), BackgroundTransparency = 1,
Font = Enum.Font.GothamSemibold, Text = label, TextColor3 = WHITE, TextSize = 12, TextXAlignment = LEFT}, row)
local val = new("TextLabel", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6),
Size = UDim2.fromOffset(60, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "",
TextColor3 = WHITE, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right}, row)
local bar = new("Frame", {Position = UDim2.new(0, 12, 0, 31), Size = UDim2.new(1, -24, 0, 4),
BackgroundColor3 = C_OFF, BorderSizePixel = 0}, row)
round(bar)
local fill = new("Frame", {Size = UDim2.new(), BackgroundColor3 = WHITE, BorderSizePixel = 0}, bar)
round(fill)
local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12),
BackgroundColor3 = WHITE, BorderSizePixel = 0}, bar)
round(knob)
local function show(v)
local a = math.clamp((v - lo) / (hi - lo), 0, 1)
fill.Size = UDim2.new(a, 0, 1, 0)
knob.Position = UDim2.new(a, 0, 0.5, 0)
val.Text = tostring(v)
end
show(store[key] or lo)
toggleSync[key] = show
local dragging = false
local function setFrom(x)
local a = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
local v = math.floor((lo + (hi - lo) * a) / step + 0.5) * step
v = tonumber(string.format("%.2f", v))
setter(key, v)
show(v)
end
uconn(row.InputBegan, function(i)
if isPress(i) then
dragging = true
row.Parent.ScrollingEnabled = false
setFrom(i.Position.X)
end
end)
uconn(UIS.InputChanged, function(i) if dragging and isMove(i) then setFrom(i.Position.X) end end)
uconn(UIS.InputEnded, function(i)
if dragging and isPress(i) then
dragging = false
row.Parent.ScrollingEnabled = true
end
end)
end
local function note(page, text, h)
add(page, "TextLabel", {Size = UDim2.new(1, -8, 0, h or 40), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
Text = text, TextColor3 = C_DIM, TextSize = 12, TextWrapped = true, TextXAlignment = LEFT,
TextYAlignment = Enum.TextYAlignment.Top})
end
local function button(page, label, fn)
local b = add(page, "TextButton", {Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = C_PANEL, BorderSizePixel = 0,
Font = Enum.Font.GothamBold, Text = label, TextColor3 = WHITE, TextSize = 13, AutoButtonColor = false})
corner(b, 7); stroke(b, 1, 0.5)
uconn(b.MouseEnter, function() tw(b, 0.1, {BackgroundColor3 = C_HOVER}) end)
uconn(b.MouseLeave, function() tw(b, 0.1, {BackgroundColor3 = C_PANEL}) end)
uconn(b.Activated, function() pcall(fn) end)
end
local pMain = addTab("Main")
section(pMain, "Farm")
toggle(pMain, "Coins", "Auto Coins")
toggle(pMain, "GrabGun", "Auto Grab Gun")
section(pMain, "Movement")
toggle(pMain, "Invis", "Invisibility")
toggle(pMain, "Speed", "Speed")
slider(pMain, "WalkSpeed", "WalkSpeed", 16, 60, 1)
section(pMain, "Misc")
toggle(pMain, "AntiAFK", "Anti AFK")
toggle(pMain, "Spin", "Spin")
slider(pMain, "SpinSpeed", "Spin Speed (об/с)", 1, 15, 1)
section(pMain, "Shahed")
toggle(pMain, "ShahedBtn", "Shahed")
note(pMain, "включи, и рядом с кнопкой DRONE появится SHAHED (или H). летит сквозь стены и за карту, F = подрыв, G = выход. взрывы и огонь видишь только ты.", 48)
local pCombat = addTab("Combat")
note(pCombat, "круглая кнопка SHOOT справа стреляет в murderer вручную (нужен пистолет).", 34)
section(pCombat, "Sheriff")
toggle(pCombat, "Silent", "Silent Aim")
slider(pCombat, "ShootCooldown", "Shoot Cooldown", 0.3, 3, 0.1)
section(pCombat, "Murderer")
toggle(pCombat, "Aura", "Kill Aura")
slider(pCombat, "AuraDist", "Aura Distance", 5, 30, 1)
toggle(pCombat, "AutoThrow", "Auto Knife Throw")
slider(pCombat, "ThrowRange", "Throw Range", 20, 120, 5)
local pFling = addTab("Fling")
note(pFling, "флингает только того, кого ты реально коснулся. режим = фильтр, кого можно.", 34)
toggle(pFling, "FlingAll", "Fling touched (any)")
toggle(pFling, "FlingSheriff", "Only Sheriff")
toggle(pFling, "FlingMurder", "Only Murderer")
toggle(pFling, "FlingRandom", "Only Random pick")
section(pFling, "FPV Drone")
note(pFling, "G / кнопка FPV = запуск. отдельная моделька, тело стоит на месте. стик/WASD = наклон, Jump/UP газ, DOWN/Ctrl вниз, Q/E или свайп влево-вправо = yaw, свайп вверх-вниз = наклон камеры, V = вид 1/3 лица. далеко или за стеной = помехи, потом потеря сигнала. врезался в игрока = улетает за карту.", 100)
toggle(pFling, "Drone", "FPV Drone")
slider(pFling, "DroneSpeed", "Drone Top Speed", 20, 80, 5)
local pVisual = addTab("Visual")
toggle(pVisual, "ESP", "ESP")
toggle(pVisual, "Sahur", "Tung Sahur Morph")
note(pVisual, "морф видишь только ты, другие игроки видят обычного персонажа.", 34)
note(pVisual, "зелёный = innocent, красный = murderer, синий = sheriff.", 34)
local pInfo = addTab("Info")
note(pInfo, "ZERO DAY v3.4 | MM2 | Delta\nby @Yeageros (TG), @CyberZe\nalt account only, MM2 банит за remotes.", 120)
button(pInfo, "Unload", function() if api.destroy then api.destroy() end end)
local GREEN, RED = Color3.fromRGB(90, 220, 120), Color3.fromRGB(255, 80, 80)
local pKey = addTab("Key")
local stat
local function setStat(t, c) if stat then stat.Text = t; stat.TextColor3 = c or C_DIM end end
section(pKey, "Pro")
note(pKey, "Pro открывается ключом. Ключ выдаёт менеджер @CyberZe в Telegram — 15 звёзд.", 34)
local box = add(pKey, "TextBox", {Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = C_PANEL, BorderSizePixel = 0,
Font = Enum.Font.GothamSemibold, Text = "", PlaceholderText = "введи ключ", TextColor3 = WHITE,
PlaceholderColor3 = C_DIM, TextSize = 13, ClearTextOnFocus = false})
corner(box, 7)
local boxS = stroke(box, 1, 0.75)
local built = false
local function buildPro()
local P = api.pro
local pg = addTab("Pro")
P.onChange(function(k, v)
local f = toggleSync[k]
if f and type(v) ~= "string" then f(v) end
end)
for _, e in ipairs({
{"s", "Session"}, {"f", "farmPreset", "Farm Preset (афк-фарм)"}, {"t", "AutoRejoin", "Auto Rejoin"},
{"f", "rejoin", "Rejoin"}, {"f", "serverHop", "Server Hop"}, {"t", "FpsBoost", "FPS Boost"},
{"s", "Farm / Safety"}, {"t", "SmoothFarm", "Smooth Farm (выкл. Auto Coins)"}, {"t", "CoinAura", "Coin Aura (без tp)"},
{"n", "CoinRadius", "Coin Aura Radius", 10, 60, 5}, {"t", "SafeSpot", "Safe Spot"}, {"t", "AntiVoid", "Anti-Void"},
{"t", "AntiFling", "Anti-Fling"},
{"s", "Info"}, {"t", "RoleHUD", "Role HUD + Danger Flash"}, {"n", "WarnDist", "Danger Distance", 10, 80, 5},
{"t", "RoleAnnounce", "Role Announce"}, {"t", "GunAlert", "Gun Drop Alert"},
{"s", "ESP v2"}, {"t", "ESP2", "ESP v2 (имя / дистанция)"}, {"t", "ESP2Names", "— имена"},
{"t", "ESP2Dist", "— дистанция"}, {"t", "ESP2Tracers", "— tracers (нужен Drawing)"},
{"s", "Movement"}, {"t", "Noclip", "Noclip"}, {"t", "Fly", "Fly (WASD + Space / Ctrl)"},
{"n", "FlySpeed", "Fly Speed", 20, 150, 5}, {"t", "InfJump", "Infinite Jump"},
{"t", "SpeedGlitch", "Speed Glitch"}, {"n", "GlitchSpeed", "Glitch Speed", 10, 120, 5},
{"s", "Defense"}, {"t", "AutoDodge", "Auto-Dodge (уворот от ножа)"}, {"n", "DodgeDist", "Dodge Distance", 8, 16, 1},
{"s", "Visual"}, {"t", "Fullbright", "Fullbright"}, {"t", "FOV", "FOV Changer"},
{"n", "FOVValue", "FOV", 70, 120, 1}, {"t", "UnlockZoom", "Unlock Camera Zoom"},
{"s", "Config"}, {"f", "saveConfig", "Save Config"}, {"f", "loadConfig", "Load Config"},
}) do
local k = e[1]
if k == "s" then section(pg, e[2])
elseif k == "t" then toggle(pg, e[2], e[3], P.CFG, P.set)
elseif k == "n" then slider(pg, e[2], e[3], e[4], e[5], e[6], P.CFG, P.set)
else
button(pg, e[3], function()
local ok, r, er = pcall(P[e[2]])
if not ok then warn("[ZeroDay] " .. e[2] .. ": " .. tostring(r))
elseif r == false then warn("[ZeroDay] " .. e[2] .. ": " .. tostring(er)) end
end)
end
end
end
local function unlockUI(silent)
setStat("Pro: активирован", GREEN)
if not built then built = true; buildPro() end
if not silent then showTab("Pro") end
end
local function tryActivate(raw)
local key = (tostring(raw or ""):gsub("%s+", ""))
if key == "" then return end
local P = api.pro
if not (P and P.tryKey) then setStat("сначала запусти 3-й скрипт (Pro)", RED); return end
if P.tryKey(key) then
tw(boxS, 0.15, {Color = GREEN, Transparency = 0.3})
unlockUI(false)
else
setStat("неверный ключ. купить: @CyberZe (TG), 15 звёзд", RED)
tw(boxS, 0.15, {Color = RED, Transparency = 0.3})
task.delay(1.2, function() tw(boxS, 0.3, {Color = WHITE, Transparency = 0.75}) end)
end
end
uconn(box.FocusLost, function(enter) if enter then tryActivate(box.Text) end end)
button(pKey, "Activate", function() tryActivate(box.Text) end)
stat = add(pKey, "TextLabel", {Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
Text = "Pro: закрыт", TextColor3 = C_DIM, TextSize = 12, TextXAlignment = LEFT})
button(pKey, "Купить ключ: копировать t.me/CyberZe", function()
if setclipboard then setclipboard("https://t.me/CyberZe"); setStat("ссылка скопирована: t.me/CyberZe")
else setStat("напиши в Telegram: @CyberZe") end
end)
task.spawn(function()
for _ = 1, 300 do
local P = api.pro
if P and P.savedKey then
local k = P.savedKey()
if k and k ~= "" and P.tryKey(k) then box.Text = k; unlockUI(true) end
return
end
task.wait(0.4)
end
end)
showTab("Main")
refreshStatus()
api.onChange(function(k, v)
local f = toggleSync[k]
if f and (type(v) == "boolean" or type(v) == "number") then f(v) end
refreshStatus()
end)
local shown = true
local function setShown(on)
shown = on
if on then
root.Visible = true
scale.Scale = 0.94
tw(scale, 0.15, {Scale = 1})
else
tw(scale, 0.12, {Scale = 0.94})
task.delay(0.12, function() if not shown then root.Visible = false end end)
end
end
uconn(closeBtn.Activated, function() setShown(false) end)
uconn(UIS.InputBegan, function(i, gp)
if not gp and i.KeyCode == kHideKey then setShown(not shown) end
end)
local btnGui = new("ScreenGui", {Name = "ZeroDayBtns", ResetOnSpawn = false,
ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 51}, parent)
local function roundBtn(text, size, pos, anchor, textSize)
local b = new("TextButton", {Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = anchor,
BackgroundColor3 = BLACK, BorderSizePixel = 0, Font = Enum.Font.GothamBlack, Text = text,
TextColor3 = WHITE, TextSize = textSize, AutoButtonColor = false}, btnGui)
round(b)
stroke(b, 2, 0.2)
return b
end
local shootBtn = roundBtn("SHOOT", kShootSz, kShootPos, Vector2.new(1, 0.5), 12)
uconn(shootBtn.Activated, function()
shootBtn.BackgroundColor3, shootBtn.TextColor3 = WHITE, BLACK
tw(shootBtn, 0.25, {BackgroundColor3 = BLACK, TextColor3 = WHITE})
if api.shoot then
local ok, e = pcall(api.shoot)
if not ok then warn("[ZeroDay] shoot: " .. tostring(e)) end
else
warn("[ZeroDay] shoot: в core нет api.shoot, обнови 1_core")
end
end)
local fpvBtn = roundBtn("DRONE", kShootSz, kFpvPos, Vector2.new(1, 0.5), 12)
uconn(fpvBtn.Activated, function()
if api.CFG.Shahed then api.set("Shahed", false) else api.set("Drone", not api.CFG.Drone) end
end)
local shBtn = roundBtn("SHAHED", kShootSz, kFpvPos - UDim2.fromOffset(kShootSz + 10, 0), Vector2.new(1, 0.5), 11)
shBtn.Visible = api.CFG.ShahedBtn == true
uconn(shBtn.Activated, function() if api.shahed then api.shahed() end end)
api.onChange(function(k, v) if k == "ShahedBtn" then pcall(function() shBtn.Visible = v == true end) end end)
local zBtn = roundBtn("Z", kZSz, kZPos, Vector2.new(0, 0.5), 16)
uconn(zBtn.Activated, function() setShown(not shown) end)
gui.Destroying:Connect(function()
for _, c in ipairs(guiConns) do pcall(function() c:Disconnect() end) end
pcall(function() btnGui:Destroy() end)
end)
print("[ZeroDay] gui: готов | by @Yeageros & @CyberZe")
end

-- ===== part 3 =====
do
local Players = game:GetService("Players")
local RS      = game:GetService("RunService")
local WS      = game:GetService("Workspace")
local UIS     = game:GetService("UserInputService")
local TS      = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local LP      = Players.LocalPlayer
local genv    = (getgenv and getgenv()) or _G
local api = genv.ZeroDay or _G.ZeroDay or (shared and shared.ZeroDay)
if not (api and api.ready and api.h) then
warn("[ZeroDay] pro: сначала запусти ZeroDay_1_core.lua и ZeroDay_2_gui.lua", api and api.err)
return
end
local H = api.h
local char, hrp, hum, alive, roleOf = H.char, H.hrp, H.hum, H.alive, H.roleOf
local connect, loop = H.connect, H.loop
local kKeyFile   = "ZeroDayKey.txt"
local kVerifyUrl = ""
local VALID_HASH = {[378326445] = true, [378383469] = true, [378671969] = true}
local function keyHash(s)
local x = 5381
for i = 1, #s do x = (x * 33 + s:byte(i)) % 4294967296 end
x = bit32.bxor(x, bit32.rshift(x, 16))
x = (x * 40503) % 4294967296
return bit32.bxor(x, bit32.rshift(x, 13))
end
local ProCFG = {
SmoothFarm = false, CoinAura = false, CoinRadius = 25, SafeSpot = false, AntiVoid = false,
RoleAnnounce = false, RoleHUD = false, WarnDist = 30, GunAlert = false,
FOV = false, FOVValue = 100, UnlockZoom = false, FpsBoost = false, AutoRejoin = false,
ESP2 = false, ESP2Names = true, ESP2Dist = true, ESP2Tracers = false,
AntiFling = false, Noclip = false, Fly = false, FlySpeed = 60,
InfJump = false, Fullbright = false,
SpeedGlitch = false, GlitchSpeed = 40, AutoDodge = false, DodgeDist = 11,
}
local unlockListeners, changeListeners = {}, {}
api.pro = {
CFG = ProCFG,
unlocked = false,
onUnlock = function(fn)
unlockListeners[#unlockListeners + 1] = fn
if api.pro.unlocked then pcall(fn) end
end,
onChange = function(fn) changeListeners[#changeListeners + 1] = fn end,
}
local function notify(k, v) for _, f in ipairs(changeListeners) do pcall(f, k, v) end end
api.pro.set = function(k, v) ProCFG[k] = v; notify(k, v) end
api.pro.savedKey = function()
if not (readfile and isfile and isfile(kKeyFile)) then return nil end
local ok, k = pcall(readfile, kKeyFile)
return ok and k or nil
end
api.pro.tryKey = function(key)
key = tostring(key or ""):gsub("%s+", "")
local good = key ~= "" and VALID_HASH[keyHash(key)] == true
if good and kVerifyUrl ~= "" then
local ok, r = pcall(function()
return game:HttpGet(kVerifyUrl .. "?k=" .. HttpService:UrlEncode(key) .. "&u=" .. LP.UserId)
end)
good = ok and tostring(r):gsub("%s+", "") == "ok"
end
if good then
if not api.pro.unlocked then
api.pro.unlocked = true
pcall(function() if writefile then writefile(kKeyFile, key) end end)
for _, f in ipairs(unlockListeners) do pcall(f) end
end
return true
end
return false
end
local okPro, errPro = xpcall(function()
local function findTool(plr, name)
local c = plr.Character
return (c and c:FindFirstChild(name)) or (plr == LP and plr:FindFirstChild("Backpack") and plr.Backpack:FindFirstChild(name))
end
local function equip(tool)
local h = hum()
if tool and h and tool.Parent ~= char() then h:EquipTool(tool) end
end
local function touch(a, b)
local f = firetouchinterest or firetouchtransmitter
if not f then return end
pcall(function() f(a, b, 0); f(a, b, 1) end)
end
local function murdererPlayer()
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and alive(p) and roleOf(p) == "murder" then return p end
end
end
local function gated(key) return api.pro.unlocked and ProCFG[key] end
local kSmoothSpeed = 80
local safeBack
local sfCont, sfScan, sfBad = nil, 0, {}
loop(0.2, "smoothfarm", function()
if not (gated("SmoothFarm") and hrp() and alive(LP)) or safeBack then return end
if not (sfCont and sfCont.Parent) or tick() - sfScan > 2 then
sfCont = WS:FindFirstChild("CoinContainer", true); sfScan = tick()
end
if not sfCont then return end
local me = hrp()
local best, bd
for _, coin in ipairs(sfCont:GetChildren()) do
if coin:IsA("BasePart") and (sfBad[coin] or 0) < tick() and coin:FindFirstChildWhichIsA("TouchTransmitter") then
local d = (coin.Position - me.Position).Magnitude
if not bd or d < bd then best, bd = coin, d end
end
end
if not best then return end
sfBad[best] = tick() + 2.5
local dist = (best.Position - me.Position).Magnitude
local t = math.clamp(dist / kSmoothSpeed, 0.05, 0.6)
TS:Create(me, TweenInfo.new(t, Enum.EasingStyle.Linear), {CFrame = CFrame.new(best.Position, best.Position + me.CFrame.LookVector)}):Play()
task.wait(t + 0.05)
if best.Parent and hrp() and best:FindFirstChildWhichIsA("TouchTransmitter") then
touch(hrp(), best)
end
end)
local kSafePos = Vector3.new(0, 1500, 0)
local kSafeCFrame = CFrame.new(kSafePos + Vector3.new(0, 4, 0))
local safePad
local function ensureSafePad()
if safePad and safePad.Parent then return end
safePad = Instance.new("Part")
safePad.Name = "ZDSafePad"; safePad.Anchored = true; safePad.CanCollide = true
safePad.Size = Vector3.new(60, 2, 60); safePad.Position = kSafePos; safePad.Transparency = 0.6
safePad.Parent = WS
end
local kSafeTriggerDist = 20
loop(0.15, "safespot", function()
if not gated("SafeSpot") then
if safeBack then safeBack = nil end
return
end
local me = hrp()
if not (me and alive(LP)) then return end
local m = murdererPlayer()
local mr = m and m.Character and hrp(m.Character)
local danger = mr and (mr.Position - me.Position).Magnitude < kSafeTriggerDist
if danger then
if not safeBack then safeBack = me.CFrame; ensureSafePad() end
me.CFrame = kSafeCFrame
elseif safeBack then
local r = hrp()
if r and (r.Position - kSafePos).Magnitude < 120 then r.CFrame = safeBack end
safeBack = nil
end
end)
local announced = {}
connect(LP.CharacterAdded, function() table.clear(announced) end)
loop(1, "roleannounce", function()
if not gated("RoleAnnounce") then return end
for _, p in ipairs(Players:GetPlayers()) do
local r = roleOf(p)
if (r == "murder" or r == "sheriff") and announced[p] ~= r then
announced[p] = r
pcall(function()
game:GetService("StarterGui"):SetCore("SendNotification", {
Title = "Zero Day", Text = (r == "murder" and "murderer: " or "sheriff: ") .. p.Name, Duration = 4,
})
end)
end
end
for p in pairs(announced) do if not p.Parent then announced[p] = nil end end
end)
local esp2bb, esp2tr = {}, {}
local function clearESP2()
for p, b in pairs(esp2bb) do pcall(function() b:Destroy() end); esp2bb[p] = nil end
for p, d in pairs(esp2tr) do pcall(function() d:Remove() end); esp2tr[p] = nil end
end
loop(0.1, "esp2", function()
if not gated("ESP2") then
if next(esp2bb) or next(esp2tr) then clearESP2() end
return
end
local me = hrp()
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LP and p.Character and alive(p) then
local tr = hrp(p.Character)
if (ProCFG.ESP2Names or ProCFG.ESP2Dist) and tr then
local bb = esp2bb[p]
if not bb or bb.Parent ~= p.Character then
if bb then bb:Destroy() end
bb = Instance.new("BillboardGui")
bb.Name = "ZDESP2"; bb.Size = UDim2.fromOffset(160, 36)
bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.AlwaysOnTop = true
bb.Adornee = p.Character; bb.Parent = p.Character
local lbl = Instance.new("TextLabel")
lbl.Name = "Lbl"; lbl.BackgroundTransparency = 1; lbl.Size = UDim2.fromScale(1, 1)
lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 14; lbl.TextColor3 = Color3.new(1, 1, 1)
lbl.TextStrokeTransparency = 0.3; lbl.Parent = bb
esp2bb[p] = bb
end
local lbl = bb:FindFirstChild("Lbl")
if lbl then
local parts = {}
if ProCFG.ESP2Names then parts[#parts + 1] = p.Name end
if ProCFG.ESP2Dist and me then parts[#parts + 1] = math.floor((tr.Position - me.Position).Magnitude) .. "m" end
lbl.Text = table.concat(parts, " | ")
end
elseif esp2bb[p] then
esp2bb[p]:Destroy(); esp2bb[p] = nil
end
if ProCFG.ESP2Tracers and Drawing and me and tr then
local d = esp2tr[p]
if not d then d = Drawing.new("Line"); d.Thickness = 1.5; esp2tr[p] = d end
local cam = WS.CurrentCamera
local from, onA = cam:WorldToViewportPoint(me.Position)
local to, onB = cam:WorldToViewportPoint(tr.Position)
d.Visible = onA and onB
d.From, d.To = Vector2.new(from.X, from.Y), Vector2.new(to.X, to.Y)
d.Color = roleOf(p) == "murder" and Color3.fromRGB(255, 50, 50) or Color3.new(1, 1, 1)
elseif esp2tr[p] then
esp2tr[p]:Remove(); esp2tr[p] = nil
end
else
if esp2bb[p] then esp2bb[p]:Destroy(); esp2bb[p] = nil end
if esp2tr[p] then esp2tr[p]:Remove(); esp2tr[p] = nil end
end
end
end)
local kVelCap, kAngCap = 400, 50
connect(RS.Heartbeat, function()
if not gated("AntiFling") then return end
local me = hrp()
if not me then return end
local v = me.AssemblyLinearVelocity
if v.Magnitude > kVelCap then me.AssemblyLinearVelocity = v.Unit * kVelCap end
if me.AssemblyAngularVelocity.Magnitude > kAngCap then me.AssemblyAngularVelocity = Vector3.new() end
end)
local noclipOn = false
connect(RS.Stepped, function()
local c = char()
if gated("Noclip") then
noclipOn = true
if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end end
elseif noclipOn then
noclipOn = false
if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = true end end end
end
end)
local flyVel
connect(RS.Heartbeat, function()
local me = hrp()
if not (gated("Fly") and me) then
if flyVel then flyVel:Destroy(); flyVel = nil end
return
end
if not flyVel then
flyVel = Instance.new("BodyVelocity")
flyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
flyVel.Parent = me
end
local cam = WS.CurrentCamera
local dir = Vector3.new()
if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end
flyVel.Velocity = dir.Magnitude > 0 and dir.Unit * ProCFG.FlySpeed or Vector3.new()
end)
connect(RS.Stepped, function()
if not gated("InfJump") then return end
if UIS:IsKeyDown(Enum.KeyCode.Space) then
local h = hum()
if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end
end)
local savedLight
loop(0.5, "fullbright", function()
if gated("Fullbright") then
if not savedLight then
savedLight = {Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.OutdoorAmbient}
end
Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd = 2, 14, 100000
Lighting.GlobalShadows, Lighting.OutdoorAmbient = false, Color3.new(1, 1, 1)
elseif savedLight then
Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.OutdoorAmbient = table.unpack(savedLight)
savedLight = nil
end
end)
local kGlitchRadius = 1.6
connect(RS.Heartbeat, function(dt)
if not gated("SpeedGlitch") or api.CFG.Drone then return end
local me, h = hrp(), hum()
if not (me and h and h.Health > 0) then return end
local dir = h.MoveDirection
if dir.Magnitude < 0.1 then return end
dir = Vector3.new(dir.X, 0, dir.Z).Unit
local step = ProCFG.GlitchSpeed * dt
local rp = RaycastParams.new()
rp.FilterDescendantsInstances = {char()}
if WS:Raycast(me.Position, dir * (step + kGlitchRadius), rp) then return end
me.CFrame = me.CFrame + dir * step
end)
local kDodgeNearCdS, kDodgeKnifeCdS = 0.8, 0.45
local kDodgePower, kDodgeTimeS, kKnifeLine, kKnifeEta = 85, 0.14, 5.5, 0.32
local dodgeDir, dodgeUntil, dodgeCd = nil, 0, 0
local function dodgeAllowed()
if not (gated("AutoDodge") and not api.CFG.Drone and alive(LP) and hrp()) then return false end
return not (findTool(LP, "Knife") or roleOf(LP) == "murder")
end
local function sideClear(me, dir)
local rp = RaycastParams.new()
rp.FilterDescendantsInstances = {char()}
return not WS:Raycast(me.Position, dir * 10, rp)
end
local function dodge(threat, away, cd)
local me = hrp()
local now = tick()
if not me or now < dodgeCd then return end
threat = Vector3.new(threat.X, 0, threat.Z)
if threat.Magnitude < 0.01 then return end
threat = threat.Unit
local side = Vector3.new(-threat.Z, 0, threat.X)
if math.random() < 0.5 then side = -side end
local pick
for _, sd in ipairs({side, -side}) do
local d = away and (sd * 0.8 + threat * 0.6).Unit or sd
if sideClear(me, d) then pick = d; break end
end
dodgeCd = now + cd
if pick then dodgeDir, dodgeUntil = pick, now + kDodgeTimeS end
local h = hum()
if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end
connect(RS.Heartbeat, function()
if not (dodgeDir and tick() < dodgeUntil) then return end
local me = hrp()
if not me then return end
local v = me.AssemblyLinearVelocity
me.AssemblyLinearVelocity = Vector3.new(dodgeDir.X * kDodgePower, v.Y, dodgeDir.Z * kDodgePower)
end)
loop(0.05, "dodgenear", function()
if not dodgeAllowed() then return end
local m = murdererPlayer()
local mr = m and m.Character and hrp(m.Character)
local me = hrp()
if not (mr and me) then return end
local off = me.Position - mr.Position
if Vector3.new(off.X, 0, off.Z).Magnitude <= ProCFG.DodgeDist then dodge(off, true, kDodgeNearCdS) end
end)
local function knifePart(o)
if o:IsA("BasePart") then return o end
return o:FindFirstChildWhichIsA("BasePart", true)
end
local function trackKnife(o)
local part = knifePart(o)
if not part then task.wait(0.15); part = knifePart(o) end
if not part then return end
local t0 = tick()
local lastP, lastT = part.Position, t0
while part.Parent and tick() - t0 < 2 and dodgeAllowed() do
RS.Heartbeat:Wait()
local now = tick()
local p = part.Position
local dt = now - lastT
if dt > 0.02 then
local vel = (p - lastP) / dt
lastP, lastT = p, now
local me = hrp()
if me and vel.Magnitude > 12 then
local to = me.Position - p
local t = to:Dot(vel) / vel:Dot(vel)
if t > 0 and t <= kKnifeEta + 0.05 then
local closest = p + vel * t
if (closest - me.Position).Magnitude <= kKnifeLine then dodge(vel, false, kDodgeKnifeCdS); return end
elseif t > kKnifeEta + 0.05 and t < 2 and (p + vel * t - me.Position).Magnitude > kKnifeLine * 2 then
return
end
end
end
end
end
connect(WS.DescendantAdded, function(o)
if not gated("AutoDodge") then return end
if not o.Name:lower():find("knife", 1, true) then return end
if not (o:IsA("BasePart") or o:IsA("Model") or o:IsA("Tool")) then return end
local m = o:FindFirstAncestorOfClass("Model")
if m and m:FindFirstChildOfClass("Humanoid") then return end
if o:FindFirstAncestorOfClass("Tool") then return end
task.spawn(trackKnife, o)
end)
local kConfigFile = "ZeroDayConfig.json"
api.pro.saveConfig = function()
if not writefile then return false, "writefile недоступен в этом экзекуторе" end
local ok, e = pcall(function()
writefile(kConfigFile, HttpService:JSONEncode({core = api.CFG, pro = ProCFG}))
end)
return ok, not ok and tostring(e) or nil
end
api.pro.loadConfig = function()
if not (readfile and isfile and isfile(kConfigFile)) then return false, "файла конфига нет" end
local ok, data = pcall(function() return HttpService:JSONDecode(readfile(kConfigFile)) end)
if not ok then return false, tostring(data) end
if data.core then for k, v in pairs(data.core) do api.set(k, v) end end
if data.pro then for k, v in pairs(data.pro) do api.pro.set(k, v) end end
return true
end
local guiParent = (gethui and gethui()) or game:GetService("CoreGui")
local function pnotify(title, text)
pcall(function()
game:GetService("StarterGui"):SetCore("SendNotification", {Title = title, Text = text, Duration = 4})
end)
end
do
local old = guiParent:FindFirstChild("ZeroDayProHUD")
if old then old:Destroy() end
end
local hudGui = Instance.new("ScreenGui")
hudGui.Name = "ZeroDayProHUD"; hudGui.ResetOnSpawn = false; hudGui.DisplayOrder = 49; hudGui.Enabled = false
hudGui.Parent = guiParent
local hudLbl = Instance.new("TextLabel")
hudLbl.AnchorPoint = Vector2.new(0.5, 0); hudLbl.Position = UDim2.new(0.5, 0, 0, 8)
hudLbl.Size = UDim2.fromOffset(300, 44); hudLbl.BackgroundColor3 = Color3.new(0, 0, 0)
hudLbl.BackgroundTransparency = 0.35; hudLbl.BorderSizePixel = 0
hudLbl.Font = Enum.Font.GothamBold; hudLbl.TextSize = 13; hudLbl.TextColor3 = Color3.new(1, 1, 1)
hudLbl.TextWrapped = true; hudLbl.Text = ""; hudLbl.Parent = hudGui
Instance.new("UICorner", hudLbl).CornerRadius = UDim.new(0, 8)
loop(0.1, "rolehud", function()
if not gated("RoleHUD") then hudGui.Enabled = false; return end
hudGui.Enabled = true
local mName, sName, dist = "?", "?", nil
local me = hrp()
for _, p in ipairs(Players:GetPlayers()) do
if alive(p) then
local r = roleOf(p)
if r == "murder" then
mName = p.Name
local tr = p ~= LP and hrp(p.Character)
if tr and me then dist = math.floor((tr.Position - me.Position).Magnitude) end
elseif r == "sheriff" then
sName = p.Name
end
end
end
hudLbl.Text = "murderer: " .. mName .. (dist and ("  [" .. dist .. "m]") or "") .. "\nsheriff: " .. sName
local danger = dist and dist <= ProCFG.WarnDist
if danger and math.floor(tick() * 5) % 2 == 0 then
hudLbl.BackgroundColor3 = Color3.fromRGB(190, 20, 20)
else
hudLbl.BackgroundColor3 = Color3.new(0, 0, 0)
end
end)
local gdHl, gdSeen
local function findGunDrop()
local gd = WS:FindFirstChild("GunDrop", true)
if gd then return gd end
for _, o in ipairs(WS:GetChildren()) do
local n = o.Name:lower()
if n:find("gundrop") or n:find("gun_drop") then return o end
end
end
local function dropGunAlert(on)
if on then return end
if gdHl then pcall(function() gdHl:Destroy() end); gdHl = nil end
gdSeen = nil
end
loop(0.4, "gunalert", function()
if not gated("GunAlert") then dropGunAlert(false); return end
local gd = findGunDrop()
if not gd then dropGunAlert(false); return end
if gdSeen ~= gd then
gdSeen = gd
pnotify("Zero Day", "пистолет выпал")
end
if not (gdHl and gdHl.Parent) then
local adornee = gd:IsA("Model") and gd or (gd:IsA("BasePart") and gd or gd:FindFirstChildWhichIsA("BasePart", true))
if not adornee then return end
gdHl = Instance.new("Highlight")
gdHl.Name = "ZDGUN"; gdHl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
gdHl.FillColor, gdHl.OutlineColor = Color3.fromRGB(255, 220, 40), Color3.fromRGB(255, 220, 40)
gdHl.FillTransparency = 0.3; gdHl.Adornee = adornee; gdHl.Parent = adornee
end
end)
local caBad = {}
loop(0.25, "coinaura", function()
if not (gated("CoinAura") and hrp() and alive(LP)) then return end
local cont = WS:FindFirstChild("CoinContainer", true)
if not cont then return end
local me = hrp()
for _, coin in ipairs(cont:GetChildren()) do
if coin:IsA("BasePart") and (caBad[coin] or 0) < tick() and coin:FindFirstChildWhichIsA("TouchTransmitter")
and (coin.Position - me.Position).Magnitude <= ProCFG.CoinRadius then
caBad[coin] = tick() + 1.5
touch(me, coin)
end
end
for c in pairs(caBad) do if not c.Parent then caBad[c] = nil end end
end)
local kVoidDrop = 150
local avLast, avPrev
connect(LP.CharacterAdded, function() avLast, avPrev = nil, nil end)
loop(0.15, "antivoid", function()
if not gated("AntiVoid") then avLast, avPrev = nil, nil; return end
local me, h = hrp(), hum()
if not (me and h and alive(LP)) or safeBack then avPrev = nil; return end
local pos = me.Position
-- прыжок >80 студов за тик = серверный тп (лобби -> карта), точку возврата из лобби выкидываем
if avPrev and (pos - avPrev).Magnitude > 80 then avLast = nil end
avPrev = pos
if h.FloorMaterial ~= Enum.Material.Air then avLast = me.CFrame; return end
if avLast and me.Position.Y < avLast.Position.Y - kVoidDrop then
me.AssemblyLinearVelocity = Vector3.new()
me.CFrame = avLast + Vector3.new(0, 3, 0)
end
end)
local fovSaved, zoomSaved
connect(RS.RenderStepped, function()
local cam = WS.CurrentCamera
if not cam then return end
if gated("FOV") then
if not fovSaved then fovSaved = cam.FieldOfView end
cam.FieldOfView = ProCFG.FOVValue
elseif fovSaved then
cam.FieldOfView = fovSaved; fovSaved = nil
end
end)
loop(0.3, "zoom", function()
if gated("UnlockZoom") then
if not zoomSaved then zoomSaved = LP.CameraMaxZoomDistance end
LP.CameraMaxZoomDistance = 600
elseif zoomSaved then
LP.CameraMaxZoomDistance = zoomSaved; zoomSaved = nil
end
end)
local fpsSaved
local function restoreFps()
local s = fpsSaved
fpsSaved = nil
if not s then return end
pcall(function() if s.q then settings().Rendering.QualityLevel = s.q end end)
for e, was in pairs(s.fx) do pcall(function() e.Enabled = was end) end
pcall(function() if s.deco ~= nil then WS.Terrain.Decoration = s.deco end end)
end
loop(0.5, "fpsboost", function()
if gated("FpsBoost") then
if fpsSaved then return end
fpsSaved = {fx = {}}
pcall(function()
fpsSaved.q = settings().Rendering.QualityLevel
settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end)
for _, e in ipairs(Lighting:GetChildren()) do
if e:IsA("PostEffect") then fpsSaved.fx[e] = e.Enabled; e.Enabled = false end
end
pcall(function() fpsSaved.deco = WS.Terrain.Decoration; WS.Terrain.Decoration = false end)
elseif fpsSaved then
restoreFps()
end
end)
connect(GuiService.ErrorMessageChanged, function()
if not gated("AutoRejoin") then return end
if GuiService:GetErrorMessage() == "" then return end
task.wait(2)
TeleportService:Teleport(game.PlaceId, LP)
end)
api.pro.rejoin = function()
TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
end
api.pro.serverHop = function()
local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100"):format(game.PlaceId)
local ok, body = pcall(function() return game:HttpGet(url) end)
if not ok then return false, tostring(body) end
local ok2, data = pcall(function() return HttpService:JSONDecode(body) end)
if not (ok2 and type(data) == "table" and data.data) then return false, "плохой ответ API" end
for _, sv in ipairs(data.data) do
if sv.id ~= game.JobId and sv.playing < sv.maxPlayers - 1 then
TeleportService:TeleportToPlaceInstance(game.PlaceId, sv.id, LP)
return true
end
end
return false, "нет подходящего сервера"
end
api.pro.farmPreset = function()
api.set("Coins", false)
api.set("AntiAFK", true)
for _, k in ipairs({"SmoothFarm", "SafeSpot", "AntiVoid", "AntiFling", "AutoRejoin", "FpsBoost", "RoleAnnounce"}) do
api.pro.set(k, true)
end
end
api.onDestroy(function()
pcall(clearESP2)
pcall(function() hudGui:Destroy() end)
pcall(function() dropGunAlert(false) end)
pcall(function() if safePad then safePad:Destroy() end end)
pcall(restoreFps)
pcall(function()
local cam = WS.CurrentCamera
if cam and fovSaved then cam.FieldOfView = fovSaved end
if zoomSaved then LP.CameraMaxZoomDistance = zoomSaved end
end)
pcall(function() if flyVel then flyVel:Destroy() end end)
pcall(function()
local c = char()
if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = true end end end
end)
pcall(function()
if savedLight then
Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.OutdoorAmbient = table.unpack(savedLight)
end
end)
end)
end, function(e) return debug.traceback(tostring(e)) end)
if okPro then
print("[ZeroDay] pro: логика готова, ждёт ключ")
else
api.pro.err = tostring(errPro)
warn("[ZeroDay] pro упал: " .. api.pro.err)
end
end
-- ZERO DAY ALL END
