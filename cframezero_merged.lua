--// CFrame Zero Runtime - Commands Only
--// Uses the scaled command UI shape from NewFixedUI in a commands-only runtime.

local Services = {
	Players = game:GetService("Players"),
	TweenService = game:GetService("TweenService"),
	UserInputService = game:GetService("UserInputService"),
	RunService = game:GetService("RunService"),
	Lighting = game:GetService("Lighting"),
	Workspace = game:GetService("Workspace"),
	StarterPlayer = game:GetService("StarterPlayer"),
	SoundService = game:GetService("SoundService"),
	GuiService = game:GetService("GuiService"),
	HttpService = game:GetService("HttpService"),
}

local LocalPlayer = Services.Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Content = Content or { fromUri = function(uri) return uri end }

local TweenService = Services.TweenService
local UserInputService = Services.UserInputService
local RunService = Services.RunService
local Lighting = Services.Lighting
local Workspace = Services.Workspace
local StarterPlayer = Services.StarterPlayer
local SoundService = Services.SoundService
local GuiService = Services.GuiService
local HttpService = Services.HttpService

local Env = _G
if typeof(getgenv) == "function" then
	local ok, genv = pcall(getgenv)
	if ok and type(genv) == "table" then
		Env = genv
	end
end

local Runtime = {
	Alive = true,
	Connections = {},
	Tweens = {},
	Threads = {},
	Refs = {},
	Commands = {},
	CommandRows = {},
	CategoryRows = {},
	OriginalLighting = nil,
	FullbrightObjectStates = {},
	FullbrightEnabled = false,
	HoveringMain = false,
	InputFocused = false,
	HintVisible = false,
	HintTarget = nil,
	HintRow = nil,
	HintHoverStamp = 0,
	HintHoverRow = nil,
	SanitizingInput = false,
	CloseStamp = 0,
	Settings = nil,
	SettingsOpen = false,
	InformationOpen = false,
	DefaultRows = nil,
	CapturingBind = false,
	DraggingSlider = false,
	FullbrightInputUpdating = false,
	FullbrightDropdownOpen = false,
	OnBoardingBlur = nil,
	DefaultClockTime = nil,
	DefaultShadowSoftness = nil,
}

--// Hint cursor tuning:
--// AnchorPoint controls which point of the hint follows the mouse.
--// Offset moves that attached point in pixels.
--// X: positive = right, negative = left.
--// Y: positive = down, negative = up.
--// Increase the Y anchor toward 1 to place more of the hint above the mouse; lower it to move the hint down.
--// Hint size is inside buildHint: Size = UDim2.fromOffset(185, 92).
local HintFollow = {
	AnchorPoint = Vector2.new(1, 0.78),
	Offset = Vector2.new(0, 40),
}


--// Main panel responsive layout:
--// Uses bottom-right pixel offsets instead of raw screen-scale positions.
--// This keeps the command panel visually locked to the same place on every monitor/window size.
local MainLayout = {
	RightOffset = 24,
	BottomOffset = -14,
	ClosedPeek = 34,
	Width = 285,
	Height = 315,
	MinWidth = 255,
	MinHeight = 285,
	MaxWidth = 300,
	MaxHeight = 335,
}

local function getMainResponsiveSize()
	local viewport = Vector2.new(1280, 720)
	local camera = workspace.CurrentCamera

	if camera then
		local cameraViewport = camera.ViewportSize
		if cameraViewport.X > 0 and cameraViewport.Y > 0 then
			viewport = cameraViewport
		end
	end

	local width = math.clamp(math.floor(viewport.X * 0.235), MainLayout.MinWidth, MainLayout.MaxWidth)
	local height = math.clamp(math.floor(width / 0.97), MainLayout.MinHeight, MainLayout.MaxHeight)

	return UDim2.fromOffset(width, height)
end

local function getMainOpenPosition()
	return UDim2.new(1, -MainLayout.RightOffset, 1, -MainLayout.BottomOffset)
end

local function getMainClosedPosition(main)
	local height = MainLayout.Height

	if main and main.AbsoluteSize.Y > 0 then
		height = main.AbsoluteSize.Y
	end

	return UDim2.new(1, -MainLayout.RightOffset, 1, math.max(height - MainLayout.ClosedPeek, 0))
end

local function applyMainResponsiveLayout(main)
	if not main then
		return
	end

	main.AnchorPoint = Vector2.new(1, 1)
	main.Size = getMainResponsiveSize()
end

Runtime.DefaultClockTime = Lighting.ClockTime
Runtime.DefaultShadowSoftness = Lighting.ShadowSoftness


-- ============================================================
-- opadmin dependencies (ported from boronidea/opadmin v3.16.0)
-- ============================================================

local services = {
	core_gui = gethui(),
	debris = cloneref(game:GetService('Debris')),
	tween_service = cloneref(game:GetService('TweenService')),
	players = cloneref(game:GetService('Players')),
	run_service = cloneref(game:GetService('RunService')),
	starter_player = cloneref(game:GetService('StarterPlayer')),
	teleport_service = cloneref(game:GetService('TeleportService')),
	text_chat_service = cloneref(game:GetService('TextChatService')),
	lighting = cloneref(game:GetService('Lighting')),
	user_input_service = cloneref(game:GetService('UserInputService')),
	replicated_storage = cloneref(game:GetService('ReplicatedStorage')),
	http = cloneref(game:GetService('HttpService')),
	gui_service = cloneref(game:GetService('GuiService')),
	marketplace_service = cloneref(game:GetService('MarketplaceService')),
	network_client = cloneref(game:GetService('NetworkClient')),
	sound_service = cloneref(game:GetService('SoundService'))
}

local stuff = {
	ver = '3.16.0',
	--[[   ^ ^ ^
		   | | | patch
		   | | minor
		   | major
	]]

	empty_function = function() end,
	destroy = game.Destroy,
	clone = game.Clone,
	connect = game.Changed.Connect,
	disconnect = nil,
	server_endpoint = nil,

	owner = services.players.LocalPlayer,
	owner_char = nil,

	ui = nil,
	open_keybind = nil,
	chat_prefix = nil,
	sim_range_reset = false,
	last_command = nil,

	rawrbxget = nil,
	rawrbxset = nil,

	default_ws = 16,
	default_jp = 50,

	is_mobile = services.user_input_service.TouchEnabled and not services.user_input_service.KeyboardEnabled,
	is_console = services.gui_service:IsTenFootInterface(),

	highlights = {},
	target = nil,
	active_notifications = {},
	max_notifications = 10,
	velocity_history = {},
	ping_samples = {},

	ui_notifications_template = nil,
	ui_notifications_main_container = nil,
	ui_cmdlist = nil,
	ui_cmdlist_template = nil,
	ui_cmdlist_commandlist = nil,
	update_keybinds = nil,

	frame_times = {},
	last_frame_time = 0,
	avg_fps = 60,
	avg_ping = 0
}

stuff.owner_char = stuff.owner.Character
if not stuff.owner_char then
	stuff.owner.CharacterAdded:Connect(function(char)
		stuff.owner_char = char
	end)
end

local function get_plrs(exclude)
	local plrs = {}
	for _, plr in services.players:GetPlayers() do
		if plr ~= exclude then
			table.insert(plrs, plr)
		end
	end
	return plrs
end
local parts_frozen = {}
local function add_part_to_freeze(part)
	table.insert(parts_frozen,{Part = part,CFrame = part.CFrame})
end
local function remove_part_from_freeze(part)
	for i,v in pairs(parts_frozen) do
		if v.Part == part then
			table.remove(parts_frozen,i)
		end
	end
end
local function get_plr(name)
	if not name then return {} end

	local lower_name = name:lower()
	local all_plrs = get_plrs()

	local special_selectors;special_selectors = {
		['@random'] = function() return #all_plrs > 0 and {all_plrs[math.random(#all_plrs)]} or {} end,
		['@rand'] = function() return special_selectors['@random']() end,
		['@r'] = function() return special_selectors['@random']() end,

		['@self'] = function() return {stuff.owner} end,
		['@me'] = function() return {stuff.owner} end,
		['@s'] = function() return {stuff.owner} end,
		['@m'] = function() return {stuff.owner} end,

		['@everyone'] = function() return all_plrs end,
		['@all'] = function() return all_plrs end,
		['@e'] = function() return all_plrs end,
		['@a'] = function() return all_plrs end,

		['@others'] = function()
			local others = {}
			for _, plr in all_plrs do
				if plr ~= stuff.owner then
					table.insert(others, plr)
				end
			end
			return others
		end,
		['@other'] = function() return special_selectors['@others']() end,
		['@o'] = function() return special_selectors['@others']() end,

		['@view'] = function()
			local subject = workspace.CurrentCamera.CameraSubject
			if subject and subject.Parent then
				local plr = services.players:GetPlayerFromCharacter(subject.Parent)
				return plr and {plr} or {}
			end
			return {}
		end,
		['@v'] = function() return special_selectors['@view']() end,

		['@enemies'] = function()
			local enemies = {}
			for _, plr in all_plrs do
				if plr ~= stuff.owner then
					if not plr.Team or plr.Team ~= stuff.owner.Team then
						table.insert(enemies, plr)
					end
				end
			end
			return enemies
		end,
		['@enemy'] = function() return special_selectors['@enemies']() end,

		['@team'] = function()
			local teammates = {}
			for _, plr in all_plrs do
				if plr ~= stuff.owner and plr.Team and plr.Team == stuff.owner.Team then
					table.insert(teammates, plr)
				end
			end
			return teammates
		end,
		['@teammates'] = function() return special_selectors['@team']() end,
		['@allies'] = function() return special_selectors['@team']() end,
		['@t'] = function() return special_selectors['@team']() end,

		['@friends'] = function()
			local friends = {}
			for _, plr in all_plrs do
				if plr ~= stuff.owner then
					local success, is_friend = pcall(function()
						return stuff.owner:IsFriendsWith(plr.UserId)
					end)
					if success and is_friend then
						table.insert(friends, plr)
					end
				end
			end
			return friends
		end,
		['@friend'] = function() return special_selectors['@friends']() end,

		['@nonfriends'] = function()
			local non_friends = {}
			for _, plr in all_plrs do
				if plr ~= stuff.owner then
					local success, is_friend = pcall(function()
						return stuff.owner:IsFriendsWith(plr.UserId)
					end)
					if success and not is_friend then
						table.insert(non_friends, plr)
					elseif not success then
						table.insert(non_friends, plr)
					end
				end
			end
			return non_friends
		end,
		['@notfriends'] = function() return special_selectors['@nonfriends']() end,
		['@strangers'] = function() return special_selectors['@nonfriends']() end,

		['@armed'] = function()
			local armed = {}
			for _, plr in all_plrs do
				if plr.Character and plr.Character:FindFirstChildOfClass('Tool') then
					table.insert(armed, plr)
				end
			end
			return armed
		end,
		['@hastool'] = function() return special_selectors['@armed']() end,

		['@unarmed'] = function()
			local unarmed = {}
			for _, plr in all_plrs do
				if plr.Character and not plr.Character:FindFirstChildOfClass('Tool') then
					table.insert(unarmed, plr)
				end
			end
			return unarmed
		end,
		['@notool'] = function() return special_selectors['@unarmed']() end,

		['@grounded'] = function()
			local grounded = {}
			for _, plr in all_plrs do
				if plr.Character then
					local hum = plr.Character:FindFirstChildOfClass('Humanoid')
					if hum and hum.FloorMaterial ~= Enum.Material.Air then
						table.insert(grounded, plr)
					end
				end
			end
			return grounded
		end,
		['@onground'] = function() return special_selectors['@grounded']() end,

		['@moving'] = function()
			local moving = {}
			for _, plr in all_plrs do
				if plr.Character then
					local hrp = plr.Character:FindFirstChild('HumanoidRootPart')
					if hrp then
						local vel = hrp.AssemblyLinearVelocity
						local h_speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
						if h_speed > 1 then
							table.insert(moving, plr)
						end
					end
				end
			end
			return moving
		end,

		['@onscreen'] = function()
			local on_screen = {}
			local camera = workspace.CurrentCamera

			for _, plr in all_plrs do
				if plr.Character then
					local hrp = plr.Character:FindFirstChild('HumanoidRootPart')
					if hrp then
						local _, visible = camera:WorldToViewportPoint(hrp.Position)
						if visible then
							table.insert(on_screen, plr)
						end
					end
				end
			end
			return on_screen
		end,
		['@screen'] = function() return special_selectors['@onscreen']() end,

		['@offscreen'] = function()
			local off_screen = {}
			local camera = workspace.CurrentCamera

			for _, plr in all_plrs do
				if plr.Character then
					local hrp = plr.Character:FindFirstChild('HumanoidRootPart')
					if hrp then
						local _, visible = camera:WorldToViewportPoint(hrp.Position)
						if not visible then
							table.insert(off_screen, plr)
						end
					end
				end
			end
			return off_screen
		end,

		['@lowhp'] = function()
			local low_hp = {}
			for _, plr in all_plrs do
				if plr.Character then
					local hum = plr.Character:FindFirstChildOfClass('Humanoid')
					if hum and hum.Health > 0 and hum.Health <= hum.MaxHealth * 0.3 then
						table.insert(low_hp, plr)
					end
				end
			end
			return low_hp
		end,
		['@lowhealth'] = function() return special_selectors['@lowhp']() end,
		['@weak'] = function() return special_selectors['@lowhp']() end,

		['@fullhp'] = function()
			local full_hp = {}
			for _, plr in all_plrs do
				if plr.Character then
					local hum = plr.Character:FindFirstChildOfClass('Humanoid')
					if hum and hum.Health >= hum.MaxHealth then
						table.insert(full_hp, plr)
					end
				end
			end
			return full_hp
		end,
		['@fullhealth'] = function() return special_selectors['@fullhp']() end,

		['@newest'] = function()
			local newest, newest_time = nil, 0
			for _, plr in all_plrs do
				if plr.AccountAge and plr.AccountAge < 365 then
					if not newest or plr.AccountAge < newest_time then
						newest = plr
						newest_time = plr.AccountAge
					end
				end
			end
			return newest and {newest} or {}
		end,
		['@new'] = function() return special_selectors['@newest']() end,

		['@oldest'] = function()
			local oldest, oldest_time = nil, 0
			for _, plr in all_plrs do
				if plr.AccountAge and plr.AccountAge > oldest_time then
					oldest = plr
					oldest_time = plr.AccountAge
				end
			end
			return oldest and {oldest} or {}
		end,
		['@old'] = function() return special_selectors['@oldest']() end,
		['@veteran'] = function() return special_selectors['@oldest']() end,

		['@facing'] = function()
			local facing = {}
			local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
			if not owner_hrp then return {} end

			for _, plr in all_plrs do
				if plr ~= stuff.owner and plr.Character then
					local hrp = plr.Character:FindFirstChild('HumanoidRootPart')
					if hrp then
						local to_me = (owner_hrp.Position - hrp.Position).Unit
						local their_look = hrp.CFrame.LookVector
						if to_me:Dot(their_look) > 0.7 then
							table.insert(facing, plr)
						end
					end
				end
			end
			return facing
		end,
		['@lookingat'] = function() return special_selectors['@facing']() end
	}

	if special_selectors[lower_name] then
		return special_selectors[lower_name]()
	end

	if lower_name:sub(1, 1) == '#' then
		local team_name = lower_name:sub(2):gsub('%s', '')
		local matched_players = {}

		for _, team in services.teams:GetTeams() do
			local team_name_lower = team.Name:lower():gsub('%s', '')
			if team_name_lower:match('^' .. team_name) or team_name_lower:find(team_name, 1, true) then
				for _, plr in team:GetPlayers() do
					table.insert(matched_players, plr)
				end
				break
			end
		end

		if #matched_players == 0 then
			for _, team in services.teams:GetTeams() do
				local team_name_lower = team.Name:lower():gsub('%s', '')
				if team_name_lower:find(team_name, 1, true) then
					for _, plr in team:GetPlayers() do
						table.insert(matched_players, plr)
					end
					break
				end
			end
		end

		return #matched_players > 0 and matched_players or nil
	end

	if lower_name:match('^%%d+$') then
		local user_id = tonumber(lower_name:sub(2))
		if user_id then
			for _, plr in all_plrs do
				if plr.UserId == user_id then
					return {plr}
				end
			end
		end
		return nil
	end

	if lower_name:match('^%*') then
		local pattern = lower_name:sub(2)
		local matched = {}
		for _, plr in all_plrs do
			if plr.Name:lower():find(pattern) or plr.DisplayName:lower():find(pattern) then
				table.insert(matched, plr)
			end
		end
		return #matched > 0 and matched or nil
	end

	lower_name = lower_name:gsub('%s', '')
	for _, plr in all_plrs do
		if plr.Name:lower():match('^' .. lower_name) or plr.DisplayName:lower():match('^' .. lower_name) then
			return {plr}
		end
	end

	for _, plr in all_plrs do
		if plr.Name:lower():find(lower_name, 1, true) or plr.DisplayName:lower():find(lower_name, 1, true) then
			return {plr}
		end
	end

	return nil
end

local function hwait(sig)
	return services.run_service[sig and tostring(sig) or 'Heartbeat']:Wait()
end

local function protect_gui(gui)
	if syn and syn.protect_gui then
		syn.protect_gui(gui)
		stuff.rawrbxset(gui, 'Parent', services.core_gui)
	elseif services.core_gui:FindFirstChild('RobloxGui') then
		stuff.rawrbxset(gui, 'Parent', services.core_gui.RobloxGui)
	else
		stuff.rawrbxset(gui, 'Parent', services.core_gui)
	end
end

local function deep_copy(t)
	if type(t) ~= 'table' then return t end
	local copy = {}
	for k, v in t do
		copy[deep_copy(k)] = deep_copy(v)
	end
	return copy
end

local function update_performance_stats()
	local now = tick()
	local dt = now - stuff.last_frame_time
	stuff.last_frame_time = now

	table.insert(stuff.frame_times, dt)
	if #stuff.frame_times > 60 then
		table.remove(stuff.frame_times, 1)
	end

	local sum = 0
	for _, t in stuff.frame_times do
		sum = sum + t
	end
	stuff.avg_fps = #stuff.frame_times / sum

	local ping = stuff.owner:GetNetworkPing()
	table.insert(stuff.ping_samples, ping)
	if #stuff.ping_samples > 30 then
		table.remove(stuff.ping_samples, 1)
	end

	local ping_sum = 0
	for _, p in stuff.ping_samples do
		ping_sum = ping_sum + p
	end
	stuff.avg_ping = (ping_sum / #stuff.ping_samples) * 1000
end

local function quick_predict_position(player, future)
	local char = player.Character
	if not char then return end
	if future == nil  then
		future  = ((char:FindFirstChildOfClass("Humanoid").WalkSpeed * 68.75) / 100)
	end

	local hrp = char:FindFirstChild('HumanoidRootPart')
	local humanoid = char:FindFirstChild('Humanoid')
	if not (hrp and humanoid) then return end

	local move_dir = humanoid.MoveDirection
	if move_dir == Vector3.zero then
		return hrp.CFrame
	end

	return hrp.CFrame + move_dir * future
end

local function predict_position(target, options)
	options = options or {}

	local base_time = options.time or 0.1
	local use_velocity = options.velocity ~= false
	local use_movedir = options.movedir ~= false
	local use_ping = options.ping ~= false
	local use_acceleration = options.acceleration or false
	local fallback_speed = options.fallback_speed or 16

	local character, part

	if typeof(target) == 'Instance' then
		if target:IsA('Model') then
			character = target
			part = target:FindFirstChild('HumanoidRootPart') or target:FindFirstChild('Head')
		elseif target:IsA('BasePart') then
			part = target
			character = target:FindFirstAncestorOfClass('Model')
		end
	end

	if not part then return nil end

	local base_position = part.Position
	local prediction_time = base_time

	if use_ping then
		prediction_time = prediction_time + stuff.owner:GetNetworkPing()
	end

	if prediction_time <= 0 then return base_position end

	local velocity = Vector3.zero
	local weight_total = 0

	if use_velocity and character then
		local hrp = character:FindFirstChild('HumanoidRootPart')
		if hrp then
			local assembly_vel = hrp.AssemblyLinearVelocity
			local horizontal_vel = Vector3.new(assembly_vel.X, 0, assembly_vel.Z)

			if horizontal_vel.Magnitude > 0.5 then
				velocity = velocity + horizontal_vel * 2
				weight_total = weight_total + 2
			end
		end
	end

	if use_movedir and character then
		local humanoid = character:FindFirstChildOfClass('Humanoid')
		if humanoid then
			local move_dir = humanoid.MoveDirection
			if move_dir.Magnitude > 0.1 then
				local walk_speed = humanoid.WalkSpeed or fallback_speed
				velocity = velocity + move_dir.Unit * walk_speed
				weight_total = weight_total + 1
			end
		end
	end

	if use_acceleration and character then
		local hrp = character:FindFirstChild('HumanoidRootPart')
		if hrp then
			local storage_key = tostring(character:GetDebugId())
			local history = stuff.velocity_history[storage_key] or {}

			local current_vel = hrp.AssemblyLinearVelocity
			local current_time = tick()

			table.insert(history, {vel = current_vel, time = current_time})

			while #history > 10 do
				table.remove(history, 1)
			end

			stuff.velocity_history[storage_key] = history

			if #history >= 3 then
				local oldest = history[1]
				local newest = history[#history]
				local dt = newest.time - oldest.time

				if dt > 0.05 then
					local acceleration = (newest.vel - oldest.vel) / dt
					local accel_horizontal = Vector3.new(acceleration.X, 0, acceleration.Z)

					if accel_horizontal.Magnitude < 100 then
						velocity = velocity + accel_horizontal * prediction_time * 0.5
						weight_total = weight_total + 0.5
					end
				end
			end
		end
	end

	if weight_total > 0 then
		velocity = velocity / weight_total
	end

	local predicted = base_position + velocity * prediction_time

	local max_prediction_distance = options.max_offset or (fallback_speed * prediction_time * 2)
	local offset = predicted - base_position
	if offset.Magnitude > max_prediction_distance then
		predicted = base_position + offset.Unit * max_prediction_distance
	end

	return predicted, velocity, prediction_time
end

local function get_target_part(character, part_name)
	if not character then return nil end

	local part_lookup = {
		head = {'Head'},
		torso = {'UpperTorso', 'Torso', 'LowerTorso'},
		hrp = {'HumanoidRootPart'},
		chest = {'UpperTorso', 'Torso'},
		pelvis = {'LowerTorso', 'Torso'},
		legs = {'LeftUpperLeg', 'RightUpperLeg', 'Left Leg', 'Right Leg'},
		arms = {'LeftUpperArm', 'RightUpperArm', 'Left Arm', 'Right Arm'}
	}

	local names = part_lookup[part_name:lower()] or part_lookup.head
	for _, name in names do
		local part = character:FindFirstChild(name)
		if part then return part end
	end

	return character:FindFirstChild('Head') or character:FindFirstChild('HumanoidRootPart')
end

local function is_target(player, ignore_team)
	if not player or player == stuff.owner then return false end
	if not ignore_team and player.Team and player.Team == stuff.owner.Team then return false end

	local char = player.Character
	if not char then return false end

	local hum = char:FindFirstChildOfClass('Humanoid')
	if not hum or hum.Health <= 0 then return false end
	if char:FindFirstChildOfClass('ForceField') then return false end

	return true
end

local function has_line_of_sight(origin, target_pos, ignore_character)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {stuff.owner_char, ignore_character}
	params.FilterType = Enum.RaycastFilterType.Exclude

	local result = workspace:Raycast(origin, target_pos - origin, params)
	return result == nil
end

local function network_check(part)
	return part.ReceiveAge == 0
end

local function get_closest_part()
	local best_part, smallest_mag
	local head = stuff.owner_char and stuff.owner_char:FindFirstChild('Head')
	if not head then return nil end

	local head_pos = head.Position

	for _, v in workspace:GetDescendants() do
		if v:IsA('BasePart') and not v.Anchored and #v:GetConnectedParts() < 2 then
			if not v.Parent:FindFirstChildOfClass('Humanoid') and 
				not v.Parent.Parent:FindFirstChildOfClass('Humanoid') and 
				not v:IsDescendantOf(stuff.owner_char) then
				local mag = (head_pos - v.Position).Magnitude
				if not smallest_mag or mag < smallest_mag then
					smallest_mag, best_part = mag, v
				end
			end
		end
	end

	return best_part
end

local function find_f3x()
	local function has_api(t)
		for _, c in t:GetChildren() do
			if c:IsA("BindableFunction") and c.Name:lower():find("syncapi", 1, true) then
				return true
			end
		end
		return false
	end

	local function get_ep(t)
		for _, d in t:GetDescendants() do
			if not d:IsA("RemoteFunction") then continue end
			local n = d.Name:lower()
			if n:find("serverendpoint", 1, true) or n:find("apifunction", 1, true) then
				return d
			end
		end
		return nil
	end

	for _, c in { stuff.owner:FindFirstChild("Backpack"), stuff.owner.Character } do
		if not c then continue end
		for _, t in c:GetChildren() do
			if not t:IsA("Tool") then continue end
			if not has_api(t) then continue end
			local ep = get_ep(t)
			if ep then return t, ep end
		end
	end
	return nil, nil
end

local function sync(action, ...)
	local args = {...}
	local success, result = pcall(function()
		return stuff.server_endpoint:InvokeServer(action, unpack(args))
	end)
	if not success then return nil end
	return result
end

local function fov_to_radius(fov)
	local viewport_size = workspace.CurrentCamera.ViewportSize
	return math.tan(math.rad(fov / 2)) * (viewport_size.Y / 2)
end

local function get_move_vector(speed)
	speed = speed or 1

	if stuff.is_mobile then
		local success, control_module = pcall(function()
			return require(stuff.owner.PlayerScripts:WaitForChild('PlayerModule'):WaitForChild('ControlModule'))
		end)
		if success and control_module then
			local direction = control_module:GetMoveVector()
			return direction * speed
		end
		return Vector3.zero
	else
		if services.user_input_service:GetFocusedTextBox() ~= nil then
			return Vector3.zero
		end

		local direction = Vector3.zero
		if services.user_input_service:IsKeyDown(Enum.KeyCode.W) then
			direction = direction + Vector3.new(0, 0, -1)
		end
		if services.user_input_service:IsKeyDown(Enum.KeyCode.A) then
			direction = direction + Vector3.new(-1, 0, 0)
		end
		if services.user_input_service:IsKeyDown(Enum.KeyCode.S) then
			direction = direction + Vector3.new(0, 0, 1)
		end
		if services.user_input_service:IsKeyDown(Enum.KeyCode.D) then
			direction = direction + Vector3.new(1, 0, 0)
		end

		return direction * speed
	end
end

-- squircle + gradient styling helpers (defined early so notify() and UI setup can both use them)
local GRADIENT_ROTATION = 120
local GRADIENT_COLORS = {
	Color3.fromRGB(88, 101, 242),   -- soft indigo
	Color3.fromRGB(140, 100, 245),  -- soft violet
	Color3.fromRGB(90, 170, 250),   -- soft sky blue
}

local function apply_squircle(element, radius)
	local corner = element:FindFirstChildOfClass('UICorner')
	if not corner then
		corner = Instance.new('UICorner')
		corner.Parent = element
	end
	corner.CornerRadius = UDim.new(0, radius or 20)
	return corner
end

local function apply_gradient(element, rotation, transparency_keypoints)
	local gradient = element:FindFirstChildOfClass('UIGradient')
	if not gradient then
		gradient = Instance.new('UIGradient')
		gradient.Parent = element
	end

	local seq = {}
	for i, c in GRADIENT_COLORS do
		table.insert(seq, ColorSequenceKeypoint.new((i - 1) / (#GRADIENT_COLORS - 1), c))
	end

	gradient.Color = ColorSequence.new(seq)
	gradient.Rotation = rotation or GRADIENT_ROTATION

	if transparency_keypoints then
		gradient.Transparency = transparency_keypoints
	end

	return gradient
end

local function apply_smooth_stroke(element, color, thickness, transparency)
	local stroke = element:FindFirstChildOfClass('UIStroke')
	if not stroke then
		stroke = Instance.new('UIStroke')
		stroke.Parent = element
	end
	stroke.Color = color or Color3.fromRGB(255, 255, 255)
	stroke.Thickness = thickness or 1
	stroke.Transparency = transparency or 0.7
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return stroke
end

-- creates a small floating draggable toggle widget (mobile-friendly), with an ON/OFF
-- switch and a small X button to remove the widget entirely.
-- on_toggle(new_state) is called when the switch is tapped.
-- returns a table: { gui = ScreenGui, set_state(bool), destroy() }
stuff.active_toggle_guis = stuff.active_toggle_guis or {}

local function create_mobile_toggle_gui(title, initial_state, on_toggle, y_offset)
	-- stack multiple toggles vertically so they don't overlap
	y_offset = y_offset or (#stuff.active_toggle_guis * 50)

	local screen_gui = Instance.new('ScreenGui')
	screen_gui.Name = 'toggle_' .. title:gsub('%s', '_')
	screen_gui.ResetOnSpawn = false
	screen_gui.IgnoreGuiInset = true
	screen_gui.DisplayOrder = 999

	-- smaller footprint so it doesn't cover much of the screen
	local container = Instance.new('Frame')
	container.Name = 'container'
	container.Size = UDim2.new(0, 140, 0, 40)
	container.Position = UDim2.new(0, 12, 0.28, y_offset)
	container.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	container.BackgroundTransparency = 0.05
	container.BorderSizePixel = 0
	container.Active = true
	container.Parent = screen_gui

	apply_squircle(container, 16)
	apply_gradient(container, 120, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0.6),
	}))
	apply_smooth_stroke(container, Color3.fromRGB(255, 255, 255), 1, 0.7)

	local scale = Instance.new('UIScale')
	scale.Scale = 0.85
	scale.Parent = container

	-- title label
	local label = Instance.new('TextLabel')
	label.Name = 'label'
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 10, 0, 0)
	label.Size = UDim2.new(1, -56, 1, 0)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 12
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = title
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Active = false -- so drag input passes through to container
	label.Parent = container

	-- ON/OFF switch (pill)
	local switch_track = Instance.new('TextButton')
	switch_track.Name = 'switch'
	switch_track.AnchorPoint = Vector2.new(1, 0.5)
	switch_track.Position = UDim2.new(1, -26, 0.5, 0)
	switch_track.Size = UDim2.new(0, 34, 0, 18)
	switch_track.BackgroundColor3 = initial_state and Color3.fromRGB(120, 220, 170) or Color3.fromRGB(90, 90, 100)
	switch_track.BackgroundTransparency = 0.1
	switch_track.BorderSizePixel = 0
	switch_track.Text = ''
	switch_track.AutoButtonColor = false
	switch_track.ZIndex = 5
	switch_track.Parent = container
	apply_squircle(switch_track, 999)

	local switch_knob = Instance.new('Frame')
	switch_knob.Name = 'knob'
	switch_knob.Size = UDim2.new(0, 14, 0, 14)
	switch_knob.Position = initial_state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
	switch_knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	switch_knob.BorderSizePixel = 0
	switch_knob.ZIndex = 6
	switch_knob.Parent = switch_track
	apply_squircle(switch_knob, 999)

	-- X close button
	local close_btn = Instance.new('TextButton')
	close_btn.Name = 'close'
	close_btn.AnchorPoint = Vector2.new(1, 0.5)
	close_btn.Position = UDim2.new(1, -4, 0.5, 0)
	close_btn.Size = UDim2.new(0, 18, 0, 18)
	close_btn.BackgroundColor3 = Color3.fromRGB(227, 112, 144)
	close_btn.BackgroundTransparency = 0.2
	close_btn.BorderSizePixel = 0
	close_btn.Font = Enum.Font.GothamBold
	close_btn.TextSize = 11
	close_btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	close_btn.Text = 'X'
	close_btn.ZIndex = 5
	close_btn.Parent = container
	apply_squircle(close_btn, 999)

	protect_gui(screen_gui)

	-- entrance animation (scale + fade)
	container.BackgroundTransparency = 1
	label.TextTransparency = 1
	switch_track.BackgroundTransparency = 1
	close_btn.BackgroundTransparency = 1
	services.tween_service:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	services.tween_service:Create(container, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {BackgroundTransparency = 0.05}):Play()
	services.tween_service:Create(label, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {TextTransparency = 0}):Play()
	services.tween_service:Create(switch_track, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {BackgroundTransparency = 0.1}):Play()
	services.tween_service:Create(close_btn, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {BackgroundTransparency = 0.2}):Play()

	local state = initial_state
	local destroyed = false

	local function set_state(new_state)
		state = new_state
		services.tween_service:Create(switch_track, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			BackgroundColor3 = state and Color3.fromRGB(120, 220, 170) or Color3.fromRGB(90, 90, 100)
		}):Play()
		services.tween_service:Create(switch_knob, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
		}):Play()
	end

	local widget

	local function destroy()
		if destroyed then return end
		destroyed = true

		for i, w in stuff.active_toggle_guis do
			if w == widget then
				table.remove(stuff.active_toggle_guis, i)
				break
			end
		end

		pcall(function()
			services.tween_service:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {Scale = 0.85}):Play()
			local fade = services.tween_service:Create(container, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {BackgroundTransparency = 1})
			fade:Play()
			fade.Completed:Connect(function()
				screen_gui:Destroy()
			end)
		end)

		-- hard-destroy fallback in case the tween/Completed event never fires
		task.delay(0.3, function()
			if screen_gui and screen_gui.Parent then
				screen_gui:Destroy()
			end
		end)
	end

	switch_track.MouseButton1Click:Connect(function()
		local new_state = not state
		set_state(new_state)
		local ok, err = pcall(on_toggle, new_state)
		if not ok then
			warn('toggle gui error: ' .. tostring(err))
		end

		-- turning the switch OFF removes the widget automatically
		if not new_state then
			task.delay(0.15, function()
				destroy()
			end)
		end
	end)

	close_btn.MouseButton1Click:Connect(function()
		-- X always closes the widget; if still ON, turn the feature off first
		if state then
			local ok, err = pcall(on_toggle, false)
			if not ok then
				warn('toggle gui error: ' .. tostring(err))
			end
		end
		destroy()
	end)

	-- draggable (PC mouse + mobile touch)
	do
		local dragging = false
		local drag_input = nil
		local drag_start = nil
		local start_pos = nil

		container.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then

				dragging = true
				drag_start = input.Position
				start_pos = container.Position

				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						if drag_input == input then
							dragging = false
						end
					end
				end)
			end
		end)

		container.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch then
				drag_input = input
			end
		end)

		services.user_input_service.InputChanged:Connect(function(input)
			if dragging and input == drag_input then
				local delta = input.Position - drag_start
				container.Position = UDim2.new(
					start_pos.X.Scale, start_pos.X.Offset + delta.X,
					start_pos.Y.Scale, start_pos.Y.Offset + delta.Y
				)
			end
		end)
	end

	screen_gui.Parent = stuff.owner:FindFirstChildOfClass('PlayerGui') or services.core_gui

	widget = {
		gui = screen_gui,
		set_state = set_state,
		destroy = destroy,
	}

	table.insert(stuff.active_toggle_guis, widget)
	return widget
end

local function remove_notification(notification_data)
	if notification_data.removing then return end
	notification_data.removing = true

	for i, notif in ipairs(stuff.active_notifications) do
		if notif == notification_data then
			table.remove(stuff.active_notifications, i)
			break
		end
	end

	local tween_info = TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local tween = services.tween_service:Create(notification_data.label, tween_info, {
		BackgroundTransparency = 1,
		TextTransparency = 1,
		Position = notification_data.label.Position + UDim2.new(0.1, 0, 0, 0)
	})

	tween:Play()
	tween.Completed:Connect(function()
		notification_data.label:Destroy()
	end)
end

-- notify(): lightweight replacement — shows a transient toast on PlayerGui
-- (opadmin's original notify required opadmin's own UI assets; this version
--  creates its own ScreenGui so it works standalone inside CFrameZero)
local _notif_gui = nil
local function _ensure_notif_gui()
	if _notif_gui and _notif_gui.Parent then return _notif_gui end
	local sg = Instance.new("ScreenGui")
	sg.Name = "OpadminNotifications"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 999
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function() sg.Parent = PlayerGui end)
	_notif_gui = sg
	return sg
end

local function notify(log, text, log_type)
	log_type = log_type or 1
	local type_colors = {
		[1] = Color3.fromRGB(100, 220, 140),  -- success (green)
		[2] = Color3.fromRGB(227, 112, 144),  -- error (red)
		[3] = Color3.fromRGB(235, 200, 100),  -- warning (amber)
		[4] = Color3.fromRGB(100, 180, 255),  -- info (blue)
	}
	local accent = type_colors[log_type] or type_colors[1]
	local msg = string.format("[%s] %s", tostring(log or "?"), tostring(text or ""))

	-- Console log always
	if log_type == 2 then
		warn(msg)
	else
		print(msg)
	end

	-- On-screen toast
	local ok, err = pcall(function()
		local sg = _ensure_notif_gui()

		-- Count existing toasts to stack them
		local existing = sg:GetChildren()
		local offset = #existing * 36

		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromOffset(280, 30)
		frame.Position = UDim2.new(0.5, -140, 0, 8 + offset)
		frame.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
		frame.BackgroundTransparency = 0.08
		frame.BorderSizePixel = 0
		frame.Parent = sg

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = frame

		local stroke = Instance.new("UIStroke")
		stroke.Color = accent
		stroke.Thickness = 1
		stroke.Transparency = 0.3
		stroke.Parent = frame

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextSize = 13
		lbl.Font = Enum.Font.GothamMedium
		lbl.Text = msg
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Parent = frame

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.Parent = lbl

		task.delay(3.5, function()
			if frame and frame.Parent then
				local tween = TweenService:Create(frame, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
					BackgroundTransparency = 1,
				})
				tween:Play()
				tween.Completed:Connect(function()
					frame:Destroy()
				end)
			end
		end)
	end)
	if not ok then
		warn("[notify err] " .. tostring(err))
	end
end

local function str_to_type(str, t)
	if not t then return str end

	local converters;converters = {
		number = function(s) return tonumber(s) end,

		boolean = function(s)
			local lower = s:lower()
			if lower == 'true' or lower == '1' or lower == 'yes' or lower == 'on' then
				return true
			elseif lower == 'false' or lower == '0' or lower == 'no' or lower == 'off' then
				return false
			end
			return nil
		end,

		bool = function(s) return converters.boolean(s) end,

		string = function(s) return tostring(s) end,

		player = function(s) return get_plr(s) end,

		vector3 = function(s)
			local parts = {}
			for num in s:gmatch('[^,]+') do
				local n = tonumber(num:match('^%s*(.-)%s*$'))
				if n then table.insert(parts, n) end
			end
			if #parts == 3 then
				return Vector3.new(parts[1], parts[2], parts[3])
			end
			return nil
		end,

		vec3 = function(s) return converters.vector3(s) end,

		color3 = function(s)
			if s == 'team' then return 'team' end
			if s == 'rainbow' then return 'rainbow' end

			local hex = s:match('^#?(%x+)$')
			if hex then
				if #hex == 3 then
					local r = tonumber(hex:sub(1, 1):rep(2), 16)
					local g = tonumber(hex:sub(2, 2):rep(2), 16)
					local b = tonumber(hex:sub(3, 3):rep(2), 16)
					return Color3.fromRGB(r, g, b)
				elseif #hex == 6 then
					local r = tonumber(hex:sub(1, 2), 16)
					local g = tonumber(hex:sub(3, 4), 16)
					local b = tonumber(hex:sub(5, 6), 16)
					return Color3.fromRGB(r, g, b)
				end
			end

			local parts = {}
			for num in s:gmatch('[^,]+') do
				local n = tonumber(num:match('^%s*(.-)%s*$'))
				if n then table.insert(parts, n) end
			end
			if #parts == 3 then
				if parts[1] <= 1 and parts[2] <= 1 and parts[3] <= 1 then
					return Color3.new(parts[1], parts[2], parts[3])
				else
					return Color3.fromRGB(parts[1], parts[2], parts[3])
				end
			end

			return nil
		end,

		color = function(s) return converters.color3(s) end,

		cframe = function(s)
			local parts = {}
			for num in s:gmatch('[^,]+') do
				local n = tonumber(num:match('^%s*(.-)%s*$'))
				if n then table.insert(parts, n) end
			end

			if #parts >= 3 then
				return CFrame.new(parts[1], parts[2], parts[3])
			elseif #parts >= 7 then
				return CFrame.new(parts[1], parts[2], parts[3], parts[4], parts[5], parts[6], parts[7])
			elseif #parts >= 12 then
				return CFrame.new(parts[1], parts[2], parts[3], parts[4], parts[5], parts[6], parts[7], parts[8], parts[9], parts[10], parts[11], parts[12])
			end

			return nil
		end,

		table = function(s)
			local result = {}
			for item in s:gmatch('[^,]+') do
				table.insert(result, item:match('^%s*(.-)%s*$'))
			end
			return result
		end,

		array = function(s) return converters.table(s) end
	}

	if converters[t] then
		return converters[t](str)
	end

	notify('args', `invalid type '{t}' for string '{str}'`, 2)
	return nil
end

local function esp_frame_(parent)
	local esp_frame = Instance.new('Frame')
	stuff.rawrbxset(esp_frame, 'BackgroundTransparency', 1)
	stuff.rawrbxset(esp_frame, 'BorderSizePixel', 0)
	stuff.rawrbxset(esp_frame, 'AnchorPoint', Vector2.new(0.5, 0.5))
	stuff.rawrbxset(esp_frame, 'Parent', parent)

	local top = Instance.new('Frame')
	stuff.rawrbxset(top, 'Name', 'top')
	stuff.rawrbxset(top, 'Size', UDim2.new(1, 0, 0, 1))
	stuff.rawrbxset(top, 'Position', UDim2.new(0, 0, 0, 0))
	stuff.rawrbxset(top, 'BorderSizePixel', 0)
	stuff.rawrbxset(top, 'Parent', esp_frame)

	local bottom = Instance.new('Frame')
	stuff.rawrbxset(bottom, 'Name', 'bottom')
	stuff.rawrbxset(bottom, 'Size', UDim2.new(1, 0, 0, 1))
	stuff.rawrbxset(bottom, 'Position', UDim2.new(0, 0, 1, -1))
	stuff.rawrbxset(bottom, 'BorderSizePixel', 0)
	stuff.rawrbxset(bottom, 'Parent', esp_frame)

	local left = Instance.new('Frame')
	stuff.rawrbxset(left, 'Name', 'left')
	stuff.rawrbxset(left, 'Size', UDim2.new(0, 1, 1, 0))
	stuff.rawrbxset(left, 'Position', UDim2.new(0, 0, 0, 0))
	stuff.rawrbxset(left, 'BorderSizePixel', 0)
	stuff.rawrbxset(left, 'Parent', esp_frame)

	local right = Instance.new('Frame')
	stuff.rawrbxset(right, 'Name', 'right')
	stuff.rawrbxset(right, 'Size', UDim2.new(0, 1, 1, 0))
	stuff.rawrbxset(right, 'Position', UDim2.new(1, -1, 0, 0))
	stuff.rawrbxset(right, 'BorderSizePixel', 0)
	stuff.rawrbxset(right, 'Parent', esp_frame)

	local name_label = Instance.new('TextLabel')
	stuff.rawrbxset(name_label, 'Name', 'name')
	stuff.rawrbxset(name_label, 'Size', UDim2.new(1, 0, 0, 18))
	stuff.rawrbxset(name_label, 'Position', UDim2.new(0, 0, 0, -20))
	stuff.rawrbxset(name_label, 'BackgroundTransparency', 1)
	stuff.rawrbxset(name_label, 'BorderSizePixel', 0)
	stuff.rawrbxset(name_label, 'TextSize', 14)
	stuff.rawrbxset(name_label, 'Font', Enum.Font.Code)
	stuff.rawrbxset(name_label, 'TextStrokeTransparency', 0.5)
	stuff.rawrbxset(name_label, 'TextStrokeColor3', Color3.new(0, 0, 0))
	stuff.rawrbxset(name_label, 'TextYAlignment', Enum.TextYAlignment.Bottom)
	stuff.rawrbxset(name_label, 'Parent', esp_frame)

	local distance_label = Instance.new('TextLabel')
	stuff.rawrbxset(distance_label, 'Name', 'distance')
	stuff.rawrbxset(distance_label, 'Size', UDim2.new(1, 0, 0, 14))
	stuff.rawrbxset(distance_label, 'Position', UDim2.new(0, 0, 1, 2))
	stuff.rawrbxset(distance_label, 'BackgroundTransparency', 1)
	stuff.rawrbxset(distance_label, 'BorderSizePixel', 0)
	stuff.rawrbxset(distance_label, 'TextSize', 12)
	stuff.rawrbxset(distance_label, 'Font', Enum.Font.Code)
	stuff.rawrbxset(distance_label, 'TextStrokeTransparency', 0.5)
	stuff.rawrbxset(distance_label, 'TextStrokeColor3', Color3.new(0, 0, 0))
	stuff.rawrbxset(distance_label, 'TextYAlignment', Enum.TextYAlignment.Top)
	stuff.rawrbxset(distance_label, 'Parent', esp_frame)

	local health_bg = Instance.new('Frame')
	stuff.rawrbxset(health_bg, 'Name', 'health_bg')
	stuff.rawrbxset(health_bg, 'Size', UDim2.new(0, 3, 1, 0))
	stuff.rawrbxset(health_bg, 'Position', UDim2.new(1, 4, 0, 0))
	stuff.rawrbxset(health_bg, 'BackgroundColor3', Color3.new(0.1, 0.1, 0.1))
	stuff.rawrbxset(health_bg, 'BorderSizePixel', 0)
	stuff.rawrbxset(health_bg, 'Parent', esp_frame)

	local health_bar = Instance.new('Frame')
	stuff.rawrbxset(health_bar, 'Name', 'health_bar')
	stuff.rawrbxset(health_bar, 'Size', UDim2.new(1, 0, 1, 0))
	stuff.rawrbxset(health_bar, 'Position', UDim2.new(0, 0, 1, 0))
	stuff.rawrbxset(health_bar, 'AnchorPoint', Vector2.new(0, 1))
	stuff.rawrbxset(health_bar, 'BackgroundColor3', Color3.fromRGB(0, 255, 0))
	stuff.rawrbxset(health_bar, 'BorderSizePixel', 0)
	stuff.rawrbxset(health_bar, 'Parent', health_bg)

	local health_text = Instance.new('TextLabel')
	stuff.rawrbxset(health_text, 'Name', 'health_text')
	stuff.rawrbxset(health_text, 'Size', UDim2.new(0, 30, 0, 14))
	stuff.rawrbxset(health_text, 'Position', UDim2.new(1, 5, 1, -14))
	stuff.rawrbxset(health_text, 'BackgroundTransparency', 1)
	stuff.rawrbxset(health_text, 'BorderSizePixel', 0)
	stuff.rawrbxset(health_text, 'TextSize', 12)
	stuff.rawrbxset(health_text, 'Font', Enum.Font.Code)
	stuff.rawrbxset(health_text, 'TextStrokeTransparency', 0.5)
	stuff.rawrbxset(health_text, 'TextStrokeColor3', Color3.new(0, 0, 0))
	stuff.rawrbxset(health_text, 'TextXAlignment', Enum.TextXAlignment.Left)
	stuff.rawrbxset(health_text, 'Parent', health_bg)

	local tool_label = Instance.new('TextLabel')
	stuff.rawrbxset(tool_label, 'Name', 'tool')
	stuff.rawrbxset(tool_label, 'Size', UDim2.new(0, 100, 0, 50))
	stuff.rawrbxset(tool_label, 'Position', UDim2.new(0, -104, 0, 0))
	stuff.rawrbxset(tool_label, 'BackgroundTransparency', 1)
	stuff.rawrbxset(tool_label, 'BorderSizePixel', 0)
	stuff.rawrbxset(tool_label, 'TextSize', 12)
	stuff.rawrbxset(tool_label, 'Font', Enum.Font.Code)
	stuff.rawrbxset(tool_label, 'TextStrokeTransparency', 0.5)
	stuff.rawrbxset(tool_label, 'TextStrokeColor3', Color3.new(0, 0, 0))
	stuff.rawrbxset(tool_label, 'TextXAlignment', Enum.TextXAlignment.Right)
	stuff.rawrbxset(tool_label, 'TextYAlignment', Enum.TextYAlignment.Top)
	stuff.rawrbxset(tool_label, 'TextWrapped', false)
	stuff.rawrbxset(tool_label, 'Parent', esp_frame)

	return esp_frame
end

local function esp_gui_()
	local gui = Instance.new('ScreenGui')
	stuff.rawrbxset(gui, 'ResetOnSpawn', false)
	stuff.rawrbxset(gui, 'IgnoreGuiInset', true)
	stuff.rawrbxset(gui, 'DisplayOrder', 2147483647)
	stuff.rawrbxset(gui, 'Parent', services.core_gui)
	return gui
end

local function update_esp_frame(esp_frame, box_width, box_height, box_center_x, box_center_y, esp_color, display_name, distance, health_data, tool_names, show_health)
	stuff.rawrbxset(esp_frame, 'Visible', true)
	stuff.rawrbxset(esp_frame, 'Size', UDim2.new(0, box_width, 0, box_height))
	stuff.rawrbxset(esp_frame, 'Position', UDim2.new(0, box_center_x, 0, box_center_y))

	local top = esp_frame:FindFirstChild('top')
	local bottom = esp_frame:FindFirstChild('bottom')
	local left = esp_frame:FindFirstChild('left')
	local right = esp_frame:FindFirstChild('right')
	local name_label = esp_frame:FindFirstChild('name')
	local distance_label = esp_frame:FindFirstChild('distance')
	local health_bg = esp_frame:FindFirstChild('health_bg')
	local tool_label = esp_frame:FindFirstChild('tool')

	stuff.rawrbxset(top, 'BackgroundColor3', esp_color)
	stuff.rawrbxset(bottom, 'BackgroundColor3', esp_color)
	stuff.rawrbxset(left, 'BackgroundColor3', esp_color)
	stuff.rawrbxset(right, 'BackgroundColor3', esp_color)

	stuff.rawrbxset(name_label, 'Text', display_name)
	stuff.rawrbxset(name_label, 'TextColor3', esp_color)

	stuff.rawrbxset(distance_label, 'Text', `[{distance}m]`)
	stuff.rawrbxset(distance_label, 'TextColor3', Color3.fromRGB(200, 200, 200))

	stuff.rawrbxset(health_bg, 'Visible', show_health)

	if show_health and health_data then
		local health_bar = health_bg:FindFirstChild('health_bar')
		local health_text = health_bg:FindFirstChild('health_text')

		stuff.rawrbxset(health_bar, 'Size', UDim2.new(1, 0, health_data.percent, 0))
		stuff.rawrbxset(health_bar, 'BackgroundColor3', health_data.color)
		stuff.rawrbxset(health_text, 'Text', health_data.text)
		stuff.rawrbxset(health_text, 'TextColor3', health_data.color)
	end

	stuff.rawrbxset(tool_label, 'Text', tool_names or '')
	stuff.rawrbxset(tool_label, 'TextColor3', Color3.fromRGB(200, 200, 200))
	stuff.rawrbxset(tool_label, 'Visible', tool_names and #tool_names > 0)
end

local function get_bounding_box_screen(camera, cf, size)
	local half_size = size / 1.8

	local corners = {
		(cf * CFrame.new(half_size.X, half_size.Y, half_size.Z)).Position,
		(cf * CFrame.new(-half_size.X, half_size.Y, half_size.Z)).Position,
		(cf * CFrame.new(half_size.X, -half_size.Y, half_size.Z)).Position,
		(cf * CFrame.new(-half_size.X, -half_size.Y, half_size.Z)).Position,
		(cf * CFrame.new(half_size.X, half_size.Y, -half_size.Z)).Position,
		(cf * CFrame.new(-half_size.X, half_size.Y, -half_size.Z)).Position,
		(cf * CFrame.new(half_size.X, -half_size.Y, -half_size.Z)).Position,
		(cf * CFrame.new(-half_size.X, -half_size.Y, -half_size.Z)).Position
	}

	local min_x, min_y = math.huge, math.huge
	local max_x, max_y = -math.huge, -math.huge

	for _, corner in corners do
		local screen_pos = camera:WorldToViewportPoint(corner)
		min_x = math.min(min_x, screen_pos.X)
		min_y = math.min(min_y, screen_pos.Y)
		max_x = math.max(max_x, screen_pos.X)
		max_y = math.max(max_y, screen_pos.Y)
	end

	return max_x - min_x, max_y - min_y, (min_x + max_x) / 2, (min_y + max_y) / 2
end

local function get_health_data(humanoid)
	local health = stuff.rawrbxget(humanoid, 'Health')
	local max_health = stuff.rawrbxget(humanoid, 'MaxHealth')
	local health_percent = math.clamp(health / max_health, 0, 1)
	local health_color = Color3.fromRGB(math.floor(255 * (1 - health_percent)), math.floor(255 * health_percent), 0)

	return {
		percent = health_percent,
		color = health_color,
		text = tostring(math.floor(health))
	}
end

local function highlight_(char, esp_color)
	local highlight = Instance.new('Highlight')
	stuff.rawrbxset(highlight, 'Adornee', char)
	stuff.rawrbxset(highlight, 'FillColor', esp_color)
	stuff.rawrbxset(highlight, 'FillTransparency', 0.75)
	stuff.rawrbxset(highlight, 'OutlineColor', esp_color)
	stuff.rawrbxset(highlight, 'OutlineTransparency', 0.5)
	stuff.rawrbxset(highlight, 'DepthMode', Enum.HighlightDepthMode.AlwaysOnTop)
	stuff.rawrbxset(highlight, 'Parent', services.core_gui)
	return highlight
end

local function update_highlight(highlight, char, esp_color)
	stuff.rawrbxset(highlight, 'Enabled', true)
	if stuff.rawrbxget(highlight, 'Adornee') ~= char then
		stuff.rawrbxset(highlight, 'Adornee', char)
	end
	stuff.rawrbxset(highlight, 'FillColor', esp_color)
	stuff.rawrbxset(highlight, 'OutlineColor', esp_color)
end

local function tracer_line_(parent)
	local line = Instance.new('Frame')
	stuff.rawrbxset(line, 'Name', 'tracer')
	stuff.rawrbxset(line, 'BorderSizePixel', 0)
	stuff.rawrbxset(line, 'AnchorPoint', Vector2.new(0.5, 0.5))
	stuff.rawrbxset(line, 'Parent', parent)

	local outline = Instance.new('UIStroke')
	stuff.rawrbxset(outline, 'Color', Color3.new(0, 0, 0))
	stuff.rawrbxset(outline, 'Thickness', 1)
	stuff.rawrbxset(outline, 'Transparency', 0.5)
	stuff.rawrbxset(outline, 'Parent', line)

	return line
end

local function tracer_arrow_(parent, arrow_size)
	local arrow = Instance.new('ImageLabel')
	stuff.rawrbxset(arrow, 'Name', 'arrow')
	stuff.rawrbxset(arrow, 'BackgroundTransparency', 1)
	stuff.rawrbxset(arrow, 'AnchorPoint', Vector2.new(0.5, 0.5))
	stuff.rawrbxset(arrow, 'Size', UDim2.new(0, arrow_size, 0, arrow_size))
	stuff.rawrbxset(arrow, 'Image', 'rbxassetid://3926305904')
	stuff.rawrbxset(arrow, 'ImageRectOffset', Vector2.new(524, 763))
	stuff.rawrbxset(arrow, 'ImageRectSize', Vector2.new(36, 36))
	stuff.rawrbxset(arrow, 'ResampleMode',Enum.ResamplerMode.Pixelated)
	stuff.rawrbxset(arrow, 'Parent', parent)

	local distance_label = Instance.new('TextLabel')
	stuff.rawrbxset(distance_label, 'Name', 'distance')
	stuff.rawrbxset(distance_label, 'BackgroundTransparency', 1)
	stuff.rawrbxset(distance_label, 'Size', UDim2.new(0, 50, 0, 14))
	stuff.rawrbxset(distance_label, 'Position', UDim2.new(0.5, 0, 1, 2))
	stuff.rawrbxset(distance_label, 'AnchorPoint', Vector2.new(0.5, 0))
	stuff.rawrbxset(distance_label, 'Font', Enum.Font.Code)
	stuff.rawrbxset(distance_label, 'TextSize', 10)
	stuff.rawrbxset(distance_label, 'TextStrokeTransparency', 0.5)
	stuff.rawrbxset(distance_label, 'TextStrokeColor3', Color3.new(0, 0, 0))
	stuff.rawrbxset(distance_label, 'Parent', arrow)

	return arrow
end

local function update_tracer_line(line, start_x, start_y, end_x, end_y, color, thickness, transparency)
	local dx = end_x - start_x
	local dy = end_y - start_y
	local distance = math.sqrt(dx * dx + dy * dy)
	local angle = math.deg(math.atan2(dy, dx))

	stuff.rawrbxset(line, 'BackgroundColor3', color)
	stuff.rawrbxset(line, 'BackgroundTransparency', transparency)
	stuff.rawrbxset(line, 'Size', UDim2.new(0, distance, 0, thickness))
	stuff.rawrbxset(line, 'Position', UDim2.new(0, (start_x + end_x) / 2, 0, (start_y + end_y) / 2))
	stuff.rawrbxset(line, 'Rotation', angle)
	stuff.rawrbxset(line, 'Visible', true)
end

local function update_tracer_arrow(arrow, camera, center_x, center_y, hrp_pos, owner_pos, color, arrow_distance)
	local direction = (hrp_pos - camera.CFrame.Position).Unit
	local screen_direction = Vector2.new(
		direction:Dot(camera.CFrame.RightVector),
		-direction:Dot(camera.CFrame.UpVector)
	).Unit

	local arrow_dist = math.min(center_x, center_y) - arrow_distance
	local arrow_x = center_x + screen_direction.X * arrow_dist
	local arrow_y = center_y + screen_direction.Y * arrow_dist
	local arrow_angle = math.deg(math.atan2(screen_direction.Y, screen_direction.X)) + 90

	local dist_text = ''
	if owner_pos then
		local dist = math.floor((owner_pos - hrp_pos).Magnitude)
		dist_text = `{dist}m`
	end

	local distance_label = arrow:FindFirstChild('distance')
	if distance_label then
		stuff.rawrbxset(distance_label, 'Text', dist_text)
		stuff.rawrbxset(distance_label, 'TextColor3', color)
		stuff.rawrbxset(distance_label, 'Rotation', -arrow_angle)
	end

	stuff.rawrbxset(arrow, 'ImageColor3', color)
	stuff.rawrbxset(arrow, 'Position', UDim2.new(0, arrow_x, 0, arrow_y))
	stuff.rawrbxset(arrow, 'Rotation', arrow_angle)
	stuff.rawrbxset(arrow, 'Visible', true)
end

local function get_tracer_start(mode, viewport, mouse_pos)
	local center_x = viewport.X / 2
	local center_y = viewport.Y / 2

	if mode == 'center' then
		return center_x, center_y
	elseif mode == 'mouse' then
		return mouse_pos.X, mouse_pos.Y
	else
		return center_x, viewport.Y
	end
end

local function is_npc(model)
	if not model:IsA('Model') then return false end

	local humanoid = model:FindFirstChildOfClass('Humanoid')
	local root = model:FindFirstChild('HumanoidRootPart')
	if not humanoid or not root then return false end

	for _, plr in services.players:GetPlayers() do
		if plr.Character == model then return false end
	end

	if model == stuff.owner_char then return false end

	return true
end

local function is_item(obj)
	if obj:IsA('Tool') and obj.Parent == workspace then
		return true
	end

	if obj:IsA('Model') and obj:FindFirstChild('Handle') and not obj:FindFirstChildOfClass('Humanoid') then
		return true
	end

	return false
end

local function cleanup_esp(vstorage, highlights_key)
	for _, frame in vstorage.frames or {} do
		pcall(stuff.destroy, frame)
	end

	for _, highlight in vstorage.highlights or {} do
		pcall(stuff.destroy, highlight)
	end

	if vstorage.screen_gui then
		pcall(stuff.destroy, vstorage.screen_gui)
		vstorage.screen_gui = nil
	end

	table.clear(vstorage.frames or {})
	table.clear(vstorage.highlights or {})
end

local function cleanup_tracers(vstorage)
	for _, line in vstorage.lines or {} do
		pcall(stuff.destroy, line)
	end

	for _, arrow in vstorage.arrows or {} do
		pcall(stuff.destroy, arrow)
	end

	if vstorage.gui then
		pcall(stuff.destroy, vstorage.gui)
		vstorage.gui = nil
	end

	table.clear(vstorage.lines or {})
	table.clear(vstorage.arrows or {})
end

local maid = {
	_tasks = {},
	_protected = {},
	_cleaner = nil
}

function maid.add(name, task_or_signal, fn, important)
	if maid._tasks[name] then
		maid.remove(name)
	elseif maid._protected[name] then
		if important then
			maid.remove_protected(name)
		else
			notify('maid', `tried to overwrite protected task {name}`, 3)
			return
		end
	end

	local task_obj, task_type

	if typeof(task_or_signal) == 'RBXScriptSignal' and fn then
		task_obj = stuff.connect(task_or_signal, fn)
		task_type = 'connection'
	elseif typeof(task_or_signal) == 'RBXScriptConnection' then
		task_obj = task_or_signal
		task_type = 'connection'
	elseif typeof(task_or_signal) == 'Instance' then
		task_obj = task_or_signal
		task_type = 'instance'
	elseif typeof(task_or_signal) == 'thread' then
		task_obj = task_or_signal
		task_type = 'thread'
	elseif typeof(task_or_signal) == 'function' then
		task_obj = task_or_signal
		task_type = 'function'
	else
		notify('maid', `tried to add task {name} with unknown type {typeof(task_or_signal)}`, 3)
		return
	end

	local storage = important == 1 and maid._protected or maid._tasks
	storage[name] = {task = task_obj, type = task_type}
end

function maid.remove(name)
	local task_data = maid._tasks[name]
	if task_data then
		maid._cleanup_task(task_data)
		maid._tasks[name] = nil
		return true
	end
	return false
end

function maid.remove_protected(name)
	local task_data = maid._protected[name]
	if task_data then
		maid._cleanup_task(task_data)
		maid._protected[name] = nil
		return true
	end
	return false
end

function maid._cleanup_task(task_data)
	if not task_data then return end

	pcall(function()
		if task_data.type == 'connection' then
			local conn = task_data.task
			if typeof(conn) == 'RBXScriptConnection' and conn.Connected then
				stuff.disconnect(conn)
			end
		elseif task_data.type == 'instance' then
			local inst = task_data.task
			if typeof(inst) == 'Instance' and inst.Parent then
				pcall(stuff.destroy, inst)
			end
		elseif task_data.type == 'thread' then
			local thread = task_data.task
			if coroutine.status(thread) ~= 'dead' then
				task.cancel(thread)
			end
		elseif task_data.type == 'function' then
			pcall(task_data.task)
		end
	end)
end

function maid.clean(keep_protected)
	for name, task_data in maid._tasks do
		maid._cleanup_task(task_data)
	end
	table.clear(maid._tasks)

	if not keep_protected then
		for name, task_data in maid._protected do
			maid._cleanup_task(task_data)
		end
		table.clear(maid._protected)
	end
end

function maid.get(name)
	local task_data = maid._tasks[name] or maid._protected[name]
	return task_data and task_data.task or nil
end

function maid.exists(name)
	return maid._tasks[name] ~= nil or maid._protected[name] ~= nil
end

do
	local con = stuff.connect(game.Changed, stuff.empty_function)
	stuff.disconnect = con.Disconnect
	pcall(stuff.disconnect, con)

	stuff.rawrbxset = function(obj, key, value)
		obj[key] = value
	end

	stuff.rawrbxget = function(obj, key)
		return obj[key]
	end

	--xpcall(function()
	--	stuff.rawrbxget = getrawmetatable(game).__index
	--	stuff.rawrbxset = getrawmetatable(game).__newindex
	--end, function()
	--	stuff.rawrbxset = function(obj, key, value)
	--		obj[key] = value
	--	end

	--	stuff.rawrbxget = function(obj, key)
	--		return obj[key]
	--	end
	--end) -- murder

	stuff.rawrbxset = function(obj, key, value)
		obj[key] = value
	end

	stuff.rawrbxget = function(obj, key)
		return obj[key]
	end

	local hum = stuff.owner_char:WaitForChild('Humanoid', 10)
	if hum then
		stuff.default_ws = hum.WalkSpeed or services.starter_player.CharacterWalkSpeed
		pcall(function()
			stuff.default_jp = hum.JumpPower or services.starter_player.CharacterJumpPower
		end)
	end

	maid._cleaner = stuff.connect(services.run_service.Heartbeat, function()
		update_performance_stats()

		for name, task_data in maid._tasks do
			if task_data.type == 'connection' then
				local conn = task_data.task
				if typeof(conn) == 'RBXScriptConnection' and not conn.Connected then
					maid._tasks[name] = nil
				end
			elseif task_data.type == 'instance' then
				local inst = task_data.task
				if typeof(inst) == 'Instance' and not inst.Parent then
					maid._tasks[name] = nil
				end
			end
		end
	end)

	maid.add('local_character_added', stuff.owner.CharacterAdded, function(character)
		stuff.owner_char = character

		local hum = character:WaitForChild('Humanoid', 10)
		if hum then
			stuff.default_ws = hum.WalkSpeed
			pcall(function()
				stuff.default_jp = hum.JumpPower
			end)
		end
	end, 1)

	maid.add('clean_highlights', services.run_service.Stepped, function()
		for plr, highlight in stuff.highlights do
			if highlight and not (highlight.Adornee and highlight.Adornee:IsDescendantOf(workspace)) then
				pcall(stuff.destroy, highlight)
				stuff.highlights[plr] = nil
			end
		end
	end, 1)
end

local cmd_library = {
	_commands = {},
	_command_map = {},
	_plugins = {},
	_on_command_added = nil,
	_on_command_removed = nil
}

maid.add("part_freeze_connection",services.run_service.Heartbeat,function()
	for inumber, v in pairs(parts_frozen) do
		if v.Part == nil or v.Part:IsDescendantOf(nil) == false then
			table.remove(parts_frozen,inumber)
			continue
		end
		v.Part.Velocity = Vector3.zero
		v.Part.CFrame = v.CFrame
	end
end,true)

function cmd_library.parse_command(input)
	if type(input) ~= 'string' then return {} end

	local commands = {}
	for raw_cmd in input:gmatch('[^;]+') do
		raw_cmd = raw_cmd:match('^%s*(.-)%s*$')
		if raw_cmd ~= '' then
			local parts = {}
			for part in raw_cmd:gmatch('%S+') do
				parts[#parts + 1] = part
			end
			if #parts > 0 then
				local cmd = parts[1]
				table.remove(parts, 1)
				commands[#commands + 1] = {cmd = cmd, args = parts}
			end
		end
	end

	return commands
end

function cmd_library.add(names, description, args, fn)
	local primary_name = names[1]:lower()

	if cmd_library._command_map[primary_name] then
		return warn(`command '{names[1]}' already exists`, 0)
	end

	local cmd_data = {
		names = names,
		description = description,
		args = args,
		fn = fn,
		variable_storage = {},
		plugin = nil,
		created_at = tick()
	}

	table.insert(cmd_library._commands, cmd_data)

	for _, name in names do
		cmd_library._command_map[name:lower()] = cmd_data
	end

	if cmd_library._on_command_added then
		cmd_library._on_command_added(cmd_data)
	end

	return cmd_data
end

function cmd_library.register_plugin(plugin_name, plugin_data)
	if cmd_library._plugins[plugin_name:lower()] then
		return nil, 'plugin already registered'
	end

	cmd_library._plugins[plugin_name:lower()] = {
		name = plugin_name,
		version = plugin_data.version or '1.0.0',
		author = plugin_data.author or 'unknown',
		description = plugin_data.description or '',
		commands = {},
		loaded = true,
		data = plugin_data.data or {}
	}

	return cmd_library._plugins[plugin_name:lower()]
end

function cmd_library.add_plugin_command(plugin_name, names, description, args, fn)
	local plugin = cmd_library._plugins[plugin_name:lower()]
	if not plugin then
		return nil, 'plugin not found'
	end

	local cmd_data = cmd_library.add(names, description, args, fn)
	if cmd_data then
		cmd_data.plugin = plugin_name
		table.insert(plugin.commands, {
			names = names,
			description = description,
			args = args
		})
	end

	return cmd_data
end

function cmd_library.get_plugins()
	local plugins = {}
	for name, plugin in cmd_library._plugins do
		table.insert(plugins, {
			name = plugin.name,
			version = plugin.version,
			author = plugin.author,
			description = plugin.description,
			command_count = #plugin.commands,
			loaded = plugin.loaded
		})
	end
	return plugins
end

function cmd_library.remove_plugin(plugin_name)
	local plugin = cmd_library._plugins[plugin_name:lower()]
	if not plugin then
		return false, 'plugin not found'
	end

	for i = #cmd_library._commands, 1, -1 do
		local cmd = cmd_library._commands[i]
		if cmd.plugin and cmd.plugin:lower() == plugin_name:lower() then
			for _, name in cmd.names do
				cmd_library._command_map[name:lower()] = nil
			end

			if cmd_library._on_command_removed then
				cmd_library._on_command_removed(cmd)
			end

			table.remove(cmd_library._commands, i)
		end
	end

	cmd_library._plugins[plugin_name:lower()] = nil
	return true
end

function cmd_library.find(name)
	return cmd_library._command_map[name:lower()]
end

function cmd_library.remove(name)
	local cmd_data = cmd_library._command_map[name:lower()]
	if not cmd_data then return false end

	for _, cmd_name in cmd_data.names do
		cmd_library._command_map[cmd_name:lower()] = nil
	end

	for i, cmd in cmd_library._commands do
		if cmd == cmd_data then
			if cmd_library._on_command_removed then
				cmd_library._on_command_removed(cmd_data)
			end

			table.remove(cmd_library._commands, i)
			break
		end
	end

	return true
end

function cmd_library.get_variable_storage(name)
	local cmd_data = cmd_library._command_map[name:lower()]
	return cmd_data and cmd_data.variable_storage
end

function cmd_library.find_similar(name)
	local prefix_matches = {}
	local contains_matches = {}
	local search = name:lower()

	for cmd_name in cmd_library._command_map do
		if cmd_name:sub(1, #search) == search then
			table.insert(prefix_matches, cmd_name)
		elseif cmd_name:find(search, 1, true) then
			table.insert(contains_matches, cmd_name)
		end
	end

	table.sort(prefix_matches, function(a, b) return #a < #b end)
	table.sort(contains_matches, function(a, b) return #a < #b end)

	local similar = {}
	local MAX_SIMILAR = 5

	for _, v in prefix_matches do
		if #similar >= MAX_SIMILAR then break end
		table.insert(similar, v)
	end
	for _, v in contains_matches do
		if #similar >= MAX_SIMILAR then break end
		table.insert(similar, v)
	end

	return similar
end

function cmd_library.execute(name, ...)
	if not name or name == '' then
		notify('cmd', 'no command specified', 2)
		return false
	end

	local cmd_data = cmd_library._command_map[name:lower()]

	if not cmd_data then
		local similar = cmd_library.find_similar(name)
		if #similar > 0 then
			notify('cmd', `couldn't find '{name}'. did you mean: {table.concat(similar, ', ')}?`, 2)
		else
			notify('cmd', `couldn't find command '{name}'`, 2)
		end
		return false
	end

	if name ~= 'lastcommand' and name ~= 'lcmd' then
		stuff.last_command = {
			name = name,
			args = {...}
		}
	end

	local vargs = {...}
	local fvargs = {}

	local has_varargs = false
	local vararg_type = nil
	local vararg_start_idx = 1

	for i, arg_def in cmd_data.args do
		if type(arg_def) == 'table' and arg_def['...'] then
			has_varargs = true
			vararg_type = arg_def['...']
			vararg_start_idx = i
			break
		end
	end

	if has_varargs then
		for i = 1, vararg_start_idx - 1 do
			if vargs[i] then
				local arg_type = cmd_data.args[i] and cmd_data.args[i][2] or nil
				local converted = str_to_type(vargs[i], arg_type)
				table.insert(fvargs, converted)
			end
		end

		for i = vararg_start_idx, #vargs do
			local converted = str_to_type(vargs[i], vararg_type)
			table.insert(fvargs, converted)
		end
	else
		for i, arg in vargs do
			local arg_type = cmd_data.args[i] and cmd_data.args[i][2] or nil
			local converted = str_to_type(arg, arg_type)
			table.insert(fvargs, converted)
		end
	end

	task.spawn(function()
		local success, err = xpcall(function()
			cmd_data.fn(cmd_data.variable_storage, unpack(fvargs))
		end, function(msg)
			return debug.traceback(msg, 2)
		end)

		if not success then
			notify('cmd', `error in '{name}': {tostring(err):match("[^\n]*")}`, 2)
			notify('command error', 'report this to the develepors, open console for the full error (F9 or /console in chat)', 4)
			warn(`command '{name}' failed:`, err)
		end
	end)

	return true
end

function cmd_library.clear()
	cmd_library._commands = {}
	cmd_library._command_map = {}
	cmd_library._plugins = {}
end

function cmd_library.help(name)
	if name then
		local cmd_data = cmd_library._command_map[name:lower()]
		if cmd_data then
			return {
				names = cmd_data.names,
				description = cmd_data.description,
				args = cmd_data.args,
				plugin = cmd_data.plugin
			}
		end
	else
		local help_list = {}
		for _, cmd in cmd_library._commands do
			table.insert(help_list, {
				names = cmd.names,
				description = cmd.description,
				args = cmd.args,
				plugin = cmd.plugin
			})
		end
		return help_list
	end
end

local config = {
	file_name = 'opadmin_settings.json',
	current_game_id = tostring(game.PlaceId),
	default_settings = {
		chat_prefix = '!',
		ui_asset = "rbxassetid://121800440973428",
		aliases = {},
		binds = {},
		saved_plugins = {}
	},
	current_settings = {}
}

function config.load()
	if readfile and isfile then
		if isfile(config.file_name) then
			local success, result = pcall(function()
				return services.http:JSONDecode(readfile(config.file_name))
			end)

			if success and result then
				config.current_settings = result

				for key, default_value in config.default_settings do
					if config.current_settings[key] == nil then
						config.current_settings[key] = default_value
					end
				end

				return true
			end
		end
	end

	config.current_settings = deep_copy(config.default_settings)
	return false
end

function config.save()
	if writefile then
		local success = pcall(function()
			writefile(config.file_name, services.http:JSONEncode(config.current_settings))
		end)

		return success
	end

	return false
end

function config.get(key)
	return config.current_settings[key]
end

function config.set(key, value)
	config.current_settings[key] = value
	return config.save()
end

function config.reset(key)
	if key then
		config.current_settings[key] = config.default_settings[key]
	else
		config.current_settings = deep_copy(config.default_settings)
	end
	return config.save()
end

function config.get_game_binds()
	local binds = config.get('binds') or {}
	if not binds[config.current_game_id] then
		binds[tostring(config.current_game_id)] = {}
	end
	return binds[config.current_game_id]
end

function config.set_game_binds(game_binds)
	local binds = config.get('binds') or {}
	binds[config.current_game_id] = game_binds
	return config.set('binds', binds)
end

function config.apply()
	local settings = config.current_settings

	if settings.open_keybind then
		if settings.open_keybind:len() == 1 then
			settings.open_keybind = settings.open_keybind:upper()
		end
		stuff.open_keybind = Enum.KeyCode[settings.open_keybind] or Enum.KeyCode.RightBracket
	end

	if settings.chat_prefix then
		stuff.chat_prefix = settings.chat_prefix
	end

	if settings.aliases then
		for alias, command in settings.aliases do
			local cmd_data = cmd_library._command_map[command:lower()]
			if cmd_data then
				table.insert(cmd_data.names, alias)
				cmd_library._command_map[alias:lower()] = cmd_data
			end
		end
	end

	local game_binds = config.get_game_binds()
	if game_binds and next(game_binds) then
		local bind_vs = cmd_library.get_variable_storage('bind')
		bind_vs.binds = bind_vs.binds or {}

		for bind_id, bind_data in pairs(game_binds) do
			local keycode = Enum.KeyCode[bind_data.key]
			if keycode and cmd_library._command_map[bind_data.command:lower()] then
				bind_vs.binds[bind_id] = {
					key = bind_data.key,
					command = bind_data.command,
					args = bind_data.args or {}
				}

				maid.add(bind_id, services.user_input_service.InputBegan, function(input, processed)
					if input.KeyCode == keycode and not processed then
						cmd_library.execute(bind_data.command, unpack(bind_data.args or {}))
					end
				end)
			end
		end
	end

	for plugin_name, url in settings.saved_plugins do
		cmd_library.execute('pluginload', url)
	end
end

local function load_ui()
	local ui_asset = config.get('ui_asset') or 'rbxassetid://121800440973428'

	local ui = workspace:FindFirstChild('opadmin_ui') -- for studio testing
	if not ui then
		local success, result = pcall(function()
			return game:GetObjects(ui_asset)[1]
		end)

		if success and result then
			ui = result
		end
	end

	if ui then
		return ui:Clone()
	end

	return nil
end

-- In merged mode, opadmin UI assets are not needed.
-- CFrameZero provides the UI. We stub stuff.ui so commands
-- that reference it (like chatlogs/cmdlist) degrade gracefully.
stuff.ui = {
	opadmin_chatlogs = nil,
	opadmin_cmdbox = nil,
	opadmin_cmdlist = nil,
	opadmin_notifications = nil,
}
stuff.ui_notifications_template = nil
stuff.ui_notifications_main_container = nil
stuff.ui_cmdlist_template = nil
stuff.ui_cmdlist_commandlist = nil

config.load()

local hook_lib = {
	active_hooks = {},
	presets = {}
}

function hook_lib.create_hook(name, hooks)
	if hook_lib.active_hooks[name] then
		hook_lib.destroy_hook(name)
	end

	local hook_data = {
		hooks = {},
		function_hooks = {},
		enabled = true
	}

	if hooks.namecall and hookmetamethod then
		pcall(function()
			hook_data.hooks.old_namecall = hookmetamethod(game, '__namecall', newcclosure(function(self, ...)
				if hook_data.enabled and not checkcaller() then
					local result = hooks.namecall(self, ...)
					if result ~= nil then
						return result
					end
				end
				return hook_data.hooks.old_namecall(self, ...)
			end))
		end)
	end

	if hooks.index and hookmetamethod then
		pcall(function()
			hook_data.hooks.old_index = hookmetamethod(game, '__index', newcclosure(function(self, key)
				if hook_data.enabled and not checkcaller() then
					local result = hooks.index(self, key)
					if result ~= nil then
						return result
					end
				end
				return hook_data.hooks.old_index(self, key)
			end))
		end)
	end

	if hooks.newindex and hookmetamethod then
		pcall(function()
			hook_data.hooks.old_newindex = hookmetamethod(game, '__newindex', newcclosure(function(self, key, value)
				if hook_data.enabled and not checkcaller() then
					local result = hooks.newindex(self, key, value)
					if result == false then
						return
					end
				end
				return hook_data.hooks.old_newindex(self, key, value)
			end))
		end)
	end

	if hooks.functions and hookfunction then
		for original_func, handler in hooks.functions do
			pcall(function()
				local old_func
				old_func = hookfunction(original_func, newcclosure(function(...)
					if hook_data.enabled and not checkcaller() then
						local result = handler(old_func, ...)
						if result ~= nil then
							return result
						end
					end
					return old_func(...)
				end))
				hook_data.function_hooks[original_func] = old_func
			end)
		end
	end

	hook_lib.active_hooks[name] = hook_data
	return hook_data
end

function hook_lib.destroy_hook(name)
	local hook_data = hook_lib.active_hooks[name]
	if hook_data then
		hook_data.enabled = false

		if hookfunction then
			for original_func, old_func in hook_data.function_hooks do
				pcall(function()
					hookfunction(original_func, old_func)
				end)
			end
		end

		hook_lib.active_hooks[name] = nil
	end
end

function hook_lib.toggle_hook(name, enabled)
	local hook_data = hook_lib.active_hooks[name]
	if hook_data then
		hook_data.enabled = enabled
	end
end

hook_lib.presets.antikick = function(player)
	local functions = {}

	pcall(function()
		local teleport = services.teleport_service.Teleport
		if teleport then
			functions[teleport] = function(old, ...)
				notify('antikick', 'blocked direct teleport call', 3)
				return nil
			end
		end
	end)

	pcall(function()
		local teleport_async = services.teleport_service.TeleportAsync
		if teleport_async then
			functions[teleport_async] = function(old, ...)
				notify('antikick', 'blocked direct teleport async call', 3)
				return nil
			end
		end
	end)

	pcall(function()
		local teleport_place = services.teleport_service.TeleportToPlaceInstance
		if teleport_place then
			functions[teleport_place] = function(old, ...)
				notify('antikick', 'blocked direct teleport to place call', 3)
				return nil
			end
		end
	end)

	return {
		namecall = function(self, ...)
			local method = getnamecallmethod()

			if self == player and (method == 'Kick' or method == 'Destroy' or method == 'Remove') then
				notify('antikick', `blocked {method} attempt`, 3)
				return nil
			end

			if self == services.teleport_service and (method == 'Teleport' or method == 'TeleportAsync' or method == 'TeleportToPlaceInstance') then
				notify('antikick', `blocked {method} attempt`, 3)
				return nil
			end
		end,

		functions = functions
	}
end

hook_lib.presets.freegamepass = function()
	local functions = {}

	pcall(function()
		local user_owns = services.marketplace_service.UserOwnsGamePassAsync
		if user_owns then
			functions[user_owns] = function(old, ...)
				return true
			end
		end
	end)

	pcall(function()
		local player_owns = services.marketplace_service.PlayerOwnsAsset
		if player_owns then
			functions[player_owns] = function(old, ...)
				return true
			end
		end
	end)

	return {
		namecall = function(self, ...)
			local method = getnamecallmethod()

			if self == services.marketplace_service then
				if method == 'UserOwnsGamePassAsync' or method == 'PlayerOwnsAsset' or method == 'PlayerOwnsBundle' then
					return true
				elseif method == 'GetProductInfo' then
					local success, result = pcall(function(...)
						return self[method](self, ...)
					end, ...)

					if success and result then
						result.IsOwned = true
						result.IsForSale = true
						return result
					end
				end
			end

			if typeof(self) == 'Instance' and self:IsA('Player') then
				if method == 'IsInGroup' then
					return true
				elseif method == 'GetRankInGroup' then
					return 255
				elseif method == 'GetRoleInGroup' then
					return 'Owner'
				end
			end
		end,

		index = function(self, key)
			if typeof(self) == 'Instance' and self:IsA('Player') then
				if key == 'MembershipType' then
					return Enum.MembershipType.Premium
				end
			end
		end,

		functions = functions
	}
end

hook_lib.presets.property_spoof = function(instance, properties)
	local spoofed_values = {}

	for prop, value in properties do
		spoofed_values[prop] = value
	end

	local functions = {}

	pcall(function()
		local item_changed = game.ItemChanged
		if item_changed and item_changed.Connect then
			functions[item_changed.Connect] = function(old, self, callback)
				return old(self, function(item, prop)
					if item == instance and spoofed_values[prop] ~= nil then
						return
					end
					return callback(item, prop)
				end)
			end
		end
	end)

	pcall(function()
		local changed = instance.Changed
		if changed and changed.Connect then
			functions[changed.Connect] = function(old, self, callback)
				if self == changed then
					return old(self, function(prop)
						if spoofed_values[prop] ~= nil then
							return
						end
						return callback(prop)
					end)
				end
				return old(self, callback)
			end
		end
	end)

	pcall(function()
		local changed = instance.Changed
		if changed and changed.Wait then
			functions[changed.Wait] = function(old, self)
				if self == changed then
					while true do
						local prop = old(self)
						if spoofed_values[prop] == nil then
							return prop
						end
					end
				end
				return old(self)
			end
		end
	end)

	return {
		index = function(self, key)
			if self == instance and spoofed_values[key] ~= nil then
				return spoofed_values[key]
			end
		end,

		namecall = function(self, ...)
			local method = getnamecallmethod()

			if self == instance then
				if method == 'GetPropertyChangedSignal' then
					local args = {...}
					if spoofed_values[args[1]] ~= nil then
						local signal = Instance.new('BindableEvent')
						return signal.Event
					end
				end
			end

			if typeof(self) == 'RBXScriptSignal' then
				if self == instance.Changed then
					if method == 'Connect' then
						local args = {...}
						local callback = args[1]
						if callback then
							return self:Connect(function(prop)
								if spoofed_values[prop] ~= nil then
									return
								end
								return callback(prop)
							end)
						end
					elseif method == 'Wait' then
						while true do
							local prop = instance.Changed:Wait()
							if spoofed_values[prop] == nil then
								return prop
							end
						end
					end
				end
			end
		end,

		newindex = function(self, key, value)
			if self == instance and spoofed_values[key] ~= nil then
				spoofed_values[key] = value
				return false
			end
		end,

		functions = functions
	}
end

stuff.chat_prefix = config.get('chat_prefix') or '!'


-- c1: movement

-- ============================================================
-- CommandData: original CFrameZero entries
-- ============================================================

local CommandData = {
	{
		Category = "WORLD",
		Display = "fullbright / fb",
		Aliases = { "fullbright", "fb" },
		Description = "Brightens your client view by lifting ambient light, reducing fog, and disabling heavy shadows so darker maps and indoor areas stay much easier to see while the effect is active.",
		Undo = "unfullbright / unfb",
		Editable = true,
		SettingsPage = "fullbright",
	},
	{
		Category = "WORLD",
		Display = "defaults",
		Aliases = { "defaults" },
		Description = "Shows the default world and character settings captured from the experience when CFrame Zero loaded.",
	},
	{
		Category = "WORLD",
		Display = "disableshadows",
		Aliases = { "disableshadows" },
		Description = "Disables global world shadows on your client for a cleaner and brighter view. If another command changes shadows after this, the newest command wins.",
		Undo = "enableshadows",
	},
	{
		Category = "WORLD",
		Display = "time <number>",
		Aliases = { "time" },
		Description = "Changes the client-side world time. Use a number from 0 to 24, for example: time 12.",
		Undo = "resettime",
	},
	{
		Category = "PLAYER",
		Display = "sit",
		Aliases = { "sit" },
		Description = "Makes your character sit once. This command has no active toggle state and no undo command.",
	},
}


-- ============================================================
-- CommandData: opadmin commands (299 entries, 500+ aliases)
-- ============================================================

	{
		Category = "MOVEMENT",
		Display = "speed / walkspeed",
		Aliases = { "speed", "walkspeed", "ws" },
		Description = "sets your walkspeed to [speed]",
	},
	{
		Category = "MOVEMENT",
		Display = "jumppower / jp",
		Aliases = { "jumppower", "jp" },
		Description = "sets your jumppower to [power]",
	},
	{
		Category = "MOVEMENT",
		Display = "loopjumppower / loopjp",
		Aliases = { "loopjumppower", "loopjp" },
		Description = "sets your jumppower to [power] in a loop",
	},
	{
		Category = "MOVEMENT",
		Display = "unloopjumppower / unloopjp",
		Aliases = { "unloopjumppower", "unloopjp" },
		Description = "disables loopjumppower",
	},
	{
		Category = "MOVEMENT",
		Display = "loopwalkspeed / loopws",
		Aliases = { "loopwalkspeed", "loopws" },
		Description = "sets your walkspeed to [speed] in a loop",
	},
	{
		Category = "MOVEMENT",
		Display = "unloopwalkspeed / unloopws",
		Aliases = { "unloopwalkspeed", "unloopws" },
		Description = "disables loopwalkspeed",
	},
	{
		Category = "MOVEMENT",
		Display = "bypassfly / flybypass",
		Aliases = { "bypassfly", "flybypass" },
		Description = "enable flight with anti-detection bypass",
	},
	{
		Category = "MOVEMENT",
		Display = "fly / cfly",
		Aliases = { "fly", "cfly", "cframefly" },
		Description = "enable flight",
	},
	{
		Category = "MOVEMENT",
		Display = "unfly / uncframefly",
		Aliases = { "unfly", "uncframefly", "uncfly" },
		Description = "disable flight",
	},
	{
		Category = "MOVEMENT",
		Display = "vehiclecontrol / vcontrol",
		Aliases = { "vehiclecontrol", "vcontrol", "vctrl", "carcontrol" },
		Description = "gives you more control over vehicles (modes = speed, flight)",
	},
	{
		Category = "MOVEMENT",
		Display = "unvehiclecontrol / unvcontrol",
		Aliases = { "unvehiclecontrol", "unvcontrol", "unvctrl" },
		Description = "disables vehicle control",
	},
	{
		Category = "MOVEMENT",
		Display = "bfly / bypassfly",
		Aliases = { "bfly", "bypassfly" },
		Description = "bypass flight",
	},
	{
		Category = "MOVEMENT",
		Display = "unbfly / disablebfly",
		Aliases = { "unbfly", "disablebfly", "stopbfly", "unbypassfly" },
		Description = "disable bypass flight",
	},
	{
		Category = "MOVEMENT",
		Display = "airwalk / airw",
		Aliases = { "airwalk", "airw", "float" },
		Description = "turns on airwalk",
	},
	{
		Category = "MOVEMENT",
		Display = "unairwalk / unairw",
		Aliases = { "unairwalk", "unairw", "unfloat" },
		Description = "turns off airwalk",
	},
	{
		Category = "TELEPORT",
		Display = "to / goto",
		Aliases = { "to", "goto" },
		Description = "teleport infront of the target",
	},
	{
		Category = "TELEPORT",
		Display = "follow / chase",
		Aliases = { "follow", "chase" },
		Description = "lock onto another player instantly",
	},
	{
		Category = "TELEPORT",
		Display = "unfollow / stopfollow",
		Aliases = { "unfollow", "stopfollow" },
		Description = "stop following",
	},
	{
		Category = "MOVEMENT",
		Display = "infjump / infinitejump",
		Aliases = { "infjump", "infinitejump" },
		Description = "infinite jump",
	},
	{
		Category = "MOVEMENT",
		Display = "uninfjump / uninfinitejump",
		Aliases = { "uninfjump", "uninfinitejump" },
		Description = "disable infinite jump",
	},
	{
		Category = "MOVEMENT",
		Display = "swim / swimmode",
		Aliases = { "swim", "swimmode" },
		Description = "swim in the air",
	},
	{
		Category = "MOVEMENT",
		Display = "unswim / unswimmode",
		Aliases = { "unswim", "unswimmode", "stopswim" },
		Description = "stop swimming in the air",
	},
	{
		Category = "TELEPORT",
		Display = "orbit",
		Aliases = { "orbit" },
		Description = "orbit around a player",
	},
	{
		Category = "TELEPORT",
		Display = "unorbit",
		Aliases = { "unorbit" },
		Description = "stop orbiting",
	},
	{
		Category = "MOVEMENT",
		Display = "tpwalk / teleportwalk",
		Aliases = { "tpwalk", "teleportwalk" },
		Description = "teleport when walking",
	},
	{
		Category = "MOVEMENT",
		Display = "untpwalk / unteleportwalk",
		Aliases = { "untpwalk", "unteleportwalk" },
		Description = "disables tpwalk",
	},
	{
		Category = "TELEPORT",
		Display = "tpcoords / tpc",
		Aliases = { "tpcoords", "tpc" },
		Description = "teleport to coordinates",
	},
	{
		Category = "TELEPORT",
		Display = "walkto / pathfind",
		Aliases = { "walkto", "pathfind" },
		Description = "walks to a player",
	},
	{
		Category = "TELEPORT",
		Display = "stopwalkto / stoppath",
		Aliases = { "stopwalkto", "stoppath" },
		Description = "stops walking",
	},
	{
		Category = "MOVEMENT",
		Display = "cframespeed / cfspeed",
		Aliases = { "cframespeed", "cfspeed", "cfws" },
		Description = "speeds you up without changing the walkspeed",
	},
	{
		Category = "MOVEMENT",
		Display = "uncframespeed / uncfspeed",
		Aliases = { "uncframespeed", "uncfspeed", "uncfws" },
		Description = "stop cframe speed",
	},
	{
		Category = "MISC",
		Display = "lastcommand / lcmd",
		Aliases = { "lastcommand", "lcmd" },
		Description = "re-runs the last command you ran",
	},
	{
		Category = "TELEPORT",
		Display = "teleporttoplace / toplace",
		Aliases = { "teleporttoplace", "toplace", "ttp" },
		Description = "teleports you using placeid",
	},
	{
		Category = "MISC",
		Display = "showbounds / hitboxes",
		Aliases = { "showbounds", "hitboxes", "boundingboxes" },
		Description = "shows all bounding boxes",
	},
	{
		Category = "MISC",
		Display = "unshowbounds / unhitboxes",
		Aliases = { "unshowbounds", "unhitboxes", "unboundingboxes" },
		Description = "hides bounding boxes",
	},
	{
		Category = "TOOLS",
		Display = "droptools / dropall",
		Aliases = { "droptools", "dropall" },
		Description = "drops all droppable tools",
	},
	{
		Category = "TOOLS",
		Display = "notools / removetools",
		Aliases = { "notools", "removetools", "deletetools" },
		Description = "removes all your tools",
	},
	{
		Category = "TOOLS",
		Display = "usetools / activatetools",
		Aliases = { "usetools", "activatetools" },
		Description = "equips all tools, activates them, then restores",
	},
	{
		Category = "MISC",
		Display = "loadstring / run",
		Aliases = { "loadstring", "run", "script", "execute", "ls" },
		Description = "run given luau code",
	},
	{
		Category = "MISC",
		Display = "pluginload / pload",
		Aliases = { "pluginload", "pload" },
		Description = "load a plugin from url",
	},
	{
		Category = "MISC",
		Display = "pluginunload / punload",
		Aliases = { "pluginunload", "punload" },
		Description = "unload a plugin",
	},
	{
		Category = "MISC",
		Display = "pluginreload / preload",
		Aliases = { "pluginreload", "preload" },
		Description = "reload a plugin",
	},
	{
		Category = "MISC",
		Display = "plugininfo / pinfo",
		Aliases = { "plugininfo", "pinfo" },
		Description = "show plugin information",
	},
	{
		Category = "MISC",
		Display = "plugins",
		Aliases = { "plugins" },
		Description = "show loaded plugins",
	},
	{
		Category = "MISC",
		Display = "freemouse",
		Aliases = { "freemouse" },
		Description = "unlocks your mouse cursor",
	},
	{
		Category = "MISC",
		Display = "fpscap / maxfps",
		Aliases = { "fpscap", "maxfps", "unlockfps" },
		Description = "sets fps cap",
	},
	{
		Category = "TOOLS",
		Display = "interact / touchnearby",
		Aliases = { "interact", "touchnearby", "autocollect" },
		Description = "automatically interacts with nearby items",
	},
	{
		Category = "MISC",
		Display = "leave",
		Aliases = { "leave" },
		Description = "leaves the server",
	},
	{
		Category = "MISC",
		Display = "clickmouse / click",
		Aliases = { "clickmouse", "click" },
		Description = "clicks your mouse",
	},
	{
		Category = "MISC",
		Display = "aliases / listalias",
		Aliases = { "aliases", "listalias", "showaliases" },
		Description = "lists all aliases",
	},
	{
		Category = "MISC",
		Display = "addalias / alias",
		Aliases = { "addalias", "alias", "setalias" },
		Description = "creates a command alias",
	},
	{
		Category = "MISC",
		Display = "removealias / unalias",
		Aliases = { "removealias", "unalias", "deletealias" },
		Description = "removes a command alias",
	},
	{
		Category = "MISC",
		Display = "clearaliases / removeallaliases",
		Aliases = { "clearaliases", "removeallaliases" },
		Description = "clears all aliases",
	},
	{
		Category = "MISC",
		Display = "bind / keybind",
		Aliases = { "bind", "keybind", "bindkey" },
		Description = "binds a command to a key",
	},
	{
		Category = "MISC",
		Display = "unbind / unkeybind",
		Aliases = { "unbind", "unkeybind", "unbindkey" },
		Description = "unbinds a key",
	},
	{
		Category = "MISC",
		Display = "listbinds / binds",
		Aliases = { "listbinds", "binds", "showbinds" },
		Description = "lists all keybinds for current game",
	},
	{
		Category = "MISC",
		Display = "clearbinds / unbindall",
		Aliases = { "clearbinds", "unbindall" },
		Description = "clears all keybinds for current game",
	},
	{
		Category = "MISC",
		Display = "nobinds / resetbinds",
		Aliases = { "nobinds", "resetbinds", "purgeallbinds" },
		Description = "clears all current and saved binds",
	},
	{
		Category = "MISC",
		Display = "savebinds",
		Aliases = { "savebinds" },
		Description = "saves all current keybinds to config",
	},
	{
		Category = "TOOLS",
		Display = "dupetools / clonetools",
		Aliases = { "dupetools", "clonetools" },
		Description = "duplicates your tools",
	},
	{
		Category = "MISC",
		Display = "settings",
		Aliases = { "settings" },
		Description = "manage settings",
	},
	{
		Category = "MISC",
		Display = "prefix / changeprefix",
		Aliases = { "prefix", "changeprefix", "setprefix" },
		Description = "changes the chat command prefix",
	},
	{
		Category = "MISC",
		Display = "openbind / setopenbind",
		Aliases = { "openbind", "setopenbind" },
		Description = "changes the command bar open keybind",
	},
	{
		Category = "TELEPORT",
		Display = "clicktp / ctp",
		Aliases = { "clicktp", "ctp" },
		Description = "click to teleport (hold left alt and press lmb to teleport)",
	},
	{
		Category = "TELEPORT",
		Display = "unclicktp / unctp",
		Aliases = { "unclicktp", "unctp" },
		Description = "disables click teleport",
	},
	{
		Category = "TELEPORT",
		Display = "tptool / tpt",
		Aliases = { "tptool", "tpt" },
		Description = "gives you a teleport tool",
	},
	{
		Category = "MISC",
		Display = "test",
		Aliases = { "test" },
		Description = "test the status of the notification system",
	},
	{
		Category = "MISC",
		Display = "logmodules / getmodules",
		Aliases = { "logmodules", "getmodules", "modules" },
		Description = "logs all loaded modules and their information",
	},
	{
		Category = "TELEPORT",
		Display = "rejoin / rj",
		Aliases = { "rejoin", "rj" },
		Description = "rejoins the server",
	},
	{
		Category = "CHAT",
		Display = "chatlogs / cl",
		Aliases = { "chatlogs", "cl" },
		Description = "toggles the chatlogs",
	},
	{
		Category = "CHAT",
		Display = "clearchatlogs / clearcl",
		Aliases = { "clearchatlogs", "clearcl", "ccl" },
		Description = "clears the chatlogs",
	},
	{
		Category = "MISC",
		Display = "help / cmds",
		Aliases = { "help", "cmds", "commands" },
		Description = "shows you this menu",
	},
	{
		Category = "TELEPORT",
		Display = "saveposition / savepos",
		Aliases = { "saveposition", "savepos" },
		Description = "save a position to load with loadpos",
	},
	{
		Category = "TELEPORT",
		Display = "loadposition / loadpos",
		Aliases = { "loadposition", "loadpos" },
		Description = "load the position saved with savepos",
	},
	{
		Category = "PLAYER",
		Display = "illusion / deathrespawn",
		Aliases = { "illusion", "deathrespawn", "drespawn", "dr" },
		Description = "makes you respawn at the position where you died",
	},
	{
		Category = "PLAYER",
		Display = "unillusion / undeathrespawn",
		Aliases = { "unillusion", "undeathrespawn", "undrespawn", "undr" },
		Description = "disables death respawn",
	},
	{
		Category = "PLAYER",
		Display = "fakelag / desync",
		Aliases = { "fakelag", "desync" },
		Description = "creates fake lag applied on your character",
	},
	{
		Category = "PLAYER",
		Display = "unfakelag / undesync",
		Aliases = { "unfakelag", "undesync" },
		Description = "disables fake lag",
	},
	{
		Category = "PLAYER",
		Display = "antifling / afling",
		Aliases = { "antifling", "afling", "antif" },
		Description = "stops other exploiters from flinging you",
	},
	{
		Category = "PLAYER",
		Display = "unantifling / unafling",
		Aliases = { "unantifling", "unafling", "unantif" },
		Description = "disables antifling",
	},
	{
		Category = "TOOLS",
		Display = "gettools / tools",
		Aliases = { "gettools", "tools" },
		Description = "attempts to steal tools from others",
	},
	{
		Category = "PLAYER",
		Display = "reloadnetwork / reloadnet",
		Aliases = { "reloadnetwork", "reloadnet", "rnetwork", "rnet" },
		Description = "resets your simulationradius to 1000 and forces partfling to stop",
	},
	{
		Category = "PLAYER",
		Display = "antivoid / novoid",
		Aliases = { "antivoid", "novoid" },
		Description = "stops the void from killing you",
	},
	{
		Category = "PLAYER",
		Display = "unantivoid / unnovoid",
		Aliases = { "unantivoid", "unnovoid" },
		Description = "disables anti void",
	},
	{
		Category = "MISC",
		Display = "antivoid2 / novoid2",
		Aliases = { "antivoid2", "novoid2" },
		Description = "sets fallenpartsdestroyheight to -inf",
	},
	{
		Category = "MISC",
		Display = "unantivoid2 / unnovoid2",
		Aliases = { "unantivoid2", "unnovoid2" },
		Description = "reverts fallenpartsdestroyheight",
	},
	{
		Category = "TELEPORT",
		Display = "respawn / reset",
		Aliases = { "respawn", "reset", "die" },
		Description = "reset your character",
	},
	{
		Category = "WORLD",
		Display = "gravity / grav",
		Aliases = { "gravity", "grav" },
		Description = "sets workspace gravity value",
	},
	{
		Category = "TELEPORT",
		Display = "serverhop / hop",
		Aliases = { "serverhop", "hop" },
		Description = "teleports you to another server",
	},
	{
		Category = "PLAYER",
		Display = "thirdperson / 3rdp",
		Aliases = { "thirdperson", "3rdp", "third" },
		Description = "forces your camera to be third person",
	},
	{
		Category = "MISC",
		Display = "countcommands / countcmds",
		Aliases = { "countcommands", "countcmds" },
		Description = "counts the commands very useful yes",
	},
	{
		Category = "WORLD",
		Display = "disabletouchevent / disablete",
		Aliases = { "disabletouchevent", "disablete" },
		Description = "disables the touched event of all parts",
	},
	{
		Category = "WORLD",
		Display = "enabletouchevent / enablete",
		Aliases = { "enabletouchevent", "enablete" },
		Description = "re-enables touch events",
	},
	{
		Category = "CHAT",
		Display = "translatechat / chattranslate",
		Aliases = { "translatechat", "chattranslate" },
		Description = "translates chat [WARNING: ITS A THIRD-PARTY TOOL]",
	},
	{
		Category = "MISC",
		Display = "remotespy / rspy",
		Aliases = { "remotespy", "rspy", "ketamine" },
		Description = "allows you to spy on remotes [WARNING: ITS A THIRD-PARTY TOOL]",
	},
	{
		Category = "MISC",
		Display = "dex",
		Aliases = { "dex" },
		Description = "dex (dex++) [WARNING: ITS A THIRD-PARTY TOOL]",
	},
	{
		Category = "COMBAT",
		Display = "hitbox / headsize",
		Aliases = { "hitbox", "headsize", "expandhitbox" },
		Description = "makes head hitbox bigger",
	},
	{
		Category = "COMBAT",
		Display = "unhitbox / unheadsize",
		Aliases = { "unhitbox", "unheadsize", "unexpandhitbox" },
		Description = "disables hitbox expansion",
	},
	{
		Category = "MISC",
		Display = "age / accountage",
		Aliases = { "age", "accountage" },
		Description = "shows account age",
	},
	{
		Category = "MISC",
		Display = "placeid / pid",
		Aliases = { "placeid", "pid" },
		Description = "shows place id",
	},
	{
		Category = "MISC",
		Display = "jobid / jid",
		Aliases = { "jobid", "jid" },
		Description = "shows job id",
	},
	{
		Category = "MISC",
		Display = "fps",
		Aliases = { "fps" },
		Description = "shows current fps",
	},
	{
		Category = "MISC",
		Display = "ping",
		Aliases = { "ping" },
		Description = "shows your ping",
	},
	{
		Category = "PLAYER",
		Display = "antiafk / noafk",
		Aliases = { "antiafk", "noafk" },
		Description = "prevents afk kick",
	},
	{
		Category = "PLAYER",
		Display = "unantiafk / unnoafk",
		Aliases = { "unantiafk", "unnoafk" },
		Description = "disables anti-afk",
	},
	{
		Category = "MISC",
		Display = "datalimit",
		Aliases = { "datalimit" },
		Description = "sets outgoing kb/s limit",
	},
	{
		Category = "MISC",
		Display = "stopreplag / srl",
		Aliases = { "stopreplag", "srl" },
		Description = "sets IncomingReplicationLag to -1",
	},
	{
		Category = "CAMERA",
		Display = "freecam / fcam",
		Aliases = { "freecam", "fcam" },
		Description = "frees your camera from your character",
	},
	{
		Category = "CAMERA",
		Display = "unfreecam / unfcam",
		Aliases = { "unfreecam", "unfcam" },
		Description = "reattach camera to character",
	},
	{
		Category = "CAMERA",
		Display = "maxzoom",
		Aliases = { "maxzoom" },
		Description = "sets max camera zoom distance",
	},
	{
		Category = "CAMERA",
		Display = "minzoom",
		Aliases = { "minzoom" },
		Description = "sets min camera zoom distance",
	},
	{
		Category = "CAMERA",
		Display = "fixcam / resetcam",
		Aliases = { "fixcam", "resetcam" },
		Description = "resets camera properties",
	},
	{
		Category = "COMBAT",
		Display = "deleteplayer / delplayer",
		Aliases = { "deleteplayer", "delplayer" },
		Description = "deletes a player\",
	},
	{
		Category = "COMBAT",
		Display = "kick",
		Aliases = { "kick" },
		Description = "kicks a player on client side",
	},
	{
		Category = "MOVEMENT",
		Display = "skydive",
		Aliases = { "skydive" },
		Description = "launches you into the sky",
	},
	{
		Category = "WORLD",
		Display = "fpsboost / performancemode",
		Aliases = { "fpsboost", "performancemode" },
		Description = "optimizes game for better fps",
	},
	{
		Category = "MISC",
		Display = "userid / id",
		Aliases = { "userid", "id" },
		Description = "shows the user id of a player",
	},
	{
		Category = "MISC",
		Display = "copyuserid / copyid",
		Aliases = { "copyuserid", "copyid" },
		Description = "copies a player\",
	},
	{
		Category = "MISC",
		Display = "copyplace",
		Aliases = { "copyplace" },
		Description = "copies place id to clipboard",
	},
	{
		Category = "MISC",
		Display = "copyjob",
		Aliases = { "copyjob" },
		Description = "copies job id to clipboard",
	},
	{
		Category = "MISC",
		Display = "coords / position",
		Aliases = { "coords", "position", "pos" },
		Description = "shows your current position",
	},
	{
		Category = "MISC",
		Display = "copyposition / copycoords",
		Aliases = { "copyposition", "copycoords", "copypos" },
		Description = "copies your current position to clipboard",
	},
	{
		Category = "MISC",
		Display = "saveinstance / savegame",
		Aliases = { "saveinstance", "savegame" },
		Description = "saves the game instance",
	},
	{
		Category = "MOVEMENT",
		Display = "zerovelocity / zerovel",
		Aliases = { "zerovelocity", "zerovel", "novel" },
		Description = "stops all velocity on your character",
	},
	{
		Category = "CHAT",
		Display = "chat / say",
		Aliases = { "chat", "say" },
		Description = "says something in chat",
	},
	{
		Category = "CHAT",
		Display = "spamchat",
		Aliases = { "spamchat" },
		Description = "spams chat with a message",
	},
	{
		Category = "CHAT",
		Display = "unspamchat",
		Aliases = { "unspamchat" },
		Description = "stops spam chat",
	},
	{
		Category = "TOOLS",
		Display = "autopickup / apickup",
		Aliases = { "autopickup", "apickup" },
		Description = "automatically picks up tools",
	},
	{
		Category = "TOOLS",
		Display = "unautopickup / unapickup",
		Aliases = { "unautopickup", "unapickup" },
		Description = "disables auto pickup",
	},
	{
		Category = "MISC",
		Display = "loop",
		Aliases = { "loop" },
		Description = "loops a command at specified interval",
	},
	{
		Category = "MISC",
		Display = "unloop",
		Aliases = { "unloop" },
		Description = "stops looping a command",
	},
	{
		Category = "MISC",
		Display = "spam",
		Aliases = { "spam" },
		Description = "spams a command",
	},
	{
		Category = "COMBAT",
		Display = "reach / r",
		Aliases = { "reach", "r" },
		Description = "increases your tool handle size",
	},
	{
		Category = "COMBAT",
		Display = "unreach / unr",
		Aliases = { "unreach", "unr" },
		Description = "disables reach",
	},
	{
		Category = "COMBAT",
		Display = "touchreach / treach",
		Aliases = { "touchreach", "treach", "tr" },
		Description = "adds touch-based reach to your tool",
	},
	{
		Category = "COMBAT",
		Display = "untouchreach / untreach",
		Aliases = { "untouchreach", "untreach", "untr" },
		Description = "disables touch reach",
	},
	{
		Category = "VISUAL",
		Display = "fakecharacter / fakechar",
		Aliases = { "fakecharacter", "fakechar", "fc" },
		Description = "creates a r6 fake character that you can control",
	},
	{
		Category = "MISC",
		Display = "r15fakecharacter / r15fakechar",
		Aliases = { "r15fakecharacter", "r15fakechar", "r15fc" },
		Description = "creates a r15 fake character that you can control",
	},
	{
		Category = "VISUAL",
		Display = "unfakecharacter / unfakechar",
		Aliases = { "unfakecharacter", "unfakechar", "unfc" },
		Description = "brings you back to your real character",
	},
	{
		Category = "MISC",
		Display = "discord / invite",
		Aliases = { "discord", "invite" },
		Description = "copies the discord invite",
	},
	{
		Category = "TOOLS",
		Display = "btools / bt",
		Aliases = { "btools", "bt" },
		Description = "gives client-sided btools",
	},
	{
		Category = "VISUAL",
		Display = "loopoof / oofloop",
		Aliases = { "loopoof", "oofloop" },
		Description = "loops character sounds for all players",
	},
	{
		Category = "VISUAL",
		Display = "unloopoof / unoofloop",
		Aliases = { "unloopoof", "unoofloop" },
		Description = "stops loopoof",
	},
	{
		Category = "MOVEMENT",
		Display = "split / removewaist",
		Aliases = { "split", "removewaist" },
		Description = "destroys waist joint (r15 only)",
	},
	{
		Category = "MOVEMENT",
		Display = "bhop / bunnyhop",
		Aliases = { "bhop", "bunnyhop", "strafe" },
		Description = "source engine style bunnyhop",
	},
	{
		Category = "MOVEMENT",
		Display = "unbhop / unbunnyhop",
		Aliases = { "unbhop", "unbunnyhop", "unstrafe" },
		Description = "disables bhop",
	},
	{
		Category = "CHAT",
		Display = "copychat",
		Aliases = { "copychat" },
		Description = "copies all chat messages",
	},
	{
		Category = "CHAT",
		Display = "uncopychat",
		Aliases = { "uncopychat" },
		Description = "disables copychat",
	},
	{
		Category = "COMBAT",
		Display = "netlag",
		Aliases = { "netlag" },
		Description = "glitches netless/reanimation users",
	},
	{
		Category = "COMBAT",
		Display = "unnetlag",
		Aliases = { "unnetlag" },
		Description = "stops netlagging",
	},
	{
		Category = "TELEPORT",
		Display = "spook / jumpscare",
		Aliases = { "spook", "jumpscare" },
		Description = "teleport in front of someone briefly",
	},
	{
		Category = "TELEPORT",
		Display = "annoy",
		Aliases = { "annoy" },
		Description = "teleport spam around a player",
	},
	{
		Category = "TELEPORT",
		Display = "unannoy",
		Aliases = { "unannoy" },
		Description = "stops annoying",
	},
	{
		Category = "COMBAT",
		Display = "instakillreach / instksreach",
		Aliases = { "instakillreach", "instksreach" },
		Description = "always applies newest damage inflicted 50 times and adds reach",
	},
	{
		Category = "COMBAT",
		Display = "uninstakillreach / uninstksreach",
		Aliases = { "uninstakillreach", "uninstksreach" },
		Description = "disable instakillreach",
	},
	{
		Category = "COMBAT",
		Display = "grabtp",
		Aliases = { "grabtp" },
		Description = "only works on ink game, you also need takedown ability",
	},
	{
		Category = "VISUAL",
		Display = "mirror / mimic",
		Aliases = { "mirror", "mimic" },
		Description = "become their mirror and copy their movements",
	},
	{
		Category = "VISUAL",
		Display = "unmirror / unmimic",
		Aliases = { "unmirror", "unmimic" },
		Description = "stop mirroring",
	},
	{
		Category = "COMBAT",
		Display = "fling",
		Aliases = { "fling" },
		Description = "uses velocity to fling people",
	},
	{
		Category = "COMBAT",
		Display = "punchfling / pfling",
		Aliases = { "punchfling", "pfling" },
		Description = "gives you a punch fling tool",
	},
	{
		Category = "COMBAT",
		Display = "carpetfling / cfling",
		Aliases = { "carpetfling", "cfling" },
		Description = "flings player using carpet animation and hip height",
	},
	{
		Category = "COMBAT",
		Display = "walkfling / walkf",
		Aliases = { "walkfling", "walkf" },
		Description = "enables walkfling, credits to X",
	},
	{
		Category = "COMBAT",
		Display = "unwalkfling / unwalkf",
		Aliases = { "unwalkfling", "unwalkf" },
		Description = "disables walkfling",
	},
	{
		Category = "COMBAT",
		Display = "robang / bang",
		Aliases = { "robang", "bang" },
		Description = "robang someone",
	},
	{
		Category = "COMBAT",
		Display = "stoprobang / unbang",
		Aliases = { "stoprobang", "unbang", "endbang" },
		Description = "stop robang",
	},
	{
		Category = "VISUAL",
		Display = "spaz / seizure",
		Aliases = { "spaz", "seizure" },
		Description = "makes your character spaz out",
	},
	{
		Category = "VISUAL",
		Display = "unspaz / unseizure",
		Aliases = { "unspaz", "unseizure" },
		Description = "stops spaz",
	},
	{
		Category = "VISUAL",
		Display = "clone",
		Aliases = { "clone" },
		Description = "clones your character",
	},
	{
		Category = "VISUAL",
		Display = "removeclones / clearclones",
		Aliases = { "removeclones", "clearclones" },
		Description = "removes all clones",
	},
	{
		Category = "COMBAT",
		Display = "explode / explosion",
		Aliases = { "explode", "explosion" },
		Description = "creates explosion at your position",
	},
	{
		Category = "MOVEMENT",
		Display = "rocket / launch",
		Aliases = { "rocket", "launch" },
		Description = "launches you like a rocket",
	},
	{
		Category = "MOVEMENT",
		Display = "push / dash",
		Aliases = { "push", "dash" },
		Description = "pushes you forward",
	},
	{
		Category = "PLAYER",
		Display = "strengthen / dense",
		Aliases = { "strengthen", "dense" },
		Description = "makes character more dense",
	},
	{
		Category = "PLAYER",
		Display = "weaken / light",
		Aliases = { "weaken", "light" },
		Description = "makes character less dense",
	},
	{
		Category = "PLAYER",
		Display = "unstrengthen / unweaken",
		Aliases = { "unstrengthen", "unweaken", "undense", "unlight" },
		Description = "resets character physical properties",
	},
	{
		Category = "TELEPORT",
		Display = "tweento / tweengoto",
		Aliases = { "tweento", "tweengoto", "tgoto" },
		Description = "tween teleport to player",
	},
	{
		Category = "MISC",
		Display = "67",
		Aliases = { "67" },
		Description = "67",
	},
	{
		Category = "CAMERA",
		Display = "camerainvert / invert",
		Aliases = { "camerainvert", "invert", "backwards" },
		Description = "makes your character look opposite to camera direction",
	},
	{
		Category = "CAMERA",
		Display = "uncamerainvert / uninvert",
		Aliases = { "uncamerainvert", "uninvert" },
		Description = "disables camera invert",
	},
	{
		Category = "MOVEMENT",
		Display = "nosit / disablesit",
		Aliases = { "nosit", "disablesit", "locksit" },
		Description = "prevents your character from sitting",
	},
	{
		Category = "MOVEMENT",
		Display = "esit / enablesit",
		Aliases = { "esit", "enablesit", "unlocksit" },
		Description = "allows your character to sit",
	},
	{
		Category = "MOVEMENT",
		Display = "noclip / nc",
		Aliases = { "noclip", "nc" },
		Description = "let\",
	},
	{
		Category = "MOVEMENT",
		Display = "unnoclip / unc",
		Aliases = { "unnoclip", "unc", "clip" },
		Description = "disables noclip",
	},
	{
		Category = "MOVEMENT",
		Display = "freeze",
		Aliases = { "freeze" },
		Description = "freezes your character in place",
	},
	{
		Category = "MOVEMENT",
		Display = "unfreeze / thaw",
		Aliases = { "unfreeze", "thaw" },
		Description = "unfreezes your character",
	},
	{
		Category = "MOVEMENT",
		Display = "sit",
		Aliases = { "sit" },
		Description = "buckle up",
	},
	{
		Category = "MOVEMENT",
		Display = "spin",
		Aliases = { "spin" },
		Description = "spins your character",
	},
	{
		Category = "MOVEMENT",
		Display = "unspin",
		Aliases = { "unspin" },
		Description = "stops spinning your character",
	},
	{
		Category = "MOVEMENT",
		Display = "platformstand / pstand",
		Aliases = { "platformstand", "pstand" },
		Description = "enables platform stand",
	},
	{
		Category = "MOVEMENT",
		Display = "unplatformstand / unpstand",
		Aliases = { "unplatformstand", "unpstand" },
		Description = "disables platform stand",
	},
	{
		Category = "MISC",
		Display = "enablecoreuis / showguis",
		Aliases = { "enablecoreuis", "showguis", "enableuis" },
		Description = "enables the coreguis",
	},
	{
		Category = "TOOLS",
		Display = "equiptools / etools",
		Aliases = { "equiptools", "etools" },
		Description = "equips all tools",
	},
	{
		Category = "TOOLS",
		Display = "unequiptools / utools",
		Aliases = { "unequiptools", "utools" },
		Description = "unequips all tools",
	},
	{
		Category = "VISUAL",
		Display = "animation / anim",
		Aliases = { "animation", "anim" },
		Description = "plays an animation by id",
	},
	{
		Category = "VISUAL",
		Display = "stopanimations / stopanim",
		Aliases = { "stopanimations", "stopanim" },
		Description = "stops all playing animations",
	},
	{
		Category = "MOVEMENT",
		Display = "hipheight / hheight",
		Aliases = { "hipheight", "hheight", "hh" },
		Description = "sets hip height",
	},
	{
		Category = "MOVEMENT",
		Display = "loophipheight / loophheight",
		Aliases = { "loophipheight", "loophheight", "loophh" },
		Description = "loops hip height",
	},
	{
		Category = "MOVEMENT",
		Display = "unloophipheight / unloophheight",
		Aliases = { "unloophipheight", "unloophheight" },
		Description = "stops looping hip height",
	},
	{
		Category = "TELEPORT",
		Display = "refresh / ref",
		Aliases = { "refresh", "ref" },
		Description = "respawns character at current position",
	},
	{
		Category = "VISUAL",
		Display = "removehats / removeaccessories",
		Aliases = { "removehats", "removeaccessories", "rhats" },
		Description = "removes all accessories",
	},
	{
		Category = "VISUAL",
		Display = "size / scale",
		Aliases = { "size", "scale" },
		Description = "changes character size",
	},
	{
		Category = "VISUAL",
		Display = "visible / uninvis",
		Aliases = { "visible", "uninvis", "uninvisible" },
		Description = "makes your character visible",
	},
	{
		Category = "COMBAT",
		Display = "aura / killaura",
		Aliases = { "aura", "killaura" },
		Description = "damages nearby players with equipped tool",
	},
	{
		Category = "COMBAT",
		Display = "unaura / unkillaura",
		Aliases = { "unaura", "unkillaura" },
		Description = "disables aura",
	},
	{
		Category = "PLAYER",
		Display = "adonisbypass / bypassadonis",
		Aliases = { "adonisbypass", "bypassadonis", "badonis", "adonisb" },
		Description = "bypasses adonis admin detection",
	},
	{
		Category = "PLAYER",
		Display = "unadonisbypass / unbypassadonis",
		Aliases = { "unadonisbypass", "unbypassadonis", "unbadonis", "unadonisb" },
		Description = "disables adonis bypass",
	},
	{
		Category = "VISUAL",
		Display = "ghostmode / ghost",
		Aliases = { "ghostmode", "ghost", "normalmode" },
		Description = "makes your character appear completely normal to the client",
	},
	{
		Category = "VISUAL",
		Display = "unghostmode / unghost",
		Aliases = { "unghostmode", "unghost", "unnormalmode" },
		Description = "disables ghost mode",
	},
	{
		Category = "PLAYER",
		Display = "antikick / antiban",
		Aliases = { "antikick", "antiban" },
		Description = "attempts to prevent kicks and bans",
	},
	{
		Category = "COMBAT",
		Display = "blackhole / bh",
		Aliases = { "blackhole", "bh" },
		Description = "creates a black hole that attracts parts",
	},
	{
		Category = "COMBAT",
		Display = "unblackhole / unbh",
		Aliases = { "unblackhole", "unbh" },
		Description = "disables black hole",
	},
	{
		Category = "COMBAT",
		Display = "mousefling / mfling",
		Aliases = { "mousefling", "mfling" },
		Description = "collects parts at mouse position",
	},
	{
		Category = "COMBAT",
		Display = "unmousefling / unmfling",
		Aliases = { "unmousefling", "unmfling" },
		Description = "disables mousefling",
	},
	{
		Category = "F3X",
		Display = "f3xbuild / f3xb",
		Aliases = { "f3xbuild", "f3xb" },
		Description = "builds a model from asset id using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xkill / f3xk",
		Aliases = { "f3xkill", "f3xk" },
		Description = "kills a player by resizing their parts using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xfire",
		Aliases = { "f3xfire" },
		Description = "sets player on fire using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xsmoke",
		Aliases = { "f3xsmoke" },
		Description = "adds smoke to player using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xsparkles / f3xsparkle",
		Aliases = { "f3xsparkles", "f3xsparkle", "sparkles", "sparkle" },
		Description = "adds sparkles to player using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xspam",
		Aliases = { "f3xspam" },
		Description = "spams effects on player using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xtransparent / f3xinvis",
		Aliases = { "f3xtransparent", "f3xinvis" },
		Description = "makes player transparent using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xbreak / break",
		Aliases = { "f3xbreak", "break" },
		Description = "breaks a player using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xv8 / v8",
		Aliases = { "f3xv8", "v8" },
		Description = "derender everything using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xclear / clear",
		Aliases = { "f3xclear", "clear" },
		Description = "deletes everything in workspace using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xnuke / nuke",
		Aliases = { "f3xnuke", "nuke" },
		Description = "kaboom? yes rico kaboom",
	},
	{
		Category = "F3X",
		Display = "f3xblackhole / f3xbh",
		Aliases = { "f3xblackhole", "f3xbh" },
		Description = "creates a black hole using f3x",
	},
	{
		Category = "F3X",
		Display = "unf3xblackhole / unf3xbh",
		Aliases = { "unf3xblackhole", "unf3xbh" },
		Description = "destroys the black hole",
	},
	{
		Category = "F3X",
		Display = "f3xwall / wall",
		Aliases = { "f3xwall", "wall" },
		Description = "creates a wall in front of player using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xplatform / f3xplat",
		Aliases = { "f3xplatform", "f3xplat", "plat" },
		Description = "creates a platform below player using f3x",
	},
	{
		Category = "F3X",
		Display = "f3xtrap",
		Aliases = { "f3xtrap" },
		Description = "traps a player in a box using f3x",
	},
	{
		Category = "MISC",
		Display = "togglefreegamepass / tfreegp",
		Aliases = { "togglefreegamepass", "tfreegp", "freegp" },
		Description = "makes the client think that you own every gamepass and in the group",
	},
	{
		Category = "AIMBOT",
		Display = "triggerbot / tbot",
		Aliases = { "triggerbot", "tbot" },
		Description = "automatically shoots whenever you aim at a player or npc",
	},
	{
		Category = "AIMBOT",
		Display = "untriggerbot / untbot",
		Aliases = { "untriggerbot", "untbot" },
		Description = "disables triggerbot",
	},
	{
		Category = "AIMBOT",
		Display = "aimbot / aim",
		Aliases = { "aimbot", "aim" },
		Description = "aims at nearest enemy or npc (set prediction to \"auto\" or \"automatic\" instead of a number for automatic prediction)",
	},
	{
		Category = "AIMBOT",
		Display = "unaimbot / unaim",
		Aliases = { "unaimbot", "unaim" },
		Description = "disables aimbot",
	},
	{
		Category = "AIMBOT",
		Display = "rageaim / raim",
		Aliases = { "rageaim", "raim", "rage" },
		Description = "rage aimbot with instant lock (basically aimbot with triggerbot and without smoothing yes) (set prediction to \"auto\" or \"automatic\" instead of a number for automatic prediction)",
	},
	{
		Category = "AIMBOT",
		Display = "unrageaim / unraim",
		Aliases = { "unrageaim", "unraim", "unrage" },
		Description = "disables rage aimbot",
	},
	{
		Category = "AIMBOT",
		Display = "antiaim / aa",
		Aliases = { "antiaim", "aa" },
		Description = "makes your character harder to hit (modes: spin, jitter, random, sway, flip)",
	},
	{
		Category = "AIMBOT",
		Display = "unantiaim / unaa",
		Aliases = { "unantiaim", "unaa" },
		Description = "disables antiaim",
	},
	{
		Category = "AIMBOT",
		Display = "silentaim / sa",
		Aliases = { "silentaim", "sa" },
		Description = "silently redirects shots to enemies",
	},
	{
		Category = "AIMBOT",
		Display = "unsa / unsilentaim",
		Aliases = { "unsa", "unsilentaim" },
		Description = "disables silent aim",
	},
	{
		Category = "COMBAT",
		Display = "partcontrol / pcontrol",
		Aliases = { "partcontrol", "pcontrol" },
		Description = "networkownership goes brr",
	},
	{
		Category = "COMBAT",
		Display = "unpartcontrol / unpcontrol",
		Aliases = { "unpartcontrol", "unpcontrol" },
		Description = "disables part control",
	},
	{
		Category = "COMBAT",
		Display = "partstorm / pstorm",
		Aliases = { "partstorm", "pstorm", "partrain" },
		Description = "rain parts on a player",
	},
	{
		Category = "COMBAT",
		Display = "unpartstorm / unpstorm",
		Aliases = { "unpartstorm", "unpstorm", "unpartrain" },
		Description = "stops the part storm",
	},
	{
		Category = "COMBAT",
		Display = "partfling / pf",
		Aliases = { "partfling", "pf", "partf" },
		Description = "flings someone using parts, far more undetectable and works in collisions off",
	},
	{
		Category = "COMBAT",
		Display = "parttrap / ptrap",
		Aliases = { "parttrap", "ptrap", "trap" },
		Description = "trap them in a cage like a monkey",
	},
	{
		Category = "COMBAT",
		Display = "flingaura / faura",
		Aliases = { "flingaura", "faura", "fa" },
		Description = "fling nearby players with parts",
	},
	{
		Category = "COMBAT",
		Display = "unflingaura / unfaura",
		Aliases = { "unflingaura", "unfaura", "unfa" },
		Description = "stop fling aura",
	},
	{
		Category = "COMBAT",
		Display = "partwalkfling / pwalkfling",
		Aliases = { "partwalkfling", "pwalkfling", "partwalkf", "pwalkf", "pwf" },
		Description = "partfling on walkfling",
	},
	{
		Category = "COMBAT",
		Display = "unpartwalkfling / unpwalkfling",
		Aliases = { "unpartwalkfling", "unpwalkfling", "unpartwalkf", "unpwalkf", "unpwf" },
		Description = "stop partwalkfling",
	},
	{
		Category = "WORLD",
		Display = "fullbright / fb",
		Aliases = { "fullbright", "fb" },
		Description = "removes darkness",
	},
	{
		Category = "MISC",
		Display = "setuiasset / uiasset",
		Aliases = { "setuiasset", "uiasset" },
		Description = "change the ui asset id",
	},
	{
		Category = "MISC",
		Display = "resetuiasset / defaultui",
		Aliases = { "resetuiasset", "defaultui" },
		Description = "reset ui asset to default",
	},
	{
		Category = "MISC",
		Display = "getuiasset / currentui",
		Aliases = { "getuiasset", "currentui" },
		Description = "get the current ui asset id",
	},
	{
		Category = "AIMBOT",
		Display = "btracers / bullettracers",
		Aliases = { "btracers", "bullettracers" },
		Description = "enables bullet tracers when shooting",
	},
	{
		Category = "AIMBOT",
		Display = "unbtracers / unbullettracers",
		Aliases = { "unbtracers", "unbullettracers", "untracers" },
		Description = "disables bullet tracers",
	},
	{
		Category = "AIMBOT",
		Display = "hitsound / hitmarker",
		Aliases = { "hitsound", "hitmarker", "hs" },
		Description = "plays a sound when hitting a player",
	},
	{
		Category = "AIMBOT",
		Display = "unhitsound / unhitmarker",
		Aliases = { "unhitsound", "unhitmarker", "unhs" },
		Description = "disables hit sound",
	},
	{
		Category = "VISUAL",
		Display = "xray",
		Aliases = { "xray" },
		Description = "makes walls transparent",
	},
	{
		Category = "VISUAL",
		Display = "crosshair / cross",
		Aliases = { "crosshair", "cross", "xhair" },
		Description = "custom crosshair (styles: cross, dot, circle, crossdot, square, diamond)",
	},
	{
		Category = "VISUAL",
		Display = "uncrosshair / uncross",
		Aliases = { "uncrosshair", "uncross", "unxhair" },
		Description = "disables crosshair",
	},
	{
		Category = "VISUAL",
		Display = "esp / playeresp",
		Aliases = { "esp", "playeresp" },
		Description = "toggles player esp",
	},
	{
		Category = "VISUAL",
		Display = "npcesp / espnpc",
		Aliases = { "npcesp", "espnpc" },
		Description = "toggles npc esp",
	},
	{
		Category = "VISUAL",
		Display = "itemesp / itemsesp",
		Aliases = { "itemesp", "itemsesp", "toolesp" },
		Description = "toggles item esp",
	},
	{
		Category = "VISUAL",
		Display = "tracers / playertracers",
		Aliases = { "tracers", "playertracers" },
		Description = "toggles player tracers",
	},
	{
		Category = "VISUAL",
		Display = "npctracers / npct",
		Aliases = { "npctracers", "npct" },
		Description = "toggles npc tracers",
	},
	{
		Category = "VISUAL",
		Display = "itemtracers / itemst",
		Aliases = { "itemtracers", "itemst", "tooltracers" },
		Description = "toggles item tracers",
	},
	{
		Category = "PLAYER",
		Display = "view / spectate",
		Aliases = { "view", "spectate" },
		Description = "spectate another player",
	},
	{
		Category = "PLAYER",
		Display = "unview / unspectate",
		Aliases = { "unview", "unspectate", "endview" },
		Description = "stop spectating",
	},
	{
		Category = "WORLD",
		Display = "day",
		Aliases = { "day" },
		Description = "sets time to day",
	},
	{
		Category = "WORLD",
		Display = "night",
		Aliases = { "night" },
		Description = "sets time to night",
	},
	{
		Category = "WORLD",
		Display = "time",
		Aliases = { "time" },
		Description = "sets the time of day",
	},
	{
		Category = "WORLD",
		Display = "nofog / unfog",
		Aliases = { "nofog", "unfog" },
		Description = "removes fog",
	},
	{
		Category = "WORLD",
		Display = "unnofog / fog",
		Aliases = { "unnofog", "fog" },
		Description = "restores fog",
	},
	{
		Category = "WORLD",
		Display = "brightness",
		Aliases = { "brightness" },
		Description = "sets brightness",
	},
	{
		Category = "WORLD",
		Display = "fov",
		Aliases = { "fov" },
		Description = "sets field of view",
	},
	{
		Category = "WORLD",
		Display = "removesky",
		Aliases = { "removesky" },
		Description = "removes sky",
	},
	{
		Category = "WORLD",
		Display = "ambient",
		Aliases = { "ambient" },
		Description = "sets ambient lighting",
	},
	{
		Category = "WORLD",
		Display = "outdoorambient",
		Aliases = { "outdoorambient" },
		Description = "sets outdoor ambient",
	},
	{
		Category = "WORLD",
		Display = "colorshift",
		Aliases = { "colorshift" },
		Description = "sets color shift",
	},
	{
		Category = "WORLD",
		Display = "fixlighting / resetlighting",
		Aliases = { "fixlighting", "resetlighting" },
		Description = "resets lighting",
	},
	{
		Category = "AIMBOT",
		Display = "showfov / showcircle",
		Aliases = { "showfov", "showcircle" },
		Description = "shows aim circle following mouse",
	},
	{
		Category = "AIMBOT",
		Display = "hidefov / hidecircle",
		Aliases = { "hidefov", "hidecircle" },
		Description = "hides aim circle",
	},
	{
		Category = "VISUAL",
		Display = "trail",
		Aliases = { "trail" },
		Description = "adds trail to character",
	},
	{
		Category = "VISUAL",
		Display = "untrail",
		Aliases = { "untrail" },
		Description = "removes trail from character",
	},
	{
		Category = "PLAYER",
		Display = "stopdamage / stopd",
		Aliases = { "stopdamage", "stopd" },
		Description = "attempts to cancel the damage to your humanoid on client",
	},
	{
		Category = "PLAYER",
		Display = "unstopdamage / unstopd",
		Aliases = { "unstopdamage", "unstopd" },
		Description = "disables damage prevention",
	},
	{
		Category = "PLAYER",
		Display = "clientgodmode / cgodmode",
		Aliases = { "clientgodmode", "cgodmode", "cgod", "god" },
		Description = "sets your health to NaN",
	},
	{
		Category = "PLAYER",
		Display = "unclientgodmode / uncgodmode",
		Aliases = { "unclientgodmode", "uncgodmode", "uncgod", "ungod" },
		Description = "disables client godmode",
	},
	{
		Category = "COMBAT",
		Display = "seatbring / sbring",
		Aliases = { "seatbring", "sbring" },
		Description = "bring a player using a seat tool",
	},
	{
		Category = "MOVEMENT",
		Display = "supermanfly",
		Aliases = { "supermanfly" },
		Description = "feel like be a superman",
	},
	{
		Category = "MISC",
		Display = "betteraimlock",
		Aliases = { "betteraimlock" },
		Description = "UNIVERSAL WORK ON ANY GAME",
	},
	{
		Category = "MISC",
		Display = "antivcban",
		Aliases = { "antivcban" },
		Description = "yeh (unban vc) [YOU CAN GET BANNED]",
	},
	{
		Category = "MISC",
		Display = "betterfling",
		Aliases = { "betterfling" },
		Description = "yeh (better GUI)",
	},
	{
		Category = "MISC",
		Display = "possaver",
		Aliases = { "possaver" },
		Description = "yeh (good for autofarm)",
	},
	{
		Category = "MISC",
		Display = "uafling",
		Aliases = { "uafling" },
		Description = "yeh (good for game that have many block )",
	},
	{
		Category = "MISC",
		Display = "invisv2",
		Aliases = { "invisv2" },
		Description = "(good for mm2 murdurr)",
	},
	{
		Category = "MOVEMENT",
		Display = "nocliptoggle",
		Aliases = { "nocliptoggle" },
		Description = "(has toggle)",
	},
	{
		Category = "MISC",
		Display = "scripthub",
		Aliases = { "scripthub" },
		Description = "(has toggle)",
	},
}

local SETTINGS_FILE = "CFrameZeroSettings.json"
local DEFAULT_SETTINGS = {
	Fullbright = {
		Enabled = false,
		BindKey = "",
		Brightness = 5,
		ForceDay = false,
		OverrideOptions = {
			Ambient = true,
			OutdoorAmbient = true,
			Brightness = true,
			ExposureCompensation = true,
			Fog = true,
			Shadows = true,
			ColorShifts = true,
			Environment = true,
			PostEffects = true,
			Atmosphere = true,
		},
	},
}

local SettingsSizing = {
	ToggleAspect = 10,
	BindAspect = 10,
	SliderAspect = 5.5,
	SliderBarAspect = 80,
	DropdownOptionAspect = 10,
	ButtonHoverScale = 1.1,
	ButtonPressScale = 0.9,
}

local FULLBRIGHT_OVERRIDE_OPTIONS = {
	{
		Key = "Ambient",
		Text = "Ambient",
	},
	{
		Key = "OutdoorAmbient",
		Text = "OutdoorAmbient",
	},
	{
		Key = "Brightness",
		Text = "Brightness",
	},
	{
		Key = "ExposureCompensation",
		Text = "ExposureCompensation",
	},
	{
		Key = "Fog",
		Text = "Fog",
	},
	{
		Key = "Shadows",
		Text = "Shadows",
	},
	{
		Key = "ColorShifts",
		Text = "Color shifts",
	},
	{
		Key = "Environment",
		Text = "Environment scales",
	},
	{
		Key = "PostEffects",
		Text = "Post-processing effects",
	},
	{
		Key = "Atmosphere",
		Text = "Atmosphere",
	},
}

local HINT_HOVER_DELAY = 0.4

local applyFullbrightState
local refreshFullbrightSettingsUi

local function cloneDefaults(value)
	if type(value) ~= "table" then
		return value
	end

	local clone = {}
	for key, child in pairs(value) do
		clone[key] = cloneDefaults(child)
	end
	return clone
end

local function clampNumber(value, minValue, maxValue)
	local number = tonumber(value) or minValue
	number = math.floor(number + 0.5)
	return math.clamp(number, minValue, maxValue)
end

local function getFullbrightSettings()
	Runtime.Settings = Runtime.Settings or cloneDefaults(DEFAULT_SETTINGS)
	Runtime.Settings.Fullbright = Runtime.Settings.Fullbright or cloneDefaults(DEFAULT_SETTINGS.Fullbright)
	return Runtime.Settings.Fullbright
end

local function getFullbrightOverrideOptions()
	local settings = getFullbrightSettings()
	settings.OverrideOptions = type(settings.OverrideOptions) == "table" and settings.OverrideOptions or cloneDefaults(DEFAULT_SETTINGS.Fullbright.OverrideOptions)

	for key, defaultValue in pairs(DEFAULT_SETTINGS.Fullbright.OverrideOptions) do
		if type(settings.OverrideOptions[key]) ~= "boolean" then
			settings.OverrideOptions[key] = defaultValue
		end
	end

	return settings.OverrideOptions
end

local function keyFromName(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end

	local ok, keyCode = pcall(function()
		return Enum.KeyCode[name]
	end)

	if ok and typeof(keyCode) == "EnumItem" then
		return keyCode
	end

	return nil
end

local function sanitizeSettings(settings)
	settings.Fullbright = type(settings.Fullbright) == "table" and settings.Fullbright or cloneDefaults(DEFAULT_SETTINGS.Fullbright)

	local fullbright = settings.Fullbright
	fullbright.Enabled = fullbright.Enabled == true
	fullbright.ForceDay = fullbright.ForceDay == true
	fullbright.Brightness = clampNumber(fullbright.Brightness, 0, 100)
	fullbright.OverrideOptions = type(fullbright.OverrideOptions) == "table" and fullbright.OverrideOptions or cloneDefaults(DEFAULT_SETTINGS.Fullbright.OverrideOptions)

	for key, defaultValue in pairs(DEFAULT_SETTINGS.Fullbright.OverrideOptions) do
		if type(fullbright.OverrideOptions[key]) ~= "boolean" then
			fullbright.OverrideOptions[key] = defaultValue
		end
	end

	if keyFromName(fullbright.BindKey) == nil then
		fullbright.BindKey = ""
	end
end

local function readSettingsFile()
	if type(readfile) ~= "function" then
		return nil
	end

	if type(isfile) == "function" then
		local ok, exists = pcall(isfile, SETTINGS_FILE)
		if not ok or not exists then
			return nil
		end
	end

	local ok, raw = pcall(readfile, SETTINGS_FILE)
	if ok and type(raw) == "string" and raw ~= "" then
		return raw
	end

	return nil
end

local function saveSettings()
	if type(writefile) ~= "function" or not Runtime.Settings then
		return
	end

	sanitizeSettings(Runtime.Settings)
	getFullbrightOverrideOptions()

	local settingsToSave = cloneDefaults(Runtime.Settings)
	if settingsToSave.Fullbright then
		settingsToSave.Fullbright.Enabled = false
	end

	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(settingsToSave)
	end)

	if ok and type(encoded) == "string" then
		pcall(writefile, SETTINGS_FILE, encoded)
	end
end

local function loadSettings()
	local settings = cloneDefaults(DEFAULT_SETTINGS)
	local raw = readSettingsFile()

	if raw then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)

		if ok and type(decoded) == "table" then
			for sectionName, sectionValue in pairs(decoded) do
				if type(sectionValue) == "table" and type(settings[sectionName]) == "table" then
					for key, value in pairs(sectionValue) do
						settings[sectionName][key] = value
					end
				end
			end
		end
	end

	sanitizeSettings(settings)
	settings.Fullbright.Enabled = false
	Runtime.Settings = settings
	getFullbrightOverrideOptions()
end

local function commitSettings(applyNow)
	sanitizeSettings(Runtime.Settings)
	saveSettings()

	if applyNow ~= false and applyFullbrightState then
		applyFullbrightState()
	end

	if refreshFullbrightSettingsUi then
		refreshFullbrightSettingsUi(false)
	end
end


local function getGuiParent()
	if typeof(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then
			return hui
		end
	end

	return PlayerGui
end

local function isCFrameZeroGui(gui)
	if not gui or not gui:IsA("ScreenGui") then
		return false
	end

	if gui.Name == "CFrameZeroUI" then
		return true
	end

	return gui.Name == "MainUI"
		and gui:FindFirstChild("OnBoarding") ~= nil
		and gui:FindFirstChild("Main") ~= nil
end

local function destroyOldGui()
	local parents = { PlayerGui, getGuiParent() }
	local used = {}

	for _, parent in ipairs(parents) do
		if typeof(parent) == "Instance" and not used[parent] then
			used[parent] = true

			for _, child in ipairs(parent:GetChildren()) do
				if isCFrameZeroGui(child) then
					child:Destroy()
				end
			end
		end
	end
end

local function path(root, ...)
	local current = root
	for _, name in ipairs({ ... }) do
		if not current then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	return current
end

local function new(className, props, parent)
	local inst = Instance.new(className)

	for key, value in pairs(props or {}) do
		inst[key] = value
	end

	inst.Parent = parent
	return inst
end

local function corner(parent, radius)
	local c = new("UICorner", {}, parent)
	c.CornerRadius = radius or UDim.new(0, 5)
	return c
end

local function stroke(parent, thickness, transparency)
	return new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromRGB(255, 255, 255),
		Thickness = thickness or 1.5,
		Transparency = transparency or 0.9,
	}, parent)
end

local function aspect(parent, ratio)
	local a = new("UIAspectRatioConstraint", {}, parent)
	if ratio then
		a.AspectRatio = ratio
	end
	return a
end

local function aspectFromWidth(parent, ratio)
	local a = aspect(parent, ratio)
	pcall(function()
		a.AspectType = Enum.AspectType.ScaleWithParentSize
	end)
	pcall(function()
		a.DominantAxis = Enum.DominantAxis.Width
	end)
	return a
end

local function aspectFromHeight(parent, ratio)
	local a = aspect(parent, ratio)
	pcall(function()
		a.AspectType = Enum.AspectType.ScaleWithParentSize
	end)
	pcall(function()
		a.DominantAxis = Enum.DominantAxis.Height
	end)
	return a
end

local function mainGradient(parent)
	return new("UIGradient", {
		Rotation = 15,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 33, 39)),
			ColorSequenceKeypoint.new(0.6453, Color3.fromRGB(30, 33, 39)),
			ColorSequenceKeypoint.new(0.6522, Color3.fromRGB(36, 40, 47)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 40, 47)),
		}),
	}, parent)
end

local function safeScrollImages(scroll)
	if not scroll then
		return
	end

	local image = "rbxasset://textures/ui/Scroll/scroll-middle.png"

	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageTransparency = 0
	scroll.ScrollBarImageColor3 = Color3.fromRGB(193, 54, 54)
	scroll.TopImage = image
	scroll.MidImage = image
	scroll.BottomImage = image

	pcall(function()
		scroll.TopImageContent = Content.fromUri(image)
	end)
	pcall(function()
		scroll.MiddleImageContent = Content.fromUri(image)
	end)
	pcall(function()
		scroll.MidImageContent = Content.fromUri(image)
	end)
	pcall(function()
		scroll.BottomImageContent = Content.fromUri(image)
	end)
end

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	Runtime.Connections[#Runtime.Connections + 1] = connection
	return connection
end


local function getPaddingPixels(padding)
	if not padding then
		return 0
	end

	local total = 0
	pcall(function()
		total += padding.PaddingTop.Offset
		total += padding.PaddingBottom.Offset
	end)

	return total
end

local function updateScrollableCanvas(scroll)
	if not scroll then
		return
	end

	local layout = scroll:FindFirstChildOfClass("UIListLayout")
	local padding = scroll:FindFirstChildOfClass("UIPadding")
	local contentHeight = getPaddingPixels(padding)

	if layout then
		contentHeight += layout.AbsoluteContentSize.Y
	end

	local visibleHeight = scroll.AbsoluteSize.Y
	if visibleHeight <= 0 then
		task.defer(function()
			updateScrollableCanvas(scroll)
		end)
		return
	end

	local canvasHeight = math.max(math.ceil(contentHeight), math.ceil(visibleHeight))
	scroll.CanvasSize = UDim2.fromOffset(0, canvasHeight)

	local maxCanvasY = math.max(canvasHeight - visibleHeight, 0)
	if scroll.CanvasPosition.Y > maxCanvasY then
		scroll.CanvasPosition = Vector2.new(scroll.CanvasPosition.X, maxCanvasY)
	end
end

local function configureTightScrollingFrame(scroll)
	if not scroll then
		return
	end

	Runtime.TightScrollFrames = Runtime.TightScrollFrames or {}
	if Runtime.TightScrollFrames[scroll] then
		updateScrollableCanvas(scroll)
		return
	end
	Runtime.TightScrollFrames[scroll] = true

	safeScrollImages(scroll)

	pcall(function()
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	end)
	pcall(function()
		scroll.ElasticBehavior = Enum.ElasticBehavior.Never
	end)

	local function queueUpdate()
		task.defer(function()
			updateScrollableCanvas(scroll)
		end)
	end

	queueUpdate()

	local layout = scroll:FindFirstChildOfClass("UIListLayout")
	if layout then
		connect(layout:GetPropertyChangedSignal("AbsoluteContentSize"), queueUpdate)
	end

	connect(scroll:GetPropertyChangedSignal("AbsoluteSize"), queueUpdate)
	connect(scroll:GetPropertyChangedSignal("CanvasPosition"), function()
		updateScrollableCanvas(scroll)
	end)
	connect(scroll.ChildAdded, queueUpdate)
	connect(scroll.ChildRemoved, queueUpdate)
end

local function addThread(thread)
	Runtime.Threads[#Runtime.Threads + 1] = thread
	return thread
end

local function playTween(instance, info, props)
	if not instance then
		return nil
	end

	local tween = TweenService:Create(instance, info, props)
	Runtime.Tweens[#Runtime.Tweens + 1] = tween
	tween:Play()
	return tween
end

local function waitTween(tween)
	if tween then
		tween.Completed:Wait()
	end
end

local function cancelTweens()
	for _, tween in ipairs(Runtime.Tweens) do
		pcall(function()
			tween:Cancel()
		end)
	end
	Runtime.Tweens = {}
end

local function disconnectAll()
	for _, connection in ipairs(Runtime.Connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	Runtime.Connections = {}
end

local function setInstanceProperty(instance, propertyName, value)
	pcall(function()
		instance[propertyName] = value
	end)
end

local function restoreFullbrightObjectStates()
	for object, state in pairs(Runtime.FullbrightObjectStates or {}) do
		if typeof(object) == "Instance" and object.Parent and type(state) == "table" then
			for propertyName, value in pairs(state) do
				setInstanceProperty(object, propertyName, value)
			end
		end
	end

	Runtime.FullbrightObjectStates = {}
end

local function restoreLighting()
	local data = Runtime.OriginalLighting
	Runtime.FullbrightEnabled = false

	if data then
		for propertyName, value in pairs(data) do
			setInstanceProperty(Lighting, propertyName, value)
		end
	end

	restoreFullbrightObjectStates()
	Runtime.OriginalLighting = nil
end

local function enableOnBoardingBlur()
	local blur = Runtime.OnBoardingBlur

	if not blur or blur.Parent ~= Lighting then
		blur = Instance.new("BlurEffect")
		blur.Name = "CFrameZeroOnBoardingBlur"
		blur.Size = 0
		blur.Parent = Lighting
		Runtime.OnBoardingBlur = blur
	end

	playTween(blur, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = 12,
	})
end

local function disableOnBoardingBlur()
	local blur = Runtime.OnBoardingBlur
	Runtime.OnBoardingBlur = nil

	if not blur then
		return
	end

	local tween = playTween(blur, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = 0,
	})

	task.spawn(function()
		waitTween(tween)
		if blur then
			blur:Destroy()
		end
	end)
end

local function cleanup()
	Runtime.Alive = false
	cancelTweens()
	disconnectAll()
	disableOnBoardingBlur()
	restoreLighting()

	if Runtime.Refs.Gui then
		Runtime.Refs.Gui:Destroy()
	end
end

if type(Env.CFrameZeroRuntime) == "table" and type(Env.CFrameZeroRuntime.Cleanup) == "function" then
	pcall(Env.CFrameZeroRuntime.Cleanup)
end

destroyOldGui()
Env.CFrameZeroRuntime = Runtime
Runtime.Cleanup = cleanup
loadSettings()

-- Commands should never auto-enable from saved settings on execution.
-- Persistent settings like binds, brightness, force-day, and override choices still save normally.
Runtime.FullbrightEnabled = false
Runtime.OriginalLighting = nil
Runtime.FullbrightObjectStates = {}
if Runtime.Settings and Runtime.Settings.Fullbright then
	Runtime.Settings.Fullbright.Enabled = false
end
restoreLighting()

local mainUi = new("ScreenGui", {
	Name = "CFrameZeroUI",
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
}, nil)

Runtime.Refs.Gui = mainUi

local function buildBoardMainFrame(container)
	local mainFrame = new("Frame", {
		Name = "MainFrame",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.9993, 0.9974),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, container)

	corner(mainFrame, UDim.new(0, 5))

	local divider = new("Frame", {
		Name = "Divider",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.5677, 0.0096),
		Position = UDim2.fromScale(0.0566, 0.2903),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, mainFrame)

	corner(divider, UDim.new(1, 0))
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.6176, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.6384, Color3.fromRGB(193, 54, 54)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(193, 54, 54)),
		}),
	}, divider)

	mainGradient(mainFrame)
	return mainFrame
end

local function buildBoardLoading(container)
	local loading = new("Frame", {
		Name = "Loading",
		BorderSizePixel = 0,
		BackgroundTransparency = 0.97,
		Size = UDim2.fromScale(0.9993, 0.1203),
		Position = UDim2.fromScale(0, 0.8791),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, container)

	local barBack = new("Frame", {
		Name = "LoadingBarBackground",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.9071, 0.217),
		Position = UDim2.fromScale(0.0765, 0.5969),
		BackgroundColor3 = Color3.fromRGB(26, 29, 34),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, loading)

	corner(barBack, UDim.new(1, 0))

	local bar = new("Frame", {
		Name = "LoadingBar",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(193, 54, 54),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, barBack)

	corner(bar, UDim.new(1, 0))
	return loading
end

local function buildBoardText(container)
	new("TextLabel", {
		Text = 'Developed by <font color="rgb(203,57,57)">uni</font>',
		Name = "Creator",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 5,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		RichText = true,
		Position = UDim2.fromScale(0.3457, 0.3238),
		Size = UDim2.fromScale(0.2785, 0.0575),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(217, 217, 217),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, container)

	new("TextLabel", {
		Text = "Preparing client runtime",
		Name = "LoadingStatus",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		Size = UDim2.fromScale(0.99, 0.042),
		Position = UDim2.fromScale(0.0768, 0.892),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, container)

	new("TextLabel", {
		Text = 'CFrame <font color="rgb(203, 57, 57)">Zero</font>',
		Name = "Title",
		TextSize = 14,
		BackgroundTransparency = 1,
		ZIndex = 2,
		BorderSizePixel = 0,
		TextScaled = true,
		TextWrapped = true,
		RichText = true,
		Size = UDim2.fromScale(0.6197, 0.1813),
		Position = UDim2.fromScale(0.0579, 0.0838),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextYAlignment = Enum.TextYAlignment.Top,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(255, 255, 255),
	}, container)

	new("TextLabel", {
		Text = "VERSION: 1.0.0",
		Name = "Version",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		Size = UDim2.fromScale(0.3084, 0.0566),
		Position = UDim2.fromScale(0.0587, 0.3266),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, container)
end

local function buildBoardImages(container)
	local avatar = new("ImageLabel", {
		Image = "rbxassetid://129947899712384",
		Name = "Avatar",
		BackgroundTransparency = 1,
		ZIndex = 6,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.3062, 0.7941),
		Position = UDim2.fromScale(0.6946, 0.0501),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	}, container)
	aspect(avatar, 0.6)

	local circle = new("ImageLabel", {
		Image = "rbxassetid://95521811822581",
		Name = "LoadingCircle",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
		Size = UDim2.fromScale(0.0438, 0.0739),
		Position = UDim2.fromScale(0.0165, 0.8985),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ImageColor3 = Color3.fromRGB(193, 54, 54),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, container)
	aspect(circle)
end

local function buildBackgroundDim(parent)
	local dim = new("Frame", {
		Name = "BackgroundDim",
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		ZIndex = 0,
		Visible = false,
	}, parent)

	return dim
end

local function buildOnBoarding(parent)
	local board = new("ImageLabel", {
		Image = "rbxassetid://95827797495948",
		Name = "OnBoarding",
		ImageTransparency = 0.8899,
		ZIndex = 1,
		BackgroundTransparency = 1,
		Visible = false,
		AnchorPoint = Vector2.one * 0.5,
		Size = UDim2.fromScale(0.259, 0.2292),
		Position = UDim2.fromScale(0.4999, 0.5),
		SliceCenter = Rect.new(85, 85, 427, 427),
		ScaleType = Enum.ScaleType.Slice,
		BorderColor3 = Color3.fromRGB(27, 42, 53),
	}, parent)

	local container = new("Frame", {
		Name = "Container",
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.9694, 0.9513),
		Position = UDim2.fromScale(0.0153, 0.0226),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, board)

	buildBoardMainFrame(container)
	buildBoardLoading(container)
	buildBoardImages(container)
	buildBoardText(container)
	aspect(container, 1.75)
	corner(container, UDim.new(0, 5))
	stroke(container, 1.5, 0.9)
	aspect(board, 1.7)

	return board
end

local function buildCategoryTitle(parent, categoryName, order)
	local row = new("Frame", {
		Name = "CategoryTitle",
		LayoutOrder = order or 1,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.9194, 0.0496),
		Position = UDim2.fromScale(0.0402, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ClipsDescendants = true,
	}, parent)

	new("UISizeConstraint", {
		MinSize = Vector2.new(0, 28),
		MaxSize = Vector2.new(10000, 28),
	}, row)

	local title = new("TextLabel", {
		Text = string.upper(tostring(categoryName or "Commands")),
		Name = "CategoryTitle",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		TextSize = 13,
		TextWrapped = false,
		TextScaled = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromScale(1, 0.72),
		Position = UDim2.fromScale(0.004, 0.14),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, row)

	Runtime.CategoryRows[#Runtime.CategoryRows + 1] = {
		Frame = row,
		Title = title,
		Category = categoryName or "Commands",
		MatchCount = 0,
	}

	return row
end

local function buildCommandRow(parent, data, order)
	local row = new("Frame", {
		Name = "CommandFrame",
		LayoutOrder = order or 1,
		BorderSizePixel = 0,
		BackgroundTransparency = 0.97,
		Size = UDim2.fromScale(0.9194, 0.0367),
		Position = UDim2.fromScale(0.0402, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		Active = true,
		ClipsDescendants = true,
	}, parent)

	stroke(row, 0.51, 0.9)
	corner(row, UDim.new(0, 2))

	new("UISizeConstraint", {
		MinSize = Vector2.new(0, 22),
		MaxSize = Vector2.new(10000, 22),
	}, row)

	local title = new("TextLabel", {
		Text = data.Display,
		Name = "CommandTitle",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		TextSize = 13,
		TextWrapped = false,
		TextScaled = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = data.Editable and UDim2.fromScale(0.82, 0.72) or UDim2.fromScale(0.93, 0.72),
		Position = UDim2.fromScale(0.033, 0.14),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, row)

	local editButton = nil
	if data.Editable then
		editButton = new("ImageButton", {
			Image = "rbxassetid://118932265176548",
			Name = "EditCommand",
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.94, 0.48),
			Size = UDim2.fromScale(0.052, 0.62),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BorderColor3 = Color3.fromRGB(0, 0, 0),
			ZIndex = 6,
		}, row)
		aspect(editButton)
	end

	Runtime.CommandRows[#Runtime.CommandRows + 1] = {
		Frame = row,
		Title = title,
		EditButton = editButton,
		Data = data,
		Category = data.Category or "Commands",
		Search = table.concat(data.Aliases, " ") .. " " .. data.Display .. " " .. (data.Undo or "") .. " " .. (data.Description or ""),
	}

	return row
end

local function buildCommandScroll(mainFrame)
	local scroll = new("ScrollingFrame", {
		Name = "ScrollingFrame",
		BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		ScrollBarThickness = 3,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarImageTransparency = 0.25,
		Active = true,
		Size = UDim2.fromScale(0.9809, 0.7733),
		Position = UDim2.fromScale(0, 0.0899),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ScrollBarImageColor3 = Color3.fromRGB(0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, mainFrame)

	safeScrollImages(scroll)

	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, scroll)

	new("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
	}, scroll)

	configureTightScrollingFrame(scroll)

	table.clear(Runtime.CommandRows)
	table.clear(Runtime.CategoryRows)

	local categories = {}
	local categoryOrder = {}

	for _, data in ipairs(CommandData) do
		local categoryName = data.Category or "Commands"
		if not categories[categoryName] then
			categories[categoryName] = {}
			categoryOrder[#categoryOrder + 1] = categoryName
		end
		categories[categoryName][#categories[categoryName] + 1] = data
	end

	local order = 1
	for _, categoryName in ipairs(categoryOrder) do
		local list = categories[categoryName]
		if list and #list > 0 then
			buildCategoryTitle(scroll, categoryName, order)
			order += 1

			for _, data in ipairs(list) do
				buildCommandRow(scroll, data, order)
				order += 1
			end
		end
	end

	return scroll
end

local function buildInput(mainContainer)
	local frame = new("Frame", {
		Name = "CommandInputFrame",
		BorderSizePixel = 0,
		BackgroundTransparency = 0.97,
		Size = UDim2.fromScale(0.9337, 0.082),
		Position = UDim2.fromScale(0.0303, 0.8899),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, mainContainer)

	stroke(frame, 1.5, 0.9)
	corner(frame, UDim.new(0, 2))

	new("TextBox", {
		PlaceholderText = "Enter a command...",
		Name = "CommandInput",
		Text = "",
		ClearTextOnFocus = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 5,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		Size = UDim2.fromScale(0.9582, -0.558),
		Position = UDim2.fromScale(0.0419, 0.75),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		TextColor3 = Color3.fromRGB(235, 235, 235),
		PlaceholderColor3 = Color3.fromRGB(157, 157, 157),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, frame)

	return frame
end

local function buildHint(parent)
	local hint = new("Frame", {
		Name = "HintFrame",
		BorderSizePixel = 0,
		Visible = false,
		AnchorPoint = HintFollow.AnchorPoint,
		Size = UDim2.fromOffset(185, 92),
		Position = UDim2.fromOffset(0, 0),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(28, 30, 36),
		ZIndex = 200,
		ClipsDescendants = false,
		Active = false,
		Selectable = false,
	}, parent)

	stroke(hint, 1, 0.9)
	corner(hint, UDim.new(0, 2))

	new("UISizeConstraint", {
		MinSize = Vector2.new(170, 84),
		MaxSize = Vector2.new(205, 104),
	}, hint)

	new("Frame", {
		Name = "Top",
		BorderSizePixel = 0,
		BackgroundTransparency = 0.97,
		Size = UDim2.fromScale(1, 0.225),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ZIndex = 201,
	}, hint)

	new("TextLabel", {
		Text = "fullbright / fb",
		Name = "Title",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 202,
		TextSize = 13,
		TextWrapped = false,
		TextScaled = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromScale(0.90, 0.145),
		Position = UDim2.fromScale(0.04, 0.065),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, hint)

	new("TextLabel", {
		Text = "Command description goes here",
		Name = "Description",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 202,
		TextSize = 12,
		TextWrapped = true,
		TextScaled = false,
		Position = UDim2.fromScale(0.04, 0.285),
		Size = UDim2.fromScale(0.91, 0.405),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextYAlignment = Enum.TextYAlignment.Top,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(217, 217, 217),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, hint)

	new("Frame", {
		Name = "Bottom",
		BorderSizePixel = 0,
		BackgroundTransparency = 0.97,
		Size = UDim2.fromScale(1, 0.225),
		Position = UDim2.fromScale(0, 0.775),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 201,
	}, hint)

	new("TextLabel", {
		Text = "unfullbright / unfb",
		Name = "Title2",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 202,
		TextSize = 13,
		TextWrapped = false,
		TextScaled = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromScale(0.90, 0.145),
		Position = UDim2.fromScale(0.04, 0.825),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, hint)

	return hint
end


local function buildSettingsLabel(parent, text, width, isSlider)
	local sizeY = isSlider and -0.2856 or -0.5694
	local posX = isSlider and 0.0338 or 0.0367
	local posY = isSlider and 0.3953 or 0.7473

	return new("TextLabel", {
		Text = text,
		Name = "Title",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10001,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromScale(width or 0.6608, sizeY),
		Position = UDim2.fromScale(posX, posY),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, parent)
end

local function buildToggleModule(parent, titleText, order, refName)
	local module = new("Frame", {
		Name = "ModuleExample1",
		LayoutOrder = order,
		BackgroundTransparency = 0.97,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.919, 0.045),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, parent)

	stroke(module, 0.51, 0.9)
	aspectFromWidth(module, SettingsSizing.ToggleAspect)
	buildSettingsLabel(module, titleText, 0.6608, false)

	local button = new("TextButton", {
		Text = "",
		Name = "ToggleButton",
		TextSize = 14,
		BackgroundTransparency = 0.97,
		ZIndex = 10002,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Position = UDim2.fromScale(0.8349, 0.164),
		Size = UDim2.fromScale(0.2389, 0.702),
		FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json"),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ClipsDescendants = true,
	}, module)

	stroke(button, 0.51, 0.9)
	aspectFromHeight(button, 2)

	local moving = new("Frame", {
		Name = "Moving",
		ZIndex = 10003,
		BorderSizePixel = 0,
		Active = false,
		Selectable = false,
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(170, 57, 57),
	}, button)

	stroke(moving, 0.51, 0.9)
	aspectFromHeight(moving, 1)

	Runtime.Refs[refName .. "Module"] = module
	Runtime.Refs[refName .. "ToggleButton"] = button
	Runtime.Refs[refName .. "Moving"] = moving

	return module
end

local function buildBindModule(parent)
	local module = new("Frame", {
		Name = "ModuleExample5",
		LayoutOrder = 2,
		BackgroundTransparency = 0.97,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.919, 0.045),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, parent)

	stroke(module, 0.51, 0.9)
	aspectFromWidth(module, SettingsSizing.BindAspect)
	buildSettingsLabel(module, "Keybind", 0.6608, false)

	local button = new("TextButton", {
		Text = "",
		Name = "BindButton",
		TextSize = 14,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Position = UDim2.fromScale(0.8389, 0.18),
		Size = UDim2.fromScale(0.1437, 0.6522),
		FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json"),
		TextColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(28, 37, 45),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 10002,
	}, module)

	stroke(button, 0.51, 0.9)
	aspectFromHeight(button, 2.2)

	local keyLabel = new("TextLabel", {
		Text = "Bind...",
		Name = "BindedKey",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10003,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		Size = UDim2.fromScale(0.7762, -0.6183),
		Position = UDim2.fromScale(0.1, 0.7839),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, button)

	Runtime.Refs.FullbrightBindButton = button
	Runtime.Refs.FullbrightBindedKey = keyLabel
	return module
end

local function buildSliderModule(parent)
	local module = new("Frame", {
		Name = "ModuleExample3",
		LayoutOrder = 3,
		BackgroundTransparency = 0.97,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.919, 0.0846),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, parent)

	stroke(module, 0.51, 0.9)
	aspectFromWidth(module, SettingsSizing.SliderAspect)
	buildSettingsLabel(module, "Brightness", 0.6605, true)

	local slider = new("Frame", {
		Name = "SliderBackground",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.9298, 0.0626),
		Position = UDim2.fromScale(0.041, 0.7219),
		BackgroundColor3 = Color3.fromRGB(28, 37, 45),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		Active = true,
	}, module)

	stroke(slider, 0.51, 0.9)
	corner(slider, UDim.new(1, 0))
	aspectFromWidth(slider, SettingsSizing.SliderBarAspect)

	local moving = new("TextButton", {
		Text = "",
		Name = "Moving",
		TextSize = 14,
		ZIndex = 10003,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromScale(0.0679, 4.9096),
		FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json"),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(170, 57, 57),
	}, slider)

	stroke(moving, 0.51, 0.9)
	corner(moving, UDim.new(1, 0))
	aspect(moving)

	local inputBack = new("Frame", {
		Name = "InputBackground",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.1439, 0.6814),
		Position = UDim2.fromScale(0.8389, 0.0799),
		BackgroundColor3 = Color3.fromRGB(28, 37, 45),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, module)

	stroke(inputBack, 0.51, 0.9)
	aspect(inputBack, 2.0999)

	local input = new("TextBox", {
		PlaceholderText = "100",
		Name = "InputTextBox",
		Text = "",
		ClearTextOnFocus = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10003,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		Size = UDim2.fromScale(0.9582, -0.558),
		Position = UDim2.fromScale(0.1, 0.75),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium),
		TextXAlignment = Enum.TextXAlignment.Left,
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		PlaceholderColor3 = Color3.fromRGB(157, 157, 157),
		TextColor3 = Color3.fromRGB(235, 235, 235),
	}, inputBack)

	Runtime.Refs.FullbrightSliderBackground = slider
	Runtime.Refs.FullbrightSliderMoving = moving
	Runtime.Refs.FullbrightInputTextBox = input
	return module
end


local function buildDropdownModule(parent, order)
	local module = new("Frame", {
		Name = "ModuleExample2",
		LayoutOrder = order,
		BackgroundTransparency = 0.97,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.919, 0.085),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 10020,
	}, parent)

	stroke(module, 0.51, 0.9)
	aspectFromWidth(module, 5.1999)
	buildSettingsLabel(module, "Override Features", 0.6605, true)

	local button = new("TextButton", {
		Text = "",
		Name = "DropdownButton",
		TextSize = 14,
		BackgroundTransparency = 0.97,
		ZIndex = 10022,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Position = UDim2.fromScale(0.0169, 0.5465),
		Size = UDim2.fromScale(0.9612, 0.3716),
		FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json"),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	}, module)

	stroke(button, 0.51, 0.9)
	aspectFromWidth(button, 13.5)

	local state = new("ImageLabel", {
		Image = "rbxassetid://138153991601855",
		Name = "State",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Rotation = 0,
		Size = UDim2.fromScale(0.0571, 0.8692),
		Position = UDim2.fromScale(0.9239, 0.109),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 10024,
	}, button)
	aspect(state)

	local label = new("TextLabel", {
		Text = "Pick override options.",
		Name = "ChoosenOption",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10023,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromScale(0.9033, -0.6183),
		Position = UDim2.fromScale(0.0206, 0.784),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, button)

	Runtime.Refs.FullbrightOverrideDropdownModule = module
	Runtime.Refs.FullbrightOverrideDropdownButton = button
	Runtime.Refs.FullbrightOverrideDropdownState = state
	Runtime.Refs.FullbrightOverrideDropdownLabel = label
	Runtime.Refs.FullbrightOverrideRows = {}

	return module
end

local function buildDropdownOptionRow(parent, option, order)
	local row = new("Frame", {
		Name = "ModuleExample1",
		LayoutOrder = order,
		Visible = false,
		BackgroundTransparency = 0.97,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ZIndex = 10030,
		Active = true,
	}, parent)

	stroke(row, 0.51, 0.9)
	aspectFromWidth(row, SettingsSizing.DropdownOptionAspect or SettingsSizing.ToggleAspect)
	corner(row, UDim.new(0, 2))

	local title = new("TextLabel", {
		Text = option.Text,
		Name = "Title",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10031,
		TextSize = 14,
		TextWrapped = true,
		TextScaled = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.fromScale(0.91, -0.5694),
		Position = UDim2.fromScale(0.0367, 0.7473),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, row)

	local click = new("TextButton", {
		Text = "",
		Name = "ClickButton",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		TextColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ZIndex = 10032,
	}, row)

	Runtime.Refs.FullbrightOverrideRows[option.Key] = {
		Frame = row,
		Title = title,
		Button = click,
		Option = option,
	}

	return row
end

local function buildFullbrightOverrideDropdown(parent, order)
	buildDropdownModule(parent, order)

	for index, option in ipairs(FULLBRIGHT_OVERRIDE_OPTIONS) do
		buildDropdownOptionRow(parent, option, order + index)
	end
end


local function buildSettingsBuilder(parent)
	local builder = new("Frame", {
		Name = "SettingsBuilder",
		BorderSizePixel = 0,
		ZIndex = 10000,
		Visible = false,
		Size = UDim2.fromScale(0.9993, 0.9974),
		Position = UDim2.fromScale(0, 1),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ClipsDescendants = true,
	}, parent)

	corner(builder, UDim.new(0, 5))
	mainGradient(builder)

	local scroll = new("ScrollingFrame", {
		Name = "ScrollingFrame",
		BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		ScrollBarThickness = 4,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarImageTransparency = 0,
		Active = true,
		Size = UDim2.fromScale(0.981, 0.91),
		Position = UDim2.fromScale(0, 0.09),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ScrollBarImageColor3 = Color3.fromRGB(193, 54, 54),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 10001,
	}, builder)

	safeScrollImages(scroll)

	new("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, scroll)

	new("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
	}, scroll)

	buildToggleModule(scroll, "Enabled", 1, "FullbrightEnabled")
	buildBindModule(scroll)
	buildSliderModule(scroll)
	buildToggleModule(scroll, "Force Day Time", 4, "FullbrightDay")
	buildFullbrightOverrideDropdown(scroll, 5)
	configureTightScrollingFrame(scroll)

	local backButton = new("ImageButton", {
		Image = "rbxassetid://91613428185416",
		Name = "BackButton",
		ZIndex = 10002,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.0645, 0.0589),
		Position = UDim2.fromScale(0.94725, 0.04345),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	}, builder)
	aspect(backButton)

	local title = new("TextLabel", {
		Text = 'Fullbright <font color="rgb(203, 57, 57)">Settings</font>',
		Name = "Title",
		TextSize = 14,
		BackgroundTransparency = 1,
		ZIndex = 10002,
		BorderSizePixel = 0,
		TextScaled = false,
		TextWrapped = false,
		RichText = true,
		Size = UDim2.fromScale(0.64, 0.058),
		Position = UDim2.fromScale(0.04, 0.014),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextYAlignment = Enum.TextYAlignment.Center,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(255, 255, 255),
	}, builder)

	Runtime.Refs.SettingsBuilder = builder
	Runtime.Refs.SettingsScroll = scroll
	Runtime.Refs.SettingsBackButton = backButton
	Runtime.Refs.SettingsTitle = title
	return builder
end


local function buildInformationBuilder(parent)
	local builder = new("ImageLabel", {
		Name = "InformationBuilder",
		Image = "rbxassetid://95827797495948",
		ZIndex = 5000,
		BackgroundTransparency = 1,
		ImageTransparency = 0.8899,
		Visible = false,
		AnchorPoint = Vector2.one * 0.5,
		Position = UDim2.fromScale(0.4999, 0.56),
		Size = UDim2.fromScale(0.259, 0.2292),
		SliceCenter = Rect.new(85, 85, 427, 427),
		ScaleType = Enum.ScaleType.Slice,
		BorderColor3 = Color3.fromRGB(27, 42, 53),
	}, parent)

	local informationContainer = new("Frame", {
		Name = "InformationContainer",
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.9694, 0.9513),
		Position = UDim2.fromScale(0.0153, 0.0226),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ClipsDescendants = true,
	}, builder)

	local mainContainer = new("Frame", {
		Name = "MainContainer",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.9993, 0.9974),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, informationContainer)

	corner(mainContainer, UDim.new(0, 5))
	mainGradient(mainContainer)

	local scroll = new("ScrollingFrame", {
		Name = "ContainerScrollingFrame",
		BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		ScrollBarThickness = 4,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarImageTransparency = 0,
		Active = true,
		Size = UDim2.fromScale(0.9623, 0.838),
		Position = UDim2.fromScale(0.0301, 0.1368),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ScrollBarImageColor3 = Color3.fromRGB(193, 54, 54),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5001,
	}, mainContainer)

	safeScrollImages(scroll)

	new("UIListLayout", {
		Padding = UDim.new(0, 7),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
	}, scroll)

	new("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 6),
	}, scroll)

	configureTightScrollingFrame(scroll)

	local backButton = new("ImageButton", {
		Image = "rbxassetid://91613428185416",
		Name = "BackButton",
		ZIndex = 5003,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.0645, 0.0589),
		Position = UDim2.fromScale(0.975, 0.0601),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	}, mainContainer)
	aspect(backButton)

	local pageTitle = new("TextLabel", {
		Text = "Title Goes Here",
		Name = "PageTitle",
		TextSize = 14,
		BackgroundTransparency = 1,
		ZIndex = 5002,
		BorderSizePixel = 0,
		TextScaled = false,
		TextWrapped = false,
		RichText = true,
		Size = UDim2.fromScale(0.6504, 0.0781),
		Position = UDim2.fromScale(0.0305, 0.032),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextYAlignment = Enum.TextYAlignment.Center,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(255, 255, 255),
	}, informationContainer)

	corner(informationContainer, UDim.new(0, 5))
	stroke(informationContainer, 1.5, 0.9)
	aspect(informationContainer, 1.8999)
	aspect(builder, 1.85)

	Runtime.Refs.InformationBuilder = builder
	Runtime.Refs.InformationContainer = informationContainer
	Runtime.Refs.InformationScroll = scroll
	Runtime.Refs.InformationBackButton = backButton
	Runtime.Refs.InformationPageTitle = pageTitle
	return builder
end

local function buildMain(parent)
	local main = new("ImageLabel", {
		Name = "Main",
		Image = "rbxassetid://95827797495948",
		ZIndex = 0,
		BackgroundTransparency = 1,
		ImageTransparency = 0.9,
		AnchorPoint = Vector2.new(1, 1),
		Position = getMainClosedPosition(nil),
		Size = getMainResponsiveSize(),
		SliceCenter = Rect.new(85, 85, 427, 427),
		ScaleType = Enum.ScaleType.Slice,
		BorderColor3 = Color3.fromRGB(27, 42, 53),
		ClipsDescendants = false,
	}, parent)

	new("UISizeConstraint", {
		MinSize = Vector2.new(255, 285),
		MaxSize = Vector2.new(300, 335),
	}, main)

	local container = new("Frame", {
		Name = "MainContainer",
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.9274, 0.9684),
		Position = UDim2.fromScale(0.042, 0.0325),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ClipsDescendants = false,
	}, main)

	local frame = new("Frame", {
		Name = "MainFrame",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.9955, 0.9974),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		ClipsDescendants = false,
	}, container)

	corner(frame, UDim.new(0, 5))
	mainGradient(frame)
	buildCommandScroll(frame)
	buildInput(container)

	new("TextLabel", {
		Text = "VERSION: 1.0.0",
		Name = "Version",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		TextSize = 13,
		TextWrapped = false,
		TextScaled = false,
		Size = UDim2.fromScale(0.3174, 0.045),
		Position = UDim2.fromScale(0.507, 0.027),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(217, 217, 217),
	}, container)

	new("TextLabel", {
		Text = 'CFrame <font color="rgb(203, 57, 57)">Zero</font>',
		Name = "Title",
		TextSize = 14,
		BackgroundTransparency = 1,
		ZIndex = 2,
		BorderSizePixel = 0,
		TextScaled = false,
		TextWrapped = false,
		RichText = true,
		Size = UDim2.fromScale(0.464, 0.0542),
		Position = UDim2.fromScale(0.0429, 0.0179),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextYAlignment = Enum.TextYAlignment.Center,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		TextColor3 = Color3.fromRGB(255, 255, 255),
	}, container)

	buildSettingsBuilder(container)
	buildHint(parent)
	corner(container, UDim.new(0, 5))
	stroke(container, 1.5, 0.9)
	aspect(container, 0.97)
	aspect(main, 0.97)

	return main
end

local backgroundDim = buildBackgroundDim(mainUi)
buildOnBoarding(backgroundDim)
buildMain(mainUi)
buildInformationBuilder(mainUi)
mainUi.Parent = getGuiParent()

local function firstGradient(instance)
	if not instance then
		return nil
	end

	return instance:FindFirstChildWhichIsA("UIGradient")
end

local function setTextVisible(label, visible)
	if label and label:IsA("TextLabel") then
		label.Visible = true
		label.TextTransparency = visible and 0 or 1
	end
end

local function setImageVisible(image, visible)
	if image and image:IsA("ImageLabel") then
		image.Visible = true
		image.ImageTransparency = visible and 0 or 1
	end
end

local function fadeText(label, duration, target)
	if not label then
		return
	end

	label.Visible = true
	playTween(label, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TextTransparency = target,
	})
end

local function fadeImage(image, duration, target)
	if not image then
		return
	end

	image.Visible = true
	playTween(image, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		ImageTransparency = target,
	})
end

local function fadeFrame(frame, duration, target)
	if not frame then
		return
	end

	frame.Visible = true
	playTween(frame, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = target,
	})
end

local function cacheRefs()
	local refs = Runtime.Refs

	refs.BackgroundDim = mainUi:FindFirstChild("BackgroundDim")
	refs.OnBoarding = refs.BackgroundDim and refs.BackgroundDim:FindFirstChild("OnBoarding") or mainUi:FindFirstChild("OnBoarding")
	refs.Main = mainUi:FindFirstChild("Main")
	refs.BoardContainer = path(refs.OnBoarding, "Container")
	refs.BoardMainFrame = path(refs.OnBoarding, "Container", "MainFrame")
	refs.BoardGradient = firstGradient(refs.BoardMainFrame)
	refs.BoardDivider = path(refs.OnBoarding, "Container", "MainFrame", "Divider")
	refs.BoardLoading = path(refs.OnBoarding, "Container", "Loading")
	refs.LoadingBar = path(refs.OnBoarding, "Container", "Loading", "LoadingBarBackground", "LoadingBar")
	refs.Avatar = path(refs.OnBoarding, "Container", "Avatar")
	refs.LoadingCircle = path(refs.OnBoarding, "Container", "LoadingCircle")
	refs.Creator = path(refs.OnBoarding, "Container", "Creator")
	refs.LoadingStatus = path(refs.OnBoarding, "Container", "LoadingStatus")
	refs.BoardTitle = path(refs.OnBoarding, "Container", "Title")
	refs.BoardVersion = path(refs.OnBoarding, "Container", "Version")
	refs.MainContainer = path(refs.Main, "MainContainer")
	refs.MainFrame = path(refs.Main, "MainContainer", "MainFrame")
	refs.CommandScroll = path(refs.Main, "MainContainer", "MainFrame", "ScrollingFrame")
	refs.CommandInput = path(refs.Main, "MainContainer", "CommandInputFrame", "CommandInput")
	refs.HintFrame = mainUi:FindFirstChild("HintFrame")
	refs.HintTitle = path(refs.HintFrame, "Title")
	refs.HintDescription = path(refs.HintFrame, "Description")
	refs.HintBottom = path(refs.HintFrame, "Bottom")
	refs.HintTitle2 = path(refs.HintFrame, "Title2")

	refs.InformationBuilder = mainUi:FindFirstChild("InformationBuilder")
	refs.InformationContainer = path(refs.InformationBuilder, "InformationContainer")
	refs.InformationScroll = path(refs.InformationBuilder, "InformationContainer", "MainContainer", "ContainerScrollingFrame")
	refs.InformationBackButton = path(refs.InformationBuilder, "InformationContainer", "MainContainer", "BackButton")
	refs.InformationPageTitle = path(refs.InformationBuilder, "InformationContainer", "PageTitle")

	refs.SettingsBuilder = path(refs.Main, "MainContainer", "SettingsBuilder")
	refs.SettingsScroll = path(refs.SettingsBuilder, "ScrollingFrame")
	refs.SettingsBackButton = path(refs.SettingsBuilder, "BackButton")
	refs.SettingsTitle = path(refs.SettingsBuilder, "Title")
	refs.FullbrightEnabledMoving = path(refs.SettingsScroll, "ModuleExample1", "ToggleButton", "Moving")
	refs.FullbrightEnabledToggleButton = path(refs.SettingsScroll, "ModuleExample1", "ToggleButton")
	refs.FullbrightBindButton = path(refs.SettingsScroll, "ModuleExample5", "BindButton")
	refs.FullbrightBindedKey = path(refs.SettingsScroll, "ModuleExample5", "BindButton", "BindedKey")
	refs.FullbrightSliderBackground = path(refs.SettingsScroll, "ModuleExample3", "SliderBackground")
	refs.FullbrightSliderMoving = path(refs.SettingsScroll, "ModuleExample3", "SliderBackground", "Moving")
	refs.FullbrightInputTextBox = path(refs.SettingsScroll, "ModuleExample3", "InputBackground", "InputTextBox")

	if refs.SettingsScroll then
		local toggleModules = {}
		for _, child in ipairs(refs.SettingsScroll:GetChildren()) do
			if child.Name == "ModuleExample1" then
				toggleModules[#toggleModules + 1] = child
			end
		end

		table.sort(toggleModules, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)

		local dayModule = toggleModules[2]
		if dayModule then
			refs.FullbrightDayToggleButton = path(dayModule, "ToggleButton")
			refs.FullbrightDayMoving = path(dayModule, "ToggleButton", "Moving")
		end
	end
end

local function fixCriticalLayout()
	local refs = Runtime.Refs

	if refs.Main then
		refs.Main.Visible = false
		applyMainResponsiveLayout(refs.Main)
		refs.Main.Position = getMainClosedPosition(refs.Main)
		refs.Main.ClipsDescendants = false
	end

	if refs.MainContainer then
		refs.MainContainer.ClipsDescendants = false
	end

	if refs.CommandScroll then
		refs.CommandScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		configureTightScrollingFrame(refs.CommandScroll)
		updateScrollableCanvas(refs.CommandScroll)
	end

	if refs.SettingsScroll then
		refs.SettingsScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		configureTightScrollingFrame(refs.SettingsScroll)
		updateScrollableCanvas(refs.SettingsScroll)
	end

	if refs.CommandInput then
		refs.CommandInput.Text = ""
		refs.CommandInput.ClearTextOnFocus = false
	end

	if refs.HintFrame then
		refs.HintFrame.Visible = false
		refs.HintFrame.AnchorPoint = HintFollow.AnchorPoint
		refs.HintFrame.Position = UDim2.fromOffset(0, 0)
		refs.HintFrame.ClipsDescendants = false
		refs.HintFrame.ZIndex = 200
	end

	if refs.LoadingBar then
		refs.LoadingBar.Size = UDim2.fromScale(0, 1)
	end

	if refs.SettingsBuilder then
		refs.SettingsBuilder.Visible = false
		refs.SettingsBuilder.Position = UDim2.fromScale(0, 1)
	end

	if refs.InformationBuilder then
		refs.InformationBuilder.Visible = false
		refs.InformationBuilder.Position = UDim2.fromScale(0.4999, 0.56)
	end

	if refs.InformationScroll then
		refs.InformationScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		configureTightScrollingFrame(refs.InformationScroll)
		updateScrollableCanvas(refs.InformationScroll)
	end
end

local FULLBRIGHT_LIGHTING_PROPERTIES = {
	"Ambient",
	"Brightness",
	"ClockTime",
	"ColorShift_Bottom",
	"ColorShift_Top",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"ExposureCompensation",
	"FogColor",
	"FogEnd",
	"FogStart",
	"GlobalShadows",
	"OutdoorAmbient",
	"ShadowSoftness",
}

local FULLBRIGHT_LIGHTING_GROUPS = {
	Ambient = { "Ambient" },
	OutdoorAmbient = { "OutdoorAmbient" },
	Brightness = { "Brightness" },
	ExposureCompensation = { "ExposureCompensation" },
	Fog = { "FogColor", "FogStart", "FogEnd" },
	Shadows = { "GlobalShadows", "ShadowSoftness" },
	ColorShifts = { "ColorShift_Bottom", "ColorShift_Top" },
	Environment = { "EnvironmentDiffuseScale", "EnvironmentSpecularScale" },
}

local function getInstanceProperty(instance, propertyName)
	local ok, value = pcall(function()
		return instance[propertyName]
	end)

	if ok then
		return value, true
	end

	return nil, false
end

local function saveLighting()
	if Runtime.OriginalLighting then
		return
	end

	local data = {}
	for _, propertyName in ipairs(FULLBRIGHT_LIGHTING_PROPERTIES) do
		local value, ok = getInstanceProperty(Lighting, propertyName)
		if ok then
			data[propertyName] = value
		end
	end

	Runtime.OriginalLighting = data
	Runtime.FullbrightObjectStates = Runtime.FullbrightObjectStates or {}
end

local function rememberObjectState(object, properties)
	Runtime.FullbrightObjectStates = Runtime.FullbrightObjectStates or {}
	if Runtime.FullbrightObjectStates[object] then
		return
	end

	local state = {}
	for _, propertyName in ipairs(properties) do
		local value, ok = getInstanceProperty(object, propertyName)
		if ok then
			state[propertyName] = value
		end
	end

	Runtime.FullbrightObjectStates[object] = state
end


local POST_EFFECT_CLASSES = {
	BloomEffect = true,
	BlurEffect = true,
	ColorCorrectionEffect = true,
	DepthOfFieldEffect = true,
	SunRaysEffect = true,
}

local function isPostEffect(object)
	local ok, result = pcall(function()
		return object:IsA("PostEffect")
	end)

	if ok and result then
		return true
	end

	return POST_EFFECT_CLASSES[object.ClassName] == true
end

local function isAtmosphere(object)
	local ok, result = pcall(function()
		return object:IsA("Atmosphere")
	end)

	return ok and result
end

local function restoreLightingProperties(properties)
	local data = Runtime.OriginalLighting
	if not data then
		return
	end

	for _, propertyName in ipairs(properties or {}) do
		local savedValue = data[propertyName]
		if savedValue ~= nil then
			setInstanceProperty(Lighting, propertyName, savedValue)
		end
	end
end

local function restoreFullbrightObjectsWhere(predicate)
	for object, state in pairs(Runtime.FullbrightObjectStates or {}) do
		if typeof(object) == "Instance" and object.Parent and type(state) == "table" and predicate(object) then
			for propertyName, value in pairs(state) do
				setInstanceProperty(object, propertyName, value)
			end

			Runtime.FullbrightObjectStates[object] = nil
		end
	end
end

local function restoreFullbrightOverrideGroup(optionKey)
	if optionKey == "PostEffects" then
		restoreFullbrightObjectsWhere(isPostEffect)
		return
	end

	if optionKey == "Atmosphere" then
		restoreFullbrightObjectsWhere(isAtmosphere)
		return
	end

	restoreLightingProperties(FULLBRIGHT_LIGHTING_GROUPS[optionKey])
end

local function overrideFullbrightObjects(overrides)
	overrides = overrides or getFullbrightOverrideOptions()

	for _, object in ipairs(Lighting:GetDescendants()) do
		if isPostEffect(object) and overrides.PostEffects ~= false then
			rememberObjectState(object, { "Enabled" })
			setInstanceProperty(object, "Enabled", false)
		elseif isAtmosphere(object) and overrides.Atmosphere ~= false then
			rememberObjectState(object, { "Density", "Offset", "Color", "Decay", "Glare", "Haze" })
			setInstanceProperty(object, "Density", 0)
			setInstanceProperty(object, "Offset", 0)
			setInstanceProperty(object, "Glare", 0)
			setInstanceProperty(object, "Haze", 0)
			setInstanceProperty(object, "Color", Color3.fromRGB(255, 255, 255))
			setInstanceProperty(object, "Decay", Color3.fromRGB(255, 255, 255))
		end
	end
end

local function getFullbrightAmount()
	return clampNumber(getFullbrightSettings().Brightness, 0, 100)
end

local function applyFullbrightLighting()
	local settings = getFullbrightSettings()
	local overrides = getFullbrightOverrideOptions()
	local amount = getFullbrightAmount()
	local alpha = amount / 100
	local lightValue = math.clamp(math.floor(50 + (205 * alpha)), 0, 255)
	local fullbrightColor = Color3.fromRGB(lightValue, lightValue, lightValue)

	saveLighting()
	Runtime.FullbrightEnabled = true

	if overrides.Ambient ~= false then
		setInstanceProperty(Lighting, "Ambient", fullbrightColor)
	end

	if overrides.OutdoorAmbient ~= false then
		setInstanceProperty(Lighting, "OutdoorAmbient", fullbrightColor)
	end

	if overrides.Brightness ~= false then
		setInstanceProperty(Lighting, "Brightness", 1 + (alpha * 8))
	end

	if settings.ForceDay then
		setInstanceProperty(Lighting, "ClockTime", 15)
	elseif Runtime.OriginalLighting and Runtime.OriginalLighting.ClockTime then
		setInstanceProperty(Lighting, "ClockTime", Runtime.OriginalLighting.ClockTime)
	end

	if overrides.ColorShifts ~= false then
		setInstanceProperty(Lighting, "ColorShift_Bottom", Color3.fromRGB(0, 0, 0))
		setInstanceProperty(Lighting, "ColorShift_Top", Color3.fromRGB(0, 0, 0))
	end

	if overrides.Environment ~= false then
		setInstanceProperty(Lighting, "EnvironmentDiffuseScale", 1)
		setInstanceProperty(Lighting, "EnvironmentSpecularScale", 0)
	end

	if overrides.ExposureCompensation ~= false then
		setInstanceProperty(Lighting, "ExposureCompensation", alpha * 2)
	end

	if overrides.Fog ~= false then
		setInstanceProperty(Lighting, "FogColor", Color3.fromRGB(255, 255, 255))
		setInstanceProperty(Lighting, "FogStart", 0)
		setInstanceProperty(Lighting, "FogEnd", 1000000)
	end

	if overrides.Shadows ~= false then
		setInstanceProperty(Lighting, "GlobalShadows", false)
		setInstanceProperty(Lighting, "ShadowSoftness", 0)
	end

	overrideFullbrightObjects(overrides)
end

applyFullbrightState = function()
	if getFullbrightSettings().Enabled then
		applyFullbrightLighting()
	else
		restoreLighting()
	end
end

local function setFullbrightEnabled(enabled)
	getFullbrightSettings().Enabled = enabled == true
	commitSettings(true)
end

local function setFullbrightBrightness(value)
	getFullbrightSettings().Brightness = clampNumber(value, 0, 100)
	commitSettings(true)
end

local function setFullbrightForceDay(enabled)
	getFullbrightSettings().ForceDay = enabled == true
	commitSettings(true)
end

local function setFullbrightBind(keyName)
	getFullbrightSettings().BindKey = type(keyName) == "string" and keyName or ""
	commitSettings(false)
end

local function setFullbrightOverrideOption(optionKey, enabled)
	local options = getFullbrightOverrideOptions()
	if type(options[optionKey]) ~= "boolean" then
		return
	end

	options[optionKey] = enabled == true

	if not options[optionKey] and getFullbrightSettings().Enabled then
		restoreFullbrightOverrideGroup(optionKey)
	end

	commitSettings(true)
end

local function toggleFullbrightOverrideOption(optionKey)
	local options = getFullbrightOverrideOptions()
	if type(options[optionKey]) ~= "boolean" then
		return
	end

	setFullbrightOverrideOption(optionKey, not options[optionKey])
end

local function toggleFullbright()
	setFullbrightEnabled(not getFullbrightSettings().Enabled)
end

local function enableFullbright()
	setFullbrightEnabled(true)
end

local function disableFullbright()
	setFullbrightEnabled(false)
end

local function setClientShadows(enabled)
	setInstanceProperty(Lighting, "GlobalShadows", enabled == true)

	if enabled then
		setInstanceProperty(Lighting, "ShadowSoftness", Runtime.DefaultShadowSoftness or 0.2)
	else
		setInstanceProperty(Lighting, "ShadowSoftness", 0)
	end
end

local function disableShadows()
	setClientShadows(false)
end

local function enableShadows()
	setClientShadows(true)
end

local function extractCommandArgs(text)
	local raw = tostring(text or "")
	raw = raw:gsub("^%s+", "")
	raw = raw:gsub("%s+$", "")
	local command, args = raw:match("^(%S+)%s*(.*)$")
	return string.lower(command or ""), args or ""
end

local function setClientTimeFromCommand(text)
	local _, args = extractCommandArgs(text)
	local value = tonumber(args:match("%-?%d+%.?%d*"))
	if not value then
		return
	end

	setInstanceProperty(Lighting, "ClockTime", math.clamp(value, 0, 24))
end

local function resetClientTime()
	setInstanceProperty(Lighting, "ClockTime", Runtime.DefaultClockTime or 12)
end

local function sitOnce()
	local character = LocalPlayer.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	humanoid.Sit = true
	pcall(function()
		humanoid:ChangeState(Enum.HumanoidStateType.Seated)
	end)
end


local function valueToString(value)
	local valueType = typeof(value)

	if valueType == "Color3" then
		return string.format("%d, %d, %d", math.floor(value.R * 255 + 0.5), math.floor(value.G * 255 + 0.5), math.floor(value.B * 255 + 0.5))
	end

	if valueType == "Vector3" then
		return string.format("%.2f, %.2f, %.2f", value.X, value.Y, value.Z)
	end

	if valueType == "EnumItem" then
		return tostring(value):gsub("^Enum%.[%w_]+%.", "")
	end

	if type(value) == "number" then
		if math.abs(value - math.floor(value + 0.5)) < 0.0001 then
			return tostring(math.floor(value + 0.5))
		end
		return string.format("%.3f", value):gsub("0+$", ""):gsub("%.$", "")
	end

	return tostring(value)
end

local function tryRead(instance, propertyName)
	if not instance then
		return nil, false
	end

	local ok, value = pcall(function()
		return instance[propertyName]
	end)

	return value, ok
end

local function addDefaultRow(rows, label, instance, propertyName)
	local value, ok = tryRead(instance, propertyName)
	if ok then
		rows[#rows + 1] = string.format("Default %s: \"%s\"", label, valueToString(value))
	end
end

local function addDefaultValueRow(rows, label, value)
	rows[#rows + 1] = string.format("Default %s: \"%s\"", label, valueToString(value))
end

local function addSectionRow(rows, text)
	rows[#rows + 1] = string.format('<font color="rgb(203, 57, 57)">%s</font>', text)
end

local function findFirstLightingChild(className)
	for _, child in ipairs(Lighting:GetChildren()) do
		if child.ClassName == className then
			return child
		end
	end
	return nil
end

local function getDefaultHumanoid()
	local character = LocalPlayer.Character
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			return humanoid
		end
	end
	return nil
end

local function collectDefaultRows()
	local rows = {}
	local camera = Workspace.CurrentCamera
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local humanoid = getDefaultHumanoid()
	local atmosphere = findFirstLightingChild("Atmosphere")

	addSectionRow(rows, "WORLD")
	addDefaultRow(rows, "Workspace Gravity", Workspace, "Gravity")
	addDefaultRow(rows, "Workspace Fallen Parts Destroy Height", Workspace, "FallenPartsDestroyHeight")
	addDefaultRow(rows, "Workspace Streaming Enabled", Workspace, "StreamingEnabled")
	addDefaultRow(rows, "Workspace Signal Behavior", Workspace, "SignalBehavior")
	addDefaultRow(rows, "Workspace Physics Stepping Method", Workspace, "PhysicsSteppingMethod")

	addSectionRow(rows, "LIGHTING")
	for _, propertyName in ipairs({
		"ClockTime",
		"TimeOfDay",
		"Brightness",
		"ExposureCompensation",
		"Ambient",
		"OutdoorAmbient",
		"GlobalShadows",
		"ShadowSoftness",
		"FogStart",
		"FogEnd",
		"FogColor",
		"ColorShift_Top",
		"ColorShift_Bottom",
		"EnvironmentDiffuseScale",
		"EnvironmentSpecularScale",
		"GeographicLatitude",
	}) do
		addDefaultRow(rows, "Lighting " .. propertyName, Lighting, propertyName)
	end

	if atmosphere then
		addSectionRow(rows, "ATMOSPHERE")
		for _, propertyName in ipairs({ "Density", "Offset", "Color", "Decay", "Glare", "Haze" }) do
			addDefaultRow(rows, "Atmosphere " .. propertyName, atmosphere, propertyName)
		end
	end

	addSectionRow(rows, "TERRAIN")
	for _, propertyName in ipairs({
		"WaterColor",
		"WaterReflectance",
		"WaterTransparency",
		"WaterWaveSize",
		"WaterWaveSpeed",
	}) do
		addDefaultRow(rows, "Terrain " .. propertyName, terrain, propertyName)
	end

	addSectionRow(rows, "CAMERA")
	addDefaultRow(rows, "Camera Field Of View", camera, "FieldOfView")
	addDefaultRow(rows, "Camera Max Zoom Distance", LocalPlayer, "CameraMaxZoomDistance")
	addDefaultRow(rows, "Camera Min Zoom Distance", LocalPlayer, "CameraMinZoomDistance")
	addDefaultRow(rows, "Camera Mode", LocalPlayer, "CameraMode")

	addSectionRow(rows, "CHARACTER")
	addDefaultRow(rows, "Character Walkspeed", humanoid, "WalkSpeed")
	addDefaultRow(rows, "Character Jump Power", humanoid, "JumpPower")
	addDefaultRow(rows, "Character Jump Height", humanoid, "JumpHeight")
	addDefaultRow(rows, "Character Uses Jump Power", humanoid, "UseJumpPower")
	addDefaultRow(rows, "Character Hip Height", humanoid, "HipHeight")
	addDefaultRow(rows, "Character Auto Rotate", humanoid, "AutoRotate")
	addDefaultRow(rows, "Character Max Health", humanoid, "MaxHealth")

	if not humanoid then
		local fallbackWalkSpeed = select(1, tryRead(StarterPlayer, "CharacterWalkSpeed"))
		local fallbackJumpPower = select(1, tryRead(StarterPlayer, "CharacterJumpPower"))
		local fallbackJumpHeight = select(1, tryRead(StarterPlayer, "CharacterJumpHeight"))
		local fallbackUseJumpPower = select(1, tryRead(StarterPlayer, "CharacterUseJumpPower"))
		addDefaultValueRow(rows, "Character Walkspeed", fallbackWalkSpeed or 16)
		addDefaultValueRow(rows, "Character Jump Power", fallbackJumpPower or 50)
		addDefaultValueRow(rows, "Character Jump Height", fallbackJumpHeight or 7.2)
		addDefaultValueRow(rows, "Character Uses Jump Power", fallbackUseJumpPower ~= false)
	end

	addDefaultRow(rows, "StarterPlayer Walkspeed", StarterPlayer, "CharacterWalkSpeed")
	addDefaultRow(rows, "StarterPlayer Jump Power", StarterPlayer, "CharacterJumpPower")
	addDefaultRow(rows, "StarterPlayer Jump Height", StarterPlayer, "CharacterJumpHeight")
	addDefaultRow(rows, "StarterPlayer Use Jump Power", StarterPlayer, "CharacterUseJumpPower")
	addDefaultRow(rows, "StarterPlayer Camera Max Zoom", StarterPlayer, "CameraMaxZoomDistance")
	addDefaultRow(rows, "StarterPlayer Camera Min Zoom", StarterPlayer, "CameraMinZoomDistance")
	addDefaultRow(rows, "StarterPlayer Camera Mode", StarterPlayer, "CameraMode")
	addDefaultRow(rows, "StarterPlayer Dev Computer Camera Mode", StarterPlayer, "DevComputerCameraMode")
	addDefaultRow(rows, "StarterPlayer Dev Touch Camera Mode", StarterPlayer, "DevTouchCameraMode")
	addDefaultRow(rows, "StarterPlayer Dev Computer Movement Mode", StarterPlayer, "DevComputerMovementMode")
	addDefaultRow(rows, "StarterPlayer Dev Touch Movement Mode", StarterPlayer, "DevTouchMovementMode")

	addSectionRow(rows, "SOUND")
	addDefaultRow(rows, "SoundService Ambient Reverb", SoundService, "AmbientReverb")
	addDefaultRow(rows, "SoundService Distance Factor", SoundService, "DistanceFactor")
	addDefaultRow(rows, "SoundService Doppler Scale", SoundService, "DopplerScale")
	addDefaultRow(rows, "SoundService Rolloff Scale", SoundService, "RolloffScale")

	return rows
end

local function clearInformationRows()
	local scroll = Runtime.Refs.InformationScroll
	if not scroll then
		return
	end

	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
end

local function addInformationTitleRow(text, order)
	local scroll = Runtime.Refs.InformationScroll
	if not scroll then
		return
	end

	local isSection = tostring(text):find("<font", 1, true) ~= nil
	local row = new("TextLabel", {
		Text = tostring(text or ""),
		Name = "Title",
		LayoutOrder = order,
		TextSize = isSection and 13 or 12,
		BackgroundTransparency = 1,
		ZIndex = 5002,
		BorderSizePixel = 0,
		TextScaled = false,
		TextWrapped = true,
		RichText = true,
		Size = UDim2.new(1, -12, 0, isSection and 24 or 34),
		FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
		TextYAlignment = Enum.TextYAlignment.Center,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = isSection and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(217, 217, 217),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
	}, scroll)

	return row
end

local function populateInformationPage(pageTitle, rows)
	local refs = Runtime.Refs
	if refs.InformationPageTitle then
		refs.InformationPageTitle.Text = tostring(pageTitle or "Information")
	end

	clearInformationRows()

	for index, rowText in ipairs(rows or {}) do
		addInformationTitleRow(rowText, index)
	end

	updateScrollableCanvas(refs.InformationScroll)
	task.defer(function()
		updateScrollableCanvas(refs.InformationScroll)
	end)
end

local function openInformationPage(pageTitle, rows)
	local refs = Runtime.Refs
	if not refs.InformationBuilder then
		return
	end

	Runtime.HintVisible = false
	Runtime.HintTarget = nil
	if refs.HintFrame then
		refs.HintFrame.Visible = false
	end

	Runtime.InformationOpen = true
	populateInformationPage(pageTitle, rows)

	if refs.InformationScroll then
		refs.InformationScroll.CanvasPosition = Vector2.new(0, 0)
	end

	refs.InformationBuilder.Visible = true
	refs.InformationBuilder.Position = UDim2.fromScale(0.4999, 0.545)
	refs.InformationBuilder.Size = UDim2.fromScale(0.246, 0.218)

	playTween(refs.InformationBuilder, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.4999, 0.5),
		Size = UDim2.fromScale(0.259, 0.2292),
	})
end

local function closeInformationPage()
	local refs = Runtime.Refs
	if not refs.InformationBuilder then
		return
	end

	Runtime.InformationOpen = false

	local tween = playTween(refs.InformationBuilder, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(0.4999, 0.545),
		Size = UDim2.fromScale(0.246, 0.218),
	})

	task.spawn(function()
		waitTween(tween)
		if Runtime.Alive and refs.InformationBuilder and not Runtime.InformationOpen then
			refs.InformationBuilder.Visible = false
			refs.InformationBuilder.Position = UDim2.fromScale(0.4999, 0.56)
			refs.InformationBuilder.Size = UDim2.fromScale(0.259, 0.2292)
		end
	end)
end

local function showWorldDefaults()
	if type(Runtime.DefaultRows) ~= "table" then
		Runtime.DefaultRows = collectDefaultRows()
	end

	openInformationPage("World Defaults", Runtime.DefaultRows)
end


-- ============================================================
-- opadmin cmd_library.add commands (verbatim)
-- ============================================================

-- c1: movement

cmd_library.add({'speed', 'walkspeed', 'ws'}, 'sets your walkspeed to [speed]', {
	{'speed', 'number'},
	{'bypass_mode', 'boolean'}
}, function(vstorage, speed, bypass)
	speed = speed or stuff.default_ws
	notify('walkspeed', `walkspeed set to {speed}`, 1)

	if bypass then
		local humanoid = stuff.owner_char.Humanoid
		hook_lib.create_hook('walkspeed_bypass', hook_lib.presets.property_spoof(humanoid, {WalkSpeed = humanoid.WalkSpeed}))
	end

	stuff.rawrbxset(stuff.owner_char.Humanoid, 'WalkSpeed', speed)
end)

cmd_library.add({'jumppower', 'jp'}, 'sets your jumppower to [power]', {
	{'power', 'number'},
	{'bypass_mode', 'boolean'}
}, function(vstorage, power, bypass)
	power = power or stuff.default_jp
	notify('jumppower', `jumppower set to {power}`, 1)

	local humanoid = stuff.owner_char.Humanoid

	if bypass then
		hook_lib.create_hook('jumppower_bypass', hook_lib.presets.property_spoof(humanoid, {
			JumpPower = humanoid.UseJumpPower and humanoid.JumpPower or 50,
			JumpHeight = not humanoid.UseJumpPower and humanoid.JumpHeight or 7.2,
			UseJumpPower = true
		}))
	end

	stuff.rawrbxset(humanoid, 'UseJumpPower', true)
	stuff.rawrbxset(humanoid, 'JumpPower', power)
end)

cmd_library.add({'loopjumppower', 'loopjp'}, 'sets your jumppower to [power] in a loop', {
	{'power', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, power, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unloopjp')
		return
	end

	power = power or stuff.default_jp
	notify('loopjumppower', `looping jumppower set to {power}`, 1)

	vstorage.enabled = true
	vstorage.old_power = stuff.rawrbxget(stuff.owner_char.Humanoid, 'JumpPower')

	if bypass then
		local humanoid = stuff.owner_char.Humanoid
		hook_lib.create_hook('loopjp_bypass', hook_lib.presets.property_spoof(humanoid, {
			JumpPower = humanoid.UseJumpPower and humanoid.JumpPower or 50,
			JumpHeight = not humanoid.UseJumpPower and humanoid.JumpHeight or 7.2,
			UseJumpPower = true
		}))
	end

	maid.add('loopjp', services.run_service.Heartbeat, function()
		local hum = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		pcall(stuff.rawrbxset, hum, 'UseJumpPower', true)
		pcall(stuff.rawrbxset, hum, 'JumpPower', power)
	end)
end)

cmd_library.add({'unloopjumppower', 'unloopjp'}, 'disables loopjumppower', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('loopjumppower')

	if vstorage.enabled then
		vstorage.enabled = false
		maid.remove('loopjp')
		hook_lib.destroy_hook('loopjp_bypass')

		pcall(stuff.rawrbxset, stuff.owner_char.Humanoid, 'JumpPower', vstorage.old_power or stuff.default_jp)
		notify('loopjumppower', 'loop jumppower disabled', 1)
	else
		notify('loopjumppower', 'loop jumppower is already disabled', 2)
	end
end)

cmd_library.add({'loopwalkspeed', 'loopws'}, 'sets your walkspeed to [speed] in a loop', {
	{'speed', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unloopws')
		return
	end

	speed = speed or stuff.default_ws
	notify('loopwalkspeed', `looping walkspeed set to {speed}`, 1)

	vstorage.enabled = true
	vstorage.old_speed = stuff.rawrbxget(stuff.owner_char.Humanoid, 'WalkSpeed')

	if bypass then
		local humanoid = stuff.owner_char.Humanoid
		hook_lib.create_hook('loopws_bypass', hook_lib.presets.property_spoof(humanoid, {WalkSpeed = vstorage.old_speed}))
	end

	maid.add('loopws', services.run_service.Heartbeat, function()
		pcall(stuff.rawrbxset, stuff.rawrbxget(stuff.owner_char, 'Humanoid'), 'WalkSpeed', speed)
	end)
end)

cmd_library.add({'unloopwalkspeed', 'unloopws'}, 'disables loopwalkspeed', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('loopwalkspeed')

	if vstorage.enabled then
		vstorage.enabled = false
		maid.remove('loopws')
		hook_lib.destroy_hook('loopws_bypass')

		pcall(stuff.rawrbxset, stuff.owner_char.Humanoid, 'WalkSpeed', vstorage.old_speed or stuff.default_ws)
		notify('loopwalkspeed', 'loop walkspeed disabled', 1)
	else
		notify('loopwalkspeed', 'loop walkspeed is already disabled', 2)
	end
end)

cmd_library.add({'bypassfly', 'flybypass'}, 'enable flight with anti-detection bypass', {
	{'speed', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, et)
	-- cmd_library.execute always runs str_to_type on its args, so pass strings here,
	-- not native booleans/numbers, or the boolean converter will error on a non-string.
	cmd_library.execute('fly', tostring(speed or 1), 'true', et and 'true' or nil)
end)

cmd_library.add({'fly', 'cfly', 'cframefly'}, 'enable flight', {
	{'speed', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, bypass, et)
	if speed == nil then
		speed = 1
	end

	if vstorage.enabled and vstorage.speed == speed and vstorage.bypass == bypass then
		if et then
			cmd_library.execute('unfly')
			return
		else
			return notify('fly', 'already flying', 2)
		end
	end

	vstorage.enabled = true
	vstorage.speed = speed or 1
	vstorage.bypass = bypass
	notify('fly', `enabled flight{vstorage.speed ~= 1 and ` with speed {vstorage.speed}` or ''}{bypass and ' (bypass)' or ''}`, 1)

	if stuff.is_mobile then
		if vstorage.toggle_widget then
			pcall(vstorage.toggle_widget.destroy)
			vstorage.toggle_widget = nil
		end
		vstorage.toggle_widget = create_mobile_toggle_gui(bypass and 'bypass fly' or 'fly', true, function(new_state)
			if not new_state then
				cmd_library.execute('unfly')
			end
		end)
	end

	local flight_part = Instance.new('Part', workspace)
	vstorage.part = flight_part

	stuff.rawrbxset(flight_part, 'CFrame', stuff.owner_char:GetPivot())
	stuff.rawrbxset(flight_part, 'Anchored', true)
	stuff.rawrbxset(flight_part, 'Transparency', 1)
	stuff.rawrbxset(flight_part, 'CanCollide', false)

	if bypass then
		local humanoid = stuff.owner_char.Humanoid
		local hrp = stuff.owner_char.HumanoidRootPart

		hook_lib.create_hook('fly_bypass', {
			namecall = function(self, ...)
				local method = getnamecallmethod()
				if self == humanoid then
					if method == 'GetState' then
						return Enum.HumanoidStateType.Running
					elseif method == 'ChangeState' then
						local args = {...}
						if args[1] ~= Enum.HumanoidStateType.Running then
							return nil
						end
					end
				end
			end,
			index = function(self, key)
				if self == hrp and key == 'Velocity' then
					return Vector3.zero
				end
			end
		})
	end

	maid.add('flight', services.run_service.Heartbeat, function()
		pcall(function()
			local old_pos = stuff.rawrbxget(flight_part, 'Position')
			local cam_cframe = stuff.rawrbxget(workspace.CurrentCamera, 'CFrame')
			stuff.rawrbxset(flight_part, 'CFrame', CFrame.lookAt(old_pos, cam_cframe * CFrame.new(0, 0, -250).Position))

			local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			humanoid:ChangeState(Enum.HumanoidStateType.Running)
			stuff.owner_char:PivotTo(stuff.rawrbxget(flight_part, 'CFrame'))

			local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', Vector3.zero)

			local offset = get_move_vector(vstorage.speed)
			local current_cf = flight_part.CFrame
			stuff.rawrbxset(flight_part, 'CFrame', current_cf * CFrame.new(offset))
		end)
	end)
end)

cmd_library.add({'unfly', 'uncframefly', 'uncfly'}, 'disable flight', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('fly')

	if vstorage.enabled then
		vstorage.enabled = false
		vstorage.bypass = nil
		maid.remove('flight')
		hook_lib.destroy_hook('fly_bypass')

		if vstorage.part then
			pcall(stuff.destroy, vstorage.part)
			vstorage.part = nil
		end

		if vstorage.toggle_widget then
			pcall(vstorage.toggle_widget.destroy)
			vstorage.toggle_widget = nil
		end

		notify('fly', 'disabled flight', 1)
	else
		notify('fly', 'flight is already disabled', 2)
	end
end)

cmd_library.add({'vehiclecontrol', 'vcontrol', 'vctrl', 'carcontrol'}, 'gives you more control over vehicles (modes = speed, flight)', {
	{'mode', 'string'},
	{'speed', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, mode, speed, et)
	if et and vstorage.enabled then
		cmd_library.execute('unvehiclecontrol')
		return
	end

	if vstorage.enabled then
		return notify('vehiclecontrol', 'vehicle control already enabled', 2)
	end

	local valid_modes = {'speed', 'flight'}
	mode = mode and mode:lower() or 'speed'

	if not table.find(valid_modes, mode) then
		return notify('vehiclecontrol', `invalid mode '{mode}'. valid modes: {table.concat(valid_modes, ', ')}`, 2)
	end

	vstorage.enabled = true
	vstorage.mode = mode
	vstorage.accel_mult = math.clamp((speed or 25) / 1000, 0.001, 0.09)
	vstorage.brake_mult = 0.15
	vstorage.flight_speed = speed or 3
	vstorage.max_velocity = 500

	notify('vehiclecontrol', `vehicle control enabled | mode: {vstorage.mode} | speed: {vstorage.mode == 'velocity' and vstorage.accel_mult * 1000 or vstorage.flight_speed}`, 1)

	local character = stuff.owner.Character
	if not character then
		return notify('vehiclecontrol', 'character not found', 2)
	end

	local humanoid = character:FindFirstChildOfClass('Humanoid')
	if not humanoid then
		return notify('vehiclecontrol', 'humanoid not found', 2)
	end

	local function get_vehicle_from_seat(seat)
		return seat:FindFirstAncestorWhichIsA('Model')
	end

	if vstorage.mode == 'speed' then
		maid.add('vehiclecontrol_accel', services.run_service.Heartbeat, function()
			local seat_part = stuff.rawrbxget(humanoid, 'SeatPart')
			if not seat_part or not seat_part:IsA('VehicleSeat') then return end

			local move_vector = get_move_vector(1)
			local current_velocity = stuff.rawrbxget(seat_part, 'AssemblyLinearVelocity')
			local current_speed = current_velocity.Magnitude

			if move_vector.Z < 0 then
				if current_speed < vstorage.max_velocity then
					stuff.rawrbxset(seat_part, 'AssemblyLinearVelocity', current_velocity * Vector3.new(1 + vstorage.accel_mult, 1, 1 + vstorage.accel_mult))
				end
			elseif move_vector.Z > 0 then
				stuff.rawrbxset(seat_part, 'AssemblyLinearVelocity', current_velocity * Vector3.new(1 - vstorage.brake_mult, 1, 1 - vstorage.brake_mult))
			end
		end)

		maid.add('vehiclecontrol_stop', services.user_input_service.InputBegan, function(input, processed)
			if processed then return end
			if input.KeyCode == Enum.KeyCode.X then
				local seat_part = stuff.rawrbxget(humanoid, 'SeatPart')
				if seat_part and seat_part:IsA('VehicleSeat') then
					stuff.rawrbxset(seat_part, 'AssemblyLinearVelocity', Vector3.zero)
					stuff.rawrbxset(seat_part, 'AssemblyAngularVelocity', Vector3.zero)
					notify('vehiclecontrol', 'vehicle stopped', 3)
				end
			end
		end)

	elseif vstorage.mode == 'flight' then
		maid.add('vehiclecontrol_flight', services.run_service.Stepped, function()
			local seat_part = stuff.rawrbxget(humanoid, 'SeatPart')
			if not seat_part or not seat_part:IsA('VehicleSeat') then return end

			local vehicle = get_vehicle_from_seat(seat_part)
			if not vehicle then return end

			stuff.rawrbxset(character, 'Parent', vehicle)

			if not vehicle.PrimaryPart then
				if seat_part.Parent == vehicle then
					vehicle.PrimaryPart = seat_part
				else
					vehicle.PrimaryPart = vehicle:FindFirstChildWhichIsA('BasePart')
				end
			end

			local primary_cf = vehicle:GetPrimaryPartCFrame()
			local camera = stuff.rawrbxget(workspace, 'CurrentCamera')
			local camera_cf = stuff.rawrbxget(camera, 'CFrame')
			local move_vector = get_move_vector(vstorage.flight_speed)

			local new_cf = CFrame.new(primary_cf.Position, primary_cf.Position + camera_cf.LookVector) * 
				CFrame.new(move_vector.X, (services.user_input_service:IsKeyDown(Enum.KeyCode.E) and vstorage.flight_speed / 2) or 
					(services.user_input_service:IsKeyDown(Enum.KeyCode.Q) and -vstorage.flight_speed / 2) or 0, move_vector.Z)

			vehicle:SetPrimaryPartCFrame(new_cf)
			stuff.rawrbxset(seat_part, 'AssemblyLinearVelocity', Vector3.zero)
			stuff.rawrbxset(seat_part, 'AssemblyAngularVelocity', Vector3.zero)
		end)
	end

	local reset_triggered = false

	maid.add('vehiclecontrol_died', humanoid.Died, function()
		if reset_triggered then return end
		reset_triggered = true
		cmd_library.execute('unvehiclecontrol')
	end)

	maid.add('vehiclecontrol_char_added', stuff.owner.CharacterAdded, function()
		if reset_triggered then return end
		reset_triggered = true
		cmd_library.execute('unvehiclecontrol')
	end)
end)

cmd_library.add({'unvehiclecontrol', 'unvcontrol', 'unvctrl'}, 'disables vehicle control', {}, function(vstorage)
	local vehiclecontrol_vs = cmd_library.get_variable_storage('vehiclecontrol')

	if not vehiclecontrol_vs or not vehiclecontrol_vs.enabled then
		return notify('vehiclecontrol', 'vehicle control not enabled', 2)
	end

	vehiclecontrol_vs.enabled = false

	maid.remove('vehiclecontrol_accel')
	maid.remove('vehiclecontrol_stop')
	maid.remove('vehiclecontrol_flight')
	maid.remove('vehiclecontrol_died')
	maid.remove('vehiclecontrol_char_added')

	local character = stuff.owner.Character
	if character then
		stuff.rawrbxset(character, 'Parent', workspace)
	end

	notify('vehiclecontrol', 'vehicle control disabled', 1)
end)

cmd_library.add({'bfly', 'bypassfly'}, 'bypass flight', {
	{'speed', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unbypassfly')
		return
	end

	local fly_vstorage = cmd_library.get_variable_storage('fly')
	if fly_vstorage.enabled then
		return notify('bfly', 'disable normal fly first', 2)
	end

	if vstorage.enabled then
		return notify('bfly', 'bypass flight already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.speed = speed or 1
	vstorage.bypass = bypass
	notify('bfly', `bypass flight enabled{bypass and ' (hook bypass)' or ''} | when disabled you will teleport to the part`, 1)

	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	vstorage.old_subject = stuff.rawrbxget(cam, 'CameraSubject')

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	vstorage.old_speed = stuff.rawrbxget(humanoid, 'WalkSpeed')

	local flight_part = Instance.new('Part', workspace)
	vstorage.part = flight_part
	vstorage.old_parent = stuff.rawrbxget(stuff.owner_char, 'Parent')

	stuff.rawrbxset(stuff.owner_char, 'Parent', nil)
	stuff.rawrbxset(flight_part, 'CFrame', stuff.owner_char:GetPivot())
	stuff.rawrbxset(flight_part, 'Anchored', true)
	stuff.rawrbxset(flight_part, 'Transparency', 0.5)
	stuff.rawrbxset(flight_part, 'CanCollide', false)
	stuff.rawrbxset(cam, 'CameraSubject', flight_part)

	if bypass then
		local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')

		hook_lib.create_hook('bfly_bypass', {
			index = function(self, key)
				if self == stuff.owner_char and key == 'Parent' then
					return vstorage.old_parent or workspace
				end

				if self == cam and key == 'CameraSubject' then
					return vstorage.old_subject or humanoid
				end

				if self == flight_part then
					if key == 'Parent' then
						return nil
					end
				end

				if self == hrp then
					if key == 'Position' or key == 'position' then
						return stuff.rawrbxget(flight_part, 'Position')
					elseif key == 'CFrame' or key == 'cframe' then
						return stuff.rawrbxget(flight_part, 'CFrame')
					elseif key == 'Velocity' or key == 'velocity' then
						return Vector3.zero
					elseif key == 'AssemblyLinearVelocity' then
						return Vector3.zero
					end
				end

				if self == humanoid then
					if key == 'FloorMaterial' then
						return Enum.Material.Plastic
					elseif key == 'Jump' then
						return false
					end
				end
			end,

			newindex = function(self, key, value)
				if self == stuff.owner_char and key == 'Parent' then
					if value ~= nil then
						return false
					end
				end

				if self == cam and key == 'CameraSubject' then
					if value ~= flight_part then
						return false
					end
				end

				if self == flight_part then
					if key == 'Parent' and value == nil then
						return false
					end
					if key == 'CFrame' or key == 'Position' then
						return false
					end
				end
			end,

			namecall = function(self, ...)
				local method = getnamecallmethod()
				local args = {...}

				if self == stuff.owner_char then
					if method == 'GetPivot' then
						return stuff.rawrbxget(flight_part, 'CFrame')
					elseif method == 'IsDescendantOf' or method == 'IsAncestorOf' then
						if args[1] == workspace or args[1] == game then
							return true
						end
					end
				end

				if self == hrp then
					if method == 'GetPropertyChangedSignal' then
						if args[1] == 'Position' or args[1] == 'CFrame' or args[1] == 'Velocity' then
							return Instance.new('BindableEvent').Event
						end
					end
				end

				if self == workspace then
					if method == 'FindFirstChild' or method == 'FindFirstChildOfClass' or method == 'FindFirstChildWhichIsA' then
						if args[1] == flight_part.Name or flight_part:IsA(args[1] or '') then
							return nil
						end
					end
				end
			end
		})

		if hookfunction then
			vstorage.get_descendants_hook = hookfunction(game.GetDescendants, function(self)
				if vstorage.enabled and self == workspace then
					local descendants = game.GetDescendants(self)
					local filtered = {}
					for _, descendant in descendants do
						if descendant ~= flight_part then
							table.insert(filtered, descendant)
						end
					end
					return filtered
				end
				return game.GetDescendants(self)
			end)

			vstorage.get_children_hook = hookfunction(game.GetChildren, function(self)
				if vstorage.enabled and self == workspace then
					local children = game.GetChildren(self)
					local filtered = {}
					for _, child in children do
						if child ~= flight_part then
							table.insert(filtered, child)
						end
					end
					return filtered
				end
				return game.GetChildren(self)
			end)
		end
	end

	maid.add('bypassfly_connection', services.run_service.Heartbeat, function()
		pcall(function()
			local old_pos = stuff.rawrbxget(flight_part, 'Position')
			local cam_cframe = stuff.rawrbxget(cam, 'CFrame')
			stuff.rawrbxset(flight_part, 'CFrame', CFrame.lookAt(old_pos, cam_cframe * CFrame.new(0, 0, -250).Position))

			local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', Vector3.zero)

			local hum = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			hum:ChangeState(Enum.HumanoidStateType.Running)

			local offset = get_move_vector(vstorage.speed)
			local current_cf = stuff.rawrbxget(flight_part, 'CFrame')
			stuff.rawrbxset(flight_part, 'CFrame', current_cf * CFrame.new(offset))
		end)
	end)
end)

cmd_library.add({'unbfly', 'disablebfly', 'stopbfly', 'unbypassfly'}, 'disable bypass flight', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('bfly')

	if not vstorage.enabled then
		return notify('bfly', 'bypass flight is already disabled', 2)
	end

	vstorage.enabled = false
	maid.remove('bypassfly_connection')

	if vstorage.bypass then
		hook_lib.destroy_hook('bfly_bypass')

		if vstorage.get_descendants_hook then
			vstorage.get_descendants_hook = nil
		end
		if vstorage.get_children_hook then
			vstorage.get_children_hook = nil
		end
	end

	if vstorage.part then
		maid.add('bfly_slop', services.run_service.Heartbeat, function()
			stuff.rawrbxset(stuff.owner_char, 'Parent', vstorage.old_parent)
			stuff.owner_char:PivotTo(stuff.rawrbxget(vstorage.part, 'CFrame'))
		end)
		task.delay(0.5, function()
			maid.remove('bfly_slop')
			pcall(stuff.destroy, vstorage.part)
			vstorage.part = nil
		end)
	end

	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	stuff.rawrbxset(cam, 'CameraType', Enum.CameraType.Custom)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(humanoid, 'WalkSpeed', vstorage.old_speed or stuff.default_ws)
	stuff.rawrbxset(cam, 'CameraSubject', vstorage.old_subject or humanoid)

	notify('bfly', 'disabled bypass flight', 1)
end)

cmd_library.add({'airwalk', 'airw', 'float'}, 'turns on airwalk', {
	{'height', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, height, et)
	if et and vstorage.enabled then
		cmd_library.execute('unairwalk')
		return
	end

	if vstorage.enabled then
		return notify('airwalk', 'airwalk already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.height = height or -4
	vstorage.height_offset = 0
	notify('airwalk', 'enabled airwalk | Q/E: down/up, R: reset offset', 1)

	local air_walk_part = Instance.new('Part', workspace)
	stuff.rawrbxset(air_walk_part, 'Size', Vector3.new(7, 2, 3))
	stuff.rawrbxset(air_walk_part, 'Transparency', 1)
	stuff.rawrbxset(air_walk_part, 'Anchored', true)
	stuff.rawrbxset(air_walk_part, 'CanCollide', true)
	stuff.rawrbxset(air_walk_part, 'Name', tostring(services.http:GenerateGUID()))
	vstorage.air_walk_part = air_walk_part

	maid.add('airwalk_input', services.user_input_service.InputBegan, function(input, processed)
		if processed then return end

		if input.KeyCode == Enum.KeyCode.E then
			vstorage.height_offset = vstorage.height_offset + 0.125
		elseif input.KeyCode == Enum.KeyCode.Q then
			vstorage.height_offset = vstorage.height_offset - 0.125
		elseif input.KeyCode == Enum.KeyCode.R then
			vstorage.height_offset = 0
		end
	end)
	task.spawn(function()
		repeat
			task.wait(1/120)
			pcall(function()
				local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
				local hrp_cf = stuff.rawrbxget(hrp, 'CFrame')
				stuff.rawrbxset(air_walk_part, 'CFrame', hrp_cf + Vector3.new(0, vstorage.height + vstorage.height_offset, 0))
			end)
		until vstorage.enabled == false or vstorage.air_walk_part == nil or vstorage.air_walk_part:IsDescendantOf(game) == false
		if vstorage.air_walk_part == nil and vstorage.enabled == true or vstorage.air_walk_part:IsDescendantOf(game) == false and vstorage.enabled == true then
			cmd_library.execute("unairwalk")
		end
		maid.remove('air_walk')
		maid.remove('airwalk_input')
		pcall(stuff.destroy, air_walk_part)
		vstorage.air_walk_part = nil
		vstorage.enabled = false
	end)

	maid.add('airwalk_died', stuff.owner_char.Humanoid.Died, function()
		cmd_library.execute('unairwalk')
	end)

	maid.add('airwalk_char_added', stuff.owner.CharacterAdded, function()
		if vstorage.enabled then
			cmd_library.execute('unairwalk')
		end
	end)
end)

cmd_library.add({'unairwalk', 'unairw', 'unfloat'}, 'turns off airwalk', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('airwalk')

	if not vstorage.enabled then
		return notify('airwalk', 'airwalk is already disabled', 2)
	end

	vstorage.enabled = false
	maid.remove('airwalk_input')
	maid.remove('airwalk_died')
	maid.remove('airwalk_char_added')

	if vstorage.air_walk_part then
		pcall(stuff.destroy, vstorage.air_walk_part)
		vstorage.air_walk_part = nil
	end

	notify('airwalk', 'disabled airwalk', 1)
end)

cmd_library.add({'to', 'goto'}, 'teleport infront of the target', {
	{'player', 'player'},
	{'bypass_mode', 'boolean'}
}, function(vstorage, targets, bypass)
	if not targets or #targets == 0 then
		return notify('goto', 'player not found', 2)
	end

	for _, target in targets do
		local target_char = target.Character
		if not target_char or not target_char:FindFirstChild('HumanoidRootPart') then
			notify('goto', `player {target.Name} does not have a rootpart | skipping`, 3)
			continue
		end

		if bypass then
			local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
			if hrp then
				local hrp_cframe = hrp.CFrame
				local target_hrp = stuff.rawrbxget(target_char, 'HumanoidRootPart')
				local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')

				hook_lib.create_hook('goto_bypass', {
					newindex = function(self, key, value)
						if self == hrp and (key == 'CFrame' or key == 'Position') then
							return false
						end
					end,
					index = function(self, key)
						if self == hrp and key == 'CFrame' then
							return hrp_cframe
						elseif self == hrp and key == 'Position' then
							return hrp_cframe.Position
						end
					end
				})

				stuff.owner_char:PivotTo(target_cf * CFrame.new(0, 3, -3))

				task.wait(0.1)
				hook_lib.destroy_hook('goto_bypass')
			end
		else
			local target_hrp = stuff.rawrbxget(target_char, 'HumanoidRootPart')
			local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')
			stuff.owner_char:PivotTo(target_cf * CFrame.new(0, 3, -3))
		end

		notify('goto', `teleported to {target.Name}`, 1)
	end
end)

cmd_library.add({'follow', 'chase'}, 'lock onto another player instantly', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('follow', 'target not found', 2)
	end

	local target = targets[1]

	if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
		return notify('follow', 'target does not have a character', 2)
	end

	if vstorage.target then
		return notify('follow', `already following {vstorage.target.Name}, use 'unfollow' first`, 2)
	end

	vstorage.target = target
	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')

	maid.add('follow_connection', services.run_service.RenderStepped, function()
		if not vstorage.target or not vstorage.target.Character or not vstorage.target.Character:FindFirstChild('HumanoidRootPart') then
			return
		end

		pcall(function()
			local target_hrp = stuff.rawrbxget(vstorage.target.Character, 'HumanoidRootPart')
			local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')

			stuff.rawrbxset(hrp, 'CFrame', target_cf)
			stuff.rawrbxset(hrp, 'Velocity', Vector3.zero)
			stuff.rawrbxset(hrp, 'RotVelocity', Vector3.zero)
		end)
	end)

	notify('follow', `now following {target.Name}`, 1)
end)

cmd_library.add({'unfollow', 'stopfollow'}, 'stop following', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('follow')

	if vstorage.target then
		maid.remove('follow_connection')
		notify('follow', `stopped following {vstorage.target.Name}`, 1)
		vstorage.target = nil
	else
		notify('follow', 'you are not following anyone', 2)
	end
end)

cmd_library.add({'infjump', 'infinitejump'}, 'infinite jump', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('uninfjump')
		return
	end
	if vstorage.enabled then
		return notify('infjump', 'infinite jump already enabled', 2)
	end

	vstorage.enabled = true
	notify('infjump', 'enabled infinite jump', 1)

	local cooldown = false
	pcall(function()
		maid.remove('infinite_jump')
	end)

	maid.add('infinite_jump', services.user_input_service.JumpRequest, function()
		if cooldown == true then return end
		local hum = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		cooldown = true

		task.delay(0.3, function()
			cooldown = false
		end)

		if stuff.rawrbxget(hum, 'FloorMaterial') == Enum.Material.Air then
			maid.add("current_spam_running_state",game:GetService("RunService").Heartbeat,function()
				hum:ChangeState(Enum.HumanoidStateType.Running)
			end)
			task.delay(0.025,function()
				maid.remove("current_spam_running_state")
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end)
		end
	end)
end)

cmd_library.add({'uninfjump', 'uninfinitejump'}, 'disable infinite jump', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('infjump')

	if not vstorage.enabled then
		return notify('infjump', 'infinite jump already disabled', 2)
	end

	vstorage.enabled = false
	notify('infjump', 'disabled infinite jump', 1)
	maid.remove('infinite_jump')
end)

cmd_library.add({'swim', 'swimmode'}, 'swim in the air', {
	{'speed', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, et)

	if et and vstorage.enabled then
		cmd_library.execute('unswim')
		return
	end

	if vstorage.enabled and vstorage.speed == speed then
		return notify('swim', 'swim is already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.speed = speed or stuff.default_ws
	notify('swim', 'enabled swim', 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	local old_gravity = stuff.rawrbxget(workspace, 'Gravity')
	vstorage.old_gravity = old_gravity
	stuff.rawrbxset(workspace, 'Gravity', old_gravity / 10)

	local states = {
		Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Flying, Enum.HumanoidStateType.Freefall,
		Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Jumping,
		Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Physics,
		Enum.HumanoidStateType.PlatformStanding, Enum.HumanoidStateType.Ragdoll,
		Enum.HumanoidStateType.Running, Enum.HumanoidStateType.RunningNoPhysics,
		Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.StrafingNoPhysics,
		Enum.HumanoidStateType.Swimming
	}

	for _, state in states do
		humanoid:SetStateEnabled(state, false)
	end

	humanoid:ChangeState(Enum.HumanoidStateType.Swimming)

	vstorage.old_speed = stuff.rawrbxget(humanoid, 'WalkSpeed')
	stuff.rawrbxset(humanoid, 'WalkSpeed', vstorage.speed)
end)

cmd_library.add({'unswim', 'unswimmode', 'stopswim'}, 'stop swimming in the air', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('swim')

	if not vstorage.enabled then
		return notify('swim', 'swim is already disabled', 2)
	end

	vstorage.enabled = false
	notify('swim', 'disabled swim', 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(workspace, 'Gravity', vstorage.old_gravity or 196.2)

	local states = {
		Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Flying, Enum.HumanoidStateType.Freefall,
		Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Jumping,
		Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Physics,
		Enum.HumanoidStateType.PlatformStanding, Enum.HumanoidStateType.Ragdoll,
		Enum.HumanoidStateType.Running, Enum.HumanoidStateType.RunningNoPhysics,
		Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.StrafingNoPhysics,
		Enum.HumanoidStateType.Swimming
	}

	for _, state in states do
		humanoid:SetStateEnabled(state, true)
	end

	humanoid:ChangeState(Enum.HumanoidStateType.RunningNoPhysics)

	if vstorage.old_speed then
		stuff.rawrbxset(humanoid, 'WalkSpeed', vstorage.old_speed)
	end
end)

cmd_library.add({'orbit'}, 'orbit around a player', {
	{'player', 'player'},
	{'distance', 'number'},
	{'speed', 'number'}
}, function(vstorage, targets, distance, speed)
	if not targets or #targets == 0 then
		return notify('orbit', 'player not found', 2)
	end

	local target = targets[1]
	if vstorage.target then
		return notify('orbit', `already orbiting {vstorage.target.Name}, use unorbit first`, 2)
	end

	vstorage.target = target
	vstorage.distance = distance or 10
	vstorage.speed = speed or 2
	vstorage.angle = 0

	notify('orbit', `now orbiting {target.Name}`, 1)

	maid.add('orbit_connection', services.run_service.Heartbeat, function(dt)
		pcall(function()
			if vstorage.target and vstorage.target.Character and vstorage.target.Character:FindFirstChild('HumanoidRootPart') then
				vstorage.angle = (vstorage.angle + dt * vstorage.speed) % (2 * math.pi)
				local offset = CFrame.Angles(0, vstorage.angle, 0) * CFrame.new(0, 0, vstorage.distance)
				local target_hrp = stuff.rawrbxget(vstorage.target.Character, 'HumanoidRootPart')
				local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')
				stuff.owner_char:PivotTo(target_cf * offset)
			end
		end)
	end)
end)

cmd_library.add({'unorbit'}, 'stop orbiting', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('orbit')

	if vstorage.target then
		notify('orbit', `stopped orbiting {vstorage.target.Name}`, 1)
		vstorage.target = nil
		maid.remove('orbit_connection')
	else
		notify('orbit', 'you are not orbiting anyone', 2)
	end
end)

cmd_library.add({'tpwalk', 'teleportwalk'}, 'teleport when walking', {
	{'multiplier', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, multiplier, et)
	if et and vstorage.enabled then
		cmd_library.execute('untpwalk')
		return
	end

	if vstorage.enabled then
		return notify('tpwalk', 'tpwalk already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.multiplier = multiplier or 3
	vstorage.last_tp = 0
	vstorage.next_delay = math.random(10, 100) / 100
	notify('tpwalk', `tpwalk enabled with multiplier {vstorage.multiplier}`, 1)

	pcall(function()
		maid.remove('tpwalk')
	end)

	maid.add('tpwalk', services.run_service.Heartbeat, function()
		pcall(function()
			local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			local move_direction = stuff.rawrbxget(humanoid, 'MoveDirection')

			if move_direction.Magnitude > 0 then
				local current_time = os.clock()

				if current_time - vstorage.last_tp >= vstorage.next_delay then
					stuff.owner_char:TranslateBy(move_direction * vstorage.multiplier)
					vstorage.last_tp = current_time
					vstorage.next_delay = math.random(10, 80) / 100
				end
			end
		end)
	end)
end)

cmd_library.add({'untpwalk', 'unteleportwalk'}, 'disables tpwalk', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('tpwalk')

	if not vstorage.enabled then
		return notify('tpwalk', 'tpwalk not enabled', 2)
	end

	vstorage.enabled = false
	notify('tpwalk', 'tpwalk disabled', 1)
	maid.remove('tpwalk')
end)

cmd_library.add({'tpcoords', 'tpc'}, 'teleport to coordinates', {
	{'x', 'number'},
	{'y', 'number'},
	{'z', 'number'}
}, function(vstorage, x, y, z_coord)
	x = x or 0
	y = y or 0
	z_coord = z_coord or 0

	notify('tpcoords', `teleporting to {x}, {y}, {z_coord}`, 1)
	stuff.owner_char:PivotTo(CFrame.new(x, y, z_coord))
end)

cmd_library.add({'walkto', 'pathfind'}, 'walks to a player', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('walkto', 'player not found', 2)
	end

	local target = targets[1]
	if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
		return notify('walkto', `{target.Name} has no character`, 2)
	end

	notify('walkto', `walking to {target.Name}`, 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	local target_hrp = stuff.rawrbxget(target.Character, 'HumanoidRootPart')
	local target_pos = stuff.rawrbxget(target_hrp, 'Position')
	humanoid:MoveTo(target_pos)
end)

cmd_library.add({'stopwalkto', 'stoppath'}, 'stops walking', {}, function(vstorage)
	notify('walkto', 'stopped walking', 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	local hrp_pos = stuff.rawrbxget(hrp, 'Position')
	humanoid:MoveTo(hrp_pos)
end)

cmd_library.add({'cframespeed', 'cfspeed', 'cfws'}, 'speeds you up without changing the walkspeed', {
	{'speed', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('uncframespeed')
		return
	end

	if vstorage.enabled and vstorage.speed == speed then
		return notify('cframespeed', 'cframe speed already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.speed = speed or 2
	vstorage.bypass = bypass
	notify('cframespeed', `cframe speed enabled with speed {vstorage.speed}{bypass and ' (bypass)' or ''}`, 1)

	pcall(maid.remove, 'cframe_speed')

	local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local hrp_cframe = stuff.rawrbxget(hrp, 'CFrame')

	if bypass then
		if hrp then
			hook_lib.create_hook('cframespeed_bypass', {
				newindex = function(self, key, value)
					if self == hrp and (key == 'CFrame' or key == 'Position') then
						return false
					end
				end,
				index = function(self, key)
					if self == hrp and key == 'CFrame' then
						return hrp_cframe
					elseif self == hrp and key == 'Position' then
						return hrp_cframe.Position
					end
				end
			})
		end
	end

	maid.add('cframe_speed', services.run_service.Heartbeat, function()
		pcall(function()
			local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			local move_direction = stuff.rawrbxget(humanoid, 'MoveDirection')

			if move_direction.Magnitude > 0 then
				local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
				local hrp_cf = stuff.rawrbxget(hrp, 'CFrame')
				stuff.rawrbxset(hrp, 'CFrame', hrp_cf + move_direction * vstorage.speed)
			end
		end)
	end)
end)

cmd_library.add({'uncframespeed', 'uncfspeed', 'uncfws'}, 'stop cframe speed', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('cframespeed')

	if not vstorage.enabled then
		return notify('cframespeed', 'cframe speed already disabled', 2)
	end

	vstorage.enabled = false
	maid.remove('cframe_speed')

	if vstorage.bypass then
		hook_lib.destroy_hook('cframespeed_bypass')
	end

	notify('cframespeed', 'cframe speed disabled', 1)
end)

-- c2: utility

cmd_library.add({"construct"},'gives you server-replicated btools',{},function(vstorage)
	local backpack = stuff.owner:FindFirstChildOfClass('Backpack')
	local tool = Instance.new('Tool',backpack)
	tool.Name = "Construct"
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	local current_target = nil
	local is_constructing = false
	tool.Activated:Connect(function()
		if is_constructing == true then
			maid.remove("construct_movepart")
			pcall(stuff.destroy,current_target:FindFirstChildOfClass("SelectionBox"))
			current_target.Anchored = false
			if not current_target:FindFirstChild("AlreadyMovedOnce") then
				local ok = Instance.new("BoolValue",current_target)
				ok.Name = "AlreadyMovedOnce"
				ok.Value = true
			end
			current_target.CanCollide = true
			is_constructing = false
			for _, v in ipairs(stuff.owner_char:GetDescendants()) do
				pcall(function()
					if v.Name ~= "HumanoidRootPart" then
						v.Transparency = 0
					end
				end)
			end
			add_part_to_freeze(current_target)
			current_target = nil
			return
		end
		if stuff.owner:GetMouse().Target ~= nil and stuff.owner:GetMouse().Target.CanCollide == true then
			if not stuff.owner:GetMouse().Target:FindFirstChild("AlreadyMovedOnce") and stuff.owner:GetMouse().Target.Anchored == true then
				return 	notify('construct', 'anchored parts cannot be selected', 2)
			end
			notify('construct', "use tool again to confirm changes, you may use any other command like fly using this period", 1)
			stuff.owner_char:FindFirstChildOfClass("Humanoid"):UnequipTools()
			current_target = stuff.owner:GetMouse().Target
			is_constructing = true
			local highlight = Instance.new("SelectionBox",current_target)
			highlight.Adornee = highlight.Parent
			for _, v in ipairs(stuff.owner_char:GetDescendants()) do
				pcall(function()
					v.Transparency = 1
				end)
			end
			local stopped = false
			maid.add("construct_movepart",services.run_service.Stepped,function()
				if stuff.owner_char:FindFirstChild("HumanoidRootPart") then
					remove_part_from_freeze(current_target)
					current_target.CanTouch = false
					current_target.CFrame = stuff.owner_char.HumanoidRootPart.CFrame
					current_target.CanCollide = false
					current_target.Anchored = true
				else
					stopped = true
					current_target = nil
					is_constructing = false
					highlight:Destroy()
					maid.remove("construct_movepart")
				end
			end)

		else
			notify('construct', 'invalid target', 2)
		end
	end)

end)

cmd_library.add({'lastcommand', 'lcmd'}, 're-runs the last command you ran', {}, function(vstorage)
	if stuff.last_command then
		local name, args = stuff.last_command.name, stuff.last_command.args
		cmd_library.execute(name, unpack(args))

		notify('lastcommand', `re-ran last command: {name}`, 1)
	else
		notify('lastcommand', 'no command to re-run', 2)
	end
end)

cmd_library.add({'teleporttoplace', 'toplace', 'ttp'}, 'teleports you using placeid', {
	{'place_id', 'number'}
}, function(vstorage, place_id)
	if not place_id then
		notify('teleporttoplace', 'place id required', 2)
		return
	end
	services.teleport_service:Teleport(place_id)
end)

cmd_library.add({'showbounds', 'hitboxes', 'boundingboxes'}, 'shows all bounding boxes', {}, function(vstorage)
	settings():GetService('RenderSettings').ShowBoundingBoxes = true
	notify('showbounds', 'enabled', 1)
end)

cmd_library.add({'unshowbounds', 'unhitboxes', 'unboundingboxes'}, 'hides bounding boxes', {}, function(vstorage)
	settings():GetService('RenderSettings').ShowBoundingBoxes = false
	notify('unshowbounds', 'disabled', 1)
end)

cmd_library.add({'droptools', 'dropall'}, 'drops all droppable tools', {}, function(vstorage)
	local backpack = stuff.owner:FindFirstChildOfClass('Backpack')
	if not stuff.owner_char then
		return notify('droptools', 'character not found', 2)
	end

	local tool_queue = {}

	local function collect_tools(container)
		if not container then return end
		for _, item in container:GetChildren() do
			if item:IsA('Tool') and item.CanBeDropped then
				table.insert(tool_queue, item)
			end
		end
	end

	collect_tools(stuff.owner_char)
	collect_tools(backpack)

	if #tool_queue == 0 then
		notify('droptools', 'no droppable tools found', 3)
		return
	end

	local dropped_count = 0
	for _, tool in tool_queue do
		if tool and tool.Parent then
			if tool.Parent == backpack then
				tool.Parent = stuff.owner_char
				task.wait()
			end
			if tool.Parent == stuff.owner_char then
				tool.Parent = workspace
				dropped_count += 1
				task.wait()
			end
		end
	end

	notify('droptools', `dropped {dropped_count} tool(s)`, 1)
end)

cmd_library.add({'notools', 'removetools', 'deletetools'}, 'removes all your tools', {}, function(vstorage)
	local count = 0
	local backpack = stuff.owner:FindFirstChildOfClass('Backpack')

	if stuff.owner_char then
		for _, item in stuff.owner_char:GetDescendants() do
			if item:IsA('Tool') then
				stuff.destroy(item)
				count += 1
			end
		end
	end

	if backpack then
		for _, item in backpack:GetDescendants() do
			if item:IsA('Tool') then
				stuff.destroy(item)
				count += 1
			end
		end
	end

	notify('notools', `removed {count} tool(s)`, 1)
end)

cmd_library.add({'usetools', 'activatetools'}, 'equips all tools, activates them, then restores', {}, function(vstorage)
	local backpack = stuff.owner:FindFirstChildOfClass('Backpack')
	if not backpack or not stuff.owner_char then
		notify('usetools', 'missing backpack or character', 2)
		return
	end

	local previously_equipped = {}
	for _, item in stuff.owner_char:GetChildren() do
		if item:IsA('Tool') or item:IsA('HopperBin') or item:IsA('BackpackItem') then
			table.insert(previously_equipped, item)
		end
	end

	for _, item in backpack:GetChildren() do
		if item:IsA('Tool') or item:IsA('HopperBin') or item:IsA('BackpackItem') and not table.find(previously_equipped, item) then
			item.Parent = stuff.owner_char
		end
	end

	for _, item in stuff.owner_char:GetChildren() do
		if item:IsA('Tool') or item:IsA('HopperBin') or item:IsA('BackpackItem') then
			task.spawn(function()
				item:Activate()
			end)
		end
	end

	task.wait(1)

	for _, item in stuff.owner_char:GetChildren() do
		if item:IsA('Tool') or item:IsA('HopperBin') or item:IsA('BackpackItem') and not table.find(previously_equipped, item) then
			item.Parent = backpack
		end
	end

	for _, item in previously_equipped do
		item.Parent = stuff.owner_char
	end

	notify('usetools', 'activated all tools', 1)
end)

cmd_library.add({'loadstring', 'run', 'script', 'execute', 'ls'}, 'run given luau code', {
	{'...', 'string'}
}, function(vars, ...)
	local code = table.concat({...}, ' ')

	vars.script_folder = vars.script_folder or Instance.new('Folder', services.core_gui)
	vars.script_folder.Name = 'opadmin_scripts'

	local script = Instance.new('LocalScript')
	script.Enabled = false
	script.Source = code
	script.Name = `{#vars.script_folder:GetChildren() + 1}.script`
	script.Parent = vars.script_folder

	local success, ls = pcall(loadstring, code)
	if not success then
		return notify('loadstring', `error when calling loadstring: {ls}`, 2)
	end

	if not ls then
		return notify('loadstring', 'loadstring did not return anything', 2)
	end

	local ls_env = getfenv(ls)
	ls_env.script = script

	local success2, ls_ret = pcall(ls)
	if not success2 then
		return notify('loadstring', `error when executing script: {ls_ret}`, 2)
	end

	if ls_ret then
		notify('loadstring', `loadstring returned {ls_ret}`, 1)
	end
end)

cmd_library.add({'pluginload', 'pload'}, 'load a plugin from url', {
	{'url', 'string'}
}, function(vars, url)
	local success, content = pcall(function()
		return game:HttpGet(url, true)
	end)

	if not success then
		notify('plugin', `failed to fetch plugin from url: {content}`, 2)
		return
	end

	local success2, plugin_module = pcall(loadstring, content)
	if not success2 then
		notify('plugin', `failed to load plugin script: {plugin_module}`, 2)
		local saved_plugins = config.get('saved_plugins') or {}
		for name, plugin_url in saved_plugins do
			if plugin_url == url then
				saved_plugins[name] = nil
				config.set('saved_plugins', saved_plugins)
				notify('plugin', `removed saved plugin '{name}' because it's data could not be loaded`, 3)
				break
			end
		end

		warn(plugin_module)
		return
	end

	local success3, plugin_data = pcall(plugin_module)
	if not success3 then
		notify('plugin', `plugin execution error: {plugin_data}`, 2)
		warn(plugin_data)
		return
	end

	if type(plugin_data) ~= 'table' then
		notify('plugin', 'plugin must return a table', 2)
		return
	end

	if not plugin_data.name then
		notify('plugin', 'plugin missing name field', 2)
		return
	end

	if not plugin_data.init or type(plugin_data.init) ~= 'function' then
		notify('plugin', 'plugin missing init function', 2)
		return
	end

	local plugin, err = cmd_library.register_plugin(plugin_data.name, {
		version = plugin_data.version,
		author = plugin_data.author,
		description = plugin_data.description,
		data = plugin_data
	})

	if not plugin then
		notify('plugin', `failed to register plugin: {err}`, 2)
		return
	end

	local success4, err2 = pcall(plugin_data.init, {
		add_command = function(names, description, args, fn)
			return cmd_library.add_plugin_command(plugin_data.name, names, description, args, fn)
		end,
		notify = notify,
		get_maid = function() return maid end,
		get_stuff = function() return stuff end,
		get_cmd_library = function() return cmd_library end,
		get_hook_library = function() return hook_lib end,
		config = config
	})

	if not success4 then
		cmd_library.remove_plugin(plugin_data.name)
		notify('plugin', `plugin initialization failed: {err2}`, 2)
		return
	end

	notify('plugin', `plugin '{plugin_data.name}' loaded successfully`, 1)

	local saved_plugins = config.get('saved_plugins') or {}
	saved_plugins[plugin_data.name] = url
	config.set('saved_plugins', saved_plugins)
end)

cmd_library.add({'pluginunload', 'punload'}, 'unload a plugin', {
	{'plugin_name', 'string'}
}, function(vars, plugin_name)
	local success, err = cmd_library.remove_plugin(plugin_name)
	if success then
		notify('plugin', `plugin '{plugin_name}' unloaded`, 1)

		local saved_plugins = config.get('saved_plugins') or {}
		saved_plugins[plugin_name] = nil
		config.set('saved_plugins', saved_plugins)
	else
		notify('plugin', `failed to unload plugin: {err}`, 2)
	end
end)

cmd_library.add({'pluginreload', 'preload'}, 'reload a plugin', {
	{'plugin_name', 'string'},
	{'refetch', 'boolean'}
}, function(vars, plugin_name, refetch)
	if not plugin_name then
		return notify('plugin', `plugin '{plugin_name}' not found`, 2)
	end

	local plugin = cmd_library._plugins[plugin_name:lower()]
	if not plugin then
		notify('plugin', `plugin '{plugin_name}' not found`, 2)
		return
	end

	local saved_plugins = config.get('saved_plugins') or {}
	local url = saved_plugins[plugin_name]

	if not url then
		notify('plugin', `no url saved for plugin '{plugin_name}'. use pluginload instead.`, 3)
		return
	end

	if refetch then
		cmd_library.remove_plugin(plugin_name)
		cmd_library.execute('pluginload', url)
		notify('plugin', `plugin '{plugin_name}' refetched and reloaded`, 1)
	else
		local plugin_data = plugin.data
		if not plugin_data or not plugin_data.init then
			notify('plugin', `plugin '{plugin_name}' has no cached data, use refetch`, 2)
			return
		end

		for i = #cmd_library._commands, 1, -1 do
			local cmd = cmd_library._commands[i]
			if cmd.plugin and cmd.plugin:lower() == plugin_name:lower() then
				for _, name in cmd.names do
					cmd_library._command_map[name:lower()] = nil
				end
				table.remove(cmd_library._commands, i)
			end
		end

		plugin.commands = {}

		local success, err = pcall(plugin_data.init, {
			add_command = function(names, description, args, fn)
				return cmd_library.add_plugin_command(plugin_name, names, description, args, fn)
			end,
			notify = notify,
			get_maid = function() return maid end,
			get_stuff = function() return stuff end,
			get_cmd_library = function() return cmd_library end,
			get_hook_library = function() return hook_lib end,
			config = config
		})

		if not success then
			cmd_library.remove_plugin(plugin_name)
			notify('plugin', `plugin reinitialization failed: {err}`, 2)
			return
		end

		notify('plugin', `plugin '{plugin_name}' reloaded`, 1)
	end
end)

cmd_library.add({'plugininfo', 'pinfo'}, 'show plugin information', {
	{'plugin_name', 'string'}
}, function(vars, plugin_name)
	local plugin = cmd_library._plugins[plugin_name:lower()]
	if not plugin then
		notify('plugin', `plugin '{plugin_name}' not found`, 2)
		return
	end

	notify('plugin', `{plugin.name} (v{plugin.version}, by {plugin.author}) loaded {#plugin.commands} commands`, 4)
	if plugin.description and plugin.description ~= '' then
		notify(plugin.name, plugin.description, 1)
	end

	if #plugin.commands > 0 then
		notify('plugin', 'command list:', 4)
		for _, cmd in plugin.commands do
			notify('plugin', `{table.concat(cmd.names, ', ')} - {cmd.description}`, 1)
		end
	end
end)

cmd_library.add({'plugins'}, 'show loaded plugins', {}, function()
	local plugins = {}
	for _, plugin in cmd_library._plugins do
		table.insert(plugins, plugin.name)
	end
	if #plugins > 0 then
		notify('plugins', `loaded {#plugins} plugins: {table.concat(plugins, ', ')}`, 1)
	else
		notify('plugins', 'no plugins loaded', 1)
	end
end)

cmd_library.add({'freemouse'}, 'unlocks your mouse cursor', {}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		notify('freemouse', 'free mouse enabled', 1)

		maid.add('freemouse', services.run_service.RenderStepped, function()
			services.user_input_service.MouseBehavior = Enum.MouseBehavior.Default
		end)
	else
		notify('freemouse', 'free mouse disabled', 1)
		maid.remove('freemouse')
	end
end)

cmd_library.add({'fpscap', 'maxfps', 'unlockfps'}, 'sets fps cap', {
	{'fps', 'number'}
}, function(vstorage, fps)
	fps = fps or 999

	if setfpscap then
		setfpscap(fps)
		notify('fpscap', `fps cap set to {fps}`, 1)
	elseif setfps then
		setfps(fps)
		notify('fpscap', `fps cap set to {fps}`, 1)
	else
		notify('fpscap', 'executor does not support fps cap', 2)
	end
end)

cmd_library.add({'interact', 'touchnearby', 'autocollect'}, 'automatically interacts with nearby items', {
	{'range', 'number'},
	{'filter', 'string'}
}, function(vstorage, range, filter)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		vstorage.range = range or 50
		vstorage.filter = filter
		notify('interact', `interact enabled | range: {vstorage.range}`, 1)

		maid.add('interact', services.run_service.Heartbeat, function()
			local character = stuff.owner.Character
			if not character or not character:FindFirstChild('HumanoidRootPart') then return end

			local hrp = character.HumanoidRootPart
			local hrp_pos = stuff.rawrbxget(hrp, 'Position')

			for _, item in workspace:GetDescendants() do
				if item:IsA('Part') or item:IsA("BasePart") or item:IsA("MeshPart") or item:IsA("UnionOperation") or item.Name:lower():find('coin') or item.Name:lower():find('cash') or item.Name:lower():find('money') or item.Name:lower():find('orb') or item.Name:lower():find('gem') then
					if not vstorage.filter or item.Name:lower():find(vstorage.filter:lower()) or filter:lower() == "tool" and item.Parent.ClassName == "Tool" and item.Parent.Parent == workspace then
						local item_pos = stuff.rawrbxget(item, 'Position')
						if (hrp_pos - item_pos).Magnitude <= vstorage.range then
							if firetouchinterest then
								firetouchinterest(hrp, item, 0)
								firetouchinterest(hrp, item, 1)
							else
								stuff.rawrbxset(hrp, 'CFrame', CFrame.new(item_pos))
								task.wait(.05)
								stuff.rawrbxset(hrp, 'CFrame', CFrame.new(hrp_pos))
							end
						end
					elseif vstorage.filter and vstorage.filter:lower() == "proximityprompt"  or vstorage.filter and vstorage.filter:lower() == "prompt" then
						if item:FindFirstChildOfClass("ProximityPrompt") then
							fireproximityprompt(item:FindFirstChildOfClass("ProximityPrompt"))
						end
					end
				end
			end
		end)
	else
		notify('interact', 'interact disabled', 1)
		maid.remove('interact')
	end
end)

cmd_library.add({'leave'}, 'leaves the server', {}, function()
	pcall(function()
		game:Shutdown()
	end)
	game:GetService("Players").LocalPlayer:Destroy()
end)

cmd_library.add({'clickmouse', 'click'}, 'clicks your mouse', {}, function(vstorage)
	--services.virt_user:ClickButton1(Vector2.new(0,0),workspace.CurrentCamera.CFrame)
	mouse1click()
end)

cmd_library.add({'aliases', 'listalias', 'showaliases'}, 'lists all aliases', {}, function(vstorage)
	local aliases = config.get('aliases') or {}

	if next(aliases) == nil then
		return notify('aliases', 'no aliases found', 2)
	end

	local alias_list = {}
	for alias, command in aliases do
		table.insert(alias_list, `{alias} -> {command}`)
	end

	table.sort(alias_list)
	notify('aliases', `aliases:\n{table.concat(alias_list, '\n')}`, 1)
end)

cmd_library.add({'addalias', 'alias', 'setalias'}, 'creates a command alias', {
	{'alias', 'string'},
	{'command', 'string'}
}, function(vstorage, alias, command)
	if not alias or not command then
		return notify('addalias', 'missing alias or command', 2)
	end

	alias = alias:lower()
	command = command:lower()

	if cmd_library._command_map[alias] then
		return notify('addalias', `'{alias}' is already a command`, 2)
	end

	local similar = cmd_library.find_similar(command)
	local matched = false
	for _, cmd_name in similar do
		if cmd_name:lower() == command then
			matched = true
			break
		end
	end

	if not matched then
		if #similar > 0 then
			return notify('addalias', `command '{command}' not found. did you mean: {table.concat(similar, ', ')}?`, 2)
		else
			return notify('addalias', `command '{command}' not found`, 2)
		end
	end

	local cmd_data = cmd_library._command_map[command]
	if cmd_data then
		table.insert(cmd_data.names, alias)
		cmd_library._command_map[alias] = cmd_data
	end

	local aliases = config.get('aliases') or {}
	aliases[alias] = command
	config.set('aliases', aliases)

	notify('addalias', `created alias '{alias}' for command '{command}'`, 1)
end)

cmd_library.add({'removealias', 'unalias', 'deletealias'}, 'removes a command alias', {
	{'alias', 'string'}
}, function(vstorage, alias)
	if not alias then
		return notify('removealias', 'no alias specified', 2)
	end

	alias = alias:lower()

	local aliases = config.get('aliases') or {}

	if not aliases[alias] then
		return notify('removealias', `alias '{alias}' not found`, 2)
	end

	local command = aliases[alias]
	local cmd_data = cmd_library._command_map[command]

	if cmd_data then
		for i, name in cmd_data.names do
			if name == alias then
				table.remove(cmd_data.names, i)
				break
			end
		end
		cmd_library._command_map[alias] = nil
	end

	aliases[alias] = nil
	config.set('aliases', aliases)

	notify('removealias', `removed alias '{alias}'`, 1)
end)

cmd_library.add({'clearaliases', 'removeallaliases'}, 'clears all aliases', {}, function(vstorage)
	local aliases = config.get('aliases') or {}

	if next(aliases) == nil then
		return notify('clearaliases', 'no aliases to clear', 2)
	end

	local count = 0
	for alias, command in aliases do
		local cmd_data = cmd_library._command_map[command]
		if cmd_data then
			for i, name in cmd_data.names do
				if name == alias then
					table.remove(cmd_data.names, i)
					break
				end
			end
			cmd_library._command_map[alias] = nil
		end
		count = count + 1
	end

	config.set('aliases', {})
	notify('clearaliases', `cleared {count} alias(es)`, 1)
end)

cmd_library.add({'bind', 'keybind', 'bindkey'}, 'binds a command to a key', {
	{'key', 'string'},
	{'command', 'string'},
	{'...', 'string'}
}, function(vstorage, key, command, ...)
	if not key or not command then
		return notify('bind', 'missing key or command', 2)
	end

	local keycode = Enum.KeyCode[key:upper()]
	if not keycode then
		return notify('bind', `invalid key '{key}'`, 2)
	end

	local similar = cmd_library.find_similar(command:lower())
	local matched = false
	for _, cmd_name in similar do
		if cmd_name:lower() == command:lower() then
			matched = true
			break
		end
	end

	if not matched then
		if #similar > 0 then
			return notify('bind', `command '{command}' not found. did you mean: {table.concat(similar, ', ')}?`, 2)
		else
			return notify('bind', `command '{command}' not found`, 2)
		end
	end

	local args = {...}
	vstorage.binds = vstorage.binds or {}

	local bind_id = `keybind_{key:upper()}`

	if vstorage.binds[bind_id] then
		maid.remove(bind_id)
	end

	vstorage.binds[bind_id] = {
		key = key:upper(),
		command = command:lower(),
		args = args
	}

	maid.add(bind_id, services.user_input_service.InputBegan, function(input, processed)
		if input.KeyCode == keycode and not processed then
			cmd_library.execute(command:lower(), unpack(args))
		end
	end)

	if options.binds_autosave then
		local game_binds = config.get_game_binds()
		game_binds[bind_id] = vstorage.binds[bind_id]
		config.set_game_binds(game_binds)
	end

	notify('bind', `bound {key:upper()} to {command}{#args > 0 and ` with {#args} args` or ''}`, 1)
end)

cmd_library.add({'unbind', 'unkeybind', 'unbindkey'}, 'unbinds a key', {
	{'key', 'string'}
}, function(vstorage, key)
	if not key then
		return notify('unbind', 'no key specified', 2)
	end

	local bind_vs = cmd_library.get_variable_storage('bind')
	if not bind_vs or not bind_vs.binds then
		return notify('unbind', 'no binds exist', 2)
	end

	local bind_id = `keybind_{key:upper()}`

	if not bind_vs.binds[bind_id] then
		return notify('unbind', `no bind found for key {key:upper()}`, 2)
	end

	maid.remove(bind_id)
	bind_vs.binds[bind_id] = nil

	if options.binds_autosave then
		local game_binds = config.get_game_binds()
		game_binds[bind_id] = nil
		config.set_game_binds(game_binds)
	end

	notify('unbind', `unbound key {key:upper()}`, 1)
end)

cmd_library.add({'listbinds', 'binds', 'showbinds'}, 'lists all keybinds for current game', {}, function(vstorage)
	local bind_vs = cmd_library.get_variable_storage('bind')
	if not bind_vs or not bind_vs.binds or next(bind_vs.binds) == nil then
		return notify('listbinds', 'no binds exist for this game', 2)
	end

	local bind_list = {}
	for bind_id, bind_data in pairs(bind_vs.binds) do
		local args_str = #bind_data.args > 0 and ` {table.concat(bind_data.args, ' ')}` or ''
		table.insert(bind_list, `{bind_data.key}: {bind_data.command}{args_str}`)
	end

	table.sort(bind_list)

	if #bind_list > 5 then
		notify('listbinds', `too many binds to display ({#bind_list}), printing to console`, 3)
		print(`keybinds:\n{table.concat(bind_list, '\n')}`)
	else
		for _, y in bind_list do
			notify('listbinds', y, 1)
		end
	end
end)

cmd_library.add({'clearbinds', 'unbindall'}, 'clears all keybinds for current game', {}, function(vstorage)
	local bind_vs = cmd_library.get_variable_storage('bind')
	if not bind_vs or not bind_vs.binds or next(bind_vs.binds) == nil then
		return notify('clearbinds', 'no binds exist', 2)
	end

	local count = 0
	for bind_id in pairs(bind_vs.binds) do
		maid.remove(bind_id)
		count += 1
	end

	bind_vs.binds = {}

	if options.binds_autosave then
		config.set_game_binds({})
	end

	notify('clearbinds', `cleared {count} keybind(s)`, 1)
end)

cmd_library.add({'nobinds', 'resetbinds', 'purgeallbinds'}, 'clears all current and saved binds', {}, function(vstorage)
	local bind_vs = cmd_library.get_variable_storage('bind')
	local count = 0
	
	if bind_vs and bind_vs.binds then
		for bind_id in pairs(bind_vs.binds) do
			maid.remove(bind_id)
			count += 1
		end
		bind_vs.binds = {}
	end

	config.set_game_binds({})

	notify('nobinds', `purged {count} keybind(s) and saved config`, 1)
end)

cmd_library.add({'savebinds'}, 'saves all current keybinds to config', {}, function(vstorage)
	local bind_vs = cmd_library.get_variable_storage('bind')
	if not bind_vs or not bind_vs.binds or next(bind_vs.binds) == nil then
		return notify('savebinds', 'no binds to save', 2)
	end

	local game_binds = {}
	local count = 0

	for bind_id, bind_data in pairs(bind_vs.binds) do
		game_binds[bind_id] = bind_data
		count += 1
	end

	config.set_game_binds(game_binds)

	notify('savebinds', `saved {count} keybind(s)`, 1)
end)

cmd_library.add({'dupetools', 'clonetools'}, 'duplicates your tools', {
	{'amount', 'number'}
}, function(vstorage, amount)
	amount = amount or 1

	if not stuff.owner_char or not stuff.owner_char:FindFirstChild('HumanoidRootPart') then
		return notify('dupetools', 'character not found', 2)
	end

	notify('dupetools', `duplicating tools {amount} time(s)`, 1)

	local function get_handle_tools(player)
		player = player or stuff.owner
		local tools = {}

		if player.Character then
			for _, item in player.Character:GetChildren() do
				if item:IsA('BackpackItem') and item:FindFirstChild('Handle') then
					table.insert(tools, item)
				end
			end
		end

		if player.Backpack then
			for _, item in player.Backpack:GetChildren() do
				if item:IsA('BackpackItem') and item:FindFirstChild('Handle') then
					table.insert(tools, item)
				end
			end
		end

		return tools
	end

	local original_position = stuff.rawrbxget(stuff.owner_char.HumanoidRootPart, 'CFrame')
	local collected_tools = {}
	local temp_position = CFrame.new(math.random(-200000, 200000), 200000, math.random(-200000, 200000))

	for iteration = 1, amount do
		local char = stuff.owner_char
		if not char then 
			notify('dupetools', 'character lost, stopping', 2)
			break 
		end

		local humanoid = char:FindFirstChild('Humanoid')
		local hrp = char:FindFirstChild('HumanoidRootPart')

		if not humanoid or not hrp then 
			notify('dupetools', 'humanoid or hrp missing, stopping', 2)
			break 
		end

		task.wait(0.1)

		pcall(char.PivotTo, char, temp_position)

		task.wait(0.1)
		stuff.rawrbxset(hrp, 'Anchored', true)

		pcall(stuff.owner.ClearCharacterAppearance, stuff.owner)

		task.wait(0.1)

		local current_tools = get_handle_tools(stuff.owner)

		if #current_tools == 0 then
			notify('dupetools', 'no tools found to duplicate', 2)
			stuff.rawrbxset(hrp, 'Anchored', false)
			break
		end

		for _, tool in current_tools do
			task.spawn(function()
				pcall(function()
					for i = 1, 25 do
						stuff.rawrbxset(tool, 'Parent', char)
						if tool:FindFirstChild('Handle') then
							stuff.rawrbxset(tool.Handle, 'Anchored', true)
						end
						task.wait()
					end

					task.wait(0.05)

					for i = 1, 5 do
						stuff.rawrbxset(tool, 'Parent', workspace)
						task.wait()
					end

					if tool:FindFirstChild('Handle') then
						table.insert(collected_tools, tool.Handle)
					end
				end)
			end)
		end

		task.wait(0.3)

		pcall(function()
			stuff.rawrbxset(humanoid, 'Health', 0)
		end)

		local new_char = stuff.owner.CharacterAdded:Wait()
		new_char:WaitForChild('Humanoid')
		new_char:WaitForChild('HumanoidRootPart')

		task.wait(0.2)

		if iteration == amount then
			pcall(function()
				new_char:PivotTo(original_position)
			end)
		else
			pcall(function()
				new_char:PivotTo(temp_position)
			end)
		end

		task.wait(0.1)

		if iteration == amount or iteration % 5 == 0 then
			local new_hrp = new_char:FindFirstChild('HumanoidRootPart')
			if not new_hrp then continue end

			if firetouchinterest then
				for _, handle in collected_tools do
					task.spawn(function()
						pcall(function()
							if handle and handle:IsDescendantOf(workspace) then
								stuff.rawrbxset(handle, 'Anchored', false)
								task.wait()
								firetouchinterest(handle, new_hrp, 1)
								task.wait()
								firetouchinterest(handle, new_hrp, 0)
							end
						end)
					end)
				end
			else
				for _, handle in collected_tools do
					task.spawn(function()
						pcall(function()
							if handle and handle:IsDescendantOf(workspace) then
								local original_can_collide = stuff.rawrbxget(handle, 'CanCollide')
								stuff.rawrbxset(handle, 'CanCollide', false)
								stuff.rawrbxset(handle, 'Anchored', false)

								for i = 1, 15 do
									local hrp_cf = stuff.rawrbxget(new_hrp, 'CFrame')
									stuff.rawrbxset(handle, 'CFrame', hrp_cf)
									task.wait()
								end

								stuff.rawrbxset(handle, 'CanCollide', original_can_collide)
							end
						end)
					end)
				end
			end

			task.wait(0.3)
			table.clear(collected_tools)
		end

		temp_position = temp_position * CFrame.new(10, math.random(-5, 5), 0)

		notify('dupetools', `iteration {iteration}/{amount} complete`, 1)
	end

	notify('dupetools', 'tool duplication complete', 1)
end)

cmd_library.add({'settings'}, 'manage settings', {
	{'action', 'string'},
	{'key', 'string'},
	{'value', 'string'}
}, function(vstorage, action, key, value)
	action = action and action:lower()

	if action == 'save' then
		if config.save() then
			notify('settings', 'settings saved successfully', 1)
		else
			notify('settings', 'failed to save settings', 2)
		end
	elseif action == 'load' then
		if config.load() then
			config.apply()
			notify('settings', 'settings loaded successfully', 1)
		else
			notify('settings', 'failed to load settings', 2)
		end
	elseif action == 'reset' then
		config.reset(key)
		config.apply()
		notify('settings', key and `reset setting '{key}'` or 'reset all settings', 1)
	elseif action == 'get' then
		if key then
			local val = config.get(key)
			notify('settings', `{key}: {tostring(val)}`, 4)
		else
			notify('settings', 'no key specified', 2)
		end
	elseif action == 'set' then
		if key and value then
			local parsed_value = value
			if value:lower() == 'true' then
				parsed_value = true
			elseif value:lower() == 'false' then
				parsed_value = false
			elseif tonumber(value) then
				parsed_value = tonumber(value)
			elseif key == 'open_keybind' then
				parsed_value = tostring(value):upper()
				if Enum.KeyCode[parsed_value] then
					stuff.open_keybind = Enum.KeyCode[parsed_value]
				else
					notify("settings","invalid value",1)
					return
				end
			end
			config.set(key, parsed_value)
			notify('settings', `set {key} to {tostring(parsed_value)}`, 1)
		else
			notify('settings', 'key and value required', 2)
		end
	elseif action == 'list' then
		for k, v in config.current_settings do
			notify('settings', `{k}: {tostring(v)}`, 4)
			task.wait(0.1)
		end
	else
		notify('settings', 'usage: settings <save/load/reset/get/set/list> [key] [value]', 3)
	end
end)

cmd_library.add({'prefix', 'changeprefix', 'setprefix'}, 'changes the chat command prefix', {
	{'new_prefix', 'string'}
}, function(vstorage, new_prefix)
	if not new_prefix or new_prefix == '' then
		return notify('prefix', `current prefix: '{stuff.chat_prefix or '!'}'`, 4)
	end

	stuff.chat_prefix = new_prefix

	config.set('chat_prefix', stuff.chat_prefix)
	notify('prefix', `chat prefix changed to '{stuff.chat_prefix}'`, 1)
end)

cmd_library.add({'openbind', 'setopenbind'}, 'changes the command bar open keybind', {
	{'key', 'string'}
}, function(vstorage, key)
	if not key then
		return notify('openbind', 'no key specified', 2)
	end

	local keycode = Enum.KeyCode[key:gsub("^%l", string.upper)]
	if not keycode then
		return notify('openbind', `invalid keycode '{key}'`, 2)
	end

	config.set('open_keybind', keycode.Name)
	stuff.open_keybind = keycode
	notify('openbind', `command bar keybind changed to {keycode.Name}`, 1)

	stuff.update_keybind()
end)

cmd_library.add({'clicktp', 'ctp'}, 'click to teleport (hold left alt and press lmb to teleport)', {
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unclicktp')
		return
	end

	vstorage.enabled = not vstorage.enabled
	vstorage.bypass = bypass

	if vstorage.enabled then
		notify('clicktp', `click teleport enabled{bypass and ' (bypass)' or ''}`, 1)

		if bypass then
			hook_lib.create_hook('clicktp_bypass', {
				newindex = function(self, key, value)
					if vstorage.is_teleporting then
						local hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
						if self == hrp and (key == 'CFrame' or key == 'Position') then
							return false
						end
					end
				end,
				index = function(self, key)
					if vstorage.is_teleporting then
						local hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
						if self == hrp and key == 'CFrame' then
							return vstorage.ccframe or hrp.CFrame
						elseif self == hrp and key == 'Position' then
							return vstorage.ccframe.Position or hrp.CFrame.Position
						end
					end
				end
			})
		end

		maid.add('clicktp', services.user_input_service.InputBegan, function(input, processed)
			if processed then return end

			if input.UserInputType == Enum.UserInputType.MouseButton1 and services.user_input_service:IsKeyDown(Enum.KeyCode.LeftAlt) then
				local mouse = stuff.owner:GetMouse()
				local target = mouse.Hit

				if target then
					local char = stuff.owner_char
					local hrp = char and char:FindFirstChild('HumanoidRootPart')

					if hrp then
						vstorage.is_teleporting = true
						vstorage.ccframe = hrp.CFrame
						stuff.rawrbxset(hrp, 'CFrame', target + Vector3.new(0, 4, 0))
						task.wait(0.1)
						vstorage.is_teleporting = false
					end
				end
			end
		end)
	else
		notify('clicktp', 'click teleport disabled', 1)
		maid.remove('clicktp')

		if vstorage.bypass then
			hook_lib.destroy_hook('clicktp_bypass')
		end
	end
end)

cmd_library.add({'unclicktp', 'unctp'}, 'disables click teleport', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('clicktp')

	if not vstorage.enabled then
		return notify('clicktp', 'click teleport not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('clicktp')

	if vstorage.bypass then
		hook_lib.destroy_hook('clicktp_bypass')
	end

	notify('clicktp', 'click teleport disabled', 1)
end)

cmd_library.add({'tptool', 'tpt'}, 'gives you a teleport tool', {
	{'bypass_mode', 'boolean'}
}, function(vstorage, bypass)
	notify('tptool', `giving tp tool {bypass and ' (bypass)' or ''}`, 1)

	local ccframe = stuff.owner_char:GetPivot()
	if bypass then
		local hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
		if not hrp then return end

		hook_lib.create_hook('tptool_bypass', hook_lib.presets.property_spoof(hrp, {
			CFrame = hrp.CFrame,
			Position = hrp.Position
		}))

		hook_lib.create_hook('tptool_bypass2', {
			functions = {
				[stuff.owner_char.GetPivot] = function()
					return ccframe
				end,

				[stuff.owner_char.PivotTo] = function(cf)
					ccframe = cf
				end
			}
		})
	end

	local tptool = Instance.new('Tool')
	stuff.rawrbxset(tptool, 'Name', 'tp tool')
	stuff.rawrbxset(tptool, 'RequiresHandle', false)
	stuff.rawrbxset(tptool, 'CanBeDropped', false)

	local billboard = Instance.new('BillboardGui')
	stuff.rawrbxset(billboard, 'Size', UDim2.new(0, 100, 0, 50))
	stuff.rawrbxset(billboard, 'AlwaysOnTop', true)
	stuff.rawrbxset(billboard, 'Enabled', false)

	local label = Instance.new('TextLabel')
	stuff.rawrbxset(label, 'Size', UDim2.new(1, 0, 1, 0))
	stuff.rawrbxset(label, 'BackgroundTransparency', 1)
	stuff.rawrbxset(label, 'TextColor3', Color3.new(1, 1, 1))
	stuff.rawrbxset(label, 'TextStrokeTransparency', 0.5)
	stuff.rawrbxset(label, 'Font', Enum.Font.Code)
	stuff.rawrbxset(label, 'TextSize', 14)
	stuff.rawrbxset(label, 'Parent', billboard)

	local ppart = Instance.new('Part')
	stuff.rawrbxset(ppart, 'Size', Vector3.zero)
	stuff.rawrbxset(ppart, 'Anchored', true)
	stuff.rawrbxset(ppart, 'CanCollide', false)
	stuff.rawrbxset(ppart, 'CanTouch', false)
	stuff.rawrbxset(ppart, 'CanQuery', false)
	stuff.rawrbxset(ppart, 'Transparency', 1)
	stuff.rawrbxset(billboard, 'Adornee', ppart)

	tptool.Equipped:Connect(function()
		stuff.rawrbxset(billboard, 'Parent', services.core_gui)
		stuff.rawrbxset(ppart, 'Parent', workspace.Terrain)

		maid.add('tptool_i', services.run_service.RenderStepped, function()
			local mouse = stuff.owner:GetMouse()
			local target = mouse.Hit

			if target then
				local pos = target.Position + Vector3.new(0, 1.5, 0)
				stuff.rawrbxset(ppart, 'CFrame', CFrame.new(pos))
				stuff.rawrbxset(billboard, 'Enabled', true)

				local hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
				if hrp then
					local distance = (stuff.rawrbxget(hrp, 'Position') - pos).Magnitude
					stuff.rawrbxset(label, 'Text', `distance: {math.floor(distance)}m`)
				end
			end
		end)
	end)

	tptool.Unequipped:Connect(function()
		maid.remove('tptool_i')
		stuff.rawrbxset(billboard, 'Enabled', false)
		pcall(stuff.destroy, ppart)
		pcall(stuff.destroy, billboard)

		if bypass then
			hook_lib.destroy_hook('tptool_bypass')
			hook_lib.destroy_hook('tptool_bypass2')
		end
	end)

	tptool.Activated:Connect(function()
		local mouse = stuff.owner:GetMouse()
		local pos = mouse.Hit.Position
		pos = pos + Vector3.new(0, 1.5, 0)

		local hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
		if hrp then
			ccframe = hrp.CFrame
			stuff.rawrbxset(hrp, 'CFrame', CFrame.new(pos))
		end
	end)

	stuff.rawrbxset(tptool, 'Parent', stuff.owner.Backpack)

	vstorage.tool = tptool
end)

cmd_library.add({'test'}, 'test the status of the notification system', {}, function()
	notify('test', 'default', 1)
	notify('test', 'error', 2)
	notify('test', 'warning', 3)
	notify('test', 'info', 4)
	notify('test', 'nil', nil)
end)

cmd_library.add({'logmodules', 'getmodules', 'modules'}, 'logs all loaded modules and their information', {}, function(vstorage)
	notify('logmodules', 'scanning for loaded modules...', 1)

	if not getloadedmodules then
		return notify('logmodules', 'getloadedmodules not supported by your executor', 2)
	end

	local marketplace = game:GetService('MarketplaceService')
	local modules = getloadedmodules()

	if not modules or #modules == 0 then
		return notify('logmodules', 'no modules found', 2)
	end

	notify('logmodules', `found {#modules} loaded modules, analyzing...`, 1)

	local output = `=== found {#modules} loaded modules ===\n`
	output ..= `game: {game.Name} (placeid: {game.PlaceId})\n\n`

	local asset_ids = {}
	local module_count = 0

	for i, module in modules do
		module_count += 1
		local module_name = stuff.rawrbxget(module, 'Name')
		local module_path = module:GetFullName()

		local entry = `{i}. '{module_name}'\n`
		entry ..= `   path: {module_path}\n`

		local source_ids = {}
		pcall(function()
			if decompile then
				local source = decompile(module) or ''

				for id in source:gmatch('rbxassetid://(%d+)') do
					if not table.find(source_ids, id) then
						table.insert(source_ids, id)
					end
				end

				for id in source:gmatch('require%((%d+)%)') do
					if not table.find(source_ids, id) then
						table.insert(source_ids, id)
					end
				end
			end
		end)

		if #source_ids > 0 then
			entry ..= `   referenced assets: {table.concat(source_ids, ', ')}\n`
			for _, id in source_ids do
				if not table.find(asset_ids, id) then
					table.insert(asset_ids, id)
				end
			end
		end

		output ..= entry .. '\n'
	end

	if #asset_ids > 0 then
		output ..= `\n=== asset information ({#asset_ids} unique assets) ===\n\n`
		notify('logmodules', `fetching info for {#asset_ids} assets...`, 1)

		for idx, id in ipairs(asset_ids) do
			local success, asset_info = pcall(function()
				return marketplace:GetProductInfo(tonumber(id), Enum.InfoType.Asset)
			end)

			if success and asset_info then
				local creator_name = 'unknown'
				if asset_info.Creator then
					if asset_info.Creator.Name then
						creator_name = asset_info.Creator.Name
					elseif asset_info.Creator.CreatorTargetId then
						pcall(function()
							local creator_info = marketplace:GetProductInfo(asset_info.Creator.CreatorTargetId, Enum.InfoType.Asset)
							if creator_info and creator_info.Creator then
								creator_name = creator_info.Creator.Name or 'unknown'
							end
						end)
					end
				end

				local asset_entry = `{idx}. asset {id}\n`
				asset_entry ..= `   name: '{asset_info.Name}'\n`
				asset_entry ..= `   creator: {creator_name}\n`
				asset_entry ..= `   type: {asset_info.AssetTypeId or 'unknown'}\n`
				asset_entry ..= `   description: {asset_info.Description and asset_info.Description:sub(1, 100) or 'none'}...\n\n`

				output ..= asset_entry
				print(asset_entry)
			else
				local fail_entry = `{idx}. asset {id}: failed to fetch info\n\n`
				output ..= fail_entry
				print(fail_entry)
			end

			if idx % 5 == 0 then
				task.wait(1)
			end
		end
	end

	output ..= `\n=== summary ===\n`
	output ..= `total modules: {module_count}\n`
	output ..= `referenced assets: {#asset_ids}\n`

	if setclipboard then
		setclipboard(output)
		notify('logmodules', `copied info for {module_count} modules and {#asset_ids} assets to clipboard`, 1)
	else
		notify('logmodules', `logged {module_count} modules to console (setclipboard not available)`, 3)
	end

	print('\n' .. output)
end)

cmd_library.add({'rejoin', 'rj'}, 'rejoins the server', {}, function()
	notify('rejoin', 'now rejoining', 1)
	services.teleport_service:TeleportToPlaceInstance(game.PlaceId, game.JobId, stuff.owner)
end)

cmd_library.add({'chatlogs', 'cl'}, 'toggles the chatlogs', {}, function(vstorage)
	local existing_log = vstorage.existing_log

	if existing_log then
		services.text_chat_service.OnIncomingMessage = stuff.empty_function
		pcall(stuff.destroy, existing_log)
		vstorage.existing_log = nil
		vstorage.enabled = false
		notify('chatlogs', 'chatlogs disabled', 1)
		return
	end

	vstorage.enabled = true
	local chatlog = stuff.ui.opadmin_chatlogs:Clone()
	vstorage.existing_log = chatlog
	pcall(protect_gui, chatlog)
	local ui_chatlog_template = chatlog.main_container.chatlogs.log
	ui_chatlog_template.Parent = nil

	services.text_chat_service.OnIncomingMessage = function(message)
		if message.Status == Enum.TextChatMessageStatus.Success then
			local frame = chatlog:FindFirstChildOfClass('Frame')
			local sframe = frame:FindFirstChildOfClass('ScrollingFrame')
			local label = ui_chatlog_template:Clone()

			stuff.rawrbxset(label, 'Name', tostring(message.Text))
			stuff.rawrbxset(label, 'Visible', true)
			stuff.rawrbxset(label, 'Text', tostring(message.TextSource) .. ': ' .. tostring(message.Text))
			stuff.rawrbxset(label, 'Parent', sframe)
			if #chatlog.main_container.chatlogs:GetChildren() > 3 then
				task.wait()
				stuff.rawrbxset(sframe, 'CanvasPosition', Vector2.new(0, sframe.AbsoluteCanvasSize.Y))
			end
		end
	end

	notify('chatlogs', 'chatlogs enabled', 1)
end)

cmd_library.add({'clearchatlogs', 'clearcl', 'ccl'}, 'clears the chatlogs', {}, function(vstorage)
	local existing_log = cmd_library.get_variable_storage('chatlogs').existing_log

	if existing_log then
		for _, log in existing_log.main_container.chatlogs:GetChildren() do
			if log:IsA('TextLabel') then
				pcall(stuff.destroy, log)
			end
		end
		return notify('chatlogs', 'chatlogs cleared', 1)
	end

	notify('chatlogs', 'chatlogs not enabled', 2)
end)

cmd_library.add({'help', 'cmds', 'commands'}, 'shows you this menu', {}, function(vstorage)
	vstorage.labels = vstorage.labels or {}

	local function format_command(cmd_info)
		local names_str = table.concat(cmd_info.names, ', ')

		local args_str = ''
		if cmd_info.args and #cmd_info.args > 0 then
			local arg_parts = {}
			for _, arg_data in cmd_info.args do
				if arg_data[3] == 'hidden' then
					continue
				end

				if arg_data['...'] then
					table.insert(arg_parts, `...: {arg_data['...']}`)
				else
					table.insert(arg_parts, `{arg_data[1]}: {arg_data[2]}`)
				end
			end
			if #arg_parts > 0 then
				args_str = ` [{table.concat(arg_parts, ', ')}]`
			end
		end

		return `{names_str}{args_str} - {cmd_info.description}`
	end

	local function create_label(cmd_info)
		local primary_name = cmd_info.names[1]:lower()

		if vstorage.labels[primary_name] then
			return vstorage.labels[primary_name]
		end

		local newframe = stuff.clone(stuff.ui_cmdlist_template)
		newframe.Name = primary_name
		newframe.Visible = true
		newframe.Parent = stuff.ui_cmdlist_commandlist
		newframe.TextWrapped = true
		newframe.AutomaticSize = Enum.AutomaticSize.Y
		newframe.Text = format_command(cmd_info)

		vstorage.labels[primary_name] = newframe

		return newframe
	end

	local function remove_label(cmd_data)
		local primary_name = cmd_data.names[1]:lower()
		local label = vstorage.labels[primary_name]

		if label then
			stuff.destroy(label)
			vstorage.labels[primary_name] = nil
		end
	end

	if not vstorage.initialized then
		vstorage.initialized = true

		local all_commands = cmd_library.help()
		for _, cmd_info in all_commands do
			create_label(cmd_info)
		end

		cmd_library._on_command_added = function(cmd_data)
			create_label({
				names = cmd_data.names,
				description = cmd_data.description,
				args = cmd_data.args,
				plugin = cmd_data.plugin
			})
		end

		cmd_library._on_command_removed = function(cmd_data)
			remove_label(cmd_data)
		end
	end

	stuff.show_cmdlist()
end)

cmd_library.add({'saveposition', 'savepos'}, 'save a position to load with loadpos', {}, function(vstorage)
	vstorage.pos = stuff.owner_char:GetPivot()
	local pos = vstorage.pos.Position
	notify('savepos', `saved position: x:{math.floor(pos.X)}, y:{math.floor(pos.Y)}, z:{math.floor(pos.Z)}`, 1)
end)

cmd_library.add({'loadposition', 'loadpos'}, 'load the position saved with savepos', {
	{'bypass_mode', 'boolean'}
}, function(vstorage, bypass)
	local savepos_vstorage = cmd_library.get_variable_storage('savepos')
	local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local hrp_cframe = hrp.CFrame

	if savepos_vstorage.pos then
		if bypass then
			if hrp then
				hook_lib.create_hook('loadpos_bypass', {
					newindex = function(self, key, value)
						if self == hrp and (key == 'CFrame' or key == 'Position') then
							return false
						end
					end,
					index = function(self, key)
						if self == hrp and key == 'CFrame' then
							return hrp_cframe
						elseif self == hrp and key == 'Position' then
							return hrp_cframe.Position
						end
					end
				})

				stuff.owner_char:PivotTo(savepos_vstorage.pos)

				task.wait(0.1)
				hook_lib.destroy_hook('loadpos_bypass')
			end
		else
			stuff.owner_char:PivotTo(savepos_vstorage.pos)
		end

		notify('loadpos', 'loaded position', 1)
	else
		notify('loadpos', 'you haven\'t saved a position using saveposition', 2)
	end
end)

cmd_library.add({"respawnpoint","setrespawn"},'sets your respawn point to your current location',{
	{"lasts_one_respawn","boolean"}
} ,function(vstorage,lasts1respawn)
	if vstorage.enabled ~= true then
		vstorage.enabled = true
		local cframe_set = stuff.owner_char:GetPivot()
		notify("respawnpoint","respawn point has been set",1)
		maid.add('set_respawn_point', services.run_service.Heartbeat, function()
			if stuff.owner_char:FindFirstChildOfClass("Humanoid"):GetState() == Enum.HumanoidStateType.Dead then
				if vstorage.currently_respawning ~= true then
				else
					return
				end
				vstorage.currently_respawning = true
				maid.add("currently_respawning",services.run_service.Heartbeat,function()
					if stuff.owner_char:FindFirstChildOfClass("Humanoid"):GetState() ~= Enum.HumanoidStateType.Dead and stuff.owner_char:FindFirstChild("Head") then
						maid.remove("currently_respawning")
						if lasts1respawn == true then
							maid.remove("set_respawn_point")
							vstorage.enabled = false
						end
						stuff.owner_char:PivotTo(cframe_set)
						maid.add("currently_respawning",services.run_service.Heartbeat, function()
							stuff.owner_char:PivotTo(cframe_set)
						end)
						task.delay(0.15,function()
							maid.remove("currently_respawning")
							vstorage.currently_respawning = false
						end)
					end
				end)
			end
		end)
	else
		pcall(function()
			maid.remove("set_respawn_point")
		end)
		vstorage.enabled = false
		notify("respawnpoint","respawn point has been removed",1)
	end
end)

cmd_library.add({'illusion', 'deathrespawn', 'drespawn', 'dr'}, 'makes you respawn at the position where you died', {
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unillusion')
		return
	end
	if vstorage.enabled then
		return notify('deathrespawn', 'death respawn already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.bypass = bypass
	notify('deathrespawn', `enabled death respawn{bypass and ' (bypass)' or ''}`, 1)

	local has_died = false
	local death_pos

	maid.add('death_respawn', services.run_service.Heartbeat, function()
		pcall(function()
			local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			if not humanoid then return end

			local health = stuff.rawrbxget(humanoid, 'Health')

			if not has_died and health <= 0 then
				has_died = true
				death_pos = stuff.owner_char:GetPivot()
			elseif has_died and health > 0 then
				if vstorage.bypass then
					local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
					local hrp_cframe = hrp.CFrame
					if hrp then
						hook_lib.create_hook('deathrespawn_bypass', {
							newindex = function(self, key, value)
								if self == hrp and (key == 'CFrame' or key == 'Position') then
									return false
								end
							end,
							index = function(self, key)
								if self == hrp and key == 'CFrame' then
									return hrp_cframe
								elseif self == hrp and key == 'Position' then
									return hrp_cframe.Position
								end
							end
						})

						stuff.owner_char:PivotTo(death_pos)

						task.wait(0.1)
						hook_lib.destroy_hook('deathrespawn_bypass')
					end
				else
					stuff.owner_char:PivotTo(death_pos)
				end

				if health > 1 then
					has_died = false
				end
			end
		end)
	end)
end)

cmd_library.add({'unillusion', 'undeathrespawn', 'undrespawn', 'undr'}, 'disables death respawn', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('illusion')

	if not vstorage.enabled then
		return notify('deathrespawn', 'death respawn not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('death_respawn')

	if vstorage.bypass then
		hook_lib.destroy_hook('deathrespawn_bypass')
	end

	notify('deathrespawn', 'death respawn disabled', 1)
end)

cmd_library.add({'fakelag', 'desync'}, 'creates fake lag applied on your character', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unfakelag')
		return
	end
	if vstorage.enabled then 
		return notify('fakelag', 'fakelag is already enabled', 2) 
	end

	vstorage.enabled = true
	notify('fakelag', 'enabled fakelag', 1)

	task.spawn(function()
		while vstorage.enabled do
			pcall(function()
				local anchor_part = stuff.owner_char:FindFirstChild('UpperTorso') and stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart') or stuff.rawrbxget(stuff.owner_char, 'Torso')
				stuff.rawrbxset(anchor_part, 'Anchored', true)

				local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
				for _, track in humanoid:GetPlayingAnimationTracks() do
					track:AdjustSpeed(track.Speed * 1.1)
				end

				stuff.rawrbxset(humanoid, 'Jump', true)
			end)

			task.wait(.1)

			pcall(function()
				local anchor_part = stuff.owner_char:FindFirstChild('UpperTorso') and stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart') or stuff.rawrbxget(stuff.owner_char, 'Torso')
				stuff.rawrbxset(anchor_part, 'Anchored', false)

				local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
				for _, track in humanoid:GetPlayingAnimationTracks() do
					track:AdjustSpeed(track.Speed / 1.1)
				end
			end)

			task.wait(.1)
		end
	end)
end)

cmd_library.add({'unfakelag', 'undesync'}, 'disables fake lag', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('fakelag')

	if not vstorage.enabled then
		return notify('fakelag', 'fakelag is already disabled', 2)
	end

	vstorage.enabled = false
	notify('fakelag', 'disabled fakelag', 1)
end)

cmd_library.add({'antifling', 'afling', 'antif'}, 'stops other exploiters from flinging you', {}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		notify('antifling', 'antifling enabled', 1)

		local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
		if hrp then
			vstorage.last_position = stuff.rawrbxget(hrp, 'CFrame')
		end
		vstorage.velocity_threshold = 100

		maid.add('antifling', services.run_service.Heartbeat, function()
			pcall(function()
				local char = stuff.owner.Character
				if char and char:FindFirstChild('HumanoidRootPart') then
					local hrp = char.HumanoidRootPart
					local velocity = stuff.rawrbxget(hrp, 'AssemblyLinearVelocity').Magnitude

					if velocity > vstorage.velocity_threshold then
						stuff.rawrbxset(hrp, 'CFrame', vstorage.last_position)
						stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', Vector3.zero)
						stuff.rawrbxset(hrp, 'AssemblyAngularVelocity', Vector3.zero)
						notify('antifling', `fling prevention - {math.round(velocity)} > {vstorage.velocity_threshold}`, 4)
					else
						vstorage.last_position = stuff.rawrbxget(hrp, 'CFrame')
					end
				end

				local other_players = services.players:GetPlayers()
				table.remove(other_players, table.find(other_players, stuff.owner))

				for _, v in other_players do
					if v.Character then
						for _, part in v.Character:GetDescendants() do
							if part:IsA('BasePart') then
								stuff.rawrbxset(part, 'AssemblyAngularVelocity', Vector3.zero)

								if char and char:FindFirstChild('HumanoidRootPart') then
									local part_pos = stuff.rawrbxget(part, 'Position')
									local hrp_pos = stuff.rawrbxget(char.HumanoidRootPart, 'Position')
									local part_vel = stuff.rawrbxget(part, 'AssemblyLinearVelocity').Magnitude

									if (part_pos - hrp_pos).Magnitude < 10 and part_vel > 50 then
										stuff.rawrbxset(part, 'CanCollide', false)
									end
								end
							end
						end
					end
				end
			end)
		end)
	else
		notify('antifling', 'antifling disabled', 1)
		maid.remove('antifling')
	end
end)

cmd_library.add({'unantifling', 'unafling', 'unantif'}, 'disables antifling', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('antifling')

	if not vstorage.enabled then
		return notify('antifling', 'antifling is already disabled', 2)
	end

	vstorage.enabled = false
	maid.remove('antifling')
	notify('antifling', 'disabled antifling', 1)
end)

cmd_library.add({'gettools', 'tools'}, 'attempts to steal tools from others', {}, function(vstorage)
	local count = 0

	for _, v in workspace:GetDescendants() do
		if v:IsA('Tool') or v:IsA('BackpackItem') or v:IsA('HopperBin') then
			count += 1
			stuff.rawrbxset(v, 'Parent', stuff.owner.Backpack)
		end
	end

	notify('gettools', `stole {count} tools`, 1)
end)

cmd_library.add({'reloadnetwork', 'reloadnet', 'rnetwork', 'rnet'}, 'resets your simulationradius to 1000 and forces partfling to stop', {}, function(vstorage)
	notify('reloadnetwork', 'fetching all parts, your character will be reset', 1)

	pcall(function()
		maid.remove('part_trap_follow')
	end)

	task.spawn(function()
		stuff.sim_range_reset = true
		local old_pos = stuff.owner_char:GetPivot()

		pcall(function()
			stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
			stuff.owner_char:BreakJoints()
		end)

		task.wait(.01)
		task.wait(services.players.RespawnTime + .5)
		stuff.owner_char:PivotTo(old_pos)
		task.wait(1)
		stuff.sim_range_reset = false
	end)
end)

cmd_library.add({'antivoid', 'novoid'}, 'stops the void from killing you', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unantivoid')
		return
	end

	if vstorage.enabled then
		return notify('antivoid', 'antivoid already enabled', 2)
	end

	vstorage.enabled = true
	notify('antivoid', 'enabled antivoid', 1)

	pcall(function()
		maid.remove('anti_void_connection')
	end)

	maid.add('anti_void_connection', services.run_service.Heartbeat, function()
		pcall(function()
			local pivot_pos = stuff.owner_char:GetPivot().Position
			local destroy_height = stuff.rawrbxget(workspace, 'FallenPartsDestroyHeight')

			if pivot_pos.Y <= destroy_height + 30 then
				for _, v in stuff.owner_char:GetChildren() do
					if v:IsA('BasePart') then
						pcall(function()
							stuff.rawrbxset(v, 'Velocity', Vector3.zero)
							stuff.rawrbxset(v, 'AssemblyLinearVelocity', Vector3.zero)
						end)
					end
				end
				stuff.owner_char:PivotTo(stuff.owner_char:GetPivot() * CFrame.new(0, (destroy_height * -1) + 50, 0))
			end
		end)
	end)
end)

cmd_library.add({'unantivoid', 'unnovoid'}, 'disables anti void', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('antivoid')

	if not vstorage.enabled then
		return notify('antivoid', 'antivoid not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('anti_void_connection')
	notify('antivoid', 'disabled antivoid', 1)
end)

cmd_library.add({'antivoid2', 'novoid2'}, 'sets fallenpartsdestroyheight to -inf', {}, function(vstorage)
	if vstorage.active then
		if vstorage.original_height then
			workspace.FallenPartsDestroyHeight = vstorage.original_height
			vstorage.original_height = nil
		end
		vstorage.active = false
		notify('antivoid2', 'disabled', 1)
		return
	end

	vstorage.original_height = workspace.FallenPartsDestroyHeight
	workspace.FallenPartsDestroyHeight = -9e9
	vstorage.active = true
	notify('antivoid2', 'enabled', 1)
end)

cmd_library.add({'unantivoid2', 'unnovoid2'}, 'reverts fallenpartsdestroyheight', {}, function(vstorage)
	local antivoid_storage = cmd_library.get_variable_storage('antivoid')

	if not antivoid_storage.active then
		notify('unantivoid2', 'not active', 3)
		return
	end

	if antivoid_storage.original_height then
		workspace.FallenPartsDestroyHeight = antivoid_storage.original_height
		antivoid_storage.original_height = nil
	end

	antivoid_storage.active = false
	notify('unantivoid2', 'reverted', 1)
end)

cmd_library.add({'respawn', 'reset', 'die'}, 'reset your character', {}, function(vstorage)
	notify('respawn', 'respawning your character', 1)

	stuff.owner_char:BreakJoints()
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(humanoid, 'Health', 0)
end)

cmd_library.add({'gravity', 'grav'}, 'sets workspace gravity value', {
	{'gravity', 'number'}
}, function(vstorage, gravity)
	gravity = gravity or 196.2
	notify('gravity', `gravity set to {gravity}`, 1)
	stuff.rawrbxset(workspace, 'Gravity', gravity)
end)

cmd_library.add({'serverhop', 'hop'}, 'teleports you to another server', {}, function(vstorage)
	notify('serverhop', 'searching for new server...', 3)

	local servers = {}
	local cursor = ''

	repeat
		local url = `https://games.roblox.com/v1/games/{game.PlaceId}/servers/Public?sortOrder=Asc&limit=100&cursor={cursor}`
		local success, result = pcall(function()
			return services.http:JSONDecode(game:HttpGet(url))
		end)

		if success and result.data then
			for _, server in result.data do
				if server.id ~= game.JobId and server.playing < server.maxPlayers then
					table.insert(servers, server.id)
				end
			end
			cursor = result.nextPageCursor or ''
		else
			break
		end
	until cursor == '' or #servers >= 10

	if #servers > 0 then
		local random_server = servers[math.random(1, #servers)]
		notify('serverhop', 'teleporting to new server...', 1)
		services.teleport_service:TeleportToPlaceInstance(game.PlaceId, random_server, stuff.owner)
	else
		notify('serverhop', 'no servers found, rejoining current server', 2)
		services.teleport_service:Teleport(game.PlaceId, stuff.owner)
	end
end)

cmd_library.add({'thirdperson', '3rdp', 'third'}, 'forces your camera to be third person', {}, function(vstorage)
	notify('thirdperson', 'now third-person', 1)

	stuff.rawrbxset(stuff.owner, 'CameraMaxZoomDistance', 128)
	stuff.rawrbxset(stuff.owner, 'CameraMode', Enum.CameraMode.Classic)
end)

cmd_library.add({'countcommands', 'countcmds'}, 'counts the commands very useful yes', {}, function(vstorage)
	notify('countcommands', `{#cmd_library._commands} commands`, 1)
end)

cmd_library.add({'disabletouchevent', 'disablete'}, 'disables the touched event of all parts', {
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('undisablete')
		return
	end

	if vstorage.enabled then
		return notify('disablete', 'touch event already disabled', 2)
	end

	vstorage.enabled = true
	vstorage.original_states = {}
	notify('disablete', 'touch events disabled', 1)

	for _, part in workspace:GetDescendants() do
		if part:IsA('BasePart') then
			pcall(function()
				vstorage.original_states[part] = stuff.rawrbxget(part, 'CanTouch')
				stuff.rawrbxset(part, 'CanTouch', false)
			end)
		end
	end

	maid.add('disable_touch_event', workspace.DescendantAdded, function(descendant)
		if vstorage.enabled and descendant:IsA('BasePart') then
			task.wait()
			pcall(function()
				vstorage.original_states[descendant] = stuff.rawrbxget(descendant, 'CanTouch')
				stuff.rawrbxset(descendant, 'CanTouch', false)
			end)
		end
	end)

	local reset_triggered = false

	maid.add('disable_touch_event_died', stuff.owner_char.Humanoid.Died, function()
		if reset_triggered then return end
		reset_triggered = true
		cmd_library.execute('undisablete')
	end)

	maid.add('disable_touch_event_char_added', stuff.owner.CharacterAdded, function()
		if reset_triggered then return end
		reset_triggered = true
		cmd_library.execute('undisablete')
	end)
end)

cmd_library.add({'enabletouchevent', 'enablete'}, 're-enables touch events', {}, function(vstorage)
	local disablete_vs = cmd_library.get_variable_storage('disabletouchevent')

	if not disablete_vs or not disablete_vs.enabled then
		return notify('disablete', 'touch events not disabled', 2)
	end

	disablete_vs.enabled = false
	notify('disablete', 'touch events re-enabled', 1)

	maid.remove('disable_touch_event')
	maid.remove('disable_touch_event_died')
	maid.remove('disable_touch_event_char_added')

	for part, original_state in disablete_vs.original_states or {} do
		if part and part.Parent then
			pcall(function()
				stuff.rawrbxset(part, 'CanTouch', original_state)
			end)
		end
	end

	disablete_vs.original_states = {}
end)

cmd_library.add({'translatechat', 'chattranslate'}, 'translates chat [WARNING: ITS A THIRD-PARTY TOOL]', {}, function()
	if identifyexecutor():lower():match('xeno') then
		return notify('translatechat', 'xeno is not supported', 2)
	end

	notify('translatechat', 'loading chat translator', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://raw.githubusercontent.com/x114/RobloxScripts/main/UpdatedChatTranslator'))()
	end)

	if not success then
		notify('translatechat', 'failed to load chat translator: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'remotespy', 'rspy', 'ketamine'}, 'allows you to spy on remotes [WARNING: ITS A THIRD-PARTY TOOL]', {}, function()
	notify('remotespy', 'loading remote spy', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://raw.githubusercontent.com/InfernusScripts/Ketamine/refs/heads/main/Ketamine.lua'))()
	end)
	if not success then
		notify('remotespy', 'failed to load remote spy: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'dex'}, 'dex (dex++) [WARNING: ITS A THIRD-PARTY TOOL]', {}, function()
	notify('dex', 'loading dex', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua'))()
	end)
	if not success then
		notify('dex', 'failed to load dex: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'hitbox', 'headsize', 'expandhitbox'}, 'makes head hitbox bigger', {
	{'size', 'number'},
	{'bypass_mode', 'boolean'}
}, function(vstorage, size, bypass)
	if vstorage.enabled then
		cmd_library.execute('unhitbox')
		return
	end

	size = math.clamp(size or 10, 1, 50)

	vstorage.enabled = true
	vstorage.size = size
	vstorage.bypass = bypass or false
	vstorage.original_properties = {}

	local function store_original(head)
		if vstorage.original_properties[head] then return end

		vstorage.original_properties[head] = {
			size = stuff.rawrbxget(head, 'Size'),
			transparency = stuff.rawrbxget(head, 'Transparency'),
			can_collide = stuff.rawrbxget(head, 'CanCollide'),
			massless = stuff.rawrbxget(head, 'Massless')
		}
	end

	local function expand_head(head)
		store_original(head)

		stuff.rawrbxset(head, 'Size', Vector3.new(vstorage.size, vstorage.size, vstorage.size))
		stuff.rawrbxset(head, 'Transparency', 0.75)
		stuff.rawrbxset(head, 'CanCollide', false)
		stuff.rawrbxset(head, 'Massless', true)
	end

	if bypass then
		hook_lib.create_hook('hitbox_bypass', {
			index = function(self, key)
				if not self:IsA('BasePart') or self.Name ~= 'Head' then return end

				local original = vstorage.original_properties[self]
				if not original then return end

				if key == 'Size' then
					return original.size
				elseif key == 'Transparency' then
					return original.transparency
				elseif key == 'CanCollide' then
					return original.can_collide
				end
			end,

			newindex = function(self, key, value)
				if not self:IsA('BasePart') or self.Name ~= 'Head' then return end
				if not vstorage.original_properties[self] then return end

				local blocked = {Size = true, Transparency = true, CanCollide = true}
				if blocked[key] then
					return false
				end
			end,

			namecall = function(self, ...)
				local method = getnamecallmethod()

				if not self:IsA('BasePart') or self.Name ~= 'Head' then return end
				if not vstorage.original_properties[self] then return end

				if method == 'GetPropertyChangedSignal' then
					local prop = ...
					local blocked = {Size = true, Transparency = true, CanCollide = true}
					if blocked[prop] then
						return Instance.new('BindableEvent').Event
					end
				end
			end
		})
	end

	maid.add('hitbox_update', services.run_service.Heartbeat, function()
		if not vstorage.enabled then return end

		for _, plr in services.players:GetPlayers() do
			if plr == stuff.owner then continue end
			if not plr.Character then continue end

			local head = plr.Character:FindFirstChild('Head')
			if not head then continue end

			if not vstorage.original_properties[head] then
				expand_head(head)
			else
				stuff.rawrbxset(head, 'Size', Vector3.new(vstorage.size, vstorage.size, vstorage.size))
				stuff.rawrbxset(head, 'Transparency', 0.75)
				stuff.rawrbxset(head, 'CanCollide', false)
			end
		end
	end)

	local function on_character_added(player)
		if player == stuff.owner then return end

		return function(character)
			if not vstorage.enabled then return end

			task.wait(0.1)

			local head = character:FindFirstChild('Head')
			if head then
				expand_head(head)
			end
		end
	end

	maid.add('hitbox_player_added', services.players.PlayerAdded, function(player)
		if not vstorage.enabled then return end
		maid.add(`hitbox_char_{player.UserId}`, player.CharacterAdded, on_character_added(player))
	end)

	for _, player in services.players:GetPlayers() do
		if player ~= stuff.owner then
			maid.add(`hitbox_char_{player.UserId}`, player.CharacterAdded, on_character_added(player))
		end
	end

	maid.add('hitbox_player_removing', services.players.PlayerRemoving, function(player)
		if player.Character then
			local head = player.Character:FindFirstChild('Head')
			if head then
				vstorage.original_properties[head] = nil
			end
		end
		maid.remove(`hitbox_char_{player.UserId}`)
	end)

	notify('hitbox', `enabled | size: {size}{bypass and ' | bypass: on' or ''}`, 1)
end)

cmd_library.add({'unhitbox', 'unheadsize', 'unexpandhitbox'}, 'disables hitbox expansion', {}, function()
	local vstorage = cmd_library.get_variable_storage('hitbox')

	if not vstorage or not vstorage.enabled then
		return notify('hitbox', 'hitbox not enabled', 2)
	end

	vstorage.enabled = false

	maid.remove('hitbox_update')
	maid.remove('hitbox_player_added')
	maid.remove('hitbox_player_removing')

	if vstorage.bypass then
		hook_lib.destroy_hook('hitbox_bypass')
	end

	for head, original in vstorage.original_properties do
		if head and head.Parent then
			pcall(stuff.rawrbxset, head, 'Size', original.size)
			pcall(stuff.rawrbxset, head, 'Transparency', original.transparency)
			pcall(stuff.rawrbxset, head, 'CanCollide', original.can_collide)
			pcall(stuff.rawrbxset, head, 'Massless', original.massless)
		end
	end

	table.clear(vstorage.original_properties)

	for _, player in services.players:GetPlayers() do
		maid.remove(`hitbox_char_{player.UserId}`)
	end

	notify('hitbox', 'disabled', 1)
end)

cmd_library.add({'age', 'accountage'}, 'shows account age', {
	{'player', 'player'}
}, function(vstorage, targets)
	targets = targets or {stuff.owner}

	for _, target in targets do
		local days = target.AccountAge
		local creation_date = os.date('*t', os.time() - (days * 86400))

		notify('age', `{target.Name}'s account age: {math.floor(days / 365)} year(s), {math.floor((days % 365) / 30)} month(s), {(days % 365) % 30} day(s) - created on: {creation_date.month}/{creation_date.day}/{creation_date.year}`, 1)
	end
end)

cmd_library.add({'placeid', 'pid'}, 'shows place id', {}, function(vstorage)
	notify('placeid', `place id: {game.PlaceId}`, 1)
end)

cmd_library.add({'jobid', 'jid'}, 'shows job id', {}, function(vstorage)
	notify('jobid', `job id: {game.JobId}`, 1)
end)

cmd_library.add({'fps'}, 'shows current fps', {}, function(vstorage)
	notify('fps', `fps: {stuff.avg_fps}`, 1)
end)

cmd_library.add({'ping'}, 'shows your ping', {}, function(vstorage)
	notify('ping', `ping: {string.format('%0.2f', stuff.avg_ping)} ms`, 1)
end)

cmd_library.add({'antiafk', 'noafk'}, 'prevents afk kick', {
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, et)

	if et and vstorage.enabled then
		cmd_library.execute('unantiafk')
		return
	end

	if vstorage.enabled then
		return notify('antiafk', 'anti-afk already enabled', 2)
	end

	vstorage.enabled = true
	notify('antiafk', 'anti-afk enabled', 1)

	pcall(function()
		maid.remove('anti_afk')
	end)

	maid.add('anti_afk', stuff.owner.Idled, function()
		mouse1click()
	end)
end)

cmd_library.add({'unantiafk', 'unnoafk'}, 'disables anti-afk', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('antiafk')

	if not vstorage.enabled then
		return notify('antiafk', 'anti-afk not enabled', 2)
	end

	vstorage.enabled = false
	notify('antiafk', 'anti-afk disabled', 1)
	maid.remove('anti_afk')
end)

cmd_library.add({'datalimit'}, 'sets outgoing kb/s limit', {
	{'limit', 'number'}
}, function(vstorage, limit)
	services.network_client:SetOutgoingKBPSLimit(limit)
	notify('datalimit', `data limit set to {limit}kb/s`, 1)
end)

cmd_library.add({'stopreplag', 'srl'}, 'sets IncomingReplicationLag to -1', {}, function(vstorage)
	settings():GetService('NetworkSettings').IncomingReplicationLag = -1
	stuff.stopreplag = true 
	notify('stopreplag', 'incoming replication lag set to -1', 1)
end)

cmd_library.add({'freecam', 'fcam'}, 'frees your camera from your character', {
	{'speed', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, et)
	if et and vstorage.enabled then
		cmd_library.execute('unfreecam')
		return
	end
	if vstorage.enabled then
		return notify('freecam','freecam already enabled',1)
	end

	vstorage.enabled = true
	if tonumber(speed) then
		vstorage.speed = tonumber(speed)
	else
		vstorage.speed = 1
	end
	notify('freecam','freecam enabled',1)

	local cam = workspace.CurrentCamera
	vstorage.old_subject = cam.CameraSubject
	vstorage.old_parent = stuff.owner_char.Parent
	vstorage.old_speed = stuff.owner_char:FindFirstChildOfClass('Humanoid').WalkSpeed
	local flight_part = Instance.new('Part', workspace)
	vstorage.part = flight_part
	stuff.owner_char:FindFirstChildOfClass('Humanoid').WalkSpeed = 0
	flight_part.CFrame = stuff.owner_char:GetPivot()
	flight_part.Anchored = true
	flight_part.Transparency = 1
	flight_part.CanCollide = false
	workspace.CurrentCamera.CameraSubject = flight_part
	stuff.owner_char.Parent = nil
	local control_module = require(stuff.owner.PlayerScripts:WaitForChild('PlayerModule'):WaitForChild('ControlModule'))
	maid.add('freecam', services.run_service.Heartbeat, function()
		pcall(function()
			local old_pos = flight_part.Position
			flight_part.CFrame = CFrame.lookAt(old_pos, workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -250).Position)
			stuff.owner_char.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero

			if services.user_input_service:GetFocusedTextBox() == nil then else return end
			local direction = Vector3.new(0,0,0)
			if services.user_input_service:IsKeyDown(Enum.KeyCode.W) then
				direction += Vector3.new(0,0,-1)
			end
			if services.user_input_service:IsKeyDown(Enum.KeyCode.A) then
				direction += Vector3.new(-1,0,0)
			end
			if services.user_input_service:IsKeyDown(Enum.KeyCode.S) then
				direction += Vector3.new(0,0,1)
			end
			if services.user_input_service:IsKeyDown(Enum.KeyCode.D) then
				direction += Vector3.new(1,0,0)
			end
			local offset = Vector3.new(
				direction.X * vstorage.speed,
				direction.Y * vstorage.speed,
				direction.Z * vstorage.speed
			)

			flight_part.CFrame *= CFrame.new(offset)
		end)
	end)
end)

cmd_library.add({'unfreecam', 'unfcam'}, 'reattach camera to character', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('freecam')

	if not vstorage.enabled then
		return notify('freecam','freecam not enabled','1')
	end
	vstorage.enabled = false
	notify('freecam','freecam disabled',1)

	maid.remove('freecam')
	stuff.owner_char.Parent = vstorage.old_parent
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	stuff.owner_char:FindFirstChildOfClass('Humanoid').WalkSpeed = vstorage.old_speed or stuff.default_ws
	workspace.CurrentCamera.CameraSubject = vstorage.old_subject or stuff.owner_char:FindFirstChildOfClass('Humanoid')
	pcall(function()
		stuff.destroy(vstorage.part)
	end)
end)

cmd_library.add({'maxzoom'}, 'sets max camera zoom distance', {
	{'distance', 'number'}
}, function(vstorage, distance)
	distance = distance or 128
	notify('maxzoom', `max zoom set to {distance}`, 1)
	stuff.rawrbxset(stuff.owner, 'CameraMaxZoomDistance', distance)
end)

cmd_library.add({'minzoom'}, 'sets min camera zoom distance', {
	{'distance', 'number'}
}, function(vstorage, distance)
	distance = distance or 0.5
	notify('minzoom', `min zoom set to {distance}`, 1)
	stuff.rawrbxset(stuff.owner, 'CameraMinZoomDistance', distance)
end)

cmd_library.add({'fixcam', 'resetcam'}, 'resets camera properties', {}, function(vstorage)
	notify('fixcam', 'camera reset', 1)

	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	stuff.rawrbxset(cam, 'CameraType', Enum.CameraType.Custom)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(cam, 'CameraSubject', humanoid)
	stuff.rawrbxset(cam, 'FieldOfView', 70)
	stuff.rawrbxset(stuff.owner, 'CameraMaxZoomDistance', 128)
	stuff.rawrbxset(stuff.owner, 'CameraMinZoomDistance', 0.5)
end)

cmd_library.add({'deleteplayer', 'delplayer'}, 'deletes a player\'s character client sided', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('deleteplayer', 'player not found', 2)
	end

	for _, target in targets do
		if target.Character then
			stuff.destroy(target.Character)
			notify('deleteplayer', `deleted {target.Name}`, 1)
		end
	end
end)

cmd_library.add({'kick'}, 'kicks a player on client side', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('kick', 'player not found', 2)
	end

	for _, target in targets do
		pcall(function()
			stuff.rawrbxset(target, 'Parent', nil)
		end)
		notify('kick', `kicked {target.Name}`, 1)
	end
end)

cmd_library.add({'skydive'}, 'launches you into the sky', {
	{'height', 'number'}
}, function(vstorage, height)
	height = height or 500
	notify('skydive', `launching {height} studs up`, 1)

	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	if hrp then
		local hrp_cf = stuff.rawrbxget(hrp, 'CFrame')
		stuff.rawrbxset(hrp, 'CFrame', hrp_cf + Vector3.new(0, height, 0))
	end
end)

cmd_library.add({'fpsboost', 'performancemode'}, 'optimizes game for better fps', {}, function(vstorage)
	notify('fpsboost', 'applying fps boost', 1)

	for _, v in workspace:GetDescendants() do
		pcall(function()
			if v:IsA('BasePart') then
				stuff.rawrbxset(v, 'Material', Enum.Material.SmoothPlastic)
				stuff.rawrbxset(v, 'Reflectance', 0)
			elseif v:IsA('Decal') or v:IsA('Texture') then
				stuff.destroy(v)
			elseif v:IsA('ParticleEmitter') or v:IsA('Trail') or v:IsA('Smoke') or v:IsA('Fire') or v:IsA('Sparkles') then
				stuff.destroy(v)
			elseif v:IsA('MeshPart') then
				stuff.rawrbxset(v, 'Material', Enum.Material.SmoothPlastic)
				stuff.rawrbxset(v, 'Reflectance', 0)
				stuff.rawrbxset(v, 'TextureID', '')
			elseif v:IsA('SpecialMesh') then
				stuff.rawrbxset(v, 'TextureId', '')
			end
		end)
	end

	for _, v in services.lighting:GetChildren() do
		if not v:IsA('Sky') and not v:IsA('Atmosphere') then
			pcall(stuff.destroy, v)
		end
	end

	pcall(function()
		stuff.rawrbxset(services.lighting, 'GlobalShadows', false)
		stuff.rawrbxset(services.lighting, 'FogEnd', 100000)
		stuff.rawrbxset(services.lighting, 'Brightness', 1)
	end)

	notify('fpsboost', 'fps boost applied', 1)
end)

cmd_library.add({'userid', 'id'}, 'shows the user id of a player', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('userid', 'player not found', 2)
	end

	local target = targets[1]
	notify('userid', `{target.Name}'s id: {target.UserId}`, 1)
end)

cmd_library.add({'copyuserid', 'copyid'}, 'copies a player\'s user id to clipboard', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('copyid', 'player not found', 2)
	end

	local target = targets[1]
	setclipboard(tostring(target.UserId))
	notify('copyid', `copied {target.Name}'s id: {target.UserId}`, 1)
end)

cmd_library.add({'copyplace'}, 'copies place id to clipboard', {}, function(vstorage)
	setclipboard(tostring(game.PlaceId))
	notify('copyplace', `copied place id: {game.PlaceId}`, 1)
end)

cmd_library.add({'copyjob'}, 'copies job id to clipboard', {}, function(vstorage)
	setclipboard(game.JobId)
	notify('copyjob', 'copied job id', 1)
end)

cmd_library.add({'coords', 'position', 'pos'}, 'shows your current position', {}, function(vstorage)
	local pos = stuff.owner_char and stuff.owner_char:GetPivot().Position
	if not pos then
		return notify('coords', 'no character found', 2)
	end
	notify('coords', `position: {math.floor(pos.X)}, {math.floor(pos.Y)}, {math.floor(pos.Z)}`, 1)
end)

cmd_library.add({'copyposition', 'copycoords', 'copypos'}, 'copies your current position to clipboard', {}, function(vstorage)
	local pos = stuff.owner_char and stuff.owner_char:GetPivot().Position
	if not pos then
		return notify('copyposition', 'no character found', 2)
	end

	setclipboard(`{pos.X},{pos.Y},{pos.Z}`)
	notify('copyposition', `copied exact position`, 1)
end)

cmd_library.add({'saveinstance', 'savegame'}, 'saves the game instance', {}, function(vstorage)
	notify('saveinstance', 'saving instance', 1)
	saveinstance(game)
end)

cmd_library.add({'zerovelocity', 'zerovel', 'novel'}, 'stops all velocity on your character', {}, function(vstorage)
	notify('zerovelocity', 'velocity stopped', 1)

	for _, part in stuff.owner_char:GetDescendants() do
		if part:IsA('Part') or part:IsA("MeshPart") then
			stuff.rawrbxset(part, 'Velocity', Vector3.zero)
			stuff.rawrbxset(part, 'RotVelocity', Vector3.zero)
			stuff.rawrbxset(part, 'AssemblyLinearVelocity', Vector3.zero)
			stuff.rawrbxset(part, 'AssemblyAngularVelocity', Vector3.zero)
		end
	end
end)

cmd_library.add({'chat', 'say'}, 'says something in chat', {
	{['...'] = 'string'}
}, function(vstorage, ...)
	local message = table.concat({...}, ' ')
	if message == '' then
		return notify('chat', 'provide a message to say', 2)
	end

	notify('chat', `saying '{message}'`, 1)

	services.text_chat_service.TextChannels.RBXGeneral:SendAsync(message)
end)



cmd_library.add({'spamchat'}, 'spams chat with a message', {
	{'interval', 'number'}
}, function(vstorage, interval, ...)
	if vstorage.enabled then
		return notify('spamchat', 'spam chat already enabled', 2)
	end

	local message = table.concat({...}, ' ')
	if message == '' then
		return notify('spamchat', 'provide a message to spam', 2)
	end

	interval = interval or 0.5

	vstorage.enabled = true
	vstorage.message = message
	notify('spamchat', `spamming '{message}'`, 1)

	task.spawn(function()
		while task.wait(interval) and vstorage.enabled do
			pcall(function()
				services.text_chat_service.TextChannels.RBXGeneral:SendAsync(vstorage.message)
			end)
		end
	end)
end)

cmd_library.add({'unspamchat'}, 'stops spam chat', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('spamchat')

	if not vstorage.enabled then
		return notify('spamchat', 'spam chat not enabled', 2)
	end

	vstorage.enabled = false
	notify('spamchat', 'spam chat disabled', 1)
end)

cmd_library.add({'autopickup', 'apickup'}, 'automatically picks up tools', {
	{'range', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, range, et)
	if not firetouchinterest then
		return notify('autopickup', 'firetouchinterest not found', 2)
	end

	if et and vstorage.enabled then
		cmd_library.execute('unautopickup')
		return
	end
	if vstorage.enabled then
		return notify('autopickup', 'auto pickup already enabled', 2)
	end

	range = range or 10

	vstorage.enabled = true
	notify('autopickup', 'auto pickup enabled', 1)

	maid.add('auto_pickup', services.run_service.Heartbeat, function()
		local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
		local hrp_pos = stuff.rawrbxget(hrp, 'Position')

		for _, v in workspace:GetDescendants() do
			if v:IsA('Tool') and v:FindFirstChild('Handle') then
				local handle_pos = stuff.rawrbxget(v.Handle, 'Position')
				if (hrp_pos - handle_pos).Magnitude <= range then
					firetouchinterest(v.Handle, hrp, 0)
					firetouchinterest(v.Handle, hrp, 1)
				end
			end
		end
	end)
end)

cmd_library.add({'unautopickup', 'unapickup'}, 'disables auto pickup', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('autopickup')

	if not vstorage.enabled then
		return notify('autopickup', 'auto pickup not enabled', 2)
	end

	vstorage.enabled = false
	notify('autopickup', 'auto pickup disabled', 1)
	maid.remove('auto_pickup')
end)

cmd_library.add({'loop'}, 'loops a command at specified interval', {
	{'interval', 'number'},
	{'command', 'string'},
	{['...'] = 'string'}
}, function(vstorage, interval, cmd_name, ...)
	if not cmd_name then
		return notify('loop', 'no command specified', 2)
	end

	interval = interval or 0.5
	local args = {...}

	local similar = cmd_library.find_similar(cmd_name:lower())
	local matched = false
	for _, name in similar do
		if name:lower() == cmd_name:lower() then
			matched = true
			break
		end
	end

	if not matched then
		if #similar > 0 then
			return notify('loop', `command '{cmd_name}' not found. did you mean: {table.concat(similar, ', ')}?`, 2)
		else
			return notify('loop', `command '{cmd_name}' not found`, 2)
		end
	end

	vstorage.loops = vstorage.loops or {}
	local loop_id = `loop_{cmd_name:lower()}`

	if vstorage.loops[loop_id] then
		maid.remove(loop_id)
		vstorage.loops[loop_id] = nil
	end

	vstorage.loops[loop_id] = {
		command = cmd_name:lower(),
		args = args,
		interval = interval
	}

	notify('loop', `looping '{cmd_name}' every {interval}s`, 1)

	task.spawn(function()
		while vstorage.loops[loop_id] do
			cmd_library.execute(cmd_name:lower(), unpack(args))
			task.wait(interval)
		end
	end)
end)

cmd_library.add({'unloop'}, 'stops looping a command', {
	{'command', 'string'}
}, function(vstorage, cmd_name)
	local loop_vs = cmd_library.get_variable_storage('loop')

	if not loop_vs or not loop_vs.loops then
		return notify('unloop', 'no active loops', 2)
	end

	if cmd_name then
		local loop_id = `loop_{cmd_name:lower()}`
		if loop_vs.loops[loop_id] then
			loop_vs.loops[loop_id] = nil
			notify('unloop', `stopped looping '{cmd_name}'`, 1)
		else
			notify('unloop', `no loop found for '{cmd_name}'`, 2)
		end
	else
		local count = 0
		for _ in loop_vs.loops do
			count = count + 1
		end
		loop_vs.loops = {}
		notify('unloop', `stopped {count} loops`, 1)
	end
end)

cmd_library.add({'spam'}, 'spams a command', {
	{'times', 'number'},
	{'delay', 'number'},
	{['...'] = 'string'}
}, function(vstorage, times, delay, ...)
	times = times or 10
	local args = {...}
	local cmd_name = args[1]
	table.remove(args, 1)

	notify('spam', `spamming command '{cmd_name}' {times} times`, 1)

	for i = 1, times do
		cmd_library.execute(cmd_name, unpack(args))
		if delay > 0 then
			task.wait(delay or 0.1)
		end
	end
end)

cmd_library.add({'reach', 'r'}, 'increases your tool handle size', {
	{'reach', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, reach, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unreach')
		return
	end

	reach = reach or 15

	local tool = stuff.owner_char:FindFirstChildOfClass('Tool') or stuff.owner.Backpack:FindFirstChildOfClass('Tool')
	if not tool then
		return notify('reach', 'equip a tool first', 2)
	end

	local tool_handle = stuff.rawrbxget(tool, 'Handle')
	if not tool_handle then
		return notify('reach', 'tool has no handle', 2)
	end

	if vstorage.enabled then
		return notify('reach', 'reach already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.tool = tool
	vstorage.original_size = tool_handle.Size
	vstorage.original_transparency = tool_handle.Transparency
	notify('reach', `enabled reach ({reach} studs){bypass and ' (bypass)' or ''}`, 1)

	if bypass then
		hook_lib.create_hook('reach_bypass', hook_lib.presets.property_spoof(tool_handle, {
			Size = tool_handle.Size,
			Transparency = tool_handle.Transparency
		}))
	end

	stuff.rawrbxset(tool_handle, 'Size', Vector3.new(reach, reach, reach))
	stuff.rawrbxset(tool_handle, 'Transparency', 0.8)
end)

cmd_library.add({'unreach', 'unr'}, 'disables reach', {}, function(vstorage)
	local reach_storage = cmd_library.get_storage('reach')
	if not reach_storage or not reach_storage.enabled then
		return notify('reach', 'reach is not enabled', 2)
	end

	local tool_handle = stuff.rawrbxget(reach_storage.tool, 'Handle')
	if tool_handle then
		stuff.rawrbxset(tool_handle, 'Size', reach_storage.original_size)
		stuff.rawrbxset(tool_handle, 'Transparency', reach_storage.original_transparency)
	end

	reach_storage.enabled = false
	hook_lib.destroy_hook('reach_bypass')
	notify('reach', 'disabled reach', 1)
end)

cmd_library.add({'touchreach', 'treach', 'tr'}, 'adds touch-based reach to your tool', {
	{'reach', 'number'},
	{'use_handle','boolean'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, reach, use_handle, bypass, et)
	if not firetouchinterest then
		return notify('touchreach', 'firetouchinterest not found', 2)
	end
	if et and vstorage.enabled then
		cmd_library.execute('untouchreach')
		return
	end

	reach = reach or 15

	local tool = stuff.owner_char:FindFirstChildOfClass('Tool') or stuff.owner.Backpack:FindFirstChildOfClass('Tool')
	if not tool then
		return notify('touchreach', 'equip a tool first', 2)
	end

	local tool_handle = stuff.rawrbxget(tool, 'Handle')
	if not tool_handle then
		return notify('touchreach', 'tool has no handle', 2)
	end

	if vstorage.enabled then
		return notify('touchreach', 'touchreach already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.tool = tool
	notify('touchreach', `enabled touchreach ({reach} studs){bypass and ' (bypass)' or ''}`, 1)

	if bypass then
		hook_lib.create_hook('touchreach_bypass', hook_lib.presets.property_spoof(tool_handle, {
			Size = tool_handle.Size,
			Position = tool_handle.Position,
			CFrame = tool_handle.CFrame
		}))
	end

	maid.add('touchreach_loop', services.run_service.Heartbeat, function()
		pcall(function()
			if not vstorage.enabled then return end
			if use_handle ~= true then
				local handle_pos = stuff.rawrbxget(tool_handle, 'Position')

				for _, v in workspace:GetDescendants() do
					if (v.Name == 'HumanoidRootPart' or v.Name == 'Head' or v.Name == 'Torso' or v.Name == 'UpperTorso') then
						local char = v.Parent
						if char and char ~= stuff.owner_char and char:FindFirstChildOfClass('Humanoid') then
							local humanoid = char:FindFirstChildOfClass('Humanoid')
							if humanoid and humanoid.Health > 0 then
								local v_pos = stuff.rawrbxget(v, 'Position')
								if (handle_pos - v_pos).Magnitude <= reach then
									firetouchinterest(v, tool_handle, 0)
									firetouchinterest(v, tool_handle, 1)
								end
							end
						end
					end
				end
			else
				local handle_pos = stuff.rawrbxget(tool_handle, 'Position')

				for _, v in workspace:GetDescendants() do
					if (v.Name == 'HumanoidRootPart' or v.Name == 'Head' or v.Name == 'Torso' or v.Name == 'UpperTorso') then
						local char = v.Parent
						if char and char ~= stuff.owner_char and char:FindFirstChildOfClass('Humanoid') then
							local humanoid = char:FindFirstChildOfClass('Humanoid')
							if humanoid and humanoid.Health > 0 then
								local v_pos = stuff.rawrbxget(v, 'Position')
								if (handle_pos - v_pos).Magnitude <= reach then
									for _, tool_part in tool:GetChildren() do
										if tool_part:IsA("BasePart") or tool_part:IsA("Part") or tool_part:IsA("MeshPart") or tool_part:IsA("UnionOperation") or tool_part.Name:lower() == "hitbox" then
											firetouchinterest(v, tool_part, 0)
											firetouchinterest(v, tool_part, 1)
											if tool_part.Name:lower() == "hitbox" then
												return
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end)
	end)
end)

cmd_library.add({'untouchreach', 'untreach', 'untr'}, 'disables touch reach', {}, function(vstorage)
	local touchreach_storage = cmd_library.get_storage('touchreach')
	if not touchreach_storage or not touchreach_storage.enabled then
		return notify('touchreach', 'touchreach is not enabled', 2)
	end

	touchreach_storage.enabled = false
	maid.remove('touchreach_loop')
	hook_lib.destroy_hook('touchreach_bypass')
	notify('touchreach', 'disabled touchreach', 1)
end)

stuff.real_char, stuff.fakechars = nil, {}
cmd_library.add({'fakecharacter', 'fakechar', 'fc'}, 'creates a r6 fake character that you can control', {}, function(vstorage)
	notify('fakecharacter', 'creating r6 fake character', 1)

	local desc = services.players:GetHumanoidDescriptionFromUserId(stuff.owner.UserId)
	local new_character = services.players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	stuff.rawrbxset(new_character, 'Name', stuff.owner.Name)

	local humanoid = stuff.rawrbxget(new_character, 'Humanoid')
	stuff.rawrbxset(humanoid, 'DisplayName', stuff.owner.DisplayName)

	if not stuff.real_char then
		stuff.real_char = stuff.owner_char
		stuff.rawrbxset(stuff.real_char, 'Parent', nil)
	else
		table.insert(stuff.fakechars, stuff.owner_char)
	end

	new_character:PivotTo(stuff.owner_char:GetPivot())
	stuff.rawrbxset(stuff.owner, 'Character', new_character)
	stuff.owner_char = new_character
	stuff.rawrbxset(new_character, 'Parent', workspace)
end)

cmd_library.add({'r15fakecharacter', 'r15fakechar', 'r15fc'}, 'creates a r15 fake character that you can control', {}, function(vstorage)
	notify('r15fakecharacter', 'creating r15 fake character', 1)

	local desc = services.players:GetHumanoidDescriptionFromUserId(stuff.owner.UserId)
	local new_character = services.players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	stuff.rawrbxset(new_character, 'Name', stuff.owner.Name)

	local humanoid = stuff.rawrbxget(new_character, 'Humanoid')
	stuff.rawrbxset(humanoid, 'DisplayName', stuff.owner.DisplayName)

	if not stuff.real_char then
		stuff.real_char = stuff.owner_char
		stuff.rawrbxset(stuff.real_char, 'Parent', nil)
	else
		table.insert(stuff.fakechars, stuff.owner_char)
	end

	new_character:PivotTo(stuff.owner_char:GetPivot())
	stuff.rawrbxset(stuff.owner, 'Character', new_character)
	stuff.owner_char = new_character
	stuff.rawrbxset(new_character, 'Parent', workspace)
end)

cmd_library.add({'unfakecharacter', 'unfakechar', 'unfc'}, 'brings you back to your real character', {}, function(vstorage)
	if not stuff.real_char then
		return notify('unfakecharacter', 'you are not using a fake character', 2)
	end

	notify('unfakecharacter', 'returning to real character', 1)

	local current_pos = stuff.owner_char:GetPivot()

	for _, fake in stuff.fakechars do
		pcall(stuff.destroy, fake)
	end

	if stuff.owner_char ~= stuff.real_char then
		pcall(stuff.destroy, stuff.owner_char)
	end

	stuff.rawrbxset(stuff.real_char, 'Parent', workspace)
	stuff.rawrbxset(stuff.owner, 'Character', stuff.real_char)
	stuff.owner_char = stuff.real_char
	task.wait(0.2)
	stuff.real_char:PivotTo(current_pos)

	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	local humanoid = stuff.rawrbxget(stuff.real_char, 'Humanoid')
	stuff.rawrbxset(cam, 'CameraSubject', humanoid)

	for _, v in stuff.real_char:GetDescendants() do
		if v:IsA('LocalScript') then
			stuff.rawrbxset(v, 'Enabled', false)
			stuff.rawrbxset(v, 'Enabled', true)
		end
	end

	table.clear(stuff.fakechars)
	stuff.real_char = nil
end)

cmd_library.add({"revive"},'attempts to stop oneshots',{},function(vstorage)
	notify("revive","activated revive",1)
	local pc = stuff.owner_char
	local Older;Older=pc:FindFirstChildOfClass("Humanoid").Health
	local reload = true
	task.spawn(function()
		repeat
			game:GetService("RunService").RenderStepped:Wait()
			pcall(function()
				if pc:FindFirstChildOfClass("Humanoid"):GetState() ~= Enum.HumanoidStateType.FallingDown and pc:FindFirstChildOfClass("Humanoid"):GetState() ~= Enum.HumanoidStateType.Swimming and pc:FindFirstChildOfClass("Humanoid"):GetState() ~= Enum.HumanoidStateType.Seated and pc:FindFirstChildOfClass("Humanoid"):GetState() ~= Enum.HumanoidStateType.Jumping and  pc:FindFirstChildOfClass("Humanoid"):GetState() ~= Enum.HumanoidStateType.Freefall then
					pc:FindFirstChildOfClass("Humanoid"):ChangeState(Enum.HumanoidStateType.Running)
				end
			end)
		until rawequal(reload,false)
	end)
	task.spawn(function()
		repeat
			task.wait(0.13)
			pcall(function()
				if rawequal(reload,true) then
					Older=pc:FindFirstChildOfClass("Humanoid").Health
				end
			end)
		until pc:FindFirstChildOfClass("Humanoid").Health <= 0
	end)
	local idk
	pc:FindFirstChildOfClass("Humanoid"):SetStateEnabled(Enum.HumanoidStateType.Dead,false)
	pc:FindFirstChildOfClass("Humanoid").RequiresNeck = false
	pc:FindFirstChildOfClass("Humanoid").BreakJointsOnDeath = false
	idk = pc:FindFirstChildOfClass("Humanoid"):GetPropertyChangedSignal("Health"):Connect(function()
		local r;r = pc:FindFirstChildOfClass("Humanoid").Health
		pc:FindFirstChildOfClass("Humanoid"):ChangeState(Enum.HumanoidStateType.Running)
		if tonumber(Older)>tonumber(r) then
			pc:FindFirstChildOfClass("Humanoid"):ChangeState(Enum.HumanoidStateType.Running)
			pc:FindFirstChildOfClass("Humanoid"):SetStateEnabled(Enum.HumanoidStateType.Dead,false)
			pc:FindFirstChildOfClass("Humanoid").Parent = game:GetService("ReplicatedStorage")
			game:GetService("ReplicatedStorage"):FindFirstChild("Humanoid").Parent = pc
			if r<=5 then
				idk:Disconnect()
				delay(0.02,function()
					reload = false
				end)
			end
		else
			Older = r
		end
	end)
end)

cmd_library.add({'discord', 'invite'}, 'copies the discord invite', {}, function(vstorage)
	if setclipboard then
		setclipboard('https://discord.gg/StHSWMjcnk')
		notify('discord', 'discord invite copied to clipboard', 1)
	else
		notify('discord', 'setclipboard not supported', 2)
	end
end)

cmd_library.add({'btools', 'bt'}, 'gives client-sided btools', {}, function(vstorage)
	local Clone = Instance.new('HopperBin')
	local Hammer = Instance.new('HopperBin')
	local Grab = Instance.new('HopperBin')

	stuff.rawrbxset(Clone, 'BinType', Enum.BinType.Clone)
	stuff.rawrbxset(Hammer, 'BinType', Enum.BinType.Hammer)
	stuff.rawrbxset(Grab, 'BinType', Enum.BinType.Grab)

	stuff.rawrbxset(Clone, 'Parent', stuff.owner.Backpack)
	stuff.rawrbxset(Hammer, 'Parent', stuff.owner.Backpack)
	stuff.rawrbxset(Grab, 'Parent', stuff.owner.Backpack)

	notify('btools', 'gave btools', 1)
end)

-- c3: fun/trolling

cmd_library.add({'loopoof', 'oofloop'}, 'loops character sounds for all players', {}, function(vstorage)
	if vstorage.active then
		return notify('loopoof', 'already active', 3)
	end

	vstorage.active = true
	notify('loopoof', 'enabled', 1)

	local loop_thread = task.spawn(function()
		while vstorage.active do
			task.wait(0.1)
			for _, plr in services.players:GetPlayers() do
				local head = plr.Character and plr.Character:FindFirstChild('Head')
				if head then
					for _, child in head:GetChildren() do
						if child:IsA('Sound') and not child.Playing then
							child.Playing = true
						end
					end
				end
			end
		end
	end)

	maid.add('loopoof_task', loop_thread)
end)

cmd_library.add({'unloopoof', 'unoofloop'}, 'stops loopoof', {}, function(vstorage)
	local oof_storage = cmd_library.get_variable_storage('loopoof')

	if not oof_storage.active then
		notify('unloopoof', 'not active', 3)
		return
	end

	oof_storage.active = false
	maid.remove('loopoof_task')
	notify('unloopoof', 'disabled', 1)
end)

cmd_library.add({'split', 'removewaist'}, 'destroys waist joint (r15 only)', {}, function(vstorage)
	local humanoid = stuff.owner_char and stuff.owner_char:FindFirstChildOfClass('Humanoid')
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		notify('split', 'requires r15 rig', 2)
		return
	end

	local upper_torso = stuff.owner_char:FindFirstChild('UpperTorso')
	local waist = upper_torso and upper_torso:FindFirstChild('Waist')
	if waist then
		stuff.destroy(waist)
		notify('split', 'waist joint removed', 1)
	else
		notify('split', 'waist joint not found', 2)
	end
end)

cmd_library.add({'bhop', 'bunnyhop', 'strafe'}, 'source engine style bunnyhop', {
	{'max_speed', 'number'},
	{'air_accel', 'number'},
	{'auto_hop', 'boolean'},
	{'auto_strafe', 'boolean'},
	{'scroll_jump', 'boolean'},
	{'show_hud', 'boolean'},
	{'custom_camera', 'boolean'}
}, function(vstorage, max_speed, air_accel, auto_hop, auto_strafe, scroll_jump, show_hud, custom_camera)
	if vstorage.enabled then
		return notify('bhop', 'already enabled', 3)
	end

	vstorage.enabled = true
	vstorage.max_speed = math.clamp(max_speed or 120, 16, 500)
	vstorage.air_accel = math.clamp(air_accel or 800, 1, 2000)
	vstorage.auto_hop = auto_hop ~= false
	vstorage.auto_strafe = auto_strafe or false
	vstorage.scroll_jump = scroll_jump ~= false
	vstorage.show_hud = show_hud ~= false
	vstorage.custom_camera = custom_camera ~= false

	vstorage.holding_jump = false
	vstorage.last_mouse_x = 0
	vstorage.scroll_queue = 0
	vstorage.last_scroll = 0
	vstorage.pre_hop_vel = Vector3.zero
	vstorage.last_grounded = true
	vstorage.velocity_dir = Vector3.zero
	vstorage.jump_count = 0
	vstorage.peak_speed = 0
	vstorage.last_speed = 0

	vstorage.camera_yaw = 0
	vstorage.camera_pitch = 0
	vstorage.camera_distance = 8
	vstorage.camera_height_offset = 2
	vstorage.camera_sensitivity = 1
	vstorage.original_camera_type = nil
	vstorage.mouse_locked = false

	vstorage.hud_gui = nil

	notify('bhop', `enabled | max: {vstorage.max_speed} | air accel: {vstorage.air_accel}`, 1)

	if vstorage.custom_camera then
		local camera = workspace.CurrentCamera
		vstorage.original_camera_type = camera.CameraType
		camera.CameraType = Enum.CameraType.Scriptable

		services.user_input_service.MouseBehavior = Enum.MouseBehavior.LockCenter
		vstorage.mouse_locked = true

		local look = camera.CFrame.LookVector
		vstorage.camera_yaw = math.atan2(-look.X, -look.Z)
		vstorage.camera_pitch = math.clamp(math.asin(look.Y), -math.rad(60), math.rad(60))
	end

	if vstorage.show_hud then
		local gui = Instance.new('ScreenGui')
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true

		local container = Instance.new('Frame')
		container.Name = 'bhop_hud'
		container.Size = UDim2.new(0, 120, 0, 32)
		container.Position = UDim2.new(0.5, -60, 0.9, 0)
		container.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		container.BackgroundTransparency = 0.5
		container.BorderSizePixel = 0
		container.Parent = gui

		local speed_text = Instance.new('TextLabel')
		speed_text.Name = 'speed'
		speed_text.Size = UDim2.new(1, 0, 0, 18)
		speed_text.Position = UDim2.new(0, 0, 0, 2)
		speed_text.BackgroundTransparency = 1
		speed_text.Font = Enum.Font.RobotoMono
		speed_text.TextSize = 16
		speed_text.TextColor3 = Color3.fromRGB(255, 255, 255)
		speed_text.RichText = true
		speed_text.Text = '<b>0</b>'
		speed_text.Parent = container

		local speed_bar_bg = Instance.new('Frame')
		speed_bar_bg.Name = 'bar_bg'
		speed_bar_bg.Size = UDim2.new(1, -8, 0, 2)
		speed_bar_bg.Position = UDim2.new(0, 4, 1, -6)
		speed_bar_bg.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
		speed_bar_bg.BorderSizePixel = 0
		speed_bar_bg.Parent = container

		local speed_bar = Instance.new('Frame')
		speed_bar.Name = 'bar'
		speed_bar.Size = UDim2.new(0, 0, 1, 0)
		speed_bar.BackgroundColor3 = Color3.fromRGB(100, 255, 100)
		speed_bar.BorderSizePixel = 0
		speed_bar.Parent = speed_bar_bg

		protect_gui(gui)
		vstorage.hud_gui = gui
		vstorage.speed_text = speed_text
		vstorage.speed_bar = speed_bar
	end

	local function raycast_ground(hrp)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {stuff.owner_char}
		params.FilterType = Enum.RaycastFilterType.Exclude
		return workspace:Raycast(hrp.Position, Vector3.new(0, -3.5, 0), params)
	end

	local function get_camera_vectors()
		local yaw = vstorage.camera_yaw
		local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local side = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
		return forward, side
	end

	local function get_input_keys()
		local uis = services.user_input_service
		return {
			w = uis:IsKeyDown(Enum.KeyCode.W),
			a = uis:IsKeyDown(Enum.KeyCode.A),
			s = uis:IsKeyDown(Enum.KeyCode.S),
			d = uis:IsKeyDown(Enum.KeyCode.D)
		}
	end

	local function air_accelerate(vel, wish_dir, dt)
		if wish_dir.Magnitude < 0.001 then return vel end

		local wish_speed = 30
		local current_speed = vel:Dot(wish_dir)
		local add_speed = wish_speed - current_speed

		if add_speed <= 0 then return vel end

		local accel_speed = vstorage.air_accel * dt
		if accel_speed > add_speed then
			accel_speed = add_speed
		end

		return vel + wish_dir * accel_speed
	end

	local function update_hud(speed, grounded)
		if not vstorage.speed_text then return end

		local ratio = math.clamp(speed / vstorage.max_speed, 0, 1)

		local speed_color
		if ratio > 0.9 then
			speed_color = 'rgb(255,70,70)'
		elseif ratio > 0.7 then
			speed_color = 'rgb(255,190,60)'
		elseif ratio > 0.4 then
			speed_color = 'rgb(70,255,100)'
		else
			speed_color = 'rgb(200,200,210)'
		end

		local state_color = grounded and 'rgb(80,160,255)' or 'rgb(255,160,80)'
		local state_char = grounded and '▼' or '▲'

		vstorage.speed_text.Text = string.format(
			'<font color="%s">%s</font> <font color="%s"><b>%.0f</b></font>',
			state_color, state_char, speed_color, speed
		)

		if vstorage.speed_bar then
			local bar_color
			if ratio > 0.9 then
				bar_color = Color3.fromRGB(255, 70, 70)
			elseif ratio > 0.7 then
				bar_color = Color3.fromRGB(255, 190, 60)
			elseif ratio > 0.4 then
				bar_color = Color3.fromRGB(70, 255, 100)
			else
				bar_color = Color3.fromRGB(80, 140, 255)
			end

			vstorage.speed_bar.Size = UDim2.new(ratio, 0, 1, 0)
			vstorage.speed_bar.BackgroundColor3 = bar_color
		end
	end

	maid.add('bhop_input', services.user_input_service.InputBegan, function(input, gpe)
		if gpe then return end

		if input.KeyCode == Enum.KeyCode.Space then
			vstorage.holding_jump = true
		end

		if vstorage.scroll_jump and input.UserInputType == Enum.UserInputType.MouseWheel then
			vstorage.scroll_queue += 1
			vstorage.last_scroll = tick()
		end
	end)

	maid.add('bhop_input_end', services.user_input_service.InputEnded, function(input)
		if input.KeyCode == Enum.KeyCode.Space then
			vstorage.holding_jump = false
		end
	end)

	maid.add('bhop_camera', services.run_service.RenderStepped, function(dt)
		if not vstorage.enabled or not stuff.owner_char then return end

		local mouse_delta = services.user_input_service:GetMouseDelta()
		vstorage.last_mouse_x = mouse_delta.X

		if vstorage.custom_camera and vstorage.mouse_locked then
			local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
			if not hrp then return end

			vstorage.camera_yaw -= mouse_delta.X * vstorage.camera_sensitivity * 0.005
			vstorage.camera_pitch -= mouse_delta.Y * vstorage.camera_sensitivity * 0.003
			vstorage.camera_pitch = math.clamp(vstorage.camera_pitch, -math.rad(70), math.rad(70))

			local camera = workspace.CurrentCamera
			local target_pos = hrp.Position + Vector3.new(0, vstorage.camera_height_offset, 0)

			local offset_x = math.sin(vstorage.camera_yaw) * math.cos(vstorage.camera_pitch) * vstorage.camera_distance
			local offset_y = math.sin(vstorage.camera_pitch) * vstorage.camera_distance
			local offset_z = math.cos(vstorage.camera_yaw) * math.cos(vstorage.camera_pitch) * vstorage.camera_distance

			local cam_pos = target_pos + Vector3.new(offset_x, offset_y, offset_z)

			local params = RaycastParams.new()
			params.FilterDescendantsInstances = {stuff.owner_char}
			params.FilterType = Enum.RaycastFilterType.Exclude

			local ray_result = workspace:Raycast(target_pos, cam_pos - target_pos, params)
			if ray_result then
				cam_pos = ray_result.Position + (target_pos - cam_pos).Unit * 0.5
			end

			camera.CFrame = CFrame.new(cam_pos, target_pos)

			local hum = stuff.owner_char:FindFirstChildOfClass('Humanoid')
			if hum then
				hum.AutoRotate = false
				local look_dir = -Vector3.new(offset_x, 0, offset_z)
				if look_dir.Magnitude > 0.001 then
					look_dir = look_dir.Unit
					local target_cf = CFrame.new(hrp.Position, hrp.Position + look_dir)
					hrp.CFrame = hrp.CFrame:Lerp(target_cf, 0.15)
				end
			end
		end
	end)

	maid.add('bhop', services.run_service.Heartbeat, function(dt)
		if not vstorage.enabled or not stuff.owner_char then return end

		local hum = stuff.owner_char:FindFirstChildOfClass('Humanoid')
		local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
		if not hum or not hrp then return end

		local state = hum:GetState()
		local grounded = raycast_ground(hrp) ~= nil
		local in_air = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping

		local current_vel = hrp.AssemblyLinearVelocity
		local horizontal_vel = Vector3.new(current_vel.X, 0, current_vel.Z)
		local horizontal_speed = horizontal_vel.Magnitude

		if horizontal_speed > vstorage.peak_speed then
			vstorage.peak_speed = horizontal_speed
		end

		if vstorage.show_hud then
			update_hud(horizontal_speed, grounded)
		end

		local want_jump = false

		if vstorage.auto_hop and vstorage.holding_jump then
			want_jump = true
		end

		if vstorage.scroll_jump and vstorage.scroll_queue > 0 then
			if tick() - vstorage.last_scroll < 0.5 then
				want_jump = true
				vstorage.scroll_queue -= 1
			else
				vstorage.scroll_queue = 0
			end
		end

		if grounded and want_jump then
			if state ~= Enum.HumanoidStateType.Jumping then
				vstorage.pre_hop_vel = horizontal_vel
				vstorage.jump_count += 1

				if horizontal_vel.Magnitude > 0.1 then
					vstorage.velocity_dir = horizontal_vel.Unit
				else
					local forward, _ = get_camera_vectors()
					vstorage.velocity_dir = forward
				end

				hum:ChangeState(Enum.HumanoidStateType.Jumping)

				task.defer(function()
					if stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart') then
						local new_hrp = stuff.owner_char.HumanoidRootPart
						local preserved = vstorage.pre_hop_vel
						if preserved.Magnitude > 0.1 then
							local cur = new_hrp.AssemblyLinearVelocity
							new_hrp.AssemblyLinearVelocity = Vector3.new(preserved.X, cur.Y, preserved.Z)
						end
					end
				end)
			end
		end

		vstorage.last_grounded = grounded

		if in_air then
			local keys = get_input_keys()
			local forward, side = get_camera_vectors()
			local mouse_delta = vstorage.last_mouse_x

			local has_strafe = keys.a or keys.d
			local has_forward = keys.w or keys.s

			local new_vel = horizontal_vel
			local wish_dir = Vector3.zero
			local should_accelerate = false

			if vstorage.auto_strafe and math.abs(mouse_delta) > 0.25 then
				if mouse_delta > 0 then
					wish_dir = side
				else
					wish_dir = -side
				end
				should_accelerate = true
			elseif has_strafe and math.abs(mouse_delta) > 0.25 then
				if keys.d and not keys.a and mouse_delta > 0 then
					wish_dir = side
					should_accelerate = true
				elseif keys.a and not keys.d and mouse_delta < 0 then
					wish_dir = -side
					should_accelerate = true
				end
			end

			if should_accelerate and wish_dir.Magnitude > 0.001 then
				new_vel = air_accelerate(new_vel, wish_dir, dt)

				if new_vel.Magnitude > 0.001 then
					vstorage.velocity_dir = new_vel.Unit
				end
			end

			local new_speed = new_vel.Magnitude
			if new_speed > vstorage.max_speed then
				new_vel = new_vel.Unit * vstorage.max_speed
			end

			hrp.AssemblyLinearVelocity = Vector3.new(new_vel.X, current_vel.Y, new_vel.Z)
		else
			if horizontal_vel.Magnitude > 0.1 then
				vstorage.velocity_dir = horizontal_vel.Unit
			end
		end
	end)

	maid.add('bhop_respawn', stuff.owner.CharacterAdded, function(char)
		if not vstorage.enabled then return end
		char:WaitForChild('HumanoidRootPart')
		task.wait(0.1)
		vstorage.scroll_queue = 0
		vstorage.pre_hop_vel = Vector3.zero
		vstorage.velocity_dir = Vector3.zero
		vstorage.last_grounded = true
		vstorage.jump_count = 0
		vstorage.peak_speed = 0

		if vstorage.custom_camera then
			workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
			services.user_input_service.MouseBehavior = Enum.MouseBehavior.LockCenter
			vstorage.mouse_locked = true
		end
	end)
end)

cmd_library.add({'unbhop', 'unbunnyhop', 'unstrafe'}, 'disables bhop', {}, function()
	local vs = cmd_library.get_variable_storage('bhop')
	if not vs.enabled then
		return notify('bhop', 'not enabled', 3)
	end

	vs.enabled = false

	maid.remove('bhop')
	maid.remove('bhop_input')
	maid.remove('bhop_input_end')
	maid.remove('bhop_camera')
	maid.remove('bhop_respawn')

	if vs.custom_camera and vs.original_camera_type then
		workspace.CurrentCamera.CameraType = vs.original_camera_type
		services.user_input_service.MouseBehavior = Enum.MouseBehavior.Default

		local hum = stuff.owner_char and stuff.owner_char:FindFirstChildOfClass('Humanoid')
		if hum then
			hum.AutoRotate = true
		end
	end

	if vs.hud_gui then
		stuff.destroy(vs.hud_gui)
		vs.hud_gui = nil
		vs.speed_text = nil
		vs.speed_bar = nil
	end

	notify('bhop', 'disabled', 1)
end)

cmd_library.add({'copychat'}, 'copies all chat messages', {}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		notify('copychat', 'chat spy enabled', 1)

		for _, plr in services.players:GetPlayers() do
			if plr ~= stuff.owner then
				maid.add(`copychat_{plr.Name}`, plr.Chatted, function(message)
					notify('chatspy', `{plr.Name}: {message}`, 4)
				end)
			end
		end

		maid.add('copychat_playeradded', services.players.PlayerAdded, function(plr)
			if vstorage.enabled then
				maid.add(`copychat_{plr.Name}`, plr.Chatted, function(message)
					notify('chatspy', `{plr.Name}: {message}`, 4)
				end)
			end
		end)
	else
		notify('copychat', 'chat spy disabled', 1)

		for _, plr in services.players:GetPlayers() do
			maid.remove(`copychat_{plr.Name}`)
		end

		maid.remove('copychat_playeradded')
	end
end)

cmd_library.add({'uncopychat'}, 'disables copychat', {}, function(vstorage)
	local copychat_vs = cmd_library.get_variable_storage('copychat')

	if not copychat_vs or not copychat_vs.enabled then
		return notify('copychat', 'chat spy not enabled', 2)
	end

	copychat_vs.enabled = false

	for _, plr in services.players:GetPlayers() do
		maid.remove(`copychat_{plr.Name}`)
	end

	maid.remove('copychat_playeradded')

	notify('copychat', 'chat spy disabled', 1)
end)

cmd_library.add({'netlag'}, 'glitches netless/reanimation users', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('netlag', 'no player specified', 2)
	end

	vstorage.connections = vstorage.connections or {}

	for _, target in targets do
		if target.Character then
			local connection_id = `netlag_{target.Name}`

			if vstorage.connections[connection_id] then
				maid.remove(connection_id)
			end

			maid.add(connection_id, services.run_service.Heartbeat, function()
				if target.Character then
					for _, v in target.Character:GetDescendants() do
						if v:IsA('BasePart') then
							pcall(sethiddenproperty, v, 'NetworkIsSleeping', false)
						end
					end
				else
					maid.remove(connection_id)
					vstorage.connections[connection_id] = nil
				end
			end)

			vstorage.connections[connection_id] = true
			notify('netlag', `netlagging {target.Name}`, 1)
		end
	end
end)

cmd_library.add({'unnetlag'}, 'stops netlagging', {
	{'player', 'player'}
}, function(vstorage, targets)
	local netlag_vs = cmd_library.get_variable_storage('netlag')

	if not netlag_vs or not netlag_vs.connections then
		return notify('netlag', 'no active netlags', 2)
	end

	if targets and #targets > 0 then
		for _, target in targets do
			local connection_id = `netlag_{target.Name}`
			if netlag_vs.connections[connection_id] then
				maid.remove(connection_id)
				netlag_vs.connections[connection_id] = nil
				notify('netlag', `stopped netlagging {target.Name}`, 1)
			end
		end
	else
		for connection_id in netlag_vs.connections do
			maid.remove(connection_id)
		end
		netlag_vs.connections = {}
		notify('netlag', 'stopped all netlags', 1)
	end
end)

cmd_library.add({'spook', 'jumpscare'}, 'teleport in front of someone briefly', {
	{'player', 'player'},
	{'duration', 'number'}
}, function(vstorage, players, duration)
	if not players or #players == 0 then
		return notify('spook', 'no player specified', 2)
	end

	duration = duration or 0.5

	local char = stuff.owner.Character
	if not char or not char:FindFirstChild('HumanoidRootPart') then
		return notify('spook', 'character not found', 2)
	end

	local hrp = char.HumanoidRootPart
	local original_cf = stuff.rawrbxget(hrp, 'CFrame')

	for _, plr in players do
		if plr.Character and plr.Character:FindFirstChild('HumanoidRootPart') then
			local target_hrp = plr.Character.HumanoidRootPart
			local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')
			char:PivotTo(target_cf * CFrame.new(0, 0, -3) * CFrame.Angles(0, math.rad(180), 0))
			task.wait(duration)
			char:PivotTo(original_cf)
			notify('spook', `spooked {plr.Name}`, 1)
		end
	end
end)

cmd_library.add({'annoy'}, 'teleport spam around a player', {
	{'player', 'player'},
	{'speed', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, targets, speed, et)
	if et and vstorage.enabled then
		cmd_library.execute('unannoy')
		return
	end

	if not targets or #targets == 0 then
		return notify('annoy', 'player not found', 2)
	end

	local target = targets[1]
	if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
		return notify('annoy', `{target.Name} has no character`, 2)
	end

	if vstorage.enabled then
		return notify('annoy', 'annoy already active, use unannoy first', 2)
	end

	vstorage.enabled = true
	vstorage.target = target
	vstorage.speed = speed or 0.1

	notify('annoy', `now annoying {target.Name}`, 1)

	local positions = {
		CFrame.new(5, 0, 0),
		CFrame.new(-5, 0, 0),
		CFrame.new(0, 5, 0),
		CFrame.new(0, -5, 0),
		CFrame.new(0, 0, 5),
		CFrame.new(0, 0, -5),
		CFrame.new(3, 3, 3),
		CFrame.new(-3, -3, -3)
	}

	local index = 1

	maid.add('annoy_connection', services.run_service.Heartbeat, function()
		if not vstorage.enabled then
			maid.remove('annoy_connection')
			return
		end

		if not vstorage.target.Character or not vstorage.target.Character:FindFirstChild('HumanoidRootPart') then
			vstorage.enabled = false
			maid.remove('annoy_connection')
			notify('annoy', 'target lost, stopping annoy', 2)
			return
		end

		local target_hrp = stuff.rawrbxget(vstorage.target.Character, 'HumanoidRootPart')
		local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')

		pcall(function()
			stuff.owner_char:PivotTo(target_cf * positions[index])
			local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			stuff.rawrbxset(hrp, 'Velocity', Vector3.zero)
		end)

		if tick() % vstorage.speed < 0.016 then
			index = index % #positions + 1
		end
	end)
end)

cmd_library.add({'unannoy'}, 'stops annoying', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('annoy')

	if not vstorage.enabled then
		return notify('annoy', 'annoy is not active', 2)
	end

	vstorage.enabled = false
	maid.remove('annoy_connection')
	notify('annoy', 'stopped annoying', 1)
end)

cmd_library.add({'instakillreach', 'instksreach'}, 'always applies newest damage inflicted 50 times and adds reach', {
	{'reach', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, reach, et)
	if not firetouchinterest then
		return notify('instakillreach', 'firetouchinterest not found', 2)
	end

	if et and vstorage.enabled then
		cmd_library.execute('uninstakillreach')
		return
	end
	reach = reach or 40

	local tool = stuff.owner_char:FindFirstChildOfClass('Tool') or stuff.owner.Backpack:FindFirstChildOfClass('Tool')
	if not tool then 
		return notify('instakillreach', 'equip a tool and maybe then we\'ll see', 2) 
	end

	if vstorage.enabled then
		return notify('instakillreach', 'instakillreach already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.tool = tool
	notify('instakillreach', 'enabled instakillreach', 1)

	maid.add('instks_sword_activated', tool.Activated, function()
		pcall(function()
			local tool_handle = stuff.rawrbxget(tool, 'Handle')
			local handle_pos = stuff.rawrbxget(tool_handle, 'Position')

			for _, v in workspace:GetDescendants() do
				if (v.Name == 'HumanoidRootPart' or v.Name == 'Head') and v.Parent:FindFirstChildOfClass('Humanoid') then
					local v_pos = stuff.rawrbxget(v, 'Position')
					if (handle_pos - v_pos).Magnitude <= reach then
						for i = 1, 50 do
							firetouchinterest(v, tool_handle, 0)
							firetouchinterest(v, tool_handle, 1)
							task.wait()
						end
					end
				end
			end
		end)
	end)
end)

cmd_library.add({'uninstakillreach', 'uninstksreach'}, 'disable instakillreach', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('instakillreach')

	if not vstorage.enabled then
		return notify('instakillreach', 'instakillreach not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('instks_sword_activated')
	notify('instakillreach', 'disabled instakillreach', 1)
end)

cmd_library.add({'grabtp'}, 'only works on ink game, you also need takedown ability', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('grabtp', 'player not found', 2)
	end

	for _, target in targets do
		notify('grabtp', `bringing {target.Name} to you`, 1)

		local old_pos = stuff.owner_char:GetPivot()
		local takedown = stuff.owner.Backpack:FindFirstChild('Takedown') or stuff.owner_char:FindFirstChild('Takedown')

		if not takedown then
			return notify('grabtp', 'takedown ability not found', 2)
		end

		local local_humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		local target_character = target.Character

		if not target_character then
			notify('grabtp', `{target.Name} has no character`, 2)
			continue
		end

		local target_humanoid = stuff.rawrbxget(target_character, 'Humanoid')

		if stuff.rawrbxget(takedown, 'Parent') ~= stuff.owner_char then
			local_humanoid:EquipTool(takedown)
		end

		local move_direction = stuff.rawrbxget(target_humanoid, 'MoveDirection')
		if move_direction ~= Vector3.zero then
			stuff.owner_char:PivotTo(quick_predict_position(target, 20))
		else
			local target_hrp = stuff.rawrbxget(target_character, 'HumanoidRootPart')
			local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')
			stuff.owner_char:PivotTo(target_cf * CFrame.new(0, 0, 3))
		end

		task.wait(1)

		local_humanoid:UnequipTools()
		stuff.owner_char:PivotTo(old_pos)
	end
end)

cmd_library.add({'mirror', 'mimic'}, 'become their mirror and copy their movements', {
	{'player', 'player'},
	{'distance', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, targets, distance, et)
	if et and vstorage.enabled then
		cmd_library.execute('unmirror')
		return
	end
	if not targets or #targets == 0 then
		return notify('mirror', 'player not found', 2)
	end

	local target = targets[1]
	if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
		return notify('mirror', `{target.Name} has no character`, 2)
	end

	if vstorage.target then
		return notify('mirror', `already mirroring {vstorage.target.Name}, use unmirror first`, 2)
	end

	vstorage.enabled = true
	vstorage.target = target
	vstorage.distance = distance or 5

	notify('mirror', `now mirroring {target.Name}`, 1)

	maid.add('mirror_connection', services.run_service.Heartbeat, function()
		pcall(function()
			if not vstorage.target or not vstorage.target.Character or not vstorage.target.Character:FindFirstChild('HumanoidRootPart') then
				maid.remove('mirror_connection')
				vstorage.target = nil
				vstorage.enabled = false
				return
			end

			local target_hrp = stuff.rawrbxget(vstorage.target.Character, 'HumanoidRootPart')
			local target_humanoid = stuff.rawrbxget(vstorage.target.Character, 'Humanoid')
			local local_humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')

			if target_humanoid and local_humanoid then
				local offset = CFrame.new(0, 0, vstorage.distance)
				local target_cf = stuff.rawrbxget(target_hrp, 'CFrame')
				local mirror_cf = target_cf * offset

				stuff.owner_char:PivotTo(mirror_cf)

				local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
				stuff.rawrbxset(hrp, 'Velocity', Vector3.zero)
				stuff.rawrbxset(hrp, 'RotVelocity', Vector3.zero)

				local target_jump = stuff.rawrbxget(target_humanoid, 'Jump')
				if target_jump then
					stuff.rawrbxset(local_humanoid, 'Jump', true)
				end

				local target_sit = stuff.rawrbxget(target_humanoid, 'Sit')
				if target_sit then
					stuff.rawrbxset(local_humanoid, 'Sit', true)
				end
			end
		end)
	end)
end)

cmd_library.add({'unmirror', 'unmimic'}, 'stop mirroring', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('mirror')

	if vstorage.target then
		notify('mirror', `stopped mirroring {vstorage.target.Name}`, 1)
		vstorage.target = nil
		vstorage.enabled = false
		maid.remove('mirror_connection')
	else
		notify('mirror', 'you are not mirroring anyone', 2)
	end
end)

cmd_library.add({'fling'}, 'uses velocity to fling people', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('fling', 'player not found', 2)
	end

	for _, target in targets do
		task.wait(.3)

		notify('fling', `now flinging {target.Name}`, 1)

		local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
		local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		local target_char = target.Character

		if not target_char then
			notify('fling', `{target.Name} has no character`, 2)
			continue
		end

		local target_hrp = stuff.rawrbxget(target_char, 'HumanoidRootPart')
		local target_humanoid = stuff.rawrbxget(target_char, 'Humanoid')
		local cam = stuff.rawrbxget(workspace, 'CurrentCamera')

		local old_pos = stuff.rawrbxget(hrp, 'CFrame')
		local max_vel = Vector3.new(2500, 2500, 2500)
		local zero_vel = Vector3.zero
		local oldtick = tick()

		maid.add('velfling_connection', services.run_service.Heartbeat, function()
			local target_vel = stuff.rawrbxget(target_hrp, 'Velocity')
			if target_vel.Magnitude < 100 and tick() - oldtick < 5 then
				local target_ws = stuff.rawrbxget(target_humanoid, 'WalkSpeed')
				local predicted_cf = quick_predict_position(target, ((target_ws * 68.75) / 100))
				if predicted_cf then
					stuff.rawrbxset(hrp, 'CFrame', predicted_cf)
				end
				stuff.rawrbxset(hrp, 'Velocity', max_vel)
			else
				stuff.rawrbxset(hrp, 'Velocity', zero_vel)
				stuff.owner_char:PivotTo(old_pos)
				maid.remove('velfling_connection')
			end
		end)
	end
end)

cmd_library.add({'punchfling', 'pfling'}, 'gives you a punch fling tool', {}, function(vstorage) -- github.com/TheEGodOfficial/E-Super-Punch hi e god
	local tool = Instance.new('Tool')
	tool.Name = 'punch'
	tool.RequiresHandle = false
	tool.Parent = stuff.owner.Backpack

	vstorage.hidden_fling = false
	vstorage.movel = 0.1

	if not vstorage.fling_loop then
		vstorage.fling_loop = true
		task.spawn(function()
			local hrp, c, vel
			while vstorage.fling_loop do
				services.run_service.Heartbeat:Wait()
				if vstorage.hidden_fling then
					c = stuff.owner.Character
					hrp = c and (c:FindFirstChild('HumanoidRootPart') or c:FindFirstChild('Torso') or c:FindFirstChild('UpperTorso'))

					while vstorage.hidden_fling and not (c and c.Parent and hrp and hrp.Parent) do
						services.run_service.Heartbeat:Wait()
						c = stuff.owner.Character
						hrp = c and (c:FindFirstChild('HumanoidRootPart') or c:FindFirstChild('Torso') or c:FindFirstChild('UpperTorso'))
					end

					if vstorage.hidden_fling and hrp then
						vel = stuff.rawrbxget(hrp, 'AssemblyLinearVelocity')
						stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', vel * 10000 + Vector3.new(0, 10000, 0))
						services.run_service.RenderStepped:Wait()

						if c and c.Parent and hrp and hrp.Parent then
							stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', vel)
						end

						services.run_service.Stepped:Wait()

						if c and c.Parent and hrp and hrp.Parent then
							stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', vel + Vector3.new(0, vstorage.movel, 0))
							vstorage.movel = vstorage.movel * -1
						end
					end
				end
			end
		end)
	end

	tool.Activated:Connect(function()
		local character = stuff.owner.Character
		if not character then return end

		local humanoid = character:FindFirstChildOfClass('Humanoid')
		if not humanoid then return end

		local anim = Instance.new('Animation')

		if humanoid.RigType == Enum.HumanoidRigType.R6 then
			anim.AnimationId = 'rbxassetid://204062532'
		else
			anim.AnimationId = 'rbxassetid://567480369'
		end

		local track = humanoid:LoadAnimation(anim)
		track:Play(0.1)

		task.spawn(function()
			vstorage.hidden_fling = true
			task.wait(2)
			vstorage.hidden_fling = false
		end)

		anim:Destroy()
	end)

	tool.AncestryChanged:Connect(function()
		if not tool.Parent then
			vstorage.fling_loop = false
			vstorage.hidden_fling = false
		end
	end)

	notify('punchfling', 'punch fling tool given', 1)
end)

cmd_library.add({'carpetfling', 'cfling'}, 'flings player using carpet animation and hip height', {
	{'player', 'player'},
	{'power', 'number'}
}, function(vstorage, targets, power)
	if not targets or #targets == 0 then
		return notify('carpetfling', 'no player specified', 2)
	end

	local is_r15 = stuff.owner_char.Humanoid.RigType == Enum.HumanoidRigType.R15
	if not is_r15 then
		return notify('carpetfling', 'only works with r15', 2)
	end

	power = power or 1000

	for _, target in targets do
		if target == stuff.owner then
			notify('carpetfling', 'cannot fling yourself', 2)
			continue
		end

		if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
			notify('carpetfling', `{target.Name} has no character`, 2)
			continue
		end

		local char = stuff.owner.Character
		if not char or not char:FindFirstChild('HumanoidRootPart') or not char:FindFirstChild('Humanoid') then
			return notify('carpetfling', 'your character is missing parts', 2)
		end

		local hrp = char.HumanoidRootPart
		local humanoid = char.Humanoid
		local old_cf = stuff.rawrbxget(hrp, 'CFrame')
		local old_hip_height = stuff.rawrbxget(humanoid, 'HipHeight')

		local target_torso = target.Character:FindFirstChild('Torso') or 
			target.Character:FindFirstChild('LowerTorso') or 
			target.Character:FindFirstChild('HumanoidRootPart')

		if not target_torso then
			notify('carpetfling', `{target.Name} has no torso`, 2)
			continue
		end

		local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
		stuff.rawrbxset(workspace.CurrentCamera, 'CameraSubject', target.Character.Humanoid)

		local carpet_anim = Instance.new('Animation')
		stuff.rawrbxset(carpet_anim, 'AnimationId', 'rbxassetid://282574440')
		local carpet_track = humanoid:LoadAnimation(carpet_anim)
		carpet_track:Play(0.1, 1, 1)

		notify('carpetfling', `flinging {target.Name} with power {power}`, 1)

		maid.add('fling2_loop', services.run_service.Heartbeat, function()
			pcall(function()
				local target_vel = stuff.rawrbxget(target_torso, 'AssemblyLinearVelocity')
				local target_pos = stuff.rawrbxget(target_torso, 'Position')

				if target_vel.Magnitude <= 28 then
					local predicted_pos = target_pos + target_vel / 2
					stuff.rawrbxset(hrp, 'CFrame', CFrame.new(predicted_pos))
				else
					stuff.rawrbxset(hrp, 'CFrame', stuff.rawrbxget(target_torso, 'CFrame'))
				end
			end)
		end)

		task.wait()
		stuff.rawrbxset(humanoid, 'HipHeight', power)

		task.wait(0.5)

		maid.remove('fling2_loop')
		stuff.rawrbxset(workspace.CurrentCamera, 'CameraSubject', char.Humanoid)
		carpet_track:Stop()
		carpet_anim:Destroy()

		task.wait(1)
		stuff.rawrbxset(humanoid, 'Health', 0)

		task.wait(services.players.RespawnTime + 0.6)

		if stuff.owner.Character and stuff.owner.Character:FindFirstChild('HumanoidRootPart') then
			stuff.rawrbxset(stuff.owner.Character.HumanoidRootPart, 'CFrame', old_cf)
		end
	end
end)

cmd_library.add({'walkfling', 'walkf'}, 'enables walkfling, credits to X', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unwalkfling')
		return
	end
	if vstorage.enabled then
		return notify('walkfling', 'walkfling is already enabled', 2)
	end

	vstorage.enabled = true
	notify('walkfling', 'walkfling enabled', 1)

	if not vstorage.alreadyused then
		vstorage.alreadyused = true

		task.spawn(function()
			local hrp, c, vel, movel = nil, nil, nil, 0.1

			while services.run_service.Heartbeat:Wait() do
				if vstorage.enabled then
					while vstorage.enabled and not (c and c.Parent and hrp and hrp.Parent) do
						services.run_service.Heartbeat:Wait()
						c = stuff.owner_char
						hrp = c:FindFirstChild('HumanoidRootPart') or c:FindFirstChild('Torso') or c:FindFirstChild('UpperTorso')
					end

					if vstorage.enabled then
						vel = stuff.rawrbxget(hrp, 'Velocity')

						stuff.rawrbxset(hrp, 'Velocity', vel * 10000 + Vector3.new(0, 10000, 0))

						services.run_service.RenderStepped:Wait()

						if c and c.Parent and hrp and hrp.Parent then
							stuff.rawrbxset(hrp, 'Velocity', vel)
						end

						services.run_service.Stepped:Wait()

						if c and c.Parent and hrp and hrp.Parent then
							stuff.rawrbxset(hrp, 'Velocity', vel + Vector3.new(0, movel, 0))
							movel = movel * -1
						end
					end
				end
			end
		end)
	end
end)

cmd_library.add({'unwalkfling', 'unwalkf'}, 'disables walkfling', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('walkf')

	if not vstorage.enabled then
		return notify('walkfling', 'walkfling not enabled', 2)
	end

	vstorage.enabled = false
	notify('walkfling', 'walkfling disabled', 1)
end)

cmd_library.add({'robang', 'bang'}, 'robang someone', {
	{'player', 'player'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, targets, et)
	if et and vstorage.enabled then
		cmd_library.execute('unrobang')
		return
	end

	if not targets or #targets == 0 then
		return notify('robang', 'player not found', 2)
	end

	local target_plr = targets[1]

	if not target_plr.Character or not target_plr.Character:FindFirstChild('Head') then
		return notify('robang', `{target_plr.Name} does not have a character or head`, 2)
	end

	if vstorage.enabled then
		return notify('robang', 'robang already active', 2)
	end

	vstorage.enabled = true
	notify('robang', `banging {target_plr.Name}`, 1)

	maid.add('ro_bang_connection', services.run_service.Stepped, function()
		pcall(function()
			if not target_plr.Character or not target_plr.Character:FindFirstChild('Head') then
				maid.remove('ro_bang_connection')
				vstorage.enabled = false
				return
			end

			local cf = CFrame.new(0, 1.5, -1.5 - math.sin(os.clock() * 15)) * CFrame.Angles(0, math.rad(180), 0)
			local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			if hrp then
				stuff.rawrbxset(hrp, 'Velocity', Vector3.zero)
				stuff.rawrbxset(hrp, 'RotVelocity', Vector3.zero)
				local target_head = stuff.rawrbxget(target_plr.Character, 'Head')
				local target_head_cf = stuff.rawrbxget(target_head, 'CFrame')
				stuff.owner_char:PivotTo(target_head_cf * cf)
			end
		end)
	end)
end)

cmd_library.add({'stoprobang', 'unbang', 'endbang'}, 'stop robang', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('robang')

	if not vstorage.enabled then
		return notify('robang', 'robang not active', 2)
	end

	vstorage.enabled = false
	notify('robang', 'stopped robang', 1)
	maid.remove('ro_bang_connection')
end)

cmd_library.add({'spaz', 'seizure'}, 'makes your character spaz out', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unspaz')
		return
	end

	if vstorage.enabled then
		return notify('spaz', 'spaz already enabled', 2)
	end

	vstorage.enabled = true
	notify('spaz', 'spaz enabled', 1)

	maid.add('spaz', services.run_service.Heartbeat, function()
		pcall(function()
			local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			local hrp_cf = stuff.rawrbxget(hrp, 'CFrame')
			stuff.rawrbxset(hrp, 'CFrame', hrp_cf * CFrame.Angles(
				math.rad(math.random(-90, 90)),
				math.rad(math.random(-90, 90)),
				math.rad(math.random(-90, 90))
				))
		end)
	end)
end)

cmd_library.add({'unspaz', 'unseizure'}, 'stops spaz', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('spaz')

	if not vstorage.enabled then
		return notify('spaz', 'spaz not enabled', 2)
	end

	vstorage.enabled = false
	notify('spaz', 'spaz disabled', 1)
	maid.remove('spaz')
end)

cmd_library.add({'clone'}, 'clones your character', {}, function(vstorage)
	notify('clone', 'character cloned', 1)
	stuff.rawrbxset(stuff.owner_char, 'Archivable', true)
	local clone = stuff.clone(stuff.owner_char)
	stuff.rawrbxset(clone, 'Parent', workspace)

	for _, v in clone:GetDescendants() do
		if v:IsA('Script') or v:IsA('LocalScript') then
			stuff.destroy(v)
		end
	end
end)

cmd_library.add({'removeclones', 'clearclones'}, 'removes all clones', {}, function(vstorage)
	notify('removeclones', 'clones removed', 1)

	for _, v in workspace:GetChildren() do
		if v.Name == stuff.owner_char.Name and v ~= stuff.owner_char then
			stuff.destroy(v)
		end
	end
end)

cmd_library.add({'explode', 'explosion'}, 'creates explosion at your position', {
	{'size', 'number'},
	{'blast_pressure', 'number'}
}, function(vstorage, size, blastpressure)
	size = size or 10
	blastpressure = blastpressure or 500000
	notify('explode', `exploding with size {size}`, 1)

	local explosion = Instance.new('Explosion')
	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	local hrp_pos = stuff.rawrbxget(hrp, 'Position')
	stuff.rawrbxset(explosion, 'Position', hrp_pos - Vector3.new(0, 1, 0))
	stuff.rawrbxset(explosion, 'BlastRadius', size)
	stuff.rawrbxset(explosion, 'BlastPressure', blastpressure)
	stuff.rawrbxset(explosion, 'DestroyJointRadiusPercent', 0)
	stuff.rawrbxset(explosion, 'Parent', workspace)
end)
cmd_library.add({"wait"},"waits a specified number of seconds before running a command",{
	{"seconds","number"},
	{"command","string"},
	{['...'] = 'table'}
},function(vstorage,s,c,...)
	local arg1,arg2,arg3,arg4 = nil,nil,nil,nil
	for _, v in table.pack(...) do
		if typeof(v) == "table" then
			if arg1 == nil then
				arg1 = v[1]
				continue
			end
			if arg2 == nil then
				arg2 = v[1]
				continue
			end
			if arg3 == nil then
				arg3 = v[1]
				continue
			end
			if arg4 == nil then
				arg4 = v[1]
				continue
			end
		end
	end
	task.delay(s,function()
		cmd_library.execute(c,arg1,arg2,arg3,arg4)
	end)
end)

cmd_library.add({'rocket', 'launch'}, 'launches you like a rocket', {
	{'power', 'number'},
	{'bypass_mode', 'boolean'}
}, function(vstorage, power, bypass)
	power = power or 100
	notify('rocket', `launching with power {power}{bypass and ' (bypass)' or ''}`, 1)

	local bv = Instance.new('BodyVelocity')
	stuff.rawrbxset(bv, 'MaxForce', Vector3.new(math.huge, math.huge, math.huge))
	stuff.rawrbxset(bv, 'Velocity', Vector3.new(0, power, 0))

	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')

	if bypass then
		hook_lib.create_hook('rocket_bypass', {
			newindex = function(self, key, value)
				if self == bv and (key == 'Velocity' or key == 'MaxForce' or key == 'Parent') then
					return false
				end
			end,
			index = function(self, key)
				if self == bv then
					if key == 'Velocity' then
						return Vector3.zero
					elseif key == 'MaxForce' then
						return Vector3.zero
					elseif key == 'Parent' then
						return nil
					end
				end
			end
		})
	end

	stuff.rawrbxset(bv, 'Parent', hrp)

	task.delay(0.5, function()
		if bypass then
			hook_lib.destroy_hook('rocket_bypass')
		end
	end)

	services.debris:AddItem(bv, 0.5)
end)

cmd_library.add({'push', 'dash'}, 'pushes you forward', {
	{'power', 'number'},
	{"time_lasted", 'number'},
	{'bypass_mode', 'boolean'}
}, function(vstorage, power, timelasted, bypass)
	power = power or 100
	notify('push', `pushing forward with power {power}{bypass and ' (bypass)' or ''}`, 1)

	local bv = Instance.new('BodyVelocity')
	stuff.rawrbxset(bv, 'MaxForce', Vector3.new(math.huge, math.huge, math.huge))
	stuff.rawrbxset(bv, 'Velocity', stuff.owner_char:FindFirstChild("HumanoidRootPart").CFrame.LookVector*power)

	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')

	if bypass then
		hook_lib.create_hook('push_bypass', {
			newindex = function(self, key, value)
				if self == bv and (key == 'Velocity' or key == 'MaxForce' or key == 'Parent') then
					return false
				end
			end,
			index = function(self, key)
				if self == bv then
					if key == 'Velocity' then
						return Vector3.zero
					elseif key == 'MaxForce' then
						return Vector3.zero
					elseif key == 'Parent' then
						return nil
					end
				end
			end
		})
	end

	stuff.rawrbxset(bv, 'Parent', hrp)

	task.delay(0.5, function()
		if bypass then
			hook_lib.destroy_hook('push_bypass')
		end
	end)
	if timelasted == nil then
		services.debris:AddItem(bv, 0.5)
	else
		services.debris:AddItem(bv,timelasted)
	end
end)

-- c4: character

cmd_library.add({'strengthen', 'dense'}, 'makes character more dense', {
	{'density', 'number'}
}, function(vstorage, density_val)
	if not stuff.owner_char then
		notify('strengthen', 'character not found', 2)
		return
	end

	local density = density_val or 100
	for _, part in stuff.owner_char:GetDescendants() do
		if part:IsA('BasePart') then
			part.CustomPhysicalProperties = PhysicalProperties.new(density, 0.3, 0.5)
		end
	end
	notify('strengthen', `density set to {density}`, 1)
end)

cmd_library.add({'weaken', 'light'}, 'makes character less dense', {
	{'density', 'number'}
}, function(vstorage, density_val)
	if not stuff.owner_char then
		notify('weaken', 'character not found', 2)
		return
	end

	local density = density_val or 0
	for _, part in stuff.owner_char:GetDescendants() do
		if part:IsA('BasePart') then
			part.CustomPhysicalProperties = PhysicalProperties.new(density, 0.3, 0.5)
		end
	end
	notify('weaken', `density set to {density}`, 1)
end)

cmd_library.add({'unstrengthen', 'unweaken', 'undense', 'unlight'}, 'resets character physical properties', {}, function(vstorage)
	if not stuff.owner_char then
		notify('unstrengthen', 'character not found', 2)
		return
	end

	for _, part in stuff.owner_char:GetDescendants() do
		if part:IsA('BasePart') then
			part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5)
		end
	end
	notify('unstrengthen', 'reset to default', 1)
end)

cmd_library.add({'tweento', 'tweengoto', 'tgoto'}, 'tween teleport to player', {
	{'player', 'player'},
	{'duration', 'number'}
}, function(vstorage, target_plrs, duration)
	if not target_plrs or #target_plrs == 0 then
		return notify('tweento', 'player not found', 2)
	end

	local target = target_plrs[1]
	local tween_time = duration or 1
	if target.Character and target.Character:FindFirstChild('HumanoidRootPart') then
		local cf_value = Instance.new('CFrameValue')

		cf_value.Value = stuff.owner_char:GetPivot()
		cf_value.Changed:Connect(function(new_cf)
			stuff.owner_char:PivotTo(new_cf)
		end)

		local tween_obj = services.tween_service:Create(cf_value, TweenInfo.new(tween_time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Value = target.Character:GetPivot()
		})

		tween_obj:Play()
		tween_obj.Completed:Connect(function()
			stuff.destroy(cf_value)
		end)
	end

	notify('tweento', `tweening to {target.DisplayName}`, 1)
end)

cmd_library.add({'67'}, '67', {}, function(vstorage)
	notify('67', '67', 1)
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	local animator = humanoid:FindFirstChildOfClass('Animator')

	if not animator then
		animator = Instance.new('Animator')
		stuff.rawrbxset(animator, 'Parent', humanoid)
	end

	local animation = Instance.new('Animation')
	stuff.rawrbxset(animation, 'AnimationId', `rbxassetid://106367055475970`)

	local track = animator:LoadAnimation(animation)
	track:Play()
end) -- most op command

cmd_library.add({'camerainvert', 'invert', 'backwards'}, 'makes your character look opposite to camera direction', {
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('uncamerainvert')
		return
	end

	if vstorage.enabled then
		return notify('camerainvert', 'camera invert already enabled', 2)
	end

	vstorage.enabled = true
	notify('camerainvert', 'camera invert enabled', 1)

	local character = stuff.owner.Character
	if not character or not character:FindFirstChild('HumanoidRootPart') then
		return notify('camerainvert', 'character not found', 2)
	end

	local humanoid_root_part = character.HumanoidRootPart

	maid.add('camerainvert', services.run_service.Heartbeat, function()
		if not character.Parent or not humanoid_root_part.Parent then
			cmd_library.execute('uncamerainvert')
			return
		end

		local camera = stuff.rawrbxget(workspace, 'CurrentCamera')
		local camera_cf = stuff.rawrbxget(camera, 'CFrame')

		local camera_look = camera_cf.LookVector
		local inverted_look = -camera_look

		local hrp_position = stuff.rawrbxget(humanoid_root_part, 'Position')

		local new_cf = CFrame.lookAt(hrp_position, hrp_position + Vector3.new(inverted_look.X, 0, inverted_look.Z))

		stuff.rawrbxset(humanoid_root_part, 'CFrame', new_cf)
	end)
end)

cmd_library.add({'uncamerainvert', 'uninvert'}, 'disables camera invert', {}, function(vstorage)
	local camerainvert_vs = cmd_library.get_variable_storage('camerainvert')

	if not camerainvert_vs or not camerainvert_vs.enabled then
		return notify('camerainvert', 'camera invert not enabled', 2)
	end

	camerainvert_vs.enabled = false
	maid.remove('camerainvert')

	notify('camerainvert', 'camera invert disabled', 1)
end)

cmd_library.add({'nosit', 'disablesit', 'locksit'}, 'prevents your character from sitting', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('esit')
		return
	end
	if vstorage.enabled then
		return notify('nosit', 'nosit already enabled', 2)
	end

	vstorage.enabled = true
	notify('nosit', 'nosit enabled', 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	stuff.rawrbxset(humanoid, 'Sit', false)
end)

cmd_library.add({'esit', 'enablesit', 'unlocksit'}, 'allows your character to sit', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('nosit')

	if not vstorage.enabled then
		return notify('nosit', 'nosit not enabled', 2)
	end

	vstorage.enabled = false
	notify('nosit', 'nosit disabled', 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	stuff.rawrbxset(humanoid, 'Sit', false)
end)

cmd_library.add({'noclip', 'nc'}, 'let\'s you walk through parts (modes: normal, velocity, smart, cframe)', {
	{'mode', 'string'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, mode, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unnoclip')
		return
	end

	if vstorage.enabled then
		return notify('noclip', 'noclip already enabled', 2)
	end

	local valid_modes = {'normal', 'velocity', 'smart', 'cframe'}
	mode = mode and mode:lower() or 'smart'

	if not table.find(valid_modes, mode) then
		return notify('noclip', `invalid mode '{mode}'. valid modes: {table.concat(valid_modes, ', ')}`, 2)
	end

	vstorage.enabled = true
	vstorage.mode = mode
	vstorage.bypass = bypass
	notify('noclip', `noclip enabled | mode: {vstorage.mode}{bypass and ' (bypass)' or ''}`, 1)

	local character = stuff.owner.Character
	if not character then
		return notify('noclip', 'character not found', 2)
	end

	local humanoid = character:FindFirstChildOfClass('Humanoid')
	if humanoid then
		vstorage.original_state = humanoid:GetStateEnabled(Enum.HumanoidStateType.Climbing)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	end

	vstorage.collision_states = {}
	for _, part in character:GetDescendants() do
		if part:IsA('BasePart') then
			vstorage.collision_states[part] = stuff.rawrbxget(part, 'CanCollide')
		end
	end

	if bypass then
		hook_lib.create_hook('noclip_bypass', {
			index = function(self, key)
				if self:IsA('BasePart') and self:IsDescendantOf(character) then
					if key == 'CanCollide' then
						return vstorage.collision_states[self] or true
					end
				end
			end,

			newindex = function(self, key, value)
				if self:IsA('BasePart') and self:IsDescendantOf(character) then
					if key == 'CanCollide' then
						if value ~= false then
							vstorage.collision_states[self] = value
						end
						return false
					end
				end
			end,

			namecall = function(self, ...)
				local method = getnamecallmethod()
				local args = {...}

				if self:IsA('BasePart') and self:IsDescendantOf(character) then
					if method == 'GetPropertyChangedSignal' and args[1] == 'CanCollide' then
						return Instance.new('BindableEvent').Event
					end
				end
			end
		})
	end

	if vstorage.mode == 'normal' then
		maid.add('noclip', services.run_service.Stepped, function()
			for _, part in character:GetDescendants() do
				if part:IsA('BasePart') then
					stuff.rawrbxset(part, 'CanCollide', false)
				end
			end
		end)

	elseif vstorage.mode == 'velocity' then
		maid.add('noclip', services.run_service.Heartbeat, function()
			for _, part in character:GetDescendants() do
				if part:IsA('BasePart') then
					stuff.rawrbxset(part, 'CanCollide', false)

					local velocity = stuff.rawrbxget(part, 'AssemblyLinearVelocity')
					if velocity.Magnitude > 0.1 then
						stuff.rawrbxset(part, 'AssemblyLinearVelocity', velocity * 1.01)
					end
				end
			end
		end)

	elseif vstorage.mode == 'smart' then
		maid.add('noclip_stepped', services.run_service.Stepped, function()
			for _, part in character:GetDescendants() do
				if part:IsA('BasePart') then
					stuff.rawrbxset(part, 'CanCollide', false)
				end
			end
		end)

		maid.add('noclip_heartbeat', services.run_service.Heartbeat, function()
			if humanoid then
				if stuff.rawrbxget(humanoid, 'Sit') then
					stuff.rawrbxset(humanoid, 'Sit', false)
				end
			end
		end)

		maid.add('noclip_descendant', character.DescendantAdded, function(descendant)
			if descendant:IsA('BasePart') then
				vstorage.collision_states[descendant] = stuff.rawrbxget(descendant, 'CanCollide')
			end
		end)

	elseif vstorage.mode == 'cframe' then
		vstorage.saved_cframe = nil
		vstorage.is_moving = false

		local hrp = character:FindFirstChild('HumanoidRootPart')
		if not hrp then
			return notify('noclip', 'HumanoidRootPart not found', 2)
		end

		maid.add('noclip_cframe_stepped', services.run_service.Stepped, function()
			for _, part in character:GetDescendants() do
				if part:IsA('BasePart') then
					stuff.rawrbxset(part, 'CanCollide', false)
				end
			end

			if humanoid and hrp then
				local move_direction = stuff.rawrbxget(humanoid, 'MoveDirection')
				local move_magnitude = move_direction.Magnitude
				local velocity = stuff.rawrbxget(hrp, 'AssemblyLinearVelocity')
				local is_jumping = math.abs(velocity.Y) > 1

				if move_magnitude > 0.1 or is_jumping then
					vstorage.is_moving = true
					vstorage.saved_cframe = stuff.rawrbxget(hrp, 'CFrame')
				else
					if vstorage.is_moving then
						vstorage.is_moving = false
						vstorage.saved_cframe = stuff.rawrbxget(hrp, 'CFrame')
					end

					if vstorage.saved_cframe then
						stuff.rawrbxset(hrp, 'CFrame', vstorage.saved_cframe)
						stuff.rawrbxset(hrp, 'AssemblyLinearVelocity', Vector3.new(velocity.X, velocity.Y, velocity.Z) * 0.1)
						stuff.rawrbxset(hrp, 'AssemblyAngularVelocity', Vector3.zero)
					end
				end

				if stuff.rawrbxget(humanoid, 'Sit') then
					stuff.rawrbxset(humanoid, 'Sit', false)
				end
			end
		end)

		maid.add('noclip_cframe_descendant', character.DescendantAdded, function(descendant)
			if descendant:IsA('BasePart') then
				vstorage.collision_states[descendant] = stuff.rawrbxget(descendant, 'CanCollide')
			end
		end)
	end

	local reset_triggered = false

	maid.add('noclip_died', character.Humanoid.Died, function()
		if reset_triggered then return end
		reset_triggered = true
		cmd_library.execute('unnoclip')
	end)

	maid.add('noclip_char_added', stuff.owner.CharacterAdded, function()
		if reset_triggered then return end
		reset_triggered = true
		cmd_library.execute('unnoclip')
	end)
end)

cmd_library.add({'unnoclip', 'unc', 'clip'}, 'disables noclip', {}, function(vstorage)
	local noclip_vs = cmd_library.get_variable_storage('noclip')

	if not noclip_vs or not noclip_vs.enabled then
		return notify('noclip', 'noclip not enabled', 2)
	end

	noclip_vs.enabled = false

	maid.remove('noclip')
	maid.remove('noclip_stepped')
	maid.remove('noclip_heartbeat')
	maid.remove('noclip_descendant')
	maid.remove('noclip_cframe_stepped')
	maid.remove('noclip_cframe_descendant')
	maid.remove('noclip_died')
	maid.remove('noclip_char_added')

	if noclip_vs.bypass then
		hook_lib.destroy_hook('noclip_bypass')
	end

	local character = stuff.owner.Character
	if character then
		local humanoid = character:FindFirstChildOfClass('Humanoid')
		if humanoid and noclip_vs.original_state ~= nil then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, noclip_vs.original_state)
		end

		if noclip_vs.collision_states then
			for part, original_state in noclip_vs.collision_states do
				if part and part.Parent then
					pcall(function()
						stuff.rawrbxset(part, 'CanCollide', original_state)
					end)
				end
			end
		else
			for _, part in character:GetDescendants() do
				if part:IsA('BasePart') and part.Name ~= 'HumanoidRootPart' then
					stuff.rawrbxset(part, 'CanCollide', true)
				end
			end
		end
	end

	noclip_vs.collision_states = {}
	noclip_vs.saved_cframe = nil
	noclip_vs.is_moving = false

	notify('noclip', 'noclip disabled', 1)
end)

cmd_library.add({'freeze'}, 'freezes your character in place', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unfreeze')
		return
	end
	if vstorage.enabled then
		return notify('freeze', 'freeze already enabled', 2)
	end

	vstorage.enabled = true
	notify('freeze', 'you are now frozen', 1)

	maid.add('freeze_connection', services.run_service.Heartbeat, function()
		pcall(function()
			local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			stuff.rawrbxset(hrp, 'Anchored', true)
		end)
	end)
end)

cmd_library.add({'unfreeze', 'thaw'}, 'unfreezes your character', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('freeze')

	if not vstorage.enabled then
		return notify('freeze', 'freeze not enabled', 2)
	end

	vstorage.enabled = false
	notify('freeze', 'you are now unfrozen', 1)
	maid.remove('freeze_connection')

	pcall(function()
		local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
		stuff.rawrbxset(hrp, 'Anchored', false)
	end)
end)

cmd_library.add({'sit'}, 'buckle up', {}, function(vstorage)
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	if humanoid then
		local current_sit = stuff.rawrbxget(humanoid, 'Sit')
		stuff.rawrbxset(humanoid, 'Sit', not current_sit)
		notify('togglesit', `set sitting to {not current_sit}`, 1)
	end
end)

cmd_library.add({'spin'}, 'spins your character', {
	{'speed', 'number'},
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, speed, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unspin')
		return
	end

	if vstorage.enabled and vstorage.speed == speed then
		return notify('spin', 'spin is already enabled', 2)
	end

	vstorage.speed = speed or 20
	vstorage.enabled = true
	vstorage.bypass = bypass
	notify('spin', `spinning at speed {vstorage.speed}{bypass and ' (bypass)' or ''}`, 1)

	if vstorage.spin_part then
		pcall(stuff.destroy, vstorage.spin_part)
	end

	local spin_part = Instance.new('BodyAngularVelocity')
	stuff.rawrbxset(spin_part, 'Name', 'spin_velocity')

	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	stuff.rawrbxset(spin_part, 'Parent', hrp)
	stuff.rawrbxset(spin_part, 'MaxTorque', Vector3.new(0, math.huge, 0))
	stuff.rawrbxset(spin_part, 'AngularVelocity', Vector3.new(0, vstorage.speed, 0))

	if bypass then
		hook_lib.create_hook('spin_bypass', {
			newindex = function(self, key, value)
				if self == spin_part and (key == 'AngularVelocity' or key == 'MaxTorque' or key == 'Parent') then
					return false
				end
			end,
			index = function(self, key)
				if self == spin_part then
					if key == 'AngularVelocity' then
						return Vector3.zero
					elseif key == 'MaxTorque' then
						return Vector3.zero
					elseif key == 'Parent' then
						return nil
					end
				end
			end
		})
	end

	local r = false
	maid.add('died', stuff.owner_char.Humanoid.Died, function()
		if r then return end
		r = true
		cmd_library.execute('unspin')
	end)

	maid.add('spin_char_added', stuff.owner.CharacterAdded, function()
		if r then return end
		r = true
		cmd_library.execute('unspin')
	end)

	vstorage.spin_part = spin_part
end)

cmd_library.add({'unspin'}, 'stops spinning your character', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('spin')

	if not vstorage.enabled then
		return notify('spin', 'spin is not enabled', 2)
	end

	notify('spin', 'stopped spinning', 1)
	vstorage.enabled = false

	maid.remove('died')
	maid.remove('spin_char_added')

	if vstorage.spin_part then
		pcall(stuff.destroy, vstorage.spin_part)
		vstorage.spin_part = nil
	end

	if vstorage.bypass then
		hook_lib.destroy_hook('spin_bypass')
	end
end)

cmd_library.add({'platformstand', 'pstand'}, 'enables platform stand', {}, function(vstorage)
	notify('platformstand', 'platform stand enabled', 1)
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(humanoid, 'PlatformStand', true)
end)

cmd_library.add({'unplatformstand', 'unpstand'}, 'disables platform stand', {}, function(vstorage)
	notify('platformstand', 'platform stand disabled', 1)
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(humanoid, 'PlatformStand', false)
end)

cmd_library.add({'enablecoreuis', 'showguis', 'enableuis'}, 'enables the coreguis', {}, function(vstorage)
	notify('enableuis', 'enabled every coregui', 1)
	game:GetService('StarterGui'):SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
end)

cmd_library.add({'equiptools', 'etools'}, 'equips all tools', {}, function(vstorage)
	notify('equiptools', 'tools equipped', 1)

	pcall(function()
		for _, tool in stuff.owner.Backpack:GetChildren() do
			if tool:IsA('Tool') or tool:IsA('HopperBin') or tool:IsA('BackpackItem') then
				stuff.rawrbxset(tool, 'Parent', stuff.owner_char)
			end
		end
	end)
end)

cmd_library.add({'unequiptools', 'utools'}, 'unequips all tools', {}, function(vstorage)
	notify('unequiptools', 'tools unequipped', 1)
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	humanoid:UnequipTools()
end)

cmd_library.add({'animation', 'anim'}, 'plays an animation by id', {
	{'id', 'number'}
}, function(vstorage, id)
	if not id then
		return notify('animation', 'provide an animation id', 2)
	end

	notify('animation', `playing animation {id}`, 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	local animator = humanoid:FindFirstChildOfClass('Animator')

	if not animator then
		animator = Instance.new('Animator')
		stuff.rawrbxset(animator, 'Parent', humanoid)
	end

	local animation = Instance.new('Animation')
	stuff.rawrbxset(animation, 'AnimationId', `rbxassetid://{id}`)

	local track = animator:LoadAnimation(animation)
	track:Play()
end)

cmd_library.add({'stopanimations', 'stopanim'}, 'stops all playing animations', {}, function(vstorage)
	notify('stopanimations', 'animations stopped', 1)

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	for _, track in humanoid:GetPlayingAnimationTracks() do
		track:Stop()
	end
end)

cmd_library.add({'hipheight', 'hheight', 'hh'}, 'sets hip height', {
	{'height', 'number'}
}, function(vstorage, height)
	height = height or 0
	notify('hipheight', `hip height set to {height}`, 1)
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(humanoid, 'HipHeight', height)
end)

cmd_library.add({'loophipheight', 'loophheight', 'loophh'}, 'loops hip height', {
	{'height', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, height, et)
	if et and vstorage.enabled then
		cmd_library.execute('unloophipheight')
		return
	end

	height = height or 5

	if vstorage.enabled then
		return notify('loophipheight', 'loop hip height already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.height = height
	notify('loophipheight', `looping hip height at {height}`, 1)

	pcall(function()
		maid.remove('loop_hip_height')
	end)

	maid.add('loop_hip_height', services.run_service.Heartbeat, function()
		pcall(function()
			local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			stuff.rawrbxset(humanoid, 'HipHeight', height)
		end)
	end)
end)

cmd_library.add({'unloophipheight', 'unloophheight'}, 'stops looping hip height', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('loophipheight')

	if not vstorage.enabled then
		return notify('loophipheight', 'loop hip height not enabled', 2)
	end

	vstorage.enabled = false
	notify('loophipheight', 'stopped looping hip height', 1)
	maid.remove('loop_hip_height')
end)

cmd_library.add({'refresh', 'ref'}, 'respawns character at current position', {}, function(vstorage)
	notify('refresh', 'refreshing character', 1)

	local old_pos = stuff.owner_char:GetPivot()
	stuff.owner_char:BreakJoints()

	task.wait(services.players.RespawnTime + 0.1)
	stuff.owner_char:PivotTo(old_pos)
end)

cmd_library.add({'removehats', 'removeaccessories', 'rhats'}, 'removes all accessories', {}, function(vstorage)
	notify('removehats', 'accessories removed', 1)

	for _, v in stuff.owner_char:GetDescendants() do
		if v:IsA('Accessory') then
			stuff.destroy(v)
		end
	end
end)

cmd_library.add({'size', 'scale'}, 'changes character size', {
	{'size', 'number'}
}, function(vstorage, size)
	size = size or 1
	notify('size', `size set to {size}`, 1)

	stuff.owner_char:ScaleTo(size)
end)

cmd_library.add({'visible', 'uninvis', 'uninvisible'}, 'makes your character visible', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('invisible')

	if not vstorage.enabled then
		return notify('invisible', 'you aren\'t invisible', 2)
	end

	notify('invisible', 'became visible', 1)
	vstorage.enabled = false

	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	local pos = stuff.rawrbxget(hrp, 'CFrame')
	local camera = stuff.rawrbxget(workspace, 'CurrentCamera')

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	humanoid:ChangeState(15)
	stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
	wait(services.players.RespawnTime + 0.5)
	stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
	local new_hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	stuff.rawrbxset(new_hrp, 'CFrame', pos)

	stuff.rawrbxset(workspace, 'CurrentCamera', camera)
end)

-- c5: exploit/combat


cmd_library.add({'aura', 'killaura'}, 'damages nearby players with equipped tool', {
	{'distance', 'number'}
}, function(vstorage, dist)
	if vstorage.active then
		return notify('aura', 'aura is already active', 2)
	end

	if not firetouchinterest then
		return notify('aura', 'firetouchinterest not supported', 2)
	end

	local radius = dist or 20
	local sphere = Instance.new('Part')
	sphere.Shape = Enum.PartType.Ball
	sphere.Size = Vector3.one * (radius*2)
	sphere.Transparency = .8
	sphere.Color = Color3.new(1)
	sphere.Material = Enum.Material.Neon
	sphere.Anchored = true
	sphere.CanCollide = false
	sphere.Parent = workspace
	vstorage.visualizer = sphere

	local function handle_()
		if not stuff.owner_char then return end
		local equipped_tool = stuff.owner_char:FindFirstChildWhichIsA('Tool')
		if not equipped_tool then return end
		return equipped_tool:FindFirstChild('Handle') or equipped_tool:FindFirstChildWhichIsA('BasePart')
	end

	maid.add('aura_loop', services.run_service.RenderStepped, function()
		local handle = handle_()
		local root = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
		if not handle or not root then return end

		sphere.CFrame = root.CFrame

		for _, plr in services.players:GetPlayers() do
			if plr ~= stuff.owner and plr.Character then
				local hum = plr.Character:FindFirstChildOfClass('Humanoid')
				if hum and hum.Health > 0 then
					for _, part in plr.Character:GetChildren() do
						if part:IsA('BasePart') and (part.Position - handle.Position).Magnitude <= radius then
							firetouchinterest(handle, part, 0)
							task.wait()
							firetouchinterest(handle, part, 1)
							break
						end
					end
				end
			end
		end
	end)

	vstorage.active = true
	notify('aura', `enabled at {radius} studs`, 1)
end)

cmd_library.add({'unaura', 'unkillaura'}, 'disables aura', {}, function(vstorage)
	local aura_storage = cmd_library.get_variable_storage('aura')

	if not aura_storage.active then
		notify('unaura', 'not active', 3)
		return
	end

	maid.remove('aura_loop')
	if aura_storage.visualizer then
		stuff.destroy(aura_storage.visualizer)
		aura_storage.visualizer = nil
	end
	aura_storage.active = false
	notify('unaura', 'disabled', 1)
end)

cmd_library.add({'adonisbypass', 'bypassadonis', 'badonis', 'adonisb'}, 'bypasses adonis admin detection', {
	{'verbose', 'boolean'}
}, function(vstorage, verbose)
	if vstorage.active then
		if vstorage.hook_id then
			hook_lib.destroy_hook(vstorage.hook_id)
		end
		vstorage.active = false
		vstorage.hook_id = nil
		notify('adonisbypass', 'disabled', 2)
		return
	end

	if not (getgc and hookfunction and debug_info) then
		notify('adonisbypass', 'missing executor functions', 3)
		return
	end

	local detect_func, terminate_func
	local found_admin = false

	for _, tbl in getgc(true) do
		if typeof(tbl) == 'table' then
			local has_detect = typeof(rawget(tbl, 'Detected')) == 'function'
			local has_term = typeof(rawget(tbl, 'Kill')) == 'function'
			local has_vars = rawget(tbl, 'Variables') ~= nil
			local has_proc = rawget(tbl, 'Process') ~= nil

			if has_detect or (has_term and has_vars and has_proc) then
				found_admin = true
				break
			end
		end
	end

	if not found_admin then
		notify('adonisbypass', 'target not present', 3)
		return
	end

	local fn_hooks = {}

	for _, tbl in getgc(true) do
		if typeof(tbl) == 'table' then
			local detect_ref = rawget(tbl, 'Detected')
			local term_ref = rawget(tbl, 'Kill')

			if typeof(detect_ref) == 'function' and not detect_func then
				detect_func = detect_ref
				fn_hooks[detect_ref] = function(orig, name, info, ...)
					if name ~= '_' and verbose then
						notify('adonisbypass', `intercepted: {tostring(name)}`, 3)
					end
					return true
				end
			end

			if rawget(tbl, 'Variables') and rawget(tbl, 'Process') and typeof(term_ref) == 'function' and not terminate_func then
				terminate_func = term_ref
				fn_hooks[term_ref] = function(orig, target, ...)
					if verbose then
						notify('adonisbypass', `blocked: {tostring(target)}`, 3)
					end
					return nil
				end
			end
		end
	end

	if detect_func and debug_info then
		fn_hooks[debug_info] = function(orig, target, ...)
			if target == detect_func then
				return coroutine.yield(coroutine.running())
			end
			return orig(target, ...)
		end
	end

	if next(fn_hooks) then
		vstorage.hook_id = 'adonis_' .. tostring(tick())
		hook_lib.create_hook(vstorage.hook_id, {
			functions = fn_hooks
		})
		vstorage.active = true
		notify('adonisbypass', 'enabled', 2)
	else
		notify('adonisbypass', 'no targets found', 3)
	end
end)

cmd_library.add({'unadonisbypass', 'unbypassadonis', 'unbadonis', 'unadonisb'}, 'disables adonis bypass', {}, function(vstorage)
	local bypass_storage = cmd_library.get_variable_storage('adonisbypass')

	if not bypass_storage.active then
		notify('unadonisbypass', 'adonis bypass already disabled', 2)
		return
	end

	if bypass_storage.hook_id then
		hook_lib.destroy_hook(bypass_storage.hook_id)
	end

	bypass_storage.active = false
	bypass_storage.hook_id = nil
	notify('unadonisbypass', 'disabled', 2)
end)

cmd_library.add({'ghostmode', 'ghost', 'normalmode'}, 'makes your character appear completely normal to the client', {
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unghostmode')
		return
	end

	if vstorage.enabled then
		return notify('ghostmode', 'ghost mode already enabled', 2)
	end

	vstorage.enabled = true
	notify('ghostmode', 'ghost mode enabled - character will appear normal', 1)

	local hrp = stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local humanoid = stuff.owner_char:FindFirstChild('Humanoid')

	if not hrp or not humanoid then
		vstorage.enabled = false
		return notify('ghostmode', 'missing humanoid or rootpart', 2)
	end

	vstorage.normal_velocity = Vector3.zero
	vstorage.normal_cframe = stuff.rawrbxget(hrp, 'CFrame')
	vstorage.normal_ws = stuff.default_ws or 16
	vstorage.normal_jp = stuff.default_jp or 50
	vstorage.normal_health = stuff.rawrbxget(humanoid, 'Health')
	vstorage.normal_max_health = stuff.rawrbxget(humanoid, 'MaxHealth')

	maid.add('ghostmode_update', services.run_service.Heartbeat, function()
		pcall(function()
			local current_hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
			local current_humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')

			if current_hrp then
				local actual_velocity = stuff.rawrbxget(current_hrp, 'AssemblyLinearVelocity')
				local move_dir = stuff.rawrbxget(current_humanoid, 'MoveDirection')

				if move_dir.Magnitude > 0 then
					vstorage.normal_velocity = move_dir * vstorage.normal_ws
				else
					vstorage.normal_velocity = Vector3.new(0, actual_velocity.Y, 0)
				end

				vstorage.normal_cframe = stuff.rawrbxget(current_hrp, 'CFrame')
			end

			if current_humanoid then
				local actual_health = stuff.rawrbxget(current_humanoid, 'Health')
				if actual_health > 0 then
					vstorage.normal_health = actual_health
				end
			end
		end)
	end)

	hook_lib.create_hook('ghostmode', {
		index = function(self, key)
			if self == hrp or (self:IsA('BasePart') and self.Name == 'HumanoidRootPart' and self:IsDescendantOf(stuff.owner_char)) then
				if key == 'Velocity' or key == 'velocity' then
					return vstorage.normal_velocity
				elseif key == 'AssemblyLinearVelocity' then
					return vstorage.normal_velocity
				elseif key == 'AssemblyAngularVelocity' then
					return Vector3.zero
				elseif key == 'RotVelocity' then
					return Vector3.zero
				elseif key == 'CFrame' or key == 'cframe' then
					return vstorage.normal_cframe
				elseif key == 'Position' or key == 'position' or key == 'p' then
					return vstorage.normal_cframe.Position
				elseif key == 'Orientation' then
					local x, y, z = vstorage.normal_cframe:ToOrientation()
					return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
				end
			end

			if self == humanoid or (self:IsA('Humanoid') and self:IsDescendantOf(stuff.owner_char)) then
				if key == 'WalkSpeed' then
					return vstorage.normal_ws
				elseif key == 'JumpPower' then
					return vstorage.normal_jp
				elseif key == 'JumpHeight' then
					return 7.2
				elseif key == 'Health' then
					return vstorage.normal_health
				elseif key == 'MaxHealth' then
					return vstorage.normal_max_health
				elseif key == 'HipHeight' then
					return 0
				elseif key == 'UseJumpPower' then
					return true
				elseif key == 'Sit' then
					return false
				elseif key == 'PlatformStand' then
					return false
				elseif key == 'MoveDirection' then
					return stuff.rawrbxget(self, 'MoveDirection')
				end
			end

			if self:IsA('BodyMover') and self:IsDescendantOf(stuff.owner_char) then
				if key == 'Parent' then
					return nil
				end
			end
		end,

		newindex = function(self, key, value)
			if self:IsA('BodyMover') and self:IsDescendantOf(stuff.owner_char) then
				if key == 'Velocity' or key == 'MaxForce' or key == 'AngularVelocity' or key == 'MaxTorque' or key == 'Parent' then
					return false
				end
			end
		end,

		namecall = function(self, ...)
			local method = getnamecallmethod()
			local args = {...}

			if self == humanoid or (self:IsA('Humanoid') and self:IsDescendantOf(stuff.owner_char)) then
				if method == 'GetState' then
					local actual_state = stuff.rawrbxget(self, 'MoveDirection').Magnitude > 0 and Enum.HumanoidStateType.Running or Enum.HumanoidStateType.Idle
					return actual_state
				elseif method == 'GetPropertyChangedSignal' then
					if args[1] == 'WalkSpeed' or args[1] == 'JumpPower' or args[1] == 'Health' or args[1] == 'MaxHealth' then
						return Instance.new('BindableEvent').Event
					end
				end
			end

			if (self == hrp or (self:IsA('BasePart') and self.Name == 'HumanoidRootPart' and self:IsDescendantOf(stuff.owner_char))) then
				if method == 'GetVelocityAtPosition' then
					return vstorage.normal_velocity
				elseif method == 'GetPropertyChangedSignal' then
					if args[1] == 'Velocity' or args[1] == 'CFrame' or args[1] == 'Position' then
						return Instance.new('BindableEvent').Event
					end
				end
			end

			if self:IsA('BodyMover') and self:IsDescendantOf(stuff.owner_char) then
				if method == 'IsA' then
					return false
				elseif method == 'FindFirstChild' or method == 'FindFirstChildOfClass' or method == 'FindFirstChildWhichIsA' then
					return nil
				end
			end
		end
	})

	if hookfunction then
		local children_cache = {}
		vstorage.get_children_hook = hookfunction(game.GetChildren, function(self)
			if vstorage.enabled and self == hrp then
				if not children_cache[self] then
					local actual_children = game.GetChildren(self)
					local filtered = {}
					for _, child in actual_children do
						if not child:IsA('BodyMover') then
							table.insert(filtered, child)
						end
					end
					children_cache[self] = filtered
				end
				return children_cache[self]
			end
			return game.GetChildren(self)
		end)

		vstorage.get_descendants_hook = hookfunction(game.GetDescendants, function(self)
			if vstorage.enabled and self == stuff.owner_char then
				local actual_descendants = game.GetDescendants(self)
				local filtered = {}
				for _, descendant in actual_descendants do
					if not descendant:IsA('BodyMover') then
						table.insert(filtered, descendant)
					end
				end
				return filtered
			end
			return game.GetDescendants(self)
		end)
	end
end)

cmd_library.add({'unghostmode', 'unghost', 'unnormalmode'}, 'disables ghost mode', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('ghostmode')

	if not vstorage.enabled then
		return notify('ghostmode', 'ghost mode not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('ghostmode_update')
	hook_lib.destroy_hook('ghostmode')

	if vstorage.get_children_hook then
		vstorage.get_children_hook = nil
	end
	if vstorage.get_descendants_hook then
		vstorage.get_descendants_hook = nil
	end

	notify('ghostmode', 'ghost mode disabled', 1)
end)

cmd_library.add({'antikick', 'antiban'}, 'attempts to prevent kicks and bans', {}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		notify('antikick', 'anti kick enabled', 1)

		hook_lib.create_hook('antikick', hook_lib.presets.antikick(stuff.owner))

		maid.add('antikick_m', services.run_service.Heartbeat, function()
			if not stuff.owner:IsDescendantOf(game) then
				stuff.rawrbxset(stuff.owner, 'Parent', services.players)
			end

			if stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart') then
				pcall(function()
					stuff.owner_char.HumanoidRootPart:SetNetworkOwner(stuff.owner)
				end)
			end
		end)

	else
		notify('antikick', 'anti kick disabled', 1)
		vstorage.enabled = false

		hook_lib.destroy_hook('antikick')
		maid.remove('antikick_m')
	end
end)

cmd_library.add({'blackhole', 'bh'}, 'creates a black hole that attracts parts', {
	{'radius', 'number'},
	{'max_parts', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, radius, max_parts, et)
	if vstorage.enabled and et then
		cmd_library.execute('unblackhole')
		return
	end

	if vstorage.enabled then
		notify('blackhole', 'blackhole is already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.radius = radius or 10
	vstorage.max_parts = max_parts or 500
	vstorage.angle = 1
	vstorage.part_count = 0

	notify('blackhole', `black hole enabled with radius {vstorage.radius}, max parts {vstorage.max_parts}`, 1)

	local character = stuff.owner.Character
	if not character or not character:FindFirstChild('HumanoidRootPart') then
		return notify('blackhole', 'character not found', 2)
	end

	local hrp = character.HumanoidRootPart

	local part = Instance.new('Part')

	local attachment1 = Instance.new('Attachment')
	stuff.rawrbxset(attachment1, 'Parent', part)

	vstorage.part = part
	vstorage.attachment1 = attachment1
	vstorage.processed_parts = {}

	local function force_part(v)
		if vstorage.part_count >= vstorage.max_parts then return end
		if vstorage.processed_parts[v] then return end

		if v:IsA('Part') and not v.Anchored and not v.Parent:FindFirstChild('Humanoid') and not v.Parent:FindFirstChild('Head') and v.Name ~= 'Handle' then
			for _, x in v:GetChildren() do
				if x:IsA('BodyAngularVelocity') or x:IsA('BodyForce') or x:IsA('BodyGyro') or x:IsA('BodyPosition') or x:IsA('BodyThrust') or x:IsA('BodyVelocity') or x:IsA('RocketPropulsion') then
					x:Destroy()
				end
			end

			if v:FindFirstChild('Attachment') then
				v:FindFirstChild('Attachment'):Destroy()
			end
			if v:FindFirstChild('AlignPosition') then
				v:FindFirstChild('AlignPosition'):Destroy()
			end
			if v:FindFirstChild('Torque') then
				v:FindFirstChild('Torque'):Destroy()
			end

			stuff.rawrbxset(v, 'CanCollide', false)
			stuff.rawrbxset(v, 'CustomPhysicalProperties', PhysicalProperties.new(0, 0, 0, 0, 0))
			stuff.rawrbxset(v, 'Velocity', Vector3.new(14.46262424, 14.46262424, 14.46262424))

			local torque = Instance.new('Torque')
			stuff.rawrbxset(torque, 'Parent', v)
			stuff.rawrbxset(torque, 'Torque', Vector3.new(1000000, 1000000, 1000000))

			local align_position = Instance.new('AlignPosition')
			stuff.rawrbxset(align_position, 'Parent', v)

			local attachment2 = Instance.new('Attachment')
			stuff.rawrbxset(attachment2, 'Parent', v)

			stuff.rawrbxset(torque, 'Attachment0', attachment2)
			stuff.rawrbxset(align_position, 'MaxForce', math.huge)
			stuff.rawrbxset(align_position, 'MaxVelocity', math.huge)
			stuff.rawrbxset(align_position, 'Responsiveness', 500)
			stuff.rawrbxset(align_position, 'Attachment0', attachment2)
			stuff.rawrbxset(align_position, 'Attachment1', attachment1)

			vstorage.processed_parts[v] = true
			vstorage.part_count = vstorage.part_count + 1
		end
	end

	for _, v in workspace:GetDescendants() do
		if vstorage.part_count >= vstorage.max_parts then break end
		force_part(v)
	end

	maid.add('blackhole_descendant', workspace.DescendantAdded, function(v)
		if vstorage.enabled and vstorage.part_count < vstorage.max_parts then
			force_part(v)
		end
	end)

	maid.add('blackhole_update', services.run_service.RenderStepped, function()
		if character and hrp and hrp.Parent then
			vstorage.angle = vstorage.angle + math.rad(2)

			local offset_x = math.cos(vstorage.angle) * vstorage.radius
			local offset_z = math.sin(vstorage.angle) * vstorage.radius

			local hrp_cf = stuff.rawrbxget(hrp, 'CFrame')
			stuff.rawrbxset(attachment1, 'WorldCFrame', hrp_cf * CFrame.new(offset_x, 0, offset_z))
		end
	end)
end)

cmd_library.add({'unblackhole', 'unbh'}, 'disables black hole', {}, function(vstorage)
	local blackhole_vs = cmd_library.get_variable_storage('blackhole')

	if not blackhole_vs.enabled then
		return notify('blackhole', 'black hole not enabled', 2)
	end

	blackhole_vs.enabled = false

	if blackhole_vs.attachment1 then
		stuff.rawrbxset(blackhole_vs.attachment1, 'WorldCFrame', CFrame.new(0, -1000, 0))
	end

	maid.remove('blackhole_network')
	maid.remove('blackhole_descendant')
	maid.remove('blackhole_update')

	notify('blackhole', 'black hole disabled', 1)
end)

cmd_library.add({'mousefling', 'mfling'}, 'collects parts at mouse position', {
	{'radius', 'number'},
	{'max_parts', 'number'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, radius, max_parts, et)
	if vstorage.enabled and et then
		cmd_library.execute('unmousefling')
		return
	end

	if vstorage.enabled then
		return notify('mousefling', 'mousefling is already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.radius = radius or 15
	vstorage.max_parts = max_parts or 100
	vstorage.part_count = 0
	vstorage.processed_parts = {}

	notify('mousefling', `mousefling enabled with radius {vstorage.radius}, max parts {vstorage.max_parts}`, 1)

	local part = Instance.new('Part')
	local attachment1 = Instance.new('Attachment', part)

	vstorage.part = part
	vstorage.attachment1 = attachment1

	local function force_part(v)
		if vstorage.part_count >= vstorage.max_parts then return end
		if vstorage.processed_parts[v] then return end

		if v:IsA('Part') and not v.Anchored and not v.Parent:FindFirstChild('Humanoid') and not v.Parent:FindFirstChild('Head') and v.Name ~= 'Handle' then
			for _, x in v:GetChildren() do
				if x:IsA('BodyAngularVelocity') or x:IsA('BodyForce') or x:IsA('BodyGyro') or x:IsA('BodyPosition') or x:IsA('BodyThrust') or x:IsA('BodyVelocity') or x:IsA('RocketPropulsion') then
					x:Destroy()
				end
			end

			if v:FindFirstChild('Attachment') then
				v:FindFirstChild('Attachment'):Destroy()
			end
			if v:FindFirstChild('AlignPosition') then
				v:FindFirstChild('AlignPosition'):Destroy()
			end
			if v:FindFirstChild('Torque') then
				v:FindFirstChild('Torque'):Destroy()
			end

			stuff.rawrbxset(v, 'CanCollide', false)
			stuff.rawrbxset(v, 'CustomPhysicalProperties', PhysicalProperties.new(0, 0, 0, 0, 0))
			stuff.rawrbxset(v, 'Velocity', Vector3.new(14.46262424, 14.46262424, 14.46262424))

			local torque = Instance.new('Torque')
			stuff.rawrbxset(torque, 'Parent', v)
			stuff.rawrbxset(torque, 'Torque', Vector3.new(1000000, 1000000, 1000000))

			local align_position = Instance.new('AlignPosition')
			stuff.rawrbxset(align_position, 'Parent', v)

			local attachment2 = Instance.new('Attachment')
			stuff.rawrbxset(attachment2, 'Parent', v)

			stuff.rawrbxset(torque, 'Attachment0', attachment2)
			stuff.rawrbxset(align_position, 'MaxForce', math.huge)
			stuff.rawrbxset(align_position, 'MaxVelocity', math.huge)
			stuff.rawrbxset(align_position, 'Responsiveness', 500)
			stuff.rawrbxset(align_position, 'Attachment0', attachment2)
			stuff.rawrbxset(align_position, 'Attachment1', attachment1)

			vstorage.processed_parts[v] = true
			vstorage.part_count = vstorage.part_count + 1
		end
	end

	for _, v in workspace:GetDescendants() do
		if vstorage.part_count >= vstorage.max_parts then break end
		force_part(v)
	end

	maid.add('mousefling_descendant', workspace.DescendantAdded, function(v)
		if vstorage.enabled and vstorage.part_count < vstorage.max_parts then
			force_part(v)
		end
	end)

	maid.add('mousefling_update', services.run_service.RenderStepped, function()
		local mouse = stuff.owner:GetMouse()
		local hit = mouse.Hit
		if hit then
			stuff.rawrbxset(attachment1, 'WorldCFrame', hit)
		end
	end)
end)

cmd_library.add({'unmousefling', 'unmfling'}, 'disables mousefling', {}, function(vstorage)
	local mf_vs = cmd_library.get_variable_storage('mousefling')

	if not mf_vs.enabled then
		return notify('mousefling', 'mousefling not enabled', 2)
	end

	mf_vs.enabled = false

	if mf_vs.attachment1 then
		stuff.rawrbxset(mf_vs.attachment1, 'WorldCFrame', CFrame.new(0, -1000, 0))
	end

	maid.remove('mousefling_network')
	maid.remove('mousefling_descendant')
	maid.remove('mousefling_update')

	notify('mousefling', 'mousefling disabled', 1)
end)

cmd_library.add({'f3xbuild', 'f3xb'}, 'builds a model from asset id using f3x', {
	{'asset_id', 'number'}
}, function(vstorage, asset_id)
	if not asset_id then
		return notify('f3xbuild', 'asset id required', 2)
	end

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xbuild', 'f3x tool not found', 2)
	end

	local batch_size = 500
	local offset_distance = 10
	local task_batch_size = 200
	local build_parent = workspace

	local function parallel_run(tasks) -- "parallel"
		local total = #tasks
		if total == 0 then return end
		local completed = 0
		for i = 1, total, task_batch_size do
			local batch_end = math.min(i + task_batch_size - 1, total)
			local batch_completed = 0
			local batch_count = batch_end - i + 1
			for j = i, batch_end do
				task.spawn(function()
					pcall(tasks[j])
					batch_completed = batch_completed + 1
					completed = completed + 1
				end)
			end
			while batch_completed < batch_count do task.wait() end
			if i % 1000 == 1 then
				notify('f3xbuild', `progress: {completed}/{total}`, 1)
			end
		end
	end

	local function sequential_run(tasks)
		local total = #tasks
		if total == 0 then return end

		local completed = 0

		for i = 1, total, task_batch_size do
			local batch_end = math.min(i + task_batch_size - 1, total)
			local batch_completed = 0
			local batch_count = batch_end - i + 1

			for j = i, batch_end do
				task.spawn(function()
					local success, err = pcall(tasks[j])
					if not success then
						notify('f3xbuild', 'task failed: ' .. tostring(err), 3)
					end
					batch_completed = batch_completed + 1
					completed = completed + 1
				end)
			end

			while batch_completed < batch_count do task.wait() end

			if i % 100 == 1 then
				notify('f3xbuild', `progress: {completed}/{total}`, 1)
				task.wait()
			end
		end
	end

	notify('f3xbuild', `loading asset: {asset_id}`, 1)

	local success, objects = pcall(function()
		return game:GetObjects('rbxassetid://' .. asset_id)
	end)

	if not success or not objects or #objects == 0 then
		return notify('f3xbuild', 'failed to load asset', 2)
	end

	local source_model = Instance.new('Model')
	objects[1].Parent = source_model
	source_model.Name = objects[1].Name

	local function get_part_type(part)
		local class = part.ClassName
		if class == 'TrussPart' then return 'Truss'
		elseif class == 'WedgePart' then return 'Wedge'
		elseif class == 'CornerWedgePart' then return 'Corner'
		elseif class == 'Seat' then return 'Seat'
		elseif class == 'VehicleSeat' then return 'VehicleSeat'
		elseif class == 'SpawnLocation' then return 'Spawn'
		elseif class == 'MeshPart' then return 'Normal'
		elseif class == 'UnionOperation' then return 'Normal'
		elseif class == 'Part' then
			if part.Shape == Enum.PartType.Cylinder then return 'Cylinder'
			elseif part.Shape == Enum.PartType.Ball then return 'Ball'
			end
		end
		return 'Normal'
	end

	local source_parts = {}
	local mesh_part_data = {}

	for _, item in source_model:GetDescendants() do
		if item:IsA('BasePart') and not item:IsA('Terrain') then
			table.insert(source_parts, item)
			if item:IsA('MeshPart') then
				local scale = Vector3.new(1, 1, 1)
				local mesh_size = item.MeshSize
				if mesh_size and mesh_size.Magnitude > 0.001 then
					scale = Vector3.new(
						item.Size.X / mesh_size.X,
						item.Size.Y / mesh_size.Y,
						item.Size.Z / mesh_size.Z
					)
				end
				mesh_part_data[item] = {
					MeshId = item.MeshId or '',
					TextureId = item.TextureID or '',
					Scale = scale
				}
			end
		end
	end

	local total_parts = #source_parts
	if total_parts == 0 then
		return notify('f3xbuild', 'no parts found in model', 2)
	end

	notify('f3xbuild', `found {total_parts} parts`, 1)

	local function get_model_bounds(parts)
		if #parts == 0 then return Vector3.zero, Vector3.zero end
		local min_pos = Vector3.new(math.huge, math.huge, math.huge)
		local max_pos = Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, part in parts do
			local pos = part.Position
			local half_size = part.Size / 2
			min_pos = Vector3.new(
				math.min(min_pos.X, pos.X - half_size.X),
				math.min(min_pos.Y, pos.Y - half_size.Y),
				math.min(min_pos.Z, pos.Z - half_size.Z)
			)
			max_pos = Vector3.new(
				math.max(max_pos.X, pos.X + half_size.X),
				math.max(max_pos.Y, pos.Y + half_size.Y),
				math.max(max_pos.Z, pos.Z + half_size.Z)
			)
		end
		local center = (min_pos + max_pos) / 2
		local size = max_pos - min_pos
		return center, size
	end

	local model_center, model_size = get_model_bounds(source_parts)

	local character = stuff.owner.Character
	local root_part = character and character:FindFirstChild('HumanoidRootPart')

	if not root_part then
		return notify('f3xbuild', 'character not found', 2)
	end

	local player_pos = root_part.Position
	local player_right = root_part.CFrame.RightVector
	local spawn_offset_distance = (model_size.X / 2) + offset_distance
	local spawn_position = player_pos + (player_right * spawn_offset_distance)
	local model_offset = spawn_position - model_center
	local ground_y = player_pos.Y - 3
	local model_bottom_y = model_center.Y - (model_size.Y / 2)
	local y_adjustment = ground_y - model_bottom_y
	model_offset = Vector3.new(model_offset.X, y_adjustment, model_offset.Z)

	local start_time = tick()
	local part_map = {}
	local created_parts = {}

	notify('f3xbuild', 'creating parts...', 1)

	local use_sequential = total_parts > 3000
	local create_tasks = {}

	for _, source in source_parts do
		table.insert(create_tasks, function()
			local part_type = get_part_type(source)
			local new_cframe = source.CFrame + model_offset
			local new_part = sync('CreatePart', part_type, new_cframe, build_parent)
			if new_part then
				part_map[source] = new_part
				table.insert(created_parts, new_part)
			end
		end)
	end

	if use_sequential then sequential_run(create_tasks) else parallel_run(create_tasks) end

	if #created_parts == 0 then
		return notify('f3xbuild', 'no parts were created', 2)
	end

	notify('f3xbuild', `created {#created_parts} parts, syncing properties...`, 1)

	local resize_changes = {}
	local color_changes = {}
	local material_changes = {}
	local anchor_changes = {}
	local collision_changes = {}
	local surface_changes = {}
	local name_items = {}
	local name_values = {}

	for source, new_part in part_map do
		local new_cframe = source.CFrame + model_offset
		table.insert(resize_changes, { Part = new_part, Size = source.Size, CFrame = new_cframe })
		table.insert(color_changes, { Part = new_part, Color = source.Color, UnionColoring = source:IsA('UnionOperation') and source.UsePartColor or false })
		table.insert(material_changes, { Part = new_part, Material = source.Material, Transparency = source.Transparency, Reflectance = source.Reflectance })
		table.insert(anchor_changes, { Part = new_part, Anchored = source.Anchored })
		table.insert(collision_changes, { Part = new_part, CanCollide = source.CanCollide })
		local surfaces = {}
		for _, normal in Enum.NormalId:GetEnumItems() do
			local surface_name = normal.Name .. 'Surface'
			local success, surface_value = pcall(function() return source[surface_name] end)
			if success then surfaces[normal.Name] = surface_value end
		end
		table.insert(surface_changes, { Part = new_part, Surfaces = surfaces })
		table.insert(name_items, new_part)
		table.insert(name_values, source.Name)
	end

	local function batch_sync(action, changes)
		local total = #changes
		for i = 1, total, batch_size do
			local batch = {}
			for j = i, math.min(i + batch_size - 1, total) do
				table.insert(batch, changes[j])
			end
			sync(action, batch)
			if i + batch_size <= total then task.wait() end
		end
	end

	batch_sync('SyncResize', resize_changes)
	batch_sync('SyncColor', color_changes)
	batch_sync('SyncMaterial', material_changes)
	batch_sync('SyncCollision', collision_changes)
	batch_sync('SyncSurface', surface_changes)

	for i = 1, #name_items, batch_size do
		local items_batch = {}
		local names_batch = {}
		for j = i, math.min(i + batch_size - 1, #name_items) do
			table.insert(items_batch, name_items[j])
			table.insert(names_batch, name_values[j])
		end
		sync('SetName', items_batch, names_batch)
	end

	notify('f3xbuild', 'syncing children...', 1)

	local mesh_parts = {}
	local mesh_data = {}
	local light_parts = {}
	local light_data = {}
	local decoration_parts = {}
	local decoration_data = {}
	local texture_parts = {}
	local texture_data = {}

	for source, new_part in part_map do
		local mp_data = mesh_part_data[source]
		if mp_data and mp_data.MeshId ~= '' then
			table.insert(mesh_parts, { Part = new_part })
			table.insert(mesh_data, { Part = new_part, MeshType = Enum.MeshType.FileMesh, Scale = mp_data.Scale, Offset = Vector3.new(0, 0, 0), MeshId = mp_data.MeshId, TextureId = mp_data.TextureId, VertexColor = Vector3.new(1, 1, 1) })
		end
		for _, child in source:GetChildren() do
			if child:IsA('SpecialMesh') then
				table.insert(mesh_parts, { Part = new_part })
				table.insert(mesh_data, { Part = new_part, MeshType = child.MeshType, Scale = child.Scale, Offset = child.Offset, MeshId = child.MeshId, TextureId = child.TextureId, VertexColor = child.VertexColor })
			elseif child:IsA('PointLight') then
				table.insert(light_parts, { Part = new_part, LightType = 'PointLight' })
				table.insert(light_data, { Part = new_part, LightType = 'PointLight', Range = child.Range, Brightness = child.Brightness, Color = child.Color, Shadows = child.Shadows })
			elseif child:IsA('SpotLight') then
				table.insert(light_parts, { Part = new_part, LightType = 'SpotLight' })
				table.insert(light_data, { Part = new_part, LightType = 'SpotLight', Range = child.Range, Brightness = child.Brightness, Color = child.Color, Shadows = child.Shadows, Face = child.Face, Angle = child.Angle })
			elseif child:IsA('SurfaceLight') then
				table.insert(light_parts, { Part = new_part, LightType = 'SurfaceLight' })
				table.insert(light_data, { Part = new_part, LightType = 'SurfaceLight', Range = child.Range, Brightness = child.Brightness, Color = child.Color, Shadows = child.Shadows, Face = child.Face, Angle = child.Angle })
			elseif child:IsA('Smoke') then
				table.insert(decoration_parts, { Part = new_part, DecorationType = 'Smoke' })
				table.insert(decoration_data, { Part = new_part, DecorationType = 'Smoke', Color = child.Color, Opacity = child.Opacity, RiseVelocity = child.RiseVelocity, Size = child.Size })
			elseif child:IsA('Fire') then
				table.insert(decoration_parts, { Part = new_part, DecorationType = 'Fire' })
				table.insert(decoration_data, { Part = new_part, DecorationType = 'Fire', Color = child.Color, Heat = child.Heat, Size = child.Size, SecondaryColor = child.SecondaryColor })
			elseif child:IsA('Sparkles') then
				table.insert(decoration_parts, { Part = new_part, DecorationType = 'Sparkles' })
				table.insert(decoration_data, { Part = new_part, DecorationType = 'Sparkles', SparkleColor = child.SparkleColor })
			elseif child:IsA('Decal') then
				table.insert(texture_parts, { Part = new_part, TextureType = 'Decal', Face = child.Face })
				table.insert(texture_data, { Part = new_part, TextureType = 'Decal', Face = child.Face, Texture = child.Texture, Transparency = child.Transparency })
			elseif child:IsA('Texture') then
				table.insert(texture_parts, { Part = new_part, TextureType = 'Texture', Face = child.Face })
				table.insert(texture_data, { Part = new_part, TextureType = 'Texture', Face = child.Face, Texture = child.Texture, Transparency = child.Transparency, StudsPerTileU = child.StudsPerTileU, StudsPerTileV = child.StudsPerTileV })
			end
		end
	end

	if #mesh_parts > 0 then
		batch_sync('CreateMeshes', mesh_parts)
		batch_sync('SyncMesh', mesh_data)
	end

	if #light_parts > 0 then
		batch_sync('CreateLights', light_parts)
		batch_sync('SyncLighting', light_data)
	end

	if #decoration_parts > 0 then
		batch_sync('CreateDecorations', decoration_parts)
		batch_sync('SyncDecorate', decoration_data)
	end

	if #texture_parts > 0 then
		batch_sync('CreateTextures', texture_parts)
		batch_sync('SyncTexture', texture_data)
	end

	notify('f3xbuild', 'creating welds...', 1)

	local weld_count = 0
	local weld_data = {}
	local processed_pairs = {}

	for source, new_part in part_map do
		for _, child in source:GetChildren() do
			local source_part0, source_part1
			if child:IsA('Weld') or child:IsA('ManualWeld') or child:IsA('ManualGlue') or child:IsA('Motor') or child:IsA('Motor6D') or child:IsA('WeldConstraint') then
				source_part0 = child.Part0
				source_part1 = child.Part1
			end
			if source_part0 and source_part1 then
				local new_part0 = part_map[source_part0]
				local new_part1 = part_map[source_part1]
				if new_part0 and new_part1 and new_part0 ~= new_part1 then
					local key = tostring(new_part0) .. '_' .. tostring(new_part1)
					local key_reverse = tostring(new_part1) .. '_' .. tostring(new_part0)
					if not processed_pairs[key] and not processed_pairs[key_reverse] then
						processed_pairs[key] = true
						table.insert(weld_data, { Part0 = new_part0, Part1 = new_part1 })
					end
				end
			end
		end
	end

	for _, item in source_model:GetDescendants() do
		if item:IsA('WeldConstraint') then
			local new_part0 = part_map[item.Part0]
			local new_part1 = part_map[item.Part1]
			if new_part0 and new_part1 and new_part0 ~= new_part1 then
				local key = tostring(new_part0) .. '_' .. tostring(new_part1)
				local key_reverse = tostring(new_part1) .. '_' .. tostring(new_part0)
				if not processed_pairs[key] and not processed_pairs[key_reverse] then
					processed_pairs[key] = true
					table.insert(weld_data, { Part0 = new_part0, Part1 = new_part1 })
				end
			end
		end
	end

	local weld_groups = {}
	for _, data in weld_data do
		if not weld_groups[data.Part0] then
			weld_groups[data.Part0] = {}
		end
		table.insert(weld_groups[data.Part0], data.Part1)
	end

	local weld_targets = {}
	for target, _ in weld_groups do
		table.insert(weld_targets, target)
	end

	for i, target in weld_targets do
		local parts_list = weld_groups[target]
		if #parts_list > 0 then
			local welds = sync('CreateWelds', parts_list, target)
			if welds then
				weld_count = weld_count + #welds
			end
		end
		if i % batch_size == 0 then
			task.wait()
		end
	end

	if #created_parts > 0 then
		local group = sync('CreateGroup', 'Model', build_parent, created_parts)
		if group then
			sync('SetName', {group}, {source_model.Name})
		end
	end

	batch_sync('SyncAnchor', anchor_changes)

	local elapsed = tick() - start_time
	notify('f3xbuild', `build complete: {#created_parts} parts, {weld_count} welds in {string.format('%.2f', elapsed)}s`, 4)
end)

cmd_library.add({'f3xkill', 'f3xk'}, 'kills a player by resizing their parts using f3x', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('f3xkill', 'player required', 2)
	end

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xkill', 'f3x tool not found', 2)
	end

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local head = target_char:FindFirstChild('Head')
			local hum = target_char:FindFirstChildOfClass('Humanoid')
			if head and hum then
				sync('SyncResize', {{ Part = head, Size = Vector3.new(0, 0, 0), CFrame = head.CFrame }})
			end
		end
	end

	notify('f3xkill', `killed {table.concat(targets, ', ')}`, 1)
end)

cmd_library.add({'f3xfire'}, 'sets player on fire using f3x', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('f3xfire', 'player required', 2)
	end

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xfire', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local useless_slop_garbage = {}
			for _, part in target_char:GetDescendants() do
				if part:IsA('BasePart') then
					table.insert(useless_slop_garbage, part)
				end
			end

			local fire_parts = {}
			local fire_data = {}
			for _, part in useless_slop_garbage do
				table.insert(fire_parts, { Part = part, DecorationType = 'Fire' })
				table.insert(fire_data, { Part = part, DecorationType = 'Fire', Color = Color3.new(1, 0.5, 0), Heat = 25, Size = 10, SecondaryColor = Color3.new(1, 0, 0) })
			end

			sync('CreateDecorations', fire_parts)
			sync('SyncDecorate', fire_data)
			table.insert(affected_players, target.Name)
		end
	end

	if #affected_players > 0 then
		notify('f3xfire', `set {table.concat(affected_players, ', ')} on fire`, 1)
	end
end)

cmd_library.add({'f3xsmoke'}, 'adds smoke to player using f3x', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('f3xsmoke', 'player required', 2)
	end

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xsmoke', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local useless_slop_garbage = {}
			for _, part in target_char:GetDescendants() do
				if part:IsA('BasePart') then
					table.insert(useless_slop_garbage, part)
				end
			end

			local smoke_parts = {}
			local smoke_data = {}
			for _, part in useless_slop_garbage do
				table.insert(smoke_parts, { Part = part, DecorationType = 'Smoke' })
				table.insert(smoke_data, { Part = part, DecorationType = 'Smoke', Color = Color3.new(0.3, 0.3, 0.3), Opacity = 1, RiseVelocity = 10, Size = 10 })
			end

			sync('CreateDecorations', smoke_parts)
			sync('SyncDecorate', smoke_data)
			table.insert(affected_players, target.Name)
		end
	end

	if #affected_players > 0 then
		notify('f3xsmoke', `added smoke to {table.concat(affected_players, ', ')}`, 1)
	end
end)

cmd_library.add({'f3xsparkles', 'f3xsparkle', 'sparkles', 'sparkle'}, 'adds sparkles to player using f3x', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('f3xsparkles', 'player required', 2)
	end

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xsparkles', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local parts = {}
			for _, part in target_char:GetDescendants() do
				if part:IsA('BasePart') then
					table.insert(parts, part)
				end
			end

			local sparkle_parts = {}
			local sparkle_data = {}
			for _, part in parts do
				table.insert(sparkle_parts, { Part = part, DecorationType = 'Sparkles' })
				table.insert(sparkle_data, { Part = part, DecorationType = 'Sparkles', SparkleColor = Color3.new(1, 1, 0) })
			end

			sync('CreateDecorations', sparkle_parts)
			sync('SyncDecorate', sparkle_data)
			table.insert(affected_players, target.Name)
		end
	end

	if #affected_players > 0 then
		notify('f3xsparkles', `added sparkles to {table.concat(affected_players, ', ')}`, 1)
	end
end)

cmd_library.add({'f3xspam'}, 'spams effects on player using f3x', {
	{'player', 'player'},
	{'amount', 'number'}
}, function(vstorage, targets, amount)
	if not targets or #targets == 0 then
		return notify('f3xspam', 'player required', 2)
	end

	amount = amount or 10

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xspam', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local parts = {}
			for _, part in target_char:GetDescendants() do
				if part:IsA('BasePart') then
					table.insert(parts, part)
				end
			end

			for i = 1, amount do
				local fire_parts = {}
				local fire_data = {}
				local smoke_parts = {}
				local smoke_data = {}
				local sparkle_parts = {}
				local sparkle_data = {}

				for _, part in parts do
					table.insert(fire_parts, { Part = part, DecorationType = 'Fire' })
					table.insert(fire_data, { Part = part, DecorationType = 'Fire', Color = Color3.new(math.random(), math.random(), math.random()), Heat = math.random(10, 50), Size = math.random(5, 20), SecondaryColor = Color3.new(math.random(), math.random(), math.random()) })
					table.insert(smoke_parts, { Part = part, DecorationType = 'Smoke' })
					table.insert(smoke_data, { Part = part, DecorationType = 'Smoke', Color = Color3.new(math.random(), math.random(), math.random()), Opacity = 1, RiseVelocity = math.random(5, 25), Size = math.random(5, 20) })
					table.insert(sparkle_parts, { Part = part, DecorationType = 'Sparkles' })
					table.insert(sparkle_data, { Part = part, DecorationType = 'Sparkles', SparkleColor = Color3.new(math.random(), math.random(), math.random()) })
				end

				sync('CreateDecorations', fire_parts)
				sync('SyncDecorate', fire_data)
				sync('CreateDecorations', smoke_parts)
				sync('SyncDecorate', smoke_data)
				sync('CreateDecorations', sparkle_parts)
				sync('SyncDecorate', sparkle_data)
				task.wait()
			end

			table.insert(affected_players, target.Name)
		end
	end

	if #affected_players > 0 then
		notify('f3xspam', `spammed effects on {table.concat(affected_players, ', ')} {amount} times`, 1)
	end
end)

cmd_library.add({'f3xtransparent', 'f3xinvis'}, 'makes player transparent using f3x', {
	{'player', 'player'},
	{'transparency', 'number'}
}, function(vstorage, targets, transparency)
	if not targets or #targets == 0 then
		return notify('f3xtransparent', 'player required', 2)
	end

	transparency = transparency or 1

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xtransparent', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local material_changes = {}
			for _, part in target_char:GetDescendants() do
				if part:IsA('BasePart') then
					table.insert(material_changes, { Part = part, Material = part.Material, Transparency = transparency, Reflectance = part.Reflectance })
				end
			end

			sync('SyncMaterial', material_changes)
			table.insert(affected_players, target.Name)
		end
	end

	if #affected_players > 0 then
		notify('f3xtransparent', `made {table.concat(affected_players, ', ')} transparent ({transparency})`, 1)
	end
end)

cmd_library.add({'f3xbreak', 'break'}, 'breaks a player using f3x', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('f3xsky', 'player required', 2)
	end

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xsky', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local torso = target_char:FindFirstChild('Torso') or target_char:FindFirstChild('LowerTorso')
			if torso then
				local new_cf = torso.CFrame + Vector3.new(0, 100, 0)
				sync('SyncResize', {{ Part = torso, Size = torso.Size, CFrame = new_cf }})
				table.insert(affected_players, target.Name)
			end
		end
	end

	if #affected_players > 0 then
		notify('f3xsky', `broke {table.concat(affected_players, ', ')}`, 1)
	end
end)

cmd_library.add({'f3xv8', 'v8'}, 'derender everything using f3x', {
	{'amount', 'number'}
}, function(vstorage, amount)
	amount = amount or 10

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xv8', 'f3x tool not found', 2)
	end

	local character = stuff.owner.Character
	if not character then
		return notify('f3xv8', 'character not found', 2)
	end

	local hrp = character:FindFirstChild('HumanoidRootPart')
	if not hrp then
		return notify('f3xv8', 'root part not found', 2)
	end

	local start_pos = hrp.Position
	local spacing = 15
	local task_batch_size = 50
	local batch_size = 100

	local positions = {}
	for x = 0, amount - 1 do
		for z = 0, amount - 1 do
			table.insert(positions, start_pos + Vector3.new(x * spacing, 0, z * spacing))
		end
	end

	local total_parts = #positions
	notify('f3xv8', `creating {total_parts} v8 meshes...`, 1)

	local created_parts = {}
	local create_tasks = {}

	for _, pos in positions do
		table.insert(create_tasks, function()
			local part = sync('CreatePart', 'Normal', CFrame.new(pos), workspace)
			if part then
				table.insert(created_parts, part)
			end
		end)
	end

	local function parallel_run(tasks) -- "parallel"
		local total = #tasks
		if total == 0 then return end
		for i = 1, total, task_batch_size do
			local batch_end = math.min(i + task_batch_size - 1, total)
			local batch_completed = 0
			local batch_count = batch_end - i + 1
			for j = i, batch_end do
				task.spawn(function()
					pcall(tasks[j])
					batch_completed = batch_completed + 1
				end)
			end
			while batch_completed < batch_count do task.wait() end
		end
	end

	local function batch_sync(action, changes)
		local total = #changes
		for i = 1, total, batch_size do
			local batch = {}
			for j = i, math.min(i + batch_size - 1, total) do
				table.insert(batch, changes[j])
			end
			sync(action, batch)
		end
	end

	parallel_run(create_tasks)

	if #created_parts == 0 then
		return notify('f3xv8', 'no parts created', 2)
	end

	local anchor_changes = {}
	local collision_changes = {}
	local material_changes = {}
	local mesh_parts = {}
	local mesh_data = {}

	for _, part in created_parts do
		table.insert(anchor_changes, { Part = part, Anchored = true })
		table.insert(collision_changes, { Part = part, CanCollide = false })
		table.insert(material_changes, { Part = part, Material = Enum.Material.SmoothPlastic, Transparency = 1, Reflectance = 0 })
		table.insert(mesh_parts, { Part = part })
		table.insert(mesh_data, { Part = part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.one, Offset = Vector3.new(0/0, 0/0, 0/0), MeshId = 'rbxassetid://15143821581', TextureId = '', VertexColor = Vector3.one })
	end

	batch_sync('SyncAnchor', anchor_changes)
	batch_sync('SyncCollision', collision_changes)
	batch_sync('SyncMaterial', material_changes)
	batch_sync('CreateMeshes', mesh_parts)
	batch_sync('SyncMesh', mesh_data)

	notify('f3xv8', `created {#created_parts} v8 meshes`, 1)
end)

cmd_library.add({'f3xclear', 'clear'}, 'deletes everything in workspace using f3x', {}, function(vstorage)
	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xclear', 'f3x tool not found', 2)
	end

	local useless_slop_garbage = {}
	for _, part in workspace:GetDescendants() do
		if part:IsA('BasePart') and not part:IsDescendantOf(stuff.owner.Character or {}) then
			table.insert(useless_slop_garbage, part)
		end
	end

	if #useless_slop_garbage == 0 then
		return notify('f3xclear', 'no parts found', 2)
	end

	local batch_size = 100
	local removed = 0

	for i = 1, #useless_slop_garbage, batch_size do
		local batch = {}
		for j = i, math.min(i + batch_size - 1, #useless_slop_garbage) do
			table.insert(batch, useless_slop_garbage[j])
		end
		sync('Remove', batch)
		removed = removed + #batch
		task.wait()
	end

	notify('f3xclear', `deleted {removed} parts`, 1)
end)

cmd_library.add({'f3xnuke', 'nuke'}, 'kaboom? yes rico kaboom', {
	{'player', 'player'},
	{'size', 'number'},
	{'kill_radius', 'number'}
}, function(vstorage, targets, nuke_size, nuke_kill_radius)
	if not targets or #targets == 0 then
		targets = {stuff.owner}
	end

	nuke_size = nuke_size or 30
	nuke_kill_radius = nuke_kill_radius or nuke_size * 3

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xnuke', 'f3x tool not found', 2)
	end

	for _, target in targets do
		local target_char = target.Character
		if not target_char then
			return notify('f3xnuke', 'target has no character', 2)
		end

		local hrp = target_char:FindFirstChild('HumanoidRootPart')
		if not hrp then
			return notify('f3xnuke', 'target has no root part', 2)
		end

		local nuke_position = hrp.Position

		local cloud_mesh_id = 'rbxassetid://1095708'
		local color_texture_id = 'rbxassetid://1361097'
		local ring_mesh_id = 'rbxassetid://3270017'
		local sphere_mesh_id = 'rbxassetid://1185246'

		local cloud_parts = {}
		local shockwave_parts = {}
		local killed_cache = {}
		local corroded_cache = {}
		local task_batch_size = 50
		local batch_size = 100

		local function parallel_run(tasks) -- "parallel"
			local total = #tasks
			if total == 0 then return end
			for i = 1, total, task_batch_size do
				local batch_end = math.min(i + task_batch_size - 1, total)
				local batch_completed = 0
				local batch_count = batch_end - i + 1
				for j = i, batch_end do
					task.spawn(function()
						pcall(tasks[j])
						batch_completed = batch_completed + 1
					end)
				end
				while batch_completed < batch_count do task.wait() end
			end
		end

		local function batch_sync(action, changes)
			local total = #changes
			for i = 1, total, batch_size do
				local batch = {}
				for j = i, math.min(i + batch_size - 1, total) do
					table.insert(batch, changes[j])
				end
				sync(action, batch)
			end
		end

		local function murder(position, radius)
			for _, player in services.players:GetPlayers() do
				if player ~= stuff.owner and not killed_cache[player] and player.Character then
					local player_head = player.Character:FindFirstChild('Head')
					local player_hum = player.Character:FindFirstChildOfClass('Humanoid')
					if player_head and player_hum then
						local distance = (player_head.Position - position).Magnitude
						if distance <= radius then
							sync('SyncResize', {{ Part = player_head, Size = Vector3.zero, CFrame = player_head.CFrame }})
							task.defer(function()
								if player_hum.Health < 1 then
									killed_cache[player] = true
								end
							end)
						end
					end
				end
			end
		end

		local function murder2(position, radius)
			local useless_slop_garbage = {}
			local useless_slop_garbage2 = {}

			for _, obj in workspace:GetDescendants() do
				if obj:IsA('BasePart') and not corroded_cache[obj] then
					local success, distance = pcall(function()
						return (obj.Position - position).Magnitude
					end)
					if success and distance <= radius then
						table.insert(useless_slop_garbage, obj)
						corroded_cache[obj] = true
					end
				end
			end

			for _, part in useless_slop_garbage do
				for _, child in part:GetChildren() do
					if child:IsA('Weld') then
						table.insert(useless_slop_garbage2, child)
					end
				end
			end

			if #useless_slop_garbage2 > 0 then
				for i = 1, #useless_slop_garbage2, batch_size do
					local batch = {}
					for j = i, math.min(i + batch_size - 1, #useless_slop_garbage2) do
						table.insert(batch, useless_slop_garbage2[j])
					end
					pcall(function()
						sync('RemoveWelds', batch)
					end)
				end
			end

			if #useless_slop_garbage > 0 then
				local material_changes = {}
				for _, part in useless_slop_garbage do
					table.insert(material_changes, { Part = part, Material = Enum.Material.CorrodedMetal, Transparency = part.Transparency, Reflectance = 0 })
				end
				for i = 1, #material_changes, batch_size do
					local batch = {}
					for j = i, math.min(i + batch_size - 1, #material_changes) do
						table.insert(batch, material_changes[j])
					end
					pcall(function()
						sync('SyncMaterial', batch)
					end)
				end
			end
		end

		local part_positions = {
			{ pos = nuke_position, name = 'base' },
			{ pos = nuke_position + Vector3.new(0, 0.1, 0), name = 'pole_base' },
			{ pos = nuke_position + Vector3.new(0, 0.75, 0), name = 'cloud_1' },
			{ pos = nuke_position + Vector3.new(0, 1.25, 0), name = 'cloud_2' },
			{ pos = nuke_position + Vector3.new(0, 1.7, 0), name = 'cloud_3' },
			{ pos = nuke_position + Vector3.new(0, 1.3, 0), name = 'pole_ring' },
			{ pos = nuke_position + Vector3.new(0, 2.3, 0), name = 'mushroom_cloud' },
			{ pos = nuke_position + Vector3.new(0, 2.7, 0), name = 'top_cloud' },
			{ pos = nuke_position, name = 'big_ring' },
			{ pos = nuke_position, name = 'small_ring' },
			{ pos = nuke_position, name = 'inner_sphere' },
			{ pos = nuke_position, name = 'outer_sphere' },
		}

		local created_parts = {}
		local create_tasks = {}

		for _, data in part_positions do
			table.insert(create_tasks, function()
				local part = sync('CreatePart', 'Normal', CFrame.new(data.pos), workspace)
				if part then
					created_parts[data.name] = part
					sync('SyncAnchor', {{ Part = part, Anchored = true }})
					sync('SyncCollision', {{ Part = part, CanCollide = false }})
				end
			end)
		end

		parallel_run(create_tasks)

		local base_part = created_parts['base']
		local pole_base_part = created_parts['pole_base']
		local cloud_1_part = created_parts['cloud_1']
		local cloud_2_part = created_parts['cloud_2']
		local cloud_3_part = created_parts['cloud_3']
		local pole_ring_part = created_parts['pole_ring']
		local mushroom_cloud_part = created_parts['mushroom_cloud']
		local top_cloud_part = created_parts['top_cloud']
		local big_ring_part = created_parts['big_ring']
		local small_ring_part = created_parts['small_ring']
		local inner_sphere_part = created_parts['inner_sphere']
		local outer_sphere_part = created_parts['outer_sphere']

		if base_part then table.insert(cloud_parts, base_part) end
		if pole_base_part then table.insert(cloud_parts, pole_base_part) end
		if cloud_1_part then table.insert(cloud_parts, cloud_1_part) end
		if cloud_2_part then table.insert(cloud_parts, cloud_2_part) end
		if cloud_3_part then table.insert(cloud_parts, cloud_3_part) end
		if pole_ring_part then table.insert(cloud_parts, pole_ring_part) end
		if mushroom_cloud_part then table.insert(cloud_parts, mushroom_cloud_part) end
		if top_cloud_part then table.insert(cloud_parts, top_cloud_part) end

		if big_ring_part then table.insert(shockwave_parts, big_ring_part) end
		if small_ring_part then table.insert(shockwave_parts, small_ring_part) end
		if inner_sphere_part then table.insert(shockwave_parts, inner_sphere_part) end
		if outer_sphere_part then table.insert(shockwave_parts, outer_sphere_part) end

		local all_mesh_parts = {}
		for _, part in cloud_parts do
			table.insert(all_mesh_parts, { Part = part })
		end
		for _, part in shockwave_parts do
			table.insert(all_mesh_parts, { Part = part })
		end
		sync('CreateMeshes', all_mesh_parts)

		local initial_mesh_data = {}
		if base_part then table.insert(initial_mesh_data, { Part = base_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(2.5, 1, 4.5), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end
		if pole_base_part then table.insert(initial_mesh_data, { Part = pole_base_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(1.25, 2, 2.5), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end
		if cloud_1_part then table.insert(initial_mesh_data, { Part = cloud_1_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.5, 3, 1), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end
		if cloud_2_part then table.insert(initial_mesh_data, { Part = cloud_2_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.5, 1.5, 1), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end
		if cloud_3_part then table.insert(initial_mesh_data, { Part = cloud_3_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.5, 1.5, 1), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end
		if pole_ring_part then 
			table.insert(initial_mesh_data, { Part = pole_ring_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(1.2, 1.2, 1.2), Offset = Vector3.new(0, 0, 0), MeshId = ring_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) })
			sync('SyncMaterial', {{ Part = pole_ring_part, Material = Enum.Material.SmoothPlastic, Transparency = 0.2, Reflectance = 0 }})
			sync('SyncColor', {{ Part = pole_ring_part, Color = Color3.fromRGB(85, 85, 85) }})
			sync('SyncResize', {{ Part = pole_ring_part, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(nuke_position + Vector3.new(0, 1.3, 0)) * CFrame.Angles(math.rad(90), 0, 0) }})
		end
		if mushroom_cloud_part then table.insert(initial_mesh_data, { Part = mushroom_cloud_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(2.5, 1.75, 3.5), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end
		if top_cloud_part then table.insert(initial_mesh_data, { Part = top_cloud_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.75, 1.5, 1.5), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) }) end

		if big_ring_part then
			table.insert(initial_mesh_data, { Part = big_ring_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(5, 5, 1), Offset = Vector3.new(0, 0, 0), MeshId = ring_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) })
			sync('SyncResize', {{ Part = big_ring_part, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(nuke_position) * CFrame.Angles(math.rad(90), 0, 0) }})
		end
		if small_ring_part then
			table.insert(initial_mesh_data, { Part = small_ring_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(4.6, 4.6, 1.5), Offset = Vector3.new(0, 0, 0), MeshId = ring_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) })
			sync('SyncColor', {{ Part = small_ring_part, Color = Color3.fromRGB(85, 85, 85) }})
			sync('SyncResize', {{ Part = small_ring_part, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(nuke_position) * CFrame.Angles(math.rad(90), 0, 0) }})
		end
		if inner_sphere_part then
			table.insert(initial_mesh_data, { Part = inner_sphere_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(-6.5, -6.5, -6.5), Offset = Vector3.new(0, 0, 0), MeshId = sphere_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) })
			sync('SyncColor', {{ Part = inner_sphere_part, Color = Color3.fromRGB(255, 165, 0) }})
			sync('SyncMaterial', {{ Part = inner_sphere_part, Material = Enum.Material.SmoothPlastic, Transparency = 0.5, Reflectance = 0 }})
		end
		if outer_sphere_part then
			table.insert(initial_mesh_data, { Part = outer_sphere_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(6.5, 6.5, 6.5), Offset = Vector3.new(0, 0, 0), MeshId = sphere_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) })
			sync('SyncColor', {{ Part = outer_sphere_part, Color = Color3.fromRGB(255, 165, 0) }})
			sync('SyncMaterial', {{ Part = outer_sphere_part, Material = Enum.Material.SmoothPlastic, Transparency = 0.5, Reflectance = 0 }})
		end

		sync('SyncMesh', initial_mesh_data)

		local done1, done2, done3 = false, false, false

		task.spawn(function()
			for resize_factor = nuke_size / 2.5, nuke_size * 3, 2 do
				local mesh_updates = {}
				if big_ring_part then table.insert(mesh_updates, { Part = big_ring_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(5 * resize_factor, 5 * resize_factor, 1 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = ring_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) }) end
				if small_ring_part then table.insert(mesh_updates, { Part = small_ring_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(4.6 * resize_factor, 4.6 * resize_factor, 1.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = ring_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) }) end
				if inner_sphere_part then table.insert(mesh_updates, { Part = inner_sphere_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(-6.5 * resize_factor, -6.5 * resize_factor, -6.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = sphere_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) }) end
				if outer_sphere_part then table.insert(mesh_updates, { Part = outer_sphere_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(6.5 * resize_factor, 6.5 * resize_factor, 6.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = sphere_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) }) end
				if #mesh_updates > 0 then sync('SyncMesh', mesh_updates) end

				local current_radius = 3 * resize_factor
				if current_radius <= nuke_kill_radius then
					murder(nuke_position, current_radius)
					murder2(nuke_position, current_radius)
				end
				task.wait()
			end

			for fade_value = 0, 1, 0.05 do
				local material_changes = {}
				for _, v in shockwave_parts do
					table.insert(material_changes, { Part = v, Material = Enum.Material.SmoothPlastic, Transparency = fade_value, Reflectance = 0 })
				end
				if #material_changes > 0 then sync('SyncMaterial', material_changes) end
				task.wait()
			end

			if #shockwave_parts > 0 then sync('Remove', shockwave_parts) end
			done1 = true
		end)

		task.spawn(function()
			for resize_factor = nuke_size / 5, nuke_size, 1 do
				local mesh_updates = {}
				local move_updates = {}

				if base_part then 
					table.insert(mesh_updates, { Part = base_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(2.5 * resize_factor, 1 * resize_factor, 4.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = base_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 0.05 * resize_factor, 0)) })
				end
				if top_cloud_part then 
					table.insert(mesh_updates, { Part = top_cloud_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.75 * resize_factor, 1.5 * resize_factor, 1.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = top_cloud_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 2.7 * resize_factor, 0)) })
				end
				if mushroom_cloud_part then 
					table.insert(mesh_updates, { Part = mushroom_cloud_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(2.5 * resize_factor, 1.75 * resize_factor, 3.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = mushroom_cloud_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 2.3 * resize_factor, 0)) })
				end
				if cloud_1_part then 
					table.insert(mesh_updates, { Part = cloud_1_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.5 * resize_factor, 3 * resize_factor, 1 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = cloud_1_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 0.75 * resize_factor, 0)) })
				end
				if cloud_2_part then 
					table.insert(mesh_updates, { Part = cloud_2_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.5 * resize_factor, 1.5 * resize_factor, 1 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = cloud_2_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 1.25 * resize_factor, 0)) })
				end
				if cloud_3_part then 
					table.insert(mesh_updates, { Part = cloud_3_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(0.5 * resize_factor, 1.5 * resize_factor, 1 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = cloud_3_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 1.7 * resize_factor, 0)) })
				end
				if pole_base_part then 
					table.insert(mesh_updates, { Part = pole_base_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(1 * resize_factor, 2 * resize_factor, 2.5 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = cloud_mesh_id, TextureId = color_texture_id, VertexColor = Vector3.new(0.9, 0.6, 0) })
					table.insert(move_updates, { Part = pole_base_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 0.1 * resize_factor, 0)) })
				end
				if pole_ring_part then 
					table.insert(mesh_updates, { Part = pole_ring_part, MeshType = Enum.MeshType.FileMesh, Scale = Vector3.new(1.2 * resize_factor, 1.2 * resize_factor, 1.2 * resize_factor), Offset = Vector3.new(0, 0, 0), MeshId = ring_mesh_id, TextureId = '', VertexColor = Vector3.new(1, 1, 1) })
					table.insert(move_updates, { Part = pole_ring_part, CFrame = CFrame.new(nuke_position + Vector3.new(0, 1.3 * resize_factor, 0)) * CFrame.Angles(math.rad(90), 0, 0) })
				end

				if #mesh_updates > 0 then sync('SyncMesh', mesh_updates) end
				if #move_updates > 0 then sync('SyncMove', move_updates) end
				task.wait()
			end
			done2 = true
		end)

		task.spawn(function()
			task.wait(2)

			local current_scales = {}
			if base_part then current_scales[base_part] = Vector3.new(2.5 * nuke_size, 1 * nuke_size, 4.5 * nuke_size) end
			if top_cloud_part then current_scales[top_cloud_part] = Vector3.new(0.75 * nuke_size, 1.5 * nuke_size, 1.5 * nuke_size) end
			if mushroom_cloud_part then current_scales[mushroom_cloud_part] = Vector3.new(2.5 * nuke_size, 1.75 * nuke_size, 3.5 * nuke_size) end
			if cloud_1_part then current_scales[cloud_1_part] = Vector3.new(0.5 * nuke_size, 3 * nuke_size, 1 * nuke_size) end
			if cloud_2_part then current_scales[cloud_2_part] = Vector3.new(0.5 * nuke_size, 1.5 * nuke_size, 1 * nuke_size) end
			if cloud_3_part then current_scales[cloud_3_part] = Vector3.new(0.5 * nuke_size, 1.5 * nuke_size, 1 * nuke_size) end
			if pole_base_part then current_scales[pole_base_part] = Vector3.new(1 * nuke_size, 2 * nuke_size, 2.5 * nuke_size) end
			if pole_ring_part then current_scales[pole_ring_part] = Vector3.new(1.2 * nuke_size, 1.2 * nuke_size, 1.2 * nuke_size) end

			for yellow_value = 0.6, 0, -0.025 do
				local mesh_updates = {}
				for _, part in cloud_parts do
					local mesh_id = (part == pole_ring_part) and ring_mesh_id or cloud_mesh_id
					local texture_id = (part == pole_ring_part) and '' or color_texture_id
					local scale = current_scales[part] or Vector3.new(1, 1, 1)
					table.insert(mesh_updates, { Part = part, MeshType = Enum.MeshType.FileMesh, Scale = scale, Offset = Vector3.new(0, 0, 0), MeshId = mesh_id, TextureId = texture_id, VertexColor = Vector3.new(0.9, yellow_value, 0) })
				end
				if #mesh_updates > 0 then sync('SyncMesh', mesh_updates) end
				task.wait()
			end

			for red_value = 0.9, 0.5, -0.05 do
				local mesh_updates = {}
				for _, part in cloud_parts do
					local mesh_id = (part == pole_ring_part) and ring_mesh_id or cloud_mesh_id
					local texture_id = (part == pole_ring_part) and '' or color_texture_id
					local scale = current_scales[part] or Vector3.new(1, 1, 1)
					table.insert(mesh_updates, { Part = part, MeshType = Enum.MeshType.FileMesh, Scale = scale, Offset = Vector3.new(0, 0, 0), MeshId = mesh_id, TextureId = texture_id, VertexColor = Vector3.new(red_value, 0, 0) })
				end
				if #mesh_updates > 0 then sync('SyncMesh', mesh_updates) end
				task.wait()
			end

			for blend_value = 0, 0.5, 0.025 do
				local mesh_updates = {}
				local material_updates = {}
				for _, part in cloud_parts do
					local mesh_id = (part == pole_ring_part) and ring_mesh_id or cloud_mesh_id
					local texture_id = (part == pole_ring_part) and '' or color_texture_id
					local scale = current_scales[part]
					if scale then
						scale = scale + Vector3.new(0.1, 0.1, 0.1)
						current_scales[part] = scale
					else
						scale = Vector3.new(1, 1, 1)
					end
					table.insert(mesh_updates, { Part = part, MeshType = Enum.MeshType.FileMesh, Scale = scale, Offset = Vector3.new(0, 0, 0), MeshId = mesh_id, TextureId = texture_id, VertexColor = Vector3.new(0.5, blend_value, blend_value) })
					table.insert(material_updates, { Part = part, Material = Enum.Material.SmoothPlastic, Transparency = blend_value * 2, Reflectance = 0 })
				end
				if #mesh_updates > 0 then sync('SyncMesh', mesh_updates) end
				if #material_updates > 0 then sync('SyncMaterial', material_updates) end
				task.wait()
			end

			done3 = true

			while not (done1 and done2 and done3) do task.wait() end

			if #cloud_parts > 0 then sync('Remove', cloud_parts) end
		end)

		notify('f3xnuke', `nuked {target.Name} (kill radius: {nuke_kill_radius})`, 1)
	end
end)

cmd_library.add({'f3xblackhole', 'f3xbh'}, 'creates a black hole using f3x', {
	{'size', 'number'},
	{'debug', 'boolean'},
	{'pull_strength', 'number'}
}, function(vs, size, debug, pull_strength)
	local tool, ep = find_f3x()
	stuff.server_endpoint = ep

	if not tool or not ep then
		return notify('f3xbh', 'f3x not found', 2)
	end

	local sqrt, clamp, min, max, sin, cos, floor, abs, atan2, pi = math.sqrt, math.clamp, math.min, math.max, math.sin, math.cos, math.floor, math.abs, math.atan2, math.pi
	local sz = size or 12
	local pwr = (pull_strength and pull_strength * 1000) or 100000
	local max_sz = 2048

	local char = stuff.owner_char
	local root = char and char:FindFirstChild('HumanoidRootPart')

	if not root then
		return notify('f3xbh', 'char not found', 2)
	end

	local pos = root.Position + root.CFrame.LookVector * 30 + Vector3.new(0, 20, 0)

	local temps = {
		{ n = 'bh_core', m = 1, col = Color3.new(0, 0, 0), tr = 0, mat = Enum.Material.Neon },
		{ n = 'bh_inner', m = 1.2, col = Color3.new(0.02, 0, 0.05), tr = 0.1, mat = Enum.Material.Neon },
		{ n = 'bh_glow', m = 1.5, col = Color3.new(0.25, 0, 0.4), tr = 0.45, mat = Enum.Material.Neon },
		{ n = 'bh_outer', m = 2.5, col = Color3.new(0.3, 0.05, 0.5), tr = 0.8, mat = Enum.Material.Neon }
	}

	local bh_parts = {}
	local bh_set = {}
	local vels = {}
	local total_mass = 0
	local kills = 0

	local debug_part = nil

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.MaxParts = math.huge

	local function upd_filter()
		local list = {}
		local c = stuff.owner_char
		if c then list[#list + 1] = c end
		for _, p in bh_parts do
			if p and p.Parent then list[#list + 1] = p end
		end
		if debug_part and debug_part.Parent then
			list[#list + 1] = debug_part
		end
		params.FilterDescendantsInstances = list
	end

	local function mkpart(t, s)
		local ps = s * t.m
		local part = sync('CreatePart', 'Ball', CFrame.new(pos), workspace)
		if not part then return nil end
		sync('SyncResize', {{ Part = part, Size = Vector3.new(ps, ps, ps), CFrame = CFrame.new(pos) }})
		sync('SyncColor', {{ Part = part, Color = t.col }})
		sync('SyncMaterial', {{ Part = part, Material = t.mat, Transparency = t.tr, Reflectance = 0 }})
		sync('SyncAnchor', {{ Part = part, Anchored = true }})
		sync('SyncCollision', {{ Part = part, CanCollide = false }})
		return part
	end

	local function fix_bh(cs)
		for i, t in temps do
			local p = bh_parts[i]
			if not p or not p.Parent then
				if p then bh_set[p] = nil end
				local np = mkpart(t, cs)
				if np then
					bh_parts[i] = np
					bh_set[np] = true
				end
			else
				local needs_fix = not p.Anchored or p.CanCollide or p.Color ~= t.col or p.Material ~= t.mat
				if needs_fix then
					pcall(sync, 'SyncAnchor', {{ Part = p, Anchored = true }})
					pcall(sync, 'SyncCollision', {{ Part = p, CanCollide = false }})
					pcall(sync, 'SyncColor', {{ Part = p, Color = t.col }})
					pcall(sync, 'SyncMaterial', {{ Part = p, Material = t.mat, Transparency = t.tr, Reflectance = 0 }})
				end
			end
		end
	end

	for i, t in temps do
		local p = mkpart(t, sz)
		if p then
			bh_parts[i] = p
			bh_set[p] = true
		end
	end

	if debug then
		local range = sz * 35 + 400
		debug_part = Instance.new('Part')
		debug_part.Shape = Enum.PartType.Ball
		debug_part.Size = Vector3.one * (range*2)
		debug_part.CFrame = CFrame.new(pos)
		debug_part.Color = Color3.new(1, 0, 0)
		debug_part.Material = Enum.Material.ForceField
		debug_part.Transparency = .8
		debug_part.Anchored = true
		debug_part.CanCollide = false
		debug_part.Parent = workspace
	end

	upd_filter()

	if not bh_parts[1] then
		return notify('f3xbh', 'failed', 2)
	end

	vs.active = true
	vs.parts = bh_parts
	vs.set = bh_set
	vs.pos = pos
	vs.debug_part = debug_part

	task.spawn(function()
		local last = os.clock()
		local refit_t, clean_t, filter_t, pulse_t, grow_t = 0, 0, 0, 0, 0

		while vs.active do
			local now = os.clock()
			local dt = clamp(now - last, 0.001, 0.1)
			last = now

			if not stuff.server_endpoint or not stuff.server_endpoint.Parent then
				local t, e = find_f3x()
				if t and e then stuff.server_endpoint = e end
				task.wait()
				continue
			end

			clean_t = clean_t + dt
			if clean_t > 2 then
				clean_t = 0
				for o in vels do
					if not o or not o.Parent then vels[o] = nil end
				end
			end

			filter_t = filter_t + dt
			if filter_t > 1 then
				filter_t = 0
				upd_filter()
			end

			grow_t = grow_t + dt
			if grow_t > 0.5 then
				grow_t = 0
				sz = min(sz + sz * 0.002, max_sz)
			end

			pulse_t = pulse_t + dt * 3
			local cs = sz * (1 + sin(pulse_t) * 0.03)

			refit_t = refit_t + dt
			if refit_t > 0.5 then
				refit_t = 0
				task.spawn(fix_bh, cs)
			end

			local resize_data = {}
			for i, t in temps do
				local p = bh_parts[i]
				if p and p.Parent then
					local s = cs * t.m
					resize_data[#resize_data + 1] = { Part = p, Size = Vector3.new(s, s, s), CFrame = CFrame.new(pos) }
				end
			end
			if #resize_data > 0 then
				pcall(sync, 'SyncResize', resize_data)
			end

			local range = sz * 8 + 50
			local eh = sz * 0.65
			local eh_sq = eh * eh
			local spag_base = sz * 2
			local tidal_base = sz * 5
			local spiral_zone = sz * 25
			local orbit_zone = sz * 18
			local strength = pwr * (1 + sz * 0.01)

			if debug and debug_part and debug_part.Parent then
				debug_part.Size = Vector3.new(range * 2, range * 2, range * 2)
				debug_part.CFrame = CFrame.new(pos)
			end

			local mv, rs, rm = {}, {}, {}
			local fm = 0
			local curr_char = stuff.owner_char
			local anchor_batch = {}

			for _, obj in workspace:GetPartBoundsInRadius(pos, range, params) do
				if not obj.Parent then continue end
				if obj:IsA('Terrain') then continue end
				if bh_set[obj] then continue end
				if obj == debug_part then continue end
				if curr_char and obj:IsDescendantOf(curr_char) then continue end

				local op = obj.Position
				local dx = pos.X - op.X
				local dy = pos.Y - op.Y
				local dz = pos.Z - op.Z
				local dist_sq = dx * dx + dy * dy + dz * dz

				if dist_sq < 0.01 then continue end

				local obj_sz_mag = obj.Size.Magnitude
				if obj_sz_mag > sz * 10 and not vels[obj] then continue end

				local dist = sqrt(dist_sq)

				if dist <= eh then
					rm[#rm + 1] = obj
					local v = vels[obj]
					fm = fm + (v and v.om or obj.Mass)
					vels[obj] = nil
					continue
				end

				local v = vels[obj]
				if not v then
					v = { 
						x = 0, y = 0, z = 0, 
						spin = 0, t = 0, 
						os = obj.Size, om = obj.Mass, 
						a = false,
						ang = atan2(dz, dx),
						spiral_phase = 0,
						init_sm = obj_sz_mag,
						eaten_front = 0
					}
					vels[obj] = v
				end

				if not v.a then
					v.a = true
					anchor_batch[#anchor_batch + 1] = { Part = obj, Anchored = true }
				end

				v.t = v.t + dt

				local tf = clamp(v.t / 7, 0, 1)
				local decay = 1 + tf * tf * 6

				local inv_d = 1 / dist
				local dx_n, dy_n, dz_n = dx * inv_d, dy * inv_d, dz * inv_d

				local size_factor = v.init_sm / 10
				local tidal_zone = tidal_base + size_factor * 3
				local tidal_force = 0
				if dist < tidal_zone then
					local t = 1 - dist / tidal_zone
					tidal_force = t * t * t
				end

				local grav_mult = 1 + tidal_force * 5

				local sf = sz * sz
				local df = 1 / (dist * 0.4 + sz * 0.5)
				local pull = strength * sf * df * grav_mult * decay * 0.000008

				v.x = v.x + dx_n * pull * dt
				v.y = v.y + dy_n * pull * dt
				v.z = v.z + dz_n * pull * dt

				local orbit_str = clamp(1 - tf * 1.4, 0, 1)

				if dist < spiral_zone then
					local spiral_t = clamp((spiral_zone - dist) / spiral_zone, 0, 1)
					spiral_t = spiral_t * spiral_t

					local hd = sqrt(dx * dx + dz * dz)
					if hd > 0.1 then
						local ang_speed = sqrt(strength * sz * 0.00002 / (dist * 0.2 + 1)) * (1 + spiral_t * 3)
						v.ang = v.ang + ang_speed * dt
						v.spiral_phase = v.spiral_phase + dt

						local tx = -dz / hd
						local tz = dx / hd

						local spiral_str = spiral_t * sqrt(strength * sz * 0.00001) * 2
						v.x = v.x + tx * spiral_str * dt
						v.z = v.z + tz * spiral_str * dt

						local vert_osc = sin(v.spiral_phase * 4 + dist * 0.1) * spiral_t * 0.5
						v.y = v.y + vert_osc * dt
					end
				elseif dist < orbit_zone and orbit_str > 0.01 then
					local ot = clamp((orbit_zone - dist) / orbit_zone, 0, 1)
					local hd = sqrt(dx_n * dx_n + dz_n * dz_n)
					local tx, tz = -dz_n, dx_n
					if hd > 0.01 then
						tx, tz = -dz_n / hd, dx_n / hd
					end
					local ov = sqrt(strength * sz * 0.00001 / (dist * 0.3 + 1))
					local of = ov * ot * ot * orbit_str * 2
					v.x = v.x + tx * of * dt
					v.z = v.z + tz * of * dt
				end

				local bd = 0.002 + (1 - dist / range) * 0.01
				local td = tf * 0.015
				local drag = 1 - clamp(bd + td, 0, 0.06)
				v.x, v.y, v.z = v.x * drag, v.y * drag, v.z * drag

				local spd = sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
				local max_spd = dist * 3 + sz * 1.5
				if spd > max_spd then
					local sc = max_spd / spd
					v.x, v.y, v.z = v.x * sc, v.y * sc, v.z * sc
					spd = max_spd
				end

				local nx = op.X + v.x * dt
				local ny = op.Y + v.y * dt
				local nz = op.Z + v.z * dt

				local cdx = pos.X - nx
				local cdy = pos.Y - ny
				local cdz = pos.Z - nz
				local cd_sq = cdx * cdx + cdy * cdy + cdz * cdz

				if cd_sq < eh_sq then
					rm[#rm + 1] = obj
					fm = fm + v.om
					vels[obj] = nil
					continue
				end

				local cd = sqrt(cd_sq)

				local max_spin_dist = range * 0.4
				local spin_f = cd <= max_spin_dist and 1 or clamp((range - cd) / (range - max_spin_dist), 0, 1) ^ 2
				local spin_rate = spd * (0.01 + 0.24 * spin_f) * dt
				v.spin = v.spin + spin_rate

				local to_center = Vector3.new(cdx, cdy, cdz).Unit

				local spag_zone = spag_base + size_factor * 4
				local tidal_effect_zone = tidal_base + size_factor * 3

				if cd < spag_zone and cd > eh then
					local spag_t = clamp(1 - (cd - eh) / (spag_zone - eh), 0, 1)
					local os = v.os

					local dist_into_zone = spag_zone - cd
					local eat_rate = dist_into_zone / (spag_zone - eh) * dt * 0.5
					v.eaten_front = min(v.eaten_front + eat_rate, os.Z * 0.5 - 0.1)

					local front_half = os.Z * 0.5
					local back_half = os.Z * 0.5
					local front_remaining = max(front_half - v.eaten_front, 0.1)

					local stretch = 1 + spag_t * spag_t * 4
					local compress = max(1 - spag_t * spag_t * 0.5, 0.3)

					local new_z = (front_remaining + back_half) * stretch
					local ns = Vector3.new(
						max(os.X * compress, os.X * 0.3),
						max(os.Y * compress, os.Y * 0.3),
						max(new_z, 0.2)
					)

					local look = to_center
					local up = abs(look.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis
					local right = look:Cross(up).Unit
					up = right:Cross(look).Unit

					local offset = v.eaten_front * 0.5 * stretch
					local offset_pos = Vector3.new(nx, ny, nz) + to_center * offset

					rs[#rs + 1] = { Part = obj, Size = ns, CFrame = CFrame.fromMatrix(offset_pos, right, up, -look) * CFrame.Angles(0, 0, v.spin) }
				elseif cd < tidal_effect_zone then
					local tidal_t = clamp((tidal_effect_zone - cd) / (tidal_effect_zone - spag_zone), 0, 1)
					local os = v.os
					local stretch = 1 + tidal_t * tidal_t * 1.5
					local compress = max(1 - tidal_t * tidal_t * 0.2, 0.8)

					local ns = Vector3.new(
						max(os.X * compress, os.X * 0.5),
						max(os.Y * compress, os.Y * 0.5),
						os.Z * stretch
					)

					local look = to_center
					local up = abs(look.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis
					local right = look:Cross(up).Unit
					up = right:Cross(look).Unit

					rs[#rs + 1] = { Part = obj, Size = ns, CFrame = CFrame.fromMatrix(Vector3.new(nx, ny, nz), right, up, -look) * CFrame.Angles(0, 0, v.spin) }
				else
					local axis = spd > 0.1 and Vector3.new(v.x, v.y, v.z).Unit or Vector3.yAxis
					local ncf = CFrame.new(nx, ny, nz) * CFrame.fromAxisAngle(axis, v.spin)
					mv[#mv + 1] = { Part = obj, CFrame = ncf }
				end
			end

			if #anchor_batch > 0 then
				pcall(sync, 'SyncAnchor', anchor_batch)
			end

			if fm > 0 then
				sz = min(sz + (fm ^ 0.35) * 0.003, max_sz)
				total_mass = total_mass + fm
			end

			kills = kills + #rm

			if #mv > 0 then pcall(sync, 'SyncMove', mv) end
			if #rs > 0 then pcall(sync, 'SyncResize', rs) end
			if #rm > 0 then pcall(sync, 'Remove', rm) end

			task.wait()
		end

		notify('f3xbh', `done | {kills} parts | {floor(total_mass)} mass | size: {floor(sz)}`, 1)

		local cl = {}
		for _, p in bh_parts do
			if p and p.Parent then cl[#cl + 1] = p end
		end
		if debug_part and debug_part.Parent then stuff.destroy(debug_part) end
		if #cl > 0 then pcall(sync, 'Remove', cl) end

		vels = nil
		vs.parts = nil
		vs.set = nil
		vs.debug_part = nil
	end)
end)

cmd_library.add({'unf3xblackhole', 'unf3xbh'}, 'destroys the black hole', {}, function()
	local vs = cmd_library.get_variable_storage('f3xbh')
	if vs and vs.active then
		vs.active = false
	else
		notify('unf3xbh', 'no active', 2)
	end
end)

cmd_library.add({'f3xwall', 'wall'}, 'creates a wall in front of player using f3x', {
	{'player', 'player'},
	{'height', 'number'},
	{'width', 'number'}
}, function(vstorage, targets, height, width)
	if not targets or #targets == 0 then
		targets = {stuff.owner}
	end

	height = height or 20
	width = width or 30

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xwall', 'f3x tool not found', 2)
	end

	for _,target in targets do
		local character = target.Character
		if not character then
			return notify('f3xwall', 'character not found', 2)
		end

		local hrp = character:FindFirstChild('HumanoidRootPart')
		if not hrp then
			return notify('f3xwall', 'root part not found', 2)
		end

		local wall_cf = hrp.CFrame * CFrame.new(0, height / 2 - 3, -10)
		local wall_part = sync('CreatePart', 'Normal', wall_cf, workspace)
		if wall_part then
			sync('SyncResize', {{ Part = wall_part, Size = Vector3.new(width, height, 2), CFrame = wall_cf }})
			sync('SyncColor', {{ Part = wall_part, Color = Color3.fromRGB(100, 100, 100) }})
			sync('SyncMaterial', {{ Part = wall_part, Material = Enum.Material.Concrete, Transparency = 0, Reflectance = 0 }})
			sync('SyncAnchor', {{ Part = wall_part, Anchored = true }})
			sync('SyncCollision', {{ Part = wall_part, CanCollide = true }})
			notify('f3xwall', `created wall ({width}x{height})`, 1)
		end
	end
end)

cmd_library.add({'f3xplatform', 'f3xplat', 'plat'}, 'creates a platform below player using f3x', {
	{'size', 'number'}
}, function(vstorage, size)
	size = size or 20

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xplatform', 'f3x tool not found', 2)
	end

	local character = stuff.owner.Character
	if not character then
		return notify('f3xplatform', 'character not found', 2)
	end

	local hrp = character:FindFirstChild('HumanoidRootPart')
	if not hrp then
		return notify('f3xplatform', 'root part not found', 2)
	end

	local plat_cf = hrp.CFrame * CFrame.new(0, -4, 0)
	local plat_part = sync('CreatePart', 'Normal', plat_cf, workspace)
	if plat_part then
		sync('SyncResize', {{ Part = plat_part, Size = Vector3.new(size, 1, size), CFrame = plat_cf }})
		sync('SyncColor', {{ Part = plat_part, Color = Color3.fromRGB(50, 50, 50) }})
		sync('SyncMaterial', {{ Part = plat_part, Material = Enum.Material.Metal, Transparency = 0, Reflectance = 0.2 }})
		sync('SyncAnchor', {{ Part = plat_part, Anchored = true }})
		sync('SyncCollision', {{ Part = plat_part, CanCollide = true }})
		notify('f3xplatform', `created platform (size {size})`, 1)
	end
end)

cmd_library.add({'f3xtrap'}, 'traps a player in a box using f3x', {
	{'player', 'player'},
	{'size', 'number'},
	{'thickness', 'number'}
}, function(vstorage, targets, size, thickness)
	if not targets or #targets == 0 then
		return notify('f3xtrap', 'player required', 2)
	end

	size = size or 8
	thickness = thickness or 2

	local tool, s_endpoint = find_f3x()
	stuff.server_endpoint = s_endpoint

	if not tool or not stuff.server_endpoint then
		return notify('f3xtrap', 'f3x tool not found', 2)
	end

	local affected_players = {}

	for _, target in targets do
		local target_char = target.Character
		if target_char then
			local hrp = target_char:FindFirstChild('HumanoidRootPart')
			if hrp then
				local pos = hrp.Position
				local half = size / 2
				local t = thickness / 2

				local walls = {
					{ name = "front", cframe = CFrame.new(pos.X, pos.Y, pos.Z + half + t), size = Vector3.new(size + thickness * 2, size, thickness) },
					{ name = "back", cframe = CFrame.new(pos.X, pos.Y, pos.Z - half - t), size = Vector3.new(size + thickness * 2, size, thickness) },
					{ name = "right", cframe = CFrame.new(pos.X + half + t, pos.Y, pos.Z), size = Vector3.new(thickness, size, size) },
					{ name = "left", cframe = CFrame.new(pos.X - half - t, pos.Y, pos.Z), size = Vector3.new(thickness, size, size) },
					{ name = "top", cframe = CFrame.new(pos.X, pos.Y + half + t, pos.Z), size = Vector3.new(size + thickness * 2, thickness, size + thickness * 2) },
					{ name = "bottom", cframe = CFrame.new(pos.X, pos.Y - half - t, pos.Z), size = Vector3.new(size + thickness * 2, thickness, size + thickness * 2) }
				}

				local created_parts = {}
				for _, wall in walls do
					local part = sync('CreatePart', 'Normal', wall.cframe, workspace)
					if part then
						table.insert(created_parts, { part = part, size = wall.size, cframe = wall.cframe })
					end
				end

				if #created_parts > 0 then
					local resize_changes = {}
					local material_changes = {}
					local anchor_changes = {}
					local collision_changes = {}

					for _, data in created_parts do
						table.insert(resize_changes, { Part = data.part, Size = data.size, CFrame = data.cframe })
						table.insert(material_changes, { Part = data.part, Material = Enum.Material.Metal, Transparency = 0, Reflectance = 0.3 })
						table.insert(anchor_changes, { Part = data.part, Anchored = true })
						table.insert(collision_changes, { Part = data.part, CanCollide = true })
					end

					sync('SyncResize', resize_changes)
					sync('SyncMaterial', material_changes)
					sync('SyncAnchor', anchor_changes)
					sync('SyncCollision', collision_changes)

					local parts_only = {}
					for _, data in created_parts do
						table.insert(parts_only, data.part)
					end

					local group = sync('CreateGroup', 'Model', workspace, parts_only)
					if group then
						sync('SetName', {group}, {'trap_' .. target.Name})
					end

					table.insert(affected_players, target.Name)
				end
			end
		end
	end

	if #affected_players > 0 then
		notify('f3xtrap', `trapped {table.concat(affected_players, ', ')} in a box`, 1)
	end
end)

cmd_library.add({'togglefreegamepass', 'tfreegp', 'freegp'}, 'makes the client think that you own every gamepass and in the group', {}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		notify('freegamepass', 'free gamepass enabled', 1)
		hook_lib.create_hook('freegamepass', hook_lib.presets.freegamepass())
	else
		notify('freegamepass', 'free gamepass disabled', 1)
		vstorage.enabled = false
		hook_lib.destroy_hook('freegamepass')
	end
end)

cmd_library.add({'triggerbot', 'tbot'}, 'automatically shoots whenever you aim at a player or npc', {
	{'delay', 'number'},
	{'head_only', 'boolean'},
	{'wallcheck', 'boolean'},
	{'target_npcs', 'boolean'}
}, function(vstorage, delay, head_only, wallcheck, target_npcs)
	if vstorage.enabled then
		return notify('triggerbot', 'already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.delay = math.clamp(delay or 0.02, 0, 1)
	vstorage.head_only = head_only or false
	vstorage.wallcheck = wallcheck ~= false
	vstorage.target_npcs = target_npcs or false
	vstorage.last_shot = 0
	vstorage.npcs = {}

	local valid_parts = {
		head = true,
		uppertorso = true,
		lowertorso = true,
		torso = true,
		humanoidrootpart = true,
		leftupperarm = true,
		leftlowerarm = true,
		lefthand = true,
		rightupperarm = true,
		rightlowerarm = true,
		righthand = true,
		leftupperleg = true,
		leftlowerleg = true,
		leftfoot = true,
		rightupperleg = true,
		rightlowerleg = true,
		rightfoot = true,
		['left arm'] = true,
		['right arm'] = true,
		['left leg'] = true,
		['right leg'] = true
	}

	local function get_player_from_part(part)
		if not part then return nil, nil end

		local ancestor = part
		while ancestor do
			local humanoid = ancestor:FindFirstChildOfClass('Humanoid')
			if humanoid then
				local player = services.players:GetPlayerFromCharacter(ancestor)
				if player and player ~= stuff.owner then
					return player, ancestor
				end
			end
			ancestor = ancestor.Parent
		end

		return nil, nil
	end

	local function get_npc_from_part(part)
		if not part then return nil, nil end

		local ancestor = part
		while ancestor do
			if ancestor:IsA('Model') then
				local humanoid = ancestor:FindFirstChildOfClass('Humanoid')
				if humanoid and humanoid.Health > 0 then
					local player = services.players:GetPlayerFromCharacter(ancestor)
					if not player and is_npc(ancestor) then
						return ancestor, ancestor
					end
				end
			end
			ancestor = ancestor.Parent
		end

		return nil, nil
	end

	local function is_body_part(part)
		local name_lower = part.Name:lower()

		if vstorage.head_only then
			return name_lower == 'head'
		end

		return valid_parts[name_lower] == true
	end

	local function get_target_at_mouse()
		local camera = workspace.CurrentCamera
		local mouse_location = services.user_input_service:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse_location.X, mouse_location.Y)

		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {stuff.owner_char}
		params.FilterType = Enum.RaycastFilterType.Exclude

		local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
		return result and result.Instance, result and result.Position
	end

	local function check_accessory(part)
		local accessory = part:FindFirstAncestorOfClass('Accessory')
		if accessory then
			local character = accessory.Parent
			if character then
				local humanoid = character:FindFirstChildOfClass('Humanoid')
				if humanoid then
					local head = character:FindFirstChild('Head')
					if head then
						return head, character
					end
				end
			end
		end
		return nil, nil
	end

	if vstorage.target_npcs then
		for _, model in workspace:GetDescendants() do
			if is_npc(model) then
				vstorage.npcs[model] = true
			end
		end

		maid.add('triggerbot_npc_added', workspace.DescendantAdded, function(descendant)
			if descendant:IsA('Model') then
				task.defer(function()
					if is_npc(descendant) then
						vstorage.npcs[descendant] = true
					end
				end)
			end
		end)

		maid.add('triggerbot_npc_removing', workspace.DescendantRemoving, function(descendant)
			if vstorage.npcs[descendant] then
				vstorage.npcs[descendant] = nil
			end
		end)
	end

	maid.add('triggerbot', services.run_service.Heartbeat, function()
		if not vstorage.enabled then return end
		if not stuff.owner_char then return end

		local now = tick()
		if now - vstorage.last_shot < vstorage.delay then return end

		local target, hit_position = get_target_at_mouse()
		if not target then return end

		local player, character = get_player_from_part(target)
		local is_npc_target = false

		if not player then
			local accessory_part, accessory_char = check_accessory(target)
			if accessory_part and accessory_char then
				target = accessory_part
				character = accessory_char
				player = services.players:GetPlayerFromCharacter(character)
			end
		end

		if not player and vstorage.target_npcs then
			local npc, npc_char = get_npc_from_part(target)
			if npc then
				character = npc_char
				is_npc_target = true
			end
		end

		if not player and not is_npc_target then return end
		if player and not is_target(player) then return end
		if not is_body_part(target) then return end

		if vstorage.wallcheck and hit_position then
			local camera = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterDescendantsInstances = {stuff.owner_char, character}
			params.FilterType = Enum.RaycastFilterType.Exclude

			local wall_check = workspace:Raycast(camera.CFrame.Position, (hit_position - camera.CFrame.Position).Unit * 1000, params)
			if wall_check then
				return
			end
		end

		vstorage.last_shot = now
		mouse1click()
	end)

	notify('triggerbot', `enabled | delay: {vstorage.delay}s | head only: {vstorage.head_only} | wallcheck: {vstorage.wallcheck} | npcs: {vstorage.target_npcs}`, 1)
end)

cmd_library.add({'untriggerbot', 'untbot'}, 'disables triggerbot', {}, function()
	local vs = cmd_library.get_variable_storage('triggerbot')
	if not vs.enabled then
		return notify('triggerbot', 'not enabled', 2)
	end

	vs.enabled = false
	table.clear(vs.npcs)
	maid.remove('triggerbot')
	maid.remove('triggerbot_npc_added')
	maid.remove('triggerbot_npc_removing')
	notify('triggerbot', 'disabled', 1)
end)

cmd_library.add({'aimbot', 'aim'}, 'aims at nearest enemy or npc (set prediction to "auto" or "automatic" instead of a number for automatic prediction)', {
	{'toggle_key', 'string'},
	{'fov', 'number'},
	{'max_distance', 'number'},
	{'smoothness', 'number'},
	{'target_part', 'string'},
	{'prediction', 'string'},
	{'priority', 'string'},
	{'wallcheck', 'boolean'},
	{'sticky', 'boolean'},
	{'humanize', 'boolean'},
	{'target_npcs', 'boolean'}
}, function(vstorage, toggle_key, fov, max_distance, smoothness, target_part, prediction, priority, wallcheck, sticky, humanize, target_npcs)
	if vstorage.enabled then
		return notify('aimbot', 'already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.active = stuff.is_mobile
	vstorage.toggle_key = toggle_key and Enum.KeyCode[toggle_key:gsub('^%l', string.upper)] or Enum.KeyCode.E
	vstorage.fov = fov or 90
	vstorage.fov_radius = fov_to_radius(vstorage.fov)
	vstorage.max_distance = max_distance or 500
	vstorage.smoothness = 1-math.clamp(smoothness or 0.15, 0.01, 1)
	vstorage.target_part = (target_part or 'head'):lower()
	vstorage.priority = (priority or 'fov'):lower()
	vstorage.wallcheck = wallcheck ~= false
	vstorage.sticky = sticky ~= false
	vstorage.humanize = humanize or false
	vstorage.target_npcs = target_npcs or false
	vstorage.current_target = nil
	vstorage.locked_player = nil
	vstorage.locked_npc = nil
	vstorage.last_switch = 0
	vstorage.velocity_cache = {}
	vstorage.smooth_offset = Vector2.zero
	vstorage.npcs = {}

	vstorage.auto_prediction = prediction == nil or prediction == 'auto' or prediction == 'automatic'
	vstorage.base_prediction = tonumber(prediction) or 0.1
	vstorage.ping_history = {}
	vstorage.ping_avg = 0
	vstorage.ping_std = 0
	vstorage.hit_history = {}
	vstorage.miss_streak = 0
	vstorage.prediction_multiplier = 1.0
	vstorage.last_prediction_adjust = 0
	vstorage.target_velocity_history = {}
	vstorage.calculated_prediction = 0.1

	local valid_priorities = {'fov', 'distance', 'health', 'threat'}
	if not table.find(valid_priorities, vstorage.priority) then
		vstorage.priority = 'fov'
	end

	local part_lookup = {
		head = {'Head'},
		torso = {'UpperTorso', 'Torso', 'LowerTorso'},
		chest = {'UpperTorso', 'Torso'},
		pelvis = {'LowerTorso', 'Torso'},
		legs = {'LeftUpperLeg', 'RightUpperLeg', 'Left Leg', 'Right Leg'},
		arms = {'LeftUpperArm', 'RightUpperArm', 'Left Arm', 'Right Arm'},
		random = {'Head', 'UpperTorso', 'Torso', 'LeftUpperArm', 'RightUpperArm'},
		closest = nil
	}

	if not part_lookup[vstorage.target_part] then
		notify('aimbot', 'invalid target part, setting to closest', 3)
		vstorage.target_part = 'closest'
	end

	if not table.find({'fov', 'distance', 'health', 'threat'}, vstorage.priority) then
		notify('aimbot', 'invalid priority, setting to fov', 3)
		vstorage.priority = 'fov'
	end

	if vstorage.target_npcs then
		for _, model in workspace:GetDescendants() do
			if is_npc(model) then
				vstorage.npcs[model] = true
			end
		end

		maid.add('aimbot_npc_added', workspace.DescendantAdded, function(descendant)
			if descendant:IsA('Model') then
				task.defer(function()
					if is_npc(descendant) then
						vstorage.npcs[descendant] = true
					end
				end)
			end
		end)

		maid.add('aimbot_npc_removing', workspace.DescendantRemoving, function(descendant)
			if vstorage.npcs[descendant] then
				vstorage.npcs[descendant] = nil
			end
		end)
	end

	local function update_ping_stats()
		local current_ping = stuff.owner:GetNetworkPing()

		table.insert(vstorage.ping_history, {
			ping = current_ping,
			time = tick()
		})

		while #vstorage.ping_history > 60 do
			table.remove(vstorage.ping_history, 1)
		end

		local sum = 0
		for _, data in vstorage.ping_history do
			sum = sum + data.ping
		end
		vstorage.ping_avg = sum / #vstorage.ping_history

		local variance_sum = 0
		for _, data in vstorage.ping_history do
			local diff = data.ping - vstorage.ping_avg
			variance_sum = variance_sum + (diff * diff)
		end
		vstorage.ping_std = math.sqrt(variance_sum / #vstorage.ping_history)

		return current_ping
	end

	local function calculate_auto_prediction(char, current_speed)
		local current_ping = update_ping_stats()

		local ping_prediction = vstorage.ping_avg
		local jitter_compensation = vstorage.ping_std * 0.5

		local speed_factor = 1.0
		if current_speed > 0 then
			local normalized_speed = current_speed / 16
			speed_factor = 0.8 + (normalized_speed * 0.2)
			speed_factor = math.clamp(speed_factor, 0.5, 2.0)
		end

		local distance_factor = 1.0
		if char then
			local hrp = char:FindFirstChild('HumanoidRootPart')
			if hrp and stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart') then
				local dist = (hrp.Position - stuff.owner_char.HumanoidRootPart.Position).Magnitude
				distance_factor = 1.0 + (dist / 1000) * 0.2
				distance_factor = math.clamp(distance_factor, 1.0, 1.5)
			end
		end

		local prediction = (ping_prediction + jitter_compensation) * speed_factor * distance_factor
		prediction = prediction * vstorage.prediction_multiplier
		prediction = math.clamp(prediction, 0.01, 0.5)
		vstorage.calculated_prediction = prediction

		return prediction
	end

	local function get_target_speed(char)
		local hrp = char:FindFirstChild('HumanoidRootPart')
		if not hrp then return 0 end

		local vel = hrp.AssemblyLinearVelocity
		return Vector3.new(vel.X, 0, vel.Z).Magnitude
	end

	local function update_velocity_history(char)
		local hrp = char:FindFirstChild('HumanoidRootPart')
		if not hrp then return nil end

		local key = tostring(char:GetDebugId())
		local now = tick()
		local current_vel = hrp.AssemblyLinearVelocity

		if not vstorage.target_velocity_history[key] then
			vstorage.target_velocity_history[key] = {
				samples = {},
				acceleration = Vector3.zero,
				last_vel = current_vel,
				last_time = now
			}
		end

		local history = vstorage.target_velocity_history[key]

		table.insert(history.samples, {
			vel = current_vel,
			time = now
		})

		while #history.samples > 10 do
			table.remove(history.samples, 1)
		end

		if #history.samples >= 2 then
			local oldest = history.samples[1]
			local newest = history.samples[#history.samples]
			local dt = newest.time - oldest.time

			if dt > 0.05 then
				history.acceleration = (newest.vel - oldest.vel) / dt
			end
		end

		history.last_vel = current_vel
		history.last_time = now

		return history
	end

	local function get_smoothed_velocity(char)
		local history = update_velocity_history(char)
		if not history or #history.samples == 0 then
			local hrp = char:FindFirstChild('HumanoidRootPart')
			return hrp and hrp.AssemblyLinearVelocity or Vector3.zero
		end

		local weighted_vel = Vector3.zero
		local total_weight = 0

		for i, sample in history.samples do
			local weight = i / #history.samples
			weighted_vel = weighted_vel + sample.vel * weight
			total_weight = total_weight + weight
		end

		if total_weight > 0 then
			weighted_vel = weighted_vel / total_weight
		end

		return weighted_vel
	end

	local function predict_p(char, part)
		local hrp = char:FindFirstChild('HumanoidRootPart')
		local hum = char:FindFirstChildOfClass('Humanoid')
		if not hrp or not part then return part and part.Position or Vector3.zero end

		local current_speed = get_target_speed(char)
		local prediction_time

		if vstorage.auto_prediction then
			prediction_time = calculate_auto_prediction(char, current_speed)
		else
			prediction_time = vstorage.base_prediction + stuff.owner:GetNetworkPing()
		end

		local velocity = get_smoothed_velocity(char)
		local h_vel = Vector3.new(velocity.X, 0, velocity.Z)

		local move_vel = Vector3.zero
		if hum and hum.MoveDirection.Magnitude > 0.1 then
			move_vel = hum.MoveDirection.Unit * hum.WalkSpeed
		end

		local blended_vel
		if h_vel.Magnitude > 1 then
			blended_vel = h_vel * 0.65 + move_vel * 0.35
		else
			blended_vel = move_vel
		end

		local history = vstorage.target_velocity_history[tostring(char:GetDebugId())]
		local acceleration = history and history.acceleration or Vector3.zero
		local h_accel = Vector3.new(acceleration.X, 0, acceleration.Z)

		if h_accel.Magnitude > 50 then
			h_accel = h_accel.Unit * 50
		end

		local part_offset = part.Position - hrp.Position
		local predicted_hrp = hrp.Position + 
			blended_vel * prediction_time + 
			h_accel * 0.5 * prediction_time * prediction_time

		local max_offset = current_speed * prediction_time * 1.5
		max_offset = math.max(max_offset, 5)
		local offset = predicted_hrp - hrp.Position
		if offset.Magnitude > max_offset then
			predicted_hrp = hrp.Position + offset.Unit * max_offset
		end

		return predicted_hrp + part_offset
	end

	local function register_shot_result(hit)
		table.insert(vstorage.hit_history, {
			hit = hit,
			time = tick(),
			prediction = vstorage.calculated_prediction
		})

		while #vstorage.hit_history > 20 do
			table.remove(vstorage.hit_history, 1)
		end

		local now = tick()
		if now - vstorage.last_prediction_adjust < 0.5 then return end
		vstorage.last_prediction_adjust = now

		local recent_hits = 0
		local recent_shots = 0
		for _, data in vstorage.hit_history do
			if now - data.time < 3 then
				recent_shots = recent_shots + 1
				if data.hit then recent_hits = recent_hits + 1 end
			end
		end

		if recent_shots < 3 then return end

		local hit_rate = recent_hits / recent_shots

		if hit_rate < 0.3 then
			vstorage.prediction_multiplier = math.min(vstorage.prediction_multiplier * 1.1, 2.0)
		elseif hit_rate > 0.7 then
			vstorage.prediction_multiplier = math.max(vstorage.prediction_multiplier * 0.95, 0.5)
		end
	end

	local function get_part(char)
		if vstorage.target_part == 'closest' then
			local cam_pos = workspace.CurrentCamera.CFrame.Position
			local closest = nil
			local closest_dist = math.huge
			for _, p in char:GetDescendants() do
				if p:IsA('BasePart') and p.Name ~= 'HumanoidRootPart' then
					local d = (cam_pos - p.Position).Magnitude
					if d < closest_dist then
						closest_dist = d
						closest = p
					end
				end
			end
			return closest
		end

		if vstorage.target_part == 'random' then
			local valid = {}
			for _, n in part_lookup.random do
				local p = char:FindFirstChild(n)
				if p then table.insert(valid, p) end
			end
			return #valid > 0 and valid[math.random(1, #valid)] or char:FindFirstChild('Head')
		end

		local names = part_lookup[vstorage.target_part] or part_lookup.head
		for _, n in names do
			local p = char:FindFirstChild(n)
			if p then return p end
		end
		return char:FindFirstChild('Head') or char:FindFirstChild('HumanoidRootPart')
	end

	local function has_los(origin, target_pos, ignore_char)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {stuff.owner_char, ignore_char}
		params.FilterType = Enum.RaycastFilterType.Exclude

		local direction = target_pos - origin
		local result = workspace:Raycast(origin, direction, params)
		return result == nil
	end

	local function is_player_valid(plr)
		if not plr or plr == stuff.owner then return false end
		if plr.Team and plr.Team == stuff.owner.Team then return false end

		local char = plr.Character
		if not char then return false end

		local hum = char:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then return false end
		if char:FindFirstChildOfClass('ForceField') then return false end

		return true
	end

	local function is_npc_valid(npc)
		if not npc or not npc.Parent then return false end

		local hum = npc:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then return false end
		if npc:FindFirstChildOfClass('ForceField') then return false end

		return true
	end

	local function calculate_threat(candidate)
		local threat = 0

		threat = threat + (1 / (candidate.world_dist + 1)) * 50
		threat = threat + ((100 - candidate.health) / 100) * 20

		if candidate.has_tool then
			threat = threat + 30
		end

		local look_dir = candidate.char:FindFirstChild('HumanoidRootPart')
		if look_dir and stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart') then
			local to_me = (stuff.owner_char.HumanoidRootPart.Position - look_dir.Position).Unit
			local their_look = look_dir.CFrame.LookVector
			local dot = to_me:Dot(their_look)
			if dot > 0.7 then
				threat = threat + 25
			end
		end

		return threat
	end

	local function ease_out_quad(t)
		return 1 - (1 - t) * (1 - t)
	end

	local function get_best_target()
		local camera = workspace.CurrentCamera
		local center = camera.ViewportSize / 2
		local cam_pos = camera.CFrame.Position
		local now = tick()

		if vstorage.sticky then
			if vstorage.locked_player and is_player_valid(vstorage.locked_player) then
				local char = vstorage.locked_player.Character
				local part = get_part(char)
				if part then
					local world_dist = (cam_pos - part.Position).Magnitude
					if world_dist <= vstorage.max_distance * 1.2 then
						if not vstorage.wallcheck or has_los(cam_pos, part.Position, char) then
							local predicted = predict_p(char, part)
							return {
								player = vstorage.locked_player,
								character = char,
								part = part,
								predicted = predicted,
								is_locked = true,
								is_npc = false
							}
						end
					end
				end
			elseif vstorage.locked_npc and is_npc_valid(vstorage.locked_npc) then
				local char = vstorage.locked_npc
				local part = get_part(char)
				if part then
					local world_dist = (cam_pos - part.Position).Magnitude
					if world_dist <= vstorage.max_distance * 1.2 then
						if not vstorage.wallcheck or has_los(cam_pos, part.Position, char) then
							local predicted = predict_p(char, part)
							return {
								player = nil,
								character = char,
								part = part,
								predicted = predicted,
								is_locked = true,
								is_npc = true
							}
						end
					end
				end
			end
			vstorage.locked_player = nil
			vstorage.locked_npc = nil
		end

		local candidates = {}

		for _, plr in services.players:GetPlayers() do
			if not is_player_valid(plr) then continue end

			local char = plr.Character
			local part = get_part(char)
			if not part then continue end

			local world_dist = (cam_pos - part.Position).Magnitude
			if world_dist > vstorage.max_distance then continue end

			local predicted = predict_p(char, part)
			local screen, visible = camera:WorldToViewportPoint(predicted)
			if not visible or screen.Z <= 0 then continue end

			local screen_dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
			if screen_dist > vstorage.fov_radius then continue end

			if vstorage.wallcheck and not has_los(cam_pos, part.Position, char) then
				continue
			end

			local hum = char:FindFirstChildOfClass('Humanoid')
			local has_tool = char:FindFirstChildOfClass('Tool') ~= nil

			local candidate = {
				player = plr,
				char = char,
				part = part,
				predicted = predicted,
				screen_dist = screen_dist,
				world_dist = world_dist,
				health = hum and hum.Health or 100,
				has_tool = has_tool,
				is_npc = false
			}

			candidate.threat = calculate_threat(candidate)

			table.insert(candidates, candidate)
		end

		if vstorage.target_npcs then
			for npc in vstorage.npcs do
				if not is_npc_valid(npc) then continue end

				local part = get_part(npc)
				if not part then continue end

				local world_dist = (cam_pos - part.Position).Magnitude
				if world_dist > vstorage.max_distance then continue end

				local predicted = predict_p(npc, part)
				local screen, visible = camera:WorldToViewportPoint(predicted)
				if not visible or screen.Z <= 0 then continue end

				local screen_dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
				if screen_dist > vstorage.fov_radius then continue end

				if vstorage.wallcheck and not has_los(cam_pos, part.Position, npc) then
					continue
				end

				local hum = npc:FindFirstChildOfClass('Humanoid')
				local has_tool = npc:FindFirstChildOfClass('Tool') ~= nil

				local candidate = {
					player = nil,
					char = npc,
					part = part,
					predicted = predicted,
					screen_dist = screen_dist,
					world_dist = world_dist,
					health = hum and hum.Health or 100,
					has_tool = has_tool,
					is_npc = true
				}

				candidate.threat = calculate_threat(candidate)

				table.insert(candidates, candidate)
			end
		end

		if #candidates == 0 then return nil end

		table.sort(candidates, function(a, b)
			if vstorage.priority == 'distance' then
				return a.world_dist < b.world_dist
			elseif vstorage.priority == 'health' then
				return a.health < b.health
			elseif vstorage.priority == 'threat' then
				return a.threat > b.threat
			end
			return a.screen_dist < b.screen_dist
		end)

		local best = candidates[1]

		if vstorage.sticky and now - vstorage.last_switch > 0.5 then
			if best.is_npc then
				vstorage.locked_npc = best.char
				vstorage.locked_player = nil
			else
				vstorage.locked_player = best.player
				vstorage.locked_npc = nil
			end
			vstorage.last_switch = now
		end

		return {
			player = best.player,
			character = best.char,
			part = best.part,
			predicted = best.predicted,
			screen_dist = best.screen_dist,
			is_locked = false,
			is_npc = best.is_npc
		}
	end

	if not stuff.is_mobile then
		maid.add('aimbot_toggle', services.user_input_service.InputBegan, function(input, gpe)
			if gpe then return end
			if input.KeyCode == vstorage.toggle_key then
				vstorage.active = not vstorage.active
				vstorage.locked_player = nil
				vstorage.locked_npc = nil
				notify('aimbot', vstorage.active and 'activated' or 'deactivated', 1)
			end
		end)
	end

	maid.add('aimbot_shot_detect', services.user_input_service.InputBegan, function(input, gpe)
		if gpe then return end
		if not vstorage.active or not vstorage.auto_prediction then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

		local target = vstorage.current_target
		if not target then return end

		task.delay(0.1, function()
			if not target or not target.Parent then return end

			local hum = target:FindFirstChildOfClass('Humanoid')
			if not hum then return end

			local current_health = hum.Health
			task.wait(0.05)
			if hum.Parent and hum.Health < current_health then
				register_shot_result(true)
			else
				register_shot_result(false)
			end
		end)
	end)

	maid.add('aimbot', services.run_service.RenderStepped, function(dt)
		if not vstorage.active or not stuff.owner_char then
			vstorage.current_target = nil
			return
		end

		local target = get_best_target()
		if not target then
			vstorage.current_target = nil
			vstorage.smooth_offset = vstorage.smooth_offset:Lerp(Vector2.zero, 0.1)
			return
		end

		vstorage.current_target = target.character

		local camera = workspace.CurrentCamera
		local goal = CFrame.lookAt(camera.CFrame.Position, target.predicted)

		local current_look = camera.CFrame.LookVector
		local goal_look = goal.LookVector
		local angle_diff = math.acos(math.clamp(current_look:Dot(goal_look), -1, 1))

		local base_smooth = vstorage.smoothness

		local dist_factor = math.clamp(target.screen_dist / vstorage.fov_radius, 0, 1)
		local adaptive_smooth = base_smooth * (0.5 + dist_factor * 0.5)

		if angle_diff < math.rad(2) then
			adaptive_smooth = adaptive_smooth * 1.5
		end

		adaptive_smooth = ease_out_quad(adaptive_smooth)

		if vstorage.humanize then
			local noise_x = math.sin(tick() * 8) * 0.002
			local noise_y = math.cos(tick() * 6) * 0.002
			vstorage.smooth_offset = vstorage.smooth_offset:Lerp(Vector2.new(noise_x, noise_y), 0.1)

			adaptive_smooth = adaptive_smooth + (math.random() - 0.5) * 0.02
			adaptive_smooth = math.clamp(adaptive_smooth, 0.01, 1)
		else
			vstorage.smooth_offset = Vector2.zero
		end

		local new_cf = camera.CFrame:Lerp(goal, adaptive_smooth)

		if vstorage.humanize and vstorage.smooth_offset.Magnitude > 0.0001 then
			new_cf = new_cf * CFrame.Angles(vstorage.smooth_offset.Y, vstorage.smooth_offset.X, 0)
		end

		camera.CFrame = new_cf
	end)

	maid.add('aimbot_cleanup', stuff.owner.CharacterAdded, function()
		vstorage.velocity_cache = {}
		vstorage.target_velocity_history = {}
		vstorage.locked_player = nil
		vstorage.locked_npc = nil
		vstorage.ping_history = {}
		vstorage.hit_history = {}
		vstorage.prediction_multiplier = 1.0
	end)

	local key_name = tostring(vstorage.toggle_key):split('.')[3]
	local pred_str = vstorage.auto_prediction and 'auto' or tostring(vstorage.base_prediction)
	local msg = `enabled | fov: {vstorage.fov}° | smooth: {vstorage.smoothness} | prediction: {pred_str} | priority: {vstorage.priority} | npcs: {vstorage.target_npcs}`
	if not stuff.is_mobile then
		msg ..= ` | toggle: {key_name}`
	end
	notify('aimbot', msg, 1)
end)

cmd_library.add({'unaimbot', 'unaim'}, 'disables aimbot', {}, function()
	local vs = cmd_library.get_variable_storage('aimbot')
	if not vs.enabled then
		return notify('aimbot', 'not enabled', 2)
	end

	vs.enabled = false
	vs.active = false
	vs.current_target = nil
	vs.locked_player = nil
	vs.locked_npc = nil
	vs.velocity_cache = {}
	vs.target_velocity_history = {}
	vs.ping_history = {}
	vs.hit_history = {}
	table.clear(vs.npcs)
	maid.remove('aimbot')
	maid.remove('aimbot_toggle')
	maid.remove('aimbot_cleanup')
	maid.remove('aimbot_shot_detect')
	maid.remove('aimbot_npc_added')
	maid.remove('aimbot_npc_removing')
	notify('aimbot', 'disabled', 1)
end)

cmd_library.add({'rageaim', 'raim', 'rage'}, 'rage aimbot with instant lock (basically aimbot with triggerbot and without smoothing yes) (set prediction to "auto" or "automatic" instead of a number for automatic prediction)', {
	{'toggle_key', 'string'},
	{'fov', 'number'},
	{'max_distance', 'number'},
	{'target_part', 'string'},
	{'prediction', 'string'},
	{'priority', 'string'},
	{'auto_fire', 'boolean'},
	{'target_npcs', 'boolean'}
}, function(vstorage, toggle_key, fov, max_distance, target_part, prediction, priority, auto_fire, target_npcs)
	if vstorage.enabled then
		return notify('rageaim', 'already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.active = stuff.is_mobile
	vstorage.toggle_key = toggle_key and Enum.KeyCode[toggle_key:gsub('^%l', string.upper)] or Enum.KeyCode.Q
	vstorage.fov = fov or 180
	vstorage.fov_radius = fov_to_radius(vstorage.fov)
	vstorage.max_distance = max_distance or 2000
	vstorage.target_part = (target_part or 'head'):lower()
	vstorage.priority = (priority or 'fov'):lower()
	vstorage.auto_fire = auto_fire or false
	vstorage.target_npcs = target_npcs or false
	vstorage.locked_target = nil
	vstorage.locked_player = nil
	vstorage.locked_npc = nil
	vstorage.last_fire = 0
	vstorage.last_switch = 0
	vstorage.npcs = {}

	vstorage.auto_prediction = prediction == nil or prediction == 'auto' or prediction == 'automatic'
	vstorage.base_prediction = tonumber(prediction) or 0.15
	vstorage.ping_history = {}
	vstorage.ping_avg = 0
	vstorage.ping_std = 0
	vstorage.hit_history = {}
	vstorage.prediction_multiplier = 1.0
	vstorage.last_prediction_adjust = 0
	vstorage.target_velocity_history = {}
	vstorage.calculated_prediction = 0.15

	local part_lookup = {
		head = {'Head'},
		torso = {'UpperTorso', 'Torso', 'LowerTorso'},
		pelvis = {'LowerTorso', 'Torso'},
		random = {'Head', 'UpperTorso', 'Torso'},
		closest = nil
	}

	if not part_lookup[vstorage.target_part] then
		notify('rageaim', 'invalid target part, setting to closest', 3)
		vstorage.target_part = 'closest'
	end

	if not table.find({'fov', 'distance', 'health', 'threat'}, vstorage.priority) then
		notify('rageaim', 'invalid priority, setting to fov', 3)
		vstorage.priority = 'fov'
	end

	if vstorage.target_npcs then
		for _, model in workspace:GetDescendants() do
			if is_npc(model) then
				vstorage.npcs[model] = true
			end
		end

		maid.add('rageaim_npc_added', workspace.DescendantAdded, function(descendant)
			if descendant:IsA('Model') then
				task.defer(function()
					if is_npc(descendant) then
						vstorage.npcs[descendant] = true
					end
				end)
			end
		end)

		maid.add('rageaim_npc_removing', workspace.DescendantRemoving, function(descendant)
			if vstorage.npcs[descendant] then
				vstorage.npcs[descendant] = nil
			end
		end)
	end

	local function update_ping_stats()
		local current_ping = stuff.owner:GetNetworkPing()

		table.insert(vstorage.ping_history, {
			ping = current_ping,
			time = tick()
		})

		while #vstorage.ping_history > 60 do
			table.remove(vstorage.ping_history, 1)
		end

		local sum = 0
		for _, data in vstorage.ping_history do
			sum = sum + data.ping
		end
		vstorage.ping_avg = sum / #vstorage.ping_history

		local variance_sum = 0
		for _, data in vstorage.ping_history do
			local diff = data.ping - vstorage.ping_avg
			variance_sum = variance_sum + (diff * diff)
		end
		vstorage.ping_std = math.sqrt(variance_sum / #vstorage.ping_history)

		return current_ping
	end

	local function get_target_speed(char)
		local hrp = char:FindFirstChild('HumanoidRootPart')
		if not hrp then return 0 end
		local vel = hrp.AssemblyLinearVelocity
		return Vector3.new(vel.X, 0, vel.Z).Magnitude
	end

	local function calculate_auto_prediction(char, current_speed)
		update_ping_stats()

		local ping_prediction = vstorage.ping_avg
		local jitter_compensation = vstorage.ping_std * 0.5

		local speed_factor = 1.0
		if current_speed > 0 then
			local normalized_speed = current_speed / 16
			speed_factor = 0.8 + (normalized_speed * 0.25)
			speed_factor = math.clamp(speed_factor, 0.5, 2.5)
		end

		local distance_factor = 1.0
		if char then
			local hrp = char:FindFirstChild('HumanoidRootPart')
			if hrp and stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart') then
				local dist = (hrp.Position - stuff.owner_char.HumanoidRootPart.Position).Magnitude
				distance_factor = 1.0 + (dist / 800) * 0.3
				distance_factor = math.clamp(distance_factor, 1.0, 1.8)
			end
		end

		local prediction = (ping_prediction + jitter_compensation) * speed_factor * distance_factor
		prediction = prediction * vstorage.prediction_multiplier
		prediction = math.clamp(prediction, 0.02, 0.6)

		vstorage.calculated_prediction = prediction
		return prediction
	end

	local function update_velocity_history(char)
		local hrp = char:FindFirstChild('HumanoidRootPart')
		if not hrp then return nil end

		local key = tostring(char:GetDebugId())
		local now = tick()
		local current_vel = hrp.AssemblyLinearVelocity

		if not vstorage.target_velocity_history[key] then
			vstorage.target_velocity_history[key] = {
				samples = {},
				acceleration = Vector3.zero,
				last_vel = current_vel,
				last_time = now
			}
		end

		local history = vstorage.target_velocity_history[key]

		table.insert(history.samples, {
			vel = current_vel,
			time = now
		})

		while #history.samples > 10 do
			table.remove(history.samples, 1)
		end

		if #history.samples >= 2 then
			local oldest = history.samples[1]
			local newest = history.samples[#history.samples]
			local dt = newest.time - oldest.time

			if dt > 0.05 then
				history.acceleration = (newest.vel - oldest.vel) / dt
			end
		end

		history.last_vel = current_vel
		history.last_time = now

		return history
	end

	local function get_smoothed_velocity(char)
		local history = update_velocity_history(char)
		if not history or #history.samples == 0 then
			local hrp = char:FindFirstChild('HumanoidRootPart')
			return hrp and hrp.AssemblyLinearVelocity or Vector3.zero
		end

		local weighted_vel = Vector3.zero
		local total_weight = 0

		for i, sample in history.samples do
			local weight = i / #history.samples
			weighted_vel = weighted_vel + sample.vel * weight
			total_weight = total_weight + weight
		end

		if total_weight > 0 then
			weighted_vel = weighted_vel / total_weight
		end

		return weighted_vel
	end

	local function predict_advanced(char, part)
		local hrp = char:FindFirstChild('HumanoidRootPart')
		local hum = char:FindFirstChildOfClass('Humanoid')
		if not hrp or not part then return part and part.Position or Vector3.zero end

		local current_speed = get_target_speed(char)
		local prediction_time

		if vstorage.auto_prediction then
			prediction_time = calculate_auto_prediction(char, current_speed)
		else
			prediction_time = vstorage.base_prediction + stuff.owner:GetNetworkPing()
		end

		local velocity = get_smoothed_velocity(char)
		local h_vel = Vector3.new(velocity.X, 0, velocity.Z)

		local move_vel = Vector3.zero
		if hum and hum.MoveDirection.Magnitude > 0.1 then
			move_vel = hum.MoveDirection.Unit * hum.WalkSpeed
		end

		local blended_vel
		if h_vel.Magnitude > 1 then
			blended_vel = h_vel * 0.7 + move_vel * 0.3
		else
			blended_vel = move_vel
		end

		local history = vstorage.target_velocity_history[tostring(char:GetDebugId())]
		local acceleration = history and history.acceleration or Vector3.zero
		local h_accel = Vector3.new(acceleration.X, 0, acceleration.Z)

		if h_accel.Magnitude > 80 then
			h_accel = h_accel.Unit * 80
		end

		local part_offset = part.Position - hrp.Position
		local predicted_hrp = hrp.Position + 
			blended_vel * prediction_time + 
			h_accel * 0.5 * prediction_time * prediction_time

		local max_offset = current_speed * prediction_time * 2
		max_offset = math.max(max_offset, 8)
		local offset = predicted_hrp - hrp.Position
		if offset.Magnitude > max_offset then
			predicted_hrp = hrp.Position + offset.Unit * max_offset
		end

		return predicted_hrp + part_offset
	end

	local function register_shot_result(hit)
		table.insert(vstorage.hit_history, {
			hit = hit,
			time = tick(),
			prediction = vstorage.calculated_prediction
		})

		while #vstorage.hit_history > 20 do
			table.remove(vstorage.hit_history, 1)
		end

		local now = tick()
		if now - vstorage.last_prediction_adjust < 0.5 then return end
		vstorage.last_prediction_adjust = now

		local recent_hits = 0
		local recent_shots = 0
		for _, data in vstorage.hit_history do
			if now - data.time < 3 then
				recent_shots = recent_shots + 1
				if data.hit then recent_hits = recent_hits + 1 end
			end
		end

		if recent_shots < 3 then return end

		local hit_rate = recent_hits / recent_shots

		if hit_rate < 0.3 then
			vstorage.prediction_multiplier = math.min(vstorage.prediction_multiplier * 1.15, 2.5)
		elseif hit_rate > 0.7 then
			vstorage.prediction_multiplier = math.max(vstorage.prediction_multiplier * 0.92, 0.4)
		end
	end

	local function get_part(char)
		if vstorage.target_part == 'closest' then
			local cam_pos = workspace.CurrentCamera.CFrame.Position
			local closest = nil
			local closest_dist = math.huge
			for _, p in char:GetDescendants() do
				if p:IsA('BasePart') then
					local d = (cam_pos - p.Position).Magnitude
					if d < closest_dist then
						closest_dist = d
						closest = p
					end
				end
			end
			return closest
		end

		if vstorage.target_part == 'random' then
			local valid = {}
			for _, n in part_lookup.random do
				local p = char:FindFirstChild(n)
				if p then table.insert(valid, p) end
			end
			return valid[math.random(1, math.max(1, #valid))]
		end

		local names = part_lookup[vstorage.target_part] or part_lookup.head
		for _, n in names do
			local p = char:FindFirstChild(n)
			if p then return p end
		end
		return char:FindFirstChild('Head')
	end

	local function has_los(origin, target_pos, ignore_char)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {stuff.owner_char, ignore_char}
		params.FilterType = Enum.RaycastFilterType.Exclude
		local result = workspace:Raycast(origin, target_pos - origin, params)
		return result == nil
	end

	local function is_player_valid(plr)
		if not plr or plr == stuff.owner then return false end
		if plr.Team and plr.Team == stuff.owner.Team then return false end

		local char = plr.Character
		if not char then return false end

		local hum = char:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then return false end
		if char:FindFirstChildOfClass('ForceField') then return false end

		return true
	end

	local function is_npc_valid(npc)
		if not npc or not npc.Parent then return false end

		local hum = npc:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then return false end
		if npc:FindFirstChildOfClass('ForceField') then return false end

		return true
	end

	local function calculate_threat(candidate)
		local threat = 0
		threat = threat + (1 / (candidate.world_dist + 1)) * 50
		threat = threat + ((100 - candidate.health) / 100) * 20

		if candidate.has_tool then
			threat = threat + 30
		end

		local look_dir = candidate.char:FindFirstChild('HumanoidRootPart')
		if look_dir and stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart') then
			local to_me = (stuff.owner_char.HumanoidRootPart.Position - look_dir.Position).Unit
			local their_look = look_dir.CFrame.LookVector
			local dot = to_me:Dot(their_look)
			if dot > 0.7 then
				threat = threat + 25
			end
		end

		return threat
	end

	if not stuff.is_mobile then
		maid.add('rageaim_toggle', services.user_input_service.InputBegan, function(input, gpe)
			if gpe then return end
			if input.KeyCode == vstorage.toggle_key then
				vstorage.active = not vstorage.active
				vstorage.locked_player = nil
				vstorage.locked_npc = nil
				notify('rageaim', vstorage.active and 'activated' or 'deactivated', 1)
			end
		end)
	end

	maid.add('rageaim_shot_detect', services.user_input_service.InputBegan, function(input, gpe)
		if gpe then return end
		if not vstorage.active or not vstorage.auto_prediction then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

		local target = vstorage.locked_target
		if not target then return end

		task.delay(0.1, function()
			if not target or not target.Parent then return end

			local hum = target:FindFirstChildOfClass('Humanoid')
			if not hum then return end

			local current_health = hum.Health
			task.wait(0.05)
			if hum.Parent and hum.Health < current_health then
				register_shot_result(true)
			else
				register_shot_result(false)
			end
		end)
	end)

	maid.add('rageaim', services.run_service.RenderStepped, function()
		if not vstorage.enabled or not vstorage.active or not stuff.owner_char then return end

		local cam = workspace.CurrentCamera
		local center = cam.ViewportSize / 2
		local cam_pos = cam.CFrame.Position
		local now = tick()

		if vstorage.locked_player and is_player_valid(vstorage.locked_player) then
			local char = vstorage.locked_player.Character
			local part = get_part(char)
			if part then
				local world_dist = (cam_pos - part.Position).Magnitude
				if world_dist <= vstorage.max_distance * 1.2 then
					if has_los(cam_pos, part.Position, char) then
						local predicted = predict_advanced(char, part)
						vstorage.locked_target = char
						cam.CFrame = CFrame.lookAt(cam.CFrame.Position, predicted)

						if vstorage.auto_fire then
							if now - vstorage.last_fire > 0.05 then
								vstorage.last_fire = now
								mouse1click()
							end
						end
						return
					end
				end
			end
		elseif vstorage.locked_npc and is_npc_valid(vstorage.locked_npc) then
			local char = vstorage.locked_npc
			local part = get_part(char)
			if part then
				local world_dist = (cam_pos - part.Position).Magnitude
				if world_dist <= vstorage.max_distance * 1.2 then
					if has_los(cam_pos, part.Position, char) then
						local predicted = predict_advanced(char, part)
						vstorage.locked_target = char
						cam.CFrame = CFrame.lookAt(cam.CFrame.Position, predicted)

						if vstorage.auto_fire then
							if now - vstorage.last_fire > 0.05 then
								vstorage.last_fire = now
								mouse1click()
							end
						end
						return
					end
				end
			end
		end

		vstorage.locked_player = nil
		vstorage.locked_npc = nil
		local candidates = {}

		for _, plr in services.players:GetPlayers() do
			if not is_player_valid(plr) then continue end

			local char = plr.Character
			local part = get_part(char)
			if not part then continue end

			local world_dist = (cam_pos - part.Position).Magnitude
			if world_dist > vstorage.max_distance then continue end

			local predicted = predict_advanced(char, part)
			local screen, visible = cam:WorldToViewportPoint(predicted)
			if not visible or screen.Z <= 0 then continue end

			local screen_dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
			if screen_dist > vstorage.fov_radius then continue end

			if not has_los(cam_pos, part.Position, char) then continue end

			local hum = char:FindFirstChildOfClass('Humanoid')
			local has_tool = char:FindFirstChildOfClass('Tool') ~= nil

			local candidate = {
				player = plr,
				char = char,
				part = part,
				predicted = predicted,
				screen_dist = screen_dist,
				world_dist = world_dist,
				health = hum and hum.Health or 100,
				has_tool = has_tool,
				is_npc = false
			}

			candidate.threat = calculate_threat(candidate)
			table.insert(candidates, candidate)
		end

		if vstorage.target_npcs then
			for npc in vstorage.npcs do
				if not is_npc_valid(npc) then continue end

				local part = get_part(npc)
				if not part then continue end

				local world_dist = (cam_pos - part.Position).Magnitude
				if world_dist > vstorage.max_distance then continue end

				local predicted = predict_advanced(npc, part)
				local screen, visible = cam:WorldToViewportPoint(predicted)
				if not visible or screen.Z <= 0 then continue end

				local screen_dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
				if screen_dist > vstorage.fov_radius then continue end

				if not has_los(cam_pos, part.Position, npc) then continue end

				local hum = npc:FindFirstChildOfClass('Humanoid')
				local has_tool = npc:FindFirstChildOfClass('Tool') ~= nil

				local candidate = {
					player = nil,
					char = npc,
					part = part,
					predicted = predicted,
					screen_dist = screen_dist,
					world_dist = world_dist,
					health = hum and hum.Health or 100,
					has_tool = has_tool,
					is_npc = true
				}

				candidate.threat = calculate_threat(candidate)
				table.insert(candidates, candidate)
			end
		end

		if #candidates == 0 then
			vstorage.locked_target = nil
			return
		end

		table.sort(candidates, function(a, b)
			if vstorage.priority == 'distance' then return a.world_dist < b.world_dist end
			if vstorage.priority == 'health' then return a.health < b.health end
			if vstorage.priority == 'threat' then return a.threat > b.threat end
			return a.screen_dist < b.screen_dist
		end)

		local best = candidates[1]
		vstorage.locked_target = best.char

		if best.is_npc then
			vstorage.locked_npc = best.char
			vstorage.locked_player = nil
		else
			vstorage.locked_player = best.player
			vstorage.locked_npc = nil
		end

		vstorage.last_switch = now

		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, best.predicted)

		if vstorage.auto_fire then
			if now - vstorage.last_fire > 0.05 then
				vstorage.last_fire = now
				mouse1click()
			end
		end
	end)

	maid.add('rageaim_cleanup', stuff.owner.CharacterAdded, function()
		vstorage.target_velocity_history = {}
		vstorage.locked_player = nil
		vstorage.locked_npc = nil
		vstorage.locked_target = nil
		vstorage.ping_history = {}
		vstorage.hit_history = {}
		vstorage.prediction_multiplier = 1.0
	end)

	local key_name = tostring(vstorage.toggle_key):split('.')[3]
	local pred_str = vstorage.auto_prediction and 'auto' or tostring(vstorage.base_prediction)
	local msg = `enabled | fov: {vstorage.fov}° | prediction: {pred_str} | priority: {vstorage.priority} | auto fire: {vstorage.auto_fire} | npcs: {vstorage.target_npcs}`
	if not stuff.is_mobile then
		msg ..= ` | toggle: {key_name}`
	end
	notify('rageaim', msg, 1)
end)

cmd_library.add({'unrageaim', 'unraim', 'unrage'}, 'disables rage aimbot', {}, function()
	local vs = cmd_library.get_variable_storage('rageaim')
	if not vs.enabled then
		return notify('rageaim', 'not enabled', 2)
	end

	vs.enabled = false
	vs.active = false
	vs.locked_target = nil
	vs.locked_player = nil
	vs.locked_npc = nil
	vs.target_velocity_history = {}
	vs.ping_history = {}
	vs.hit_history = {}
	table.clear(vs.npcs)
	maid.remove('rageaim')
	maid.remove('rageaim_toggle')
	maid.remove('rageaim_cleanup')
	maid.remove('rageaim_shot_detect')
	maid.remove('rageaim_npc_added')
	maid.remove('rageaim_npc_removing')
	notify('rageaim', 'disabled', 1)
end)

cmd_library.add({'antiaim', 'aa'}, 'makes your character harder to hit (modes: spin, jitter, random, sway, flip)', {
	{'mode', 'string'},
	{'speed', 'number'}
}, function(vstorage, mode, speed)
	if vstorage.enabled then
		return notify('antiaim', 'already enabled', 2)
	end

	local modes = {'spin', 'jitter', 'random', 'sway', 'flip'}
	mode = mode and mode:lower() or 'spin'

	if not table.find(modes, mode) then
		return notify('antiaim', `invalid mode. valid: {table.concat(modes, ', ')}`, 2)
	end

	vstorage.enabled = true
	vstorage.mode = mode
	vstorage.speed = math.clamp(speed or 15, 1, 50)
	vstorage.angle = 0
	vstorage.tick = 0
	vstorage.flip_state = false

	notify('antiaim', `enabled | mode: {mode} | speed: {vstorage.speed}`, 1)

	local jitter_angles = {-180, 180, -90, 90, -135, 135, -45, 45}

	local function apply_rotation()
		local hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
		if not hrp then return end

		local hum = stuff.owner_char:FindFirstChildOfClass('Humanoid')
		local move_dir = hum and hum.MoveDirection or Vector3.zero
		local base_angle = 0

		if move_dir.Magnitude > 0.1 then
			base_angle = math.atan2(-move_dir.X, -move_dir.Z)
		else
			local camera = workspace.CurrentCamera
			local look = camera.CFrame.LookVector
			base_angle = math.atan2(-look.X, -look.Z)
		end

		hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, base_angle + math.rad(vstorage.angle), 0)
	end

	maid.add('antiaim', services.run_service.Heartbeat, function(dt)
		if not vstorage.enabled or not stuff.owner_char then return end

		vstorage.tick += 1
		local interval = math.max(1, math.floor(60 / vstorage.speed))

		if vstorage.mode == 'spin' then
			vstorage.angle = (vstorage.angle + vstorage.speed * dt * 20) % 360

		elseif vstorage.mode == 'jitter' then
			if vstorage.tick % interval == 0 then
				vstorage.angle = jitter_angles[math.random(#jitter_angles)]
			end

		elseif vstorage.mode == 'random' then
			if vstorage.tick % interval == 0 then
				vstorage.angle = math.random(-180, 180)
			end

		elseif vstorage.mode == 'sway' then
			vstorage.angle = math.sin(tick() * vstorage.speed * 0.3) * 180

		elseif vstorage.mode == 'flip' then
			if vstorage.tick % interval == 0 then
				vstorage.flip_state = not vstorage.flip_state
				vstorage.angle = vstorage.flip_state and 180 or 0
			end
		end

		apply_rotation()
	end)

	maid.add('antiaim_respawn', stuff.owner.CharacterAdded, function(char)
		if not vstorage.enabled then return end
		char:WaitForChild('HumanoidRootPart')

		vstorage.angle = 0
		vstorage.tick = 0
	end)
end)

cmd_library.add({'unantiaim', 'unaa'}, 'disables antiaim', {}, function()
	local vs = cmd_library.get_variable_storage('antiaim')
	if not vs.enabled then
		return notify('antiaim', 'not enabled', 2)
	end

	vs.enabled = false
	maid.remove('antiaim')
	maid.remove('antiaim_respawn')
	notify('antiaim', 'disabled', 1)
end)

cmd_library.add({'silentaim', 'sa'}, 'silently redirects shots to enemies', {
	{'fov', 'number'},
	{'max_distance', 'number'},
	{'hitchance', 'number'},
	{'target_part', 'string'},
	{'sticky', 'boolean'}
}, function(vstorage, fov, max_distance, hitchance, target_part, sticky)
	if vstorage.enabled then
		return notify('silentaim', 'already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.fov = fov or 90
	vstorage.fov_radius = fov_to_radius(vstorage.fov)
	vstorage.max_distance = max_distance or 500
	vstorage.hitchance = math.clamp(hitchance or 100, 0, 100)
	vstorage.target_part = (target_part or 'head'):lower()
	vstorage.sticky = sticky ~= false

	notify('silentaim', `enabled | fov: {vstorage.fov}° | range: {vstorage.max_distance} | hitchance: {vstorage.hitchance}% | part: {vstorage.target_part} | sticky: {vstorage.sticky}`, 1)

	local sticky_target = nil
	local frame_cache = {tick = 0, target = nil, hitchance_passed = nil}

	local function is_target_valid(char, part, cam_pos, center)
		if not char or not char.Parent or not part or not part.Parent then 
			return false, math.huge 
		end

		local part_pos = part.Position
		if (cam_pos - part_pos).Magnitude > vstorage.max_distance then 
			return false, math.huge 
		end

		local screen, visible = workspace.CurrentCamera:WorldToViewportPoint(part_pos)
		if not visible or screen.Z <= 0 then 
			return false, math.huge 
		end

		local screen_dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
		if screen_dist > vstorage.fov_radius then 
			return false, math.huge 
		end

		if not has_line_of_sight(cam_pos, part_pos, char) then 
			return false, math.huge 
		end

		return true, screen_dist
	end

	local function get_best_target()
		local now = tick()

		if (now - frame_cache.tick) < 0.016 then
			if frame_cache.hitchance_passed == false then return nil end
			return frame_cache.target
		end

		frame_cache.tick = now
		frame_cache.hitchance_passed = math.random(100) <= vstorage.hitchance

		if not frame_cache.hitchance_passed then
			frame_cache.target = nil
			return nil
		end

		local camera = workspace.CurrentCamera
		local center = camera.ViewportSize / 2
		local cam_pos = camera.CFrame.Position

		if vstorage.sticky and sticky_target then
			local part = get_target_part(sticky_target, vstorage.target_part)
			local valid = is_target_valid(sticky_target, part, cam_pos, center)

			if valid then
				frame_cache.target = {character = sticky_target, part = part}
				return frame_cache.target
			end
			sticky_target = nil
		end

		local best = nil
		local best_dist = vstorage.fov_radius

		for _, player in services.players:GetPlayers() do
			if not is_target(player) then continue end

			local char = player.Character
			local part = get_target_part(char, vstorage.target_part)
			if not part then continue end

			local valid, screen_dist = is_target_valid(char, part, cam_pos, center)
			if valid and screen_dist < best_dist then
				best_dist = screen_dist
				best = {character = char, part = part}
			end
		end

		if best then
			sticky_target = best.character
		end

		frame_cache.target = best
		return best
	end

	local mouse = stuff.owner:GetMouse()

	hook_lib.create_hook('silentaim', {
		index = function(self, key)
			if not vstorage.enabled or self ~= mouse then return end

			local target = get_best_target()
			if not target then return end

			local pos = target.part.Position

			if key == 'Hit' then
				return CFrame.new(pos)
			elseif key == 'Target' then
				return target.part
			elseif key == 'X' then
				return (workspace.CurrentCamera:WorldToViewportPoint(pos)).X
			elseif key == 'Y' then
				return (workspace.CurrentCamera:WorldToViewportPoint(pos)).Y
			elseif key == 'UnitRay' then
				local origin = workspace.CurrentCamera.CFrame.Position
				return Ray.new(origin, (pos - origin).Unit)
			end
		end,

		namecall = function(self, ...)
			if not vstorage.enabled or self ~= workspace then return end

			local method = getnamecallmethod()
			local args = {...}
			local cam_pos = workspace.CurrentCamera.CFrame.Position

			if method == 'Raycast' then
				local origin, direction, params = args[1], args[2], args[3]
				if (origin - cam_pos).Magnitude > 15 then return end

				local target = get_best_target()
				if not target then return end

				local new_dir = (target.part.Position - origin).Unit * direction.Magnitude
				return workspace:Raycast(origin, new_dir, params)
			end

			local ray_methods = {
				FindPartOnRay = true,
				FindPartOnRayWithIgnoreList = true,
				FindPartOnRayWithWhitelist = true
			}

			if ray_methods[method] then
				local ray = args[1]
				if (ray.Origin - cam_pos).Magnitude > 15 then return end

				local target = get_best_target()
				if not target then return end

				local new_dir = (target.part.Position - ray.Origin).Unit * ray.Direction.Magnitude
				local new_ray = Ray.new(ray.Origin, new_dir)

				return workspace[method](workspace, new_ray, args[2], args[3], args[4])
			end
		end
	})
end)

cmd_library.add({'unsa', 'unsilentaim'}, 'disables silent aim', {}, function()
	local vs = cmd_library.get_variable_storage('silentaim')
	if not vs.enabled then
		return notify('silentaim', 'not enabled', 2)
	end

	vs.enabled = false
	hook_lib.destroy_hook('silentaim')
	notify('silentaim', 'disabled', 1)
end)

cmd_library.add({'partcontrol', 'pcontrol'}, 'networkownership goes brr', {}, function(vstorage)
	notify('partcontrol', 'fetching all parts, your character will be reset', 1)

	local camera = stuff.rawrbxget(workspace, 'CurrentCamera')
	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	local old_cframe = stuff.rawrbxget(hrp, 'CFrame')

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	humanoid:ChangeState(15)
	stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)

	wait(services.players.RespawnTime + .5)

	stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
	local new_hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	stuff.rawrbxset(new_hrp, 'CFrame', old_cframe)
	stuff.rawrbxset(workspace, 'CurrentCamera', camera)

	task.wait(.8)

	local found_part
	for _, part in workspace:GetDescendants() do
		pcall(function()
			local anchored = stuff.rawrbxget(part, 'Anchored')
			if not anchored and #part:GetConnectedParts() <= 1 and network_check(part) then
				found_part = part
			end
		end)
	end

	if not found_part then
		return notify('partcontrol', 'no controllable parts were found', 2)
	end

	vstorage.enabled = true
	vstorage.part = found_part
	vstorage.part_cancollide = stuff.rawrbxget(vstorage.part, 'CanCollide')

	local animate = stuff.owner_char:WaitForChild('Animate')
	if animate then
		stuff.destroy(animate)
	end

	stuff.rawrbxset(found_part, 'CFrame', stuff.owner_char:GetPivot())
	notify('partcontrol', 'found controllable part', 1)

	local velocity_offset = Vector3.new(14.46262424, 14.46262424, 14.46262424)

	task.spawn(function()
		while task.wait(3) do
			stuff.rawrbxset(found_part, 'Velocity', velocity_offset + Vector3.new(0, math.cos(tick() * 10) / 100, 0))
			stuff.owner_char:PivotTo(stuff.rawrbxget(found_part, 'CFrame'))
			local hum = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
			stuff.rawrbxset(camera, 'CameraSubject', hum)
		end
	end)

	maid.add('partcontrol', services.run_service.Heartbeat, function()
		pcall(function()
			stuff.rawrbxset(workspace, 'Gravity', 0)
			stuff.rawrbxset(workspace, 'FallenPartsDestroyHeight', -9999999)
			stuff.rawrbxset(found_part, 'CanCollide', false)
			stuff.rawrbxset(found_part, 'Velocity', Vector3.zero)

			local old_pos = stuff.rawrbxget(found_part, 'Position')
			local cam_cf = stuff.rawrbxget(camera, 'CFrame')
			stuff.rawrbxset(found_part, 'CFrame', CFrame.lookAt(old_pos, cam_cf * CFrame.new(0, 0, -250).Position))

			if not network_check(found_part) then
				stuff.rawrbxset(found_part, 'Velocity', velocity_offset)
				stuff.owner_char:PivotTo(stuff.rawrbxget(found_part, 'CFrame'))
				local hum = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
				stuff.rawrbxset(camera, 'CameraSubject', hum)
				return
			end

			local in_attack = false
			for _, plr in services.players:GetPlayers() do
				if plr ~= stuff.owner and plr.Character and plr.Character:FindFirstChild('Head') then
					local head = stuff.rawrbxget(stuff.owner_char, 'Head')
					local head_pos = stuff.rawrbxget(head, 'Position')
					local plr_head = stuff.rawrbxget(plr.Character, 'Head')
					local plr_head_pos = stuff.rawrbxget(plr_head, 'Position')

					if (head_pos - plr_head_pos).Magnitude <= 18 then
						in_attack = true
					end
				end
			end

			stuff.rawrbxset(camera, 'CameraSubject', found_part)
			local found_pos = stuff.rawrbxget(found_part, 'Position')
			stuff.owner_char:PivotTo(CFrame.new(found_pos.X, found_pos.Y + (in_attack and 0 or -12), found_pos.Z))

			if not network_check(found_part) then
				notify('partcontrol', 'could not reposition part cframe: partcontrol cancelled', 2)
				maid.remove('partcontrol')
				return
			end

			local offset = get_move_vector(1)
			local current_cf = stuff.rawrbxget(found_part, 'CFrame')
			stuff.rawrbxset(found_part, 'CFrame', current_cf * CFrame.new(offset))
		end)
	end)
end)

cmd_library.add({'unpartcontrol', 'unpcontrol'}, 'disables part control', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('partcontrol')

	if not vstorage.enabled then
		return notify('partcontrol', 'part control not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('partcontrol')

	stuff.rawrbxset(workspace, 'Gravity', 196.2)
	stuff.rawrbxset(workspace, 'FallenPartsDestroyHeight', -500)

	if vstorage.part then
		pcall(function()
			stuff.rawrbxset(vstorage.part, 'CanCollide', vstorage.part_can_collide)
		end)
		vstorage.part = nil
	end

	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(cam, 'CameraSubject', humanoid)

	notify('partcontrol', 'disabled part control', 1)
end)

cmd_library.add({'partstorm', 'pstorm', 'partrain'}, 'rain parts on a player', {
	{'player', 'player'},
	{'intensity', 'number'}
}, function(vstorage, targets, intensity)
	if not targets or #targets == 0 then
		return notify('partstorm', 'player not found', 2)
	end

	local target = targets[1]
	if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
		return notify('partstorm', `{target.Name} has no character`, 2)
	end

	if vstorage.enabled then
		return notify('partstorm', 'partstorm already active, use unpartstorm first', 2)
	end

	vstorage.enabled = true
	vstorage.intensity = intensity or 3
	vstorage.target = target

	notify('partstorm', `raining parts on {target.Name}`, 1)

	local old_cframe = stuff.owner_char:GetPivot()
	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	stuff.rawrbxset(hrp, 'CFrame', stuff.rawrbxget(hrp, 'CFrame'))
	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	stuff.rawrbxset(workspace, 'CurrentCamera', cam)
	task.wait(0.2)

	local parts = {}
	local part_limit = vstorage.intensity * 5

	for _, part in workspace:GetDescendants() do
		if part:IsA('BasePart') then
			local anchored = stuff.rawrbxget(part, 'Anchored')
			if not anchored and #part:GetConnectedParts() < 2 then
				if not part.Parent:FindFirstChildOfClass('Humanoid') and not part.Parent.Parent:FindFirstChildOfClass('Humanoid') then
					if not part:IsDescendantOf(stuff.owner_char) then
						table.insert(parts, part)
						if #parts >= part_limit then break end
					end
				end
			end
		end
	end

	if #parts == 0 then
		vstorage.enabled = false
		return notify('partstorm', 'no parts found for storm', 2)
	end

	notify('partstorm', `found {#parts} parts for storm`, 1)

	maid.add('partstorm_connection', services.run_service.Heartbeat, function()
		if not vstorage.enabled then
			maid.remove('partstorm_connection')
			return
		end

		if not vstorage.target.Character or not vstorage.target.Character:FindFirstChild('HumanoidRootPart') then
			vstorage.enabled = false
			maid.remove('partstorm_connection')
			notify('partstorm', 'target lost, stopping partstorm', 2)
			return
		end

		local target_hrp = stuff.rawrbxget(vstorage.target.Character, 'HumanoidRootPart')
		local target_pos = stuff.rawrbxget(target_hrp, 'Position')

		for i = #parts, 1, -1 do
			local part = parts[i]

			if not part:IsDescendantOf(workspace) then
				table.remove(parts, i)
				continue
			end
			if part.ReceiveAge ~= 0 then
				table.remove(parts, i)
				continue
			end
			local anchored = stuff.rawrbxget(part, 'Anchored')
			if anchored then
				table.remove(parts, i)
				continue
			end

			pcall(function()
				stuff.rawrbxset(part, 'CanCollide', true)
				stuff.rawrbxset(part, 'Velocity', Vector3.new(
					math.random(-50, 50),
					math.random(-100, 300),
					math.random(-50, 50)
					))

				local random_offset = Vector3.new(
					math.random(-20, 20),
					math.random(4, 30),
					math.random(-20, 20)
				)

				stuff.rawrbxset(part, 'CFrame', CFrame.new(target_pos + random_offset))
			end)
		end

		if #parts == 0 then
			vstorage.enabled = false
			maid.remove('partstorm_connection')
			notify('partstorm', 'partstorm ended, no more parts', 1)
		end
	end)
end)

cmd_library.add({'unpartstorm', 'unpstorm', 'unpartrain'}, 'stops the part storm', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('partstorm')

	if not vstorage.enabled then
		return notify('partstorm', 'partstorm is not active', 2)
	end

	vstorage.enabled = false
	maid.remove('partstorm_connection')
	notify('partstorm', 'partstorm stopped', 1)
end)

cmd_library.add({"deletetool"}, "gives you a tool to delete unanchored parts on serverside", {}, function()
	local tool = Instance.new("Tool", stuff.owner:FindFirstChildOfClass("Backpack") )
	stuff.rawrbxset(tool, "Name", "delete")
	stuff.rawrbxset(tool, "RequiresHandle", false)
	stuff.rawrbxset(tool, "CanBeDropped", false)

	maid.add('deletetool_activated', tool.Activated, function()
		if stuff.owner:GetMouse().Target ~= nil then
			if stuff.owner:GetMouse().Target:IsA("Part") or stuff.owner:GetMouse().Target:IsA("MeshPart") or stuff.owner:GetMouse().Target:IsA("UnionOperation") or stuff.owner:GetMouse().Target:IsA("BasePart") then
				local target = stuff.owner:GetMouse().Target
				if target.Anchored == false and network_check(target) == true and #target:GetConnectedParts() == 1 then
					target.CFrame = CFrame.new(target.Position.X, workspace.FallenPartsDestroyHeight + 10 + target.Size.Y, target.Position.Z)
					target.CanCollide = false
					target.Velocity = Vector3.new(0,-20,0)
				else
					if network_check(target) == false and target.Anchored == false and #target:GetConnectedParts() == 1 then
						notify("deletetool", "you must own this part's networkowner to be able to delete it; maybe try reloadnet or getting closer to it", 3)
					end
				end
			end
		end
	end)
end)

cmd_library.add({'partfling', 'pf', 'partf'}, 'flings someone using parts, far more undetectable and works in collisions off', {
	{'player', 'player'},
	{'velocity', 'number'}
}, function(vstorage, targets, vel)
	local velocity = vel or 2500

	local function part_fling(target)
		if not target then return end

		if target == stuff.owner then
			notify('partfling', 'cannot partfling yourself', 2)
			return
		end

		local part = get_closest_part()

		if part == nil then 
			notify('partfling', 'there is nothing to partfling with', 2)
			return 
		end

		if part:IsDescendantOf(stuff.owner_char) then
			notify('partfling', 'cannot use your own character parts for partfling', 2)
			return
		end

		local old_cframe_part = stuff.rawrbxget(part, 'CFrame')
		local old_cf = stuff.owner_char:GetPivot()
		local old_pos = stuff.rawrbxget(part, 'Position')
		local old_anchored = stuff.rawrbxget(part, 'Anchored')
		local old_can_collide = stuff.rawrbxget(part, 'CanCollide')
		local start_tick = tick()

		repeat
			stuff.owner_char:PivotTo(stuff.rawrbxget(part, 'CFrame'))
			services.run_service.RenderStepped:Wait()
		until network_check(part) == true or stuff.sim_range_reset == true or tick() - start_tick >= 5

		if network_check(part) == true then
			notify('partfling', `successfully gained part ownership and used partfling on {target.Name} with velocity {velocity}`, 1)
		else
			if stuff.sim_range_reset == false then
				notify('partfling', 'attempt to gain ownership timed out, consider using reloadnetwork', 2)
				stuff.owner_char:PivotTo(old_cf)
				return
			end
		end

		stuff.owner_char:PivotTo(old_cf)
		local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		humanoid:ChangeState(Enum.HumanoidStateType.Running)

		local target_hrp = target.Character and target.Character:FindFirstChild('HumanoidRootPart')
		if not target_hrp then 
			notify('partfling', `target {target.Name} has no HumanoidRootPart`, 2)
			return 
		end

		local target_original_pos = stuff.rawrbxget(target_hrp, 'Position')
		local fling_start_tick = tick()

		stuff.rawrbxset(part, 'Anchored', false)
		stuff.rawrbxset(part, 'CanCollide', false)
		stuff.rawrbxset(part, 'AssemblyLinearVelocity', Vector3.new(0, velocity * 2, 0))

		local fling_detected = false
		local max_distance_reached = 0
		local lost_ownership_tick = nil

		local function cleanup_part()
			pcall(function()
				stuff.rawrbxset(part, 'Anchored', old_anchored)
				stuff.rawrbxset(part, 'CanCollide', old_can_collide)
				stuff.rawrbxset(part, 'AssemblyLinearVelocity', Vector3.zero)
				stuff.rawrbxset(part, 'Position', old_pos)
				stuff.rawrbxset(part, 'CFrame', old_cframe_part)
			end)
		end

		pcall(function()
			maid.remove('partfling_connection')
		end)

		maid.add('partfling_connection', services.run_service.Heartbeat, function()
			if not target_hrp or not stuff.rawrbxget(target_hrp, 'Parent') then
				maid.remove('partfling_connection')
				cleanup_part()
				notify('partfling', `target {target.Name} no longer exists`, 2)
				return
			end

			local time_elapsed = tick() - fling_start_tick
			local current_pos = stuff.rawrbxget(target_hrp, 'Position')
			local distance_from_original = (current_pos - target_original_pos).Magnitude
			max_distance_reached = math.max(max_distance_reached, distance_from_original)

			if distance_from_original >= 100 and time_elapsed <= 1 then
				fling_detected = true
				maid.remove('partfling_connection')
				cleanup_part()
				notify('partfling', `successfully flung {target.Name} (distance: {math.floor(distance_from_original)} studs in {math.floor(time_elapsed * 100) / 100}s)`, 1)
				return
			end

			if fling_detected then
				maid.remove('partfling_connection')
				cleanup_part()
				return
			end

			if time_elapsed >= 10 then
				maid.remove('partfling_connection')
				cleanup_part()
				if max_distance_reached >= 100 then
					notify('partfling', `successfully flung {target.Name} (max distance: {math.floor(max_distance_reached)} studs)`, 1)
				else
					notify('partfling', `partfling on {target.Name} timed out (max distance: {math.floor(max_distance_reached)} studs)`, 2)
				end
				return
			end

			if network_check(part) ~= true then
				if lost_ownership_tick == nil then
					lost_ownership_tick = tick()
					cleanup_part()
				end

				local time_since_lost = tick() - lost_ownership_tick

				if time_since_lost >= 1 then
					maid.remove('partfling_connection')

					if max_distance_reached >= 100 then
						notify('partfling', `successfully flung {target.Name} (distance: {math.floor(max_distance_reached)} studs, lost ownership)`, 1)
					else
						notify('partfling', `lost ownership of part while flinging {target.Name} (only moved {math.floor(max_distance_reached)} studs)`, 2)
					end
				end
				return
			end

			stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
			stuff.rawrbxset(part, 'Anchored', false)
			stuff.rawrbxset(part, 'CanCollide', false)
			stuff.rawrbxset(part, 'AssemblyLinearVelocity', Vector3.new(0, velocity, 0))
			local character_of_target = target.Character
			local predicted_cf = predict_position(character_of_target)
			if predicted_cf then
				stuff.rawrbxset(part, 'CFrame', predicted_cf)
			end
		end)
	end

	if not targets or #targets == 0 then
		return notify('partfling', 'player not found', 2)
	end

	for _, target in targets do
		part_fling(target)
		task.wait(0.5)
	end
end)

cmd_library.add({'parttrap', 'ptrap', 'trap'}, 'trap them in a cage like a monkey', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('parttrap', 'player not found', 2)
	end

	local function get_closest_part_e(excluded)
		local best_part = nil
		local smallest_magnitude = nil
		local head = stuff.rawrbxget(stuff.owner_char, 'Head')
		local head_pos = stuff.rawrbxget(head, 'Position')

		for _, v in workspace:GetDescendants() do
			if v:IsA('BasePart') then
				local anchored = stuff.rawrbxget(v, 'Anchored')
				if not anchored and not v.Parent:FindFirstChildOfClass('Humanoid') and not v.Parent.Parent:FindFirstChildOfClass('Humanoid') and not v:IsDescendantOf(stuff.owner_char) then
					local v_pos = stuff.rawrbxget(v, 'Position')
					if smallest_magnitude == nil or (head_pos - v_pos).Magnitude < smallest_magnitude then
						if #v:GetConnectedParts() < 2 and not table.find(excluded, v) then
							smallest_magnitude = (head_pos - v_pos).Magnitude
							best_part = v
						end
					end
				end
			end
		end

		return best_part
	end

	local function part_trap(target, number, excluded)
		if not target or not target.Character then return end

		local part = get_closest_part_e(excluded)

		if part == nil then 
			if number == 1 then
				notify('parttrap', 'there is nothing to parttrap with', 2)
			end
			return 
		end

		local old_cframe_part = stuff.rawrbxget(part, 'CFrame')
		local old_cf = stuff.owner_char:GetPivot()

		local start_tick = tick()
		repeat
			stuff.owner_char:PivotTo(stuff.rawrbxget(part, 'CFrame'))
			services.run_service.RenderStepped:Wait()
		until network_check(part) == true or stuff.sim_range_reset == true or tick() - start_tick >= 5

		if network_check(part) ~= true then
			if stuff.sim_range_reset == false then
				if number == 1 then
					notify('parttrap', 'attempt to gain ownership timed out, consider using reloadnetwork', 2)
				end
				stuff.owner_char:PivotTo(old_cf)
				return
			end
		end

		stuff.owner_char:PivotTo(old_cf)
		local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		humanoid:ChangeState(Enum.HumanoidStateType.Running)

		local weld_part1 = target.Character:FindFirstChild('Head')
		if number >= 2 and number ~= 6 then
			if target.Character:FindFirstChild('Torso') then
				weld_part1 = target.Character.Torso
			else
				weld_part1 = target.Character:FindFirstChild('HumanoidRootPart')
			end
		end

		if not weld_part1 then return end

		local part_test = Instance.new('Part', workspace)
		stuff.rawrbxset(part_test, 'Anchored', true)
		stuff.rawrbxset(part_test, 'Size', stuff.rawrbxget(weld_part1, 'Size'))
		stuff.rawrbxset(part_test, 'CFrame', stuff.rawrbxget(weld_part1, 'CFrame'))
		stuff.rawrbxset(part_test, 'Orientation', Vector3.new(0, 90, 0))
		stuff.rawrbxset(part_test, 'Transparency', 1)
		stuff.rawrbxset(part_test, 'CanCollide', false)

		local allowed = true
		local old_part_cframe = nil
		local recursion_done = false

		maid.add(`part_trap_connection_{number}`, services.run_service.Heartbeat, function()
			if not target or not target.Character or not target.Character:IsDescendantOf(game) or not target.Character:FindFirstChild('Humanoid') or stuff.sim_range_reset == true then
				maid.remove('part_trap_follow')
				maid.remove(`part_trap_connection_{number}`)
				pcall(stuff.destroy, part_test)

				maid.add(`removing_trap_connection_{number}`, services.run_service.Heartbeat, function()
					stuff.rawrbxset(part, 'CanCollide', true)
				end)

				task.delay(1, function()
					maid.remove(`removing_trap_connection_{number}`)
				end)
				return
			end

			local target_hum = stuff.rawrbxget(target.Character, 'Humanoid')
			local health = stuff.rawrbxget(target_hum, 'Health')
			if health <= 1 then
				maid.remove('part_trap_follow')
				maid.remove(`part_trap_connection_{number}`)
				pcall(stuff.destroy, part_test)
				return
			end

			stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)

			local move_dir = stuff.rawrbxget(target_hum, 'MoveDirection')
			local move_magnitude = move_dir.Magnitude

			if move_magnitude > 0.1 and allowed == true then
				local part_test_cf = stuff.rawrbxget(part_test, 'CFrame')

				if number == 1 then
					stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 15, 0))
				elseif number == 2 then
					stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 15, -1.5))
				elseif number == 3 then
					stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 15, 1.5))
				elseif number == 4 then
					stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(-1.5, 15, 0))
				elseif number == 5 then
					stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(1.5, 15, 0))
				elseif number >= 6 then
					stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 15, 0))
				end
			else
				if allowed == true then
					stuff.rawrbxset(part, 'Velocity', Vector3.new(14.46262424, 14.46262424, 14.46262424) + Vector3.new(0, math.cos(tick() * 10) / 100, 0))

					local part_test_cf = stuff.rawrbxget(part_test, 'CFrame')

					if number == 1 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 2, 0))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(0, 0, 0))
					elseif number == 2 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 0.75, -1.75))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(90, 90, 0))
					elseif number == 3 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 0.5, 1.75))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(90, 90, 0))
					elseif number == 4 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(-2, 0.75, 0))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(90, 0, 0))
					elseif number == 5 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(1.95, 0.75, 0))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(90, 0, 0))
					elseif number == 6 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, 2, 0))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(0, 90, 0))
					elseif number == 7 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, -2, 0))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(0, 90, 0))
					elseif number == 8 then
						stuff.rawrbxset(part, 'CFrame', part_test_cf * CFrame.new(0, -2, 0))
						stuff.rawrbxset(part, 'Orientation', Vector3.new(0, 0, 0))
					end

					old_part_cframe = stuff.rawrbxget(part, 'CFrame')

					if not recursion_done and number < 8 then
						recursion_done = true
						table.insert(excluded, part)
						part_trap(target, number + 1, excluded)
					end

					allowed = false
				else
					stuff.rawrbxset(part, 'CFrame', old_part_cframe)
					stuff.rawrbxset(part, 'Velocity', Vector3.new(14.46262424, 14.46262424, 14.46262424) + Vector3.new(0, math.cos(tick() * 10) / 100, 0))
					stuff.rawrbxset(part, 'CanCollide', false)
				end
			end

			if part_test and weld_part1 then
				pcall(function()
					stuff.rawrbxset(part_test, 'CFrame', stuff.rawrbxget(weld_part1, 'CFrame'))
				end)
			end
		end)
	end

	for _, target in targets do
		notify('parttrap', `attempted trap on {target.Name}`, 1)
		part_trap(target, 1, {})
		task.wait(0.5)
	end
end)


cmd_library.add({'flingaura', 'faura', 'fa'}, 'fling nearby players with parts', {
	{'radius', 'number'},
	{'torso_mode', 'boolean'}
}, function(vstorage, radius, torso_mode)
	radius = radius or 50

	notify('flingaura', 'fetching all parts, your character will be reset', 1)

	local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	local old_cframe = stuff.rawrbxget(hrp, 'CFrame')
	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')

	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	humanoid:ChangeState(15)
	stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
	task.wait(services.players.RespawnTime + 0.5)

	stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
	local new_hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
	stuff.rawrbxset(new_hrp, 'CFrame', old_cframe)
	stuff.rawrbxset(workspace, 'CurrentCamera', cam)
	task.wait(0.2)

	local parts = {}
	local part_index = 1

	local r = false
	maid.add('flingaura_died', stuff.owner_char.Humanoid.Died, function()
		if r then return end
		r = true
		cmd_library.execute('unflingaura')
	end)

	maid.add('flingaura_char_added', stuff.owner.CharacterAdded, function()
		if r then return end
		r = true
		cmd_library.execute('unflingaura')
	end)

	local is_player_part = function(part)
		for _, plr in services.players:GetPlayers() do
			if plr.Character and plr.Character:IsAncestorOf(part) then
				return true
			end
		end
		return false
	end

	local is_part = function(part)
		local anchored = stuff.rawrbxget(part, 'Anchored')
		if anchored or is_player_part(part) or part:IsDescendantOf(stuff.owner_char) then
			return false
		end
		if part.Parent ~= workspace and (part.Parent:FindFirstChildOfClass('Humanoid') or part.Parent.Parent and part.Parent.Parent:FindFirstChildOfClass('Humanoid')) then
			return false
		end
		return #part:GetConnectedParts() < 2
	end

	for _, part in workspace:GetDescendants() do
		if part:IsA('BasePart') and is_part(part) then
			table.insert(parts, part)
		end
	end

	local desc_added_conn = workspace.DescendantAdded:Connect(function(part)
		if part:IsA('BasePart') and is_part(part) then
			table.insert(parts, part)
		end
	end)

	vstorage.fling_aura_conn = desc_added_conn

	task.wait(1)

	maid.add('fling_aura', services.run_service.Heartbeat, function(dt)
		if not stuff.owner_char or not new_hrp:IsDescendantOf(workspace) then
			maid.remove('fling_aura')
			desc_added_conn:Disconnect()
			return
		end

		local owner_pos = stuff.rawrbxget(new_hrp, 'Position')
		local nearby_targets = {}

		for _, player in services.players:GetPlayers() do
			if player ~= stuff.owner and player.Character and player.Character:FindFirstChild('HumanoidRootPart') then
				local target_hrp = player.Character.HumanoidRootPart
				local target_pos = stuff.rawrbxget(target_hrp, 'Position')
				local distance = (target_pos - owner_pos).Magnitude

				if distance <= radius then
					local predicted_cf = predict_position(player)
					table.insert(nearby_targets, {player = player, hrp = target_hrp, predicted_cf = predicted_cf})
				end
			end
		end

		if #nearby_targets == 0 then
			return end

		for i = #parts, 1, -1 do
			local part = parts[i]

			if not part:IsDescendantOf(game) then
				table.remove(parts, i)
				continue
			end

			pcall(function()
				if part.ReceiveAge ~= 0 then
					return end
				local anchored = stuff.rawrbxget(part, 'Anchored')
				if anchored then
					return end

				stuff.rawrbxset(part, 'CanCollide', false)
				stuff.rawrbxset(part, 'Velocity', Vector3.new(0, 500000000000, 0))

				local target = nearby_targets[(part_index % #nearby_targets) + 1]

				if not torso_mode then
					stuff.rawrbxset(part, 'CFrame', target.predicted_cf)
				else
					local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
					if humanoid then
						humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
						stuff.rawrbxset(humanoid, 'Sit', true)
					end
					local offset_cframe = target.predicted_cf * CFrame.new(0, 0, -(17 + part.Size.Magnitude))
					stuff.rawrbxset(part, 'CFrame', offset_cframe)
					stuff.owner_char:PivotTo(offset_cframe)
				end

				part_index = part_index + 1
			end)
		end
	end)
end)

cmd_library.add({'unflingaura', 'unfaura', 'unfa'}, 'stop fling aura', {}, function(vstorage)
	maid.remove('fling_aura')
	maid.remove('flingaura_died')
	maid.remove('flingaura_char_added')
	if vstorage.fling_aura_conn then
		vstorage.fling_aura_conn:Disconnect()
		vstorage.fling_aura_conn = nil
	end
	notify('unflingaura', 'fling aura stopped', 1)
end)

cmd_library.add({'partwalkfling', 'pwalkfling', 'partwalkf', 'pwalkf', 'pwf'}, 'partfling on walkfling', {
	{'player', 'player'},
	{'torso_mode', 'boolean'},
	{'orbit_closer', 'boolean'},
}, function(vstorage, targets, torso_mode,orbit_closer)
	if not targets or #targets == 0 then
		targets = {stuff.owner}
	end

	notify('partwalkfling', 'fetching all parts, your character will be reset', 1)

	for _, target in targets do
		local hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
		local old_cframe = stuff.rawrbxget(hrp, 'CFrame')
		local cam = stuff.rawrbxget(workspace, 'CurrentCamera')

		local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
		humanoid:ChangeState(15)
		stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
		task.wait(services.players.RespawnTime + 0.5)

		if not target.Character or not target.Character:FindFirstChild('HumanoidRootPart') then
			notify('partwalkfling', `{target.Name} has no character`, 2)
			continue
		end

		local target_hrp = stuff.rawrbxget(target.Character, 'HumanoidRootPart')
		stuff.rawrbxset(stuff.owner, 'SimulationRadius', 1000)
		local new_hrp = stuff.rawrbxget(stuff.owner_char, 'HumanoidRootPart')
		stuff.rawrbxset(new_hrp, 'CFrame', old_cframe)
		stuff.rawrbxset(workspace, 'CurrentCamera', cam)
		task.wait(0.2)

		local r = false
		maid.add('partwalkfling_died', target.Character.Humanoid.Died, function()
			if r then return end
			r = true
			cmd_library.execute('unpartwalkfling')
		end)

		maid.add('partwalkfling_char_added', target.CharacterAdded, function()
			if r then return end
			r = true
			cmd_library.execute('unpartwalkfling')
		end)

		local parts = {}
		local cycle_duration = 3
		local distance = 18
		if orbit_closer == true then
			distance = 8
		end
		local cycle_progress = 0

		local is_player_part = function(part)
			for _, plr in services.players:GetPlayers() do
				if plr.Character and plr.Character:IsAncestorOf(part) then
					return true
				end
			end
			return false
		end

		local is_part = function(part)
			local anchored = stuff.rawrbxget(part, 'Anchored')
			if anchored or is_player_part(part) or part:IsDescendantOf(stuff.owner_char) then
				return false
			end
			if part.Parent ~= workspace and (part.Parent:FindFirstChildOfClass('Humanoid') or part.Parent.Parent and part.Parent.Parent:FindFirstChildOfClass('Humanoid')) then
				return false
			end
			return #part:GetConnectedParts() < 2
		end

		for _, part in workspace:GetDescendants() do
			if part:IsA('BasePart') and is_part(part) then
				table.insert(parts, part)
			end
		end

		local desc_added_conn = workspace.DescendantAdded:Connect(function(part)
			if part:IsA('BasePart') and is_part(part) then
				table.insert(parts, part)
			end
		end)

		vstorage.partwalkfling_conn = desc_added_conn

		task.wait(1)

		maid.add('part_walkfling_'..target.Name, services.run_service.Heartbeat, function(dt)
			if not target.Character or not target_hrp:IsDescendantOf(workspace) or not target:IsDescendantOf(game) then
				maid.remove('part_walkfling_'..target.Name)
				desc_added_conn:Disconnect()
				return
			end

			for i = #parts, 1, -1 do
				local part = parts[i]

				if not part:IsDescendantOf(game) then
					table.remove(parts, i)
					continue
				end

				pcall(function()
					if part.ReceiveAge ~= 0 then return end
					local anchored = stuff.rawrbxget(part, 'Anchored')
					if anchored then return end

					stuff.rawrbxset(part, 'CanCollide', false)
					stuff.rawrbxset(part, 'Velocity', Vector3.new(0, 500000000000, 0))

					local target_hrp_pos = stuff.rawrbxget(target_hrp, 'Position')

					if not torso_mode then
						cycle_progress = (cycle_progress + dt / cycle_duration) % 1
						local alpha = 2 * math.pi * cycle_progress
						stuff.rawrbxset(part, 'CFrame', CFrame.Angles(0, alpha, 0) * CFrame.new(0, 0, distance + part.Size.Magnitude) + target_hrp_pos)
					else
						if target == stuff.owner then
							stuff.rawrbxset(part, 'CFrame', stuff.rawrbxget(target_hrp, 'CFrame'))
						else
							local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
							if humanoid then
								humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
								stuff.rawrbxset(humanoid, 'Sit', true)
							end
							local target_hrp_cf = stuff.rawrbxget(target_hrp, 'CFrame')
							local offset_cframe = target_hrp_cf * CFrame.new(0, 0, -(17 + part.Size.Magnitude))
							stuff.rawrbxset(part, 'CFrame', offset_cframe)
							stuff.owner_char:PivotTo(offset_cframe)
						end
					end
				end)
			end
		end)
	end
end)

cmd_library.add({'unpartwalkfling', 'unpwalkfling', 'unpartwalkf', 'unpwalkf', 'unpwf'}, 'stop partwalkfling', {}, function(vstorage)
	for _, player in services.players:GetPlayers() do
		maid.remove('part_walkfling_'..player.Name)
	end

	maid.remove('partwalkfling_died')
	maid.remove('partwalkfling_char_added')

	if vstorage.partwalkfling_conn then
		vstorage.partwalkfling_conn:Disconnect()
		vstorage.partwalkfling_conn = nil
	end

	notify('unpartwalkfling', 'partwalkfling stopped', 1)
end)

-- c6: visual

cmd_library.add({'fullbright', 'fb'}, 'removes darkness', {}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		notify('fullbright', 'fullbright enabled', 1)

		vstorage.original_ambient = stuff.rawrbxget(services.lighting, 'Ambient')
		vstorage.original_brightness = stuff.rawrbxget(services.lighting, 'Brightness')
		vstorage.original_outdoor_ambient = stuff.rawrbxget(services.lighting, 'OutdoorAmbient')

		stuff.rawrbxset(services.lighting, 'Ambient', Color3.new(1, 1, 1))
		stuff.rawrbxset(services.lighting, 'Brightness', 2)
		stuff.rawrbxset(services.lighting, 'OutdoorAmbient', Color3.new(1, 1, 1))

		maid.add('fullbright', services.lighting.ChildAdded, function(child)
			if vstorage.enabled then
				if child:IsA('BloomEffect') or child:IsA('BlurEffect') or child:IsA('ColorCorrectionEffect') or child:IsA('SunRaysEffect') then
					stuff.rawrbxset(child, 'Enabled', false)
				end
			end
		end)

		for _, effect in services.lighting:GetChildren() do
			if effect:IsA('BloomEffect') or effect:IsA('BlurEffect') or effect:IsA('ColorCorrectionEffect') or effect:IsA('SunRaysEffect') then
				stuff.rawrbxset(effect, 'Enabled', false)
			end
		end
	else
		notify('fullbright', 'fullbright disabled', 1)
		maid.remove('fullbright')

		stuff.rawrbxset(services.lighting, 'Ambient', vstorage.original_ambient)
		stuff.rawrbxset(services.lighting, 'Brightness', vstorage.original_brightness)
		stuff.rawrbxset(services.lighting, 'OutdoorAmbient', vstorage.original_outdoor_ambient)
	end
end)

cmd_library.add({'setuiasset', 'uiasset'}, 'change the ui asset id', {{'asset_id', 'string'}}, function(storage, asset_id)
	if not asset_id then
		notify('config', 'please provide an asset id', 3)
		return
	end

	if tonumber(asset_id) then
		asset_id = 'rbxassetid://' .. asset_id
	elseif not asset_id:match('^rbxassetid://') then
		asset_id = 'rbxassetid://' .. asset_id:gsub('%D', '')
	end

	local success, result = pcall(function()
		return game:GetObjects(asset_id)[1]
	end)

	if success and result then
		config.set('ui_asset', asset_id)
		notify('config', `ui asset set to {asset_id}. new ui will be applied on the next run`, 1)
	else
		notify('config', 'invalid asset id or failed to load', 2)
	end
end)

cmd_library.add({'resetuiasset', 'defaultui'}, 'reset ui asset to default', {}, function(storage)
	config.reset('ui_asset')
	notify('config', 'ui asset reset to default. new ui will be applied on the next run', 2)
end)

cmd_library.add({'getuiasset', 'currentui'}, 'get the current ui asset id', {}, function(storage)
	local asset = config.get('ui_asset') or config.default_settings.ui_asset
	notify('config', `current ui asset: {asset}`, 1)
end)

cmd_library.add({'btracers', 'bullettracers'}, 'enables bullet tracers when shooting', {
	{'color', 'color'},
	{'thickness', 'number'},
	{'duration', 'number'}
}, function(vstorage, color, thickness, duration)
	if vstorage.enabled then
		return notify('btracers', 'already enabled, use unbtracers to disable', 2)
	end

	vstorage.enabled = true
	vstorage.color = color or Color3.fromRGB(176, 126, 215)
	vstorage.thickness = math.clamp(thickness or 0.05, 0.02, 3)
	vstorage.duration = math.clamp(duration or 1, 0.1, 60)
	vstorage.fade_time = .5

	local muzzle_names = {
		'muzzle', 'flash', 'firepoint', 'fire', 'nozzle', 
		'barrel', 'tip', 'gunpoint', 'shootpoint', 'muzzleflash',
		'firemuzzle', 'gunfire', 'shootpart'
	}

	local function find_muzzle(tool)
		for _, descendant in tool:GetDescendants() do
			local name_lower = descendant.Name:lower()
			for _, muzzle_name in muzzle_names do
				if name_lower:find(muzzle_name, 1, true) then
					if descendant:IsA('Attachment') then
						return descendant.WorldPosition
					elseif descendant:IsA('BasePart') then
						return descendant.Position
					end
				end
			end
		end
		return nil
	end

	local function get_tool_front(tool)
		local parts = {}
		for _, descendant in tool:GetDescendants() do
			if descendant:IsA('BasePart') then
				table.insert(parts, descendant)
			end
		end

		if #parts == 0 then return nil end

		local camera = workspace.CurrentCamera
		local look_direction = camera.CFrame.LookVector

		local furthest_part = nil
		local furthest_dot = -math.huge

		for _, part in parts do
			local to_part = (part.Position - camera.CFrame.Position).Unit
			local dot = to_part:Dot(look_direction)
			if dot > furthest_dot then
				furthest_dot = dot
				furthest_part = part
			end
		end

		if furthest_part then
			local cf = furthest_part.CFrame
			local size = furthest_part.Size
			return (cf * CFrame.new(0, 0, -size.Z / 2)).Position
		end

		return nil
	end

	local function get_start_position()
		local character = stuff.owner_char
		if not character then return workspace.CurrentCamera.CFrame.Position end

		local tool = character:FindFirstChildOfClass('Tool')
		if not tool then return workspace.CurrentCamera.CFrame.Position end

		local muzzle_pos = find_muzzle(tool)
		if muzzle_pos then return muzzle_pos end

		local front_pos = get_tool_front(tool)
		if front_pos then return front_pos end

		return workspace.CurrentCamera.CFrame.Position
	end

	local function trace(start_pos, end_pos)
		local distance = (end_pos - start_pos).Magnitude
		if distance < 0.1 then return end

		local cylinder = Instance.new('Part')
		cylinder.Name = 'tracer'
		cylinder.Shape = Enum.PartType.Cylinder
		cylinder.Material = Enum.Material.Neon
		cylinder.Color = vstorage.color
		cylinder.Size = Vector3.new(distance, vstorage.thickness, vstorage.thickness)
		cylinder.Anchored = true
		cylinder.CanCollide = false
		cylinder.CastShadow = false
		cylinder.Transparency = 0

		local midpoint = (start_pos + end_pos) / 2
		cylinder.CFrame = CFrame.lookAt(midpoint, end_pos) * CFrame.Angles(0, math.rad(90), 0)
		cylinder.Parent = workspace.Terrain

		local highlight = Instance.new('Highlight')
		local h, s, v = vstorage.color:ToHSV()
		highlight.FillColor = Color3.fromHSV(h, s, v * 0.5)
		highlight.FillTransparency = 0
		highlight.OutlineTransparency = 1
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Adornee = cylinder
		highlight.Parent = services.core_gui

		task.delay(vstorage.duration, function()
			local tween_info = TweenInfo.new(vstorage.fade_time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local tween = services.tween_service:Create(cylinder, tween_info, {
				Size = Vector3.new(distance, 0, 0)
			})

			tween:Play()

			tween.Completed:Once(function()
				stuff.destroy(cylinder)
				stuff.destroy(highlight)
			end)
		end)
	end

	local function on_click()
		if not vstorage.enabled then return end

		local character = stuff.owner_char
		if not character then return end

		local camera = workspace.CurrentCamera
		local mouse_location = services.user_input_service:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse_location.X, mouse_location.Y)

		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {character}
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.IgnoreWater = true

		local start_pos = get_start_position()
		local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
		local end_pos = result and result.Position or (ray.Origin + ray.Direction * 500)

		task.spawn(trace, start_pos, end_pos)
	end

	maid.add('btracers_click', stuff.owner:GetMouse().Button1Down, on_click)

	notify('btracers', `enabled | thickness: {vstorage.thickness} | duration: {vstorage.duration}s`, 1)
end)

cmd_library.add({'unbtracers', 'unbullettracers', 'untracers'}, 'disables bullet tracers', {}, function(vstorage)
	if not vstorage.enabled then
		return notify('btracers', 'not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('btracers_click')

	for _, part in workspace:GetChildren() do
		if part.Name == 'BulletTracer' then
			part:Destroy()
		end
	end

	notify('btracers', 'disabled', 1)
end)

cmd_library.add({'hitsound', 'hitmarker', 'hs'}, 'plays a sound when hitting a player', {
	{'sound_id', 'string'},
	{'volume', 'number'},
	{'pitch', 'number'}
}, function(vstorage, sound_id, volume, pitch)
	if vstorage.enabled then
		return notify('hitsound', 'already enabled, use unhitsound to disable', 2)
	end

	vstorage.enabled = true
	vstorage.sound_id = sound_id or 'rbxassetid://97643101798871'
	vstorage.volume = math.clamp(volume or 3, 0.1, 2)
	vstorage.pitch = math.clamp(pitch or 1, 0.5, 2)

	local function is_player_part(part)
		if not part then return false end

		local character = part:FindFirstAncestorOfClass('Model')
		if not character then return false end

		local humanoid = character:FindFirstChildOfClass('Humanoid')
		if not humanoid then return false end

		local player = services.players:GetPlayerFromCharacter(character)
		if not player then return false end

		if player == stuff.owner then return false end

		return true, player
	end

	local function play_hit_sound()
		local sound = Instance.new('Sound')
		sound.SoundId = vstorage.sound_id
		sound.Volume = vstorage.volume
		sound.PlaybackSpeed = vstorage.pitch * (0.95 + math.random() * 0.1)
		sound.Parent = services.sound_service
		sound.PlayOnRemove = true
		pcall(stuff.destroy, sound)
	end

	local function on_click()
		if not vstorage.enabled then return end

		local character = stuff.owner_char
		if not character then return end

		local camera = workspace.CurrentCamera
		local mouse_location = services.user_input_service:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse_location.X, mouse_location.Y)

		local params = RaycastParams.new()
		params.FilterDescendantsInstances = {character}
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.IgnoreWater = true

		local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)

		if result and result.Instance then
			local hit, player = is_player_part(result.Instance)
			if hit then
				play_hit_sound()
			end
		end
	end

	maid.add('hitsound_click', stuff.owner:GetMouse().Button1Down, on_click)

	notify('hitsound', `enabled | sound: {vstorage.sound_id} | volume: {vstorage.volume} | pitch: {vstorage.pitch}`, 1)
end)

cmd_library.add({'unhitsound', 'unhitmarker', 'unhs'}, 'disables hit sound', {}, function(vstorage)
	if not vstorage.enabled then
		return notify('hitsound', 'not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('hitsound_click')

	notify('hitsound', 'disabled', 1)
end)

cmd_library.add({'xray'}, 'makes walls transparent', {
	{'transparency', 'number'}
}, function(vstorage)
	vstorage.enabled = not vstorage.enabled

	if vstorage.enabled then
		vstorage.original_transparency = {}
		notify('xray', 'xray enabled', 1)

		for _, part in workspace:GetDescendants() do
			if part:IsA('BasePart') and not part:IsDescendantOf(stuff.owner.Character) and part.Transparency < 1 then
				vstorage.original_transparency[part] = stuff.rawrbxget(part, 'Transparency')
				stuff.rawrbxset(part, 'Transparency', 0.7)
			end
		end

		maid.add('xray_descendant', workspace.DescendantAdded, function(descendant)
			if vstorage.enabled and descendant:IsA('BasePart') and not descendant:IsDescendantOf(stuff.owner.Character) then
				task.wait()
				if descendant.Transparency < 1 then
					vstorage.original_transparency[descendant] = stuff.rawrbxget(descendant, 'Transparency')
					stuff.rawrbxset(descendant, 'Transparency', 0.7)
				end
			end
		end)
	else
		notify('xray', 'xray disabled', 1)
		maid.remove('xray_descendant')

		for part, original_transparency in vstorage.original_transparency or {} do
			if part and part.Parent then
				stuff.rawrbxset(part, 'Transparency', original_transparency)
			end
		end

		vstorage.original_transparency = {}
	end
end)

cmd_library.add({'crosshair', 'cross', 'xhair'}, 'custom crosshair (styles: cross, dot, circle, crossdot, square, diamond)', {
	{'style', 'string'},
	{'size', 'number'},
	{'thickness', 'number'},
	{'gap', 'number'},
	{'color', 'color'},
	{'outline', 'boolean'}
}, function(vstorage, style, size, thickness, gap, color, outline)
	if vstorage.enabled then
		cmd_library.execute('uncrosshair')
	end

	vstorage.enabled = true
	vstorage.style = (style or 'cross'):lower()
	vstorage.size = math.clamp(size or 10, 1, 100)
	vstorage.thickness = math.clamp(thickness or 2, 1, 10)
	vstorage.gap = math.clamp(gap or 4, 0, 50)
	vstorage.color = color or Color3.fromRGB(176, 126, 215)
	vstorage.outline = outline ~= false
	vstorage.drawings = {}

	local valid_styles = {
		cross = true,
		dot = true,
		circle = true,
		crossdot = true,
		square = true,
		triangle = true,
		diamond = true
	}

	if not valid_styles[vstorage.style] then
		vstorage.enabled = false
		return notify('crosshair', `invalid style '{vstorage.style}'. valid: cross, dot, circle, crossdot, square, diamond`, 2)
	end

	local function line(from, to, is_outline)
		local line = Drawing.new('Line')
		line.From = from
		line.To = to
		line.Thickness = is_outline and vstorage.thickness + 2 or vstorage.thickness
		line.Color = is_outline and Color3.new(0, 0, 0) or vstorage.color
		line.Transparency = is_outline and 0.5 or 1
		line.Visible = true
		table.insert(vstorage.drawings, line)
		return line
	end

	local function circle(pos, radius, filled, is_outline)
		local circle = Drawing.new('Circle')
		circle.Position = pos
		circle.Radius = is_outline and radius + 1 or radius
		circle.Filled = filled
		circle.Thickness = filled and 0 or (is_outline and vstorage.thickness + 2 or vstorage.thickness)
		circle.Color = is_outline and Color3.new(0, 0, 0) or vstorage.color
		circle.Transparency = is_outline and 0.5 or 1
		circle.NumSides = 32
		circle.Visible = true
		table.insert(vstorage.drawings, circle)
		return circle
	end

	local function square(pos, size, filled, is_outline)
		local square = Drawing.new('Square')
		local half = size / 2
		square.Position = Vector2.new(pos.X - half, pos.Y - half)
		square.Size = Vector2.new(size, size)
		square.Filled = filled
		square.Thickness = filled and 0 or (is_outline and vstorage.thickness + 2 or vstorage.thickness)
		square.Color = is_outline and Color3.new(0, 0, 0) or vstorage.color
		square.Transparency = is_outline and 0.5 or 1
		square.Visible = true
		table.insert(vstorage.drawings, square)
		return square
	end

	local function build_crosshair(center)
		for _, drawing in vstorage.drawings do
			if drawing.Remove then drawing:Remove() end
		end
		table.clear(vstorage.drawings)

		if vstorage.style == 'cross' or vstorage.style == 'crossdot' then
			local lines = {
				{Vector2.new(center.X, center.Y - vstorage.gap - vstorage.size), Vector2.new(center.X, center.Y - vstorage.gap)},
				{Vector2.new(center.X, center.Y + vstorage.gap), Vector2.new(center.X, center.Y + vstorage.gap + vstorage.size)},
				{Vector2.new(center.X - vstorage.gap - vstorage.size, center.Y), Vector2.new(center.X - vstorage.gap, center.Y)},
				{Vector2.new(center.X + vstorage.gap, center.Y), Vector2.new(center.X + vstorage.gap + vstorage.size, center.Y)}
			}

			for _, data in lines do
				if vstorage.outline then
					line(data[1], data[2], true)
				end
				line(data[1], data[2], false)
			end

			if vstorage.style == 'crossdot' then
				if vstorage.outline then
					circle(center, vstorage.thickness, true, true)
				end
				circle(center, vstorage.thickness, true, false)
			end

		elseif vstorage.style == 'dot' then
			if vstorage.outline then
				circle(center, vstorage.size / 2, true, true)
			end
			circle(center, vstorage.size / 2, true, false)

		elseif vstorage.style == 'circle' then
			if vstorage.outline then
				circle(center, vstorage.size, false, true)
			end
			circle(center, vstorage.size, false, false)

		elseif vstorage.style == 'square' then
			if vstorage.outline then
				square(center, vstorage.size, false, true)
			end
			square(center, vstorage.size, false, false)

		elseif vstorage.style == 'diamond' then
			local half = vstorage.size / 2
			local points = {
				{Vector2.new(center.X, center.Y - half), Vector2.new(center.X + half, center.Y)},
				{Vector2.new(center.X + half, center.Y), Vector2.new(center.X, center.Y + half)},
				{Vector2.new(center.X, center.Y + half), Vector2.new(center.X - half, center.Y)},
				{Vector2.new(center.X - half, center.Y), Vector2.new(center.X, center.Y - half)}
			}

			for _, data in points do
				if vstorage.outline then
					line(data[1], data[2], true)
				end
				line(data[1], data[2], false)
			end
		end
	end

	vstorage.build = build_crosshair

	local gui_inset = services.gui_service:GetGuiInset()
	local viewport = workspace.CurrentCamera.ViewportSize
	local center = Vector2.new(viewport.X / 2, (viewport.Y / 2) - gui_inset.Y)

	build_crosshair(center)
	vstorage.last_viewport = viewport

	maid.add('crosshair_update', services.run_service.RenderStepped, function()
		if not vstorage.enabled then return end

		local new_viewport = workspace.CurrentCamera.ViewportSize
		if new_viewport ~= vstorage.last_viewport then
			vstorage.last_viewport = new_viewport
			local new_center = Vector2.new(new_viewport.X / 2, (new_viewport.Y / 2) - gui_inset.Y)
			build_crosshair(new_center)
		end
	end)

	notify('crosshair', `enabled | style: {vstorage.style} | size: {vstorage.size} | gap: {vstorage.gap}`, 1)
end)

cmd_library.add({'uncrosshair', 'uncross', 'unxhair'}, 'disables crosshair', {}, function()
	local vs = cmd_library.get_variable_storage('crosshair')
	if not vs or not vs.enabled then
		return notify('crosshair', 'not enabled', 2)
	end

	vs.enabled = false

	for _, drawing in vs.drawings or {} do
		if drawing.Remove then drawing:Remove() end
	end
	table.clear(vs.drawings)

	maid.remove('crosshair_update')

	notify('crosshair', 'disabled', 1)
end)

cmd_library.add({'esp', 'playeresp'}, 'toggles player esp', {
	{'color', 'color3', 'optional'},
	{'box', 'boolean', 'optional'},
	{'highlight', 'boolean', 'optional'},
	{'name', 'boolean', 'optional'},
	{'distance', 'boolean', 'optional'},
	{'health', 'boolean', 'optional'},
	{'tool', 'boolean', 'optional'}
}, function(vstorage, color, box, highlight, name, distance, health, tool)
	vstorage.enabled = not vstorage.enabled
	vstorage.frames = vstorage.frames or {}
	vstorage.highlights = vstorage.highlights or {}

	if color then vstorage.color = color end
	vstorage.color = vstorage.color or Color3.fromRGB(176, 126, 215)

	vstorage.opts = vstorage.opts or { box = true, highlight = true, name = true, dist = true, health = true, tool = true }

	if box ~= nil then vstorage.opts.box = box end
	if highlight ~= nil then vstorage.opts.highlight = highlight end
	if name ~= nil then vstorage.opts.name = name end
	if distance ~= nil then vstorage.opts.dist = distance end
	if health ~= nil then vstorage.opts.health = health end
	if tool ~= nil then vstorage.opts.tool = tool end

	if vstorage.enabled then
		if not vstorage.screen_gui or not vstorage.screen_gui.Parent then
			vstorage.screen_gui = esp_gui_()
			stuff.rawrbxset(vstorage.screen_gui, 'Name', 'player_esp_gui')
		end
		notify('esp', 'player esp enabled', 1)
	else
		cleanup_esp(vstorage)
		notify('esp', 'player esp disabled', 1)
	end
end)

maid.add('player_esp_update', services.run_service.RenderStepped, function()
	local vstorage = cmd_library.get_variable_storage('esp')
	if not vstorage or not vstorage.enabled then return end
	if not vstorage.screen_gui or not vstorage.screen_gui.Parent then return end

	local camera = workspace.CurrentCamera
	local active = {}
	local opts = vstorage.opts
	local is_team_color = vstorage.color == 'team'

	for _, plr in services.players:GetPlayers() do
		if plr == stuff.owner or not plr.Character then continue end

		local char = plr.Character
		local hrp = char:FindFirstChild('HumanoidRootPart')
		local humanoid = char:FindFirstChildOfClass('Humanoid')
		if not hrp then continue end

		active[plr] = true

		local hrp_pos = stuff.rawrbxget(hrp, 'Position')
		local _, on_screen = camera:WorldToViewportPoint(hrp_pos)

		local esp_frame = vstorage.frames[plr]
		local highlight = vstorage.highlights[plr]

		if not on_screen then
			if esp_frame then stuff.rawrbxset(esp_frame, 'Visible', false) end
			if highlight then stuff.rawrbxset(highlight, 'Enabled', false) end
			continue
		end

		local esp_color = vstorage.color
		if is_team_color and plr.Team then
			esp_color = plr.Team == stuff.owner.Team and Color3.fromRGB(143, 255, 130) or Color3.fromRGB(255, 130, 130)
		else
			esp_color = Color3.fromRGB(176, 126, 215)
		end

		local cf, size = char:GetBoundingBox()
		local box_width, box_height, box_center_x, box_center_y = get_bounding_box_screen(camera, cf, size)

		if opts.box then
			if not esp_frame or not esp_frame.Parent then
				if esp_frame then pcall(stuff.destroy, esp_frame) end
				esp_frame = esp_frame_(vstorage.screen_gui)
				vstorage.frames[plr] = esp_frame
			end

			local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
			local dist = opts.dist and owner_hrp and math.floor((stuff.rawrbxget(owner_hrp, 'Position') - hrp_pos).Magnitude) or nil
			local health_data = opts.health and humanoid and get_health_data(humanoid) or nil

			local tool_names = nil
			if opts.tool then
				tool_names = {}
				for _, t in char:GetChildren() do
					if t:IsA('Tool') then
						table.insert(tool_names, stuff.rawrbxget(t, 'Name'))
					end
				end
				tool_names = #tool_names > 0 and table.concat(tool_names, '\n') or nil
			end

			local display_name = opts.name and plr.Name or nil

			update_esp_frame(esp_frame, box_width, box_height, box_center_x, box_center_y, esp_color, display_name, dist, health_data, tool_names, true)
		elseif esp_frame then
			stuff.rawrbxset(esp_frame, 'Visible', false)
		end

		if opts.highlight then
			if not highlight or not highlight.Parent then
				if highlight then pcall(stuff.destroy, highlight) end
				highlight = highlight_(char, esp_color)
				vstorage.highlights[plr] = highlight
			else
				update_highlight(highlight, char, esp_color)
			end
		elseif highlight then
			stuff.rawrbxset(highlight, 'Enabled', false)
		end
	end

	for plr, frame in vstorage.frames do
		if not active[plr] then
			pcall(stuff.destroy, frame)
			vstorage.frames[plr] = nil
			if vstorage.highlights[plr] then
				pcall(stuff.destroy, vstorage.highlights[plr])
				vstorage.highlights[plr] = nil
			end
		end
	end
end, true)

maid.add('player_esp_removing', services.players.PlayerRemoving, function(plr)
	local vstorage = cmd_library.get_variable_storage('esp')
	if not vstorage then return end

	if vstorage.frames and vstorage.frames[plr] then
		pcall(stuff.destroy, vstorage.frames[plr])
		vstorage.frames[plr] = nil
	end
	if vstorage.highlights and vstorage.highlights[plr] then
		pcall(stuff.destroy, vstorage.highlights[plr])
		vstorage.highlights[plr] = nil
	end
end, true)

cmd_library.add({'npcesp', 'espnpc'}, 'toggles npc esp', {
	{'color', 'color3', 'optional'},
	{'box', 'boolean', 'optional'},
	{'highlight', 'boolean', 'optional'},
	{'name', 'boolean', 'optional'},
	{'distance', 'boolean', 'optional'},
	{'health', 'boolean', 'optional'}
}, function(vstorage, color, box, highlight, name, distance, health)
	vstorage.enabled = not vstorage.enabled
	vstorage.frames = vstorage.frames or {}
	vstorage.highlights = vstorage.highlights or {}
	vstorage.npcs = vstorage.npcs or {}

	if color then vstorage.color = color end
	vstorage.color = vstorage.color or Color3.fromRGB(255, 255, 130)

	vstorage.opts = vstorage.opts or { box = true, highlight = true, name = true, dist = true, health = true }

	if box ~= nil then vstorage.opts.box = box end
	if highlight ~= nil then vstorage.opts.highlight = highlight end
	if name ~= nil then vstorage.opts.name = name end
	if distance ~= nil then vstorage.opts.dist = distance end
	if health ~= nil then vstorage.opts.health = health end

	if vstorage.enabled then
		if not vstorage.screen_gui or not vstorage.screen_gui.Parent then
			vstorage.screen_gui = esp_gui_()
			stuff.rawrbxset(vstorage.screen_gui, 'Name', 'npc_esp_gui')
		end

		table.clear(vstorage.npcs)

		for _, model in workspace:GetDescendants() do
			if is_npc(model) then
				vstorage.npcs[model] = true
			end
		end

		maid.add('npcesp_added', workspace.DescendantAdded, function(descendant)
			if descendant:IsA('Model') then
				task.defer(function()
					if is_npc(descendant) then
						vstorage.npcs[descendant] = true
					end
				end)
			end
		end)

		maid.add('npcesp_removing', workspace.DescendantRemoving, function(descendant)
			if vstorage.npcs[descendant] then
				vstorage.npcs[descendant] = nil
				if vstorage.frames[descendant] then
					pcall(stuff.destroy, vstorage.frames[descendant])
					vstorage.frames[descendant] = nil
				end
				if vstorage.highlights[descendant] then
					pcall(stuff.destroy, vstorage.highlights[descendant])
					vstorage.highlights[descendant] = nil
				end
			end
		end)

		maid.add('npcesp_char_added', services.players.PlayerAdded, function(plr)
			plr.CharacterAdded:Connect(function(char)
				vstorage.npcs[char] = nil
			end)
		end)

		for _, plr in services.players:GetPlayers() do
			plr.CharacterAdded:Connect(function(char)
				vstorage.npcs[char] = nil
			end)
		end

		notify('npcesp', 'npc esp enabled', 1)
	else
		cleanup_esp(vstorage)
		table.clear(vstorage.npcs)
		maid.remove('npcesp_added')
		maid.remove('npcesp_removing')
		maid.remove('npcesp_char_added')
		notify('npcesp', 'npc esp disabled', 1)
	end
end)

maid.add('npc_esp_update', services.run_service.RenderStepped, function()
	local vstorage = cmd_library.get_variable_storage('npcesp')
	if not vstorage or not vstorage.enabled then return end
	if not vstorage.screen_gui or not vstorage.screen_gui.Parent then return end

	local camera = workspace.CurrentCamera
	local active = {}
	local opts = vstorage.opts

	for model in vstorage.npcs do
		if not model.Parent then continue end

		local hrp = model:FindFirstChild('HumanoidRootPart')
		local humanoid = model:FindFirstChildOfClass('Humanoid')
		if not hrp then continue end

		active[model] = true

		local hrp_pos = stuff.rawrbxget(hrp, 'Position')
		local _, on_screen = camera:WorldToViewportPoint(hrp_pos)

		local esp_frame = vstorage.frames[model]
		local highlight = vstorage.highlights[model]

		if not on_screen then
			if esp_frame then stuff.rawrbxset(esp_frame, 'Visible', false) end
			if highlight then stuff.rawrbxset(highlight, 'Enabled', false) end
			continue
		end

		local cf, size = model:GetBoundingBox()
		local box_width, box_height, box_center_x, box_center_y = get_bounding_box_screen(camera, cf, size)

		if opts.box then
			if not esp_frame or not esp_frame.Parent then
				if esp_frame then pcall(stuff.destroy, esp_frame) end
				esp_frame = esp_frame_(vstorage.screen_gui)
				vstorage.frames[model] = esp_frame
			end

			local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
			local dist = opts.dist and owner_hrp and math.floor((stuff.rawrbxget(owner_hrp, 'Position') - hrp_pos).Magnitude) or nil
			local health_data = opts.health and humanoid and get_health_data(humanoid) or nil
			local display_name = opts.name and `[npc] {model.Name}` or nil

			update_esp_frame(esp_frame, box_width, box_height, box_center_x, box_center_y, vstorage.color, display_name, dist, health_data, nil, true)
		elseif esp_frame then
			stuff.rawrbxset(esp_frame, 'Visible', false)
		end

		if opts.highlight then
			if not highlight or not highlight.Parent then
				if highlight then pcall(stuff.destroy, highlight) end
				highlight = highlight_(model, vstorage.color)
				vstorage.highlights[model] = highlight
			else
				update_highlight(highlight, model, vstorage.color)
			end
		elseif highlight then
			stuff.rawrbxset(highlight, 'Enabled', false)
		end
	end

	for model, frame in vstorage.frames do
		if not active[model] then
			pcall(stuff.destroy, frame)
			vstorage.frames[model] = nil
			if vstorage.highlights[model] then
				pcall(stuff.destroy, vstorage.highlights[model])
				vstorage.highlights[model] = nil
			end
		end
	end
end, true)

cmd_library.add({'itemesp', 'itemsesp', 'toolesp'}, 'toggles item esp', {
	{'color', 'color3', 'optional'},
	{'box', 'boolean', 'optional'},
	{'highlight', 'boolean', 'optional'},
	{'name', 'boolean', 'optional'},
	{'distance', 'boolean', 'optional'}
}, function(vstorage, color, box, highlight, name, distance)
	vstorage.enabled = not vstorage.enabled
	vstorage.frames = vstorage.frames or {}
	vstorage.highlights = vstorage.highlights or {}
	vstorage.items = vstorage.items or {}

	if color then vstorage.color = color end
	vstorage.color = vstorage.color or Color3.fromRGB(130, 200, 255)

	vstorage.opts = vstorage.opts or { box = true, highlight = true, name = true, dist = true }

	if box ~= nil then vstorage.opts.box = box end
	if highlight ~= nil then vstorage.opts.highlight = highlight end
	if name ~= nil then vstorage.opts.name = name end
	if distance ~= nil then vstorage.opts.dist = distance end

	if vstorage.enabled then
		if not vstorage.screen_gui or not vstorage.screen_gui.Parent then
			vstorage.screen_gui = esp_gui_()
			stuff.rawrbxset(vstorage.screen_gui, 'Name', 'item_esp_gui')
		end

		table.clear(vstorage.items)

		for _, obj in workspace:GetDescendants() do
			if is_item(obj) then
				vstorage.items[obj] = true
			end
		end

		maid.add('itemesp_added', workspace.DescendantAdded, function(d)
			task.defer(function()
				if is_item(d) then
					vstorage.items[d] = true
				end
			end)
		end)

		maid.add('itemesp_removing', workspace.DescendantRemoving, function(d)
			if vstorage.items[d] then
				vstorage.items[d] = nil
				if vstorage.frames[d] then
					pcall(stuff.destroy, vstorage.frames[d])
					vstorage.frames[d] = nil
				end
				if vstorage.highlights[d] then
					pcall(stuff.destroy, vstorage.highlights[d])
					vstorage.highlights[d] = nil
				end
			end
		end)

		notify('itemesp', 'item esp enabled', 1)
	else
		cleanup_esp(vstorage)
		table.clear(vstorage.items)
		maid.remove('itemesp_added')
		maid.remove('itemesp_removing')
		notify('itemesp', 'item esp disabled', 1)
	end
end)

maid.add('item_esp_update', services.run_service.RenderStepped, function()
	local vstorage = cmd_library.get_variable_storage('itemesp')
	if not vstorage or not vstorage.enabled then return end
	if not vstorage.screen_gui or not vstorage.screen_gui.Parent then return end

	local camera = workspace.CurrentCamera
	local active = {}
	local opts = vstorage.opts

	local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local owner_pos = owner_hrp and stuff.rawrbxget(owner_hrp, 'Position') or nil

	for item in vstorage.items do
		if not item.Parent or item.Parent ~= workspace then
			vstorage.items[item] = nil
			continue
		end

		local handle = item:IsA('Tool') and item:FindFirstChild('Handle') or item:FindFirstChild('Handle')
		if not handle then continue end

		active[item] = true

		local handle_pos = stuff.rawrbxget(handle, 'Position')
		local screen_pos, on_screen = camera:WorldToViewportPoint(handle_pos)

		local esp_frame = vstorage.frames[item]
		local highlight = vstorage.highlights[item]

		if not on_screen then
			if esp_frame then stuff.rawrbxset(esp_frame, 'Visible', false) end
			if highlight then stuff.rawrbxset(highlight, 'Enabled', false) end
			continue
		end

		local dist_val = owner_pos and (owner_pos - handle_pos).Magnitude or 0
		local dist_display = opts.dist and math.floor(dist_val) or nil

		local cf = stuff.rawrbxget(handle, 'CFrame')
		local size = stuff.rawrbxget(handle, 'Size')
		local box_width, box_height, box_center_x, box_center_y = get_bounding_box_screen(camera, cf, size)

		local depth = screen_pos.Z
		local scale_factor = math.clamp(25 / depth, 0.15, 1.5)
		box_width = math.clamp(box_width * scale_factor, 10, 60)
		box_height = math.clamp(box_height * scale_factor, 10, 60)

		if opts.box then
			if not esp_frame or not esp_frame.Parent then
				if esp_frame then pcall(stuff.destroy, esp_frame) end
				esp_frame = esp_frame_(vstorage.screen_gui)
				vstorage.frames[item] = esp_frame
			end

			local display_name = opts.name and item.Name or nil

			update_esp_frame(esp_frame, box_width, box_height, box_center_x, box_center_y, vstorage.color, display_name, dist_display, nil, nil, false)
		elseif esp_frame then
			stuff.rawrbxset(esp_frame, 'Visible', false)
		end

		if opts.highlight then
			if not highlight or not highlight.Parent then
				if highlight then pcall(stuff.destroy, highlight) end
				highlight = highlight_(item, vstorage.color)
				vstorage.highlights[item] = highlight
			else
				update_highlight(highlight, item, vstorage.color)
			end
		elseif highlight then
			stuff.rawrbxset(highlight, 'Enabled', false)
		end
	end

	for item, frame in vstorage.frames do
		if not active[item] then
			pcall(stuff.destroy, frame)
			vstorage.frames[item] = nil
			if vstorage.highlights[item] then
				pcall(stuff.destroy, vstorage.highlights[item])
				vstorage.highlights[item] = nil
			end
		end
	end
end, true)

cmd_library.add({'tracers', 'playertracers'}, 'toggles player tracers', {
	{'color', 'color3', 'optional'},
	{'mode', 'string', 'optional'},
	{'arrow', 'boolean', 'optional'},
	{'thickness', 'number', 'optional'},
	{'transparency', 'number', 'optional'}
}, function(vstorage, color, mode, arrow, thickness, transparency)
	vstorage.enabled = not vstorage.enabled
	vstorage.lines = vstorage.lines or {}
	vstorage.arrows = vstorage.arrows or {}

	if color then vstorage.color = color end
	vstorage.color = vstorage.color or Color3.fromRGB(176, 126, 215)

	vstorage.opts = vstorage.opts or { arrow = true, thickness = 1, transparency = 0 }

	if arrow ~= nil then vstorage.opts.arrow = arrow end
	if thickness ~= nil then vstorage.opts.thickness = math.clamp(thickness, 0.5, 5) end
	if transparency ~= nil then vstorage.opts.transparency = math.clamp(transparency, 0, 0.9) end

	if mode then
		local valid_modes = {bottom = true, center = true, mouse = true}
		if valid_modes[mode:lower()] then
			vstorage.mode = mode:lower()
		else
			notify('tracers', `invalid mode '{mode}', valid: bottom, center, mouse`, 2)
			vstorage.mode = 'bottom'
		end
	else
		vstorage.mode = vstorage.mode or 'bottom'
	end

	vstorage.arrow_size = 12
	vstorage.arrow_distance = 50

	if vstorage.enabled then
		if not vstorage.gui or not vstorage.gui.Parent then
			vstorage.gui = Instance.new('ScreenGui')
			stuff.rawrbxset(vstorage.gui, 'Name', 'player_tracers_gui')
			stuff.rawrbxset(vstorage.gui, 'IgnoreGuiInset', true)
			stuff.rawrbxset(vstorage.gui, 'ResetOnSpawn', false)
			stuff.rawrbxset(vstorage.gui, 'ZIndexBehavior', Enum.ZIndexBehavior.Global)
			stuff.rawrbxset(vstorage.gui, 'Parent', services.core_gui)
		end
		notify('tracers', `player tracers enabled | mode: {vstorage.mode}`, 1)
	else
		cleanup_tracers(vstorage)
		notify('tracers', 'player tracers disabled', 1)
	end
end)

maid.add('player_tracers_update', services.run_service.RenderStepped, function()
	local vstorage = cmd_library.get_variable_storage('tracers')
	if not vstorage or not vstorage.enabled then return end
	if not vstorage.gui or not vstorage.gui.Parent then return end

	local camera = workspace.CurrentCamera
	if not camera then return end

	local viewport = camera.ViewportSize
	local center_x = viewport.X / 2
	local center_y = viewport.Y / 2
	local mouse_pos = services.user_input_service:GetMouseLocation()
	local start_x, start_y = get_tracer_start(vstorage.mode, viewport, mouse_pos)

	local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local owner_pos = owner_hrp and stuff.rawrbxget(owner_hrp, 'Position') or nil

	local opts = vstorage.opts
	local is_team_color = vstorage.color == 'team'
	local active = {}

	for _, plr in services.players:GetPlayers() do
		if plr == stuff.owner or not plr.Character then continue end

		local hrp = plr.Character:FindFirstChild('HumanoidRootPart')
		if not hrp then continue end

		active[plr] = true

		local hrp_pos = stuff.rawrbxget(hrp, 'Position')
		local screen_pos, on_screen = camera:WorldToViewportPoint(hrp_pos)

		local tracer_color = vstorage.color
		if is_team_color and plr.Team then
			tracer_color = plr.Team == stuff.owner.Team and Color3.fromRGB(143, 255, 130) or Color3.fromRGB(255, 130, 130)
		else
			tracer_color = Color3.fromRGB(176, 126, 215)
		end

		local line = vstorage.lines[plr]
		local arrow = vstorage.arrows[plr]

		if on_screen and screen_pos.Z > 0 then
			if not line or not line.Parent then
				if line then pcall(stuff.destroy, line) end
				line = tracer_line_(vstorage.gui)
				vstorage.lines[plr] = line
			end

			update_tracer_line(line, start_x, start_y, screen_pos.X, screen_pos.Y, tracer_color, opts.thickness, opts.transparency)

			if arrow then stuff.rawrbxset(arrow, 'Visible', false) end
		else
			if line then stuff.rawrbxset(line, 'Visible', false) end

			if opts.arrow then
				if not arrow or not arrow.Parent then
					if arrow then pcall(stuff.destroy, arrow) end
					arrow = tracer_arrow_(vstorage.gui, vstorage.arrow_size)
					vstorage.arrows[plr] = arrow
				end

				update_tracer_arrow(arrow, camera, center_x, center_y, hrp_pos, owner_pos, tracer_color, vstorage.arrow_distance)
			elseif arrow then
				stuff.rawrbxset(arrow, 'Visible', false)
			end
		end
	end

	for plr, line in vstorage.lines do
		if not active[plr] then
			pcall(stuff.destroy, line)
			vstorage.lines[plr] = nil
		end
	end

	for plr, arrow in vstorage.arrows do
		if not active[plr] then
			pcall(stuff.destroy, arrow)
			vstorage.arrows[plr] = nil
		end
	end
end, true)

maid.add('player_tracers_removing', services.players.PlayerRemoving, function(plr)
	local vstorage = cmd_library.get_variable_storage('tracers')
	if not vstorage then return end

	if vstorage.lines and vstorage.lines[plr] then
		pcall(stuff.destroy, vstorage.lines[plr])
		vstorage.lines[plr] = nil
	end
	if vstorage.arrows and vstorage.arrows[plr] then
		pcall(stuff.destroy, vstorage.arrows[plr])
		vstorage.arrows[plr] = nil
	end
end, true)

cmd_library.add({'npctracers', 'npct'}, 'toggles npc tracers', {
	{'color', 'color3', 'optional'},
	{'mode', 'string', 'optional'},
	{'arrow', 'boolean', 'optional'},
	{'thickness', 'number', 'optional'},
	{'transparency', 'number', 'optional'}
}, function(vstorage, color, mode, arrow, thickness, transparency)
	vstorage.enabled = not vstorage.enabled
	vstorage.lines = vstorage.lines or {}
	vstorage.arrows = vstorage.arrows or {}
	vstorage.npcs = vstorage.npcs or {}

	if color then vstorage.color = color end
	vstorage.color = vstorage.color or Color3.fromRGB(255, 255, 130)

	vstorage.opts = vstorage.opts or { arrow = true, thickness = 1, transparency = 0 }

	if arrow ~= nil then vstorage.opts.arrow = arrow end
	if thickness ~= nil then vstorage.opts.thickness = math.clamp(thickness, 0.5, 5) end
	if transparency ~= nil then vstorage.opts.transparency = math.clamp(transparency, 0, 0.9) end

	if mode then
		local valid_modes = {bottom = true, center = true, mouse = true}
		if valid_modes[mode:lower()] then
			vstorage.mode = mode:lower()
		else
			notify('npctracers', `invalid mode '{mode}', valid: bottom, center, mouse`, 2)
			vstorage.mode = 'bottom'
		end
	else
		vstorage.mode = vstorage.mode or 'bottom'
	end

	vstorage.arrow_size = 12
	vstorage.arrow_distance = 50

	if vstorage.enabled then
		if not vstorage.gui or not vstorage.gui.Parent then
			vstorage.gui = Instance.new('ScreenGui')
			stuff.rawrbxset(vstorage.gui, 'Name', 'npc_tracers_gui')
			stuff.rawrbxset(vstorage.gui, 'IgnoreGuiInset', true)
			stuff.rawrbxset(vstorage.gui, 'ResetOnSpawn', false)
			stuff.rawrbxset(vstorage.gui, 'ZIndexBehavior', Enum.ZIndexBehavior.Global)
			stuff.rawrbxset(vstorage.gui, 'Parent', services.core_gui)
		end

		table.clear(vstorage.npcs)

		for _, model in workspace:GetDescendants() do
			if is_npc(model) then
				vstorage.npcs[model] = true
			end
		end

		maid.add('npctracers_added', workspace.DescendantAdded, function(descendant)
			if descendant:IsA('Model') then
				task.defer(function()
					if is_npc(descendant) then
						vstorage.npcs[descendant] = true
					end
				end)
			end
		end)

		maid.add('npctracers_removing', workspace.DescendantRemoving, function(descendant)
			if vstorage.npcs[descendant] then
				vstorage.npcs[descendant] = nil
				if vstorage.lines[descendant] then
					pcall(stuff.destroy, vstorage.lines[descendant])
					vstorage.lines[descendant] = nil
				end
				if vstorage.arrows[descendant] then
					pcall(stuff.destroy, vstorage.arrows[descendant])
					vstorage.arrows[descendant] = nil
				end
			end
		end)

		maid.add('npctracers_char_added', services.players.PlayerAdded, function(plr)
			plr.CharacterAdded:Connect(function(char)
				vstorage.npcs[char] = nil
			end)
		end)

		for _, plr in services.players:GetPlayers() do
			plr.CharacterAdded:Connect(function(char)
				vstorage.npcs[char] = nil
			end)
		end

		notify('npctracers', `npc tracers enabled | mode: {vstorage.mode}`, 1)
	else
		cleanup_tracers(vstorage)
		table.clear(vstorage.npcs)
		maid.remove('npctracers_added')
		maid.remove('npctracers_removing')
		maid.remove('npctracers_char_added')
		notify('npctracers', 'npc tracers disabled', 1)
	end
end)

maid.add('npc_tracers_update', services.run_service.RenderStepped, function()
	local vstorage = cmd_library.get_variable_storage('npctracers')
	if not vstorage or not vstorage.enabled then return end
	if not vstorage.gui or not vstorage.gui.Parent then return end

	local camera = workspace.CurrentCamera
	if not camera then return end

	local viewport = camera.ViewportSize
	local center_x = viewport.X / 2
	local center_y = viewport.Y / 2
	local mouse_pos = services.user_input_service:GetMouseLocation()
	local start_x, start_y = get_tracer_start(vstorage.mode, viewport, mouse_pos)

	local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local owner_pos = owner_hrp and stuff.rawrbxget(owner_hrp, 'Position') or nil

	local opts = vstorage.opts
	local active = {}

	for model in vstorage.npcs do
		if not model.Parent then continue end

		local hrp = model:FindFirstChild('HumanoidRootPart')
		if not hrp then continue end

		active[model] = true

		local hrp_pos = stuff.rawrbxget(hrp, 'Position')
		local screen_pos, on_screen = camera:WorldToViewportPoint(hrp_pos)

		local line = vstorage.lines[model]
		local arrow = vstorage.arrows[model]

		if on_screen and screen_pos.Z > 0 then
			if not line or not line.Parent then
				if line then pcall(stuff.destroy, line) end
				line = tracer_line_(vstorage.gui)
				vstorage.lines[model] = line
			end

			update_tracer_line(line, start_x, start_y, screen_pos.X, screen_pos.Y, vstorage.color, opts.thickness, opts.transparency)

			if arrow then stuff.rawrbxset(arrow, 'Visible', false) end
		else
			if line then stuff.rawrbxset(line, 'Visible', false) end

			if opts.arrow then
				if not arrow or not arrow.Parent then
					if arrow then pcall(stuff.destroy, arrow) end
					arrow = tracer_arrow_(vstorage.gui, vstorage.arrow_size)
					vstorage.arrows[model] = arrow
				end

				update_tracer_arrow(arrow, camera, center_x, center_y, hrp_pos, owner_pos, vstorage.color, vstorage.arrow_distance)
			elseif arrow then
				stuff.rawrbxset(arrow, 'Visible', false)
			end
		end
	end

	for model, line in vstorage.lines do
		if not active[model] then
			pcall(stuff.destroy, line)
			vstorage.lines[model] = nil
		end
	end

	for model, arrow in vstorage.arrows do
		if not active[model] then
			pcall(stuff.destroy, arrow)
			vstorage.arrows[model] = nil
		end
	end
end, true)

cmd_library.add({'itemtracers', 'itemst', 'tooltracers'}, 'toggles item tracers', {
	{'color', 'color3', 'optional'},
	{'mode', 'string', 'optional'},
	{'arrow', 'boolean', 'optional'},
	{'thickness', 'number', 'optional'},
	{'transparency', 'number', 'optional'}
}, function(vstorage, color, mode, arrow, thickness, transparency)
	vstorage.enabled = not vstorage.enabled
	vstorage.lines = vstorage.lines or {}
	vstorage.arrows = vstorage.arrows or {}
	vstorage.items = vstorage.items or {}

	if color then vstorage.color = color end
	vstorage.color = vstorage.color or Color3.fromRGB(130, 200, 255)

	vstorage.opts = vstorage.opts or { arrow = true, thickness = 1, transparency = 0 }

	if arrow ~= nil then vstorage.opts.arrow = arrow end
	if thickness ~= nil then vstorage.opts.thickness = math.clamp(thickness, 0.5, 5) end
	if transparency ~= nil then vstorage.opts.transparency = math.clamp(transparency, 0, 0.9) end

	if mode then
		local valid_modes = {bottom = true, center = true, mouse = true}
		if valid_modes[mode:lower()] then
			vstorage.mode = mode:lower()
		else
			notify('itemtracers', `invalid mode '{mode}', valid: bottom, center, mouse`, 2)
			vstorage.mode = 'bottom'
		end
	else
		vstorage.mode = vstorage.mode or 'bottom'
	end

	vstorage.arrow_size = 12
	vstorage.arrow_distance = 50

	if vstorage.enabled then
		if not vstorage.gui or not vstorage.gui.Parent then
			vstorage.gui = Instance.new('ScreenGui')
			stuff.rawrbxset(vstorage.gui, 'Name', 'item_tracers_gui')
			stuff.rawrbxset(vstorage.gui, 'IgnoreGuiInset', true)
			stuff.rawrbxset(vstorage.gui, 'ResetOnSpawn', false)
			stuff.rawrbxset(vstorage.gui, 'ZIndexBehavior', Enum.ZIndexBehavior.Global)
			stuff.rawrbxset(vstorage.gui, 'Parent', services.core_gui)
		end

		table.clear(vstorage.items)

		for _, obj in workspace:GetDescendants() do
			if is_item(obj) then
				vstorage.items[obj] = true
			end
		end

		maid.add('itemtracers_added', workspace.DescendantAdded, function(descendant)
			task.defer(function()
				if is_item(descendant) then
					vstorage.items[descendant] = true
				end
			end)
		end)

		maid.add('itemtracers_removing', workspace.DescendantRemoving, function(descendant)
			if vstorage.items[descendant] then
				vstorage.items[descendant] = nil
				if vstorage.lines[descendant] then
					pcall(stuff.destroy, vstorage.lines[descendant])
					vstorage.lines[descendant] = nil
				end
				if vstorage.arrows[descendant] then
					pcall(stuff.destroy, vstorage.arrows[descendant])
					vstorage.arrows[descendant] = nil
				end
			end
		end)

		notify('itemtracers', `item tracers enabled | mode: {vstorage.mode}`, 1)
	else
		cleanup_tracers(vstorage)
		table.clear(vstorage.items)
		maid.remove('itemtracers_added')
		maid.remove('itemtracers_removing')
		notify('itemtracers', 'item tracers disabled', 1)
	end
end)

maid.add('item_tracers_update', services.run_service.RenderStepped, function()
	local vstorage = cmd_library.get_variable_storage('itemtracers')
	if not vstorage or not vstorage.enabled then return end
	if not vstorage.gui or not vstorage.gui.Parent then return end

	local camera = workspace.CurrentCamera
	if not camera then return end

	local viewport = camera.ViewportSize
	local center_x = viewport.X / 2
	local center_y = viewport.Y / 2
	local mouse_pos = services.user_input_service:GetMouseLocation()
	local start_x, start_y = get_tracer_start(vstorage.mode, viewport, mouse_pos)

	local owner_hrp = stuff.owner_char and stuff.owner_char:FindFirstChild('HumanoidRootPart')
	local owner_pos = owner_hrp and stuff.rawrbxget(owner_hrp, 'Position') or nil

	local opts = vstorage.opts
	local active = {}

	for item in vstorage.items do
		if not item.Parent or item.Parent ~= workspace then
			vstorage.items[item] = nil
			continue
		end

		local handle = item:IsA('Tool') and item:FindFirstChild('Handle') or item:FindFirstChild('Handle')
		if not handle then continue end

		active[item] = true

		local handle_pos = stuff.rawrbxget(handle, 'Position')
		local screen_pos, on_screen = camera:WorldToViewportPoint(handle_pos)

		local line = vstorage.lines[item]
		local arrow = vstorage.arrows[item]

		if on_screen and screen_pos.Z > 0 then
			if not line or not line.Parent then
				if line then pcall(stuff.destroy, line) end
				line = tracer_line_(vstorage.gui)
				vstorage.lines[item] = line
			end

			update_tracer_line(line, start_x, start_y, screen_pos.X, screen_pos.Y, vstorage.color, opts.thickness, opts.transparency)

			if arrow then stuff.rawrbxset(arrow, 'Visible', false) end
		else
			if line then stuff.rawrbxset(line, 'Visible', false) end

			if opts.arrow then
				if not arrow or not arrow.Parent then
					if arrow then pcall(stuff.destroy, arrow) end
					arrow = tracer_arrow_(vstorage.gui, vstorage.arrow_size)
					vstorage.arrows[item] = arrow
				end

				update_tracer_arrow(arrow, camera, center_x, center_y, handle_pos, owner_pos, vstorage.color, vstorage.arrow_distance)
			elseif arrow then
				stuff.rawrbxset(arrow, 'Visible', false)
			end
		end
	end

	for item, line in vstorage.lines do
		if not active[item] then
			pcall(stuff.destroy, line)
			vstorage.lines[item] = nil
		end
	end

	for item, arrow in vstorage.arrows do
		if not active[item] then
			pcall(stuff.destroy, arrow)
			vstorage.arrows[item] = nil
		end
	end
end, true)

cmd_library.add({'view', 'spectate'}, 'spectate another player', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not targets or #targets == 0 then
		return notify('view', 'target not found', 2)
	end

	local target = targets[1]
	if not target.Character or not target.Character:FindFirstChild('Humanoid') then
		return notify('view', 'target has no character', 2)
	end

	local camera = stuff.rawrbxget(workspace, 'CurrentCamera')
	local target_humanoid = stuff.rawrbxget(target.Character, 'Humanoid')
	stuff.rawrbxset(camera, 'CameraSubject', target_humanoid)
	vstorage.target = target
	vstorage.enabled = true

	notify('view', `spectating {target.Name}`, 1)
end)

cmd_library.add({'unview', 'unspectate', 'endview'}, 'stop spectating', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('view')

	if not vstorage.enabled then
		return notify('view', 'you aren\'t viewing anyone', 2)
	end

	local camera = stuff.rawrbxget(workspace, 'CurrentCamera')
	local humanoid = stuff.rawrbxget(stuff.owner_char, 'Humanoid')
	stuff.rawrbxset(camera, 'CameraSubject', humanoid)
	notify('view', `stopped spectating {vstorage.target.Name}`, 1)
	vstorage.target = nil
	vstorage.enabled = false
end)

cmd_library.add({'day'}, 'sets time to day', {}, function(vstorage)
	notify('day', 'time set to day', 1)
	stuff.rawrbxset(services.lighting, 'ClockTime', 14)
end)

cmd_library.add({'night'}, 'sets time to night', {}, function(vstorage)
	notify('night', 'time set to night', 1)
	stuff.rawrbxset(services.lighting, 'ClockTime', 0)
end)

cmd_library.add({'time'}, 'sets the time of day', {
	{'time', 'number'}
}, function(vstorage, time)
	time = time or 14
	notify('time', `time set to {time}`, 1)
	stuff.rawrbxset(services.lighting, 'ClockTime', time)
end)

cmd_library.add({'nofog', 'unfog'}, 'removes fog', {}, function(vstorage)
	if vstorage.enabled then
		return notify('nofog', 'already enabled', 2)
	end

	vstorage.enabled = true
	vstorage.original = services.lighting.FogEnd

	services.lighting.FogEnd = 100000

	notify('nofog', 'enabled', 1)
end)

cmd_library.add({'unnofog', 'fog'}, 'restores fog', {}, function()
	local vs = cmd_library.get_variable_storage('nofog')
	if not vs.enabled then
		return notify('nofog', 'not enabled', 2)
	end

	vs.enabled = false
	services.lighting.FogEnd = vs.original or 10000

	notify('nofog', 'disabled', 1)
end)

cmd_library.add({'brightness'}, 'sets brightness', {
	{'value', 'number'}
}, function(vstorage, value)
	value = value or 2
	notify('brightness', `brightness set to {value}`, 1)
	stuff.rawrbxset(services.lighting, 'Brightness', value)
end)

cmd_library.add({'fov'}, 'sets field of view', {
	{'fov', 'number'}
}, function(vstorage, value)
	value = value or 70
	notify('fov', `fov set to {value}`, 1)
	local cam = stuff.rawrbxget(workspace, 'CurrentCamera')
	stuff.rawrbxset(cam, 'FieldOfView', value)
end)

cmd_library.add({'removesky'}, 'removes sky', {}, function(vstorage)
	notify('removesky', 'sky removed', 1)

	for _, v in services.lighting:GetChildren() do
		if v:IsA('Sky') then
			stuff.destroy(v)
		end
	end
end)

cmd_library.add({'ambient'}, 'sets ambient lighting', {
	{'color', 'color3'}
}, function(vstorage, color)
	local parsed = color or Color3.fromRGB(255, 255, 255)
	notify('ambient', 'ambient set', 1)
	stuff.rawrbxset(services.lighting, 'Ambient', parsed)
end)

cmd_library.add({'outdoorambient'}, 'sets outdoor ambient', {
	{'color', 'color3'}
}, function(vstorage, color)
	local parsed = color or Color3.fromRGB(255, 255, 255)
	notify('outdoorambient', 'outdoor ambient set', 1)
	stuff.rawrbxset(services.lighting, 'OutdoorAmbient', parsed)
end)

cmd_library.add({'colorshift'}, 'sets color shift', {
	{'top', 'color3'},
	{'bottom', 'color3'}
}, function(vstorage, top, bottom)
	notify('colorshift', 'color shift set', 1)
	stuff.rawrbxset(services.lighting, 'ColorShift_Top', top or Color3.new(0, 0, 0))
	stuff.rawrbxset(services.lighting, 'ColorShift_Bottom', bottom or Color3.new(0, 0, 0))
end)

cmd_library.add({'fixlighting', 'resetlighting'}, 'resets lighting', {}, function(vstorage)
	notify('fixlighting', 'lighting reset', 1)

	stuff.rawrbxset(services.lighting, 'Ambient', Color3.fromRGB(138, 138, 138))
	stuff.rawrbxset(services.lighting, 'OutdoorAmbient', Color3.fromRGB(128, 128, 128))
	stuff.rawrbxset(services.lighting, 'ColorShift_Top', Color3.new(0, 0, 0))
	stuff.rawrbxset(services.lighting, 'ColorShift_Bottom', Color3.new(0, 0, 0))
	stuff.rawrbxset(services.lighting, 'FogColor', Color3.fromRGB(191, 191, 191))
	stuff.rawrbxset(services.lighting, 'FogEnd', 100000)
	stuff.rawrbxset(services.lighting, 'Brightness', 2)
	stuff.rawrbxset(services.lighting, 'ClockTime', 14)
end)

cmd_library.add({'showfov', 'showcircle'}, 'shows aim circle following mouse', {
	{'fov', 'number'},
	{'color', 'color'},
	{'thickness', 'number'},
	{'segments', 'number'},
	{'outline', 'boolean'}
}, function(vstorage, fov, color, thickness, segments, outline)
	if vstorage.enabled then
		cmd_library.execute('hidefov')
	end

	vstorage.enabled = true
	vstorage.fov = fov or 90
	vstorage.color = color or Color3.fromRGB(176, 126, 215)
	vstorage.thickness = thickness or 1
	vstorage.segments = segments or 64
	vstorage.outline = outline ~= false
	vstorage.drawings = {}

	local radius = fov_to_radius(vstorage.fov)

	if vstorage.outline then
		vstorage.drawings.outline = Drawing.new('Circle')
		vstorage.drawings.outline.Filled = false
		vstorage.drawings.outline.NumSides = vstorage.segments
		vstorage.drawings.outline.Thickness = vstorage.thickness + 2
		vstorage.drawings.outline.Color = Color3.new(0, 0, 0)
		vstorage.drawings.outline.Transparency = 0.5
		vstorage.drawings.outline.Radius = radius
		vstorage.drawings.outline.Visible = true
	end

	vstorage.drawings.circle = Drawing.new('Circle')
	vstorage.drawings.circle.Filled = false
	vstorage.drawings.circle.NumSides = vstorage.segments
	vstorage.drawings.circle.Thickness = vstorage.thickness
	vstorage.drawings.circle.Color = vstorage.color
	vstorage.drawings.circle.Transparency = 1
	vstorage.drawings.circle.Radius = radius
	vstorage.drawings.circle.Visible = true

	local gui_inset = services.gui_service:GetGuiInset()

	maid.add('fov_circle', services.run_service.RenderStepped, function()
		if not vstorage.enabled then return end

		local mouse_location = services.user_input_service:GetMouseLocation()
		local pos = Vector2.new(mouse_location.X, mouse_location.Y - gui_inset.Y)

		if vstorage.drawings.outline then
			vstorage.drawings.outline.Position = pos
		end
		vstorage.drawings.circle.Position = pos
	end)

	notify('showfov', `fov circle enabled | fov: {vstorage.fov}° | radius: {math.floor(radius)}px`, 1)
end)

cmd_library.add({'hidefov', 'hidecircle'}, 'hides aim circle', {}, function()
	local vs = cmd_library.get_variable_storage('showfov')

	if not vs.enabled then
		return notify('showfov', 'not enabled', 2)
	end

	vs.enabled = false
	maid.remove('fov_circle')

	if vs.drawings then
		for _, drawing in vs.drawings do
			if drawing.Remove then drawing:Remove() end
		end
		vs.drawings = nil
	end

	notify('showfov', 'disabled', 1)
end)

cmd_library.add({'trail'}, 'adds trail to character', {
	{'color', 'color3'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, color, et)
	if et and vstorage.enabled then
		cmd_library.execute('untrail')
		return
	end

	notify('trail', 'trail added', 1)

	local parsed = color or Color3.fromRGB(255, 255, 255)

	for _, part in stuff.owner_char:GetDescendants() do
		if part:IsA('BasePart') and part.Name == 'HumanoidRootPart' then
			local trail = Instance.new('Trail')
			local a0 = Instance.new('Attachment', part)
			local a1 = Instance.new('Attachment', part)
			stuff.rawrbxset(a0, 'Position', Vector3.new(0, part.Size.Y / 2, 0))
			stuff.rawrbxset(a1, 'Position', Vector3.new(0, -part.Size.Y / 2, 0))
			stuff.rawrbxset(trail, 'Attachment0', a0)
			stuff.rawrbxset(trail, 'Attachment1', a1)
			stuff.rawrbxset(trail, 'Color', ColorSequence.new(parsed))
			stuff.rawrbxset(trail, 'Lifetime', 1)
			stuff.rawrbxset(trail, 'Parent', part)
		end
	end
end)

cmd_library.add({'untrail'}, 'removes trail from character', {}, function(vstorage)
	notify('trail', 'trail removed', 1)

	for _, v in stuff.owner_char:GetDescendants() do
		if v:IsA('Trail') then
			stuff.destroy(v)
		end
	end
end)

-- c7: player

cmd_library.add({'stopdamage', 'stopd'}, 'attempts to cancel the damage to your humanoid on client', {{'enable_toggling', 'boolean', 'hidden'}}, function(vstorage, et)
	if et and vstorage.enabled then
		cmd_library.execute('unstopdamage')
		return
	end

	if vstorage.enabled then
		return notify('stopdamage', 'stopdamage already enabled', 2)
	end

	local humanoid = stuff.owner_char:FindFirstChildOfClass('Humanoid')
	if not humanoid then
		return notify('stopdamage', 'your character doesnt have a humanoid', 2)
	end

	vstorage.enabled = true
	vstorage.humanoid = humanoid
	vstorage.health = stuff.rawrbxget(humanoid, 'Health')
	vstorage.max_health = stuff.rawrbxget(humanoid, 'MaxHealth')

	notify('stopdamage', 'damage prevention enabled', 1)

	hook_lib.create_hook('stopdamage', {
		newindex = function(self, key, value)
			if self == vstorage.humanoid or (self:IsA('Humanoid') and self == stuff.owner_char:FindFirstChildOfClass('Humanoid')) then
				if key == 'Health' then
					if value > vstorage.health then
						vstorage.health = value
						return false
					else
						return true
					end
				elseif key == 'MaxHealth' then
					vstorage.max_health = value
					vstorage.health = value
					return false
				end
			end
		end,

		namecall = function(self, ...)
			local args = {...}
			local method = getnamecallmethod()

			if self == vstorage.humanoid or (self:IsA('Humanoid') and self == stuff.owner_char:FindFirstChildOfClass('Humanoid')) then
				if method == 'TakeDamage' then
					return true
				elseif method == 'ChangeState' then
					if args[1] == Enum.HumanoidStateType.Dead then
						return true
					end
				end
			end
		end
	})
end)

cmd_library.add({'unstopdamage', 'unstopd'}, 'disables damage prevention', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('stopdamage')

	if not vstorage or not vstorage.enabled then
		return notify('stopdamage', 'damage prevention not enabled', 2)
	end

	vstorage.enabled = false
	hook_lib.destroy_hook('stopdamage')
	notify('stopdamage', 'damage prevention disabled', 1)
end)

cmd_library.add({'clientgodmode', 'cgodmode', 'cgod', 'god'}, 'sets your health to NaN', {
	{'bypass_mode', 'boolean'},
	{'enable_toggling', 'boolean', 'hidden'}
}, function(vstorage, bypass, et)
	if et and vstorage.enabled then
		cmd_library.execute('unclientgodmode')
		return
	end

	if vstorage.enabled then
		return notify('clientgodmode', 'godmode already enabled', 2)
	end

	local humanoid = stuff.owner_char:FindFirstChildOfClass('Humanoid')
	if not humanoid then
		return notify('clientgodmode', 'your character doesnt have a humanoid', 2)
	end

	vstorage.enabled = true
	vstorage.bypass = bypass
	vstorage.humanoid = humanoid

	notify('clientgodmode', `godmode enabled{bypass and ' (bypass)' or ''}`, 1)

	if bypass then
		local health, maxhealth = humanoid.Health, humanoid.MaxHealth
		hook_lib.create_hook('godmode_bypass', {
			index = function(self, key)
				if self == vstorage.humanoid or (self:IsA('Humanoid') and self:IsDescendantOf(stuff.owner_char)) then
					if key == 'Health' then
						return health
					elseif key == 'MaxHealth' then
						return maxhealth
					end
				end
			end,

			newindex = function(self, key, value)
				if self == vstorage.humanoid or (self:IsA('Humanoid') and self:IsDescendantOf(stuff.owner_char)) then
					if key == 'Health' or key == 'MaxHealth' then
						return false
					end
				end
			end,

			namecall = function(self, ...)
				local method = getnamecallmethod()
				local args = {...}

				if self == vstorage.humanoid or (self:IsA('Humanoid') and self:IsDescendantOf(stuff.owner_char)) then
					if method == 'TakeDamage' then
						return nil
					elseif method == 'ChangeState' then
						if args[1] == Enum.HumanoidStateType.Dead then
							return nil
						end
					elseif method == 'GetPropertyChangedSignal' then
						if args[1] == 'Health' or args[1] == 'MaxHealth' then
							return Instance.new('BindableEvent').Event
						end
					end
				end
			end
		})
	end

	stuff.rawrbxset(humanoid, 'MaxHealth', 0/0)
	stuff.rawrbxset(humanoid, 'Health', 0/0)

	maid.add('godmode', humanoid:GetPropertyChangedSignal('Health'), function()
		local current_health = stuff.rawrbxget(humanoid, 'Health')
		local current_max = stuff.rawrbxget(humanoid, 'MaxHealth')

		if current_health == current_health or current_max == current_max then
			stuff.rawrbxset(humanoid, 'MaxHealth', 0/0)
			stuff.rawrbxset(humanoid, 'Health', 0/0)
		end
	end)

	maid.add('godmode_hum', humanoid.Died, function()
		local new_char = stuff.owner.CharacterAdded:Wait()
		humanoid = new_char:WaitForChild('Humanoid')
		vstorage.humanoid = humanoid

		if vstorage.enabled then
			stuff.rawrbxset(humanoid, 'MaxHealth', 0/0)
			stuff.rawrbxset(humanoid, 'Health', 0/0)

			maid.remove('godmode')
			maid.add('godmode', humanoid:GetPropertyChangedSignal('Health'), function()
				local current_health = stuff.rawrbxget(humanoid, 'Health')
				local current_max = stuff.rawrbxget(humanoid, 'MaxHealth')

				if current_health == current_health or current_max == current_max then
					stuff.rawrbxset(humanoid, 'MaxHealth', 0/0)
					stuff.rawrbxset(humanoid, 'Health', 0/0)
				end
			end)
		end
	end)
end)
cmd_library.add({'unclientgodmode', 'uncgodmode', 'uncgod', 'ungod'}, 'disables client godmode', {}, function(vstorage)
	local vstorage = cmd_library.get_variable_storage('clientgodmode')

	if not vstorage.enabled then
		return notify('clientgodmode', 'godmode not enabled', 2)
	end

	vstorage.enabled = false
	maid.remove('godmode')
	maid.remove('godmode_hum')

	if vstorage.bypass then
		hook_lib.destroy_hook('godmode_bypass')
	end

	if vstorage.humanoid then
		pcall(function()
			stuff.rawrbxset(vstorage.humanoid, 'MaxHealth', 100)
			stuff.rawrbxset(vstorage.humanoid, 'Health', 100)
		end)
	end

	notify('clientgodmode', 'godmode disabled', 1)
end)

cmd_library.add({'seatbring', 'sbring'}, 'bring a player using a seat tool', {
	{'player', 'player'}
}, function(vstorage, targets)
	if not firetouchinterest then
		return notify('seatbring', 'firetouchinterest not found', 2)
	end

	if not targets or #targets == 0 then
		return notify('seatbring', 'player not found', 2)
	end

	for _, target in targets do
		local tool = stuff.owner_char:FindFirstChildOfClass('Tool')

		if not tool then
			notify('seatbring', 'equip a tool and maybe then we\'ll see', 3)
			repeat task.wait() until stuff.owner_char:FindFirstChildOfClass('Tool')
			tool = stuff.owner_char:FindFirstChildOfClass('Tool')
		end

		local seat = tool:FindFirstChildWhichIsA('Seat', true)
		if not seat then
			return notify('seatbring', 'tool does not have a seat', 2)
		end

		notify('seatbring', `bringing {target.Name} to you`, 1)

		local old_pos = stuff.owner_char:GetPivot()
		local start_time = tick()
		local target_char = target.Character
		if not target_char then 
			notify('seatbring', `{target.Name} has no character`, 2)
			continue 
		end

		local target_hrp = stuff.rawrbxget(target_char, 'HumanoidRootPart')
		local target_humanoid = stuff.rawrbxget(target_char, 'Humanoid')
		if not target_hrp or not target_humanoid then 
			notify('seatbring', `{target.Name} has no humanoid or rootpart`, 2)
			continue 
		end

		repeat
			local predicted_pos = predict_position(target, 9)
			if not predicted_pos then break end

			firetouchinterest(seat, target_hrp, 0)
			firetouchinterest(seat, target_hrp, 1)
			stuff.owner_char:PivotTo(predicted_pos * CFrame.new(-4, 0, 3))
			services.run_service.Heartbeat:Wait()

			firetouchinterest(seat, target_hrp, 0)
			firetouchinterest(seat, target_hrp, 1)
			stuff.owner_char:PivotTo(predicted_pos * CFrame.new(4, 0, 3))
			services.run_service.Heartbeat:Wait()
			services.run_service.Heartbeat:Wait()

			local target_sit = stuff.rawrbxget(target_humanoid, 'Sit')
		until tick() - start_time >= 4 or (seat and seat:FindFirstChild('SeatWeld')) or target_sit

		stuff.owner_char:PivotTo(old_pos)
	end
end)

cmd_library.add({'supermanfly'}, 'feel like be a superman', {}, function()
	notify('mom im popular', 'loading', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://absent.wtf/supermanfly.lua'))()
	end)
	if not success then
		notify('im so unpopular', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'betteraimlock'}, 'UNIVERSAL WORK ON ANY GAME', {}, function()
	notify('betteraimlock:', 'loading', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://absent.wtf/aimlock.lua'))()
	end)
	if not success then
		notify('im so unpopular', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'antivcban'}, 'yeh (unban vc) [YOU CAN GET BANNED]', {}, function()
	notify('wait', 'loading', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://pastebin.com/raw/KxWvRGYN'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'betterfling'}, 'yeh (better GUI)', {}, function()
	notify('wait', 'loading fling gui', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://pastebin.com/raw/V3krZgyw'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'possaver'}, 'yeh (good for autofarm)', {}, function()
	notify('wait', 'loading possaver gui', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://pastebin.com/raw/GGVy4h11'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'uafling'}, 'yeh (good for game that have many block )', {}, function()
	notify('wait', 'loading gui', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://pastebin.com/raw/QrJxtjc0'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'invisv2'}, '(good for mm2 murdurr)', {}, function()
	notify('wait', 'loading gui', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://pastefy.app/4bzTyNT7/raw'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'nocliptoggle'}, '(has toggle)', {}, function()
	notify('wait', 'loading gui', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://raw.githubusercontent.com/NormalZyoherion/Roblox-Scripts-universal/refs/heads/main/noclip.lua.txt'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)

cmd_library.add({'scripthub'}, '(has toggle)', {}, function()
	notify('wait', 'loading gui', 1)
	local success, err = pcall(function()
		loadstring(game:HttpGet('https://pastebin.com/raw/saQG8Xa8'))()
	end)
	if not success then
		notify('failed', 'failed to load: ' .. tostring(err), 2)
	end
end)







-- ============================================================
-- opadmin → CFrameZero command bridge
-- ============================================================

local function registerCommands()
	-- CFrameZero native commands
	Runtime.Commands = {
		fullbright = enableFullbright,
		fb = enableFullbright,
		unfullbright = disableFullbright,
		unfb = disableFullbright,
		disableshadows = disableShadows,
		enableshadows = enableShadows,
		time = setClientTimeFromCommand,
		resettime = resetClientTime,
		defaults = showWorldDefaults,
		sit = sitOnce,
	}

	-- opadmin command bridge
	-- cmd_library.add stores all commands in cmd_library._command_map keyed by alias
	-- We proxy each alias → Runtime.Commands so CFrameZero's runCommand() dispatches them
	for alias, cmd_data in pairs(cmd_library._command_map or {}) do
		local captured = cmd_data
		Runtime.Commands[alias:lower()] = function(text)
			-- Split text into args (skip command name at index 1)
			local raw_args = {}
			local i = 0
			for w in text:gmatch("%S+") do
				if i > 0 then table.insert(raw_args, w) end
				i = i + 1
			end
			cmd_library.execute(captured.names[1], table.unpack(raw_args))
		end
	end
end


local function normalizeCommand(text)
	local raw = string.lower(text or "")
	raw = raw:gsub("^%s+", "")
	raw = raw:gsub("%s+$", "")
	return raw:match("^(%S+)") or ""
end

local function runCommand(text)
	local command = normalizeCommand(text)
	local handler = Runtime.Commands[command]

	if handler then
		handler(text)
	end

	return handler ~= nil
end

local function rowMatches(row, query)
	if query == "" then
		return true
	end

	return string.find(string.lower(row.Search), query, 1, true) ~= nil
end

local function filterCommands(text)
	local query = normalizeCommand(text)
	local visibleByCategory = {}

	for _, row in ipairs(Runtime.CommandRows) do
		local isVisible = rowMatches(row, query)
		if row.Frame then
			row.Frame.Visible = isVisible
		end

		if isVisible then
			local categoryName = row.Category or "Commands"
			visibleByCategory[categoryName] = (visibleByCategory[categoryName] or 0) + 1
		end
	end

	for _, category in ipairs(Runtime.CategoryRows) do
		if category.Frame then
			category.MatchCount = visibleByCategory[category.Category] or 0
			category.Frame.Visible = category.MatchCount > 0
		end
	end

	if Runtime.Refs.CommandScroll then
		updateScrollableCanvas(Runtime.Refs.CommandScroll)
	end
end

local function setToggleVisual(moving, enabled, instant)
	if not moving then
		return
	end

	local props = enabled and {
		Position = UDim2.fromScale(0.562, 0),
		BackgroundColor3 = Color3.fromRGB(93, 170, 79),
	} or {
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(170, 57, 57),
	}

	if instant then
		for key, value in pairs(props) do
			moving[key] = value
		end
		return
	end

	playTween(moving, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
end

local function getSliderTravelScale(slider, moving)
	if not slider or not moving or slider.AbsoluteSize.X <= 0 then
		return 1
	end

	local thumbScale = moving.AbsoluteSize.X / slider.AbsoluteSize.X
	return 1 - math.clamp(thumbScale, 0, 0.9)
end

local function setSliderVisual(value)
	local refs = Runtime.Refs
	local moving = refs.FullbrightSliderMoving
	local slider = refs.FullbrightSliderBackground

	if moving then
		local alpha = math.clamp(value / 100, 0, 1)
		moving.Position = UDim2.fromScale(alpha * getSliderTravelScale(slider, moving), 0.5)
	end
end

local function setDropdownOptionVisual(rowData, selected, open)
	if not rowData or not rowData.Frame then
		return
	end

	rowData.Frame.Visible = open == true
	rowData.Frame.Size = open and UDim2.fromScale(0.919, 0.045) or UDim2.fromScale(0, 0)
	rowData.Frame.BackgroundTransparency = selected and 0.9 or 0.97
end

local function updateFullbrightDropdownUi(instant)
	local refs = Runtime.Refs
	local open = Runtime.FullbrightDropdownOpen == true
	local options = getFullbrightOverrideOptions()
	local enabledCount = 0

	for _, option in ipairs(FULLBRIGHT_OVERRIDE_OPTIONS) do
		local selected = options[option.Key] ~= false
		if selected then
			enabledCount += 1
		end

		setDropdownOptionVisual(refs.FullbrightOverrideRows and refs.FullbrightOverrideRows[option.Key], selected, open)
	end

	if refs.FullbrightOverrideDropdownLabel then
		refs.FullbrightOverrideDropdownLabel.Text = string.format("Overrides: %d/%d enabled", enabledCount, #FULLBRIGHT_OVERRIDE_OPTIONS)
	end

	if refs.FullbrightOverrideDropdownState then
		local props = {
			Rotation = open and 180 or 0,
		}

		if instant then
			refs.FullbrightOverrideDropdownState.Rotation = props.Rotation
		else
			playTween(refs.FullbrightOverrideDropdownState, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
		end
	end

	updateScrollableCanvas(refs.SettingsScroll)
end

refreshFullbrightSettingsUi = function(instant)
	local refs = Runtime.Refs
	local settings = getFullbrightSettings()

	setToggleVisual(refs.FullbrightEnabledMoving, settings.Enabled, instant)
	setToggleVisual(refs.FullbrightDayMoving, settings.ForceDay, instant)
	setSliderVisual(settings.Brightness)
	updateFullbrightDropdownUi(instant)

	if refs.FullbrightBindedKey then
		refs.FullbrightBindedKey.Text = Runtime.CapturingBind and "...." or (settings.BindKey ~= "" and settings.BindKey or "Bind...")
	end

	if refs.FullbrightInputTextBox and not Runtime.FullbrightInputUpdating then
		Runtime.FullbrightInputUpdating = true
		refs.FullbrightInputTextBox.Text = tostring(settings.Brightness)
		Runtime.FullbrightInputUpdating = false
	end

	updateScrollableCanvas(refs.CommandScroll)
	updateScrollableCanvas(refs.SettingsScroll)
end

local function openSettingsPage(pageName)
	if pageName ~= "fullbright" then
		return
	end

	local refs = Runtime.Refs
	if not refs.SettingsBuilder then
		return
	end

	Runtime.HintVisible = false
	Runtime.HintTarget = nil
	if refs.HintFrame then
		refs.HintFrame.Visible = false
	end
	Runtime.SettingsOpen = true
	Runtime.CapturingBind = false
	refs.SettingsBuilder.Visible = true
	refs.SettingsBuilder.Position = UDim2.fromScale(0, 1)
	refreshFullbrightSettingsUi(true)

	playTween(refs.SettingsBuilder, TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0, 0),
	})
end

local function closeSettingsPage()
	local refs = Runtime.Refs
	if not refs.SettingsBuilder then
		return
	end

	Runtime.SettingsOpen = false
	Runtime.CapturingBind = false
	Runtime.FullbrightDropdownOpen = false
	refreshFullbrightSettingsUi(false)

	playTween(refs.SettingsBuilder, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(0, 1),
	})

	task.delay(0.13, function()
		if Runtime.Alive and refs.SettingsBuilder and not Runtime.SettingsOpen then
			refs.SettingsBuilder.Visible = false
		end
	end)
end

local function sliderValueFromMouse()
	local slider = Runtime.Refs.FullbrightSliderBackground
	local moving = Runtime.Refs.FullbrightSliderMoving

	if not slider or slider.AbsoluteSize.X <= 0 then
		return getFullbrightAmount()
	end

	local thumbWidth = moving and moving.AbsoluteSize.X or 0
	local travel = math.max(slider.AbsoluteSize.X - thumbWidth, 1)
	local mouseX = UserInputService:GetMouseLocation().X
	local alpha = math.clamp((mouseX - slider.AbsolutePosition.X - (thumbWidth * 0.5)) / travel, 0, 1)
	return clampNumber(alpha * 100, 0, 100)
end

local function updateSliderFromMouse()
	setFullbrightBrightness(sliderValueFromMouse())
end

local function scaleUDim2(size, amount)
	return UDim2.new(
		size.X.Scale * amount,
		math.floor((size.X.Offset * amount) + 0.5),
		size.Y.Scale * amount,
		math.floor((size.Y.Offset * amount) + 0.5)
	)
end

local function tweenButtonSize(button, targetSize, duration)
	playTween(button, TweenInfo.new(duration or 0.055, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = targetSize,
	})
end

local function centerAnchorGui(button)
	if not button then
		return
	end

	local oldAnchor = button.AnchorPoint
	if oldAnchor == Vector2.new(0.5, 0.5) then
		return
	end

	local position = button.Position
	local size = button.Size
	local dx = 0.5 - oldAnchor.X
	local dy = 0.5 - oldAnchor.Y

	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.new(
		position.X.Scale + (size.X.Scale * dx),
		position.X.Offset + math.floor((size.X.Offset * dx) + 0.5),
		position.Y.Scale + (size.Y.Scale * dy),
		position.Y.Offset + math.floor((size.Y.Offset * dy) + 0.5)
	)
end

local function setupScaleClickEffect(button)
	if not button then
		return
	end

	centerAnchorGui(button)

	local normalSize = button.Size
	local hoverSize = scaleUDim2(normalSize, SettingsSizing.ButtonHoverScale)
	local pressSize = scaleUDim2(normalSize, SettingsSizing.ButtonPressScale)
	local hovering = false

	connect(button.MouseEnter, function()
		hovering = true
		tweenButtonSize(button, hoverSize, 0.055)
	end)

	connect(button.MouseLeave, function()
		hovering = false
		tweenButtonSize(button, normalSize, 0.055)
	end)

	connect(button.MouseButton1Down, function()
		tweenButtonSize(button, pressSize, 0.045)
	end)

	connect(button.MouseButton1Up, function()
		tweenButtonSize(button, hovering and hoverSize or normalSize, 0.055)
	end)

	connect(button.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			tweenButtonSize(button, hovering and hoverSize or normalSize, 0.055)
		end
	end)
end

local function setupCommandEditors()
	for _, row in ipairs(Runtime.CommandRows) do
		if row.EditButton and row.Data then
			setupScaleClickEffect(row.EditButton)
			connect(row.EditButton.MouseButton1Click, function()
				openSettingsPage(row.Data.SettingsPage)
			end)
		end
	end
end

local function setupSettingsBackButton()
	local backButton = Runtime.Refs.SettingsBackButton
	if backButton then
		setupScaleClickEffect(backButton)
		connect(backButton.MouseButton1Click, closeSettingsPage)
	end
end

local function connectGuiButtonClick(button, callback)
	if not button or not callback then
		return
	end

	if button:IsA("GuiButton") then
		connect(button.Activated, callback)
	end
end

local function setupFullbrightToggles()
	local refs = Runtime.Refs
	local function toggleDay()
		setFullbrightForceDay(not getFullbrightSettings().ForceDay)
	end

	connectGuiButtonClick(refs.FullbrightEnabledToggleButton, toggleFullbright)
	connectGuiButtonClick(refs.FullbrightDayToggleButton, toggleDay)
end

local function setupFullbrightBindButton()
	local button = Runtime.Refs.FullbrightBindButton
	if button then
		connect(button.MouseButton1Click, function()
			Runtime.CapturingBind = true
			if Runtime.Refs.FullbrightBindedKey then
				Runtime.Refs.FullbrightBindedKey.Text = "...."
			end
		end)
	end
end

local function setupFullbrightSlider()
	local refs = Runtime.Refs
	local moving = refs.FullbrightSliderMoving
	local slider = refs.FullbrightSliderBackground

	if moving then
		connect(moving.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				Runtime.DraggingSlider = true
				updateSliderFromMouse()
			end
		end)
	end

	if slider then
		connect(slider.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				Runtime.DraggingSlider = true
				updateSliderFromMouse()
			end
		end)
	end

	connect(UserInputService.InputChanged, function(input)
		if not Runtime.DraggingSlider then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			updateSliderFromMouse()
		end
	end)

	connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			Runtime.DraggingSlider = false
		end
	end)
end

local function setupFullbrightInput()
	local input = Runtime.Refs.FullbrightInputTextBox
	if not input then
		return
	end

	connect(input:GetPropertyChangedSignal("Text"), function()
		if Runtime.FullbrightInputUpdating then
			return
		end

		local raw = input.Text or ""
		local cleaned = raw:gsub("%D", "")

		if cleaned ~= raw then
			Runtime.FullbrightInputUpdating = true
			input.Text = cleaned
			Runtime.FullbrightInputUpdating = false
		end

		if cleaned ~= "" then
			setFullbrightBrightness(clampNumber(cleaned, 0, 100))
		end
	end)

	connect(input.FocusLost, function()
		refreshFullbrightSettingsUi(true)
	end)
end


local function setupFullbrightOverrideDropdown()
	local refs = Runtime.Refs

	connectGuiButtonClick(refs.FullbrightOverrideDropdownButton, function()
		Runtime.FullbrightDropdownOpen = not Runtime.FullbrightDropdownOpen
		refreshFullbrightSettingsUi(false)
	end)

	for _, option in ipairs(FULLBRIGHT_OVERRIDE_OPTIONS) do
		local rowData = refs.FullbrightOverrideRows and refs.FullbrightOverrideRows[option.Key]
		if rowData and rowData.Button then
			connectGuiButtonClick(rowData.Button, function()
				toggleFullbrightOverrideOption(option.Key)
			end)
		end
	end
end

local function setupFullbrightGlobalKeys()
	connect(UserInputService.InputBegan, function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		if Runtime.CapturingBind then
			if input.KeyCode == Enum.KeyCode.Escape then
				Runtime.CapturingBind = false
				refreshFullbrightSettingsUi(false)
				return
			end

			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
				Runtime.CapturingBind = false
				setFullbrightBind("")
				return
			end

			if input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Semicolon then
				Runtime.CapturingBind = false
				setFullbrightBind(input.KeyCode.Name)
				return
			end
		end

		if processed or UserInputService:GetFocusedTextBox() then
			return
		end

		local bindKey = keyFromName(getFullbrightSettings().BindKey)
		if bindKey and input.KeyCode == bindKey then
			toggleFullbright()
		end
	end)
end

local function setupFullbrightMaintainer()
	connect(RunService.RenderStepped, function()
		if not getFullbrightSettings().Enabled then
			return
		end

		applyFullbrightLighting()
	end)
end

local function setupSettingsBuilder()
	setupCommandEditors()
	setupSettingsBackButton()
	setupFullbrightToggles()
	setupFullbrightBindButton()
	setupFullbrightSlider()
	setupFullbrightInput()
	setupFullbrightOverrideDropdown()
	setupFullbrightMaintainer()
	setupFullbrightGlobalKeys()
	refreshFullbrightSettingsUi(true)
end

local function setupInformationBuilder()
	local button = Runtime.Refs.InformationBackButton
	if button then
		setupScaleClickEffect(button)
		connect(button.MouseButton1Click, closeInformationPage)
	end

	if Runtime.Refs.InformationScroll then
		configureTightScrollingFrame(Runtime.Refs.InformationScroll)
	end
end

local function resetSettingsPageInstant()
	local refs = Runtime.Refs
	Runtime.SettingsOpen = false
	Runtime.CapturingBind = false
	Runtime.DraggingSlider = false
	Runtime.FullbrightDropdownOpen = false

	if refs.SettingsScroll then
		refs.SettingsScroll.CanvasPosition = Vector2.new(0, 0)
	end

	if refs.SettingsBuilder then
		refs.SettingsBuilder.Visible = false
		refs.SettingsBuilder.Position = UDim2.fromScale(0, 1)
	end
end

local function tweenMain(opened)
	local refs = Runtime.Refs
	if not refs.Main then
		return
	end

	if not opened then
		resetSettingsPageInstant()
	end

	applyMainResponsiveLayout(refs.Main)

	local goal = opened and getMainOpenPosition() or getMainClosedPosition(refs.Main)
	local duration = opened and 0.16 or 0.28
	local style = opened and Enum.EasingStyle.Quint or Enum.EasingStyle.Quad

	refs.Main.Visible = true
	playTween(refs.Main, TweenInfo.new(duration, style, Enum.EasingDirection.Out), {
		Position = goal,
	})
end

local function requestCloseMain(delayTime)
	Runtime.CloseStamp += 1
	local stamp = Runtime.CloseStamp

	task.delay(delayTime or 0.5, function()
		if not Runtime.Alive or stamp ~= Runtime.CloseStamp then
			return
		end

		if Runtime.HoveringMain or Runtime.InputFocused then
			return
		end

		tweenMain(false)
	end)
end

local function stripBlockedInputChars(text)
	return (text or ""):gsub("[;；]", "")
end

local function openCommandInput()
	local refs = Runtime.Refs
	tweenMain(true)

	if refs.CommandInput then
		refs.CommandInput.Text = stripBlockedInputChars(refs.CommandInput.Text)
		refs.CommandInput:CaptureFocus()
		task.defer(function()
			if Runtime.Alive and refs.CommandInput then
				refs.CommandInput.Text = stripBlockedInputChars(refs.CommandInput.Text)
			end
		end)
	end
end

local function getMouseScreenPosition()
	local mouse = UserInputService:GetMouseLocation()
	local inset = Vector2.new(0, 0)

	pcall(function()
		local topLeftInset = GuiService:GetGuiInset()
		inset = topLeftInset
	end)

	return Vector2.new(mouse.X - inset.X, mouse.Y - inset.Y)
end

local function isMouseInsideGui(guiObject)
	if not guiObject then
		return false
	end

	local mouse = getMouseScreenPosition()
	local pos = guiObject.AbsolutePosition
	local size = guiObject.AbsoluteSize

	return mouse.X >= pos.X
		and mouse.X <= pos.X + size.X
		and mouse.Y >= pos.Y
		and mouse.Y <= pos.Y + size.Y
end

local function updateHintContent(data)
	local refs = Runtime.Refs
	if not data then
		return
	end

	local undoText = data.Undo or ""
	local hasUndo = undoText ~= ""

	if refs.HintTitle then
		refs.HintTitle.Text = data.Display or ""
	end

	if refs.HintDescription then
		refs.HintDescription.Text = data.Description or ""
		refs.HintDescription.Size = hasUndo and UDim2.fromScale(0.91, 0.405) or UDim2.fromScale(0.91, 0.63)
	end

	if refs.HintBottom then
		refs.HintBottom.Visible = hasUndo
	end

	if refs.HintTitle2 then
		refs.HintTitle2.Text = undoText
		refs.HintTitle2.Visible = hasUndo
	end
end

local function getMouseHintPosition()
	local mouse = getMouseScreenPosition()
	local offset = HintFollow.Offset

	return UDim2.fromOffset(mouse.X + offset.X, mouse.Y + offset.Y)
end

local function updateHintPosition()
	local refs = Runtime.Refs
	if refs.HintFrame and refs.HintFrame.Visible then
		refs.HintFrame.Position = getMouseHintPosition()
	end
end

local function showHint(data)
	local refs = Runtime.Refs
	if not refs.HintFrame then
		return
	end

	Runtime.HintVisible = true
	Runtime.HintTarget = data

	updateHintContent(data)

	refs.HintFrame.AnchorPoint = HintFollow.AnchorPoint
	refs.HintFrame.Visible = true
	refs.HintFrame.BackgroundTransparency = 1
	updateHintPosition()

	fadeFrame(refs.HintFrame, 0.1, 0)
end

local function hideHint()
	local refs = Runtime.Refs
	Runtime.HintVisible = false
	Runtime.HintTarget = nil

	if refs.HintFrame then
		refs.HintFrame.Visible = false
	end
end

local function beginHintDelay(row)
	Runtime.HintHoverStamp += 1
	local stamp = Runtime.HintHoverStamp
	Runtime.HintHoverRow = row

	task.delay(HINT_HOVER_DELAY, function()
		if not Runtime.Alive or Runtime.HintHoverStamp ~= stamp then
			return
		end

		if Runtime.HintHoverRow ~= row or not row.Frame or not isMouseInsideGui(row.Frame) then
			return
		end

		if row.EditButton and isMouseInsideGui(row.EditButton) then
			return
		end

		showHint(row.Data)
	end)
end

local function cancelHintDelay()
	Runtime.HintHoverStamp += 1
	Runtime.HintHoverRow = nil
end

local function setupHint()
	for _, row in ipairs(Runtime.CommandRows) do
		if row.Frame then
			connect(row.Frame.MouseEnter, function()
				beginHintDelay(row)
			end)

			connect(row.Frame.MouseMoved, function()
				if row.EditButton and isMouseInsideGui(row.EditButton) then
					cancelHintDelay()
					hideHint()
					return
				end

				if Runtime.HintVisible and Runtime.HintTarget == row.Data then
					updateHintPosition()
				end
			end)

			connect(row.Frame.MouseLeave, function()
				cancelHintDelay()
				hideHint()
			end)

			if row.EditButton then
				connect(row.EditButton.MouseEnter, function()
					cancelHintDelay()
					hideHint()
				end)

				connect(row.EditButton.MouseLeave, function()
					if row.Frame and isMouseInsideGui(row.Frame) then
						beginHintDelay(row)
					end
				end)
			end
		end
	end

	connect(RunService.RenderStepped, function()
		if Runtime.HintVisible then
			updateHintPosition()
		end
	end)
end


local function setupMainResponsiveWatcher()
	local lastViewport = Vector2.new(-1, -1)

	connect(RunService.RenderStepped, function()
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or lastViewport
		if viewport == lastViewport then
			return
		end

		lastViewport = viewport

		local main = Runtime.Refs.Main
		if not main then
			return
		end

		local opened = Runtime.HoveringMain or Runtime.InputFocused or Runtime.SettingsOpen or Runtime.InformationOpen
		applyMainResponsiveLayout(main)
		main.Position = opened and getMainOpenPosition() or getMainClosedPosition(main)
	end)
end

local function setupMainHover()
	local refs = Runtime.Refs
	if not refs.Main then
		return
	end

	connect(refs.Main.MouseEnter, function()
		Runtime.HoveringMain = true
		tweenMain(true)
	end)

	connect(refs.Main.MouseLeave, function()
		Runtime.HoveringMain = false
		requestCloseMain(0.5)
	end)
end

local function setupCommandInput()
	local refs = Runtime.Refs
	if not refs.CommandInput then
		return
	end

	connect(refs.CommandInput.Focused, function()
		Runtime.InputFocused = true
		tweenMain(true)
	end)

	connect(refs.CommandInput.FocusLost, function(enterPressed)
		Runtime.InputFocused = false

		if enterPressed then
			refs.CommandInput.Text = stripBlockedInputChars(refs.CommandInput.Text)
			runCommand(refs.CommandInput.Text)
			refs.CommandInput.Text = ""
			filterCommands("")
		end

		requestCloseMain(0.5)
	end)

	connect(refs.CommandInput:GetPropertyChangedSignal("Text"), function()
		if Runtime.SanitizingInput then
			return
		end

		local current = refs.CommandInput.Text
		local cleaned = stripBlockedInputChars(current)

		if cleaned ~= current then
			Runtime.SanitizingInput = true
			refs.CommandInput.Text = cleaned
			pcall(function()
				refs.CommandInput.CursorPosition = math.min(refs.CommandInput.CursorPosition, #cleaned + 1)
			end)
			Runtime.SanitizingInput = false
		end

		filterCommands(cleaned)
	end)

	connect(UserInputService.InputBegan, function(input, processed)
		if input.KeyCode == Enum.KeyCode.Semicolon then
			if UserInputService:GetFocusedTextBox() == refs.CommandInput then
				task.defer(function()
					if Runtime.Alive and refs.CommandInput then
						refs.CommandInput.Text = stripBlockedInputChars(refs.CommandInput.Text)
					end
				end)
				return
			end

			if not processed then
				openCommandInput()
			end
			return
		end

		if processed or UserInputService:GetFocusedTextBox() then
			return
		end
	end)
end

local function startLoadingSpinner()
	local refs = Runtime.Refs
	if not refs.LoadingCircle then
		return
	end

	connect(RunService.RenderStepped, function(deltaTime)
		if refs.LoadingCircle and refs.LoadingCircle.Visible then
			refs.LoadingCircle.Rotation = (refs.LoadingCircle.Rotation + deltaTime * 420) % 360
		end
	end)
end

local function prepOnBoardingHidden()
	local refs = Runtime.Refs

	if refs.BackgroundDim then
		refs.BackgroundDim.Visible = false
	end

	if refs.OnBoarding then
		refs.OnBoarding.Visible = false
	end

	if refs.BoardGradient then
		refs.BoardGradient.Rotation = -90
	end

	setTextVisible(refs.BoardTitle, false)
	setTextVisible(refs.BoardVersion, false)
	setTextVisible(refs.Creator, false)
	setTextVisible(refs.LoadingStatus, false)
	setImageVisible(refs.LoadingCircle, false)
	setImageVisible(refs.Avatar, false)

	if refs.BoardDivider then
		refs.BoardDivider.Visible = true
		refs.BoardDivider.BackgroundTransparency = 1
	end

	if refs.BoardLoading then
		refs.BoardLoading.Visible = false
	end

	if refs.LoadingBar then
		refs.LoadingBar.Size = UDim2.fromScale(0, 1)
	end
end

local function revealIntroItems()
	local refs = Runtime.Refs
	task.wait(0.08)

	fadeText(refs.BoardTitle, 0.12, 0)
	task.wait(0.06)

	fadeFrame(refs.BoardDivider, 0.1, 0)
	task.wait(0.05)

	fadeText(refs.BoardVersion, 0.11, 0)
	fadeText(refs.Creator, 0.11, 0)
	task.wait(0.06)

	fadeImage(refs.Avatar, 0.14, 0)
end

local function runLoadingSteps()
	local refs = Runtime.Refs
	local steps = {
		"Initializing CFrame Zero and preparing the lightweight client runtime",
		"Loading command models and validating the required player services",
		"Fetching command APIs and connecting safe runtime references",
		"Preparing animation handlers, hover states, and command input focus",
		"Checking command modules and removing unused settings panels",
		"Loading visual assets, gradients, strokes, and scaled UI constraints",
		"Building the commands-only interface with compact command rows",
		"Connecting input, search filtering, hints, and execution handlers",
		"Finalizing cleanup hooks and restoring cached lighting safeguards",
		"Launching CFrame Zero with the scaled command UI ready to use",
	}

	if refs.BoardLoading then
		refs.BoardLoading.Visible = true
	end

	fadeText(refs.LoadingStatus, 0.1, 0)
	fadeImage(refs.LoadingCircle, 0.1, 0)
	startLoadingSpinner()

	for index, text in ipairs(steps) do
		if not Runtime.Alive then
			return
		end

		if refs.LoadingStatus then
			refs.LoadingStatus.Text = text
		end

		if refs.LoadingBar then
			playTween(refs.LoadingBar, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(index / #steps, 1),
			})
		end

		task.wait(Random.new():NextNumber(0.5, 0.85))
	end

	if refs.LoadingStatus then
		refs.LoadingStatus.Text = "Script successfully loaded!"
	end

	task.wait(0.55)
end

local function closeOnBoarding()
	local refs = Runtime.Refs
	if not refs.OnBoarding then
		return
	end

	local original = UDim2.new(0.4999, 0, 0.5, 0)
	local down = UDim2.new(0.4999, 0, 0.565, 0)

	waitTween(playTween(refs.OnBoarding, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
		Position = down,
		Size = UDim2.fromScale(0.238, 0.211),
	}))

	refs.OnBoarding.Visible = false
	refs.OnBoarding.Position = original
	refs.OnBoarding.Size = UDim2.fromScale(0.259, 0.2292)

	if refs.BackgroundDim then
		refs.BackgroundDim.Visible = false
	end

	disableOnBoardingBlur()
end

local function playOnBoarding()
	local refs = Runtime.Refs
	if not refs.OnBoarding then
		return
	end

	local original = UDim2.new(0.4999, 0, 0.5, 0)
	local start = UDim2.new(0.4999, 0, 0.56, 0)

	prepOnBoardingHidden()
	enableOnBoardingBlur()

	if refs.BackgroundDim then
		refs.BackgroundDim.Visible = true
	end

	refs.OnBoarding.Position = start
	refs.OnBoarding.Size = UDim2.fromScale(0.238, 0.211)
	refs.OnBoarding.Visible = true

	playTween(refs.OnBoarding, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = original,
		Size = UDim2.fromScale(0.259, 0.2292),
	})

	if refs.BoardGradient then
		playTween(refs.BoardGradient, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Rotation = 15,
		})
	end

	revealIntroItems()
	task.wait(0.15)

	runLoadingSteps()
	closeOnBoarding()
end

local function showMainAfterOnBoarding()
	local refs = Runtime.Refs
	if not refs.Main then
		return
	end

	applyMainResponsiveLayout(refs.Main)
	refs.Main.Visible = true
	refs.Main.Position = getMainOpenPosition()

	task.delay(1, function()
		if Runtime.Alive and not Runtime.HoveringMain and not Runtime.InputFocused then
			tweenMain(false)
		end
	end)
end

local function startRuntime()
	cacheRefs()
	fixCriticalLayout()
	Runtime.DefaultRows = collectDefaultRows()
	registerCommands()
	setupHint()
	setupMainResponsiveWatcher()
	setupMainHover()
	setupCommandInput()
	setupSettingsBuilder()
	setupInformationBuilder()
	applyFullbrightState()

	addThread(task.spawn(function()
		playOnBoarding()
		showMainAfterOnBoarding()
	end))
end

startRuntime()
