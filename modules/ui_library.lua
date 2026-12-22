return (function()
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local Library = { Version = "3.0-ImGui", _ActiveWindow = nil }

local THEMES = {
	["Matcha"]                  = { Accent = Color3.fromRGB(158, 228, 147), AccentText = Color3.fromRGB(14, 22, 14) },
	["Monochrome"]              = { Accent = Color3.fromRGB(244, 244, 245), AccentText = Color3.fromRGB(17, 17, 19) },
	["Purple & Black (Default)"]= { Accent = Color3.fromRGB(244, 244, 245), AccentText = Color3.fromRGB(17, 17, 19) },
	["Cyan & Black"]            = { Accent = Color3.fromRGB(56, 189, 248),  AccentText = Color3.fromRGB(12, 16, 22) },
	["Red & Black"]             = { Accent = Color3.fromRGB(248, 113, 113), AccentText = Color3.fromRGB(18, 12, 12) },
	["Midnight"]                = { Accent = Color3.fromRGB(129, 140, 248), AccentText = Color3.fromRGB(14, 14, 22) },
	["OLED"]                    = { Accent = Color3.fromRGB(255, 255, 255), AccentText = Color3.fromRGB(0, 0, 0) },
	["Neon"]                    = { Accent = Color3.fromRGB(74, 222, 128),  AccentText = Color3.fromRGB(10, 18, 12) },
	["Forest"]                  = { Accent = Color3.fromRGB(52, 211, 153),  AccentText = Color3.fromRGB(10, 18, 14) },
	["Gold"]                    = { Accent = Color3.fromRGB(250, 204, 21),  AccentText = Color3.fromRGB(18, 16, 10) },
	["Light Theme"]             = { Accent = Color3.fromRGB(228, 228, 231), AccentText = Color3.fromRGB(24, 24, 27) },
}

local C = {
	Card       = Color3.fromRGB(17, 17, 20),
	CardAlt    = Color3.fromRGB(28, 28, 32),
	CardHover  = Color3.fromRGB(36, 36, 41),
	Border     = Color3.fromRGB(40, 40, 46),
	Text       = Color3.fromRGB(244, 244, 245),
	TextMuted  = Color3.fromRGB(156, 163, 175),
	TextDim    = Color3.fromRGB(107, 114, 128),
	SwitchOff  = Color3.fromRGB(45, 45, 52),
	Accent     = Color3.fromRGB(158, 228, 147),
	AccentText = Color3.fromRGB(14, 22, 14),
}

local ICON_GLYPHS = {
	speed = "", gps_fixed = "", build = "", settings = "",
	visibility = "", shield = "", terminal = "", flash_on = "",
	home = "", check = "", bell = "", info = "",
	file_download = "", settings_applications = "", folder = "",
}

local function tw(obj, dur, props)
	local ok, t = pcall(TweenService.Create, TweenService, obj, TweenInfo.new(dur or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	if ok and t then t:Play() end
	return t
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = parent
	return c
end

local function stroke(parent, col, th, tr)
	local s = Instance.new("UIStroke")
	s.Color = col or C.Border
	s.Thickness = th or 1
	s.Transparency = tr or 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function pad(parent, t, b, l, r)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t or 0)
	p.PaddingBottom = UDim.new(0, b or 0)
	p.PaddingLeft = UDim.new(0, l or 0)
	p.PaddingRight = UDim.new(0, r or 0)
	p.Parent = parent
	return p
end

local function listLayout(parent, gap, dir, hAlign, vAlign)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, gap or 6)
	l.FillDirection = dir or Enum.FillDirection.Vertical
	l.HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left
	l.VerticalAlignment = vAlign or Enum.VerticalAlignment.Top
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function Library:CreateWindow(cfg)
	cfg = cfg or {}
	local W = {
		Tabs = {},
		Logger = cfg.Logger,
		Theme = "Matcha",
		_toggleKey = cfg.Keybind or Enum.KeyCode.RightShift,
		_visible = true,
		_accentListeners = {},
		_conns = {},
	}

	local parentGui = nil
	pcall(function()
		if gethui then parentGui = gethui() end
	end)
	if not parentGui then
		pcall(function() parentGui = CoreGui end)
	end
	if not parentGui then
		parentGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	end

	pcall(function()
		local old = parentGui:FindFirstChild("DexecHub_ImGui")
		if old then old:Destroy() end
	end)

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DexecHub_ImGui"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = parentGui

	-- Root container (centered, draggable via top navbar)
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 26)
	root.Size = UDim2.new(0, 760, 0, 600)
	root.Parent = screenGui

	-- Top Floating Pill Navbar
	local topRow = Instance.new("Frame")
	topRow.Name = "TopRow"
	topRow.BackgroundTransparency = 1
	topRow.AnchorPoint = Vector2.new(0.5, 0)
	topRow.Position = UDim2.new(0.5, 0, 0, 0)
	topRow.Size = UDim2.new(1, 0, 0, 36)
	topRow.Parent = root

	local navPill = Instance.new("Frame")
	navPill.Name = "NavPill"
	navPill.AnchorPoint = Vector2.new(0.5, 0.5)
	navPill.Position = UDim2.new(0.5, 0, 0.5, 0)
	navPill.Size = UDim2.new(0, 0, 0, 34)
	navPill.AutomaticSize = Enum.AutomaticSize.X
	navPill.BackgroundColor3 = C.Card
	navPill.BackgroundTransparency = 0.06
	navPill.Parent = topRow
	corner(navPill, 17)
	stroke(navPill, C.Border, 1, 0.2)
	pad(navPill, 4, 4, 8, 8)
	listLayout(navPill, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	-- Dragging by navPill
	do
		local dragging, dragStart, startPos = false, nil, nil
		navPill.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				dragStart = inp.Position
				startPos = root.Position
			end
		end)
		table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
			if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = inp.Position - dragStart
				root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end))
		table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end))
	end

	-- SubTab Pill Bar (centered below TopRow)
	local subTabBar = Instance.new("Frame")
	subTabBar.Name = "SubTabBar"
	subTabBar.AnchorPoint = Vector2.new(0.5, 0)
	subTabBar.Position = UDim2.new(0.5, 0, 0, 42)
	subTabBar.Size = UDim2.new(0, 0, 0, 26)
	subTabBar.AutomaticSize = Enum.AutomaticSize.X
	subTabBar.BackgroundColor3 = C.Card
	subTabBar.BackgroundTransparency = 0.06
	subTabBar.Visible = false
	subTabBar.Parent = root
	corner(subTabBar, 13)
	stroke(subTabBar, C.Border, 1, 0.25)
	pad(subTabBar, 3, 3, 4, 4)
	listLayout(subTabBar, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	-- Content Scrolling Area (below subTabBar)
	local contentArea = Instance.new("ScrollingFrame")
	contentArea.Name = "ContentArea"
	contentArea.BackgroundTransparency = 1
	contentArea.BorderSizePixel = 0
	contentArea.Position = UDim2.new(0, 0, 0, 76)
	contentArea.Size = UDim2.new(1, 0, 1, -142)
	contentArea.CanvasSize = UDim2.new(0, 0, 0, 0)
	contentArea.AutomaticCanvasSize = Enum.AutomaticSize.Y
	contentArea.ScrollBarThickness = 3
	contentArea.ScrollBarImageColor3 = C.Border
	contentArea.Parent = root

	-- Bottom Mini Dock (anchored to actual bottom of screen, never in the middle)
	local dock = Instance.new("Frame")
	dock.Name = "BottomDock"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -14)
	dock.Size = UDim2.new(0, 0, 0, 32)
	dock.AutomaticSize = Enum.AutomaticSize.X
	dock.BackgroundColor3 = C.Card
	dock.BackgroundTransparency = 0.08
	dock.Parent = screenGui
	corner(dock, 17)
	stroke(dock, C.Border, 1, 0.2)
	pad(dock, 0, 0, 14, 14)
	listLayout(dock, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	local dockTitle = Instance.new("TextLabel")
	dockTitle.BackgroundTransparency = 1
	dockTitle.AutomaticSize = Enum.AutomaticSize.X
	dockTitle.Size = UDim2.new(0, 0, 1, 0)
	dockTitle.Font = Enum.Font.GothamBold
	dockTitle.TextSize = 12
	dockTitle.TextColor3 = C.Text
	dockTitle.Text = "DexecHub"
	dockTitle.Parent = dock

	local dockHint = Instance.new("TextLabel")
	dockHint.BackgroundTransparency = 1
	dockHint.AutomaticSize = Enum.AutomaticSize.X
	dockHint.Size = UDim2.new(0, 0, 1, 0)
	dockHint.Font = Enum.Font.Gotham
	dockHint.TextSize = 11
	dockHint.TextColor3 = C.TextDim
	dockHint.Text = "RightShift  hide"
	dockHint.Parent = dock

	-- Top-Right FPS & Clock Badge
	local fpsBadge = Instance.new("Frame")
	fpsBadge.Name = "FpsBadge"
	fpsBadge.AnchorPoint = Vector2.new(1, 0)
	fpsBadge.Position = UDim2.new(1, -16, 0, 14)
	fpsBadge.Size = UDim2.new(0, 112, 0, 26)
	fpsBadge.BackgroundColor3 = C.Card
	fpsBadge.BackgroundTransparency = 0.1
	fpsBadge.Parent = screenGui
	corner(fpsBadge, 8)
	stroke(fpsBadge, C.Border, 1, 0.25)

	local fpsLabel = Instance.new("TextLabel")
	fpsLabel.BackgroundTransparency = 1
	fpsLabel.Size = UDim2.new(1, 0, 1, 0)
	fpsLabel.Font = Enum.Font.GothamMedium
	fpsLabel.TextSize = 11
	fpsLabel.TextColor3 = C.TextMuted
	fpsLabel.Text = "60 fps | --:--"
	fpsLabel.Parent = fpsBadge

	do
		local frames, lastT = 0, os.clock()
		table.insert(W._conns, RunService.RenderStepped:Connect(function()
			frames = frames + 1
			local now = os.clock()
			if now - lastT >= 1 then
				local fps = math.floor(frames / (now - lastT) + 0.5)
				frames = 0
				lastT = now
				fpsLabel.Text = string.format("%d fps | %s", fps, os.date("%H:%M"))
			end
		end))
	end

	-- Notifications Container (bottom-right)
	local notifHolder = Instance.new("Frame")
	notifHolder.Name = "Notifications"
	notifHolder.AnchorPoint = Vector2.new(1, 1)
	notifHolder.Position = UDim2.new(1, -16, 1, -16)
	notifHolder.Size = UDim2.new(0, 290, 0, 300)
	notifHolder.BackgroundTransparency = 1
	notifHolder.Parent = screenGui
	listLayout(notifHolder, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)

	-- Floating HUD Toggle Button (bottom-left, draggable)
	local hudBtn = Instance.new("TextButton")
	hudBtn.Name = "HudToggleBtn"
	hudBtn.AnchorPoint = Vector2.new(0, 1)
	hudBtn.Position = UDim2.new(0, 18, 1, -18)
	hudBtn.Size = UDim2.new(0, 88, 0, 32)
	hudBtn.BackgroundColor3 = C.Card
	hudBtn.BackgroundTransparency = 0.08
	hudBtn.Font = Enum.Font.GothamBold
	hudBtn.TextSize = 12
	hudBtn.TextColor3 = C.Text
	hudBtn.Text = "Dexec"
	hudBtn.AutoButtonColor = false
	hudBtn.ZIndex = 50
	hudBtn.Parent = screenGui
	corner(hudBtn, 16)
	stroke(hudBtn, C.Border, 1, 0.2)

	-- Toggle Menu Visibility (RightShift by default)
	local function setMenuVisible(state)
		W._visible = state
		root.Visible = state
		dock.Visible = state
		hudBtn.TextColor3 = state and C.Text or C.TextMuted
	end

	do
		local hudDrag, hudMoved, hudStart, hudPos = false, false, nil, nil
		hudBtn.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				hudDrag = true
				hudMoved = false
				hudStart = inp.Position
				hudPos = hudBtn.Position
			end
		end)
		table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
			if hudDrag and inp.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = inp.Position - hudStart
				if delta.Magnitude > 5 then
					hudMoved = true
					hudBtn.Position = UDim2.new(hudPos.X.Scale, hudPos.X.Offset + delta.X, hudPos.Y.Scale, hudPos.Y.Offset + delta.Y)
				end
			end
		end))
		table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				if hudDrag and not hudMoved then
					setMenuVisible(not W._visible)
				end
				hudDrag = false
			end
		end))
	end

	table.insert(W._conns, UserInputService.InputBegan:Connect(function(inp)
		if UserInputService:GetFocusedTextBox() then return end
		if inp.KeyCode == W._toggleKey then
			setMenuVisible(not W._visible)
		end
	end))

	local function registerAccent(fn)
		table.insert(W._accentListeners, fn)
		pcall(fn, C.Accent, C.AccentText)
	end

	function W:GetIconAsset(name)
		return nil
	end

	W._unloadCallbacks = {}

	local function saveHubConfig()
		pcall(function()
			if writefile then
				local hs = game:GetService("HttpService")
				local data = hs:JSONEncode({
					Theme = W.Theme,
					ToggleKey = W._toggleKey and W._toggleKey.Name or "RightShift",
				})
				writefile("DexecHub_Config.json", data)
			end
		end)
	end

	function W:OnUnload(fn)
		if type(fn) == "function" then
			table.insert(W._unloadCallbacks, fn)
		end
	end

	function W:SetToggleKeybind(key, skipSave)
		if key then
			W._toggleKey = key
			dockHint.Text = tostring(key.Name) .. "  hide"
			if not skipSave then saveHubConfig() end
		end
	end

	function W:SetTheme(themeName, skipSave)
		local th = THEMES[themeName]
		if th then
			W.Theme = themeName
			C.Accent = th.Accent
			C.AccentText = th.AccentText
			for _, fn in ipairs(W._accentListeners) do
				pcall(fn, C.Accent, C.AccentText)
			end
			if not skipSave then saveHubConfig() end
			return true
		end
		return false
	end

	function W:Notify(nc)
		nc = nc or {}
		local dur = nc.Duration or 4
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 58)
		card.BackgroundColor3 = C.Card
		card.BackgroundTransparency = 0.04
		card.ClipsDescendants = true
		card.Parent = notifHolder
		corner(card, 10)
		stroke(card, C.Border, 1, 0.2)

		local tLbl = Instance.new("TextLabel")
		tLbl.BackgroundTransparency = 1
		tLbl.Position = UDim2.new(0, 12, 0, 8)
		tLbl.Size = UDim2.new(1, -24, 0, 16)
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 12
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextColor3 = C.Text
		tLbl.Text = tostring(nc.Title or "DexecHub")
		tLbl.Parent = card

		local mLbl = Instance.new("TextLabel")
		mLbl.BackgroundTransparency = 1
		mLbl.Position = UDim2.new(0, 12, 0, 25)
		mLbl.Size = UDim2.new(1, -24, 0, 26)
		mLbl.Font = Enum.Font.Gotham
		mLbl.TextSize = 11
		mLbl.TextXAlignment = Enum.TextXAlignment.Left
		mLbl.TextYAlignment = Enum.TextYAlignment.Top
		mLbl.TextWrapped = true
		mLbl.TextColor3 = C.TextMuted
		mLbl.Text = tostring(nc.Message or "")
		mLbl.Parent = card

		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = C.Accent
		bar.BorderSizePixel = 0
		bar.Position = UDim2.new(0, 0, 1, -2)
		bar.Size = UDim2.new(1, 0, 0, 2)
		bar.Parent = card

		tw(bar, dur, { Size = UDim2.new(0, 0, 0, 2) })
		task.delay(dur, function()
			if card and card.Parent then card:Destroy() end
		end)
	end

	function W:Toggle()
		setMenuVisible(not W._visible)
	end

	function W:SetFloatingButtonVisible(vis)
		hudBtn.Visible = (vis == true)
	end

	W.Config = {
		Save = function() end,
		Load = function() end,
	}

	function W:Destroy()
		for _, fn in ipairs(W._unloadCallbacks) do
			pcall(fn)
		end
		W._unloadCallbacks = {}
		for _, c in ipairs(W._conns) do
			pcall(function() c:Disconnect() end)
		end
		W._conns = {}
		pcall(function()
			local ad = rawget(_G, "__DexecObsidianAdapter")
			if ad and ad.Unload then ad:Unload() end
		end)
		if screenGui and screenGui.Parent then screenGui:Destroy() end
	end

	_G.__DexecHub_Cleanup = function()
		W:Destroy()
	end

	-- Helper: Build a 2-column page + Group API
	local function makePageAndGroupBuilder()
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Size = UDim2.new(1, 0, 0, 0)
		page.AutomaticSize = Enum.AutomaticSize.Y
		page.Visible = false
		page.Parent = contentArea
		pad(page, 2, 16, 4, 4)

		local cols = Instance.new("Frame")
		cols.BackgroundTransparency = 1
		cols.Size = UDim2.new(1, 0, 0, 200)
		cols.Parent = page

		local leftCol = Instance.new("Frame")
		leftCol.BackgroundTransparency = 1
		leftCol.Position = UDim2.new(0, 0, 0, 0)
		leftCol.Size = UDim2.new(0.49, 0, 0, 0)
		leftCol.AutomaticSize = Enum.AutomaticSize.Y
		leftCol.Parent = cols
		local leftLayout = listLayout(leftCol, 12)

		local rightCol = Instance.new("Frame")
		rightCol.BackgroundTransparency = 1
		rightCol.Position = UDim2.new(0.51, 0, 0, 0)
		rightCol.Size = UDim2.new(0.49, 0, 0, 0)
		rightCol.AutomaticSize = Enum.AutomaticSize.Y
		rightCol.Parent = cols
		local rightLayout = listLayout(rightCol, 12)

		local function syncPageHeight()
			local h = math.max(leftLayout.AbsoluteContentSize.Y, rightLayout.AbsoluteContentSize.Y) + 18
			cols.Size = UDim2.new(1, 0, 0, h)
			page.Size = UDim2.new(1, 0, 0, h)
		end
		leftLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncPageHeight)
		rightLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncPageHeight)

		local groupCount = 0
		local detachedCards = {}
		page:GetPropertyChangedSignal("Visible"):Connect(function()
			for _, dc in ipairs(detachedCards) do
				if dc and dc.Parent then dc.Visible = page.Visible end
			end
		end)

		local function createGroup(gc)
			gc = gc or {}
			groupCount = groupCount + 1
			local targetCol = (gc.Side == "Right" or (gc.Side ~= "Left" and groupCount % 2 == 0)) and rightCol or leftCol

			local card = Instance.new("Frame")
			card.Name = "Group_" .. tostring(gc.Name or groupCount)
			card.BackgroundColor3 = C.Card
			card.BackgroundTransparency = 0.04
			card.Size = UDim2.new(1, 0, 0, 0)
			card.AutomaticSize = Enum.AutomaticSize.Y
			card.Parent = targetCol
			corner(card, 8)
			stroke(card, C.Border, 1, 0.25)
			pad(card, 10, 12, 12, 12)
			listLayout(card, 6)

			local header = Instance.new("TextLabel")
			header.BackgroundTransparency = 1
			header.Size = UDim2.new(1, 0, 0, 18)
			header.Font = Enum.Font.GothamBold
			header.TextSize = 13
			header.TextXAlignment = Enum.TextXAlignment.Left
			header.TextColor3 = C.Text
			header.Text = tostring(gc.Name or "Group")
			header.Active = true
			header.Parent = card
			local divider = Instance.new("Frame")
			divider.BackgroundColor3 = C.Border
			divider.BackgroundTransparency = 0.35
			divider.BorderSizePixel = 0
			divider.Size = UDim2.new(1, 0, 0, 1)
			divider.Parent = card

			-- Drag card freely anywhere on screen by holding its header
			do
				local dragging, detached, dragStart, startPos = false, false, nil, nil
				header.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = true
						dragStart = inp.Position
						if not detached then
							local absPos = card.AbsolutePosition
							local absSize = card.AbsoluteSize
							local rootPos = root.AbsolutePosition
							detached = true
							card.Size = UDim2.new(0, absSize.X, 0, 0)
							card.Position = UDim2.new(0, absPos.X - rootPos.X, 0, absPos.Y - rootPos.Y)
							card.ZIndex = 20
							card.Parent = root
							card.Visible = page.Visible
							table.insert(detachedCards, card)
						end
						startPos = card.Position
					end
				end)
				table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
					if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
						local delta = inp.Position - dragStart
						card.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
					end
				end))
				table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = false
					end
				end))
			end

			local G = { _card = card }

			function G:CreateLabel(c)
				c = c or {}
				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, 0, 0, 0)
				lbl.AutomaticSize = Enum.AutomaticSize.Y
				lbl.Font = Enum.Font.Gotham
				lbl.TextSize = 11
				lbl.TextWrapped = true
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.TextMuted
				lbl.Text = tostring(c.Text or c.Name or "")
				lbl.Parent = card
				local obj = {}
				function obj:Set(t) lbl.Text = tostring(t or "") end
				return obj
			end

			function G:CreateParagraph(c)
				c = c or {}
				local box = Instance.new("Frame")
				box.BackgroundColor3 = C.CardAlt
				box.Size = UDim2.new(1, 0, 0, 0)
				box.AutomaticSize = Enum.AutomaticSize.Y
				box.Parent = card
				corner(box, 8)
				pad(box, 8, 8, 10, 10)
				listLayout(box, 4)

				local tLbl = Instance.new("TextLabel")
				tLbl.BackgroundTransparency = 1
				tLbl.Size = UDim2.new(1, 0, 0, 14)
				tLbl.Font = Enum.Font.GothamBold
				tLbl.TextSize = 11
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextColor3 = C.Text
				tLbl.Text = tostring(c.Title or "")
				tLbl.Visible = (c.Title ~= nil and c.Title ~= "")
				tLbl.Parent = box

				local cLbl = Instance.new("TextLabel")
				cLbl.BackgroundTransparency = 1
				cLbl.Size = UDim2.new(1, 0, 0, 0)
				cLbl.AutomaticSize = Enum.AutomaticSize.Y
				cLbl.Font = Enum.Font.Gotham
				cLbl.TextSize = 11
				cLbl.TextWrapped = true
				cLbl.TextXAlignment = Enum.TextXAlignment.Left
				cLbl.TextColor3 = C.TextMuted
				cLbl.Text = tostring(c.Content or "")
				cLbl.Parent = box

				local obj = {}
				function obj:Set(newCfg)
					if type(newCfg) == "table" then
						if newCfg.Title ~= nil then
							tLbl.Text = tostring(newCfg.Title)
							tLbl.Visible = (tLbl.Text ~= "")
						end
						if newCfg.Content ~= nil then cLbl.Text = tostring(newCfg.Content) end
					elseif type(newCfg) == "string" then
						cLbl.Text = newCfg
					end
				end
				return obj
			end

			function G:CreateToggle(c)
				c = c or {}
				local state = (c.Default == true)
				local row = Instance.new("TextButton")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 22)
				row.Text = ""
				row.AutoButtonColor = false
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, -44, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Toggle")
				lbl.Parent = row

				local pill = Instance.new("Frame")
				pill.AnchorPoint = Vector2.new(1, 0.5)
				pill.Position = UDim2.new(1, 0, 0.5, 0)
				pill.Size = UDim2.new(0, 30, 0, 16)
				pill.BackgroundColor3 = state and C.Accent or C.SwitchOff
				pill.Parent = row
				corner(pill, 8)

				local knob = Instance.new("Frame")
				knob.AnchorPoint = Vector2.new(0, 0.5)
				knob.Position = state and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
				knob.Size = UDim2.new(0, 12, 0, 12)
				knob.BackgroundColor3 = state and C.AccentText or C.Text
				knob.Parent = pill
				corner(knob, 6)

				local function render()
					tw(pill, 0.14, { BackgroundColor3 = state and C.Accent or C.SwitchOff })
					tw(knob, 0.14, {
						Position = state and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
						BackgroundColor3 = state and C.AccentText or C.Text,
					})
				end

				registerAccent(function()
					pill.BackgroundColor3 = state and C.Accent or C.SwitchOff
					knob.BackgroundColor3 = state and C.AccentText or C.Text
				end)

				local function setVal(v, fire)
					state = (v == true)
					render()
					if fire ~= false and c.Callback then
						task.spawn(function()
							local ok, err = pcall(c.Callback, state)
							if not ok then
								if W.Logger then W.Logger:Log("ERROR", "Toggle", tostring(c.Name) .. ": " .. tostring(err)) end
								W:Notify({ Title = "Toggle Error", Message = tostring(err):sub(1, 60), Duration = 3 })
							end
						end)
					end
				end

				row.MouseButton1Click:Connect(function() setVal(not state, true) end)
				if c.RightClickCallback then
					row.MouseButton2Click:Connect(function() pcall(c.RightClickCallback, state) end)
				end
				local obj = {}
				function obj:Set(v, fire) setVal(v, fire) end
				function obj:SetValue(v) setVal(v, true) end
				function obj:Get() return state end
				return obj
			end

			function G:CreateSlider(c)
				c = c or {}
				local minV = c.Min or 0
				local maxV = c.Max or 100
				local dec = c.Decimals or 0
				local val = math.clamp(c.Default or minV, minV, maxV)

				local wrap = Instance.new("Frame")
				wrap.BackgroundTransparency = 1
				wrap.Size = UDim2.new(1, 0, 0, 32)
				wrap.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(0.7, 0, 0, 16)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Slider")
				lbl.Parent = wrap

				local valLbl = Instance.new("TextLabel")
				valLbl.BackgroundTransparency = 1
				valLbl.Position = UDim2.new(0.7, 0, 0, 0)
				valLbl.Size = UDim2.new(0.3, 0, 0, 16)
				valLbl.Font = Enum.Font.Gotham
				valLbl.TextSize = 11
				valLbl.TextXAlignment = Enum.TextXAlignment.Right
				valLbl.TextColor3 = C.TextMuted
				valLbl.Parent = wrap

				local track = Instance.new("Frame")
				track.BackgroundColor3 = C.SwitchOff
				track.Position = UDim2.new(0, 0, 0, 24)
				track.Size = UDim2.new(1, 0, 0, 4)
				track.Parent = wrap
				corner(track, 2)

				local hitZone = Instance.new("TextButton")
				hitZone.BackgroundTransparency = 1
				hitZone.Text = ""
				hitZone.AutoButtonColor = false
				hitZone.Position = UDim2.new(0, 0, 0, 14)
				hitZone.Size = UDim2.new(1, 0, 0, 22)
				hitZone.ZIndex = 5
				hitZone.Parent = wrap

				local fill = Instance.new("Frame")
				fill.BackgroundColor3 = C.Accent
				fill.Size = UDim2.new(0, 0, 1, 0)
				fill.Parent = track
				corner(fill, 2)

				local knob = Instance.new("Frame")
				knob.AnchorPoint = Vector2.new(0.5, 0.5)
				knob.Size = UDim2.new(0, 12, 0, 12)
				knob.BackgroundColor3 = C.Accent
				knob.Parent = track
				corner(knob, 6)

				registerAccent(function(acc)
					fill.BackgroundColor3 = acc
					knob.BackgroundColor3 = acc
				end)

				local function render()
					local pct = (maxV > minV) and ((val - minV) / (maxV - minV)) or 0
					fill.Size = UDim2.new(pct, 0, 1, 0)
					knob.Position = UDim2.new(pct, 0, 0.5, 0)
					local fmt = dec > 0 and ("%." .. dec .. "f") or "%d"
					valLbl.Text = string.format(fmt, val) .. (c.Suffix or "")
				end
				render()

				local function setVal(v, fire)
					local mult = 10 ^ dec
					val = math.floor(math.clamp(tonumber(v) or minV, minV, maxV) * mult + 0.5) / mult
					render()
					if fire ~= false and c.Callback then task.spawn(c.Callback, val) end
				end

				local dragging = false
				local function updateFromX(x)
					local pct = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
					setVal(minV + (maxV - minV) * pct, true)
				end
				hitZone.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = true
						updateFromX(inp.Position.X)
					end
				end)
				table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
					if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
						updateFromX(inp.Position.X)
					end
				end))
				table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
				end))

				local obj = {}
				function obj:Set(v, fire) setVal(v, fire) end
				function obj:SetValue(v) setVal(v, true) end
				function obj:Get() return val end
				return obj
			end

			function G:CreateButton(c)
				c = c or {}
				local btn = Instance.new("TextButton")
				btn.BackgroundColor3 = C.CardAlt
				btn.Size = UDim2.new(1, 0, 0, 24)
				btn.Font = Enum.Font.GothamMedium
				btn.TextSize = 11
				btn.TextColor3 = C.Text
				btn.Text = tostring(c.Name or "Button")
				btn.AutoButtonColor = false
				btn.Parent = card
				corner(btn, 6)
				stroke(btn, C.Border, 1, 0.35)
				btn.MouseEnter:Connect(function() tw(btn, 0.1, { BackgroundColor3 = C.CardHover }) end)
				btn.MouseLeave:Connect(function() tw(btn, 0.1, { BackgroundColor3 = C.CardAlt }) end)
				btn.MouseButton1Click:Connect(function()
					if c.Callback then
						task.spawn(function()
							local ok, err = pcall(c.Callback)
							if not ok then
								if W.Logger then W.Logger:Log("ERROR", "Button", tostring(c.Name) .. ": " .. tostring(err)) end
								W:Notify({ Title = "Button Error", Message = tostring(err):sub(1, 60), Duration = 3 })
							end
						end)
					end
				end)
				return btn
			end

			function G:CreateInput(c)
				c = c or {}
				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 30)
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(0.45, 0, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Input")
				lbl.Parent = row

				local box = Instance.new("TextBox")
				box.Position = UDim2.new(0.47, 0, 0, 2)
				box.Size = UDim2.new(0.53, 0, 0, 26)
				box.BackgroundColor3 = C.CardAlt
				box.Font = Enum.Font.Gotham
				box.TextSize = 11
				box.TextColor3 = C.Text
				box.PlaceholderColor3 = C.TextDim
				box.PlaceholderText = tostring(c.Placeholder or "Type here...")
				box.Text = tostring(c.Default or "")
				box.ClearTextOnFocus = false
				box.Parent = row
				corner(box, 7)
				stroke(box, C.Border, 1, 0.35)
				pad(box, 0, 0, 8, 8)

				box.FocusLost:Connect(function()
					if c.Callback then task.spawn(c.Callback, box.Text) end
				end)

				local obj = {}
				function obj:Set(t) box.Text = tostring(t or "") end
				function obj:Get() return box.Text end
				return obj
			end

			function G:CreateDropdown(c)
				c = c or {}
				local opts = c.Options or {}
				local selected = c.Default or opts[1] or "None"
				local open = false

				local wrap = Instance.new("Frame")
				wrap.BackgroundTransparency = 1
				wrap.Size = UDim2.new(1, 0, 0, 0)
				wrap.AutomaticSize = Enum.AutomaticSize.Y
				wrap.Parent = card
				listLayout(wrap, 4)

				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 28)
				row.Parent = wrap

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(0.45, 0, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Select")
				lbl.Parent = row

				local btn = Instance.new("TextButton")
				btn.Position = UDim2.new(0.47, 0, 0, 1)
				btn.Size = UDim2.new(0.53, 0, 0, 26)
				btn.BackgroundColor3 = C.CardAlt
				btn.Font = Enum.Font.Gotham
				btn.TextSize = 11
				btn.TextTruncate = Enum.TextTruncate.AtEnd
				btn.TextColor3 = C.TextMuted
				btn.Text = tostring(selected) .. "  v"
				btn.AutoButtonColor = false
				btn.Parent = row
				corner(btn, 7)
				stroke(btn, C.Border, 1, 0.35)

				local listFrame = Instance.new("ScrollingFrame")
				listFrame.BackgroundColor3 = C.CardAlt
				listFrame.Size = UDim2.new(1, 0, 0, 0)
				listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
				listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
				listFrame.ScrollBarThickness = 2
				listFrame.BorderSizePixel = 0
				listFrame.Visible = false
				listFrame.Parent = wrap
				corner(listFrame, 8)
				stroke(listFrame, C.Border, 1, 0.3)
				pad(listFrame, 4, 4, 4, 4)
				listLayout(listFrame, 2)

				local function rebuild()
					for _, ch in ipairs(listFrame:GetChildren()) do
						if ch:IsA("TextButton") then ch:Destroy() end
					end
					for _, opt in ipairs(opts) do
						local item = Instance.new("TextButton")
						item.Size = UDim2.new(1, 0, 0, 22)
						item.BackgroundColor3 = C.CardAlt
						item.BackgroundTransparency = (opt == selected) and 0 or 1
						item.Font = Enum.Font.Gotham
						item.TextSize = 11
						item.TextXAlignment = Enum.TextXAlignment.Left
						item.TextColor3 = (opt == selected) and C.Text or C.TextMuted
						item.Text = "  " .. tostring(opt)
						item.AutoButtonColor = false
						item.Parent = listFrame
						corner(item, 6)
						item.MouseButton1Click:Connect(function()
							selected = opt
							btn.Text = tostring(selected) .. "  v"
							open = false
							listFrame.Visible = false
							listFrame.Size = UDim2.new(1, 0, 0, 0)
							rebuild()
							if c.Callback then task.spawn(c.Callback, selected) end
						end)
					end
				end
				rebuild()

				btn.MouseButton1Click:Connect(function()
					open = not open
					listFrame.Visible = open
					local h = math.min(#opts * 24 + 8, 130)
					listFrame.Size = open and UDim2.new(1, 0, 0, h) or UDim2.new(1, 0, 0, 0)
				end)

				local obj = {}
				function obj:Set(v, fire)
					selected = v
					btn.Text = tostring(selected) .. "  v"
					rebuild()
					if fire ~= false and c.Callback then task.spawn(c.Callback, selected) end
				end
				function obj:Refresh(newOpts)
					opts = newOpts or {}
					rebuild()
				end
				function obj:Get() return selected end
				return obj
			end

			function G:CreateColorPicker(c)
				c = c or {}
				local col = c.Default or Color3.fromRGB(244, 244, 245)
				local h, s, v = col:ToHSV()

				local row = Instance.new("TextButton")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 22)
				row.Text = ""
				row.AutoButtonColor = false
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, -36, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Color")
				lbl.Parent = row

				local swatch = Instance.new("Frame")
				swatch.AnchorPoint = Vector2.new(1, 0.5)
				swatch.Position = UDim2.new(1, 0, 0.5, 0)
				swatch.Size = UDim2.new(0, 26, 0, 14)
				swatch.BackgroundColor3 = col
				swatch.Parent = row
				corner(swatch, 4)
				stroke(swatch, C.Border, 1, 0.2)

				local popup = Instance.new("Frame")
				popup.Name = "HuePickerPopup"
				popup.Size = UDim2.new(0, 198, 0, 174)
				popup.BackgroundColor3 = C.Card
				popup.Visible = false
				popup.ZIndex = 100
				popup.Parent = screenGui
				corner(popup, 10)
				stroke(popup, C.Border, 1, 0.15)

				local svBox = Instance.new("ImageButton")
				svBox.Position = UDim2.new(0, 10, 0, 10)
				svBox.Size = UDim2.new(0, 148, 0, 128)
				svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
				svBox.AutoButtonColor = false
				svBox.ZIndex = 101
				svBox.Parent = popup
				corner(svBox, 6)

				local satOverlay = Instance.new("Frame")
				satOverlay.Size = UDim2.new(1, 0, 1, 0)
				satOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
				satOverlay.BorderSizePixel = 0
				satOverlay.ZIndex = 102
				satOverlay.Parent = svBox
				corner(satOverlay, 6)
				local satGrad = Instance.new("UIGradient")
				satGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(1, 1),
				})
				satGrad.Parent = satOverlay

				local valOverlay = Instance.new("Frame")
				valOverlay.Size = UDim2.new(1, 0, 1, 0)
				valOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
				valOverlay.BorderSizePixel = 0
				valOverlay.ZIndex = 103
				valOverlay.Parent = svBox
				corner(valOverlay, 6)
				local valGrad = Instance.new("UIGradient")
				valGrad.Rotation = 90
				valGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				})
				valGrad.Parent = valOverlay

				local svCursor = Instance.new("Frame")
				svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
				svCursor.Size = UDim2.new(0, 10, 0, 10)
				svCursor.BackgroundColor3 = Color3.new(1, 1, 1)
				svCursor.ZIndex = 105
				svCursor.Parent = svBox
				corner(svCursor, 5)
				stroke(svCursor, Color3.new(0, 0, 0), 1.5, 0)

				local hueBar = Instance.new("TextButton")
				hueBar.Position = UDim2.new(0, 168, 0, 10)
				hueBar.Size = UDim2.new(0, 18, 0, 128)
				hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
				hueBar.Text = ""
				hueBar.AutoButtonColor = false
				hueBar.ZIndex = 101
				hueBar.Parent = popup
				corner(hueBar, 6)
				local hueGrad = Instance.new("UIGradient")
				hueGrad.Rotation = 90
				hueGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
				})
				hueGrad.Parent = hueBar

				local hueCursor = Instance.new("Frame")
				hueCursor.AnchorPoint = Vector2.new(0.5, 0.5)
				hueCursor.Size = UDim2.new(1, 4, 0, 4)
				hueCursor.BackgroundColor3 = Color3.new(1, 1, 1)
				hueCursor.ZIndex = 105
				hueCursor.Parent = hueBar
				corner(hueCursor, 2)
				stroke(hueCursor, Color3.new(0, 0, 0), 1, 0)

				local hexLbl = Instance.new("TextLabel")
				hexLbl.BackgroundTransparency = 1
				hexLbl.Position = UDim2.new(0, 10, 0, 144)
				hexLbl.Size = UDim2.new(0, 110, 0, 22)
				hexLbl.Font = Enum.Font.GothamMedium
				hexLbl.TextSize = 11
				hexLbl.TextXAlignment = Enum.TextXAlignment.Left
				hexLbl.TextColor3 = C.TextMuted
				hexLbl.ZIndex = 102
				hexLbl.Parent = popup

				local closeBtn = Instance.new("TextButton")
				closeBtn.Position = UDim2.new(1, -60, 0, 144)
				closeBtn.Size = UDim2.new(0, 50, 0, 22)
				closeBtn.BackgroundColor3 = C.CardAlt
				closeBtn.Font = Enum.Font.GothamMedium
				closeBtn.TextSize = 11
				closeBtn.TextColor3 = C.Text
				closeBtn.Text = "Done"
				closeBtn.AutoButtonColor = false
				closeBtn.ZIndex = 102
				closeBtn.Parent = popup
				corner(closeBtn, 6)

				local function applyHSV(fire)
					col = Color3.fromHSV(h, s, v)
					swatch.BackgroundColor3 = col
					svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
					svCursor.Position = UDim2.new(s, 0, 1 - v, 0)
					hueCursor.Position = UDim2.new(0.5, 0, h, 0)
					hexLbl.Text = string.format("#%02X%02X%02X", math.floor(col.R * 255), math.floor(col.G * 255), math.floor(col.B * 255))
					if fire and c.Callback then task.spawn(c.Callback, col) end
				end
				applyHSV(false)

				local dragSV, dragHue = false, false
				local function updateSV(pos)
					s = math.clamp((pos.X - svBox.AbsolutePosition.X) / math.max(1, svBox.AbsoluteSize.X), 0, 1)
					v = 1 - math.clamp((pos.Y - svBox.AbsolutePosition.Y) / math.max(1, svBox.AbsoluteSize.Y), 0, 1)
					applyHSV(true)
				end
				local function updateHue(pos)
					h = math.clamp((pos.Y - hueBar.AbsolutePosition.Y) / math.max(1, hueBar.AbsoluteSize.Y), 0, 1)
					applyHSV(true)
				end

				svBox.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragSV = true; updateSV(inp.Position) end
				end)
				hueBar.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragHue = true; updateHue(inp.Position) end
				end)
				table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseMovement then
						if dragSV then updateSV(inp.Position) elseif dragHue then updateHue(inp.Position) end
					end
				end))
				table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragSV = false; dragHue = false end
				end))

				closeBtn.MouseButton1Click:Connect(function() popup.Visible = false end)
				row.MouseButton1Click:Connect(function()
					if W._activePicker and W._activePicker ~= popup then
						W._activePicker.Visible = false
					end
					popup.Visible = not popup.Visible
					if popup.Visible then
						W._activePicker = popup
						local ap = swatch.AbsolutePosition
						pcall(function()
							local vpSz = workspace.CurrentCamera.ViewportSize
							popup.Position = UDim2.new(0, math.clamp(ap.X + 34, 10, vpSz.X - 210), 0, math.clamp(ap.Y - 60, 10, vpSz.Y - 185))
						end)
					end
				end)

				local obj = {}
				function obj:Set(newCol, fire)
					col = newCol
					h, s, v = col:ToHSV()
					applyHSV(fire ~= false)
				end
				function obj:Get() return col end
				return obj
			end

			function G:CreateKeybind(c)
				c = c or {}
				local key = c.Default or Enum.KeyCode.RightShift
				local listening = false

				local function formatBind(k)
					if not k then return "None" end
					local n = tostring(k.Name)
					if n == "MouseButton1" then return "M1"
					elseif n == "MouseButton2" then return "M2"
					elseif n == "MouseButton3" then return "M3"
					elseif n == "RightShift" then return "RShift"
					elseif n == "LeftShift" then return "LShift"
					elseif n == "RightControl" then return "RCtrl"
					elseif n == "LeftControl" then return "LCtrl"
					end
					return n
				end

				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 22)
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, -70, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Keybind")
				lbl.Parent = row

				local badge = Instance.new("TextButton")
				badge.AnchorPoint = Vector2.new(1, 0.5)
				badge.Position = UDim2.new(1, 0, 0.5, 0)
				badge.Size = UDim2.new(0, 64, 0, 20)
				badge.BackgroundColor3 = C.CardAlt
				badge.Font = Enum.Font.GothamMedium
				badge.TextSize = 10
				badge.TextColor3 = C.TextMuted
				badge.Text = formatBind(key)
				badge.AutoButtonColor = false
				badge.Parent = row
				corner(badge, 5)
				stroke(badge, C.Border, 1, 0.3)

				badge.MouseButton1Click:Connect(function()
					badge.Text = "..."
					badge.TextColor3 = C.Accent
					task.defer(function()
						listening = true
					end)
				end)
				table.insert(W._conns, UserInputService.InputBegan:Connect(function(inp, gp)
					if not listening then return end
					if inp.UserInputType == Enum.UserInputType.Keyboard and inp.KeyCode ~= Enum.KeyCode.Unknown then
						listening = false
						key = inp.KeyCode
						badge.Text = formatBind(key)
						badge.TextColor3 = C.TextMuted
						if c.Callback then task.spawn(c.Callback, key) end
					elseif inp.UserInputType == Enum.UserInputType.MouseButton1
						or inp.UserInputType == Enum.UserInputType.MouseButton2
						or inp.UserInputType == Enum.UserInputType.MouseButton3 then
						listening = false
						key = inp.UserInputType
						badge.Text = formatBind(key)
						badge.TextColor3 = C.TextMuted
						if c.Callback then task.spawn(c.Callback, key) end
					end
				end))
				local obj = {}
				function obj:Set(k) key = k; badge.Text = formatBind(k) end
				function obj:Get() return key end
				return obj
			end

			-- Obsidian / Linoria convenience aliases
			G.AddToggle = function(self, id, cfg2) return G:CreateToggle(cfg2 or id) end
			G.AddSlider = function(self, id, cfg2) return G:CreateSlider(cfg2 or id) end
			G.AddDropdown = function(self, id, cfg2) return G:CreateDropdown(cfg2 or id) end
			G.AddButton = function(self, cfg2) return G:CreateButton(cfg2) end
			G.AddInput = function(self, id, cfg2) return G:CreateInput(cfg2 or id) end
			G.AddLabel = function(self, txt) return G:CreateLabel(type(txt) == "string" and { Text = txt } or txt) end

			return G
		end

		return page, createGroup
	end

	local activeTab = nil

	function W:CreateTab(tc)
		tc = tc or {}
		local tName = tostring(tc.Name or "Tab")
		local iconGlyph = ICON_GLYPHS[tc.Icon] or ""
		local tabBtn = Instance.new("TextButton")
		tabBtn.Name = "Tab_" .. tName
		tabBtn.Size = UDim2.new(0, 0, 0, 26)
		tabBtn.AutomaticSize = Enum.AutomaticSize.X
		tabBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		tabBtn.BackgroundTransparency = 1
		tabBtn.Font = Enum.Font.GothamMedium
		tabBtn.TextSize = 12
		tabBtn.TextColor3 = C.TextMuted
		tabBtn.Text = (iconGlyph ~= "" and (iconGlyph .. "  ") or "") .. tName
		tabBtn.AutoButtonColor = false
		tabBtn.Parent = navPill
		corner(tabBtn, 13)
		pad(tabBtn, 0, 0, 12, 12)

		local Tab = {
			Name = tName,
			_subTabs = {},
			_activeSub = nil,
			_directPage = nil,
			_directCreateGroup = nil,
		}

		local function showTabContent()
			for _, other in ipairs(W.Tabs) do
				other._btn.BackgroundTransparency = 1
				other._btn.TextColor3 = C.TextMuted
				if other._directPage then other._directPage.Visible = false end
				for _, st in ipairs(other._subTabs) do
					st._page.Visible = false
				end
			end
			tabBtn.BackgroundTransparency = 0.86
			tabBtn.TextColor3 = C.Text
			activeTab = Tab

			-- Rebuild SubTab bar
			for _, ch in ipairs(subTabBar:GetChildren()) do
				if ch:IsA("TextButton") then ch:Destroy() end
			end

			if #Tab._subTabs > 0 then
				subTabBar.Visible = true
				contentArea.Position = UDim2.new(0, 0, 0, 76)
				contentArea.Size = UDim2.new(1, 0, 1, -78)
				for _, st in ipairs(Tab._subTabs) do
					local stBtn = Instance.new("TextButton")
					stBtn.Size = UDim2.new(0, 0, 0, 20)
					stBtn.AutomaticSize = Enum.AutomaticSize.X
					stBtn.Font = Enum.Font.GothamMedium
					stBtn.TextSize = 11
					stBtn.Text = st.Name
					stBtn.AutoButtonColor = false
					stBtn.Parent = subTabBar
					corner(stBtn, 10)
					pad(stBtn, 0, 0, 12, 12)
					st._btn = stBtn
					stBtn.MouseButton1Click:Connect(function() st._select() end)
				end
				local targetSub = Tab._activeSub or Tab._subTabs[1]
				if targetSub then targetSub._select() end
			else
				subTabBar.Visible = false
				contentArea.Position = UDim2.new(0, 0, 0, 42)
				contentArea.Size = UDim2.new(1, 0, 1, -44)
				if Tab._directPage then Tab._directPage.Visible = true end
			end
		end

		Tab._btn = tabBtn
		Tab._select = showTabContent
		tabBtn.MouseButton1Click:Connect(showTabContent)

		function Tab:CreateSubTab(stc)
			stc = stc or {}
			local page, createGroupFn = makePageAndGroupBuilder()
			local ST = { Name = tostring(stc.Name or "Sub"), _page = page, _btn = nil }
			function ST._select()
				for _, other in ipairs(Tab._subTabs) do
					other._page.Visible = false
					if other._btn then
						other._btn.BackgroundTransparency = 1
						other._btn.TextColor3 = C.TextMuted
					end
				end
				ST._page.Visible = true
				Tab._activeSub = ST
				if ST._btn then
					ST._btn.BackgroundColor3 = C.Accent
					ST._btn.BackgroundTransparency = 0
					ST._btn.TextColor3 = C.AccentText
				end
			end
			function ST:CreateGroup(gc) return createGroupFn(gc) end
			table.insert(Tab._subTabs, ST)
			if activeTab == Tab then showTabContent() end
			return ST
		end

		function Tab:CreateGroup(gc)
			if not Tab._directPage then
				Tab._directPage, Tab._directCreateGroup = makePageAndGroupBuilder()
				if activeTab == Tab and #Tab._subTabs == 0 then
					Tab._directPage.Visible = true
				end
			end
			return Tab._directCreateGroup(gc)
		end

		table.insert(W.Tabs, Tab)
		if #W.Tabs == 1 then showTabContent() end
		return Tab
	end

	W.ScreenGui = screenGui
	W._screenGui = screenGui
	Library.ScreenGui = screenGui
	Library._ActiveWindow = W
	return W
end

return Library
end)()
