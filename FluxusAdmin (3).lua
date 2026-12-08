-- FluxusAdmin.lua  v1.9.0
-- Command bar only. Opened by the squircle F button copied from FluxusZ_2 (OpenUI), draggable.
-- Removed: executor window, command list tab, client-labelled commands (god, xray, btools).
-- cframefly flies along the camera (anchored flight part driven from it). fly, cframefly and bypassfly all
-- spawn a second draggable squircle button that switches the flight off and on.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local env = (getgenv and getgenv()) or _G
if env.FluxusAdmin and env.FluxusAdmin.destroy then
	pcall(env.FluxusAdmin.destroy)
end

local function svc(name)
	local s = game:GetService(name)
	if cloneref then
		local ok, c = pcall(cloneref, s)
		if ok and c then
			return c
		end
	end
	return s
end

local Players = svc("Players")
local RunService = svc("RunService")
local UIS = svc("UserInputService")
local TweenService = svc("TweenService")
local Lighting = svc("Lighting")
local TeleportService = svc("TeleportService")
local Http = svc("HttpService")
local VirtualUser = svc("VirtualUser")
local CoreGui = svc("CoreGui")
local TextService = svc("TextService")

local lp = Players.LocalPlayer
local ZERO = Vector3.new(0, 0, 0)

-- FluxusZ palette (taken from FluxusZ_2)
local ACCENT = Color3.fromRGB(105, 143, 242)
local BG = Color3.fromRGB(22, 24, 27)
local PANEL = Color3.fromRGB(23, 25, 31)
local CARD = Color3.fromRGB(34, 33, 39)
local CHIP = Color3.fromRGB(56, 59, 74)
local TEXT = Color3.fromRGB(255, 255, 255)
local DIM = Color3.fromRGB(133, 139, 175)
local ERR = Color3.fromRGB(242, 105, 120)
local WARN = Color3.fromRGB(245, 190, 90)
local INFO = Color3.fromRGB(150, 180, 255)

local IMG_BUTTON = "rbxassetid://105334603868078"
local IMG_LOGO = "rbxassetid://76793970636872"

-- Flight switch icons. Upload white lucide PNGs as Decals and paste the asset id (number or full rbxassetid:// string).
-- Empty string = the switch falls back to the F logo.
local FLY_ICON = "113371910716675" -- fly
local CFLY_ICON = FLY_ICON -- cframefly and bypassfly use the same icon as fly
local FREEZE_ICON = "" -- freeze switch. Empty = the button shows no icon for now (suggested: lucide "snowflake")

local function iconId(v)
	v = tostring(v or ""):gsub("%s", "")
	if v == "" then
		return nil
	end
	if v:match("^%d+$") then
		return "rbxassetid://" .. v
	end
	return v
end

local W = Enum.FontWeight
local FONT_ID = "rbxassetid://12187365977"

local function ff(weight)
	local ok, f = pcall(Font.new, FONT_ID, weight, Enum.FontStyle.Normal)
	if ok and f then
		return f
	end
	return Font.new("rbxasset://fonts/families/GothamSSm.json", weight, Enum.FontStyle.Normal)
end

-- connection bookkeeping
local conns = {}
local named = {}

local function track(c)
	conns[#conns + 1] = c
	return c
end

local function bind(name, signal, fn)
	if named[name] then
		named[name]:Disconnect()
	end
	named[name] = signal:Connect(fn)
end

local function unbind(name)
	if named[name] then
		named[name]:Disconnect()
		named[name] = nil
	end
end

-- gui helpers
local function new(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in pairs(props) do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function round(o, r)
	new("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end

local function stroke(o, color, t, a)
	return new("UIStroke", {
		Color = color,
		Thickness = t,
		Transparency = a,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, o)
end

-- sweep leftovers from an earlier run whose teardown did not finish, so a re-execute never stacks a second F button
local sweepRoots = { CoreGui, lp:FindFirstChildOfClass("PlayerGui") }
if gethui then
	local ok, h = pcall(gethui)
	if ok and h then
		sweepRoots[#sweepRoots + 1] = h
	end
end
for _, root_ in pairs(sweepRoots) do
	pcall(function()
		for _, c in ipairs(root_:GetChildren()) do
			if c.Name == "FluxusAdmin" and c:IsA("ScreenGui") then
				c:Destroy()
			end
		end
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "FluxusAdmin"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	gui.ScreenInsets = Enum.ScreenInsets.None
end)

if syn and syn.protect_gui then
	pcall(syn.protect_gui, gui)
end
local parented = pcall(function()
	gui.Parent = (gethui and gethui()) or CoreGui
end)
if not parented or not gui.Parent then
	gui.Parent = lp:WaitForChild("PlayerGui")
end

-- watchdog: if the game or an anti-cheat pulls the gui out of the DataModel, say so in the console (F9) and try to
-- put it back. A destroyed instance cannot be reparented, so that case only logs.
local guiParent = gui.Parent
local tearingDown = false
track(gui.AncestryChanged:Connect(function(_, parent)
	if tearingDown or parent ~= nil then
		return
	end
	warn("[FluxusAdmin] gui was removed from the game (destroyed or unparented by the game / anti-cheat)")
	pcall(function()
		gui.Parent = guiParent
	end)
end))

-- ===================== notifications =====================
-- Compact glass pills: a tinted dot, a tag and the message on a translucent dark card. Each pill is a CanvasGroup
-- so it fades as one piece (single GroupTransparency tween). Width is measured from the text and the height is
-- fixed (no AutomaticSize), so a toast costs one layout pass. Leaving pills collapse their slot so the stack glides.

local notify, notifyChoice
do
	local toastHost = new("Frame", {
		Name = "toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 56),
		Size = UDim2.new(0.8, 0, 1, -70),
		ZIndex = 60,
	}, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(280, math.huge) }, toastHost)
	new("UIListLayout", {
		Padding = UDim.new(0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
	}, toastHost)

	local KINDS = {
		[1] = { col = ACCENT, dur = 2.4 },
		[2] = { col = ERR, dur = 3.8 },
		[3] = { col = WARN, dur = 3.2 },
		[4] = { col = INFO, dur = 2.8 },
	}
	local MAX_TOASTS = 4
	local MAX_W = 280
	local PILL_GAP = 6 -- spacing lives inside each holder so collapsing a holder closes the gap too
	local PAD_X, DOT, DOT_GAP, MIN_H = 11, 6, 8, 28
	local TEXT_SIZE = 12
	local BG_ALPHA, BG_ALPHA_HOVER = 0.38, 0.22

	local IN_FADE = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local IN_SLIDE = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local OUT_FADE = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local RESIZE = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local HOVER = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local live, liveByKey = {}, {}
	local toastOrder = 0

	local function esc(s)
		return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
	end

	local function label(t)
		return t.tagText .. (t.count > 1 and (" x" .. t.count) or "")
	end

	local function richText(t)
		return string.format('<font color="#%s"><b>%s</b></font>  %s', t.col:ToHex(), esc(label(t)), esc(t.msg))
	end

	-- returns text width, text height in pixels; falls back to GetTextSize / a character estimate
	local function measure(rich, plain, maxW)
		local ok, b = pcall(function()
			local p = Instance.new("GetTextBoundsParams")
			p.Text = rich
			p.Font = ff(W.Medium)
			p.Size = TEXT_SIZE
			p.Width = maxW
			p.RichText = true
			return TextService:GetTextBoundsAsync(p)
		end)
		if ok and typeof(b) == "Vector2" then
			return math.ceil(b.X), math.ceil(b.Y)
		end
		local ok2, sz = pcall(function()
			return TextService:GetTextSize(plain, TEXT_SIZE, Enum.Font.GothamMedium, Vector2.new(maxW, 10000))
		end)
		if ok2 and typeof(sz) == "Vector2" then
			return math.ceil(sz.X), math.ceil(sz.Y)
		end
		local lines = math.max(1, math.ceil(#plain * 6.5 / maxW))
		return math.min(maxW, math.ceil(#plain * 6.5)), lines * (TEXT_SIZE + 3)
	end

	local function fit(t, animate)
		local maxText = t.maxW - PAD_X * 2 - DOT - DOT_GAP
		local plain = label(t) .. "  " .. t.msg
		local tw, th = measure(richText(t), plain, maxText)
		local lw = math.min(tw + 3, maxText)
		local ph = math.max(MIN_H, th + 12)
		local cardSize = UDim2.new(0, PAD_X * 2 + DOT + DOT_GAP + lw, 0, ph)
		t.holderSize = UDim2.new(1, 0, 0, ph + PILL_GAP)
		t.text.Text = richText(t)
		t.text.Size = UDim2.new(0, lw, 1, 0)
		if animate then
			TweenService:Create(t.card, RESIZE, { Size = cardSize }):Play()
			TweenService:Create(t.holder, RESIZE, { Size = t.holderSize }):Play()
		else
			t.card.Size = cardSize
		end
	end

	local function dismiss(t)
		if not t.alive then
			return
		end
		t.alive = false
		t.gen = t.gen + 1
		liveByKey[t.key] = nil
		for i, v in ipairs(live) do
			if v == t then
				table.remove(live, i)
				break
			end
		end
		TweenService:Create(t.card, OUT_FADE, {
			GroupTransparency = 1,
			Position = UDim2.new(1, 20, 0, 0),
		}):Play()
		-- the slot closes while the pill is mostly faded, so the pills below glide up instead of jumping
		task.delay(0.14, function()
			if t.holder.Parent then
				TweenService:Create(t.holder, RESIZE, { Size = UDim2.new(1, 0, 0, 0) }):Play()
			end
		end)
		task.delay(0.5, function()
			pcall(function()
				t.holder:Destroy()
			end)
		end)
	end

	local function arm(t, secs)
		t.gen = t.gen + 1
		local g = t.gen
		t.deadline = os.clock() + secs
		task.delay(secs, function()
			if t.alive and t.gen == g and not t.hover then
				dismiss(t)
			end
		end)
	end

	notify = function(tag, text, kind)
		tag = tostring(tag)
		text = tostring(text)
		local k = KINDS[kind or 1] or KINDS[1]
		local key = tag .. "|" .. text
		local dur = k.dur + math.min(#text / 60, 2)

		local ex = liveByKey[key]
		if ex and ex.alive then
			ex.count = ex.count + 1
			fit(ex, true)
			if ex.hover then
				ex.remain = dur
			else
				arm(ex, dur)
			end
			return
		end

		local hostW = gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.X * 0.8 or MAX_W
		toastOrder = toastOrder + 1
		local holder = new("Frame", {
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = toastOrder,
		}, toastHost)

		local card = new("CanvasGroup", {
			BackgroundColor3 = BG,
			BackgroundTransparency = BG_ALPHA,
			BorderSizePixel = 0,
			GroupTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 28, 0, 0),
			Size = UDim2.new(0, 60, 0, MIN_H),
		}, holder)
		round(card, 12)
		stroke(card, Color3.fromRGB(255, 255, 255), 1, 0.9)

		local dot = new("Frame", {
			BackgroundColor3 = k.col,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, PAD_X, 0.5, 0),
			Size = UDim2.new(0, DOT, 0, DOT),
		}, card)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)

		local textLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, PAD_X + DOT + DOT_GAP, 0, 0),
			Size = UDim2.new(0, 10, 1, 0),
			FontFace = ff(W.Medium),
			TextSize = TEXT_SIZE,
			TextColor3 = Color3.fromRGB(236, 239, 250),
			TextWrapped = true,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = "",
		}, card)

		local hit = new("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			ZIndex = 5,
		}, card)

		local t = {
			alive = true,
			gen = 0,
			count = 1,
			hover = false,
			key = key,
			col = k.col,
			tagText = tag:upper(),
			msg = text,
			maxW = math.min(hostW, MAX_W),
			holder = holder,
			card = card,
			text = textLabel,
			deadline = 0,
			remain = dur,
		}
		liveByKey[key] = t
		live[#live + 1] = t

		hit.MouseButton1Click:Connect(function()
			dismiss(t)
		end)
		-- hover pauses the timer so a toast can be read; it resumes with the time that was left
		hit.MouseEnter:Connect(function()
			if not t.alive or t.hover then
				return
			end
			t.hover = true
			t.gen = t.gen + 1
			t.remain = math.max(t.deadline - os.clock(), 1.2)
			TweenService:Create(card, HOVER, { BackgroundTransparency = BG_ALPHA_HOVER }):Play()
		end)
		hit.MouseLeave:Connect(function()
			if not t.alive or not t.hover then
				return
			end
			t.hover = false
			TweenService:Create(card, HOVER, { BackgroundTransparency = BG_ALPHA }):Play()
			arm(t, t.remain)
		end)

		fit(t, false)
		TweenService:Create(holder, RESIZE, { Size = t.holderSize }):Play()
		TweenService:Create(card, IN_FADE, { GroupTransparency = 0 }):Play()
		TweenService:Create(card, IN_SLIDE, { Position = UDim2.new(1, 0, 0, 0) }):Play()

		while #live > MAX_TOASTS do
			dismiss(live[1])
		end
		arm(t, dur)
	end

	-- A toast with buttons: notifyChoice("clicktp", "question", { { label = "TOOL", value = "tool" }, ... }, onPick).
	-- Same glass pill, but wider and with a row of blue buttons. It closes on a pick or after `timeout` seconds.
	notifyChoice = function(tag, text, choices, onPick, timeout)
		tag = tostring(tag)
		text = tostring(text)
		local CH_W, BTN_H = 250, 26
		toastOrder = toastOrder + 1
		local key = "choice|" .. toastOrder
		local t = {
			alive = true,
			gen = 0,
			count = 1,
			hover = false,
			key = key,
			col = ACCENT,
			tagText = tag:upper(),
			msg = text,
		}
		local textW = CH_W - PAD_X * 2 - DOT - DOT_GAP
		local tw, th = measure(richText(t), label(t) .. "  " .. text, textW)
		local textH = math.max(18, th)
		local cardH = 10 + textH + 8 + BTN_H + 10

		local holder = new("Frame", {
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = toastOrder,
		}, toastHost)
		local card = new("CanvasGroup", {
			BackgroundColor3 = BG,
			BackgroundTransparency = BG_ALPHA,
			BorderSizePixel = 0,
			GroupTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 28, 0, 0),
			Size = UDim2.new(0, CH_W, 0, cardH),
		}, holder)
		round(card, 12)
		stroke(card, Color3.fromRGB(255, 255, 255), 1, 0.9)
		local dot = new("Frame", {
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, PAD_X, 0, 10 + 9),
			Size = UDim2.new(0, DOT, 0, DOT),
		}, card)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, PAD_X + DOT + DOT_GAP, 0, 10),
			Size = UDim2.new(0, textW, 0, textH),
			FontFace = ff(W.Medium),
			TextSize = TEXT_SIZE,
			TextColor3 = Color3.fromRGB(236, 239, 250),
			TextWrapped = true,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = richText(t),
		}, card)

		t.holder, t.card = holder, card
		t.holderSize = UDim2.new(1, 0, 0, cardH + PILL_GAP)
		liveByKey[key] = t
		live[#live + 1] = t

		local n = #choices
		local gap = 8
		local bw = (CH_W - PAD_X * 2 - gap * (n - 1)) / n
		for i, ch in ipairs(choices) do
			local b = new("TextButton", {
				AutoButtonColor = false,
				BackgroundColor3 = ACCENT,
				BackgroundTransparency = 0.78,
				BorderSizePixel = 0,
				Position = UDim2.new(0, PAD_X + (i - 1) * (bw + gap), 0, 10 + textH + 8),
				Size = UDim2.new(0, bw, 0, BTN_H),
				FontFace = ff(W.ExtraBold),
				TextSize = 11,
				TextColor3 = Color3.fromRGB(236, 239, 250),
				Text = ch.label,
			}, card)
			round(b, 8)
			b.MouseEnter:Connect(function()
				TweenService:Create(b, HOVER, { BackgroundTransparency = 0.55 }):Play()
			end)
			b.MouseLeave:Connect(function()
				TweenService:Create(b, HOVER, { BackgroundTransparency = 0.78 }):Play()
			end)
			b.MouseButton1Click:Connect(function()
				if not t.alive then
					return
				end
				dismiss(t)
				if onPick then
					task.spawn(onPick, ch.value)
				end
			end)
		end

		TweenService:Create(holder, RESIZE, { Size = t.holderSize }):Play()
		TweenService:Create(card, IN_FADE, { GroupTransparency = 0 }):Play()
		TweenService:Create(card, IN_SLIDE, { Position = UDim2.new(1, 0, 0, 0) }):Play()
		while #live > MAX_TOASTS do
			dismiss(live[1])
		end
		arm(t, timeout or 10)
	end
end

-- character helpers
local function hum()
	local c = lp.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function root()
	local c = lp.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function num(v, default)
	return tonumber(v) or default
end

local function getPlayers(q)
	q = q and q:lower() or "me"
	local all = Players:GetPlayers()
	if q == "me" or q == "self" or q == "" then
		return { lp }
	elseif q == "all" or q == "everyone" then
		return all
	elseif q == "others" then
		local t = {}
		for _, p in ipairs(all) do
			if p ~= lp then
				t[#t + 1] = p
			end
		end
		return t
	elseif q == "random" then
		return { all[math.random(#all)] }
	end
	for _, p in ipairs(all) do
		if p.Name:lower():sub(1, #q) == q or p.DisplayName:lower():sub(1, #q) == q then
			return { p }
		end
	end
	for _, p in ipairs(all) do
		if p.Name:lower():find(q, 1, true) or p.DisplayName:lower():find(q, 1, true) then
			return { p }
		end
	end
	return {}
end

local function flyDir()
	local cam = workspace.CurrentCamera
	local h = hum()
	local d = ZERO
	if h and h.MoveDirection.Magnitude > 0 then
		local l = cam.CFrame:VectorToObjectSpace(h.MoveDirection)
		d = cam.CFrame.RightVector * l.X + cam.CFrame.LookVector * (-l.Z)
	end
	if not UIS:GetFocusedTextBox() then
		if UIS:IsKeyDown(Enum.KeyCode.E) then
			d = d + Vector3.new(0, 1, 0)
		end
		if UIS:IsKeyDown(Enum.KeyCode.Q) then
			d = d - Vector3.new(0, 1, 0)
		end
	end
	return d
end

-- command registry
local cmds, order = {}, {}

local function add(names, usage, desc, fn)
	local d = { names = names, usage = usage, desc = desc, fn = fn }
	order[#order + 1] = d
	for _, n in ipairs(names) do
		cmds[n:lower()] = d
	end
end

local function run(name, args)
	local d = cmds[name:lower()]
	if not d then
		notify("cmd", "unknown command '" .. name .. "'", 2)
		return false
	end
	task.spawn(function()
		local ok, err = xpcall(function()
			d.fn(args)
		end, function(m)
			return debug.traceback(tostring(m), 2)
		end)
		if not ok then
			notify(d.names[1], tostring(err):match("[^\n]*"), 2)
			warn("[FluxusAdmin] " .. d.names[1] .. " failed: " .. tostring(err))
		end
	end)
	return true
end

local function runLine(line)
	for part in line:gmatch("[^;]+") do
		local words = {}
		for w in part:gmatch("%S+") do
			words[#words + 1] = w
		end
		if #words > 0 then
			local n = table.remove(words, 1)
			run(n, words)
		end
	end
end

local S = {}
local FEAT = { stops = {}, active = {} } -- feature sections register their teardown and their "is on" probe here
FEAT.errors = {}
-- runs one feature section isolated: if it throws, the rest of the script still loads and the error is shown at the end
local function SAFE(name, f)
	local ok, err = xpcall(f, function(m)
		return debug.traceback(tostring(m), 2)
	end)
	if not ok then
		FEAT.errors[#FEAT.errors + 1] = name .. ": " .. tostring(err):match("[^\n]*")
		warn("[FluxusAdmin] section '" .. name .. "' failed: " .. tostring(err))
	end
end

-- ===================== squircle buttons (FluxusZ_2 OpenUI) =====================

local CLOSED = UDim2.new(0, 46, 0, 45) -- size the FluxusZ OpenUI script sets at runtime
local PRESSED = UDim2.new(0, 37, 0, 37) -- its MouseButton1Down size
local EXPO = TweenInfo.new(0.5, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

-- Orb style buttons: no frame and no fill. A small glyph floats on a soft blue glow that breathes slowly. The glow is a
-- stack of translucent circles (no image asset needed) that composite into a radial falloff.
local BUTTON_GLYPH = true -- draw the FluxusZ glyph in the middle
local BUTTON_FACE = false -- true: also draw the blue squircle face (IMG_BUTTON) behind the glyph
local GLYPH_ON = Color3.fromRGB(255, 255, 255) -- glyphs and icons are always pure white; the glow carries the colour

local GLOW_RINGS = 7
local RING_ON = 0.9 -- transparency of each circle when lit; seven of them stack to roughly 50% at the centre
local OFF_COL = Color3.fromRGB(235, 72, 84) -- switch buttons turn red (not grey) when their feature is off
local ICON_SIZE = 0.76 -- custom icons (fly, freeze ...) as a fraction of the button
local RING_OFF = 0.9
local GLOW_TI = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local glowScales = {}
local glowLoop = false
local function ensureGlowLoop()
	if glowLoop then
		return
	end
	glowLoop = true
	-- one shared loop. Each orb breathes on two layered noise curves with its own seed, so the pulses are small,
	-- irregular and never in step with each other
	track(RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for i = #glowScales, 1, -1 do
			local g = glowScales[i]
			if g.u.Parent then
				local n = math.noise(t * 1.7, g.seed) * 1.2 + math.noise(t * 4.3, g.seed + 9.1) * 0.5
				g.u.Scale = math.clamp(0.9 + n * 0.14, 0.76, 1.06)
			else
				table.remove(glowScales, i)
			end
		end
	end))
end

local function makeFButton(name, pos)
	local b = new("ImageButton", {
		Name = name,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Image = BUTTON_FACE and IMG_BUTTON or "",
		ImageColor3 = ACCENT,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = CLOSED,
		Position = pos,
		ZIndex = 40,
	}, gui)

	local holder = new("Frame", {
		Name = "Glow",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1.12, 0, 1.12, 0),
		ZIndex = 39,
	}, b)
	local rings = {}
	for i = 1, GLOW_RINGS do
		local s = 1 - (i - 1) * 0.11
		rings[i] = new("Frame", {
			BackgroundColor3 = ACCENT,
			BackgroundTransparency = RING_ON,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(s, 0, s, 0),
			ZIndex = 39,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rings[i])
	end
	local breathe = new("UIScale", { Scale = 1 }, holder)
	glowScales[#glowScales + 1] = { u = breathe, seed = math.random() * 100 }
	ensureGlowLoop()

	local logo = new("ImageLabel", {
		ZIndex = 41,
		BorderSizePixel = 0,
		Visible = BUTTON_GLYPH,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Image = IMG_LOGO,
		ImageColor3 = GLYPH_ON,
		Size = UDim2.new(0.7, 0, 0.7, 0),
		BackgroundTransparency = 1,
		Rotation = 45,
		Position = UDim2.new(0.48, 0, 0.54, 0),
	}, b)
	return b, rings, logo
end

-- Custom icons are drawn untinted (white tint). A tint can only multiply, so artwork that is black stays black:
-- use a white-on-transparent asset for a white icon.
local function applyIcon(label, icon)
	if label:GetAttribute("FluxusIcon") == icon then
		return
	end
	label:SetAttribute("FluxusIcon", icon)
	label.Image = icon
end

local function clearIcon(label)
	if label:GetAttribute("FluxusIcon") ~= nil then
		label:SetAttribute("FluxusIcon", nil)
	end
end

-- shared ON/OFF look for the switch buttons: glowing blue when on, a faint grey halo when off
local function paintGlow(btn, rings, on)
	local col = on and ACCENT or OFF_COL
	local alpha = on and RING_ON or RING_OFF
	if btn.Image ~= "" then
		TweenService:Create(btn, GLOW_TI, { ImageColor3 = col }):Play()
	end
	for _, f in ipairs(rings) do
		TweenService:Create(f, GLOW_TI, { BackgroundColor3 = col, BackgroundTransparency = alpha }):Play()
	end
	return col
end

-- press shrink, drag (mouse + touch), click if it did not move. The move listener only lives while dragging.
local function makeDraggable(btn, onClick)
	local finishCurrent -- ends the press that is in progress, or nil when idle
	local pressedAt = 0

	track(btn.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		if finishCurrent then
			-- a press whose release was never delivered (focus change, respawn, hidden gui) must not lock the
			-- button: after a short grace period a new press force-closes the old one
			if os.clock() - pressedAt < 1.5 then
				return
			end
			finishCurrent(false)
		end
		pressedAt = os.clock()
		local moved = false
		local startInput = input.Position
		local startCenter = btn.AbsolutePosition + btn.AbsoluteSize * btn.AnchorPoint
		TweenService:Create(btn, EXPO, { Size = PRESSED }):Play()

		local moveConn, endConn, changedConn
		local done = false
		local function finish(allowClick)
			if done then
				return
			end
			done = true
			finishCurrent = nil
			if moveConn then
				moveConn:Disconnect()
			end
			if endConn then
				endConn:Disconnect()
			end
			if changedConn then
				changedConn:Disconnect()
			end
			TweenService:Create(btn, EXPO, { Size = CLOSED }):Play()
			if allowClick and not moved and onClick then
				task.spawn(function()
					local ok, err = pcall(onClick)
					if not ok then
						warn("[FluxusAdmin] button error: " .. tostring(err))
					end
				end)
			end
		end
		finishCurrent = finish

		moveConn = UIS.InputChanged:Connect(function(i)
			local ut = i.UserInputType
			if ut ~= Enum.UserInputType.MouseMovement and not (ut == Enum.UserInputType.Touch and i == input) then
				return
			end
			local d = i.Position - startInput
			if not moved and Vector2.new(d.X, d.Y).Magnitude > 5 then
				moved = true
			end
			if moved then
				local sz = gui.AbsoluteSize
				local cx = math.clamp(startCenter.X + d.X, 23, math.max(23, sz.X - 23))
				local cy = math.clamp(startCenter.Y + d.Y, 23, math.max(23, sz.Y - 23))
				btn.Position = UDim2.fromOffset(cx, cy)
			end
		end)

		-- the release can arrive through either signal; whichever comes first ends the press
		changedConn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				finish(true)
			end
		end)
		endConn = UIS.InputEnded:Connect(function(i)
			if i == input then
				finish(true)
			end
		end)
	end))
end

-- ===================== flight (fly / cframefly + switch button) =====================

-- ===================== panel factory =====================
-- One glass window builder for the vehiclefly / reach panels. Rows are either a switch (label, on/off)
-- or a number box (label, unit, value). Same look as the invisible and esp panels: CanvasGroup, drag by the header.
--   cfg = { name, title, rows = { { kind = "switch", label, get = fn -> bool, toggle = fn },
--                                 { kind = "num", label, unit, get = fn -> number, set = fn(number) } } }
-- returns { open, close, toggle, refresh, setTitle, isOpen }
local makePanel
do
	local count = 0
	local TI = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local TXT = Color3.fromRGB(236, 239, 250)

	makePanel = function(cfg)
		count = count + 1
		local PW, HEAD, ROWH = cfg.width or 236, 34, 36
		local PH = HEAD + #cfg.rows * ROWH + (cfg.extraH or 0) + 12

		local win = new("CanvasGroup", {
			Name = cfg.name,
			BackgroundColor3 = BG,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			GroupTransparency = 1,
			Visible = false,
			Position = UDim2.new(0, 14 + (count - 1) * 18, 0.3, (count - 1) * 18),
			Size = UDim2.new(0, PW, 0, PH),
			ZIndex = 30,
		}, gui)
		round(win, 14)
		stroke(win, Color3.fromRGB(255, 255, 255), 1, 0.88)
		local winScale = new("UIScale", { Scale = 0.95 }, win)

		-- hairline under the header
		new("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.92,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 12, 0, HEAD),
			Size = UDim2.new(1, -24, 0, 1),
		}, win)

		local head = new("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -34, 0, HEAD),
		}, win)
		local dot = new("Frame", {
			BackgroundColor3 = DIM,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.new(0, 6, 0, 6),
		}, head)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
		local titleLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 28, 0, 0),
			Size = UDim2.new(1, -28, 1, 0),
			FontFace = ff(W.ExtraBold),
			TextSize = 12,
			TextColor3 = ACCENT,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = cfg.title,
		}, head)

		local closeX = new("TextButton", {
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, 34, 0, HEAD),
			FontFace = ff(W.ExtraBold),
			TextSize = 13,
			TextColor3 = DIM,
			Text = "x",
		}, win)

		local painters = {} -- one repaint closure per row
		local boxes = {} -- number boxes, so closing the panel can release focus

		for i, row in ipairs(cfg.rows) do
			local y = HEAD + (i - 1) * ROWH
			if row.kind == "switch" then
				local btn = new("TextButton", {
					Text = "",
					AutoButtonColor = false,
					BackgroundColor3 = Color3.fromRGB(255, 255, 255),
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 6, 0, y + 2),
					Size = UDim2.new(1, -12, 0, ROWH - 2),
				}, win)
				round(btn, 8)
				track(btn.MouseEnter:Connect(function()
					TweenService:Create(btn, TI, { BackgroundTransparency = 0.94 }):Play()
				end))
				track(btn.MouseLeave:Connect(function()
					TweenService:Create(btn, TI, { BackgroundTransparency = 1 }):Play()
				end))
				new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 8, 0, 0),
					Size = UDim2.new(0.5, 0, 1, 0),
					FontFace = ff(W.Medium),
					TextSize = 13,
					TextColor3 = TXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = row.label,
				}, btn)
				local status = new("TextLabel", {
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -56, 0.5, 0),
					Size = UDim2.new(0, 40, 0, 14),
					FontFace = ff(W.ExtraBold),
					TextSize = 10,
					TextColor3 = DIM,
					TextXAlignment = Enum.TextXAlignment.Right,
					Text = "OFF",
				}, btn)
				local trackF = new("Frame", {
					BackgroundColor3 = CHIP,
					BackgroundTransparency = 0.2,
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.new(0, 38, 0, 20),
				}, btn)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, trackF)
				local knob = new("Frame", {
					BackgroundColor3 = Color3.fromRGB(255, 255, 255),
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 3, 0.5, 0),
					Size = UDim2.new(0, 14, 0, 14),
				}, trackF)
				new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, knob)
				painters[#painters + 1] = function()
					local on = row.get() and true or false
					TweenService:Create(trackF, TI, { BackgroundColor3 = on and ACCENT or CHIP, BackgroundTransparency = on and 0 or 0.2 }):Play()
					TweenService:Create(knob, TI, { Position = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }):Play()
					TweenService:Create(dot, TI, { BackgroundColor3 = on and ACCENT or DIM }):Play()
					status.Text = on and "ON" or "OFF"
					status.TextColor3 = on and ACCENT or DIM
				end
				track(btn.MouseButton1Click:Connect(function()
					row.toggle()
				end))
			else
				local holder = new("Frame", {
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 0, 0, y),
					Size = UDim2.new(1, 0, 0, ROWH),
				}, win)
				new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 14, 0, 0),
					Size = UDim2.new(0.5, 0, 1, 0),
					FontFace = ff(W.Medium),
					TextSize = 13,
					TextColor3 = TXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					RichText = true,
					Text = row.label .. (row.unit and ("  <font color=\"rgb(133,139,175)\">" .. row.unit .. "</font>") or ""),
				}, holder)
				local chip = new("Frame", {
					BackgroundColor3 = CHIP,
					BackgroundTransparency = 0.45,
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -14, 0.5, 0),
					Size = UDim2.new(0, 84, 0, 26),
				}, holder)
				round(chip, 8)
				local chipStroke = stroke(chip, ACCENT, 1, 1)
				local box = new("TextBox", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 1, 0),
					ClearTextOnFocus = false,
					MultiLine = false,
					FontFace = ff(W.SemiBold),
					TextSize = 13,
					TextColor3 = TXT,
					PlaceholderColor3 = DIM,
					Text = "",
				}, chip)
				boxes[#boxes + 1] = box
				local function show()
					if not box:IsFocused() then
						box.Text = tostring(math.floor(row.get() * 1000 + 0.5) / 1000)
					end
				end
				painters[#painters + 1] = show
				track(box.Focused:Connect(function()
					TweenService:Create(chipStroke, TI, { Transparency = 0.25 }):Play()
				end))
				track(box.FocusLost:Connect(function()
					TweenService:Create(chipStroke, TI, { Transparency = 1 }):Play()
					local v = tonumber(box.Text)
					if v and v == v and math.abs(v) < 1e9 then
						row.set(v)
					end
					box.Text = tostring(math.floor(row.get() * 1000 + 0.5) / 1000)
				end))
			end
		end

		if cfg.build then
			cfg.build(win, HEAD + #cfg.rows * ROWH)
		end

		local function refresh()
			for _, p in ipairs(painters) do
				p()
			end
		end

		track(closeX.MouseEnter:Connect(function()
			TweenService:Create(closeX, TI, { TextColor3 = OFF_COL }):Play()
		end))
		track(closeX.MouseLeave:Connect(function()
			TweenService:Create(closeX, TI, { TextColor3 = DIM }):Play()
		end))

		-- drag by the header (mouse + touch); the move listener only lives while dragging
		local dragging = false
		track(head.InputBegan:Connect(function(input)
			local ut = input.UserInputType
			if (ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch) or dragging then
				return
			end
			dragging = true
			local startIn, startPos = input.Position, win.AbsolutePosition
			local moveConn, endConn
			moveConn = UIS.InputChanged:Connect(function(i)
				local mt = i.UserInputType
				if mt ~= Enum.UserInputType.MouseMovement and not (mt == Enum.UserInputType.Touch and i == input) then
					return
				end
				local d = i.Position - startIn
				local sz = gui.AbsoluteSize
				win.Position = UDim2.fromOffset(
					math.clamp(startPos.X + d.X, 0, math.max(0, sz.X - PW)),
					math.clamp(startPos.Y + d.Y, 0, math.max(0, sz.Y - PH))
				)
			end)
			endConn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					endConn:Disconnect()
					moveConn:Disconnect()
					dragging = false
				end
			end)
		end))

		local P = {}
		local open, gen = false, 0

		P.refresh = refresh
		P.isOpen = function()
			return open
		end
		P.setTitle = function(t)
			titleLabel.Text = t
		end
		P.open = function()
			if open then
				return
			end
			open = true
			gen = gen + 1
			refresh()
			win.Visible = true
			TweenService:Create(win, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
			TweenService:Create(winScale, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		P.close = function()
			if not open then
				return
			end
			open = false
			gen = gen + 1
			local my = gen
			for _, b in ipairs(boxes) do
				b:ReleaseFocus()
			end
			TweenService:Create(win, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
			TweenService:Create(winScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.95 }):Play()
			task.delay(0.2, function()
				if gen == my and not open then
					win.Visible = false
				end
			end)
		end
		P.toggle = function()
			if open then
				P.close()
			else
				P.open()
			end
		end
		track(closeX.MouseButton1Click:Connect(P.close))
		return P
	end
end

local FL = { mode = nil, on = false, speed = 1, label = "" }
local flyObjs, cflyPart
local switchBtn, switchStrokes, switchLogo, switchLabel
local controlModule

local function physStop()
	unbind("fly")
	unbind("cframefly")
	unbind("bypassfly")
	if flyObjs then
		for _, o in ipairs(flyObjs) do
			pcall(function()
				o:Destroy()
			end)
		end
		flyObjs = nil
		local h = hum()
		if h then
			pcall(function()
				h.PlatformStand = false
			end)
		end
	end
	if cflyPart then
		pcall(function()
			cflyPart:Destroy()
		end)
		cflyPart = nil
	end
end

-- move vector: WASD on PC, ControlModule on touch devices
local function prepControl()
	if controlModule ~= nil then
		return
	end
	controlModule = false
	if UIS.TouchEnabled and not UIS.KeyboardEnabled then
		local ok, m = pcall(function()
			local ps = lp:WaitForChild("PlayerScripts", 5)
			local pm = ps:WaitForChild("PlayerModule", 5)
			return require(pm:WaitForChild("ControlModule", 5))
		end)
		if ok and m then
			controlModule = m
		end
	end
end

local function getMoveVector(speed)
	if controlModule then
		return controlModule:GetMoveVector() * speed
	end
	if UIS:GetFocusedTextBox() then
		return ZERO
	end
	local d = ZERO
	if UIS:IsKeyDown(Enum.KeyCode.W) then
		d = d + Vector3.new(0, 0, -1)
	end
	if UIS:IsKeyDown(Enum.KeyCode.A) then
		d = d + Vector3.new(-1, 0, 0)
	end
	if UIS:IsKeyDown(Enum.KeyCode.S) then
		d = d + Vector3.new(0, 0, 1)
	end
	if UIS:IsKeyDown(Enum.KeyCode.D) then
		d = d + Vector3.new(1, 0, 0)
	end
	return d * speed
end

local function physStart()
	local r, h = root(), hum()
	if not r or not h then
		return false
	end
	physStop()
	if FL.mode == "fly" then
		local bv = new("BodyVelocity", { MaxForce = Vector3.new(9e9, 9e9, 9e9), Velocity = ZERO }, r)
		local bg = new("BodyGyro", { MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 9e4, CFrame = r.CFrame }, r)
		flyObjs = { bv, bg }
		h.PlatformStand = true
		bind("fly", RunService.Heartbeat, function()
			if not bv.Parent or not root() then
				physStop()
				return
			end
			local d = flyDir()
			bv.Velocity = d.Magnitude > 0 and d.Unit * FL.speed or ZERO
			bg.CFrame = workspace.CurrentCamera.CFrame
		end)
	elseif FL.mode == "bypass" then
		-- camera flight with no instance at all: the flight "part" is only a CFrame kept in Lua, so nothing is
		-- parented to workspace and there are no BodyMovers or anchored parts for a scanner to find.
		local cf, lastRoot = lp.Character:GetPivot(), r
		bind("bypassfly", RunService.Heartbeat, function()
			local ch, hh, rr = lp.Character, hum(), root()
			if not (ch and hh and rr) then
				return
			end
			if rr ~= lastRoot then
				-- respawned: restart from the new body instead of snapping it back to the old position
				lastRoot = rr
				cf = ch:GetPivot()
			end
			local cam = workspace.CurrentCamera.CFrame
			cf = CFrame.lookAt(cf.Position, (cam * CFrame.new(0, 0, -250)).Position)
			hh:ChangeState(Enum.HumanoidStateType.Running)
			ch:PivotTo(cf)
			rr.AssemblyLinearVelocity = ZERO
			rr.AssemblyAngularVelocity = ZERO
			cf = cf * CFrame.new(getMoveVector(FL.speed))
		end)
	else
		-- camera flight: anchored invisible part, aimed along the camera, character pivoted onto it each frame
		local part = Instance.new("Part")
		part.Name = "FluxusFlight"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.CFrame = lp.Character:GetPivot()
		part.Parent = workspace
		cflyPart = part
		bind("cframefly", RunService.Heartbeat, function()
			local ch, hh, rr = lp.Character, hum(), root()
			if not (ch and hh and rr) or not part.Parent then
				return
			end
			local oldPos = part.Position
			local cam = workspace.CurrentCamera.CFrame
			part.CFrame = CFrame.lookAt(oldPos, (cam * CFrame.new(0, 0, -250)).Position)
			hh:ChangeState(Enum.HumanoidStateType.Running)
			ch:PivotTo(part.CFrame)
			rr.AssemblyLinearVelocity = ZERO
			part.CFrame = part.CFrame * CFrame.new(getMoveVector(FL.speed))
		end)
	end
	return true
end

local function paintSwitch()
	if not switchBtn then
		return
	end
	local on = FL.on
	local col = paintGlow(switchBtn, switchStrokes, on)
	local icon = iconId(FL.mode == "fly" and FLY_ICON or CFLY_ICON)
	if icon then
		-- a custom icon keeps its own colors and always shows; the logo fallback only shows when BUTTON_GLYPH is on
		switchLogo.Visible = true
		applyIcon(switchLogo, icon)
		switchLogo.ImageColor3 = Color3.fromRGB(255, 255, 255)
		switchLogo.Rotation = 0
		switchLogo.Size = UDim2.new(ICON_SIZE, 0, ICON_SIZE, 0)
		switchLogo.Position = UDim2.new(0.5, 0, 0.5, 0)
	else
		switchLogo.Visible = BUTTON_GLYPH
		clearIcon(switchLogo)
		switchLogo.Image = IMG_LOGO
		TweenService:Create(switchLogo, GLOW_TI, { ImageColor3 = GLYPH_ON }):Play()
		switchLogo.Rotation = 45
		switchLogo.Size = UDim2.new(0.64243, 0, 0.64243, 0)
		switchLogo.Position = UDim2.new(0.48, 0, 0.54, 0)
	end
	TweenService:Create(switchLogo, GLOW_TI, { ImageTransparency = on and 0 or 0.12 }):Play()
	switchLabel.Text = FL.label .. (on and "  ON" or "  OFF")
	switchLabel.TextColor3 = col
end

local function hideSwitch()
	if switchBtn then
		pcall(function()
			switchBtn:Destroy()
		end)
		switchBtn, switchStrokes, switchLogo, switchLabel = nil, nil, nil, nil
	end
end

local function onSwitchClick()
	if not FL.mode then
		return
	end
	if FL.on then
		FL.on = false
		physStop()
	else
		if physStart() then
			FL.on = true
		else
			notify(FL.label:lower(), "no character", 2)
		end
	end
	paintSwitch()
end

local function showSwitch()
	if not switchBtn then
		switchBtn, switchStrokes, switchLogo = makeFButton("FlySwitch", UDim2.new(1, -44, 0.45, 0))
		switchLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 10),
			Size = UDim2.new(0, 90, 0, 12),
			FontFace = ff(W.ExtraBold),
			TextSize = 10,
			TextColor3 = ACCENT,
			TextStrokeTransparency = 0.55,
			ZIndex = 41,
			Text = "",
		}, switchBtn)
		makeDraggable(switchBtn, onSwitchClick)
	end
	paintSwitch()
end

local function flyKill()
	physStop()
	FL.mode = nil
	FL.on = false
	hideSwitch()
end

track(lp.CharacterAdded:Connect(function(c)
	if FL.mode == "fly" and FL.on then
		task.spawn(function()
			c:WaitForChild("HumanoidRootPart", 10)
			c:WaitForChild("Humanoid", 10)
			task.wait(0.1)
			if FL.mode == "fly" and FL.on and lp.Character == c then
				physStart()
			end
		end)
	end
end))

-- ===================== movement =====================

add({ "fly" }, "[speed]", "fly with E up and Q down, plus an on/off switch button", function(a)
	local speed = num(a[1], 50)
	if not root() or not hum() then
		return notify("fly", "no character", 2)
	end
	FL.mode, FL.speed, FL.on, FL.label = "fly", speed, true, "FLY"
	if not physStart() then
		flyKill()
		return notify("fly", "no character", 2)
	end
	showSwitch()
	notify("fly", "enabled at speed " .. speed .. ". Tap the switch button to pause or resume.", 1)
end)

add({ "cframefly", "cfly" }, "[speed]", "fly in the direction you look, plus an on/off switch button", function(a)
	local speed = num(a[1], 1)
	if not root() or not hum() then
		return notify("cframefly", "no character", 2)
	end
	prepControl()
	FL.mode, FL.speed, FL.on, FL.label = "cfly", speed, true, "CFLY"
	if not physStart() then
		flyKill()
		return notify("cframefly", "no character", 2)
	end
	showSwitch()
	notify("cframefly", "enabled at speed " .. speed .. ". Tap the switch button to pause or resume.", 1)
end)

add({ "bypassfly", "bfly" }, "[speed]", "fly in the direction you look without spawning extra objects, plus an on/off switch button", function(a)
	local speed = num(a[1], 1)
	if not root() or not hum() then
		return notify("bypassfly", "no character", 2)
	end
	prepControl()
	FL.mode, FL.speed, FL.on, FL.label = "bypass", speed, true, "BYPASS"
	if not physStart() then
		flyKill()
		return notify("bypassfly", "no character", 2)
	end
	showSwitch()
	notify("bypassfly", "enabled at speed " .. speed .. ". Tap the switch button to pause or resume.", 1)
end)

add({ "unfly", "uncframefly", "uncfly", "unbypassfly", "unbfly" }, "", "stop flying and remove the switch button", function()
	if not FL.mode then
		return notify("fly", "not flying", 2)
	end
	flyKill()
	notify("fly", "disabled", 1)
end)

add({ "loopwalkspeed", "loopws" }, "[speed]", "keep your walkspeed locked to a value", function(a)
	local speed = num(a[1], 32)
	local h = hum()
	if S.lwsOld == nil and h then
		S.lwsOld = h.WalkSpeed
	end
	unbind("loopws_pc")
	-- Stepped runs right before physics, so the value is ours when it is read. Games that rewrite WalkSpeed
	-- every frame from their own script are also caught the moment they write it (property signal below).
	local watched
	bind("loopws", RunService.Stepped, function()
		local hh = hum()
		if not hh then
			return
		end
		if hh.WalkSpeed ~= speed then
			hh.WalkSpeed = speed
		end
		if hh ~= watched then
			watched = hh
			unbind("loopws_pc")
			named["loopws_pc"] = hh:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
				if hh.WalkSpeed ~= speed then
					hh.WalkSpeed = speed
				end
			end)
		end
	end)
	notify("loopws", "looping walkspeed " .. speed, 1)
end)

add({ "unloopwalkspeed", "unloopws" }, "", "stop looping walkspeed", function()
	if not named["loopws"] then
		return notify("loopws", "not enabled", 2)
	end
	unbind("loopws")
	unbind("loopws_pc")
	local h = hum()
	if h then
		h.WalkSpeed = S.lwsOld or 16
	end
	S.lwsOld = nil
	notify("loopws", "disabled", 1)
end)

-- Backups for games that fight WalkSpeed. The number is the speed you want in studs per second: the script only
-- adds what the current WalkSpeed is missing, so a game that holds you at 16 gives you roughly `speed` in total
-- and a game that lets WalkSpeed through does not stack on top.
local function movingHumanoid()
	local hh, rr = hum(), root()
	if not hh or not rr or hh.Health <= 0 or hh.SeatPart then
		return nil
	end
	if hh.MoveDirection.Magnitude < 0.01 then
		return nil
	end
	return hh, rr
end

add({ "cframespeed", "cfs" }, "[speed]", "run faster by shifting your position a little each frame", function(a)
	local target = math.clamp(num(a[1], 50), 0, 1000)
	bind("cframespeed", RunService.Heartbeat, function(dt)
		local hh, rr = movingHumanoid()
		if not hh then
			return
		end
		local extra = target - hh.WalkSpeed
		if extra > 0 then
			rr.CFrame = rr.CFrame + hh.MoveDirection * extra * dt
		end
	end)
	notify("cframespeed", "target speed " .. target, 1)
end)

add({ "uncframespeed", "uncfs" }, "", "stop cframespeed", function()
	if not named["cframespeed"] then
		return notify("cframespeed", "not enabled", 2)
	end
	unbind("cframespeed")
	notify("cframespeed", "disabled", 1)
end)

-- bypassspeed: no WalkSpeed writes, no instances, no teleports. It only nudges the horizontal part of the root's
-- velocity right before physics, so the character still moves through normal collisions and the server sees a
-- smooth path. Vertical velocity (jumps, falls) is never touched.
add({ "bypassspeed", "bspeed", "bs" }, "[speed]", "run faster without changing your WalkSpeed", function(a)
	local target = math.clamp(num(a[1], 50), 0, 500)
	bind("bypassspeed", RunService.Stepped, function()
		local hh, rr = movingHumanoid()
		if not hh then
			return
		end
		local md = hh.MoveDirection
		local flat = Vector3.new(md.X, 0, md.Z)
		if flat.Magnitude < 0.01 then
			return
		end
		local v = rr.AssemblyLinearVelocity
		local cur = Vector3.new(v.X, 0, v.Z).Magnitude
		if cur >= target then
			return
		end
		local nxt = cur + (target - cur) * 0.5 -- ramps in over a few frames instead of snapping
		local dir = flat.Unit
		rr.AssemblyLinearVelocity = Vector3.new(dir.X * nxt, v.Y, dir.Z * nxt)
	end)
	notify("bypassspeed", "target speed " .. target, 1)
end)

add({ "unbypassspeed", "unbs", "unbspeed" }, "", "stop bypassspeed", function()
	if not named["bypassspeed"] then
		return notify("bypassspeed", "not enabled", 2)
	end
	unbind("bypassspeed")
	notify("bypassspeed", "disabled", 1)
end)

add({ "tpwalk", "tpw" }, "[speed]", "run faster by moving your whole character a little each frame", function(a)
	local target = math.clamp(num(a[1], 50), 0, 1000)
	bind("tpwalk", RunService.RenderStepped, function(dt)
		local hh = movingHumanoid()
		local ch = lp.Character
		if not hh or not ch then
			return
		end
		local extra = target - hh.WalkSpeed
		if extra > 0 then
			ch:TranslateBy(hh.MoveDirection * extra * dt)
		end
	end)
	notify("tpwalk", "target speed " .. target, 1)
end)

add({ "untpwalk", "untpw" }, "", "stop tpwalk", function()
	if not named["tpwalk"] then
		return notify("tpwalk", "not enabled", 2)
	end
	unbind("tpwalk")
	notify("tpwalk", "disabled", 1)
end)

add({ "loopjumppower", "loopjp" }, "[power]", "keep your jump power locked to a value", function(a)
	local power = num(a[1], 100)
	local h = hum()
	if S.ljpOld == nil and h then
		S.ljpOld = h.JumpPower
	end
	bind("loopjp", RunService.Heartbeat, function()
		local hh = hum()
		if hh then
			hh.UseJumpPower = true
			hh.JumpPower = power
		end
	end)
	notify("loopjp", "looping jump power " .. power, 1)
end)

add({ "unloopjumppower", "unloopjp" }, "", "stop looping jump power", function()
	if not named["loopjp"] then
		return notify("loopjp", "not enabled", 2)
	end
	unbind("loopjp")
	local h = hum()
	if h then
		h.JumpPower = S.ljpOld or 50
	end
	S.ljpOld = nil
	notify("loopjp", "disabled", 1)
end)

add({ "walkspeed", "ws", "speed" }, "[speed]", "set walkspeed once (no arg resets to 16)", function(a)
	local h = hum()
	if not h then
		return notify("ws", "no humanoid", 2)
	end
	local v = num(a[1], 16)
	h.WalkSpeed = v
	notify("ws", "walkspeed " .. v, 1)
end)

add({ "jumppower", "jp" }, "[power]", "set jump power once (no arg resets to 50)", function(a)
	local h = hum()
	if not h then
		return notify("jp", "no humanoid", 2)
	end
	local v = num(a[1], 50)
	h.UseJumpPower = true
	h.JumpPower = v
	notify("jp", "jump power " .. v, 1)
end)

-- noclip keeps a cached part list instead of calling GetDescendants every frame
local noclipOrig = {}
local ncChar, ncParts, ncConn = nil, {}, nil

local function ncTrack(p)
	if p:IsA("BasePart") then
		ncParts[#ncParts + 1] = p
		if noclipOrig[p] == nil then
			noclipOrig[p] = p.CanCollide
		end
	end
end

local function ncAttach(c)
	if ncConn then
		ncConn:Disconnect()
		ncConn = nil
	end
	ncChar = c
	ncParts = {}
	if not c then
		return
	end
	for _, p in ipairs(c:GetDescendants()) do
		ncTrack(p)
	end
	ncConn = c.DescendantAdded:Connect(ncTrack)
end

local function stopNoclip()
	unbind("noclip")
	if ncConn then
		ncConn:Disconnect()
		ncConn = nil
	end
	ncChar = nil
	ncParts = {}
	for part, v in pairs(noclipOrig) do
		if part.Parent then
			pcall(function()
				part.CanCollide = v
			end)
		end
	end
	noclipOrig = {}
end

add({ "noclip", "nc" }, "", "walk through walls", function()
	if named["noclip"] then
		return notify("noclip", "already enabled", 2)
	end
	bind("noclip", RunService.Stepped, function()
		local c = lp.Character
		if c ~= ncChar then
			ncAttach(c)
		end
		for i = 1, #ncParts do
			local p = ncParts[i]
			if p.CanCollide then
				p.CanCollide = false
			end
		end
	end)
	notify("noclip", "enabled", 1)
end)

add({ "unnoclip", "clip" }, "", "disable noclip", function()
	if not named["noclip"] then
		return notify("noclip", "not enabled", 2)
	end
	stopNoclip()
	notify("noclip", "disabled", 1)
end)

add({ "infjump", "infinitejump" }, "", "jump in mid-air", function()
	if named["infjump"] then
		return notify("infjump", "already enabled", 2)
	end
	bind("infjump", UIS.JumpRequest, function()
		local h = hum()
		if h then
			h:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end)
	notify("infjump", "enabled", 1)
end)

add({ "uninfjump" }, "", "disable infinite jump", function()
	if not named["infjump"] then
		return notify("infjump", "not enabled", 2)
	end
	unbind("infjump")
	notify("infjump", "disabled", 1)
end)

add({ "goto", "to" }, "<player>", "teleport next to a player", function(a)
	local t = getPlayers(a[1])[1]
	if not t or t == lp then
		return notify("goto", "player not found", 2)
	end
	local tr = t.Character and t.Character:FindFirstChild("HumanoidRootPart")
	if not tr or not lp.Character then
		return notify("goto", "missing character or root part", 2)
	end
	lp.Character:PivotTo(tr.CFrame * CFrame.new(0, 3, 4))
	notify("goto", "teleported to " .. t.Name, 1)
end)

add({ "tpcoords", "tpc" }, "<x> <y> <z>", "teleport to coordinates", function(a)
	local x, y, z = tonumber(a[1]), tonumber(a[2]), tonumber(a[3])
	if not (x and y and z) then
		return notify("tpcoords", "usage: tpcoords x y z", 3)
	end
	if not lp.Character then
		return notify("tpcoords", "no character", 2)
	end
	lp.Character:PivotTo(CFrame.new(x, y, z))
	notify("tpcoords", string.format("teleported to %.1f, %.1f, %.1f", x, y, z), 1)
end)

-- ===================== world / camera =====================

add({ "gravity", "grav" }, "[value]", "set workspace gravity (no arg resets to 196.2)", function(a)
	local v = num(a[1], 196.2)
	workspace.Gravity = v
	notify("gravity", "gravity " .. v, 1)
end)

add({ "fov" }, "[value]", "set camera field of view (no arg resets to 70)", function(a)
	local v = num(a[1], 70)
	workspace.CurrentCamera.FieldOfView = v
	notify("fov", "fov " .. v, 1)
end)

local fbSaved
add({ "fullbright", "fb" }, "", "remove darkness", function()
	if fbSaved then
		return notify("fullbright", "already enabled", 2)
	end
	fbSaved = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
		FogEnd = Lighting.FogEnd,
		GlobalShadows = Lighting.GlobalShadows,
	}
	Lighting.Ambient = Color3.new(1, 1, 1)
	Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
	Lighting.Brightness = 2
	Lighting.ClockTime = 14
	Lighting.FogEnd = 100000
	Lighting.GlobalShadows = false
	notify("fullbright", "enabled", 1)
end)

add({ "unfullbright", "unfb" }, "", "restore lighting", function()
	if not fbSaved then
		return notify("fullbright", "not enabled", 2)
	end
	for k, v in pairs(fbSaved) do
		Lighting[k] = v
	end
	fbSaved = nil
	notify("fullbright", "disabled", 1)
end)

add({ "view", "spectate" }, "<player>", "spectate a player", function(a)
	local t = getPlayers(a[1])[1]
	if not t or t == lp then
		return notify("view", "player not found", 2)
	end
	local th = t.Character and t.Character:FindFirstChildOfClass("Humanoid")
	if not th then
		return notify("view", "target has no humanoid", 2)
	end
	workspace.CurrentCamera.CameraSubject = th
	S.viewing = t
	notify("view", "spectating " .. t.Name, 1)
end)

add({ "unview", "unspectate" }, "", "stop spectating", function()
	local h = hum()
	if h then
		workspace.CurrentCamera.CameraSubject = h
	end
	S.viewing = nil
	notify("view", "camera restored", 1)
end)

-- ===================== character =====================

-- freeze: anchors the character and spawns a draggable squircle switch (same build as the fly switch)
SAFE("freeze", function()
local FZ = { shown = false, on = false }
local frzBtn, frzStrokes, frzLogo, frzLabel

local function setAnchored(v)
	local r = root()
	if r then
		pcall(function()
			r.Anchored = v
		end)
	end
	return r ~= nil
end

local function paintFreeze()
	if not frzBtn then
		return
	end
	local on = FZ.on
	local col = paintGlow(frzBtn, frzStrokes, on)
	local icon = iconId(FREEZE_ICON)
	if icon then
		frzLogo.Visible = true
		applyIcon(frzLogo, icon)
		frzLogo.ImageColor3 = Color3.fromRGB(255, 255, 255)
		frzLogo.Rotation = 0
		frzLogo.Size = UDim2.new(ICON_SIZE, 0, ICON_SIZE, 0)
		frzLogo.Position = UDim2.new(0.5, 0, 0.5, 0)
		TweenService:Create(frzLogo, GLOW_TI, { ImageTransparency = on and 0 or 0.12 }):Play()
	else
		frzLogo.Visible = false
	end
	frzLabel.Text = "FREEZE" .. (on and "  ON" or "  OFF")
	frzLabel.TextColor3 = col
end

local function hideFreeze()
	if frzBtn then
		pcall(function()
			frzBtn:Destroy()
		end)
		frzBtn, frzStrokes, frzLogo, frzLabel = nil, nil, nil, nil
	end
end

local function onFreezeClick()
	if not FZ.shown then
		return
	end
	if FZ.on then
		FZ.on = false
		setAnchored(false)
	elseif setAnchored(true) then
		FZ.on = true
	else
		notify("freeze", "no character", 2)
	end
	paintFreeze()
end

local function showFreeze()
	if not frzBtn then
		frzBtn, frzStrokes, frzLogo = makeFButton("FreezeSwitch", UDim2.new(1, -44, 0.62, 0))
		frzLabel = new("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 10),
			Size = UDim2.new(0, 90, 0, 12),
			FontFace = ff(W.ExtraBold),
			TextSize = 10,
			TextColor3 = ACCENT,
			TextStrokeTransparency = 0.55,
			ZIndex = 41,
			Text = "",
		}, frzBtn)
		makeDraggable(frzBtn, onFreezeClick)
	end
	paintFreeze()
end

local function freezeKill()
	if FZ.shown then
		setAnchored(false)
	end
	FZ.shown, FZ.on = false, false
	hideFreeze()
end

track(lp.CharacterAdded:Connect(function(c)
	if FZ.shown and FZ.on then
		task.spawn(function()
			c:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.1)
			if FZ.shown and FZ.on and lp.Character == c then
				setAnchored(true)
			end
		end)
	end
end))

add({ "freeze" }, "", "freeze in place, plus an on/off switch button", function()
	if not root() then
		return notify("freeze", "no character", 2)
	end
	setAnchored(true)
	FZ.shown, FZ.on = true, true
	showFreeze()
	notify("freeze", "frozen. Tap the switch button to pause or resume.", 1)
end)

add({ "unfreeze", "thaw" }, "", "unfreeze and remove the switch button", function()
	setAnchored(false)
	freezeKill()
	notify("freeze", "unfrozen", 1)
end)

FEAT.stops.freeze = freezeKill
FEAT.active.freeze = function()
	return FZ.shown and FZ.on
end
end)

-- ===================== invisible (depth trick + control panel) =====================
-- Every Heartbeat the root part is moved `depth` studs straight down so the server replicates that position,
-- then put back on the next RenderStepped so you still see and control yourself normally.

SAFE("invisible", function()
local INV = { on = false, depth = 12, busy = false, parts = {} }
local invRefresh = function() end -- repainted by the panel below
local invOpenUI, invCloseUI, invToggleUI

local function invGhost(on)
	if on then
		INV.parts = {}
		local c = lp.Character
		if c then
			for _, p in ipairs(c:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency == 0 then
					INV.parts[p] = p.Transparency
					p.Transparency = 0.5
				end
			end
		end
	else
		for p, orig in pairs(INV.parts) do
			if p.Parent then
				pcall(function()
					p.Transparency = orig
				end)
			end
		end
		INV.parts = {}
	end
end

local function invStop()
	unbind("invisible")
	unbind("invisible_died")
	if INV.on then
		INV.on = false
		invGhost(false)
	end
end

local function invStart()
	local h0 = hum()
	if not root() or not h0 then
		return false
	end
	invStop()
	INV.on = true
	INV.warned = false
	invGhost(true)
	-- a character that dies while invisible ends the effect instead of leaving the switch stuck on
	bind("invisible_died", h0.Died, function()
		invStop()
		invRefresh()
		notify("invisible", "stopped, your character died. Try a lower depth.", 3)
	end)
	bind("invisible", RunService.Heartbeat, function()
		if INV.busy then
			return
		end
		local rr, hh = root(), hum()
		if not rr or not hh then
			return
		end
		INV.busy = true
		pcall(function()
			local cf, camOff = rr.CFrame, hh.CameraOffset
			-- never go below the place's FallenPartsDestroyHeight: the server deletes parts under it, which kills you
			local depth = INV.depth
			local fp = workspace.FallenPartsDestroyHeight
			if fp > -1e8 then
				local room = math.max(1, cf.Position.Y - fp - 10)
				if depth > room then
					depth = room
					if not INV.warned then
						INV.warned = true
						task.spawn(notify, "invisible", string.format("depth limited to %d (FallenPartsDestroyHeight %d)", math.floor(room), math.floor(fp)), 3)
					end
				end
			end
			local down = cf * CFrame.new(0, -depth, 0)
			rr.CFrame = down
			hh.CameraOffset = down:ToObjectSpace(CFrame.new(cf.Position)).Position
			RunService.RenderStepped:Wait()
			if rr.Parent then
				rr.CFrame = cf
			end
			if hh.Parent then
				hh.CameraOffset = camOff
			end
		end)
		INV.busy = false
	end)
	return true
end

local function invSetDepth(v)
	if v ~= v then
		return
	end
	INV.depth = math.floor(math.clamp(v, 1, 100000))
end

track(lp.CharacterAdded:Connect(function()
	if INV.on then
		INV.on = false
		unbind("invisible")
		unbind("invisible_died")
		INV.parts = {}
	end
	invRefresh()
end))

do
	local PW, PH, HEAD, ROWH = 236, 116, 34, 34
	local TI = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local win = new("CanvasGroup", {
		Name = "invisible",
		BackgroundColor3 = BG,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		Position = UDim2.new(0, 14, 0.35, 0),
		Size = UDim2.new(0, PW, 0, PH),
		ZIndex = 30,
	}, gui)
	round(win, 14)
	stroke(win, Color3.fromRGB(255, 255, 255), 1, 0.88)
	local winScale = new("UIScale", { Scale = 0.95 }, win)

	-- header (drag handle)
	local head = new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -34, 0, HEAD),
	}, win)
	local dot = new("Frame", {
		BackgroundColor3 = DIM,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.new(0, 6, 0, 6),
	}, head)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 28, 0, 0),
		Size = UDim2.new(1, -28, 1, 0),
		FontFace = ff(W.ExtraBold),
		TextSize = 12,
		TextColor3 = ACCENT,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "INVISIBLE",
	}, head)

	local closeX = new("TextButton", {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 34, 0, HEAD),
		FontFace = ff(W.ExtraBold),
		TextSize = 13,
		TextColor3 = DIM,
		Text = "x",
	}, win)

	-- row: on/off switch
	local rowSwitch = new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, HEAD),
		Size = UDim2.new(1, 0, 0, ROWH),
	}, win)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		FontFace = ff(W.Medium),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(236, 239, 250),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Invisible",
	}, rowSwitch)
	local status = new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -62, 0.5, 0),
		Size = UDim2.new(0, 40, 0, 14),
		FontFace = ff(W.ExtraBold),
		TextSize = 10,
		TextColor3 = DIM,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "OFF",
	}, rowSwitch)
	local track_ = new("Frame", {
		BackgroundColor3 = CHIP,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 38, 0, 20),
	}, rowSwitch)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, track_)
	local knob = new("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.new(0, 14, 0, 14),
	}, track_)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, knob)

	-- row: depth value
	local rowDepth = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, HEAD + ROWH),
		Size = UDim2.new(1, 0, 0, ROWH + 4),
	}, win)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		FontFace = ff(W.Medium),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(236, 239, 250),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Depth  <font color=\"rgb(133,139,175)\">studs</font>",
		RichText = true,
	}, rowDepth)
	local chip = new("Frame", {
		BackgroundColor3 = CHIP,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 96, 0, 26),
	}, rowDepth)
	round(chip, 8)
	local chipStroke = stroke(chip, ACCENT, 1, 1)
	local depthBox = new("TextBox", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ClearTextOnFocus = false,
		MultiLine = false,
		FontFace = ff(W.SemiBold),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(236, 239, 250),
		PlaceholderColor3 = DIM,
		PlaceholderText = "12",
		Text = tostring(INV.depth),
	}, chip)

	invRefresh = function()
		local on = INV.on
		TweenService:Create(track_, TI, { BackgroundColor3 = on and ACCENT or CHIP, BackgroundTransparency = on and 0 or 0.2 }):Play()
		TweenService:Create(knob, TI, { Position = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }):Play()
		TweenService:Create(dot, TI, { BackgroundColor3 = on and ACCENT or DIM }):Play()
		status.Text = on and "ON" or "OFF"
		status.TextColor3 = on and ACCENT or DIM
		if not depthBox:IsFocused() then
			depthBox.Text = tostring(INV.depth)
		end
	end

	local function toggle()
		if INV.on then
			invStop()
		elseif not invStart() then
			notify("invisible", "no character", 2)
		end
		invRefresh()
	end

	track(rowSwitch.MouseButton1Click:Connect(toggle))
	track(closeX.MouseButton1Click:Connect(function()
		invCloseUI()
	end))
	track(closeX.MouseEnter:Connect(function()
		TweenService:Create(closeX, TI, { TextColor3 = TEXT }):Play()
	end))
	track(closeX.MouseLeave:Connect(function()
		TweenService:Create(closeX, TI, { TextColor3 = DIM }):Play()
	end))
	track(depthBox.Focused:Connect(function()
		TweenService:Create(chipStroke, TI, { Transparency = 0.25 }):Play()
	end))
	track(depthBox.FocusLost:Connect(function()
		TweenService:Create(chipStroke, TI, { Transparency = 1 }):Play()
		local v = tonumber(depthBox.Text)
		if v then
			invSetDepth(v)
		end
		depthBox.Text = tostring(INV.depth)
	end))

	-- drag by the header (mouse + touch); the move listener only lives while dragging
	local dragging = false
	track(head.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if (ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch) or dragging then
			return
		end
		dragging = true
		local startIn, startPos = input.Position, win.AbsolutePosition
		local moveConn, endConn
		moveConn = UIS.InputChanged:Connect(function(i)
			local mt = i.UserInputType
			if mt ~= Enum.UserInputType.MouseMovement and not (mt == Enum.UserInputType.Touch and i == input) then
				return
			end
			local d = i.Position - startIn
			local sz = gui.AbsoluteSize
			local x = math.clamp(startPos.X + d.X, 0, math.max(0, sz.X - PW))
			local y = math.clamp(startPos.Y + d.Y, 0, math.max(0, sz.Y - PH))
			win.Position = UDim2.fromOffset(x, y)
		end)
		endConn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				endConn:Disconnect()
				moveConn:Disconnect()
				dragging = false
			end
		end)
	end))

	local open, gen = false, 0

	invOpenUI = function()
		if open then
			return
		end
		open = true
		gen = gen + 1
		invRefresh()
		win.Visible = true
		TweenService:Create(win, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
		TweenService:Create(winScale, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	invCloseUI = function()
		if not open then
			return
		end
		open = false
		gen = gen + 1
		local my = gen
		depthBox:ReleaseFocus()
		TweenService:Create(win, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
		TweenService:Create(winScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.95 }):Play()
		task.delay(0.2, function()
			if gen == my and not open then
				win.Visible = false
			end
		end)
	end

	invToggleUI = function()
		if open then
			invCloseUI()
		else
			invOpenUI()
		end
	end
end

add({ "invisible", "invis", "ghost" }, "[depth]", "open the invisible panel (on/off switch and depth)", function(a)
	if a[1] then
		local v = tonumber(a[1])
		if not v then
			return notify("invisible", "depth must be a number", 2)
		end
		invSetDepth(v)
		invRefresh()
		invOpenUI()
		return notify("invisible", "depth " .. INV.depth, 1)
	end
	invToggleUI()
end)

add({ "uninvisible", "visible" }, "", "turn invisible off and close the panel", function()
	invStop()
	invRefresh()
	invCloseUI()
	notify("invisible", "off", 1)
end)

FEAT.stops.invisible = invStop
FEAT.active.invisible = function()
	return INV.on
end
end)

-- clicktp: either a "Click TP" tool in your backpack, or every tap/click teleports you to where you pointed
SAFE("clicktp", function()
local CTP = { mode = nil, tool = nil }

local function ctpGo(pos)
	local r = root()
	if r and pos then
		r.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) * (r.CFrame - r.CFrame.Position)
	end
end

local function ctpRay(origin, direction)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { lp.Character }
	local res = workspace:Raycast(origin, direction * 5000, params)
	return res and res.Position
end

local function ctpStop()
	unbind("clicktp")
	if CTP.tool then
		pcall(function()
			CTP.tool:Destroy()
		end)
	end
	CTP.tool, CTP.mode = nil, nil
end

local function ctpGiveTool()
	local bp = lp:FindFirstChildOfClass("Backpack")
	if not bp then
		return
	end
	if CTP.tool then
		pcall(function()
			CTP.tool:Destroy()
		end)
	end
	local tool = Instance.new("Tool")
	tool.Name = "Click TP"
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Activated:Connect(function()
		local m = UIS:GetMouseLocation() -- includes the top inset, which ViewportPointToRay expects
		local ray = workspace.CurrentCamera:ViewportPointToRay(m.X, m.Y)
		ctpGo(ctpRay(ray.Origin, ray.Direction))
	end)
	tool.Parent = bp
	CTP.tool = tool
end

local function ctpStart(mode)
	ctpStop()
	CTP.mode = mode
	if mode == "tool" then
		ctpGiveTool()
		notify("clicktp", "Click TP tool added to your backpack", 1)
	else
		bind("clicktp", UIS.InputBegan, function(input, processed)
			if processed then
				return
			end
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				local ray = workspace.CurrentCamera:ScreenPointToRay(input.Position.X, input.Position.Y)
				ctpGo(ctpRay(ray.Origin, ray.Direction))
			end
		end)
		notify("clicktp", "tap or click anywhere to teleport", 1)
	end
end

track(lp.CharacterAdded:Connect(function()
	if CTP.mode == "tool" then
		task.spawn(function()
			lp:WaitForChild("Backpack", 10)
			task.wait(0.5)
			if CTP.mode == "tool" then
				ctpGiveTool()
			end
		end)
	end
end))

add({ "clicktp", "ctp" }, "[tool|click]", "teleport to where you tap or click", function(a)
	local m = a[1] and a[1]:lower()
	if m == "tool" or m == "click" then
		return ctpStart(m)
	end
	notifyChoice("clicktp", "How should click teleport work?", {
		{ label = "TOOL", value = "tool" },
		{ label = "CLICK", value = "click" },
	}, ctpStart, 10)
end)

add({ "unclicktp", "unctp" }, "", "turn click teleport off", function()
	if not CTP.mode then
		return notify("clicktp", "not enabled", 2)
	end
	ctpStop()
	notify("clicktp", "disabled", 1)
end)

FEAT.stops.ctp = ctpStop
FEAT.active.clicktp = function()
	return CTP.mode ~= nil
end
end)

add({ "sit" }, "", "sit down", function()
	local h = hum()
	if not h then
		return notify("sit", "no humanoid", 2)
	end
	h.Sit = true
end)

add({ "respawn", "reset", "die" }, "", "reset your character", function()
	local h = hum()
	if not h then
		return notify("respawn", "no humanoid", 2)
	end
	notify("respawn", "respawning", 1)
	h.Health = 0
end)

add({ "refresh", "ref" }, "", "respawn at your current position", function()
	local r, h = root(), hum()
	if not r or not h then
		return notify("refresh", "no character", 2)
	end
	local cf = r.CFrame
	notify("refresh", "refreshing", 1)
	h.Health = 0
	local newc = lp.CharacterAdded:Wait()
	local nr = newc:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.15)
	if nr then
		newc:PivotTo(cf)
	end
end)

add({ "rejoin", "rj" }, "", "rejoin this server", function()
	notify("rejoin", "rejoining", 1)
	TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
end)

add({ "serverhop", "hop" }, "", "join a different public server", function()
	notify("serverhop", "searching for a server", 3)
	local found = {}
	local cursor = ""
	for _ = 1, 3 do
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100&cursor=" .. cursor
		local ok, res = pcall(function()
			return Http:JSONDecode(game:HttpGet(url))
		end)
		if not ok or type(res) ~= "table" or not res.data then
			break
		end
		for _, s in ipairs(res.data) do
			if s.id ~= game.JobId and s.playing < s.maxPlayers then
				found[#found + 1] = s.id
			end
		end
		cursor = res.nextPageCursor or ""
		if cursor == "" or #found >= 10 then
			break
		end
	end
	if #found == 0 then
		return notify("serverhop", "no server found (or HttpGet unsupported)", 2)
	end
	notify("serverhop", "teleporting", 1)
	TeleportService:TeleportToPlaceInstance(game.PlaceId, found[math.random(#found)], lp)
end)

add({ "antiafk", "noafk" }, "", "prevent the idle kick", function()
	if named["antiafk"] then
		return notify("antiafk", "already enabled", 2)
	end
	bind("antiafk", lp.Idled, function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new(0, 0))
	end)
	notify("antiafk", "enabled", 1)
end)

add({ "unantiafk", "unnoafk" }, "", "disable anti-afk", function()
	if not named["antiafk"] then
		return notify("antiafk", "not enabled", 2)
	end
	unbind("antiafk")
	notify("antiafk", "disabled", 1)
end)

local spinObj
local function stopSpin()
	if spinObj then
		pcall(function()
			spinObj:Destroy()
		end)
		spinObj = nil
	end
end

add({ "spin" }, "[speed]", "spin your character", function(a)
	local r = root()
	if not r then
		return notify("spin", "no character", 2)
	end
	stopSpin()
	spinObj = new("BodyAngularVelocity", {
		MaxTorque = Vector3.new(0, 9e9, 0),
		AngularVelocity = Vector3.new(0, num(a[1], 20), 0),
	}, r)
	notify("spin", "spinning", 1)
end)

add({ "unspin" }, "", "stop spinning", function()
	if not spinObj then
		return notify("spin", "not spinning", 2)
	end
	stopSpin()
	notify("spin", "stopped", 1)
end)

-- ===================== tools =====================

add({ "equiptools", "etools" }, "", "equip every tool in your backpack", function()
	local bp = lp:FindFirstChildOfClass("Backpack")
	local c = lp.Character
	if not bp or not c then
		return notify("equiptools", "missing backpack or character", 2)
	end
	local n = 0
	for _, t in ipairs(bp:GetChildren()) do
		if t:IsA("Tool") then
			t.Parent = c
			n = n + 1
		end
	end
	notify("equiptools", "equipped " .. n .. " tool(s)", 1)
end)

add({ "unequiptools", "utools" }, "", "unequip all tools", function()
	local h = hum()
	if not h then
		return notify("unequiptools", "no humanoid", 2)
	end
	h:UnequipTools()
	notify("unequiptools", "done", 1)
end)

add({ "notools", "removetools" }, "", "delete all your tools", function()
	local n = 0
	local function sweep(container)
		if not container then
			return
		end
		for _, t in ipairs(container:GetChildren()) do
			if t:IsA("Tool") then
				t:Destroy()
				n = n + 1
			end
		end
	end
	sweep(lp.Character)
	sweep(lp:FindFirstChildOfClass("Backpack"))
	notify("notools", "removed " .. n .. " tool(s)", 1)
end)

add({ "saveposition", "savepos" }, "", "save your position", function()
	if not lp.Character then
		return notify("savepos", "no character", 2)
	end
	S.savedPos = lp.Character:GetPivot()
	local p = S.savedPos.Position
	notify("savepos", string.format("saved %.0f, %.0f, %.0f", p.X, p.Y, p.Z), 1)
end)

add({ "loadposition", "loadpos" }, "", "teleport to the saved position", function()
	if not S.savedPos then
		return notify("loadpos", "nothing saved, use saveposition", 2)
	end
	if not lp.Character then
		return notify("loadpos", "no character", 2)
	end
	lp.Character:PivotTo(S.savedPos)
	notify("loadpos", "loaded", 1)
end)

-- ===================== esp (panel with feature toggles) =====================
-- Box is a SelectionBox around the character's bounding box, Fill is a Highlight fill, and the text label can show the
-- name, distance and health independently. The panel below owns every switch; `esp` opens it and turns esp on.

SAFE("esp", function()
local espFolder = new("Folder", { Name = "esp" }, gui)
local espObjs = {}
local espAcc = 0

local ESP = {
	on = false,
	box = true,
	fill = true,
	name = true,
	dist = true,
	health = true,
	hideTeam = false,
	range = 0, -- studs, 0 = no limit
}
local espRefresh = function() end -- repainted by the panel below
local espOpenUI, espCloseUI, espToggleUI

local function espRemove(p)
	local o = espObjs[p]
	if o then
		for _, k in ipairs({ "hl", "bb", "sb" }) do
			pcall(function()
				o[k]:Destroy()
			end)
		end
		espObjs[p] = nil
	end
end

local function espClear()
	for p in pairs(espObjs) do
		espRemove(p)
	end
end

local function espHide(o)
	o.hl.Enabled = false
	o.sb.Adornee = nil
	o.bb.Enabled = false
end

local function espStep(dt)
	espAcc = espAcc + dt
	if espAcc < 0.1 then
		return
	end
	espAcc = 0
	local mine = root()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp then
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if c and r and h then
				local o = espObjs[p]
				if not o then
					local hl = new("Highlight", {
						FillTransparency = 0.7,
						OutlineTransparency = 1,
						DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
					}, espFolder)
					local sb = new("SelectionBox", {
						LineThickness = 0.035,
						SurfaceTransparency = 1,
					}, espFolder)
					local bb = new("BillboardGui", {
						AlwaysOnTop = true,
						Size = UDim2.new(0, 170, 0, 34),
						StudsOffset = Vector3.new(0, 3.4, 0),
					}, espFolder)
					local lb = new("TextLabel", {
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 1, 0),
						Font = Enum.Font.Code,
						TextSize = 13,
						TextColor3 = TEXT,
						TextStrokeTransparency = 0.4,
					}, bb)
					o = { hl = hl, sb = sb, bb = bb, lb = lb }
					espObjs[p] = o
				end
				local friendly = p.Team ~= nil and p.Team == lp.Team
				local d = mine and (mine.Position - r.Position).Magnitude or 0
				if (ESP.hideTeam and friendly) or (ESP.range > 0 and d > ESP.range) then
					espHide(o)
				else
					local col = friendly and Color3.fromRGB(110, 230, 130) or Color3.fromRGB(235, 87, 87)
					o.hl.Enabled = ESP.fill
					o.hl.Adornee = c
					o.hl.FillColor = col
					o.sb.Adornee = ESP.box and c or nil
					o.sb.Color3 = col
					local lines = {}
					if ESP.name then
						lines[#lines + 1] = p.DisplayName
					end
					local info = {}
					if ESP.dist then
						info[#info + 1] = string.format("[%dm]", math.floor(d))
					end
					if ESP.health then
						local hp = h.Health
						if hp ~= hp then
							hp = 0
						end
						info[#info + 1] = string.format("%d HP", math.floor(hp))
					end
					if #info > 0 then
						lines[#lines + 1] = table.concat(info, " ")
					end
					o.bb.Enabled = #lines > 0
					o.bb.Adornee = r
					o.lb.TextColor3 = col
					o.lb.Text = table.concat(lines, "\n")
				end
			else
				espRemove(p)
			end
		end
	end
end

local function espStop()
	unbind("esp")
	unbind("esp_leave")
	espClear()
	ESP.on = false
end

local function espStart()
	espStop()
	ESP.on = true
	bind("esp", RunService.Heartbeat, espStep)
	bind("esp_leave", Players.PlayerRemoving, espRemove)
end

do
	local PW, HEAD, ROWH = 236, 34, 30
	local TI = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local FEATURES = {
		{ "Box", "box" },
		{ "Fill", "fill" },
		{ "Name", "name" },
		{ "Distance", "dist" },
		{ "Health", "health" },
		{ "Hide team", "hideTeam" },
	}
	local PH = HEAD + ROWH + #FEATURES * ROWH + ROWH + 14

	local win = new("CanvasGroup", {
		Name = "espui",
		BackgroundColor3 = BG,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		Position = UDim2.new(1, -(PW + 14), 0.35, 0),
		Size = UDim2.new(0, PW, 0, PH),
		ZIndex = 30,
	}, gui)
	round(win, 14)
	stroke(win, Color3.fromRGB(255, 255, 255), 1, 0.88)
	local winScale = new("UIScale", { Scale = 0.95 }, win)

	local head = new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -34, 0, HEAD),
	}, win)
	local dot = new("Frame", {
		BackgroundColor3 = DIM,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.new(0, 6, 0, 6),
	}, head)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 28, 0, 0),
		Size = UDim2.new(1, -28, 1, 0),
		FontFace = ff(W.ExtraBold),
		TextSize = 12,
		TextColor3 = ACCENT,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "ESP",
	}, head)
	local closeX = new("TextButton", {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 34, 0, HEAD),
		FontFace = ff(W.ExtraBold),
		TextSize = 13,
		TextColor3 = DIM,
		Text = "x",
	}, win)

	-- one switch row: label on the left, status text and a sliding switch on the right
	local painters = {}
	local function addRow(y, text, get, set, showStatus)
		local row = new("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, y),
			Size = UDim2.new(1, 0, 0, ROWH),
		}, win)
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 14, 0, 0),
			Size = UDim2.new(0.55, 0, 1, 0),
			FontFace = ff(W.Medium),
			TextSize = 13,
			TextColor3 = Color3.fromRGB(236, 239, 250),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = text,
		}, row)
		local status
		if showStatus then
			status = new("TextLabel", {
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -62, 0.5, 0),
				Size = UDim2.new(0, 40, 0, 14),
				FontFace = ff(W.ExtraBold),
				TextSize = 10,
				TextColor3 = DIM,
				TextXAlignment = Enum.TextXAlignment.Right,
				Text = "OFF",
			}, row)
		end
		local trk = new("Frame", {
			BackgroundColor3 = CHIP,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.new(0, 38, 0, 20),
		}, row)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, trk)
		local knob = new("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 3, 0.5, 0),
			Size = UDim2.new(0, 14, 0, 14),
		}, trk)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, knob)
		painters[#painters + 1] = function()
			local on = get()
			TweenService:Create(trk, TI, { BackgroundColor3 = on and ACCENT or CHIP, BackgroundTransparency = on and 0 or 0.2 }):Play()
			TweenService:Create(knob, TI, { Position = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }):Play()
			if status then
				status.Text = on and "ON" or "OFF"
				status.TextColor3 = on and ACCENT or DIM
			end
		end
		track(row.MouseButton1Click:Connect(function()
			set(not get())
			espRefresh()
		end))
	end

	addRow(HEAD, "ESP", function()
		return ESP.on
	end, function(v)
		if v then
			espStart()
		else
			espStop()
		end
	end, true)
	for i, f in ipairs(FEATURES) do
		local key = f[2]
		addRow(HEAD + ROWH * i, f[1], function()
			return ESP[key]
		end, function(v)
			ESP[key] = v
		end)
	end

	-- range value (0 = no limit)
	local rangeRow = new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, HEAD + ROWH * (#FEATURES + 1)),
		Size = UDim2.new(1, 0, 0, ROWH + 8),
	}, win)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		FontFace = ff(W.Medium),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(236, 239, 250),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Range  <font color=\"rgb(133,139,175)\">studs</font>",
		RichText = true,
	}, rangeRow)
	local chip = new("Frame", {
		BackgroundColor3 = CHIP,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 96, 0, 26),
	}, rangeRow)
	round(chip, 8)
	local chipStroke = stroke(chip, ACCENT, 1, 1)
	local rangeBox = new("TextBox", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ClearTextOnFocus = false,
		MultiLine = false,
		FontFace = ff(W.SemiBold),
		TextSize = 13,
		TextColor3 = Color3.fromRGB(236, 239, 250),
		PlaceholderColor3 = DIM,
		PlaceholderText = "0 = no limit",
		Text = "",
	}, chip)

	espRefresh = function()
		for _, f in ipairs(painters) do
			f()
		end
		TweenService:Create(dot, TI, { BackgroundColor3 = ESP.on and ACCENT or DIM }):Play()
		if not rangeBox:IsFocused() then
			rangeBox.Text = ESP.range > 0 and tostring(ESP.range) or ""
		end
	end

	track(rangeBox.Focused:Connect(function()
		TweenService:Create(chipStroke, TI, { Transparency = 0.25 }):Play()
	end))
	track(rangeBox.FocusLost:Connect(function()
		TweenService:Create(chipStroke, TI, { Transparency = 1 }):Play()
		local v = tonumber(rangeBox.Text)
		if v and v == v then
			ESP.range = math.floor(math.clamp(v, 0, 5000))
		elseif rangeBox.Text == "" then
			ESP.range = 0
		end
		espRefresh()
	end))
	track(closeX.MouseButton1Click:Connect(function()
		espCloseUI()
	end))
	track(closeX.MouseEnter:Connect(function()
		TweenService:Create(closeX, TI, { TextColor3 = TEXT }):Play()
	end))
	track(closeX.MouseLeave:Connect(function()
		TweenService:Create(closeX, TI, { TextColor3 = DIM }):Play()
	end))

	-- drag by the header (mouse + touch); the move listener only lives while dragging
	local dragging = false
	track(head.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if (ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch) or dragging then
			return
		end
		dragging = true
		local startIn, startPos = input.Position, win.AbsolutePosition
		local moveConn, endConn
		moveConn = UIS.InputChanged:Connect(function(i)
			local mt = i.UserInputType
			if mt ~= Enum.UserInputType.MouseMovement and not (mt == Enum.UserInputType.Touch and i == input) then
				return
			end
			local d = i.Position - startIn
			local sz = gui.AbsoluteSize
			win.Position = UDim2.fromOffset(
				math.clamp(startPos.X + d.X, 0, math.max(0, sz.X - PW)),
				math.clamp(startPos.Y + d.Y, 0, math.max(0, sz.Y - PH))
			)
		end)
		endConn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				endConn:Disconnect()
				moveConn:Disconnect()
				dragging = false
			end
		end)
	end))

	local open, gen = false, 0

	espOpenUI = function()
		if open then
			return
		end
		open = true
		gen = gen + 1
		espRefresh()
		win.Visible = true
		TweenService:Create(win, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
		TweenService:Create(winScale, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	espCloseUI = function()
		if not open then
			return
		end
		open = false
		gen = gen + 1
		local my = gen
		rangeBox:ReleaseFocus()
		TweenService:Create(win, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
		TweenService:Create(winScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.95 }):Play()
		task.delay(0.2, function()
			if gen == my and not open then
				win.Visible = false
			end
		end)
	end

	espToggleUI = function()
		if open then
			espCloseUI()
		else
			espOpenUI()
		end
	end
end

add({ "esp", "playeresp" }, "", "open the esp panel and turn esp on (box, fill, name, distance, health)", function()
	if not ESP.on then
		espStart()
	end
	espRefresh()
	espOpenUI()
end)

add({ "unesp" }, "", "turn esp off and close the panel", function()
	if not ESP.on then
		espCloseUI()
		return notify("esp", "not enabled", 2)
	end
	espStop()
	espRefresh()
	espCloseUI()
	notify("esp", "disabled", 1)
end)

FEAT.stops.esp = espStop
FEAT.active.esp = function()
	return ESP.on
end
end)

-- ===================== spasm =====================
-- Plays a fast shaking animation on top of everything else. The animation id is the one Infinite Yield's spasm is
-- remembered to use; it is NOT verified from a source here. If it does not load or has no length, the script falls
-- back to jittering every limb joint (not the root joint) by itself, which works on any rig.
SAFE("spasm", function()
	local SPASM_ANIM = "rbxassetid://33796059" -- [unverified, from memory of Infinite Yield]
	local SP = { on = false, anim = nil, trk = nil, joints = nil }

	local function spasmStop()
		unbind("spasm_flail")
		unbind("spasm_char")
		if SP.trk then
			pcall(function()
				SP.trk:Stop(0)
			end)
			SP.trk = nil
		end
		if SP.anim then
			pcall(function()
				SP.anim:Destroy()
			end)
			SP.anim = nil
		end
		if SP.joints then
			for m, c0 in pairs(SP.joints) do
				if m.Parent then
					m.C0 = c0
				end
			end
			SP.joints = nil
		end
		SP.on = false
	end

	local function flailStart(c)
		if SP.joints or not SP.on then
			return
		end
		SP.joints = {}
		for _, m in ipairs(c:GetDescendants()) do
			if m:IsA("Motor6D") and m.Name ~= "RootJoint" and m.Name ~= "Root" then
				SP.joints[m] = m.C0
			end
		end
		bind("spasm_flail", RunService.Heartbeat, function()
			for m, c0 in pairs(SP.joints) do
				if m.Parent then
					m.C0 = c0 * CFrame.Angles(math.rad(math.random(-55, 55)), math.rad(math.random(-55, 55)), math.rad(math.random(-55, 55)))
				end
			end
		end)
	end

	local function spasmStart()
		local h, c = hum(), lp.Character
		if not h or not c then
			return false
		end
		SP.on = true
		local ok = pcall(function()
			SP.anim = Instance.new("Animation")
			SP.anim.AnimationId = SPASM_ANIM
			local animator = h:FindFirstChildOfClass("Animator") or h
			SP.trk = animator:LoadAnimation(SP.anim)
			SP.trk.Priority = Enum.AnimationPriority.Action4
			SP.trk.Looped = true
			SP.trk:Play(0)
			SP.trk:AdjustSpeed(99)
		end)
		local trk = SP.trk
		task.delay(0.4, function()
			if SP.on and SP.trk == trk and (not ok or not trk or trk.Length <= 0 or not trk.IsPlaying) then
				flailStart(c)
			end
		end)
		bind("spasm_char", lp.CharacterAdded, function()
			spasmStop()
		end)
		return true
	end

	add({ "spasm", "spaz", "seizure" }, "", "make your character shake wildly", function()
		if SP.on then
			return notify("spasm", "already enabled", 2)
		end
		if not spasmStart() then
			return notify("spasm", "no character", 2)
		end
		notify("spasm", "enabled", 1)
	end)

	add({ "unspasm", "unspaz", "unseizure" }, "", "stop spasm", function()
		if not SP.on then
			return notify("spasm", "not enabled", 2)
		end
		spasmStop()
		notify("spasm", "disabled", 1)
	end)

	FEAT.stops.spasm = spasmStop
	FEAT.active.spasm = function()
		return SP.on
	end
end)

-- ===================== reach =====================
-- Enlarges the Handle of the tool you hold (or the first one in your backpack) so swings hit from further away.
SAFE("reach", function()
	local RCH = { on = false, size = 15, alpha = 0.8, tool = nil, orig = nil }
	local panel

	local function reachStop()
		unbind("reach")
		unbind("reach_char")
		if RCH.on and RCH.tool and RCH.orig then
			local h = RCH.tool:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				h.Size = RCH.orig.size
				h.Transparency = RCH.orig.alpha
			end
		end
		RCH.on, RCH.tool, RCH.orig = false, nil, nil
		if panel then
			panel.refresh()
		end
	end

	local function findTool()
		local c = lp.Character
		local t = c and c:FindFirstChildOfClass("Tool")
		if t then
			return t
		end
		local bp = lp:FindFirstChildOfClass("Backpack")
		return bp and bp:FindFirstChildOfClass("Tool")
	end

	local function reachStart()
		local tool = findTool()
		if not tool then
			notify("reach", "equip a tool first", 2)
			return false
		end
		local h = tool:FindFirstChild("Handle")
		if not h or not h:IsA("BasePart") then
			notify("reach", "that tool has no handle", 2)
			return false
		end
		RCH.on, RCH.tool = true, tool
		RCH.orig = { size = h.Size, alpha = h.Transparency }
		-- re-assert every frame: tools that reset their handle would otherwise quietly undo it
		bind("reach", RunService.Heartbeat, function()
			local hh = RCH.tool and RCH.tool:FindFirstChild("Handle")
			if not hh or not RCH.tool:IsDescendantOf(game) then
				return reachStop()
			end
			local want = Vector3.new(RCH.size, RCH.size, RCH.size)
			if hh.Size ~= want then
				hh.Size = want
			end
			if hh.Transparency ~= RCH.alpha then
				hh.Transparency = RCH.alpha
			end
		end)
		bind("reach_char", lp.CharacterAdded, function()
			reachStop()
		end)
		if panel then
			panel.refresh()
		end
		return true
	end

	panel = makePanel({
		name = "reachpanel",
		title = "REACH",
		rows = {
			{
				kind = "switch",
				label = "Enabled",
				get = function()
					return RCH.on
				end,
				toggle = function()
					if RCH.on then
						reachStop()
					else
						reachStart()
					end
					panel.refresh()
				end,
			},
			{
				kind = "num",
				label = "Reach",
				unit = "studs",
				get = function()
					return RCH.size
				end,
				set = function(v)
					RCH.size = math.clamp(v, 1, 500)
				end,
			},
		},
	})

	add({ "reach", "r" }, "[studs]", "open the reach panel and grow your tool handle (equip a tool first)", function(a)
		if a[1] then
			local v = tonumber(a[1])
			if not v then
				return notify("reach", "reach must be a number", 2)
			end
			RCH.size = math.clamp(v, 1, 500)
		end
		panel.open()
		if not RCH.on then
			reachStart()
		end
		panel.refresh()
		if RCH.on then
			notify("reach", "reach " .. RCH.size .. " studs", 1)
		end
	end)

	add({ "unreach", "unr" }, "", "turn reach off and close the panel", function()
		local was = RCH.on
		reachStop()
		panel.close()
		notify("reach", was and "disabled" or "not enabled", was and 1 or 2)
	end)

	FEAT.stops.reach = reachStop
	FEAT.active.reach = function()
		return RCH.on
	end
end)

-- ===================== airwalk / float =====================
-- An invisible 7x2x3 part follows just under your feet. Q / E nudge it down / up, R resets the offset.
SAFE("airwalk", function()
	local AW = { on = false, part = nil, height = -4, off = 0 }

	local function awStop()
		unbind("airwalk")
		unbind("airwalk_input")
		unbind("airwalk_died")
		unbind("airwalk_char")
		if AW.part then
			pcall(function()
				AW.part:Destroy()
			end)
			AW.part = nil
		end
		AW.on = false
	end

	local function awStart(height)
		local h, r = hum(), root()
		if not h or not r then
			return false
		end
		AW.on, AW.height, AW.off = true, height, 0
		local part = Instance.new("Part")
		part.Name = Http:GenerateGUID(false)
		part.Size = Vector3.new(7, 2, 3)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = true
		part.CanTouch = false
		part.CanQuery = false
		part.Parent = workspace
		AW.part = part
		bind("airwalk", RunService.Heartbeat, function()
			local rr = root()
			if not part.Parent then
				return awStop()
			end
			if rr then
				part.CFrame = rr.CFrame + Vector3.new(0, AW.height + AW.off, 0)
			end
		end)
		bind("airwalk_input", UIS.InputBegan, function(i, gp)
			if gp then
				return
			end
			if i.KeyCode == Enum.KeyCode.E then
				AW.off = AW.off + 0.125
			elseif i.KeyCode == Enum.KeyCode.Q then
				AW.off = AW.off - 0.125
			elseif i.KeyCode == Enum.KeyCode.R then
				AW.off = 0
			end
		end)
		bind("airwalk_died", h.Died, awStop)
		bind("airwalk_char", lp.CharacterAdded, awStop)
		return true
	end

	add({ "airwalk", "airw", "float" }, "[height]", "walk on air (Q down, E up, R reset)", function(a)
		if AW.on then
			return notify("airwalk", "already enabled", 2)
		end
		if not awStart(num(a[1], -4)) then
			return notify("airwalk", "no character", 2)
		end
		notify("airwalk", "enabled. Q / E move the platform, R resets it.", 1)
	end)

	add({ "unairwalk", "unairw", "unfloat" }, "", "turn airwalk off", function()
		if not AW.on then
			return notify("airwalk", "not enabled", 2)
		end
		awStop()
		notify("airwalk", "disabled", 1)
	end)

	FEAT.stops.airwalk = awStop
	FEAT.active.airwalk = function()
		return AW.on
	end
end)

-- ===================== vehicle control / vehicle fly =====================
-- speed mode: forward key multiplies your seat's speed, back key brakes, X stops the vehicle dead.
-- flight mode: the whole vehicle model flies where the camera looks (Q / E down / up).
-- Both only act while you sit in a VehicleSeat. vehiclefly is flight mode with a panel.
SAFE("vehicle", function()
	local VC = { on = false, mode = nil, accel = 0.025, brake = 0.15, max = 500, flight = 3, moved = false }
	local panel

	local function vcStop()
		unbind("vc_accel")
		unbind("vc_stop")
		unbind("vc_flight")
		unbind("vc_died")
		unbind("vc_char")
		if VC.moved and lp.Character then
			lp.Character.Parent = workspace
		end
		VC.on, VC.mode, VC.moved = false, nil, false
		if panel then
			panel.refresh()
		end
	end

	local function vcStart(mode, speed)
		local h, c = hum(), lp.Character
		if not h or not c then
			return false
		end
		if VC.on then
			vcStop()
		end
		prepControl()
		VC.on, VC.mode = true, mode
		if mode == "speed" then
			VC.accel = math.clamp((speed or 25) / 1000, 0.001, 0.09)
			bind("vc_accel", RunService.Heartbeat, function()
				local seat = h.SeatPart
				if not seat or not seat:IsA("VehicleSeat") then
					return
				end
				local mv = getMoveVector(1)
				local v = seat.AssemblyLinearVelocity
				if mv.Z < 0 then
					if v.Magnitude < VC.max then
						seat.AssemblyLinearVelocity = v * Vector3.new(1 + VC.accel, 1, 1 + VC.accel)
					end
				elseif mv.Z > 0 then
					seat.AssemblyLinearVelocity = v * Vector3.new(1 - VC.brake, 1, 1 - VC.brake)
				end
			end)
			bind("vc_stop", UIS.InputBegan, function(i, gp)
				if gp or i.KeyCode ~= Enum.KeyCode.X then
					return
				end
				local seat = h.SeatPart
				if seat and seat:IsA("VehicleSeat") then
					seat.AssemblyLinearVelocity = ZERO
					seat.AssemblyAngularVelocity = ZERO
					notify("vehiclecontrol", "vehicle stopped", 3)
				end
			end)
		else
			VC.flight = speed or VC.flight
			bind("vc_flight", RunService.Stepped, function()
				local seat = h.SeatPart
				if not seat or not seat:IsA("VehicleSeat") then
					return
				end
				local vehicle = seat:FindFirstAncestorWhichIsA("Model")
				if not vehicle then
					return
				end
				if c.Parent ~= vehicle then
					c.Parent = vehicle
					VC.moved = true
				end
				if not vehicle.PrimaryPart then
					vehicle.PrimaryPart = seat.Parent == vehicle and seat or vehicle:FindFirstChildWhichIsA("BasePart")
				end
				local cf = vehicle:GetPrimaryPartCFrame()
				local look = workspace.CurrentCamera.CFrame.LookVector
				local mv = getMoveVector(VC.flight)
				local vy = UIS:IsKeyDown(Enum.KeyCode.E) and VC.flight / 2 or (UIS:IsKeyDown(Enum.KeyCode.Q) and -VC.flight / 2 or 0)
				vehicle:SetPrimaryPartCFrame(CFrame.new(cf.Position, cf.Position + look) * CFrame.new(mv.X, vy, mv.Z))
				seat.AssemblyLinearVelocity = ZERO
				seat.AssemblyAngularVelocity = ZERO
			end)
		end
		bind("vc_died", h.Died, vcStop)
		bind("vc_char", lp.CharacterAdded, vcStop)
		if panel then
			panel.refresh()
		end
		return true
	end

	panel = makePanel({
		name = "vehiclefly",
		title = "VEHICLE FLY",
		rows = {
			{
				kind = "switch",
				label = "Enabled",
				get = function()
					return VC.on and VC.mode == "flight"
				end,
				toggle = function()
					if VC.on and VC.mode == "flight" then
						vcStop()
					elseif not vcStart("flight") then
						notify("vehiclefly", "no character", 2)
					end
					panel.refresh()
				end,
			},
			{
				kind = "num",
				label = "Speed",
				get = function()
					return VC.flight
				end,
				set = function(v)
					VC.flight = math.clamp(v, 0.1, 500)
				end,
			},
		},
	})

	add({ "vehiclecontrol", "vcontrol", "vctrl", "carcontrol" }, "[speed|flight] [speed]", "more control over the vehicle you sit in (speed or flight mode)", function(a)
		local mode, sp = "speed", nil
		if a[1] and a[1]:lower() == "flight" then
			mode, sp = "flight", num(a[2], nil)
		elseif a[1] and a[1]:lower() == "speed" then
			sp = num(a[2], nil)
		elseif a[1] then
			sp = tonumber(a[1])
			if not sp then
				return notify("vehiclecontrol", "use: vehiclecontrol [speed|flight] [number]", 2)
			end
		end
		if not vcStart(mode, sp) then
			return notify("vehiclecontrol", "no character", 2)
		end
		notify("vehiclecontrol", mode == "speed" and "on. Forward boosts, back brakes, X stops the vehicle." or "flight on. Look to steer, Q / E down and up.", 1)
	end)

	add({ "unvehiclecontrol", "unvcontrol", "unvctrl", "uncarcontrol" }, "", "turn vehicle control off", function()
		if not VC.on then
			return notify("vehiclecontrol", "not enabled", 2)
		end
		vcStop()
		notify("vehiclecontrol", "disabled", 1)
	end)

	add({ "vehiclefly", "vfly", "carfly" }, "[speed]", "open the vehicle fly panel and fly the vehicle you sit in", function(a)
		if a[1] then
			local v = tonumber(a[1])
			if not v then
				return notify("vehiclefly", "speed must be a number", 2)
			end
			VC.flight = math.clamp(v, 0.1, 500)
		end
		if not (VC.on and VC.mode == "flight") and not vcStart("flight") then
			return notify("vehiclefly", "no character", 2)
		end
		panel.open()
		panel.refresh()
		notify("vehiclefly", "on. Sit in a vehicle, look to steer, Q / E down and up.", 1)
	end)

	add({ "unvehiclefly", "unvfly", "uncarfly" }, "", "turn vehicle fly off and close the panel", function()
		local was = VC.on and VC.mode == "flight"
		if was then
			vcStop()
		end
		panel.close()
		notify("vehiclefly", was and "disabled" or "not enabled", was and 1 or 2)
	end)

	FEAT.stops.vehicle = function()
		vcStop()
		panel.close()
	end
	FEAT.active.vehiclecontrol = function()
		return VC.on and VC.mode == "speed"
	end
	FEAT.active.vehiclefly = function()
		return VC.on and VC.mode == "flight"
	end
end)

-- ===================== bhop =====================
-- Source-engine style bunnyhop: hold Space (or the jump button) to hop on landing without losing speed, and in the
-- air the strafe keys plus mouse movement add speed up to the cap. Mouse strafing needs a mouse (or shift lock).
-- Optional words after the numbers: camera (scriptable third person camera), autostrafe, nohud.
SAFE("bhop", function()
	local BH = { on = false }

	local function bhStop()
		unbind("bhop")
		unbind("bhop_cam")
		unbind("bhop_scroll")
		unbind("bhop_char")
		if BH.cam then
			local cam = workspace.CurrentCamera
			cam.CameraType = BH.camType or Enum.CameraType.Custom
			UIS.MouseBehavior = Enum.MouseBehavior.Default
			local h = hum()
			if h then
				h.AutoRotate = true
			end
		end
		if BH.hud then
			pcall(function()
				BH.hud:Destroy()
			end)
		end
		BH = { on = false }
	end

	local function bhVectors()
		local yaw
		if BH.cam then
			yaw = BH.yaw
		else
			local look = workspace.CurrentCamera.CFrame.LookVector
			yaw = math.atan2(-look.X, -look.Z)
		end
		return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)), Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	end

	local function bhStart(maxSpeed, accel, opts)
		if not hum() or not root() then
			return false
		end
		BH = {
			on = true,
			max = math.clamp(maxSpeed, 16, 500),
			accel = math.clamp(accel, 1, 2000),
			auto = opts.autostrafe,
			cam = opts.camera,
			mdx = 0,
			scroll = 0,
			lastScroll = 0,
			yaw = 0,
			pitch = 0,
			rp = RaycastParams.new(),
		}
		BH.rp.FilterType = Enum.RaycastFilterType.Exclude

		if BH.cam then
			local cam = workspace.CurrentCamera
			BH.camType = cam.CameraType
			cam.CameraType = Enum.CameraType.Scriptable
			UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
			local look = cam.CFrame.LookVector
			BH.yaw = math.atan2(-look.X, -look.Z)
			BH.pitch = math.clamp(math.asin(look.Y), -math.rad(60), math.rad(60))
		end

		if not opts.nohud then
			local hud = new("Frame", {
				Name = "bhophud",
				BackgroundColor3 = BG,
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0.88, 0),
				Size = UDim2.new(0, 120, 0, 30),
				ZIndex = 20,
			}, gui)
			round(hud, 9)
			BH.hud = hud
			BH.txt = new("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 22),
				FontFace = ff(W.ExtraBold),
				TextSize = 15,
				TextColor3 = TEXT,
				RichText = true,
				Text = "0",
				ZIndex = 21,
			}, hud)
			local barBg = new("Frame", {
				BackgroundColor3 = CHIP,
				BackgroundTransparency = 0.3,
				BorderSizePixel = 0,
				Position = UDim2.new(0, 8, 1, -6),
				Size = UDim2.new(1, -16, 0, 2),
				ZIndex = 21,
			}, hud)
			BH.bar = new("Frame", {
				BackgroundColor3 = ACCENT,
				BorderSizePixel = 0,
				Size = UDim2.new(0, 0, 1, 0),
				ZIndex = 22,
			}, barBg)
		end

		bind("bhop_scroll", UIS.InputChanged, function(i, gp)
			if not gp and i.UserInputType == Enum.UserInputType.MouseWheel then
				BH.scroll = BH.scroll + 1
				BH.lastScroll = os.clock()
			end
		end)

		bind("bhop_cam", RunService.RenderStepped, function()
			local d = UIS:GetMouseDelta()
			BH.mdx = d.X
			if not BH.cam then
				return
			end
			local r = root()
			if not r then
				return
			end
			BH.yaw = BH.yaw - d.X * 0.005
			BH.pitch = math.clamp(BH.pitch - d.Y * 0.003, -math.rad(70), math.rad(70))
			local target = r.Position + Vector3.new(0, 2, 0)
			local off = Vector3.new(
				math.sin(BH.yaw) * math.cos(BH.pitch),
				math.sin(BH.pitch),
				math.cos(BH.yaw) * math.cos(BH.pitch)
			) * 8
			BH.rp.FilterDescendantsInstances = { lp.Character }
			local hit = workspace:Raycast(target, off, BH.rp)
			local pos = hit and (hit.Position - off.Unit * 0.5) or (target + off)
			workspace.CurrentCamera.CFrame = CFrame.new(pos, target)
			local h = hum()
			if h then
				h.AutoRotate = false
				local flat = Vector3.new(-off.X, 0, -off.Z)
				if flat.Magnitude > 0.001 then
					r.CFrame = r.CFrame:Lerp(CFrame.new(r.Position, r.Position + flat.Unit), 0.15)
				end
			end
		end)

		bind("bhop", RunService.Heartbeat, function(dt)
			local h, r = hum(), root()
			if not h or not r then
				return
			end
			BH.rp.FilterDescendantsInstances = { lp.Character }
			local grounded = workspace:Raycast(r.Position, Vector3.new(0, -3.5, 0), BH.rp) ~= nil
			local state = h:GetState()
			local inAir = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
			local v = r.AssemblyLinearVelocity
			local hv = Vector3.new(v.X, 0, v.Z)

			if BH.txt then
				local ratio = math.clamp(hv.Magnitude / BH.max, 0, 1)
				BH.txt.Text = string.format("%.0f", hv.Magnitude)
				BH.bar.Size = UDim2.new(ratio, 0, 1, 0)
				BH.bar.BackgroundColor3 = ratio > 0.9 and ERR or (ratio > 0.7 and WARN or ACCENT)
			end

			local want = not UIS:GetFocusedTextBox() and (UIS:IsKeyDown(Enum.KeyCode.Space) or h.Jump)
			if BH.scroll > 0 then
				if os.clock() - BH.lastScroll < 0.5 then
					want = true
					BH.scroll = BH.scroll - 1
				else
					BH.scroll = 0
				end
			end
			if grounded and want and state ~= Enum.HumanoidStateType.Jumping then
				local keep = hv
				h:ChangeState(Enum.HumanoidStateType.Jumping)
				task.defer(function()
					local rr = root()
					if rr and keep.Magnitude > 0.1 then
						local cur = rr.AssemblyLinearVelocity
						rr.AssemblyLinearVelocity = Vector3.new(keep.X, cur.Y, keep.Z)
					end
				end)
			end

			if inAir then
				local _, side = bhVectors()
				local a, d = UIS:IsKeyDown(Enum.KeyCode.A), UIS:IsKeyDown(Enum.KeyCode.D)
				local md = BH.mdx
				local wish
				if BH.auto and math.abs(md) > 0.25 then
					wish = md > 0 and side or -side
				elseif math.abs(md) > 0.25 then
					if d and not a and md > 0 then
						wish = side
					elseif a and not d and md < 0 then
						wish = -side
					end
				end
				local nv = hv
				if wish then
					local addSpeed = 30 - nv:Dot(wish)
					if addSpeed > 0 then
						nv = nv + wish * math.min(BH.accel * dt, addSpeed)
					end
				end
				if nv.Magnitude > BH.max then
					nv = nv.Unit * BH.max
				end
				r.AssemblyLinearVelocity = Vector3.new(nv.X, v.Y, nv.Z)
			end
		end)

		bind("bhop_char", lp.CharacterAdded, function()
			BH.scroll = 0
			if BH.cam then
				workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
				UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
			end
		end)
		return true
	end

	add({ "bhop", "bunnyhop", "strafe" }, "[maxspeed] [airaccel] [camera] [autostrafe] [nohud]", "source style bunnyhop: hold jump to hop, strafe in the air to gain speed", function(a)
		if BH.on then
			return notify("bhop", "already enabled", 2)
		end
		local nums, opts = {}, {}
		for _, w in ipairs(a) do
			local n = tonumber(w)
			if n then
				nums[#nums + 1] = n
			else
				opts[w:lower()] = true
			end
		end
		if not bhStart(nums[1] or 120, nums[2] or 800, opts) then
			return notify("bhop", "no character", 2)
		end
		notify("bhop", string.format("on | max %d | air accel %d", BH.max, BH.accel), 1)
	end)

	add({ "unbhop", "unbunnyhop", "unstrafe" }, "", "turn bhop off", function()
		if not BH.on then
			return notify("bhop", "not enabled", 2)
		end
		bhStop()
		notify("bhop", "disabled", 1)
	end)

	FEAT.stops.bhop = bhStop
	FEAT.active.bhop = function()
		return BH.on
	end
end)

-- ===================== position saver =====================
-- Named positions, saved per game to a JSON file (needs the executor's writefile / readfile). Without file access
-- the list still works, but only until you rejoin.
SAFE("possaver", function()
	local FILE = "FluxusZ_positions_" .. game.PlaceId .. ".json"
	local canFS = type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function"
	local data = {}
	local gameName = "Unknown game"
	local listFrame, emptyLabel, drawList
	local TI = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	if canFS then
		local ok, res = pcall(function()
			if isfile(FILE) then
				return Http:JSONDecode(readfile(FILE))
			end
			return nil
		end)
		if ok and type(res) == "table" then
			data = res
		end
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
		end)
		if ok and info and info.Name then
			gameName = info.Name
		end
	end)

	local function persist()
		if canFS then
			pcall(writefile, FILE, Http:JSONEncode(data))
		end
	end

	local function savePosition(name)
		local r = root()
		if not r then
			return false, "no character"
		end
		name = name:gsub("^%s+", ""):gsub("%s+$", "")
		if name == "" then
			return false, "give it a name first"
		end
		local p = r.Position
		data[#data + 1] = { nm = name, gn = gameName, x = p.X, y = p.Y, z = p.Z }
		persist()
		if drawList then
			drawList()
		end
		return true
	end

	local function smallButton(parent, text, col, pos, size)
		local b = new("TextButton", {
			AutoButtonColor = false,
			BackgroundColor3 = col,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			Position = pos,
			Size = size,
			FontFace = ff(W.ExtraBold),
			TextSize = 10,
			TextColor3 = TEXT,
			Text = text,
		}, parent)
		round(b, 7)
		track(b.MouseEnter:Connect(function()
			TweenService:Create(b, TI, { BackgroundTransparency = 0.3 }):Play()
		end))
		track(b.MouseLeave:Connect(function()
			TweenService:Create(b, TI, { BackgroundTransparency = 0.55 }):Play()
		end))
		return b
	end

	local LIST_H = 200
	local panel = makePanel({
		name = "possaver",
		title = "POSITION SAVER",
		width = 300,
		rows = {},
		extraH = 4 + LIST_H + 8 + 30 + 20,
		build = function(win, y0)
			listFrame = new("ScrollingFrame", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.new(0, 8, 0, y0 + 6),
				Size = UDim2.new(1, -16, 0, LIST_H),
				CanvasSize = UDim2.new(0, 0, 0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = ACCENT,
				ScrollBarImageTransparency = 0.4,
			}, win)
			new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
			emptyLabel = new("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 8, 0, y0 + 6),
				Size = UDim2.new(1, -16, 0, LIST_H),
				FontFace = ff(W.Medium),
				TextSize = 12,
				TextColor3 = DIM,
				Text = "No saved positions yet",
			}, win)

			local inputY = y0 + 6 + LIST_H + 8
			local chip = new("Frame", {
				BackgroundColor3 = CHIP,
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				Position = UDim2.new(0, 8, 0, inputY),
				Size = UDim2.new(1, -86, 0, 30),
			}, win)
			round(chip, 8)
			local chipStroke = stroke(chip, ACCENT, 1, 1)
			local box = new("TextBox", {
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 10, 0, 0),
				Size = UDim2.new(1, -20, 1, 0),
				ClearTextOnFocus = false,
				MultiLine = false,
				FontFace = ff(W.Medium),
				TextSize = 12,
				TextColor3 = TEXT,
				PlaceholderText = "name this spot",
				PlaceholderColor3 = DIM,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "",
			}, chip)
			track(box.Focused:Connect(function()
				TweenService:Create(chipStroke, TI, { Transparency = 0.25 }):Play()
			end))
			track(box.FocusLost:Connect(function()
				TweenService:Create(chipStroke, TI, { Transparency = 1 }):Play()
			end))
			local saveBtn = smallButton(win, "SAVE", ACCENT, UDim2.new(1, -70, 0, inputY), UDim2.new(0, 62, 0, 30))
			local function doSave()
				local ok, why = savePosition(box.Text)
				if ok then
					box.Text = ""
					notify("possaver", "position saved", 1)
				else
					notify("possaver", why, 2)
				end
			end
			track(saveBtn.MouseButton1Click:Connect(doSave))
			track(box.FocusLost:Connect(function(enter)
				if enter then
					doSave()
				end
			end))
			new("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 8, 0, inputY + 34),
				Size = UDim2.new(1, -16, 0, 14),
				FontFace = ff(W.Medium),
				TextSize = 10,
				TextColor3 = DIM,
				Text = canFS and "Saved for this game and kept between sessions." or "No file access here: positions last until you rejoin.",
			}, win)
		end,
	})

	drawList = function()
		if not listFrame then
			return
		end
		for _, ch in ipairs(listFrame:GetChildren()) do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
		emptyLabel.Visible = #data == 0
		for i, e in ipairs(data) do
			local x, y, z = tonumber(e.x), tonumber(e.y), tonumber(e.z)
			if x and y and z then
				local row = new("Frame", {
					BackgroundColor3 = CHIP,
					BackgroundTransparency = 0.5,
					BorderSizePixel = 0,
					LayoutOrder = i,
					Size = UDim2.new(1, -4, 0, 44),
				}, listFrame)
				round(row, 9)
				new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 10, 0, 5),
					Size = UDim2.new(1, -112, 0, 18),
					FontFace = ff(W.SemiBold),
					TextSize = 13,
					TextColor3 = TEXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = tostring(e.nm or "position"),
				}, row)
				new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 10, 0, 23),
					Size = UDim2.new(1, -112, 0, 15),
					FontFace = ff(W.Medium),
					TextSize = 10,
					TextColor3 = DIM,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = string.format("%.0f, %.0f, %.0f", x, y, z),
				}, row)
				local tp = smallButton(row, "TP", ACCENT, UDim2.new(1, -96, 0.5, -11), UDim2.new(0, 42, 0, 22))
				local del = smallButton(row, "DEL", OFF_COL, UDim2.new(1, -50, 0.5, -11), UDim2.new(0, 42, 0, 22))
				track(tp.MouseButton1Click:Connect(function()
					local r = root()
					if r then
						r.CFrame = CFrame.new(x, y, z)
					else
						notify("possaver", "no character", 2)
					end
				end))
				track(del.MouseButton1Click:Connect(function()
					for k, v in ipairs(data) do
						if v == e then
							table.remove(data, k)
							break
						end
					end
					persist()
					drawList()
				end))
			end
		end
	end

	add({ "possaver", "positions", "poss", "savedpositions" }, "", "open the position saver: name, save and teleport back to spots", function()
		drawList()
		panel.open()
	end)

	FEAT.stops.possaver = function()
		panel.close()
	end
end)

-- ===================== F button =====================

-- Spawns in the middle of the top edge. The command bar opens right under it; if you drag the button sideways past
-- the bar's width, the bar goes back to the very top of the screen instead.
local openBtn, _, openLogo = makeFButton("OpenUI", UDim2.new(0.5, 0, 0, 32))
openLogo.ImageColor3 = ACCENT -- the F button logo is blue, like the badge in the command bar

-- ===================== command bar =====================
-- Same glass look as the notifications: translucent dark cards, no strokes, blue accents. The whole bar is one
-- CanvasGroup so it fades as a piece; the list only tweens when its height or the selected row actually changes.

local toggleBar
local closeBar

SAFE("cmdbar", function()
	local MAXROWS, ROWH, BAR_H = 5, 42, 46
	local PANEL_MAX = 6 + MAXROWS * ROWH + 6 + 26
	local ROOT_H = 3 + BAR_H + 8 + PANEL_MAX + 3
	local DEFAULTS = { "fly", "noclip", "walkspeed", "goto", "esp", "fullbright" }
	local ERR_RGB = "rgb(242,105,120)"
	local DIM_RGB = "rgb(133,139,175)"
	local ACC_RGB = "rgb(105,143,242)"

	-- commands that can be switched on, shown with an ON tag in the list
	local ACTIVE = {
		fly = function()
			return FL.mode == "fly"
		end,
		cframefly = function()
			return FL.mode == "cfly"
		end,
		noclip = function()
			return named["noclip"] ~= nil
		end,
		infjump = function()
			return named["infjump"] ~= nil
		end,
		antiafk = function()
			return named["antiafk"] ~= nil
		end,
		esp = function()
			return named["esp"] ~= nil
		end,
		loopwalkspeed = function()
			return named["loopws"] ~= nil
		end,
		loopjumppower = function()
			return named["loopjp"] ~= nil
		end,
		fullbright = function()
			return fbSaved ~= nil
		end,
		spin = function()
			return spinObj ~= nil
		end,
		cframespeed = function()
			return named["cframespeed"] ~= nil
		end,
		clicktp = function()
			return CTP.mode ~= nil
		end,
		bypassspeed = function()
			return named["bypassspeed"] ~= nil
		end,
		bypassfly = function()
			return FL.mode == "bypass" and FL.on
		end,
		tpwalk = function()
			return named["tpwalk"] ~= nil
		end,
	}
	for k, f in pairs(FEAT.active) do
		ACTIVE[k] = f
	end

	local GLASS = 0.3 -- background transparency of the bar and the list
	local backdrop = new("TextButton", {
		Name = "cmdbackdrop",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Visible = false,
		ZIndex = 15,
	}, gui)
	track(backdrop.MouseButton1Click:Connect(function()
		if closeBar then
			closeBar()
		end
	end))
	local barRoot = new("CanvasGroup", {
		Name = "cmdbar",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Size = UDim2.new(0.92, 0, 0, ROOT_H),
		Visible = false,
		ZIndex = 20,
	}, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(460, math.huge) }, barRoot)
	local barScale = new("UIScale", { Scale = 1 }, barRoot)

	local bar = new("Frame", {
		Name = "bar",
		BackgroundColor3 = BG,
		BackgroundTransparency = GLASS,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 3, 0, 3),
		Size = UDim2.new(1, -6, 0, BAR_H),
	}, barRoot)
	round(bar, 16)
	local barStroke = stroke(bar, ACCENT, 1, 0.9)

	-- FluxusZ logo, tinted blue, no frame
	local badge = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.new(0, 30, 0, 30),
	}, bar)
	new("ImageLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.48, 0, 0.54, 0),
		Size = UDim2.new(0.64243, 0, 0.64243, 0),
		Rotation = 45,
		Image = IMG_LOGO,
		ImageColor3 = ACCENT,
		ZIndex = 2,
	}, badge)

	local inputBox = new("TextBox", {
		Name = "input",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 50, 0, 0),
		Size = UDim2.new(1, -120, 1, 0),
		ClearTextOnFocus = false,
		MultiLine = false,
		ClipsDescendants = true,
		FontFace = ff(W.Medium),
		TextSize = 14,
		TextColor3 = Color3.fromRGB(236, 239, 250),
		PlaceholderColor3 = DIM,
		PlaceholderText = "type a command  (fly, ws 50, goto name)",
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, bar)

	local chip = new("Frame", {
		BackgroundColor3 = CHIP,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0, 52, 0, 22),
	}, bar)
	new("UICorner", { CornerRadius = UDim.new(0.4, 0) }, chip)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		FontFace = ff(W.ExtraBold),
		TextSize = 10,
		TextColor3 = DIM,
		Text = "ENTER",
	}, chip)

	local panel = new("Frame", {
		Name = "suggestions",
		BackgroundColor3 = BG,
		BackgroundTransparency = GLASS,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.new(0, 3, 0, 3 + BAR_H + 8),
		Size = UDim2.new(1, -6, 0, PANEL_MAX),
	}, barRoot)
	round(panel, 16)
	stroke(panel, Color3.fromRGB(255, 255, 255), 1, 0.92)

	local SEL_ALPHA = 0.82 -- selected row: blue tint over the glass
	local rows = {}
	for i = 1, MAXROWS do
		local r = new("TextButton", {
			Name = "row" .. i,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = ACCENT,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 6, 0, 6 + (i - 1) * ROWH),
			Size = UDim2.new(1, -12, 0, ROWH - 2),
			Visible = false,
		}, panel)
		round(r, 10)
		local top = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 5),
			Size = UDim2.new(0.64, -12, 0, 16),
			FontFace = ff(W.SemiBold),
			TextSize = 14,
			TextColor3 = TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			RichText = true,
			Text = "",
		}, r)
		local alias = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0.64, 0, 0, 7),
			Size = UDim2.new(0.36, -10, 0, 14),
			FontFace = ff(W.Medium),
			TextSize = 11,
			TextColor3 = DIM,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			RichText = true,
			Text = "",
		}, r)
		local desc = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 22),
			Size = UDim2.new(1, -22, 0, 14),
			FontFace = ff(W.Medium),
			TextSize = 12,
			TextColor3 = DIM,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "",
		}, r)
		rows[i] = { btn = r, top = top, alias = alias, desc = desc, want = 1 }
	end

	local footer = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 26),
	}, panel)
	new("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(1, -20, 0, 1),
	}, footer)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 1),
		Size = UDim2.new(1, -96, 1, -1),
		FontFace = ff(W.SemiBold),
		TextSize = 10,
		TextColor3 = DIM,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "TAB complete   UP/DOWN select   ENTER run   ESC close",
	}, footer)
	new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 1),
		Size = UDim2.new(0, 70, 1, -1),
		FontFace = ff(W.ExtraBold),
		TextSize = 10,
		TextColor3 = ACCENT,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = #order .. " CMDS",
	}, footer)

	-- text helpers
	local function esc(s)
		return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
	end

	local function hl(label, q)
		if q == "" then
			return esc(label)
		end
		local p = label:lower():find(q, 1, true)
		if not p then
			return esc(label)
		end
		return esc(label:sub(1, p - 1))
			.. '<font color="' .. ACC_RGB .. '">' .. esc(label:sub(p, p + #q - 1)) .. "</font>"
			.. esc(label:sub(p + #q))
	end

	local function trim(s)
		return s:match("^%s*(.-)%s*$")
	end

	local function setTxt(lbl, s)
		if lbl.Text ~= s then
			lbl.Text = s
		end
	end

	-- state
	local items, sel = {}, 1
	local recent = {}
	local cmdOpen = false
	local gen = 0
	local fixing = false
	local stripUntil = 0
	local lastH = -1

	local function subseq(s, q)
		local j = 1
		local qb = q:byte(j)
		for i = 1, #s do
			if s:byte(i) == qb then
				j = j + 1
				if j > #q then
					return true
				end
				qb = q:byte(j)
			end
		end
		return false
	end

	local function matchCmd(d, q)
		local best, bestName
		for _, n in ipairs(d.names) do
			local nl = n:lower()
			local sc
			if nl == q then
				sc = 0
			elseif nl:sub(1, #q) == q then
				sc = 1
			else
				local p = nl:find(q, 1, true)
				if p then
					sc = 2 + p / 100
				elseif #q >= 2 and subseq(nl, q) then
					sc = 3 + #nl / 100
				end
			end
			if sc and (not best or sc < best) then
				best, bestName = sc, n
			end
		end
		if not best and d.desc:lower():find(q, 1, true) then
			best, bestName = 4, d.names[1]
		end
		return best, bestName
	end

	local function cmdItems(q, pre)
		local list = {}
		if q == "" then
			local seen = {}
			for _, d in ipairs(recent) do
				if not seen[d] then
					seen[d] = true
					list[#list + 1] = { d = d, name = d.names[1] }
				end
			end
			for _, n in ipairs(DEFAULTS) do
				local d = cmds[n]
				if d and not seen[d] then
					seen[d] = true
					list[#list + 1] = { d = d, name = d.names[1] }
				end
			end
		else
			for i, d in ipairs(order) do
				local sc, nm = matchCmd(d, q)
				if sc then
					list[#list + 1] = { d = d, name = nm, sc = sc, i = i }
				end
			end
			table.sort(list, function(a, b)
				if a.sc ~= b.sc then
					return a.sc < b.sc
				end
				return a.i < b.i
			end)
		end
		local out = {}
		for i = 1, math.min(#list, MAXROWS) do
			local e = list[i]
			local d = e.d
			local others = {}
			for _, n in ipairs(d.names) do
				if n ~= e.name then
					others[#others + 1] = n
				end
			end
			local act = ACTIVE[d.names[1]]
			out[i] = {
				kind = "cmd",
				label = e.name,
				hlq = q,
				usage = d.usage,
				alias = table.concat(others, ", "),
				desc = d.desc,
				insert = pre .. e.name .. " ",
				on = act ~= nil and act() or false,
				prefix = e.sc == 0 or e.sc == 1,
			}
		end
		if #out == 0 then
			out[1] = {
				kind = "hint",
				label = "no command matches '" .. q .. "'",
				color = ERR_RGB,
				desc = "try fewer letters, or search by what it does",
			}
		end
		return out
	end

	local function playerItems(head, cur)
		local q = cur:lower()
		local found = {}
		local mine = root()
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= lp then
				local n, dn = p.Name:lower(), p.DisplayName:lower()
				local sc
				if q == "" or n:sub(1, #q) == q or dn:sub(1, #q) == q then
					sc = 1
				elseif n:find(q, 1, true) or dn:find(q, 1, true) then
					sc = 2
				end
				if sc then
					found[#found + 1] = { p = p, sc = sc }
				end
			end
		end
		table.sort(found, function(a, b)
			if a.sc ~= b.sc then
				return a.sc < b.sc
			end
			return a.p.Name:lower() < b.p.Name:lower()
		end)
		local out = {}
		for i = 1, math.min(#found, MAXROWS) do
			local p = found[i].p
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local where = "no character"
			if r and mine then
				where = math.floor((mine.Position - r.Position).Magnitude) .. " studs away"
			end
			out[i] = {
				kind = "player",
				label = p.Name,
				hlq = q,
				alias = (p.DisplayName ~= p.Name) and ("@" .. p.DisplayName) or "",
				desc = "player, " .. where,
				insert = head .. p.Name,
			}
		end
		return out
	end

	local function compute(text)
		local segStart = text:match("^.*;()") or 1
		local pre = text:sub(1, segStart - 1)
		local seg = text:sub(segStart)
		local lead, body = seg:match("^(%s*)(.*)$")
		local word, tail = body:match("^(%S*)(.*)$")
		if tail == "" then
			return cmdItems(word:lower(), pre .. lead)
		end
		local d = cmds[word:lower()]
		if not d then
			return {
				{
					kind = "hint",
					label = "unknown command '" .. word .. "'",
					color = ERR_RGB,
					desc = "delete back to the command name to search again",
				},
			}
		end
		if d.usage:find("<player>", 1, true) then
			local before, cur = body:match("^(.-)(%S*)$")
			local tokens = select(2, before:gsub("%S+", ""))
			if tokens == 1 then
				local list = playerItems(pre .. lead .. before, cur)
				if #list > 0 then
					return list
				end
				return {
					{
						kind = "hint",
						label = "no player matches '" .. cur .. "'",
						color = ERR_RGB,
						desc = d.names[1] .. " " .. d.usage,
					},
				}
			end
		end
		local act = ACTIVE[d.names[1]]
		local typed = word:lower()
		local shown = d.names[1]
		for _, n in ipairs(d.names) do
			if n:lower() == typed then
				shown = n
				break
			end
		end
		-- the command you typed is lit up in blue and the row is selected, so a valid command is obvious
		return {
			{
				kind = "hint",
				label = shown,
				usage = d.usage,
				alias = "ENTER to run",
				desc = d.desc,
				hlq = typed,
				tint = true,
				on = act ~= nil and act() or false,
			},
		}
	end

	local SEL_TI = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local PANEL_TI = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local function paintSel()
		for i, r in ipairs(rows) do
			local it = items[i]
			local on = (i == sel) and it ~= nil and (it.insert ~= nil or it.tint == true)
			local want = on and SEL_ALPHA or 1
			if r.want ~= want then
				r.want = want
				TweenService:Create(r.btn, SEL_TI, { BackgroundTransparency = want }):Play()
			end
		end
	end

	local function render()
		for i = 1, MAXROWS do
			local r, it = rows[i], items[i]
			if it then
				r.btn.Visible = true
				local name
				if it.color then
					name = '<font color="' .. it.color .. '">' .. esc(it.label) .. "</font>"
				else
					name = hl(it.label, it.hlq or "")
				end
				if it.usage and it.usage ~= "" then
					name = name .. '  <font color="' .. DIM_RGB .. '">' .. esc(it.usage) .. "</font>"
				end
				setTxt(r.top, name)
				local al = esc(it.alias or "")
				if it.on then
					al = '<font color="' .. ACC_RGB .. '">ON</font>' .. (al ~= "" and ("   " .. al) or "")
				end
				setTxt(r.alias, al)
				setTxt(r.desc, it.desc or "")
			else
				r.btn.Visible = false
			end
		end
		paintSel()
		local h = 6 + #items * ROWH + 6 + 26
		if h ~= lastH then
			local first = lastH < 0
			lastH = h
			local sz = UDim2.new(1, -6, 0, h)
			if first then
				panel.Size = sz
			else
				TweenService:Create(panel, PANEL_TI, { Size = sz }):Play()
			end
		end
	end

	local function refresh()
		items = compute(inputBox.Text)
		if sel > #items or sel < 1 then
			sel = 1
		end
		render()
	end

	local function setText(txt)
		fixing = false
		inputBox.Text = txt
		inputBox.CursorPosition = #txt + 1
	end

	local function moveSel(delta)
		local n = #items
		if n == 0 then
			return
		end
		sel = ((sel - 1 + delta) % n) + 1
		paintSel()
	end

	local function acceptSel()
		local it = items[sel]
		if it and it.insert then
			setText(it.insert)
		end
	end

	local function pushRecent(line)
		for part in line:gmatch("[^;]+") do
			local w = part:match("^%s*(%S+)")
			local d = w and cmds[w:lower()]
			if d then
				for i, v in ipairs(recent) do
					if v == d then
						table.remove(recent, i)
						break
					end
				end
				table.insert(recent, 1, d)
				while #recent > 8 do
					table.remove(recent)
				end
			end
		end
	end

	local function firstUnknown(line)
		for part in line:gmatch("[^;]+") do
			local w = part:match("^%s*(%S+)")
			if w and not cmds[w:lower()] then
				return w
			end
		end
		return nil
	end

	-- Fixed at the top of the screen. It never follows the F button, wherever the button is dragged.
	local function barY()
		return math.clamp(10, 0, math.max(0, gui.AbsoluteSize.Y - ROOT_H - 8))
	end

	-- the button spawns in the same top-centre spot the bar opens in, so it steps aside while the bar is open
	local function btnUnderBar()
		local sw = gui.AbsoluteSize.X
		local barW = math.min(sw * 0.92, 460)
		local c = openBtn.AbsolutePosition + openBtn.AbsoluteSize / 2
		local hw, hh = CLOSED.X.Offset / 2, CLOSED.Y.Offset / 2
		local top = barY()
		return c.X + hw > sw / 2 - barW / 2 and c.X - hw < sw / 2 + barW / 2 and c.Y + hh > top and c.Y - hh < top + ROOT_H
	end

	local function refocus()
		task.defer(function()
			if cmdOpen then
				inputBox:CaptureFocus()
				inputBox.CursorPosition = #inputBox.Text + 1
			end
		end)
	end

	local function openBar(fromKey)
		if cmdOpen then
			return
		end
		cmdOpen = true
		gen = gen + 1
		backdrop.Visible = true
		if btnUnderBar() then
			openBtn.Visible = false
		end
		if fromKey then
			stripUntil = os.clock() + 0.3
		end
		local y = barY()
		barRoot.Position = UDim2.new(0.5, 0, 0, y - 16)
		barScale.Scale = 0.95
		barRoot.Visible = true
		local info = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(barRoot, info, { Position = UDim2.new(0.5, 0, 0, y), GroupTransparency = 0 }):Play()
		TweenService:Create(barScale, info, { Scale = 1 }):Play()
		sel = 1
		fixing = true -- the Text = "" below must not trigger a second refresh
		inputBox.Text = ""
		fixing = false
		lastH = -1 -- snap the list to its height on open instead of animating from the last one
		refresh()
		refocus()
	end

	closeBar = function()
		if not cmdOpen then
			return
		end
		cmdOpen = false
		gen = gen + 1
		local my = gen
		backdrop.Visible = false
		openBtn.Visible = true
		inputBox:ReleaseFocus()
		local y = barRoot.Position.Y.Offset
		local info = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(barRoot, info, { Position = UDim2.new(0.5, 0, 0, y - 6), GroupTransparency = 1 }):Play()
		TweenService:Create(barScale, info, { Scale = 0.97 }):Play()
		task.delay(0.18, function()
			if gen == my and not cmdOpen then
				barRoot.Visible = false
			end
		end)
	end

	toggleBar = function(fromKey)
		if cmdOpen then
			closeBar()
		else
			openBar(fromKey)
		end
	end

	-- the bar's border lights up in the accent colour while you type
	track(inputBox.Focused:Connect(function()
		TweenService:Create(barStroke, PANEL_TI, { Transparency = 0.45 }):Play()
	end))
	track(inputBox.FocusLost:Connect(function()
		TweenService:Create(barStroke, PANEL_TI, { Transparency = 0.9 }):Play()
	end))

	-- row interaction
	for i, r in ipairs(rows) do
		track(r.btn.MouseEnter:Connect(function()
			if items[i] and items[i].insert and sel ~= i then
				sel = i
				paintSel()
			end
		end))
		track(r.btn.MouseButton1Click:Connect(function()
			local it = items[i]
			if it and it.insert then
				setText(it.insert)
				refocus()
			end
		end))
	end

	track(inputBox:GetPropertyChangedSignal("Text"):Connect(function()
		if fixing then
			return
		end
		local t = inputBox.Text
		local clean = t:gsub("\t", "")
		if os.clock() < stripUntil then
			clean = clean:gsub("%]", "")
		end
		if clean ~= t then
			fixing = true
			inputBox.Text = clean
			fixing = false
		end
		sel = 1
		refresh()
	end))

	track(inputBox.FocusLost:Connect(function(enter)
		if not enter or not cmdOpen then
			return
		end
		local line = trim(inputBox.Text)
		if line == "" then
			closeBar()
			return
		end
		local bad = firstUnknown(line)
		if bad then
			local guess = cmdItems(bad:lower(), "")[1]
			-- a clean single-command prefix completes on Enter instead of failing
			if guess and guess.kind == "cmd" and guess.prefix and not line:find(";", 1, true) then
				local rest = line:match("^%S+(.*)$") or ""
				if rest == "" then
					rest = " "
				end
				setText(guess.label .. rest)
				refocus()
				return
			end
			local msg = "unknown command '" .. bad .. "'"
			if guess and guess.kind == "cmd" then
				msg = msg .. ", did you mean '" .. guess.label .. "'?"
			end
			notify("cmd", msg, 2)
			refocus()
			return
		end
		pushRecent(line)
		runLine(line)
		fixing = true
		inputBox.Text = ""
		fixing = false
		closeBar()
	end))

	track(UIS.InputBegan:Connect(function(input, gp)
		local kc = input.KeyCode
		if cmdOpen then
			if kc == Enum.KeyCode.Escape then
				closeBar()
				return
			end
			if inputBox:IsFocused() then
				if kc == Enum.KeyCode.Up then
					moveSel(-1)
				elseif kc == Enum.KeyCode.Down then
					moveSel(1)
				elseif kc == Enum.KeyCode.Tab then
					acceptSel()
				end
				return
			end
		end
		if gp or UIS:GetFocusedTextBox() then
			return
		end
		if kc == Enum.KeyCode.RightBracket then
			toggleBar(true)
		end
	end))
end)

-- F button: tap opens / closes the command bar, drag moves it
makeDraggable(openBtn, function()
	if toggleBar then
		toggleBar(false)
	end
end)

-- chat prefix
track(lp.Chatted:Connect(function(msg)
	if msg:sub(1, 1) == "!" then
		runLine(msg:sub(2))
	end
end))

-- teardown
local function destroy()
	tearingDown = true
	-- every step is isolated: one failing cleanup must never leave the gui (and its F button) behind
	local function try(f, ...)
		local ok, err = pcall(f, ...)
		if not ok then
			warn("[FluxusAdmin] teardown: " .. tostring(err))
		end
	end
	try(flyKill)
	for _, f in pairs(FEAT.stops) do
		try(f)
	end
	try(stopNoclip)
	try(stopSpin)
	try(function()
		if fbSaved then
			for k, v in pairs(fbSaved) do
				Lighting[k] = v
			end
			fbSaved = nil
		end
	end)
	local names = {}
	for name in pairs(named) do
		names[#names + 1] = name
	end
	for _, name in ipairs(names) do
		try(unbind, name)
	end
	for _, c in ipairs(conns) do
		try(function()
			c:Disconnect()
		end)
	end
	conns = {}
	try(function()
		gui:Destroy()
	end)
	env.FluxusAdmin = nil
end

env.FluxusAdmin = { destroy = destroy, version = "1.9.0" }

print("[FluxusAdmin] loaded " .. #order .. " commands")
notify("Fluxus Admin", "loaded " .. #order .. " commands. Tap F or press ] to open the command bar.", 4)
if #FEAT.errors > 0 then
	notify("Fluxus Admin", "section errors: " .. table.concat(FEAT.errors, " | "), 2)
end
