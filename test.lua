local passedUI = ...

if not game:IsLoaded() then
	game.Loaded:Wait()
end

if type(_G.PawHubUnload) == "function" then
	pcall(_G.PawHubUnload)
end

local UI_URL = "https://pawkey-pi.vercel.app/ui"
local UI = (type(passedUI) == "table" and passedUI)
	or (type(getgenv) == "function" and type(getgenv().__PawUI) == "table" and getgenv().__PawUI)
	or nil
if not UI then
	local ok, result = pcall(function()
		return loadstring(game:HttpGet(UI_URL .. "?t=" .. os.time()))()
	end)
	if not ok or type(result) ~= "table" then
		warn("[PawHub CounterDuels] Failed to load pawui.lua: " .. tostring(result))
		return
	end
	UI = result
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local AUTOSAVE_FILE = "pawhub_counterduels_autosave.json"
local FALLBACK_SCRIPT_URL = "https://raw.githubusercontent.com/sheenmuedev/test/refs/heads/main/test.lua"

local UNLOADED = false
local connections = {}

local function trackConn(conn)
	if conn then
		table.insert(connections, conn)
	end
	return conn
end

local function keepOnTop(uiObj)
	if not uiObj or not uiObj.screen then return end
	uiObj.screen.DisplayOrder = 2147483647
	uiObj.screen.IgnoreGuiInset = true
	pcall(function()
		local target = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
		if target then
			uiObj.screen.Parent = target
		end
	end)
end

local function makeFileStorage(folder)
	if type(writefile) ~= "function" or type(readfile) ~= "function" or type(listfiles) ~= "function" then
		return nil
	end
	pcall(function()
		if type(makefolder) == "function" then
			local acc = ""
			for part in folder:gmatch("[^/]+") do
				acc = (acc == "") and part or (acc .. "/" .. part)
				if type(isfolder) ~= "function" or not isfolder(acc) then
					makefolder(acc)
				end
			end
		end
	end)
	local function pathFor(name)
		local safe = tostring(name):gsub("[^%w%._%- ]", "_")
		return folder .. "/" .. safe .. ".json"
	end
	return {
		list = function()
			local names = {}
			local ok, files = pcall(listfiles, folder)
			if ok and type(files) == "table" then
				for _, f in ipairs(files) do
					local base = tostring(f):match("([^/\\]+)%.json$")
					if base then
						table.insert(names, base)
					end
				end
			end
			table.sort(names)
			return names
		end,
		read = function(name)
			local ok, data = pcall(readfile, pathFor(name))
			return ok and data or nil
		end,
		write = function(name, data)
			pcall(writefile, pathFor(name), data)
		end,
		delete = function(name)
			if type(delfile) == "function" then
				pcall(delfile, pathFor(name))
			end
		end,
	}
end

local function createDrawing(kind, props)
	local ok, obj = pcall(function()
		local d = Drawing.new(kind)
		for k, v in pairs(props) do
			d[k] = v
		end
		return d
	end)
	return ok and obj or nil
end

local R15_BONES = {
	{ "Head", "UpperTorso" },
	{ "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" },
	{ "LeftUpperArm", "LeftLowerArm" },
	{ "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" },
	{ "RightUpperArm", "RightLowerArm" },
	{ "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" },
	{ "LeftUpperLeg", "LeftLowerLeg" },
	{ "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" },
	{ "RightUpperLeg", "RightLowerLeg" },
	{ "RightLowerLeg", "RightFoot" },
}

local CLOSEST_PARTS = { "Head", "UpperTorso", "HumanoidRootPart", "LeftUpperArm", "RightUpperArm" }

-- ============================================================================
-- UI Setup (pawui.lua)
-- ============================================================================
local window = UI.new({
	name = "Paw.Hub - Counter Duels",
	watermark = "Paw.Hub | Counter Duels",
	key = Enum.KeyCode.Delete,
	accent = Color3.fromRGB(255, 145, 180),
	textsize = 13,
	storage = makeFileStorage("pawhub/counterduels"),
})
keepOnTop(window)
window.outline.Size = UDim2.new(0, 540, 0, 420)

local pageAim = window:page({ name = "Aimbot" })
local pageEsp = window:page({ name = "ESP" })
local pageSettings = window:page({ name = "Settings" })

local secAimMain = pageAim:section({ name = "Aimbot", side = "left", size = 350 })
local secAimOpt = pageAim:section({ name = "Targeting & FOV", side = "right", size = 350 })

local secEspMain = pageEsp:section({ name = "Visuals", side = "left", size = 350 })
local secEspOpt = pageEsp:section({ name = "Filters & Chams", side = "right", size = 350 })

local secConfig = pageSettings:section({ name = "Config", side = "left", size = 350 })
local secTheme = pageSettings:section({ name = "Menu", side = "right", size = 350 })

-- Controls: Aimbot
local fAimEnabled = secAimMain:toggle({ name = "Enable Aimbot", def = false, pointer = "aim_enabled" })
local fAimMode = secAimMain:dropdown({
	name = "Aim Method",
	options = { "Mouse (Smooth)", "Camera (Smooth)" },
	def = "Mouse (Smooth)",
	pointer = "aim_mode",
})
local fAimTarget = secAimMain:dropdown({
	name = "Target Bone",
	options = { "Head", "UpperTorso", "HumanoidRootPart", "Closest" },
	def = "Head",
	pointer = "aim_bone",
})
local fAimSmooth = secAimMain:slider({
	name = "Smoothness",
	min = 1,
	max = 30,
	def = 10,
	pointer = "aim_smooth",
})
local fAimPred = secAimMain:slider({
	name = "Velocity Prediction",
	min = 0,
	max = 0.25,
	def = 0.04,
	rounding = false,
	measurement = "s",
	pointer = "aim_pred",
})
local fAimAlways = secAimMain:toggle({ name = "Always Active (No Key)", def = false, pointer = "aim_always" })
local fAimKey = secAimMain:keybind({ name = "Hold Aim Key", def = Enum.KeyCode.E, pointer = "aim_key" })
local fAimRMB = secAimMain:toggle({ name = "Also Hold Right-Click", def = true, pointer = "aim_rmb" })

-- Controls: Targeting & FOV
local fAimTeam = secAimOpt:toggle({ name = "Team Check", def = true, pointer = "aim_team" })
local fAimMatchOnly = secAimOpt:toggle({ name = "Match Players Only", def = true, pointer = "aim_match_only" })
local fAimVis = secAimOpt:toggle({ name = "Visibility (Wall) Check", def = true, pointer = "aim_vis" })
local fAimSticky = secAimOpt:toggle({ name = "Sticky Target", def = true, pointer = "aim_sticky" })
local fFovShow = secAimOpt:toggle({ name = "Show FOV Circle", def = true, pointer = "fov_show" })
local fFovRadius = secAimOpt:slider({
	name = "FOV Radius",
	min = 30,
	max = 500,
	def = 140,
	measurement = " px",
	pointer = "fov_radius",
})
local fFovColor = secAimOpt:colorpicker({
	name = "FOV Color",
	def = Color3.fromRGB(255, 145, 180),
	pointer = "fov_color",
})
local fAimMaxDist = secAimOpt:slider({
	name = "Max Aim Distance",
	min = 50,
	max = 1500,
	def = 500,
	measurement = " st",
	pointer = "aim_dist",
})

-- Controls: ESP
local fEspEnabled = secEspMain:toggle({ name = "Enable ESP", def = false, pointer = "esp_enabled" })
local fEspBox = secEspMain:toggle({ name = "2D Box", def = true, pointer = "esp_box" })
local fEspHealth = secEspMain:toggle({ name = "Health Bar", def = true, pointer = "esp_health" })
local fEspName = secEspMain:toggle({ name = "Player Name", def = true, pointer = "esp_name" })
local fEspDist = secEspMain:toggle({ name = "Distance", def = true, pointer = "esp_dist" })
local fEspSkel = secEspMain:toggle({ name = "Skeleton (R15)", def = false, pointer = "esp_skel" })
local fEspTracer = secEspMain:toggle({ name = "Tracers", def = false, pointer = "esp_tracer" })
local fEspTracerOrigin = secEspMain:dropdown({
	name = "Tracer Origin",
	options = { "Bottom", "Center", "Mouse" },
	def = "Bottom",
	pointer = "esp_tracer_origin",
})

-- Controls: ESP Filters & Chams
local fEspTeam = secEspOpt:toggle({ name = "Team Check", def = true, pointer = "esp_team" })
local fEspMatchOnly = secEspOpt:toggle({ name = "Match Players Only", def = true, pointer = "esp_match_only" })
local fEspMaxDist = secEspOpt:slider({
	name = "Max ESP Distance",
	min = 100,
	max = 2000,
	def = 800,
	measurement = " st",
	pointer = "esp_dist_max",
})
local fEspVisColor = secEspOpt:colorpicker({
	name = "Visible Color",
	def = Color3.fromRGB(115, 255, 160),
	pointer = "esp_vis_color",
})
local fEspHideColor = secEspOpt:colorpicker({
	name = "Occluded Color",
	def = Color3.fromRGB(255, 110, 145),
	pointer = "esp_hide_color",
})
local fChams = secEspOpt:toggle({ name = "Chams (Highlight)", def = false, pointer = "esp_chams" })
local fChamsColor = secEspOpt:colorpicker({
	name = "Chams Color",
	def = Color3.fromRGB(255, 145, 180),
	pointer = "chams_color",
})

-- Settings
secConfig:configloader()
secTheme:colorpicker({
	name = "Accent Color",
	def = Color3.fromRGB(255, 145, 180),
	pointer = "accent_color",
	callback = function(c)
		window:settheme(c)
	end,
})
secTheme:keybind({
	name = "Menu Toggle Key",
	def = Enum.KeyCode.Delete,
	pointer = "menu_key",
	callback = function(keyName)
		local kc = Enum.KeyCode[keyName]
		if kc then
			window:setkey(kc)
		end
	end,
})
secTheme:toggle({
	name = "Show Watermark",
	def = true,
	pointer = "show_watermark",
	callback = function(v)
		if window.watermarkObj and window.watermarkObj.toggle then
			window.watermarkObj:toggle(v)
		end
	end,
})
secTheme:button({
	name = "Copy PlaceId",
	callback = function()
		if type(setclipboard) == "function" then
			setclipboard(tostring(game.PlaceId))
			window:notify({ title = "Paw.Hub", description = "Copied PlaceId: " .. tostring(game.PlaceId), duration = 2.5 })
		end
	end,
})
secTheme:button({
	name = "Unload Script",
	callback = function()
		if type(_G.PawHubUnload) == "function" then
			_G.PawHubUnload()
		end
	end,
})

local lastAutosaveJson = nil

local function saveHiddenConfig()
	if UNLOADED or type(writefile) ~= "function" then return end
	local ok, json = pcall(function() return window:saveconfig() end)
	if ok and type(json) == "string" and json ~= "" and json ~= lastAutosaveJson then
		lastAutosaveJson = json
		pcall(writefile, AUTOSAVE_FILE, json)
	end
end

local function loadHiddenConfig()
	if type(isfile) ~= "function" or type(readfile) ~= "function" or not isfile(AUTOSAVE_FILE) then
		return
	end
	local ok, raw = pcall(readfile, AUTOSAVE_FILE)
	if ok and type(raw) == "string" and raw ~= "" then
		lastAutosaveJson = raw
		pcall(function() window:loadconfig(raw) end)
	end
end

loadHiddenConfig()

-- Queue script re-execution immediately on startup (once per JobId) so teleport never misses it
do
	local queueFn = (type(queue_on_teleport) == "function" and queue_on_teleport)
		or (type(queueonteleport) == "function" and queueonteleport)
		or (type(syn) == "table" and type(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
	local genv = (type(getgenv) == "function" and getgenv()) or _G
	if queueFn and genv.__PawHubQueuedJob ~= game.JobId then
		genv.__PawHubQueuedJob = game.JobId
		local targetUrl = (type(genv.__PawHubScriptUrl) == "string" and genv.__PawHubScriptUrl ~= "" and genv.__PawHubScriptUrl)
			or FALLBACK_SCRIPT_URL
		local payload = string.format(
			'local ok, src = pcall(function() return game:HttpGet("%s?t=" .. os.time()) end); if ok and type(src) == "string" and #src > 100 then loadstring(src)() elseif type(isfile) == "function" and type(readfile) == "function" and isfile("pawhub_counterduels_self.lua") then loadstring(readfile("pawhub_counterduels_self.lua"))() end',
			targetUrl
		)
		pcall(queueFn, payload)
	end

	trackConn(LocalPlayer.OnTeleport:Connect(function(state)
		if UNLOADED then return end
		if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
			saveHiddenConfig()
		end
	end))
end

local lastAutosaveCheck = 0
trackConn(RunService.Heartbeat:Connect(function()
	if UNLOADED then return end
	if (os.clock() - lastAutosaveCheck) >= 1.5 then
		lastAutosaveCheck = os.clock()
		saveHiddenConfig()
	end
end))

-- ============================================================================
-- Player Filtering & Visibility Helpers
-- ============================================================================
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function isEnemy(plr, checkTeam, matchOnly)
	if not plr or plr == LocalPlayer then return false end

	local myMatch = LocalPlayer:GetAttribute("MatchId")
	if matchOnly and type(myMatch) == "string" and myMatch ~= "" then
		if plr:GetAttribute("MatchId") ~= myMatch then
			return false
		end
	end

	if checkTeam then
		local myTeamAttr = LocalPlayer:GetAttribute("Team")
		local theirTeamAttr = plr:GetAttribute("Team")
		if type(myTeamAttr) == "string" and myTeamAttr ~= "" and theirTeamAttr == myTeamAttr then
			return false
		end
		if LocalPlayer.Team and plr.Team and LocalPlayer.Team == plr.Team then
			return false
		end
	end

	return true
end

local function getSourcePlayer(model)
	local dos = model:FindFirstChild("DuelObserverSource")
	if dos and dos:IsA("ObjectValue") and dos.Value then
		if dos.Value:IsA("Player") then
			return dos.Value
		end
		if dos.Value:IsA("Model") then
			return Players:GetPlayerFromCharacter(dos.Value) or dos.Value
		end
	end
	return Players:GetPlayerFromCharacter(model)
end

local function collectTargets(checkTeam, matchOnly)
	local list = {}
	local seenPlayers = {}
	local cam = Workspace.CurrentCamera

	-- 1. Scan CurrentCamera models (duel opponent clones & TrainingBot)
	if cam then
		for _, child in ipairs(cam:GetChildren()) do
			if child:IsA("Model") and child ~= LocalPlayer.Character then
				local hum = child:FindFirstChildOfClass("Humanoid")
				local root = child:FindFirstChild("HumanoidRootPart")
				if hum and root and hum.Health > 0 then
					local src = getSourcePlayer(child)
					if src == LocalPlayer or src == LocalPlayer.Character then
						-- skip self
					elseif typeof(src) == "Instance" and src:IsA("Player") then
						local realHum = src.Character and src.Character:FindFirstChildOfClass("Humanoid")
						if isEnemy(src, checkTeam, matchOnly) and (not realHum or realHum.Health > 0) then
							seenPlayers[src] = true
							table.insert(list, {
								key = child,
								displayName = src.DisplayName,
								player = src,
								char = child,
								hum = hum,
								root = root,
								head = child:FindFirstChild("Head"),
							})
						end
					else
						-- Bot / TrainingBot
						table.insert(list, {
							key = child,
							displayName = child.Name,
							char = child,
							hum = hum,
							root = root,
							head = child:FindFirstChild("Head"),
						})
					end
				end
			end
		end
	end

	-- 2. Fallback: Players:GetPlayers() characters in Workspace
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and not seenPlayers[plr] and isEnemy(plr, checkTeam, matchOnly) then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if char and hum and root and hum.Health > 0 then
				table.insert(list, {
					key = plr,
					displayName = plr.DisplayName,
					char = char,
					hum = hum,
					root = root,
					head = char:FindFirstChild("Head"),
				})
			end
		end
	end

	return list
end

local function isTargetVisible(camPos, targetPart, targetChar)
	local localChar = LocalPlayer.Character
	local filter = {}
	if localChar then filter[#filter + 1] = localChar end
	if targetChar then filter[#filter + 1] = targetChar end
	rayParams.FilterDescendantsInstances = filter

	local dir = targetPart.Position - camPos
	local res = Workspace:Raycast(camPos, dir, rayParams)
	return res == nil
end

-- ============================================================================
-- ESP Pool Management
-- ============================================================================
local espPool = {}
local chamPool = {}

local function createEspEntry()
	local entry = {
		boxOutline = createDrawing("Square", { Visible = false, Filled = false, Thickness = 3, Color = Color3.new(0, 0, 0) }),
		box = createDrawing("Square", { Visible = false, Filled = false, Thickness = 1 }),
		hpOutline = createDrawing("Line", { Visible = false, Thickness = 4, Color = Color3.new(0, 0, 0) }),
		hpBar = createDrawing("Line", { Visible = false, Thickness = 2 }),
		name = createDrawing("Text", { Visible = false, Size = 13, Center = true, Outline = true, Color = Color3.new(1, 1, 1) }),
		dist = createDrawing("Text", { Visible = false, Size = 12, Center = true, Outline = true, Color = Color3.fromRGB(210, 210, 220) }),
		tracer = createDrawing("Line", { Visible = false, Thickness = 1 }),
		bones = {},
	}
	for i = 1, #R15_BONES do
		entry.bones[i] = createDrawing("Line", { Visible = false, Thickness = 1.4 })
	end
	return entry
end

local function hideEspEntry(entry)
	if not entry then return end
	if entry.boxOutline then entry.boxOutline.Visible = false end
	if entry.box then entry.box.Visible = false end
	if entry.hpOutline then entry.hpOutline.Visible = false end
	if entry.hpBar then entry.hpBar.Visible = false end
	if entry.name then entry.name.Visible = false end
	if entry.dist then entry.dist.Visible = false end
	if entry.tracer then entry.tracer.Visible = false end
	for _, b in ipairs(entry.bones) do
		if b then b.Visible = false end
	end
end

local function destroyEspEntry(entry)
	if not entry then return end
	for _, k in ipairs({ "boxOutline", "box", "hpOutline", "hpBar", "name", "dist", "tracer" }) do
		if entry[k] then pcall(function() entry[k]:Remove() end) end
	end
	for _, b in ipairs(entry.bones) do
		if b then pcall(function() b:Remove() end) end
	end
end

local function removeVisualsByKey(key)
	if espPool[key] then
		destroyEspEntry(espPool[key])
		espPool[key] = nil
	end
	if chamPool[key] then
		pcall(function() chamPool[key]:Destroy() end)
		chamPool[key] = nil
	end
end

trackConn(Players.PlayerRemoving:Connect(removeVisualsByKey))

-- FOV Circle
local fovCircle = createDrawing("Circle", {
	Visible = false,
	NumSides = 64,
	Thickness = 1.5,
	Filled = false,
	Transparency = 0.85,
})

-- ============================================================================
-- Aimbot Target Selection
-- ============================================================================
local lockedKey = nil

local function isAimKeyHeld()
	if fAimAlways:get() then return true end
	if fAimRMB:get() and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		return true
	end
	local keyName = fAimKey:get()
	if keyName and keyName ~= "None" then
		local kc = Enum.KeyCode[keyName]
		if kc and UserInputService:IsKeyDown(kc) then
			return true
		end
	end
	return false
end

local function getTargetPart(char, cam, center)
	local boneMode = fAimTarget:get()
	if boneMode == "Closest" then
		local bestPart, bestDist = nil, math.huge
		for _, name in ipairs(CLOSEST_PARTS) do
			local p = char:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				local v, onScreen = cam:WorldToViewportPoint(p.Position)
				if onScreen and v.Z > 0 then
					local d = (Vector2.new(v.X, v.Y) - center).Magnitude
					if d < bestDist then
						bestDist = d
						bestPart = p
					end
				end
			end
		end
		return bestPart
	end
	return char:FindFirstChild(boneMode) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end

local function pickAimTarget(cam, center, targets)
	local fov = tonumber(fFovRadius:get()) or 140
	local maxDist = tonumber(fAimMaxDist:get()) or 500
	local visCheck = fAimVis:get()
	local camPos = cam.CFrame.Position

	if fAimSticky:get() and lockedKey then
		for _, t in ipairs(targets) do
			if t.key == lockedKey then
				local part = getTargetPart(t.char, cam, center)
				if part then
					local dWorld = (part.Position - camPos).Magnitude
					local vp, onScreen = cam:WorldToViewportPoint(part.Position)
					if onScreen and vp.Z > 0 and dWorld <= maxDist then
						local dScreen = (Vector2.new(vp.X, vp.Y) - center).Magnitude
						if dScreen <= fov * 1.25 and (not visCheck or isTargetVisible(camPos, part, t.char)) then
							return t.key, part
						end
					end
				end
				break
			end
		end
		lockedKey = nil
	end

	local bestKey, bestPart, bestScreenDist = nil, nil, fov
	for _, t in ipairs(targets) do
		local part = getTargetPart(t.char, cam, center)
		if part then
			local dWorld = (part.Position - camPos).Magnitude
			if dWorld <= maxDist then
				local vp, onScreen = cam:WorldToViewportPoint(part.Position)
				if onScreen and vp.Z > 0 then
					local dScreen = (Vector2.new(vp.X, vp.Y) - center).Magnitude
					if dScreen < bestScreenDist and (not visCheck or isTargetVisible(camPos, part, t.char)) then
						bestScreenDist = dScreen
						bestKey = t.key
						bestPart = part
					end
				end
			end
		end
	end

	lockedKey = bestKey
	return bestKey, bestPart
end

-- ============================================================================
-- Main Render Loop (ESP + Smooth Aimbot)
-- ============================================================================
trackConn(RunService.RenderStepped:Connect(function(dt)
	if UNLOADED then return end

	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vpSize = cam.ViewportSize
	local center = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
	local camPos = cam.CFrame.Position

	-- FOV Circle
	if fovCircle then
		fovCircle.Visible = fAimEnabled:get() and fFovShow:get()
		fovCircle.Position = center
		fovCircle.Radius = tonumber(fFovRadius:get()) or 140
		fovCircle.Color = fFovColor:get()
	end

	-- Aimbot
	if fAimEnabled:get() and isAimKeyHeld() and not window.open then
		local aimTargets = collectTargets(fAimTeam:get(), fAimMatchOnly:get())
		local _, part = pickAimTarget(cam, center, aimTargets)
		if part then
			local pred = tonumber(fAimPred:get()) or 0
			local vel = part.AssemblyLinearVelocity or Vector3.zero
			local aimPos = part.Position + (vel * pred)
			local smooth = math.clamp(tonumber(fAimSmooth:get()) or 10, 1, 30)
			-- Frame-rate independent exponential smoothing
			local alpha = math.clamp(1 - math.exp(-(32 - smooth) * dt * 1.6), 0.04, 1)

			if fAimMode:get() == "Mouse (Smooth)" and type(mousemoverel) == "function" then
				local vp, onScreen = cam:WorldToViewportPoint(aimPos)
				if onScreen and vp.Z > 0 then
					local dx = (vp.X - center.X) * alpha
					local dy = (vp.Y - center.Y) * alpha
					mousemoverel(dx, dy)
				end
			else
				local goalCF = CFrame.lookAt(camPos, aimPos)
				cam.CFrame = cam.CFrame:Lerp(goalCF, alpha)
			end
		end
	else
		lockedKey = nil
	end

	-- ESP & Chams
	local espOn = fEspEnabled:get()
	local chamsOn = fChams:get()
	local maxEspDist = tonumber(fEspMaxDist:get()) or 800
	local visCol = fEspVisColor:get()
	local hideCol = fEspHideColor:get()
	local chamCol = fChamsColor:get()
	local tracerOriginMode = fEspTracerOrigin:get()
	local mousePos = UserInputService:GetMouseLocation()

	local activeKeys = {}
	if espOn or chamsOn then
		local espTargets = collectTargets(fEspTeam:get(), fEspMatchOnly:get())
		for _, t in ipairs(espTargets) do
			local key = t.key
			local char = t.char
			local hum = t.hum
			local root = t.root
			local head = t.head
			activeKeys[key] = true

			-- Chams
			if chamsOn then
				local hl = chamPool[key]
				if not hl or not hl.Parent then
					hl = Instance.new("Highlight")
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillTransparency = 0.6
					hl.OutlineTransparency = 0.1
					chamPool[key] = hl
				end
				hl.Adornee = char
				hl.FillColor = chamCol
				hl.OutlineColor = chamCol
				hl.Parent = char
			elseif chamPool[key] then
				pcall(function() chamPool[key]:Destroy() end)
				chamPool[key] = nil
			end

			-- 2D Drawing ESP
			if espOn then
				local entry = espPool[key]
				if not entry then
					entry = createEspEntry()
					espPool[key] = entry
				end

				local worldDist = (root.Position - camPos).Magnitude
				local rootVP, onScreen = cam:WorldToViewportPoint(root.Position)
				if onScreen and rootVP.Z > 0 and worldDist <= maxEspDist then
					local topPos = (head and head.Position + Vector3.new(0, 0.7, 0)) or (root.Position + Vector3.new(0, 2.8, 0))
					local botPos = root.Position - Vector3.new(0, 3.1, 0)
					local topVP = cam:WorldToViewportPoint(topPos)
					local botVP = cam:WorldToViewportPoint(botPos)

					local boxH = math.max(12, math.abs(botVP.Y - topVP.Y))
					local boxW = boxH * 0.58
					local boxX = rootVP.X - boxW * 0.5
					local boxY = topVP.Y

					local vis = isTargetVisible(camPos, head or root, char)
					local col = vis and visCol or hideCol

					if fEspBox:get() and entry.box and entry.boxOutline then
						entry.boxOutline.Position = Vector2.new(boxX, boxY)
						entry.boxOutline.Size = Vector2.new(boxW, boxH)
						entry.boxOutline.Visible = true

						entry.box.Position = Vector2.new(boxX, boxY)
						entry.box.Size = Vector2.new(boxW, boxH)
						entry.box.Color = col
						entry.box.Visible = true
					else
						if entry.box then entry.box.Visible = false end
						if entry.boxOutline then entry.boxOutline.Visible = false end
					end

					if fEspHealth:get() and entry.hpBar and entry.hpOutline then
						local realHum = t.player and t.player.Character and t.player.Character:FindFirstChildOfClass("Humanoid")
						local hpSource = realHum or hum
						local hpPct = math.clamp(hpSource.Health / math.max(hpSource.MaxHealth, 1), 0, 1)
						local barX = boxX - 5
						entry.hpOutline.From = Vector2.new(barX, boxY - 1)
						entry.hpOutline.To = Vector2.new(barX, boxY + boxH + 1)
						entry.hpOutline.Visible = true

						entry.hpBar.From = Vector2.new(barX, boxY + boxH)
						entry.hpBar.To = Vector2.new(barX, boxY + boxH - (boxH * hpPct))
						entry.hpBar.Color = Color3.fromRGB(math.floor(255 * (1 - hpPct)), math.floor(255 * hpPct), 60)
						entry.hpBar.Visible = true
					else
						if entry.hpBar then entry.hpBar.Visible = false end
						if entry.hpOutline then entry.hpOutline.Visible = false end
					end

					if fEspName:get() and entry.name then
						entry.name.Text = t.displayName
						entry.name.Position = Vector2.new(rootVP.X, boxY - 16)
						entry.name.Color = col
						entry.name.Visible = true
					elseif entry.name then
						entry.name.Visible = false
					end

					if fEspDist:get() and entry.dist then
						entry.dist.Text = string.format("%dm", math.floor(worldDist))
						entry.dist.Position = Vector2.new(rootVP.X, boxY + boxH + 2)
						entry.dist.Visible = true
					elseif entry.dist then
						entry.dist.Visible = false
					end

					if fEspTracer:get() and entry.tracer then
						local orig = Vector2.new(center.X, vpSize.Y)
						if tracerOriginMode == "Center" then
							orig = center
						elseif tracerOriginMode == "Mouse" then
							orig = mousePos
						end
						entry.tracer.From = orig
						entry.tracer.To = Vector2.new(rootVP.X, boxY + boxH)
						entry.tracer.Color = col
						entry.tracer.Visible = true
					elseif entry.tracer then
						entry.tracer.Visible = false
					end

					if fEspSkel:get() then
						for i, pair in ipairs(R15_BONES) do
							local line = entry.bones[i]
							local p1 = char:FindFirstChild(pair[1])
							local p2 = char:FindFirstChild(pair[2])
							if line and p1 and p2 then
								local v1, ok1 = cam:WorldToViewportPoint(p1.Position)
								local v2, ok2 = cam:WorldToViewportPoint(p2.Position)
								if ok1 and ok2 and v1.Z > 0 and v2.Z > 0 then
									line.From = Vector2.new(v1.X, v1.Y)
									line.To = Vector2.new(v2.X, v2.Y)
									line.Color = col
									line.Visible = true
								else
									line.Visible = false
								end
							elseif line then
								line.Visible = false
							end
						end
					else
						for _, line in ipairs(entry.bones) do
							if line then line.Visible = false end
						end
					end
				else
					hideEspEntry(entry)
				end
			end
		end
	end

	for key in pairs(espPool) do
		if not activeKeys[key] then
			if typeof(key) == "Instance" and not key.Parent then
				removeVisualsByKey(key)
			else
				hideEspEntry(espPool[key])
			end
		end
	end
	for key in pairs(chamPool) do
		if not activeKeys[key] then
			removeVisualsByKey(key)
		end
	end
end))

_G.PawHubUnload = function()
	if UNLOADED then return end
	saveHiddenConfig()
	UNLOADED = true
	for _, conn in ipairs(connections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(connections)
	if fovCircle then
		pcall(function() fovCircle:Remove() end)
	end
	for key in pairs(espPool) do
		removeVisualsByKey(key)
	end
	for key in pairs(chamPool) do
		removeVisualsByKey(key)
	end
	pcall(function() window:destroy() end)
	if _G.PawHubUnload then
		_G.PawHubUnload = nil
	end
end
