local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local ContentProvider = game:GetService("ContentProvider")

local LOGO_ASSET = "rbxthumb://type=Asset&id=93412362723378&w=150&h=150"

local player = Players.LocalPlayer

-- Palette matched to reference screenshot
local BLACK = Color3.fromRGB(8, 8, 10)
local EDGE = Color3.fromRGB(14, 14, 16)
local DARK = Color3.fromRGB(16, 16, 18)
local BASE = Color3.fromRGB(19, 19, 22)
local RAISED = Color3.fromRGB(24, 24, 28)
local INPUT_BG = Color3.fromRGB(12, 12, 14)
local LINE = Color3.fromRGB(34, 34, 38)
local LINE_SOFT = Color3.fromRGB(26, 26, 30)
local WHITE = Color3.fromRGB(232, 232, 238)
local MUTED = Color3.fromRGB(112, 112, 120)
local ACCENT = Color3.fromRGB(172, 152, 204)

local Library = {}
Library.__index = Library
local Page = {}
Page.__index = Page
local Multi = {}
Multi.__index = Multi
local Section = {}
Section.__index = Section

local function new(class, props)
	local object = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function frame(parent, props)
	props.Parent = parent
	props.BorderSizePixel = props.BorderSizePixel or 0
	return new("Frame", props)
end

local function bordered(parent, fill, border, props)
	props = props or {}
	props.BackgroundColor3 = fill
	props.BorderColor3 = border
	props.BorderSizePixel = 1
	props.BorderMode = "Inset"
	props.Size = props.Size or UDim2.new(1, 0, 1, 0)
	return frame(parent, props)
end

local function gradient(parent, topColor, bottomColor)
	return new("UIGradient", {
		Color = ColorSequence.new(
			topColor or Color3.fromRGB(255, 255, 255),
			bottomColor or Color3.fromRGB(185, 185, 195)
		),
		Rotation = 90,
		Parent = parent,
	})
end

local function panel(parent, props)
	props = props or {}
	local outer = bordered(parent, INPUT_BG, LINE, props)
	local fill = frame(outer, {
		BackgroundColor3 = RAISED,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = outer.ZIndex,
	})
	gradient(fill, Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 205, 215))
	return outer, fill
end

local function list(parent, padding, direction)
	return new("UIListLayout", {
		Padding = UDim.new(0, padding),
		FillDirection = direction or "Vertical",
		SortOrder = "LayoutOrder",
		Parent = parent,
	})
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function loadLogo(image, source)
	task.spawn(function()
		local function try(url)
			image.Image = url
			pcall(function() ContentProvider:PreloadAsync({ image }) end)
			local started = os.clock()
			while not image.IsLoaded and os.clock() - started < 3 do
				task.wait(0.1)
			end
			return image.IsLoaded
		end

		if try(source) then return end

		local id = string.match(source, "[?&]id=(%d+)") or string.match(source, "(%d+)$")
		if id then
			if try("rbxassetid://" .. id) then return end

			local ok, texture = pcall(function()
				return game:GetObjects("rbxassetid://" .. id)[1].Texture
			end)
			if ok and try(texture) then return end

			if try("rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420") then return end
		end

		image.Image = source
		warn("[Paw.hub] logo did not load: " .. source .. " (check the asset is an approved image)")
	end)
end

local function shimmerSequence(accent)
	local bright = accent:Lerp(Color3.fromRGB(255, 255, 255), 0.72)
	local dim = accent:Lerp(BLACK, 0.35)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, dim),
		ColorSequenceKeypoint.new(0.35, accent),
		ColorSequenceKeypoint.new(0.5, bright),
		ColorSequenceKeypoint.new(0.65, accent),
		ColorSequenceKeypoint.new(1, dim),
	})
end

function Library:connect(signal, fn)
	local connection = signal:Connect(fn)
	table.insert(self.connections, connection)
	return connection
end

function Library:paint(fn)
	table.insert(self.painters, fn)
	fn(self.accent)
end

function Library:shimmerBar(parent, props)
	props = props or {}
	props.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	local bar = frame(parent, props)
	local grad = new("UIGradient", {
		Color = shimmerSequence(self.accent),
		Offset = Vector2.new(-1, 0),
		Parent = bar,
	})
	table.insert(self.shimmers, grad)
	self:paint(function(c)
		grad.Color = shimmerSequence(c)
	end)
	return bar
end

function Library:label(parent, text, props)
	props = props or {}
	props.Parent = parent
	props.Text = text
	props.BackgroundTransparency = 1
	props.Font = props.Font or self.font
	props.TextSize = props.TextSize or self.textsize
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextStrokeTransparency = 1
	props.TextXAlignment = props.TextXAlignment or "Left"
	props.Size = props.Size or UDim2.new(1, 0, 1, 0)
	local class = props.ClassName or "TextLabel"
	props.ClassName = nil
	local label = new(class, props)
	table.insert(self.texts, label)
	return label
end

local function hitbox(parent, zindex)
	return new("TextButton", {
		Parent = parent,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = zindex or 3,
	})
end

function Library:drag(target, onStart, onMove)
	local active = false
	self:connect(target.InputBegan, function(input)
		if isPress(input) then
			active = true
			onStart(input)
		end
	end)
	self:connect(UserInputService.InputChanged, function(input)
		if active and isMove(input) then
			onMove(input)
		end
	end)
	self:connect(UserInputService.InputEnded, function(input)
		if isPress(input) then
			active = false
		end
	end)
end

function Library:closepopups(except)
	for _, popup in ipairs(self.popups) do
		if popup.holder ~= except then
			popup.close()
		end
	end
end

function Library.new(a, b)
	local props = (a == Library and b) or a or {}
	local self = setmetatable({
		name = props.name or "Paw.hub",
		accent = props.accent or props.color or ACCENT,
		font = props.font or Enum.Font.Code,
		textsize = props.textsize or 13,
		key = props.key or Enum.KeyCode.RightShift,
		storage = props.storage,
		open = true,
		shimmer = props.shimmer ~= false,
		shimmerSpeed = props.shimmerSpeed or 0.65,
		logo = props.logo == false and nil or (type(props.logo) == "string" and props.logo or LOGO_ASSET),
		connections = {}, painters = {}, shimmers = {}, texts = {}, pages = {}, popups = {}, flags = {},
	}, Library)

	self.screen = new("ScreenGui", {
		Name = "Paw.hub",
		DisplayOrder = 100,
		ResetOnSpawn = false,
		ZIndexBehavior = "Global",
		Parent = player:WaitForChild("PlayerGui"),
	})

	-- Outer dark double-bordered shell (no thick colored outer frame)
	local outline = bordered(self.screen, BLACK, BLACK, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 520, 0, 580),
	})
	self.outline = outline

	local innerShell = bordered(outline, DARK, LINE, {
		Position = UDim2.new(0, 3, 0, 3),
		Size = UDim2.new(1, -6, 1, -6),
	})

	-- Titlebar
	local titlebar = frame(innerShell, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 26),
	})
	if self.logo then
		local image = new("ImageLabel", {
			Parent = titlebar,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.new(0, 15, 0, 15),
			ScaleType = Enum.ScaleType.Fit,
			ImageColor3 = WHITE,
			ImageTransparency = 0,
			ZIndex = 5,
		})
		loadLogo(image, self.logo)
	end
	self:label(titlebar, self.name, {
		Position = UDim2.new(0, self.logo and 28 or 10, 0, 0),
		Size = UDim2.new(1, -36, 1, 0),
		Font = Enum.Font.GothamBold,
		TextSize = self.textsize,
		TextColor3 = WHITE,
	})

	-- Full-width sleek tab bar under titlebar
	local tabHolder = bordered(innerShell, BASE, LINE_SOFT, {
		Position = UDim2.new(0, 6, 0, 26),
		Size = UDim2.new(1, -12, 0, 24),
		ZIndex = 2,
	})
	self.tabbar = frame(tabHolder, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 2,
	})
	local tabLayout = list(self.tabbar, 0, "Horizontal")
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left

	-- Main content body
	self.body = frame(innerShell, {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 6, 0, 56),
		Size = UDim2.new(1, -12, 1, -62),
	})

	-- Shimmer animation loop
	local shimmerTime = 0
	self:connect(RunService.RenderStepped, function(dt)
		if not self.shimmer then return end
		shimmerTime = (shimmerTime + dt * self.shimmerSpeed) % 2.4
		local offset = -1.2 + shimmerTime
		for _, grad in ipairs(self.shimmers) do
			if grad.Parent then
				grad.Offset = Vector2.new(offset, 0)
			end
		end
	end)

	-- Dragging
	local from, start
	self:drag(titlebar, function(input)
		from, start = input.Position, outline.Position
	end, function(input)
		local d = input.Position - from
		outline.Position = UDim2.new(start.X.Scale, start.X.Offset + d.X, start.Y.Scale, start.Y.Offset + d.Y)
	end)

	-- Toggle keybind
	local open, busy, saved = true, false, outline.Position
	self:connect(UserInputService.InputBegan, function(input, processed)
		if processed or busy or input.KeyCode ~= self.key then return end
		busy = true
		if open then
			saved = outline.Position
			self:closepopups()
		else
			outline.Visible = true
		end
		open = not open
		self.open = open
		local goal = open and saved or UDim2.new(saved.X.Scale, saved.X.Offset, 1.6, 0)
		TweenService:Create(outline, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Position = goal }):Play()
		task.delay(0.35, function()
			outline.Visible = open
			busy = false
		end)
	end)

	if props.watermark ~= false then
		self.mark = self:watermark({ text = type(props.watermark) == "string" and props.watermark or self.name })
		self.watermarkObj = self.mark
	end

	return self
end

function Library:destroy()
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	self.screen:Destroy()
end

function Library:settheme(a, b)
	local color = b or a
	self.accent = color
	for _, fn in ipairs(self.painters) do
		fn(color)
	end
end

function Library:setkey(key) self.key = key end

function Library:setfont(font)
	self.font = font
	for _, label in ipairs(self.texts) do label.Font = font end
end

function Library:settextsize(size)
	self.textsize = size
	for _, label in ipairs(self.texts) do label.TextSize = size end
end

local SIDES = {
	topleft = { Vector2.new(0, 0), UDim2.new(0, 12, 0, 12) },
	topright = { Vector2.new(1, 0), UDim2.new(1, -12, 0, 12) },
	bottomleft = { Vector2.new(0, 1), UDim2.new(0, 12, 1, -12) },
	bottomright = { Vector2.new(1, 1), UDim2.new(1, -12, 1, -12) },
}

function Library:watermark(props)
	props = props or {}
	local mark = { text = props.text or self.name, live = true }

	local outline = bordered(self.screen, BLACK, BLACK, {
		AnchorPoint = SIDES.topright[1],
		Position = SIDES.topright[2],
		Size = UDim2.new(0, 200, 0, 28),
		ZIndex = 50,
	})
	local inner = bordered(outline, DARK, LINE, {
		Position = UDim2.new(0, 2, 0, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = 51,
	})
	-- Top shimmering accent line
	self:shimmerBar(inner, {
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 2),
		ZIndex = 53,
	})

	if self.logo then
		local image = new("ImageLabel", {
			Parent = inner,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 7, 0.5, 1),
			Size = UDim2.new(0, 13, 0, 13),
			ScaleType = Enum.ScaleType.Fit,
			ImageColor3 = WHITE,
			ImageTransparency = 0,
			ZIndex = 53,
		})
		loadLogo(image, self.logo)
	end

	local leftPad = self.logo and 26 or 9
	local extraPad = self.logo and 40 or 22
	local label = self:label(inner, mark.text, {
		Position = UDim2.new(0, leftPad, 0, 1),
		Size = UDim2.new(1, -(leftPad + 8), 1, -1),
		ZIndex = 53,
	})

	local function resizeWatermark()
		outline.Size = UDim2.new(0, math.ceil(label.TextBounds.X) + extraPad, 0, 28)
	end
	resizeWatermark()
	self:connect(label:GetPropertyChangedSignal("TextBounds"), resizeWatermark)

	local wmFrom, wmStart, wmDragging
	self:drag(hitbox(inner, 54), function(input)
		if not self.open then
			wmDragging = false
			return
		end
		wmDragging = true
		wmFrom, wmStart = input.Position, outline.Position
	end, function(input)
		if not wmDragging or not self.open then return end
		local d = input.Position - wmFrom
		outline.Position = UDim2.new(wmStart.X.Scale, wmStart.X.Offset + d.X, wmStart.Y.Scale, wmStart.Y.Offset + d.Y)
	end)

	function mark:set(text)
		self.live = false
		label.Text = text
	end

	function mark:update(content)
		local keys, parts = {}, {}
		for key in pairs(content) do table.insert(keys, key) end
		table.sort(keys)
		for _, key in ipairs(keys) do table.insert(parts, key .. ":" .. tostring(content[key])) end
		self:set(table.concat(parts, "  /  "))
	end

	function mark:updateside(side)
		local data = SIDES[(string.gsub(string.lower(side), "%s", ""))]
		if data then
			outline.AnchorPoint, outline.Position = data[1], data[2]
		end
	end

	function mark:toggle(state)
		outline.Visible = state
	end

	local frames, elapsed = 0, 0
	local function onWatermarkStep(dt)
		frames += 1
		elapsed += dt
		if elapsed < 0.5 or not mark.live then return end
		local ok, ping = pcall(function()
			return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		label.Text = string.format("%s  /  fps:%d  /  %dms  /  %s",
			mark.text, math.floor(frames / elapsed + 0.5), ok and math.floor(ping) or 0, os.date("%H:%M:%S"))
		frames, elapsed = 0, 0
	end
	self:connect(RunService.RenderStepped, onWatermarkStep)

	return mark
end

function Library:notify(props)
	if not self.toasts then
		self.toasts = frame(self.screen, {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 16, 0.45, 0),
			Size = UDim2.new(0, 270, 0.5, 0),
		})
		list(self.toasts, 8)
	end
	self.order = (self.order or 0) + 1
	local description = props.description or props.Description or ""
	local lines = math.max(1, math.ceil(#description / 36))
	local slot = frame(self.toasts, {
		BackgroundTransparency = 1,
		LayoutOrder = self.order,
		Size = UDim2.new(1, 0, 0, 32 + lines * (self.textsize + 3)),
	})
	local card = bordered(slot, DARK, LINE, { Position = UDim2.new(-1.2, 0, 0, 0), ZIndex = 60 })
	self:shimmerBar(card, { Size = UDim2.new(1, 0, 0, 2), ZIndex = 61 })
	self:label(card, props.title or props.Title or self.name, {
		Position = UDim2.new(0, 9, 0, 5),
		Size = UDim2.new(1, -14, 0, 18),
		ZIndex = 61,
	})
	self:label(card, description, {
		Position = UDim2.new(0, 9, 0, 24),
		Size = UDim2.new(1, -14, 1, -28),
		TextColor3 = MUTED,
		ZIndex = 61,
		TextWrapped = true,
		TextYAlignment = "Top",
	})
	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Sine), { Position = UDim2.new(0, 0, 0, 0) }):Play()
	task.delay(props.duration or props.Duration or 5, function()
		TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Sine), { Position = UDim2.new(-1.2, 0, 0, 0) }):Play()
		task.wait(0.3)
		slot:Destroy()
	end)
end

function Library:loader(props)
	local outline = bordered(self.screen, BLACK, BLACK, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 290, 0, 102),
		ZIndex = 80,
	})
	local back = bordered(outline, DARK, LINE, {
		Position = UDim2.new(0, 3, 0, 3),
		Size = UDim2.new(1, -6, 1, -6),
		ZIndex = 81,
	})
	self:shimmerBar(back, { Size = UDim2.new(1, 0, 0, 2), ZIndex = 83 })

	local function line(text, y, color)
		self:label(back, text, {
			Position = UDim2.new(0, 0, 0, y),
			Size = UDim2.new(1, 0, 0, 20),
			TextXAlignment = "Center",
			TextColor3 = color or WHITE,
			ZIndex = 82,
		})
	end
	line(props.name or "Loader", 6, self.accent)
	line("Script: " .. (props.scriptname or "Universal"), 24, MUTED)

	self.outline.Visible = false
	for index, item in ipairs({ { "login", props.login }, { "close", props.close } }) do
		local box = panel(back, {
			Position = UDim2.new(0.2, 0, 0, 26 + index * 22),
			Size = UDim2.new(0.6, 0, 0, 19),
			ZIndex = 82,
		})
		self:label(box, item[1], { TextXAlignment = "Center", ZIndex = 83 })
		self:connect(hitbox(box, 84).MouseButton1Click, function()
			outline:Destroy()
			self.outline.Visible = item[1] == "login"
			if item[2] then item[2]() end
		end)
	end
end

local function layoutTabs(group)
	local count = math.max(#group, 1)
	for _, tab in ipairs(group) do
		tab.holder.Size = UDim2.new(1 / count, 0, 1, 0)
	end
end

local function addTab(window, group, bar, name, content)
	local holder = frame(bar, {
		BackgroundColor3 = BASE,
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 75, 1, 0),
		ZIndex = 2,
	})
	holder.LayoutOrder = #bar:GetChildren()

	local lbl = window:label(holder, name, {
		TextXAlignment = "Center",
		TextColor3 = MUTED,
		ZIndex = 3,
	})
	local underline = window:shimmerBar(holder, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(0.82, 0, 0, 2),
		Visible = false,
		ZIndex = 4,
	})
	local click = hitbox(holder, 5)

	local tab = { holder = holder, label = lbl, underline = underline, content = content }
	table.insert(group, tab)
	layoutTabs(group)

	function tab.select()
		window:closepopups()
		for _, other in ipairs(group) do
			local active = other == tab
			other.content.Visible = active
			other.holder.BackgroundTransparency = active and 0 or 1
			other.holder.BackgroundColor3 = RAISED
			other.label.TextColor3 = active and WHITE or MUTED
			other.underline.Visible = active
		end
	end

	window:connect(click.MouseButton1Click, tab.select)
	content.Visible = false
	if #group == 1 then tab.select() end
	return tab
end

function Library:page(props)
	local holder = frame(self.body, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
	})
	local page = setmetatable({ window = self }, Page)
	for side, x in pairs({ left = 0, right = 1 }) do
		page[side] = new("ScrollingFrame", {
			Parent = holder,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(x, 0),
			Position = UDim2.new(x, 0, 0, 0),
			Size = UDim2.new(0.5, -5, 1, 0),
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = "Y",
			ScrollBarThickness = 0,
		})
		list(page[side], 10)
	end
	page.tab = addTab(self, self.pages, self.tabbar, props.name or "page", holder)
	return page
end

function Page:openpage()
	self.tab.select()
end

-- Section shell with "• Title ──────────" shimmering header
local function sectionShell(page, props)
	local window = page.window
	local column = page[string.lower(props.side or "left")]
	local holder = bordered(column, BASE, LINE, {
		Size = UDim2.new(1, 0, 0, props.size or 200),
	})
	holder.LayoutOrder = #column:GetChildren()

	local header = frame(holder, {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 4),
		Size = UDim2.new(1, -16, 0, 18),
	})

	local dot = frame(header, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(0, 2, 0, 2),
		BackgroundColor3 = window.accent,
	})
	window:paint(function(c) dot.BackgroundColor3 = c end)

	local title = window:label(header, props.name or "section", {
		Position = UDim2.new(0, 6, 0, 0),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		TextColor3 = WHITE,
	})

	local line = window:shimmerBar(header, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 60, 0.5, 0),
		Size = UDim2.new(1, -60, 0, 1),
	})

	local function updateLine()
		local w = math.ceil(title.TextBounds.X) + 12
		line.Position = UDim2.new(0, w, 0.5, 0)
		line.Size = UDim2.new(1, -w, 0, 1)
	end
	updateLine()
	window:connect(title:GetPropertyChangedSignal("TextBounds"), updateLine)

	return holder
end

local function makeContent(window, parent, top)
	local content = new("ScrollingFrame", {
		Parent = parent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 8, 0, top),
		Size = UDim2.new(1, -16, 1, -top - 6),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = "Y",
		ScrollBarThickness = 0,
	})
	list(content, 6)
	return setmetatable({ window = window, content = content, count = 0 }, Section)
end

function Page:section(props)
	return makeContent(self.window, sectionShell(self, props), 24)
end

function Page:multisection(props)
	local outline = sectionShell(self, props)
	local bar = bordered(outline, DARK, LINE_SOFT, {
		Position = UDim2.new(0, 8, 0, 24),
		Size = UDim2.new(1, -16, 0, 20),
	})
	list(bar, 0, "Horizontal")
	return setmetatable({ window = self.window, outline = outline, bar = bar, tabs = {} }, Multi)
end

function Multi:section(props)
	local section = makeContent(self.window, self.outline, 50)
	addTab(self.window, self.tabs, self.bar, props.name or "tab", section.content)
	return section
end

function Section:row(height)
	self.count += 1
	return frame(self.content, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = self.count,
	})
end

function Section:element(props, value, render)
	local element = { value = value }
	function element:set(new_value, silent)
		self.value = new_value
		render(new_value)
		if not silent and props.callback then
			task.spawn(props.callback, new_value)
		end
	end
	function element:get()
		return self.value
	end
	render(value)
	if props.pointer then
		self.window.flags[props.pointer] = element
	end
	return element
end

function Section:toggle(props)
	local window = self.window
	local row = self:row(16)
	local box = bordered(row, INPUT_BG, LINE, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(0, 11, 0, 11),
	})
	local fill = frame(box, {
		Position = UDim2.new(0, 1, 0, 1),
		Size = UDim2.new(1, -2, 1, -2),
		BackgroundColor3 = window.accent,
		Visible = false,
	})
	gradient(fill, Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 180, 195))

	local lbl = window:label(row, props.name or "toggle", {
		Position = UDim2.new(0, 18, 0, 0),
		Size = UDim2.new(1, -18, 1, 0),
	})
	local on = props.def == true
	local function draw()
		fill.Visible = on
		fill.BackgroundColor3 = window.accent
		lbl.TextColor3 = on and WHITE or MUTED
	end
	local element = self:element(props, on, function(v)
		on = v == true
		draw()
	end)
	window:paint(draw)
	window:connect(hitbox(row).MouseButton1Click, function()
		element:set(not element.value)
	end)
	return element
end

function Section:button(props)
	local window = self.window
	local row = self:row(20)
	local box = panel(row)
	window:label(row, props.name or "button", { TextXAlignment = "Center", ZIndex = 2 })
	window:connect(hitbox(row).MouseButton1Click, function()
		box.BorderColor3 = window.accent
		task.delay(0.12, function() box.BorderColor3 = LINE end)
		if props.callback then task.spawn(props.callback) end
	end)
end

function Section:slider(props)
	local window = self.window
	local min, max = props.min or 0, props.max or 100
	local suffix = props.measurement or ""
	local row = self:row(28)

	window:label(row, props.name or "slider", {
		Size = UDim2.new(0.7, 0, 0, 14),
		TextColor3 = WHITE,
	})
	local valueLabel = window:label(row, "", {
		Size = UDim2.new(1, 0, 0, 14),
		TextXAlignment = "Right",
		TextColor3 = MUTED,
	})

	local track = bordered(row, INPUT_BG, LINE, {
		Position = UDim2.new(0, 0, 0, 17),
		Size = UDim2.new(1, 0, 0, 9),
	})
	local bar = frame(track, {
		ZIndex = 2,
		Size = UDim2.new(0, 0, 1, 0),
	})
	gradient(bar, Color3.fromRGB(255, 255, 255), Color3.fromRGB(175, 175, 195))
	window:paint(function(c) bar.BackgroundColor3 = c end)

	local function clean(v)
		v = math.clamp(tonumber(v) or min, min, max)
		if props.rounding == false then
			return math.floor(v * 100 + 0.5) / 100
		end
		return math.floor(v + 0.5)
	end

	local element = self:element(props, clean(props.def or min), function(v)
		bar.Size = UDim2.new(max > min and (v - min) / (max - min) or 0, 0, 1, 0)
		valueLabel.Text = tostring(v) .. suffix
	end)

	local set = element.set
	function element:set(v, silent)
		set(self, clean(v), silent)
	end

	local function move(input)
		local alpha = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		element:set(min + (max - min) * alpha)
	end
	window:drag(hitbox(row), move, move)
	return element
end

local function chooser(section, props, mode)
	local window = section.window
	local options = props.options or {}
	local row = section:row(35)
	window:label(row, props.name or mode, { Size = UDim2.new(1, 0, 0, 14) })
	local box = bordered(row, INPUT_BG, LINE, { Position = UDim2.new(0, 0, 0, 16), Size = UDim2.new(1, 0, 0, 19) })
	local shown = window:label(box, "", {
		Position = UDim2.new(0, 6, 0, 0),
		Size = UDim2.new(1, -22, 1, 0),
		ZIndex = 2,
		ClipsDescendants = true,
	})
	local sign = window:label(box, "+", {
		Position = UDim2.new(0, -6, 0, 0),
		TextXAlignment = "Right",
		TextColor3 = MUTED,
		ZIndex = 2,
	})

	local visible = math.clamp(#options, 1, props.max or 4)
	local menu = new("ScrollingFrame", {
		Parent = row,
		Visible = false,
		ZIndex = 20,
		BackgroundColor3 = INPUT_BG,
		BorderColor3 = LINE,
		Position = UDim2.new(0, 0, 0, 36),
		Size = UDim2.new(1, 0, 0, visible * 18),
		CanvasSize = UDim2.new(0, 0, 0, #options * 18),
		ScrollBarThickness = 2,
	})
	list(menu, 0)

	local start = props.def
	if mode == "multibox" then
		start = table.clone(props.def or {})
	end

	local titles = {}
	local current = start or (options[1] or "")
	local function selected(option)
		if mode == "multibox" then
			return type(current) == "table" and table.find(current, option) ~= nil
		end
		return mode == "dropdown" and current == option
	end
	local function draw()
		for option, title in pairs(titles) do
			title.TextColor3 = selected(option) and window.accent or MUTED
		end
	end

	local element = section:element(props, start or (options[1] or ""), function(v)
		current = v
		if mode == "multibox" then
			shown.Text = table.concat(v, ", ")
		else
			shown.Text = mode == "buttonbox" and "select..." or tostring(v)
		end
		draw()
	end)

	local function close()
		menu.Visible = false
		sign.Text = "+"
	end
	table.insert(window.popups, { holder = menu, close = close })

	for index, option in ipairs(options) do
		local item = new("TextButton", {
			Parent = menu,
			Text = "",
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 18),
			ZIndex = 21,
		})
		titles[option] = window:label(item, option, { Position = UDim2.new(0, 6, 0, 0), ZIndex = 21 })
		window:connect(item.MouseButton1Click, function()
			if mode == "multibox" then
				local picked = table.clone(element.value)
				local at = table.find(picked, option)
				if at then table.remove(picked, at) else table.insert(picked, option) end
				element:set(picked)
			else
				element:set(option)
				close()
			end
		end)
	end
	window:paint(draw)

	window:connect(hitbox(box, 4).MouseButton1Click, function()
		window:closepopups(menu)
		menu.Visible = not menu.Visible
		sign.Text = menu.Visible and "-" or "+"
	end)
	return element
end

function Section:dropdown(props) return chooser(self, props, "dropdown") end
function Section:multibox(props) return chooser(self, props, "multibox") end
function Section:buttonbox(props) return chooser(self, props, "buttonbox") end

local function input_box(window, parent, props, placeholder, zindex)
	props = props or {}
	props.ZIndex = zindex
	local box = bordered(parent, INPUT_BG, LINE, props)
	local input = window:label(box, "", {
		ClassName = "TextBox",
		Position = UDim2.new(0, 6, 0, 0),
		Size = UDim2.new(1, -12, 1, 0),
		PlaceholderText = placeholder,
		PlaceholderColor3 = MUTED,
		ClearTextOnFocus = false,
		ZIndex = zindex + 1,
	})
	window:connect(input.Focused, function() box.BorderColor3 = window.accent end)
	window:connect(input.FocusLost, function() box.BorderColor3 = LINE end)
	return input
end

function Section:textbox(props)
	local window = self.window
	local row = self:row(35)
	window:label(row, props.name or "textbox", { Size = UDim2.new(1, 0, 0, 14) })
	local input = input_box(window, row, {
		Position = UDim2.new(0, 0, 0, 16),
		Size = UDim2.new(1, 0, 0, 19),
	}, props.placeholder or "", 1)
	local element = self:element(props, props.def or "", function(v) input.Text = tostring(v) end)
	window:connect(input.FocusLost, function() element:set(input.Text) end)
	return element
end

function Section:keybind(props)
	local window = self.window
	local row = self:row(16)
	window:label(row, props.name or "keybind")
	local text = window:label(row, "", {
		TextXAlignment = "Right",
		TextColor3 = MUTED,
		ZIndex = 2,
	})
	local waiting = false

	local def = props.def and props.def.Name or "None"
	local element = self:element(props, def, function(v)
		text.Text = "[" .. string.lower(tostring(v)) .. "]"
	end)

	local click = hitbox(row)
	window:connect(click.MouseButton1Click, function()
		waiting = true
		text.Text = "[...]"
		text.TextColor3 = window.accent
	end)
	window:connect(click.MouseButton2Click, function()
		waiting = false
		text.TextColor3 = MUTED
		element:set("None")
	end)
	window:connect(UserInputService.InputBegan, function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if waiting then
			waiting = false
			text.TextColor3 = MUTED
			element:set(input.KeyCode.Name)
		elseif not processed and input.KeyCode.Name == element.value and props.onpress then
			task.spawn(props.onpress)
		end
	end)
	return element
end

function Section:colorpicker(props)
	local window = self.window
	local row = self:row(16)
	window:label(row, props.name or "color")

	local swatch = bordered(row, INPUT_BG, LINE, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0, 24, 0, 11),
	})
	local fill = frame(swatch, {
		Position = UDim2.new(0, 1, 0, 1),
		Size = UDim2.new(1, -2, 1, -2),
	})
	gradient(fill, Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 200))

	local popup = bordered(row, DARK, LINE, {
		Position = UDim2.new(0, 0, 1, 5),
		Size = UDim2.new(1, 0, 0, 158),
		ZIndex = 30,
	})
	popup.Visible = false
	local square = frame(popup, { Position = UDim2.new(0, 5, 0, 5), Size = UDim2.new(1, -28, 0, 120), ZIndex = 31 })
	local white = frame(square, { BackgroundColor3 = Color3.fromRGB(255, 255, 255), Size = UDim2.new(1, 0, 1, 0), ZIndex = 32 })
	new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
	local shade = frame(square, { BackgroundColor3 = BLACK, Size = UDim2.new(1, 0, 1, 0), ZIndex = 33 })
	new("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90, Parent = shade })
	local cursor = bordered(square, WHITE, BLACK, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 6, 0, 6), ZIndex = 34 })

	local hue = frame(popup, {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -5, 0, 5),
		Size = UDim2.new(0, 12, 0, 120),
		ZIndex = 31,
	})
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i % 6) / 6, 1, 1)))
	end
	new("UIGradient", { Color = ColorSequence.new(keys), Rotation = 90, Parent = hue })
	local marker = bordered(hue, WHITE, BLACK, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 4, 0, 4), ZIndex = 32 })

	local hex = input_box(window, popup, { Position = UDim2.new(0, 5, 0, 131), Size = UDim2.new(1, -10, 0, 20) }, "#RRGGBB", 31)

	local h, s, v = 0, 0, 1
	local function draw()
		local color = Color3.fromHSV(h, s, v)
		fill.BackgroundColor3 = color
		square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		cursor.Position = UDim2.new(s, 0, 1 - v, 0)
		marker.Position = UDim2.new(0.5, 0, h, 0)
		hex.Text = string.format("#%02X%02X%02X",
			math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
	end

	local start = props.def or WHITE
	h, s, v = start:ToHSV()
	local internal = false
	local element = self:element(props, start, function(color)
		if not internal then h, s, v = color:ToHSV() end
		draw()
	end)
	local function push()
		internal = true
		element:set(Color3.fromHSV(h, s, v))
		internal = false
	end

	local function ratio(position, origin, size)
		return math.clamp((position - origin) / math.max(size, 1), 0, 1)
	end
	local function pickSquare(input)
		s = ratio(input.Position.X, square.AbsolutePosition.X, square.AbsoluteSize.X)
		v = 1 - ratio(input.Position.Y, square.AbsolutePosition.Y, square.AbsoluteSize.Y)
		push()
	end
	local function pickHue(input)
		h = ratio(input.Position.Y, hue.AbsolutePosition.Y, hue.AbsoluteSize.Y)
		push()
	end
	window:drag(hitbox(square, 35), pickSquare, pickSquare)
	window:drag(hitbox(hue, 35), pickHue, pickHue)

	window:connect(hex.FocusLost, function()
		local r, g, b = string.match(hex.Text, "^#?(%x%x)(%x%x)(%x%x)$")
		if r then
			element:set(Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)))
		else
			draw()
		end
	end)

	table.insert(window.popups, { holder = popup, close = function() popup.Visible = false end })
	window:connect(hitbox(row).MouseButton1Click, function()
		window:closepopups(popup)
		popup.Visible = not popup.Visible
	end)
	return element
end

function Library:saveconfig()
	local data = {}
	for pointer, element in pairs(self.flags) do
		local value = element.value
		if typeof(value) == "Color3" then
			value = { color = { value.R, value.G, value.B } }
		end
		data[pointer] = value
	end
	return HttpService:JSONEncode(data)
end

function Library:loadconfig(json)
	local ok, data = pcall(function() return HttpService:JSONDecode(json) end)
	if not ok or type(data) ~= "table" then return false end
	for pointer, value in pairs(data) do
		local element = self.flags[pointer]
		if element then
			if type(value) == "table" and value.color then
				value = Color3.new(value.color[1], value.color[2], value.color[3])
			end
			element:set(value)
		end
	end
	return true
end

local function memory()
	local files = {}
	return {
		list = function()
			local names = {}
			for name in pairs(files) do table.insert(names, name) end
			table.sort(names)
			return names
		end,
		read = function(name) return files[name] end,
		write = function(name, data) files[name] = data end,
		delete = function(name) files[name] = nil end,
	}
end

function Section:configloader()
	local window = self.window
	local storage = window.storage or memory()
	local typed = self:textbox({ name = "config name", placeholder = "Name" })
	local holder = self:row(36)
	local picker, refresh_value

	local function refresh(select)
		if picker then picker:Destroy() end
		picker = frame(holder, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0) })
		local scratch = setmetatable({ window = window, content = picker, count = 0 }, Section)
		local names = storage.list()
		local chosen = select or names[1] or "none"
		refresh_value = scratch:dropdown({ name = "saved configs", options = names, def = chosen })
	end
	refresh()

	local function chosen()
		local name = refresh_value.value
		if table.find(storage.list(), name) then return name end
		window:notify({ description = "No config selected" })
		return nil
	end

	self:button({ name = "Create", callback = function()
		local name = typed.value
		if #name < 1 then
			window:notify({ description = "Type a config name first" })
			return
		end
		storage.write(name, window:saveconfig())
		refresh(name)
	end })
	self:button({ name = "Save", callback = function()
		local name = chosen()
		if name then storage.write(name, window:saveconfig()) end
	end })
	self:button({ name = "Load", callback = function()
		local name = chosen()
		if name then window:loadconfig(storage.read(name)) end
	end })
	self:button({ name = "Delete", callback = function()
		local name = chosen()
		if name then
			storage.delete(name)
			refresh()
		end
	end })
end

return Library
