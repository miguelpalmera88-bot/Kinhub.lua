-- ============================================================
--  KING HUB (Envy + Candy) — PARTE 1/5: INIT, ESTADO & CONFIG
-- ============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local UIS = UserInputService
local LP = Players.LocalPlayer

KING_BRAND = "King Hub"
KING_SUB = "Envy + Candy"
CONFIG_FILE = "KingHub_EnvyCandy_Config.json"

NS = 28
CS = 55
LS = 22
LS2 = 42

DROP_ASCEND_DURATION = 0.35
DROP_ASCEND_SPEED = 65
MEDUSA_COOLDOWN = 2.0

PLOT_CACHE_DURATION = 5
PROMPT_CACHE_REFRESH = 0.25
STEAL_COOLDOWN = 0.15

uiScaleValue = 100
uiLocked = false
_anyKeyListening = false

autoTPDownEnabled = false
autoTPDownHeight = 15
laggerPhase = 0

AP = {
	L1 = Vector3.new(-470, -7, 95),
	L2 = Vector3.new(-470, -7, -25),
	R1 = Vector3.new(-470, -7, -95),
	R2 = Vector3.new(-470, -7, 25),
}

MOVE_KEYS = {
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.Down] = true,
	[Enum.KeyCode.Left] = true,
	[Enum.KeyCode.Right] = true,
}

State = {
	speedToggled = false,
	laggerToggled = false,
	autoBatToggled = false,
	hittingCooldown = false,
	autoLeftEnabled = false,
	autoLeftPhase = 1,
	autoRightEnabled = false,
	autoRightPhase = 1,
	dropActive = false,
	unwalkEnabled = false,
	antiRagdollEnabled = false,
	medusaCounterEnabled = false,
	medusaDebounce = false,
	medusaLastUsed = 0,
	batCounterEnabled = false,
	batCounterDebounce = false,
	desyncEnabled = false,
	isStealing = false,
	stealStartTime = 0,
	lastStealTick = 0,
	infJumpEnabled = false,
	stretchRezEnabled = false,
	removeAccessoriesEnabled = false,
	darkModeEnabled = false,
	antiLagEnabled = false,
	introEnabled = true,
	guiVisible = true,
	_tpInProgress = false,
	lastMoveDir = Vector3.zero,
}

KB = {
	Speed = { kb = Enum.KeyCode.Z, gp = nil },
	Lagger = { kb = Enum.KeyCode.X, gp = nil },
	AutoBat = { kb = Enum.KeyCode.C, gp = nil },
	AutoLeft = { kb = Enum.KeyCode.V, gp = nil },
	AutoRight = { kb = Enum.KeyCode.B, gp = nil },
	Drop = { kb = Enum.KeyCode.G, gp = nil },
	TPDown = { kb = Enum.KeyCode.T, gp = nil },
	GuiHide = { kb = Enum.KeyCode.RightShift, gp = nil },
}

Steal = {
	AutoStealEnabled = false,
	StealRadius = 25,
	StealDuration = 0.25,
	Data = {},
	plotCache = {},
	plotCacheTime = {},
	cachedPrompts = {},
	promptCacheTime = 0,
}

Conns = {
	aimbot = nil,
	autoLeft = nil,
	autoRight = nil,
	antiRag = nil,
	batCounter = nil,
	anchor = {},
	progress = nil,
	autoSteal = nil,
}

kbMatch = function(entry, kc)
	if not entry or kc == Enum.KeyCode.Unknown then return false end
	return entry.kb == kc or entry.gp == kc
end

safe = function(fn)
	local ok, res = pcall(fn)
	return ok and res or nil
end

local function _isfile(path)
	if type(isfile) == "function" then
		local ok, res = pcall(isfile, path)
		return ok and res or false
	end
	return false
end

local function _readfile(path)
	if type(readfile) == "function" then
		return readfile(path)
	end
	return nil
end

_writefile = function(path, data)
	if type(writefile) == "function" then
		return writefile(path, data)
	end
end
-- ============================================================
--  KING HUB (Envy + Candy) — PARTE 2/5: COMBATE, MOV & STEAL
-- ============================================================
local autoTPDownConn = nil
local _tpDownActive = false

local function findBat()
	local char = LP.Character; if not char then return nil end
	for _, tool in ipairs(char:GetChildren()) do
		if tool:IsA("Tool") and (tool.Name:lower():find("bat") or tool.Name:lower():find("slap")) then return tool end
	end
	local bp = LP:FindFirstChild("Backpack")
	if bp then
		for _, tool in ipairs(bp:GetChildren()) do
			if tool:IsA("Tool") and (tool.Name:lower():find("bat") or tool.Name:lower():find("slap")) then return tool end
		end
	end
	return nil
end

local function getClosestTarget()
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local closest, minDist = nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character then
			local tRoot = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if tRoot and hum and hum.Health > 0 then
				local dist = (tRoot.Position - root.Position).Magnitude
				if dist < minDist then minDist = dist; closest = tRoot end
			end
		end
	end
	return closest
end

startBatAimbot = function()
	if Conns.aimbot then Conns.aimbot:Disconnect() end
	if State.autoLeftEnabled then State.autoLeftEnabled = false; if autoLeftSetVisual then autoLeftSetVisual(false) end; stopAutoLeft() end
	if State.autoRightEnabled then State.autoRightEnabled = false; if autoRightSetVisual then autoRightSetVisual(false) end; stopAutoRight() end

	local hum0 = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum0 then hum0.AutoRotate = false end

	Conns.aimbot = RunService.RenderStepped:Connect(function()
		if not State.autoBatToggled then return end
		local char = LP.Character; if not char then return end
		local root = char:FindFirstChild("HumanoidRootPart"); if not root then return end
		local hum = char:FindFirstChildOfClass("Humanoid"); if not hum then return end

		if not char:FindFirstChildOfClass("Tool") then
			local bat = findBat()
			if bat then pcall(function() hum:EquipTool(bat) end) end
		end

		local target = getClosestTarget()
		if not target then return end

		local targetVel = target.AssemblyLinearVelocity
		local myPos = root.Position
		local targetPos = target.Position

		local predictPos = targetPos + targetVel * 0.14 + target.CFrame.LookVector * 0.3
		local direction = predictPos - myPos
		local flatDir = Vector3.new(direction.X, 0, direction.Z).Unit
		local chaseSpeed = 58

		local desiredHeight = targetPos.Y + 3.7
		local yVel = (desiredHeight - myPos.Y) * 19.5 + targetVel.Y * 0.8
		if hum.FloorMaterial ~= Enum.Material.Air then yVel = math.max(yVel, 13) end
		yVel = math.clamp(yVel, -70, 110)

		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(Vector3.new(flatDir.X * chaseSpeed, yVel, flatDir.Z * chaseSpeed), 0.8)

		local speed3 = targetVel.Magnitude
		local predictTime = math.clamp(speed3 / 150, 0.05, 0.2)
		local predictedPos = targetPos + targetVel * predictTime
		local toPredict = predictedPos - myPos
		if toPredict.Magnitude > 0.1 then
			local goalCF = CFrame.lookAt(myPos, predictedPos)
			local diffCF = root.CFrame:Inverse() * goalCF
			local rx, ry, rz = diffCF:ToEulerAnglesXYZ()
			rx = math.clamp(rx, -2.5, 2.5); ry = math.clamp(ry, -2.5, 2.5); rz = math.clamp(rz, -2.5, 2.5)
			root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(Vector3.new(rx * 42, ry * 42, rz * 42))
		end
	end)
end

stopBatAimbot = function()
	if Conns.aimbot then Conns.aimbot:Disconnect(); Conns.aimbot = nil end
	local c = LP.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero end
	local hum2 = c and c:FindFirstChildOfClass("Humanoid")
	if hum2 then hum2.AutoRotate = true end
	State.hittingCooldown = false
end

local function faceSouth() pcall(function() local c = LP.Character; local root = c and c:FindFirstChild("HumanoidRootPart"); if root then root.CFrame = CFrame.new(root.Position) end end) end
local function faceNorth() pcall(function() local c = LP.Character; local root = c and c:FindFirstChild("HumanoidRootPart"); if root then root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(180), 0) end end) end

stopAutoLeft = function()
	if Conns.autoLeft then Conns.autoLeft:Disconnect(); Conns.autoLeft = nil end
	State.autoLeftPhase = 1
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:Move(Vector3.zero, false) end
end

stopAutoRight = function()
	if Conns.autoRight then Conns.autoRight:Disconnect(); Conns.autoRight = nil end
	State.autoRightPhase = 1
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:Move(Vector3.zero, false) end
end

startAutoLeft = function()
	if Conns.autoLeft then Conns.autoLeft:Disconnect() end
	State.autoLeftPhase = 1
	Conns.autoLeft = RunService.Heartbeat:Connect(function()
		if not State.autoLeftEnabled then return end
		local c = LP.Character; if not c then return end
		local root = c:FindFirstChild("HumanoidRootPart"); local hum2 = c:FindFirstChildOfClass("Humanoid")
		if not root or not hum2 then return end
		local spd = NS
		if State.autoLeftPhase == 1 then
			local tgt = Vector3.new(AP.L1.X, root.Position.Y, AP.L1.Z)
			if (tgt - root.Position).Magnitude < 1 then State.autoLeftPhase = 2; return end
			local d = AP.L1 - root.Position; local mv = Vector3.new(d.X, 0, d.Z).Unit
			hum2:Move(mv, false); root.AssemblyLinearVelocity = Vector3.new(mv.X * spd, root.AssemblyLinearVelocity.Y, mv.Z * spd)
		elseif State.autoLeftPhase == 2 then
			local tgt = Vector3.new(AP.L2.X, root.Position.Y, AP.L2.Z)
			if (tgt - root.Position).Magnitude < 1 then
				hum2:Move(Vector3.zero, false); root.AssemblyLinearVelocity = Vector3.zero
				State.autoLeftEnabled = false
				if Conns.autoLeft then Conns.autoLeft:Disconnect(); Conns.autoLeft = nil end
				State.autoLeftPhase = 1
				if autoLeftSetVisual then autoLeftSetVisual(false) end
				faceSouth(); return
			end
			local d = AP.L2 - root.Position; local mv = Vector3.new(d.X, 0, d.Z).Unit
			hum2:Move(mv, false); root.AssemblyLinearVelocity = Vector3.new(mv.X * spd, root.AssemblyLinearVelocity.Y, mv.Z * spd)
		end
	end)
end

startAutoRight = function()
	if Conns.autoRight then Conns.autoRight:Disconnect() end
	State.autoRightPhase = 1
	Conns.autoRight = RunService.Heartbeat:Connect(function()
		if not State.autoRightEnabled then return end
		local c = LP.Character; if not c then return end
		local root = c:FindFirstChild("HumanoidRootPart"); local hum2 = c:FindFirstChildOfClass("Humanoid")
		if not root or not hum2 then return end
		local spd = NS
		if State.autoRightPhase == 1 then
			local tgt = Vector3.new(AP.R1.X, root.Position.Y, AP.R1.Z)
			if (tgt - root.Position).Magnitude < 1 then State.autoRightPhase = 2; return end
			local d = AP.R1 - root.Position; local mv = Vector3.new(d.X, 0, d.Z).Unit
			hum2:Move(mv, false); root.AssemblyLinearVelocity = Vector3.new(mv.X * spd, root.AssemblyLinearVelocity.Y, mv.Z * spd)
		elseif State.autoRightPhase == 2 then
			local tgt = Vector3.new(AP.R2.X, root.Position.Y, AP.R2.Z)
			if (tgt - root.Position).Magnitude < 1 then
				hum2:Move(Vector3.zero, false); root.AssemblyLinearVelocity = Vector3.zero
				State.autoRightEnabled = false
				if Conns.autoRight then Conns.autoRight:Disconnect(); Conns.autoRight = nil end
				State.autoRightPhase = 1
				if autoRightSetVisual then autoRightSetVisual(false) end
				faceNorth(); return
			end
			local d = AP.R2 - root.Position; local mv = Vector3.new(d.X, 0, d.Z).Unit
			hum2:Move(mv, false); root.AssemblyLinearVelocity = Vector3.new(mv.X * spd, root.AssemblyLinearVelocity.Y, mv.Z * spd)
		end
	end)
end

runDrop = function()
	if State.dropActive then return end
	local char = LP.Character; if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart"); if not root then return end
	State.dropActive = true; local t0 = tick(); local dc
	dc = RunService.Heartbeat:Connect(function()
		local r = char and char:FindFirstChild("HumanoidRootPart")
		if not r then dc:Disconnect(); State.dropActive = false; return end
		if tick() - t0 >= DROP_ASCEND_DURATION then
			dc:Disconnect()
			local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { char }; rp.FilterType = Enum.RaycastFilterType.Exclude
			local rr = workspace:Raycast(r.Position, Vector3.new(0, -2000, 0), rp)
			if rr then
				local hum2 = char:FindFirstChildOfClass("Humanoid")
				local off = (hum2 and hum2.HipHeight or 2) + (r.Size.Y / 2)
				r.CFrame = CFrame.new(r.Position.X, rr.Position.Y + off, r.Position.Z)
				r.AssemblyLinearVelocity = Vector3.zero
			end
			State.dropActive = false; return
		end
		r.AssemblyLinearVelocity = Vector3.new(r.AssemblyLinearVelocity.X, DROP_ASCEND_SPEED, r.AssemblyLinearVelocity.Z)
	end)
end

doTpDown = function()
	if _tpDownActive then return end; _tpDownActive = true
	pcall(function()
		local c = LP.Character; local root = c and c:FindFirstChild("HumanoidRootPart"); local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not root or not hum then return end
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { c }; rp.FilterType = Enum.RaycastFilterType.Exclude
		local res = workspace:Raycast(root.Position, Vector3.new(0, -1000, 0), rp)
		if res then
			local hipOffset = hum.HipHeight + (root.Size.Y / 2)
			root.CFrame = CFrame.new(res.Position + Vector3.new(0, hipOffset, 0)) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end)
	_tpDownActive = false
end

startAutoTPDown = function()
	if autoTPDownConn then task.cancel(autoTPDownConn); autoTPDownConn = nil end
	autoTPDownConn = task.spawn(function()
		while autoTPDownEnabled do
			task.wait(0.1)
			pcall(function()
				local char = LP.Character; local root = char and char:FindFirstChild("HumanoidRootPart"); local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not root or not hum or hum.FloorMaterial ~= Enum.Material.Air or root.Position.Y < autoTPDownHeight then return end
				local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { char }; rp.FilterType = Enum.RaycastFilterType.Exclude
				local result = workspace:Raycast(root.Position, Vector3.new(0, -2000, 0), rp)
				local targetY = result and (result.Position.Y + hum.HipHeight + (root.Size.Y / 2)) or -7.00
				root.CFrame = CFrame.new(root.Position.X, targetY, root.Position.Z) * CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
				root.AssemblyLinearVelocity = Vector3.zero
			end)
		end
	end)
end

stopAutoTPDown = function()
	autoTPDownEnabled = false
	if autoTPDownConn then task.cancel(autoTPDownConn); autoTPDownConn = nil end
end

local _unwalkSavedAnimate = nil
startUnwalk = function()
	local c = LP.Character; if not c then return end
	local hum = c:FindFirstChildOfClass("Humanoid")
	if hum then for _, t in ipairs(hum:GetPlayingAnimationTracks()) do pcall(function() t:Stop() end) end end
	local anim = c:FindFirstChild("Animate")
	if anim then _unwalkSavedAnimate = anim:Clone(); anim:Destroy() end
end

stopUnwalk = function()
	local c = LP.Character
	if c and not c:FindFirstChild("Animate") then
		local src = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterCharacterScripts")
		local starterAnim = src and src:FindFirstChild("Animate")
		if starterAnim then starterAnim:Clone().Parent = c
		elseif _unwalkSavedAnimate then _unwalkSavedAnimate:Clone().Parent = c end
	end
	_unwalkSavedAnimate = nil
end

startAntiRagdoll = function()
	if Conns.antiRag then return end
	Conns.antiRag = RunService.Heartbeat:Connect(function()
		if not State.antiRagdollEnabled then return end
		local c = LP.Character; local hum2 = c and c:FindFirstChildOfClass("Humanoid"); local root = c and c:FindFirstChild("HumanoidRootPart")
		if not hum2 or not root or hum2.Health <= 0 then return end
		local st = hum2:GetState()
		if st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
			pcall(function() hum2:ChangeState(Enum.HumanoidStateType.GettingUp) end)
			pcall(function() workspace.CurrentCamera.CameraSubject = hum2 end)
			pcall(function() local PM = LP.PlayerScripts:FindFirstChild("PlayerModule"); local CM = PM and require(PM:FindFirstChild("ControlModule")); if CM then CM:Enable() end end)
			root.Velocity = Vector3.zero; root.RotVelocity = Vector3.zero
		end
		for _, obj in ipairs(c:GetDescendants()) do
			pcall(function() if obj:IsA("Motor6D") and obj.Enabled == false then obj.Enabled = true end end)
		end
	end)
end

stopAntiRagdoll = function()
	if Conns.antiRag then Conns.antiRag:Disconnect(); Conns.antiRag = nil end
end

local BAT_COUNTER_SLAP_LIST = { "Bat", "Slap", "Iron Slap", "Gold Slap", "Diamond Slap", "Emerald Slap", "Ruby Slap", "Dark Matter Slap", "Flame Slap", "Nuclear Slap", "Galaxy Slap", "Glitched Slap" }
local function findBatForCounter()
	local c = LP.Character; if not c then return nil end
	local bp = LP:FindFirstChildOfClass("Backpack")
	for _, name in ipairs(BAT_COUNTER_SLAP_LIST) do
		local t = c:FindFirstChild(name) or (bp and bp:FindFirstChild(name)); if t then return t end
	end
	for _, ch in ipairs(c:GetChildren()) do if ch:IsA("Tool") and ch.Name:lower():find("bat") then return ch end end
	if bp then for _, ch in ipairs(bp:GetChildren()) do if ch:IsA("Tool") and ch.Name:lower():find("bat") then return ch end end end
	return nil
end

startBatCounter = function()
	if Conns.batCounter then return end
	Conns.batCounter = RunService.Heartbeat:Connect(function()
		if not State.batCounterEnabled or State.batCounterDebounce then return end
		local char = LP.Character; local hum2 = char and char:FindFirstChildOfClass("Humanoid"); if not hum2 then return end
		local st = hum2:GetState()
		if st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
			State.batCounterDebounce = true
			task.spawn(function()
				local bat = findBatForCounter()
				if bat then
					if bat.Parent ~= char then pcall(function() hum2:EquipTool(bat) end); task.wait(0.05) end
					local remote = bat:FindFirstChildOfClass("RemoteEvent")
					if remote then pcall(function() remote:FireServer() end) else pcall(function() bat:Activate() end) end
				end
				task.wait(0.5); State.batCounterDebounce = false
			end)
		end
	end)
end

stopBatCounter = function()
	if Conns.batCounter then Conns.batCounter:Disconnect(); Conns.batCounter = nil end
	State.batCounterDebounce = false
end

local function findMedusa()
	local c = LP.Character; if not c then return nil end
	for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") then local n = t.Name:lower(); if n:find("medusa") or n:find("head") or n:find("stone") then return t end end end
	local bp = LP:FindFirstChild("Backpack")
	if bp then for _, t in ipairs(bp:GetChildren()) do if t:IsA("Tool") then local n = t.Name:lower(); if n:find("medusa") or n:find("head") or n:find("stone") then return t end end end end
	return nil
end

local function useMedusaCounter()
	if State.medusaDebounce or (tick() - State.medusaLastUsed) < MEDUSA_COOLDOWN then return end
	local c = LP.Character; if not c then return end; State.medusaDebounce = true
	local med = findMedusa(); if not med then State.medusaDebounce = false; return end
	if med.Parent ~= c then local hum2 = c:FindFirstChildOfClass("Humanoid"); if hum2 then hum2:EquipTool(med) end end
	pcall(function() med:Activate() end); State.medusaLastUsed = tick(); State.medusaDebounce = false
end

local function onAnchorChanged(part)
	return part:GetPropertyChangedSignal("Anchored"):Connect(function()
		if part.Anchored and part.Transparency == 1 then useMedusaCounter() end
	end)
end

setupMedusaCounter = function(char)
	for _, c2 in pairs(Conns.anchor) do pcall(function() c2:Disconnect() end) end; Conns.anchor = {}
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do if part:IsA("BasePart") then table.insert(Conns.anchor, onAnchorChanged(part)) end end
	table.insert(Conns.anchor, char.DescendantAdded:Connect(function(part) if part:IsA("BasePart") then table.insert(Conns.anchor, onAnchorChanged(part)) end end))
end

stopMedusaCounter = function()
	for _, c2 in pairs(Conns.anchor) do pcall(function() c2:Disconnect() end) end; Conns.anchor = {}
end

do
	local DS = {
		active = false, conn = nil, invisiblePart = nil, originalWalk = nil, lastWalkWritten = nil,
		lastSnapTime = 0, postSimLastT = 0, linearVelocity = nil, networkRefreshConn = nil, fflagLastApplyT = 0,
		LV_MAX_FORCE = 1.2e7, VEL_SMOOTH_HZ = 4.25, SNAP_MIN_INTERVAL = 0.14,
		DRIVE_MIN = 20, DRIVE_MAX = 29, REPORT_WALK_MIN_TOUCH = 38, REPORT_WALK_MAX_TOUCH = 56,
		REPORT_PER_DRIVE_TOUCH = 1.48, REPORT_PER_DRIVE_OFF_TOUCH = 3.2, BYPASS_STEAL_MIN = 40, BYPASS_STEAL_MAX = 51,
	}
	local DESYNC_FFLAGS = {
		S2PhysicsSenderRate = 15000, DFIntConnectionMTUSize = 1400, DFIntRakNetResendBufferArrayLength = 128,
		DFIntRakNetResendTimeoutMS = 300, DFIntNetworkLatencyTolerance = 1, DFIntNetworkPrediction = 1,
		FFlagRakNetDisableFlowControl = true, DFFlagRakNetDisableCongestionControl = true,
	}
	local function applyDesyncFFlags()
		if (tick() - DS.fflagLastApplyT) < 0.75 or type(setfflag) ~= "function" then return end
		DS.fflagLastApplyT = tick()
		for k, v in pairs(DESYNC_FFLAGS) do pcall(function() setfflag(tostring(k), tostring(v)) end) end
	end
	local function teardownDesyncPhys()
		if DS.conn then DS.conn:Disconnect(); DS.conn = nil end
		if DS.networkRefreshConn then DS.networkRefreshConn:Disconnect(); DS.networkRefreshConn = nil end
		pcall(function() if DS.invisiblePart then DS.invisiblePart:Destroy() end end)
		DS.invisiblePart = nil; DS.linearVelocity = nil; DS.originalWalk = nil; DS.lastWalkWritten = nil
	end
	local function setupDesyncCharacter(char)
		teardownDesyncPhys(); if not DS.active then return end
		local humanoid = char:WaitForChild("Humanoid", 15); local hrp2 = char:WaitForChild("HumanoidRootPart", 15)
		if not humanoid or not hrp2 then return end
		DS.originalWalk = humanoid.WalkSpeed
		DS.invisiblePart = Instance.new("Part")
		DS.invisiblePart.Name = "KingHub_DesyncFollower"; DS.invisiblePart.Size = Vector3.new(2, 1, 2)
		DS.invisiblePart.Transparency = 1; DS.invisiblePart.CanCollide = false; DS.invisiblePart.Massless = true; DS.invisiblePart.Parent = char
		local att = Instance.new("Attachment", DS.invisiblePart)
		local lv = Instance.new("LinearVelocity", DS.invisiblePart)
		lv.Attachment0 = att; lv.RelativeTo = Enum.ActivationRelativeTo.World; lv.MaxForce = DS.LV_MAX_FORCE; lv.VectorVelocity = Vector3.zero
		DS.linearVelocity = lv
		local wc = Instance.new("WeldConstraint", DS.invisiblePart); wc.Part0 = hrp2; wc.Part1 = DS.invisiblePart
		DS.postSimLastT = os.clock()
		DS.conn = (RunService.PostSimulation or RunService.Heartbeat):Connect(function()
			if not DS.active or not DS.invisiblePart or not DS.invisiblePart.Parent then return end
			local now = os.clock(); local dt = math.clamp(now - DS.postSimLastT, 1/240, 1/25); DS.postSimLastT = now
			local blend = math.clamp(dt * DS.VEL_SMOOTH_HZ, 0.08, 0.5)
			local mv = humanoid.MoveDirection
			local driveS = State.isStealing and 45 or 25
			local tvx = mv.Magnitude > 0.02 and mv.Unit.X * driveS or 0
			local tvz = mv.Magnitude > 0.02 and mv.Unit.Z * driveS or 0
			local cur = DS.invisiblePart.AssemblyLinearVelocity
			lv.VectorVelocity = Vector3.new(cur.X + (tvx - cur.X) * blend, cur.Y, cur.Z + (tvz - cur.Z) * blend)
		end)
		applyDesyncFFlags()
	end
	stopDesyncSession = function()
		DS.active = false; State.desyncEnabled = false; teardownDesyncPhys()
		if setDesync then setDesync(false) end
	end
	startDesyncSession = function()
		if DS.active 		if DS.active then return end
		DS.active = true; State.desyncEnabled = true; applyDesyncFFlags()
		if setDesync then setDesync(true) end
		pcall(function() LP:LoadCharacter() end)
		task.delay(0.5, function() if DS.active and LP.Character then setupDesyncCharacter(LP.Character) end end)
	end
	LP.CharacterAdded:Connect(function(char) if DS.active then task.defer(function() setupDesyncCharacter(char) end) end end)
end

-- Auto Grab + Barra de Progresso
progressFill, progressPct, progressRadLbl = nil, nil, nil
local function resetProgressBar()
	if progressPct then progressPct.Text = "0%" end
	if progressFill then progressFill.Size = UDim2.new(0, 0, 1, 0) end
end

local function isMyPlotByName(pn)
	local ct = tick()
	if Steal.plotCache[pn] and (ct - (Steal.plotCacheTime[pn] or 0)) < PLOT_CACHE_DURATION then return Steal.plotCache[pn] end
	local plots = workspace:FindFirstChild("Plots"); local plot = plots and plots:FindFirstChild(pn)
	local sign = plot and plot:FindFirstChild("PlotSign"); local yb = sign and sign:FindFirstChild("YourBase")
	local res = (yb and yb:IsA("BillboardGui") and yb.Enabled == true) or false
	Steal.plotCache[pn] = res; Steal.plotCacheTime[pn] = ct
	return res
end

local function findNearestPrompt()
	local c = LP.Character; local root = c and c:FindFirstChild("HumanoidRootPart"); if not root then return nil end
	local ct = tick()
	if ct - Steal.promptCacheTime < PROMPT_CACHE_REFRESH and #Steal.cachedPrompts > 0 then
		local np, nd = nil, math.huge
		for _, d in ipairs(Steal.cachedPrompts) do
			if d.spawn and d.prompt and d.prompt.Parent then
				local dist = (d.spawn.Position - root.Position).Magnitude
				if dist <= Steal.StealRadius and dist < nd then np = d.prompt; nd = dist end
			end
		end
		if np then return np end
	end
	Steal.cachedPrompts = {}; Steal.promptCacheTime = ct
	local plots = workspace:FindFirstChild("Plots"); if not plots then return nil end
	local np, nd = nil, math.huge
	for _, plot in ipairs(plots:GetChildren()) do
		if isMyPlotByName(plot.Name) then continue end
		local pods = plot:FindFirstChild("AnimalPodiums"); if not pods then continue end
		for _, pod in ipairs(pods:GetChildren()) do
			pcall(function()
				local sp = pod:FindFirstChild("Base") and pod.Base:FindFirstChild("Spawn")
				local att = sp and sp:FindFirstChild("PromptAttachment")
				if att then
					for _, child in ipairs(att:GetChildren()) do
						if child:IsA("ProximityPrompt") then
							local dist = (sp.Position - root.Position).Magnitude
							table.insert(Steal.cachedPrompts, { prompt = child, spawn = sp })
							if dist <= Steal.StealRadius and dist < nd then np = child; nd = dist end
							break
						end
					end
				end
			end)
		end
	end
	return np
end

local function executeSteal(prompt)
	local ct = tick()
	if (ct - State.lastStealTick) < STEAL_COOLDOWN or State.isStealing then return end
	if not Steal.Data[prompt] then
		Steal.Data[prompt] = { hold = {}, trigger = {}, ready = true }
		pcall(function()
			if getconnections then
				for _, c2 in ipairs(getconnections(prompt.PromptButtonHoldBegan)) do if c2.Function then table.insert(Steal.Data[prompt].hold, c2.Function) end end
				for _, c2 in ipairs(getconnections(prompt.Triggered)) do if c2.Function then table.insert(Steal.Data[prompt].trigger, c2.Function) end end
			else Steal.Data[prompt].useFallback = true end
		end)
	end
	local data = Steal.Data[prompt]; if not data.ready then return end
	data.ready = false; State.isStealing = true; State.stealStartTime = ct; State.lastStealTick = ct
	if Conns.progress then Conns.progress:Disconnect() end
	Conns.progress = RunService.Heartbeat:Connect(function()
		if not State.isStealing then Conns.progress:Disconnect(); return end
		local prog = math.clamp((tick() - State.stealStartTime) / Steal.StealDuration, 0, 1)
		if progressFill then progressFill.Size = UDim2.new(prog, 0, 1, 0) end
		if progressPct then progressPct.Text = math.floor(prog * 100) .. "%" end
	end)
	task.spawn(function()
		local ok = false
		pcall(function()
			if not data.useFallback and (#data.hold > 0 or #data.trigger > 0) then
				for _, fn in ipairs(data.hold) do task.spawn(fn) end
				task.wait(Steal.StealDuration)
				for _, fn in ipairs(data.trigger) do task.spawn(fn) end
				ok = true
			end
		end)
		if not ok and fireproximityprompt then pcall(function() fireproximityprompt(prompt); ok = true end) end
		if not ok then pcall(function() prompt:InputHoldBegin(); task.wait(Steal.StealDuration); prompt:InputHoldEnd() end) end
		task.wait(Steal.StealDuration * 0.3)
		if Conns.progress then Conns.progress:Disconnect() end
		resetProgressBar(); task.wait(0.05); data.ready = true; State.isStealing = false
	end)
end

startAutoSteal = function()
	if Conns.autoSteal then return end
	Conns.autoSteal = RunService.Heartbeat:Connect(function()
		if not Steal.AutoStealEnabled or State.isStealing then return end
		local p = findNearestPrompt(); if p then executeSteal(p) end
	end)
end

stopAutoSteal = function()
	if Conns.autoSteal then Conns.autoSteal:Disconnect(); Conns.autoSteal = nil end
	State.isStealing = false; State.lastStealTick = 0; Steal.plotCache = {}; Steal.plotCacheTime = {}; Steal.cachedPrompts = {}; resetProgressBar()
  end
  -- ============================================================
--  KING HUB (Envy + Candy) — PARTE 3/5: GUI PRINCIPAL & ABAS
-- ============================================================
local function makeDraggable(frame)
	local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
	frame.InputBegan:Connect(function(inp)
		if uiLocked then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true; dragStart = inp.Position; startPos = frame.Position
			inp.Changed:Connect(function() if inp.UserInputState == Enum.UserInputState.End then dragging = false end end)
		end
	end)
	frame.InputChanged:Connect(function(inp)
		if uiLocked then dragging = false; return end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then dragInput = inp end
	end)
	UIS.InputChanged:Connect(function(inp)
		if uiLocked then dragging = false; return end
		if inp == dragInput and dragging then
			local d = inp.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

gui = Instance.new("ScreenGui")
gui.Name = "KingHubGUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.IgnoreGuiInset = true
if not pcall(function() gui.Parent = CoreGui end) then
	gui.Parent = LP:WaitForChild("PlayerGui")
end

local BG         = Color3.fromRGB(0, 0, 0)
local SIDEBAR_BG = Color3.fromRGB(5, 5, 8)
local CARD_BG    = Color3.fromRGB(14, 14, 20)
local CARD_HOV   = Color3.fromRGB(24, 24, 34)
local BORDER     = Color3.fromRGB(36, 40, 52)
local BORDER2    = Color3.fromRGB(0, 180, 255)
local CANDY_PINK = Color3.fromRGB(255, 92, 181)
local CANDY_ICE  = Color3.fromRGB(0, 180, 255)
local WHITE      = Color3.fromRGB(255, 255, 255)
local DIM        = Color3.fromRGB(168, 174, 190)
local DIM2       = Color3.fromRGB(70, 72, 84)
local KB_BG      = Color3.fromRGB(12, 12, 18)
local INPUT_BG   = Color3.fromRGB(12, 12, 18)

local W, H, SW = 540, 500, 102
local PW = 165
local CORNER = 14

main = Instance.new("Frame", gui)
main.Name = "Main"
main.Size = UDim2.new(0, W, 0, H)
main.Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Active = true
main.ClipsDescendants = true
Instance.new("UICorner", main).CornerRadius = UDim.new(0, CORNER)
local mainStroke = Instance.new("UIStroke", main)
mainStroke.Color = CANDY_ICE; mainStroke.Thickness = 1.4; mainStroke.Transparency = 0.25
makeDraggable(main)

mainUIScale = Instance.new("UIScale", main)
mainUIScale.Scale = uiScaleValue / 100

local topbar = Instance.new("Frame", main)
topbar.Size = UDim2.new(1, 0, 0, 48)
topbar.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
topbar.BorderSizePixel = 0; topbar.ZIndex = 10
Instance.new("UICorner", topbar).CornerRadius = UDim.new(0, CORNER)

local topDiv = Instance.new("Frame", topbar)
topDiv.Size = UDim2.new(1, 0, 0, 1); topDiv.Position = UDim2.new(0, 0, 1, -1)
topDiv.BackgroundColor3 = CANDY_PINK; topDiv.BorderSizePixel = 0; topDiv.ZIndex = 11

local titleLbl = Instance.new("TextLabel", topbar)
titleLbl.Size = UDim2.new(0, 160, 1, 0); titleLbl.Position = UDim2.new(0, 16, 0, 0)
titleLbl.BackgroundTransparency = 1; titleLbl.Text = KING_BRAND:upper()
titleLbl.TextColor3 = WHITE; titleLbl.Font = Enum.Font.GothamBlack; titleLbl.TextSize = 15
titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.ZIndex = 12

local verLbl = Instance.new("TextLabel", topbar)
verLbl.Size = UDim2.new(0, 220, 1, 0); verLbl.Position = UDim2.new(0, 126, 0, 0)
verLbl.BackgroundTransparency = 1; verLbl.Text = KING_SUB
verLbl.TextColor3 = CANDY_ICE; verLbl.Font = Enum.Font.GothamBold; verLbl.TextSize = 10
verLbl.TextXAlignment = Enum.TextXAlignment.Left; verLbl.ZIndex = 12

minBtn = Instance.new("TextButton", topbar)
minBtn.Size = UDim2.new(0, 30, 0, 30); minBtn.Position = UDim2.new(1, -42, 0.5, -15)
minBtn.BackgroundColor3 = CARD_BG; minBtn.BorderSizePixel = 0
minBtn.Text = "–"; minBtn.TextColor3 = CANDY_PINK; minBtn.Font = Enum.Font.GothamBlack; minBtn.TextSize = 18; minBtn.ZIndex = 13
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 7)
Instance.new("UIStroke", minBtn).Color = BORDER

local portrait = Instance.new("Frame", main)
portrait.Size = UDim2.new(0, PW, 1, -48); portrait.Position = UDim2.new(0, 0, 0, 48)
portrait.BackgroundColor3 = Color3.fromRGB(6, 6, 10); portrait.BorderSizePixel = 0; portrait.ClipsDescendants = true; portrait.ZIndex = 3

local portImg = Instance.new("ImageLabel", portrait)
portImg.Size = UDim2.new(1, 0, 1, 0); portImg.BackgroundTransparency = 1
portImg.Image = "rbxassetid://105044056375613"; portImg.ScaleType = Enum.ScaleType.Crop; portImg.ZIndex = 3

local nameTag = Instance.new("TextLabel", portrait)
nameTag.Size = UDim2.new(1, -10, 0, 24); nameTag.Position = UDim2.new(0, 10, 1, -56)
nameTag.BackgroundTransparency = 1; nameTag.Text = KING_BRAND:upper()
nameTag.TextColor3 = WHITE; nameTag.Font = Enum.Font.GothamBlack; nameTag.TextSize = 14
nameTag.TextXAlignment = Enum.TextXAlignment.Left; nameTag.ZIndex = 6

local nameLine = Instance.new("Frame", portrait)
nameLine.Size = UDim2.new(0.75, 0, 0, 2); nameLine.Position = UDim2.new(0, 10, 1, -32)
nameLine.BackgroundColor3 = CANDY_PINK; nameLine.BorderSizePixel = 0; nameLine.ZIndex = 6

local byTag = Instance.new("TextLabel", portrait)
byTag.Size = UDim2.new(1, -10, 0, 16); byTag.Position = UDim2.new(0, 10, 1, -28)
byTag.BackgroundTransparency = 1; byTag.Text = "Candy + Envy Edition"; byTag.TextColor3 = CANDY_ICE
byTag.Font = Enum.Font.GothamBold; byTag.TextSize = 10; byTag.TextXAlignment = Enum.TextXAlignment.Left; byTag.ZIndex = 6

local sidebar = Instance.new("Frame", main)
sidebar.Size = UDim2.new(0, SW, 1, -48); sidebar.Position = UDim2.new(0, PW + 1, 0, 48)
sidebar.BackgroundColor3 = SIDEBAR_BG; sidebar.BorderSizePixel = 0; sidebar.ZIndex = 5

local content = Instance.new("Frame", main)
content.Name = "ContentArea"
content.Size = UDim2.new(1, -(PW + 1 + SW + 1), 1, -48)
content.Position = UDim2.new(0, PW + 1 + SW + 1, 0, 48)
content.BackgroundColor3 = BG; content.BorderSizePixel = 0; content.ClipsDescendants = true; content.ZIndex = 2

mini = Instance.new("TextButton", gui)
mini.Name = "KingMini"; mini.Size = UDim2.new(0, 170, 0, 36); mini.Position = UDim2.new(0, 30, 0, 40)
mini.BackgroundColor3 = Color3.fromRGB(10, 10, 16); mini.BorderSizePixel = 0
mini.Text = KING_BRAND:upper(); mini.TextColor3 = WHITE; mini.Font = Enum.Font.GothamBlack; mini.TextSize = 13; mini.ZIndex = 20; mini.Visible = false
Instance.new("UICorner", mini).CornerRadius = UDim.new(0, 10)
local miniStroke = Instance.new("UIStroke", mini); miniStroke.Color = CANDY_PINK; miniStroke.Thickness = 1.4
makeDraggable(mini)

local function showGui() main.Visible = true; mini.Visible = false; State.guiVisible = true end
local function hideGui() main.Visible = false; mini.Visible = true; State.guiVisible = false end
minBtn.MouseButton1Click:Connect(hideGui)
mini.MouseButton1Click:Connect(showGui)

tabs = {}; tabPages = {}; activeTabName = nil; pageLOs = {}
tabDefs = {
	{ name = "Speed" },
	{ name = "Bat Aimbot" },
	{ name = "Mechanics" },
	{ name = "Movement" },
	{ name = "Performance" },
	{ name = "Settings" },
}

local tabListFrame = Instance.new("Frame", sidebar)
tabListFrame.Size = UDim2.new(1, 0, 1, 0); tabListFrame.BackgroundTransparency = 1; tabListFrame.ZIndex = 6
local tabLL = Instance.new("UIListLayout", tabListFrame); tabLL.SortOrder = Enum.SortOrder.LayoutOrder; tabLL.Padding = UDim.new(0, 4)
local tabPad = Instance.new("UIPadding", tabListFrame); tabPad.PaddingTop = UDim.new(0, 10); tabPad.PaddingLeft = UDim.new(0, 6); tabPad.PaddingRight = UDim.new(0, 6)

switchTab = function(name)
	activeTabName = name
	for _, td in ipairs(tabDefs) do
		local t = tabs[td.name]; local isA = (td.name == name)
		TweenService:Create(t.frame, TweenInfo.new(0.14), { BackgroundColor3 = isA and CANDY_PINK or Color3.fromRGB(16, 16, 22) }):Play()
		TweenService:Create(t.lbl, TweenInfo.new(0.14), { TextColor3 = isA and BG or WHITE }):Play()
		tabPages[td.name].Visible = isA
	end
end

for i, td in ipairs(tabDefs) do
	local btn = Instance.new("TextButton", tabListFrame)
	btn.Size = UDim2.new(1, 0, 0, 38); btn.BackgroundColor3 = Color3.fromRGB(16, 16, 22); btn.BorderSizePixel = 0; btn.Text = ""; btn.LayoutOrder = i; btn.ZIndex = 7
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	local lbl = Instance.new("TextLabel", btn)
	lbl.Size = UDim2.new(1, 0, 1, 0); lbl.BackgroundTransparency = 1; lbl.Text = td.name
	lbl.TextColor3 = WHITE; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 10; lbl.TextWrapped = true; lbl.ZIndex = 9
	tabs[td.name] = { frame = btn, lbl = lbl }

	local page = Instance.new("ScrollingFrame", content)
	page.Size = UDim2.new(1, 0, 1, 0); page.BackgroundColor3 = BG; page.BorderSizePixel = 0
	page.ScrollBarThickness = 3; page.ScrollBarImageColor3 = CANDY_ICE
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y; page.CanvasSize = UDim2.new(0, 0, 0, 0); page.Visible = false; page.ZIndex = 3
	local pll = Instance.new("UIListLayout", page); pll.SortOrder = Enum.SortOrder.LayoutOrder; pll.Padding = UDim.new(0, 6)
	local pp = Instance.new("UIPadding", page); pp.PaddingLeft = UDim.new(0, 10); pp.PaddingRight = UDim.new(0, 10); pp.PaddingTop = UDim.new(0, 10); pp.PaddingBottom = UDim.new(0, 12)
	tabPages[td.name] = page; pageLOs[td.name] = 0
	btn.Activated:Connect(function() switchTab(td.name) end)
end

lo = function(tabName) pageLOs[tabName] = pageLOs[tabName] + 1; return pageLOs[tabName] end
pg = function(tabName) return tabPages[tabName] end

makeSecHeader = function(tabName, text)
	local f = Instance.new("Frame", pg(tabName)); f.Size = UDim2.new(1, 0, 0, 20); f.BackgroundTransparency = 1; f.LayoutOrder = lo(tabName); f.ZIndex = 4
	local t = Instance.new("TextLabel", f); t.Size = UDim2.new(1, 0, 1, 0); t.BackgroundTransparency = 1; t.Text = text:upper()
	t.TextColor3 = CANDY_ICE; t.Font = Enum.Font.GothamBlack; t.TextSize = 10; t.TextXAlignment = Enum.TextXAlignment.Left; t.ZIndex = 5
	local line = Instance.new("Frame", f); line.Size = UDim2.new(1, 0, 0, 1); line.Position = UDim2.new(0, 0, 1, -1); line.BackgroundColor3 = BORDER; line.BorderSizePixel = 0
end

baseCard = function(tabName, h2)
	local c = Instance.new("Frame", pg(tabName)); c.Size = UDim2.new(1, 0, 0, h2 or 42); c.BackgroundColor3 = CARD_BG; c.BorderSizePixel = 0; c.LayoutOrder = lo(tabName); c.ZIndex = 4
	Instance.new("UICorner", c).CornerRadius = UDim.new(0, 9)
	Instance.new("UIStroke", c).Color = BORDER
	return c
end

cLabel = function(p, text, x, w, sz, col, font, xa)
	local l = Instance.new("TextLabel", p); l.Size = UDim2.new(0, w or 150, 1, 0); l.Position = UDim2.new(0, x or 12, 0, 0)
	l.BackgroundTransparency = 1; l.Text = text; l.TextColor3 = col or WHITE; l.Font = font or Enum.Font.GothamBold; l.TextSize = sz or 12
	l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.ZIndex = 10
	return l
end

makePillToggle = function(parent, defOn, onToggle)
	local PW2, PH2 = 44, 22
	local pbg = Instance.new("Frame", parent); pbg.Size = UDim2.new(0, PW2, 0, PH2); pbg.Position = UDim2.new(1, -(PW2 + 12), 0.5, -PH2 / 2)
	pbg.BackgroundColor3 = defOn and CANDY_ICE or Color3.fromRGB(22, 22, 30); pbg.BorderSizePixel = 0; pbg.ZIndex = 8
	Instance.new("UICorner", pbg).CornerRadius = UDim.new(1, 0)
	local dot = Instance.new("Frame", pbg); dot.Size = UDim2.new(0, 16, 0, 16)
	dot.Position = defOn and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
	dot.BackgroundColor3 = defOn and BG or DIM; dot.BorderSizePixel = 0; dot.ZIndex = 9
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	local isOn = defOn or false
	local function setV(on)
		isOn = on
		TweenService:Create(pbg, TweenInfo.new(0.16), { BackgroundColor3 = on and CANDY_ICE or Color3.fromRGB(22, 22, 30) }):Play()
		TweenService:Create(dot, TweenInfo.new(0.16), { Position = on and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8), BackgroundColor3 = on and BG or DIM }):Play()
	end
	local clk = Instance.new("TextButton", parent); clk.Size = UDim2.new(1, 0, 1, 0); clk.BackgroundTransparency = 1; clk.Text = ""; clk.ZIndex = 6
	clk.MouseButton1Click:Connect(function()
		if _anyKeyListening then return end
		isOn = not isOn; setV(isOn); if onToggle then pcall(onToggle, isOn) end
	end)
	return setV
end

makeKB = function(parent, kbEntry, onChange)
	local b = Instance.new("TextButton", parent); b.Size = UDim2.new(0, 48, 0, 24); b.BackgroundColor3 = KB_BG; b.BorderSizePixel = 0
	local function disp()
		if kbEntry.gp then return "GP:" .. kbEntry.gp.Name elseif kbEntry.kb then return kbEntry.kb.Name else return "None" end
	end
	b.Text = disp(); b.TextColor3 = CANDY_PINK; b.Font = Enum.Font.GothamBold; b.TextSize = 9; b.ZIndex = 11
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	local bs = Instance.new("UIStroke", b); bs.Color = BORDER2; bs.Thickness = 1
	local li, lc, pv = false, nil, b.Text
	b.MouseButton1Click:Connect(function()
		if li then li = false; _anyKeyListening = false; if lc then lc:Disconnect() end; b.Text = pv; return end
		pv = b.Text; li = true; _anyKeyListening = true; b.Text = "..."
		lc = UIS.InputBegan:Connect(function(inp)
			if not li then return end
			if inp.UserInputType == Enum.UserInputType.Keyboard then
				kbEntry.kb = inp.KeyCode; kbEntry.gp = nil; b.Text = inp.KeyCode.Name
			elseif inp.UserInputType == Enum.UserInputType.Gamepad1 then
				kbEntry.gp = inp.KeyCode; kbEntry.kb = nil; b.Text = "GP:" .. inp.KeyCode.Name
			else return end
			li = false; _anyKeyListening = false; if lc then lc:Disconnect() end
			if onChange then onChange(inp.KeyCode) end
		end)
	end)
	return b
end

rowToggle = function(tabName, label, defOn, onToggle)
	local c = baseCard(tabName, 42)
	cLabel(c, label, 12, 170, 12, WHITE, Enum.Font.GothamBold)
	return makePillToggle(c, defOn, onToggle)
end

rowToggleKB = function(tabName, label, kbEntry, defOn, onToggle, onKeyChange)
	local c = baseCard(tabName, 42)
	cLabel(c, label, 12, 130, 12, WHITE, Enum.Font.GothamBold)
	local kb = makeKB(c, kbEntry, onKeyChange)
	kb.Position = UDim2.new(1, -(48 + 12 + 44 + 8), 0.5, -12)
	return makePillToggle(c, defOn, onToggle), kb
end

rowKBOnly = function(tabName, label, kbEntry, onKeyChange)
	local c = baseCard(tabName, 42)
	cLabel(c, label, 12, 160, 12, WHITE, Enum.Font.GothamBold)
	local kb = makeKB(c, kbEntry, onKeyChange)
	kb.Position = UDim2.new(1, -(48 + 12), 0.5, -12)
	return kb
end

rowInput = function(tabName, label, default, onChange)
	local c = baseCard(tabName, 42)
	cLabel(c, label, 12, 140, 12, WHITE, Enum.Font.GothamBold)
	local box = Instance.new("TextBox", c); box.Size = UDim2.new(0, 70, 0, 26); box.Position = UDim2.new(1, -82, 0.5, -13)
	box.BackgroundColor3 = INPUT_BG; box.BorderSizePixel = 0; box.Text = tostring(default); box.TextColor3 = WHITE
	box.Font = Enum.Font.GothamBold; box.TextSize = 12; box.ClearTextOnFocus = false; box.ZIndex = 11
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", box).Color = BORDER2
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n and onChange then onChange(n) else box.Text = tostring(default) end
	end)
	return box
end

rowActionBtn = function(tabName, label, onClick)
	local b = Instance.new("TextButton", pg(tabName)); b.Size = UDim2.new(1, 0, 0, 40); b.BackgroundColor3 = CANDY_PINK; b.BorderSizePixel = 0
	b.Text = label; b.TextColor3 = BG; b.Font = Enum.Font.GothamBlack; b.TextSize = 12; b.LayoutOrder = lo(tabName); b.ZIndex = 5
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	b.MouseButton1Click:Connect(function() if onClick then pcall(onClick) end end)
	return b
end

local pbFrame = Instance.new("Frame", gui)
pbFrame.Size = UDim2.new(0, 300, 0, 44); pbFrame.Position = UDim2.new(0.5, -150, 1, -64)
pbFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 16); pbFrame.BorderSizePixel = 0; pbFrame.Active = true
Instance.new("UICorner", pbFrame).CornerRadius = UDim.new(0, 12)
local pbs = Instance.new("UIStroke", pbFrame); pbs.Color = CANDY_ICE; pbs.Thickness = 1.4
makeDraggable(pbFrame)

progressPct = Instance.new("TextLabel", pbFrame)
progressPct.Size = UDim2.new(0.55, -14, 0, 20); progressPct.Position = UDim2.new(0, 14, 0, 5)
progressPct.BackgroundTransparency = 1; progressPct.Text = "0%"; progressPct.TextColor3 = WHITE
progressPct.Font = Enum.Font.GothamBlack; progressPct.TextSize = 12; progressPct.TextXAlignment = Enum.TextXAlignment.Left; progressPct.ZIndex = 5

progressRadLbl = Instance.new("TextLabel", pbFrame)
progressRadLbl.Size = UDim2.new(0.45, -14, 0, 20); progressRadLbl.Position = UDim2.new(0.55, 0, 0, 5)
progressRadLbl.BackgroundTransparency = 1; progressRadLbl.Text = "Radius: " .. Steal.StealRadius; progressRadLbl.TextColor3 = CANDY_ICE
progressRadLbl.Font = Enum.Font.GothamBlack; progressRadLbl.TextSize = 12; progressRadLbl.TextXAlignment = Enum.TextXAlignment.Right; progressRadLbl.ZIndex = 5

local pbBg = Instance.new("Frame", pbFrame)
pbBg.Size = UDim2.new(1, -28, 0, 9); pbBg.Position = UDim2.new(0, 14, 1, -14)
pbBg.BackgroundColor3 = Color3.fromRGB(20, 20, 28); pbBg.BorderSizePixel = 0
Instance.new("UICorner", pbBg).CornerRadius = UDim.new(1, 0)
progressFill = Instance.new("Frame", pbBg)
progressFill.Size = UDim2.new(0, 0, 1, 0); progressFill.BackgroundColor3 = CANDY_PINK; progressFill.BorderSizePixel = 0
Instance.new("UICorner", progressFill).CornerRadius = UDim.new(1, 0)
  -- ============================================================
--  KING HUB (Envy + Candy) — PARTE 4/5: ABAS, MOBILE & VISUAIS
-- ============================================================
makeSecHeader("Speed", "Speed Configuration")
normalBox  = rowInput("Speed", "Normal Speed", NS, function(v) if v > 0 and v <= 500 then NS = v end end)
carryBox   = rowInput("Speed", "Carry Speed", CS, function(v) if v > 0 and v <= 500 then CS = v end end)
laggerBox  = rowInput("Speed", "Lagger Speed", LS, function(v) if v > 0 and v <= 500 then LS = v end end)
laggerBox2 = rowInput("Speed", "Lagger Carry Speed", LS2, function(v) if v > 0 and v <= 500 then LS2 = v end end)

do
	local c = baseCard("Speed", 42)
	cLabel(c, "Mode", 12, 80, 12, WHITE, Enum.Font.GothamBold)
	modeValLbl = cLabel(c, "Normal", 92, 95, 11, CANDY_ICE, Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
	local kb = makeKB(c, KB.Speed); kb.Position = UDim2.new(1, -(48 + 12), 0.5, -12)
	local clk = Instance.new("TextButton", c); clk.Size = UDim2.new(0.65, 0, 1, 0); clk.BackgroundTransparency = 1; clk.Text = ""; clk.ZIndex = 6
	clk.Activated:Connect(function()
		if _anyKeyListening then return end
		State.speedToggled = not State.speedToggled
		if State.speedToggled then State.laggerToggled = false; laggerPhase = 0 end
		modeValLbl.Text = State.laggerToggled and "Lagger" or (State.speedToggled and "Carry" or "Normal")
	end)
end

do
	local c = baseCard("Speed", 42)
	cLabel(c, "Lagger Mode", 12, 130, 12, WHITE, Enum.Font.GothamBold)
	local kb = makeKB(c, KB.Lagger); kb.Position = UDim2.new(1, -(48 + 12), 0.5, -12)
	local clk = Instance.new("TextButton", c); clk.Size = UDim2.new(0.65, 0, 1, 0); clk.BackgroundTransparency = 1; clk.Text = ""; clk.ZIndex = 6
	clk.Activated:Connect(function()
		if _anyKeyListening then return end
		State.laggerToggled = not State.laggerToggled; laggerPhase = State.laggerToggled and 1 or 0
		if State.laggerToggled then State.speedToggled = false end
		modeValLbl.Text = State.laggerToggled and "Lagger" or "Normal"
	end)
end

makeSecHeader("Bat Aimbot", "Bat Combat")
do
	local sv
	sv, _ = rowToggleKB("Bat Aimbot", "Auto Bat", KB.AutoBat, false, function(on)
		State.autoBatToggled = on
		if on then startBatAimbot() else stopBatAimbot() end
	end)
	autoBatSetVisual = sv; setAutoBat = sv
end

makeSecHeader("Mechanics", "Game Mechanics")
setAutoGrab = rowToggle("Mechanics", "Auto Grab", false, function(on)
	Steal.AutoStealEnabled = on
	if on then pcall(startAutoSteal) else stopAutoSteal() end
end)
rowInput("Mechanics", "Grab Radius", Steal.StealRadius, function(v)
	if v >= 5 and v <= 300 then
		Steal.StealRadius = math.floor(v)
		progressRadLbl.Text = "Radius: " .. Steal.StealRadius
		Steal.cachedPrompts = {}; Steal.promptCacheTime = 0
	end
end)
setInfJump       = rowToggle("Mechanics", "Infinite Jump", false, function(on) State.infJumpEnabled = on end)
setAntiRag       = rowToggle("Mechanics", "Anti Ragdoll", false, function(on) State.antiRagdollEnabled = on; if on then startAntiRagdoll() else stopAntiRagdoll() end end)
setUnwalkToggle  = rowToggle("Mechanics", "Unwalk", false, function(on) State.unwalkEnabled = on; if on then startUnwalk() else stopUnwalk() end end)
setMedusaCounter = rowToggle("Mechanics", "Medusa Counter", false, function(on) State.medusaCounterEnabled = on; if on then setupMedusaCounter(LP.Character) else stopMedusaCounter() end end)
setBatCounter    = rowToggle("Mechanics", "Bat Counter", false, function(on) State.batCounterEnabled = on; if on then startBatCounter() else stopBatCounter() end end)
setDesync        = rowToggle("Mechanics", "Desync", false, function(on) if on then startDesyncSession() else stopDesyncSession() end end)

makeSecHeader("Movement", "Movement & Teleport")
do
	local sv
	sv, _ = rowToggleKB("Movement", "Auto Left", KB.AutoLeft, false, function(on)
		State.autoLeftEnabled = on
		if on then startAutoLeft() else stopAutoLeft() end
		if autoLeftSetVisual then autoLeftSetVisual(State.autoLeftEnabled) end
	end)
	autoLeftSetVisual = sv
end
do
	local sv
	sv, _ = rowToggleKB("Movement", "Auto Right", KB.AutoRight, false, function(on)
		State.autoRightEnabled = on
		if on then startAutoRight() else stopAutoRight() end
		if autoRightSetVisual then autoRightSetVisual(State.autoRightEnabled) end
	end)
	autoRightSetVisual = sv
end
rowKBOnly("Movement", "Drop", KB.Drop)
rowKBOnly("Movement", "TP Down", KB.TPDown)
setAutoTPDownVisual = rowToggle("Movement", "Auto TP Down", false, function(on)
	autoTPDownEnabled = on
	if on then startAutoTPDown() else stopAutoTPDown() end
end)
rowInput("Movement", "TP Down Height", autoTPDownHeight, function(v) autoTPDownHeight = math.clamp(v, 0, 500) end)

makeSecHeader("Performance", "FPS & Visuals")
local stretchConn = nil
setStretchRez = function(on)
	State.stretchRezEnabled = on
	workspace.CurrentCamera.FieldOfView = on and 120 or 70
	if stretchConn then stretchConn:Disconnect(); stretchConn = nil end
	if on then
		stretchConn = RunService.RenderStepped:Connect(function()
			if not State.stretchRezEnabled then stretchConn:Disconnect(); stretchConn = nil; return end
			workspace.CurrentCamera.FieldOfView = 120
		end)
	end
end
rowToggle("Performance", "Stretch Rez", false, setStretchRez)

setRemoveAccessories = function(on)
	State.removeAccessoriesEnabled = on
	if not on then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			for _, obj in ipairs(p.Character:GetDescendants()) do
				if obj:IsA("Accessory") or obj:IsA("Hat") then pcall(function() obj:Destroy() end) end
			end
		end
	end
end
rowToggle("Performance", "Remove Accessories", false, setRemoveAccessories)

local _defBright, _defClock, _defAmb = Lighting.Brightness, Lighting.ClockTime, Lighting.OutdoorAmbient
setDarkMode = function(on)
	State.darkModeEnabled = on
	if on then
		local sky = Lighting:FindFirstChild("KingGalaxySky") or Instance.new("Sky")
		sky.Name = "KingGalaxySky"
		sky.SkyboxBk = "rbxassetid://159454299"; sky.SkyboxDn = "rbxassetid://159454296"; sky.SkyboxFt = "rbxassetid://159454293"
		sky.SkyboxLf = "rbxassetid://159454286"; sky.SkyboxRt = "rbxassetid://159454289"; sky.SkyboxUp = "rbxassetid://159454291"
		sky.Parent = Lighting
		Lighting.Brightness = 0; Lighting.ClockTime = 0; Lighting.ExposureCompensation = -2; Lighting.OutdoorAmbient = Color3.new(0, 0, 0)
	else
		local sky = Lighting:FindFirstChild("KingGalaxySky"); if sky then sky:Destroy() end
		Lighting.Brightness = _defBright; Lighting.ClockTime = _defClock; Lighting.ExposureCompensation = 0; Lighting.OutdoorAmbient = _defAmb
	end
end
rowToggle("Performance", "Dark Mode", false, setDarkMode)

setAntiLag = function(on)
	State.antiLagEnabled = on
	if not on then return end
	Lighting.GlobalShadows = false; Lighting.FogEnd = 9e9; Lighting.Brightness = 1
	for _, v in ipairs(workspace:GetDescendants()) do
		if v:IsA("ParticleEmitter") then v.Enabled = false
		elseif v:IsA("Decal") then v.Transparency = 1
		elseif v:IsA("BasePart") then v.Material = Enum.Material.Plastic; v.Reflectance = 0; v.CastShadow = false end
	end
end
rowToggle("Performance", "Anti Lag", false, setAntiLag)

makeSecHeader("Settings", "Interface & Config")
setIntroToggle = rowToggle("Settings", "Play Intro", State.introEnabled, function(on) State.introEnabled = on end)
rowInput("Settings", "UI Scale (%)", uiScaleValue, function(v)
	uiScaleValue = math.clamp(math.floor(v + 0.5), 50, 150)
	if mainUIScale then mainUIScale.Scale = uiScaleValue / 100 end
end)
rowKBOnly("Settings", "Hide / Show GUI", KB.GuiHide)
setLockUIVisual = rowToggle("Settings", "Lock UI", false, function(on) uiLocked = on end)
rowActionBtn("Settings", "Save Config", function() if saveConfig then saveConfig() end end)

-- Painel Mobile maior
do
	local BTN_SIZE, BTN_GAP, PADDING = 64, 14, 6
	local PANEL_W = PADDING * 2 + 2 * BTN_SIZE + BTN_GAP
	local PANEL_H = PADDING * 2 + 4 * BTN_SIZE + 3 * BTN_GAP

	MobilePanel = Instance.new("Frame", gui)
	MobilePanel.Name = "KingMobilePanel"
	MobilePanel.Size = UDim2.new(0, PANEL_W, 0, PANEL_H)
	MobilePanel.Position = UDim2.new(1, -(PANEL_W + 20), 1, -(PANEL_H + 20))
	MobilePanel.BackgroundTransparency = 1; MobilePanel.ZIndex = 95
	makeDraggable(MobilePanel)

	local function createMobBtn(text, col, row, isToggle, cb)
		local btn = Instance.new("TextButton", MobilePanel)
		btn.Size = UDim2.new(0, BTN_SIZE, 0, BTN_SIZE)
		btn.Position = UDim2.new(0, PADDING + col * (BTN_SIZE + BTN_GAP), 0, PADDING + row * (BTN_SIZE + BTN_GAP))
		btn.BackgroundColor3 = Color3.fromRGB(10, 10, 16); btn.Text = text; btn.TextColor3 = WHITE
		btn.Font = Enum.Font.GothamBold; btn.TextSize = 11; btn.TextWrapped = true; btn.ZIndex = 99
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 12)
		local st = Instance.new("UIStroke", btn); st.Color = CANDY_ICE; st.Thickness = 1
		local isOn = false
		local function setter(s)
			isOn = s
			btn.BackgroundColor3 = s and CANDY_PINK or Color3.fromRGB(10, 10, 16)
			btn.TextColor3 = s and BG or WHITE
		end
		btn.Activated:Connect(function()
			if isToggle then isOn = not isOn; setter(isOn); if cb then cb(isOn) end
			else if cb then cb() end end
		end)
		return btn, setter
	end

	createMobBtn("DROP\nBR", 0, 0, false, function() task.spawn(runDrop) end)
	local _, saAL = createMobBtn("AUTO\nLEFT", 1, 0, true, function(on) State.autoLeftEnabled = on; if on then startAutoLeft() else stopAutoLeft() end; if autoLeftSetVisual then autoLeftSetVisual(on) end end)
	local _, saAB = createMobBtn("BAT\nAIMBOT", 0, 1, true, function(on) State.autoBatToggled = on; if on then startBatAimbot() else stopBatAimbot() end; if autoBatSetVisual then autoBatSetVisual(on) end end)
	local _, saAR = createMobBtn("AUTO\nRIGHT", 1, 1, true, function(on) State.autoRightEnabled = on; if on then startAutoRight() else stopAutoRight() end; if autoRightSetVisual then autoRightSetVisual(on) end end)
	createMobBtn("TP\nDOWN", 0, 2, false, function() task.spawn(doTpDown) end)
	createMobBtn("CARRY\nSPD", 1, 2, true, function(on) State.speedToggled = on; if on then State.laggerToggled = false end end)
	createMobBtn("LAGGER\nCARRY", 0, 3, true, function(on) State.laggerToggled = on; laggerPhase = on and 2 or 0 end)
	createMobBtn("LAGGER\nMODE", 1, 3, true, function(on) State.laggerToggled = on; laggerPhase = on and 1 or 0 end)
	autoLeftSetVisual = saAL; autoRightSetVisual = saAR
  end
  -- ============================================================
--  KING HUB (Envy + Candy) — PARTE 5/5: LOOPS, CONFIG & INTRO
-- ============================================================
local h, hrp, speedLbl

local function setupChar(char)
	task.wait(0.1)
	h = char:WaitForChild("Humanoid", 5)
	hrp = char:WaitForChild("HumanoidRootPart", 5)
	if not h or not hrp then return end

	local head = char:FindFirstChild("Head")
	if head then
		local oldBB = head:FindFirstChild("KingHubBB"); if oldBB then oldBB:Destroy() end
		local bb = Instance.new("BillboardGui", head); bb.Name = "KingHubBB"
		bb.Size = UDim2.new(0, 170, 0, 52); bb.StudsOffset = Vector3.new(0, 3.2, 0); bb.AlwaysOnTop = true
		speedLbl = Instance.new("TextLabel", bb)
		speedLbl.Size = UDim2.new(1, 0, 0, 24); speedLbl.BackgroundTransparency = 1
		speedLbl.Text = "0.0"; speedLbl.TextColor3 = Color3.fromRGB(0, 180, 255)
		speedLbl.Font = Enum.Font.GothamBlack; speedLbl.TextScaled = true; speedLbl.TextStrokeTransparency = 0
		local tagLbl = Instance.new("TextLabel", bb)
		tagLbl.Size = UDim2.new(1, 0, 0, 24); tagLbl.Position = UDim2.new(0, 0, 0, 26); tagLbl.BackgroundTransparency = 1
		tagLbl.Text = KING_BRAND; tagLbl.TextColor3 = Color3.fromRGB(255, 92, 181)
		tagLbl.Font = Enum.Font.GothamBlack; tagLbl.TextScaled = true; tagLbl.TextStrokeTransparency = 0
	end

	if State.unwalkEnabled then task.wait(0.2); startUnwalk() end
	if State.antiRagdollEnabled then startAntiRagdoll() end
	if State.medusaCounterEnabled then setupMedusaCounter(char) end
	if State.autoBatToggled then pcall(startBatAimbot) end
	if State.batCounterEnabled then startBatCounter() end
	if Steal.AutoStealEnabled then pcall(startAutoSteal) end
end

LP.CharacterAdded:Connect(setupChar)
if LP.Character then task.spawn(function() setupChar(LP.Character) end) end

RunService.Stepped:Connect(function()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character then
			for _, part in ipairs(p.Character:GetChildren()) do
				if part:IsA("BasePart") then part.CanCollide = false end
			end
		end
	end
end)

UIS.JumpRequest:Connect(function()
	if not State.infJumpEnabled then return end
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if root then root.Velocity = Vector3.new(root.Velocity.X, 55, root.Velocity.Z) end
end)

RunService.RenderStepped:Connect(function()
	if not (h and hrp) or State._tpInProgress then return end
	if not State.autoBatToggled and not State.autoLeftEnabled and not State.autoRightEnabled then
		local md = h.MoveDirection
		local spd = State.laggerToggled and (laggerPhase == 2 and LS2 or LS) or (State.speedToggled and CS or NS)
		if md.Magnitude > 0 then
			State.lastMoveDir = md
			hrp.Velocity = Vector3.new(md.X * spd, hrp.Velocity.Y, md.Z * spd)
		elseif State.antiRagdollEnabled and State.lastMoveDir.Magnitude > 0 then
			local anyHeld = false
			for key in pairs(MOVE_KEYS) do if UIS:IsKeyDown(key) then anyHeld = true; break end end
			if anyHeld then hrp.Velocity = Vector3.new(State.lastMoveDir.X * spd, hrp.Velocity.Y, State.lastMoveDir.Z * spd) end
		end
	end
	if speedLbl then
		local hspd = Vector3.new(hrp.Velocity.X, 0, hrp.Velocity.Z).Magnitude
		speedLbl.Text = string.format("%.1f", hspd)
	end
end)

UIS.InputBegan:Connect(function(inp, gp)
	if gp and inp.UserInputType ~= Enum.UserInputType.Gamepad1 then return end
	local kc = inp.KeyCode; if kc == Enum.KeyCode.Unknown then return end
	if kbMatch(KB.Speed, kc) then
		State.laggerToggled = false; laggerPhase = 0; State.speedToggled = not State.speedToggled
		if modeValLbl then modeValLbl.Text = State.speedToggled and "Carry" or "Normal" end
	elseif kbMatch(KB.AutoLeft, kc) then
		State.autoLeftEnabled = not State.autoLeftEnabled
		if State.autoLeftEnabled then startAutoLeft() else stopAutoLeft() end
		if autoLeftSetVisual then autoLeftSetVisual(State.autoLeftEnabled) end
	elseif kbMatch(KB.AutoRight, kc) then
		State.autoRightEnabled = not State.autoRightEnabled
		if State.autoRightEnabled then startAutoRight() else stopAutoRight() end
		if autoRightSetVisual then autoRightSetVisual(State.autoRightEnabled) end
	elseif kbMatch(KB.Drop, kc) then
		if not State.dropActive then task.spawn(runDrop) end
	elseif kbMatch(KB.TPDown, kc) then
		task.spawn(doTpDown)
	elseif kbMatch(KB.Lagger, kc) then
		laggerPhase = (laggerPhase == 1) and 2 or 1
		State.laggerToggled = true; State.speedToggled = false
		if modeValLbl then modeValLbl.Text = (laggerPhase == 2) and "Lagger Carry" or "Lagger" end
	elseif kbMatch(KB.AutoBat, kc) then
		State.autoBatToggled = not State.autoBatToggled
		if State.autoBatToggled then pcall(startBatAimbot) else stopBatAimbot() end
		if autoBatSetVisual then autoBatSetVisual(State.autoBatToggled) end
	elseif kbMatch(KB.GuiHide, kc) then
		State.guiVisible = not State.guiVisible
		if main then main.Visible = State.guiVisible end
		if mini then mini.Visible = not State.guiVisible end
	end
end)

saveConfig = function()
	local cfg = {
		normalSpeed = NS, carrySpeed = CS, laggerSpeed = LS, laggerCarrySpeed = LS2,
		stealRadius = Steal.StealRadius, uiScale = uiScaleValue, uiLocked = uiLocked,
		autoTPDownHeight = autoTPDownHeight, introEnabled = State.introEnabled,
	}
	local ok, enc = pcall(function() return HttpService:JSONEncode(cfg) end)
	if ok and enc then pcall(_writefile, CONFIG_FILE, enc) end
end

local function loadKingConfig()
	if not _isfile(CONFIG_FILE) then return end
	local raw = safe(function() return _readfile(CONFIG_FILE) end)
	local cfg = raw and safe(function() return HttpService:JSONDecode(raw) end)
	if not cfg then return end
	if cfg.normalSpeed then NS = cfg.normalSpeed end
	if cfg.carrySpeed then CS = cfg.carrySpeed end
	if cfg.laggerSpeed then LS = cfg.laggerSpeed end
	if cfg.laggerCarrySpeed then LS2 = cfg.laggerCarrySpeed end
	if cfg.stealRadius then Steal.StealRadius = cfg.stealRadius end
	if cfg.uiScale then uiScaleValue = cfg.uiScale; if mainUIScale then mainUIScale.Scale = uiScaleValue / 100 end end
	if cfg.autoTPDownHeight then autoTPDownHeight = cfg.autoTPDownHeight end
	if cfg.introEnabled ~= nil then State.introEnabled = cfg.introEnabled end
end

loadKingConfig()
if switchTab then switchTab("Speed") end

local function playKingIntro()
	if not State.introEnabled then return end
	local pGui = LP:FindFirstChild("PlayerGui"); if not pGui then return end
	local introGui = Instance.new("ScreenGui", pGui)
	introGui.Name = "KingHubIntro"; introGui.DisplayOrder = 999; introGui.IgnoreGuiInset = true
	local bg = Instance.new("Frame", introGui); bg.Size = UDim2.new(1, 0, 1, 0); bg.BackgroundColor3 = Color3.fromRGB(5, 8, 18); bg.BackgroundTransparency = 0.25
	local lbl = Instance.new("TextLabel", bg); lbl.Size = UDim2.new(1, 0, 0, 100); lbl.Position = UDim2.new(0, 0, 0.5, -50)
	lbl.BackgroundTransparency = 1; lbl.Text = KING_BRAND:upper(); lbl.TextColor3 = Color3.fromRGB(255, 92, 181)
	lbl.Font = Enum.Font.GothamBlack; lbl.TextSize = 54
	task.wait(1.2)
	local tw = TweenService:Create(bg, TweenInfo.new(0.45), { BackgroundTransparency = 1 })
	TweenService:Create(lbl, TweenInfo.new(0.45), { TextTransparency = 1 }):Play()
	tw:Play(); tw.Completed:Wait()
	introGui:Destroy()
end

task.spawn(function() task.wait(0.3); playKingIntro() end)
print("[King Hub] Carregado com sucesso!")
  
