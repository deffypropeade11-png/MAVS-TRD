-- ONE FILE, TWO PLACES:
--   Script in ServerScriptService (or server loadstring) -> admin menu
--   LocalScript in StarterPlayerScripts                  -> adds the Avatar tab to that menu
if game:GetService("RunService"):IsClient() then
	local Players = game:GetService("Players")
	local TweenService = game:GetService("TweenService")
	local AvatarEditorService = game:GetService("AvatarEditorService")
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local PINK, LILAC = Color3.fromRGB(255, 143, 186), Color3.fromRGB(184, 160, 255)
	local CREAM, CARD = Color3.fromRGB(255, 247, 251), Color3.fromRGB(255, 232, 243)
	local INK, WHITE = Color3.fromRGB(92, 62, 100), Color3.new(1, 1, 1)
	local CATEGORIES = { -- label, catalog type, accessory type
		{"Hats", "Hat", "Hat"}, {"Hair", "HairAccessory", "Hair"},
		{"Face", "FaceAccessory", "Face"}, {"Neck", "NeckAccessory", "Neck"},
		{"Shoulder", "ShoulderAccessory", "Shoulder"}, {"Front", "FrontAccessory", "Front"},
		{"Back", "BackAccessory", "Back"}, {"Waist", "WaistAccessory", "Waist"},
		{"Shirts", "Shirt"}, {"Pants", "Pants"},
	}
	local SKIN_PROPS = {"HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor"}
	local SKINS = {
		"FFE0C4", "F5C9A3", "EAB38A", "D99A6C", "C68642", "A86B3C",
		"8D5524", "6B3F22", "4A2C17", "FFC8DD", "CDB4DB", "BDE0FE",
	}

	---------------- appearance (local only)
	local original -- {desc, items, colors} for the current character
	local look -- customised HumanoidDescription, nil = original
	local busy = false
	local searchCache = {}

	local function humanoidOf()
		local character = player.Character
		return character and character:FindFirstChildOfClass("Humanoid"), character
	end

	local function isClothing(object)
		return object:IsA("Accessory") or object:IsA("Shirt") or object:IsA("Pants")
	end

	local function capture()
		local humanoid, character = humanoidOf()
		if not humanoid then return false end
		if original and original.character == character then return true end
		local ok, desc = pcall(function()
			local applied = humanoid:FindFirstChildOfClass("HumanoidDescription")
			return applied and applied:Clone() or Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
		end)
		if not ok then warn(desc) return false end
		original = {character = character, desc = desc, items = {}, colors = {}}
		for _, child in character:GetChildren() do
			if isClothing(child) then table.insert(original.items, child) end
			if child:IsA("BasePart") then original.colors[child] = child.Color end
		end
		return true
	end

	-- client-side AddAccessory does not weld, so weld by matching attachments
	local function weld(accessory, character)
		local handle = accessory:FindFirstChild("Handle")
		if not handle then return end
		for _, child in handle:GetChildren() do
			if child:IsA("Weld") then child:Destroy() end
		end
		local mine = handle:FindFirstChildOfClass("Attachment")
		local target, part = nil, character:FindFirstChild("Head")
		for _, found in character:GetDescendants() do
			if mine and found:IsA("Attachment") and found.Name == mine.Name and found.Parent.Parent == character then
				target, part = found, found.Parent
				break
			end
		end
		if not part then return end
		handle.Anchored, handle.CanCollide, handle.Massless = false, false, true
		local joint = Instance.new("Weld")
		joint.Name = "AccessoryWeld"
		joint.Part0, joint.Part1 = part, handle
		joint.C0 = target and target.CFrame or CFrame.new(0, part.Size.Y / 2, 0)
		joint.C1 = mine and mine.CFrame or CFrame.identity
		handle.CFrame = part.CFrame * joint.C0 * joint.C1:Inverse()
		joint.Parent = handle
	end

	local function clearClothing(character)
		for _, child in character:GetChildren() do
			if isClothing(child) then
				if table.find(original.items, child) then child.Parent = nil else child:Destroy() end
			end
		end
	end

	local function buildModel(desc)
		local humanoid = humanoidOf()
		return Players:CreateHumanoidModelFromDescription(desc, humanoid.RigType)
	end

	local function apply(desc)
		if busy or not capture() then return false end
		busy = true
		local ok, err = pcall(function()
			local model = buildModel(desc)
			local humanoid, character = humanoidOf()
			if character ~= original.character then
				model:Destroy()
				error("character changed")
			end
			clearClothing(character)
			for _, child in model:GetChildren() do
				if isClothing(child) then
					child.Parent = character
					if child:IsA("Accessory") then weld(child, character) end
				end
			end
			local colors = character:FindFirstChildOfClass("BodyColors")
			local source = model:FindFirstChildOfClass("BodyColors")
			for _, child in character:GetChildren() do
				local match = model:FindFirstChild(child.Name)
				if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and match then
					child.Color = match.Color
				end
			end
			if colors and source then
				for _, prop in SKIN_PROPS do colors[prop .. "3"] = source[prop .. "3"] end
			end
			model:Destroy()
		end)
		busy = false
		if ok then look = desc:Clone() else warn("Avatar change failed: " .. tostring(err)) end
		return ok
	end

	local function restoreAll()
		if busy or not capture() then return false end
		local character = original.character
		clearClothing(character)
		for _, item in original.items do
			item.Parent = character
			if item:IsA("Accessory") then weld(item, character) end
		end
		for part, color in original.colors do part.Color = color end
		local colors = character:FindFirstChildOfClass("BodyColors")
		if colors then
			for _, prop in SKIN_PROPS do colors[prop .. "3"] = original.desc[prop] end
		end
		look = nil
		return true
	end

	local function current()
		if not capture() then return nil end
		return (look or original.desc):Clone()
	end

	---------------- interface
	local function tween(object, props, seconds, style)
		TweenService:Create(object, TweenInfo.new(seconds or 0.2, style or Enum.EasingStyle.Quint), props):Play()
	end
	local function make(class, props, parent)
		local object = Instance.new(class)
		for key, value in props do object[key] = value end
		object.Parent = parent
		return object
	end
	local function round(object, radius)
		make("UICorner", {CornerRadius = UDim.new(0, radius or 12)}, object)
	end
	local function text(parent, value, props)
		local label = make("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = INK, TextSize = 14, TextWrapped = true, Text = value}, parent)
		for key, v in props or {} do label[key] = v end
		return label
	end
	local function button(parent, value, onClick, props)
		local b = make("TextButton", {BackgroundColor3 = CARD, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 14, Text = value, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38)}, parent)
		for key, v in props or {} do b[key] = v end
		round(b)
		local scale = make("UIScale", {}, b)
		b.MouseEnter:Connect(function() tween(scale, {Scale = 1.04}, 0.12) end)
		b.MouseLeave:Connect(function() tween(scale, {Scale = 1}, 0.12) end)
		b.Activated:Connect(function()
			scale.Scale = 0.94
			tween(scale, {Scale = 1}, 0.25, Enum.EasingStyle.Back)
			onClick(b)
		end)
		return b
	end
	local function scroller(parent, props)
		local frame = make("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = PINK, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, parent)
		for key, v in props do frame[key] = v end
		return frame
	end

	-- wait for the server's menu, then add an Avatar tab to it
	local gui = playerGui:WaitForChild("AdminUI", math.huge)
	local window = gui:WaitForChild("Window")
	if window:GetAttribute("HasAvatar") then return end
	window:SetAttribute("HasAvatar", true)
	local tabBar, holder = window:WaitForChild("TabBar"), window:WaitForChild("Holder")

	-- a button (not a Frame) so clicks can't reach the pages underneath
	local page = make("TextButton", {Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = CREAM, Position = holder.Position, Size = holder.Size, Visible = false, ZIndex = 5}, window)

	local preview = make("ViewportFrame", {Size = UDim2.new(0.35, -6, 1, -40), BackgroundColor3 = CARD, Ambient = Color3.fromRGB(200, 200, 200)}, page)
	round(preview)
	local world = make("WorldModel", {}, preview)
	local camera = make("Camera", {FieldOfView = 40}, preview)
	preview.CurrentCamera = camera
	local status = text(page, "", {Position = UDim2.new(0, 0, 1, -36), Size = UDim2.new(0.35, -6, 0, 36), TextSize = 12})
	local toastId = 0
	local function toast(message)
		toastId += 1
		local id = toastId
		status.Text = message
		task.delay(2.5, function()
			if id == toastId then status.Text = "" end
		end)
	end

	local previewId = 0
	local function showPreview(desc)
		previewId += 1
		local id = previewId
		if not desc then return end
		task.spawn(function()
			local ok, model = pcall(buildModel, desc)
			if not ok then return end
			if id ~= previewId then model:Destroy() return end
			world:ClearAllChildren()
			model:PivotTo(CFrame.new())
			model.Parent = world
			camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, -10), Vector3.new(0, -0.3, 0))
		end)
	end

	local chips = scroller(page, {Position = UDim2.fromScale(0.35, 0), Size = UDim2.new(0.65, 0, 0, 38), ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X})
	make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, chips)
	local content = scroller(page, {Position = UDim2.new(0.35, 0, 0, 44), Size = UDim2.new(0.65, 0, 1, -44)})

	local view = 0
	local function newView(grid)
		view += 1
		content:ClearAllChildren()
		content.CanvasPosition = Vector2.zero
		if grid then
			make("UIGridLayout", {CellSize = UDim2.new(0.333, -7, 0, 108), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		else
			make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		end
		make("UIPadding", {PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 7), PaddingTop = UDim.new(0, 3)}, content)
		content.Position = UDim2.new(0.35, 40, 0, 44)
		tween(content, {Position = UDim2.new(0.35, 0, 0, 44)}, 0.3)
		showPreview(current())
		return view
	end

	local function change(edit, message)
		local desc = current()
		if not desc then toast("Still loading...") return false end
		edit(desc)
		toast("Applying...")
		local ok = apply(desc)
		toast(ok and message or "Couldn't apply, try again")
		return ok
	end

	local function card(id, name, worn, onClick)
		local b = button(content, "", onClick, {BackgroundColor3 = worn and PINK or CARD})
		make("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(70, 70), Image = "rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150"}, b)
		text(b, name, {Position = UDim2.fromOffset(3, 75), Size = UDim2.new(1, -6, 0, 30), TextSize = 11})
	end

	local function removeAccessory(desc, id)
		local items, removed = desc:GetAccessories(true), false
		for i = #items, 1, -1 do
			if items[i].AssetId == id then
				table.remove(items, i)
				removed = true
			end
		end
		desc:SetAccessories(items, true)
		return removed
	end

	local function showCategory(category)
		local mine = newView(true)
		local loading = text(content, "Loading...")
		local items = searchCache[category[2]]
		if not items then
			local ok, result = pcall(function()
				local params = CatalogSearchParams.new()
				params.AssetTypes = {Enum.AvatarAssetType[category[2]]}
				return AvatarEditorService:SearchCatalog(params):GetCurrentPage()
			end)
			if ok then items, searchCache[category[2]] = result, result else warn(result) end
		end
		if mine ~= view then return end
		if not items then loading.Text = "Catalog unavailable, tap again to retry" return end
		loading:Destroy()
		local desc = current()
		if not desc then return end
		local worn = {}
		for _, item in desc:GetAccessories(true) do worn[item.AssetId] = true end
		for _, item in items do
			local id = item.Id
			card(id, item.Name, worn[id] or (not category[3] and desc[category[2]] == id), function()
				local ok = change(function(d)
					if not category[3] then
						d[category[2]] = id
					elseif not removeAccessory(d, id) then
						local list = d:GetAccessories(true)
						table.insert(list, {AssetId = id, AccessoryType = Enum.AccessoryType[category[3]], IsLayered = false})
						d:SetAccessories(list, true)
					end
				end, "Outfit updated ✨")
				if ok and mine == view then showCategory(category) end
			end)
		end
	end

	local function showWorn()
		newView(true)
		local desc = current()
		if not desc then toast("Still loading...") return end
		for _, item in desc:GetAccessories(true) do
			card(item.AssetId, "Remove " .. item.AccessoryType.Name, true, function()
				if change(function(d) removeAccessory(d, item.AssetId) end, "Removed") then showWorn() end
			end)
		end
		for _, prop in {"Shirt", "Pants"} do
			if desc[prop] > 0 then
				card(desc[prop], "Remove " .. prop, true, function()
					if change(function(d) d[prop] = 0 end, "Removed") then showWorn() end
				end)
			end
		end
	end

	local function showSkin()
		newView(false)
		local desc = current()
		if not desc then toast("Still loading...") return end
		local picked = desc.HeadColor
		local function paint(d, color)
			for _, prop in SKIN_PROPS do d[prop] = color end
		end
		local swatches = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 1}, content)
		make("UIGridLayout", {CellSize = UDim2.new(1 / 6, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, swatches)
		for i, hex in SKINS do
			local color = Color3.fromHex(hex)
			button(swatches, "", function()
				picked = color
				local trial = current()
				paint(trial, color)
				showPreview(trial)
				toast("Previewing, tap Apply to keep")
			end, {BackgroundColor3 = color, LayoutOrder = i})
		end
		button(content, "Apply skin color", function()
			change(function(d) paint(d, picked) end, "Skin color applied ✨")
		end, {BackgroundColor3 = PINK, TextColor3 = WHITE, LayoutOrder = 2})
		button(content, "Restore original skin", function()
			if change(function(d)
				for _, prop in SKIN_PROPS do d[prop] = original.desc[prop] end
			end, "Skin restored") then showSkin() end
		end, {LayoutOrder = 3})
	end

	local function showReset()
		newView(false)
		button(content, "Restore original clothing", function()
			if change(function(d)
				d.Shirt, d.Pants = original.desc.Shirt, original.desc.Pants
			end, "Clothing restored ✨") then showPreview(current()) end
		end, {LayoutOrder = 1})
		button(content, "Reset whole avatar", function()
			if restoreAll() then
				toast("Original avatar restored ✨")
				showPreview(current())
			end
		end, {LayoutOrder = 2})
	end

	local order = 0
	local function chip(label, onClick)
		order += 1
		button(chips, label, onClick, {Size = UDim2.fromOffset(74, 30), TextSize = 13, LayoutOrder = order})
	end
	chip("Worn", showWorn)
	for _, category in CATEGORIES do
		chip(category[1], function() showCategory(category) end)
	end
	chip("Skin", showSkin)
	chip("Reset", showReset)

	local serverTabs = {}
	for _, child in tabBar:GetChildren() do
		if child:IsA("TextButton") then table.insert(serverTabs, child) end
	end
	table.sort(serverTabs, function(a, b) return a.Position.X.Scale < b.Position.X.Scale end)
	local count = #serverTabs + 1
	local saved = {} -- server tab colours, put back when leaving Avatar

	local avatarTab
	local function openAvatar()
		if page.Visible then return end
		for _, tab in serverTabs do
			saved[tab] = {tab.BackgroundColor3, tab.TextColor3}
			tab.BackgroundColor3, tab.TextColor3 = CARD, INK
		end
		tween(avatarTab, {BackgroundColor3 = PINK, TextColor3 = WHITE})
		page.Position = holder.Position + UDim2.fromScale(0.25, 0)
		page.Visible = true
		tween(page, {Position = holder.Position}, 0.3)
		showWorn()
	end
	avatarTab = button(tabBar, "♥ Avatar", openAvatar, {Size = UDim2.new(1 / count, -6, 1, 0), Position = UDim2.new((count - 1) / count, 3, 0, 0)})

	for i, tab in serverTabs do
		tab.Size = UDim2.new(1 / count, -6, 1, 0)
		tab.Position = UDim2.new((i - 1) / count, 3, 0, 0)
		tab.Activated:Connect(function()
			if not page.Visible then return end
			page.Visible = false
			tween(avatarTab, {BackgroundColor3 = CARD, TextColor3 = INK})
			for other, colors in saved do
				other.BackgroundColor3, other.TextColor3 = colors[1], colors[2]
			end
		end)
	end
	if #serverTabs == 0 then openAvatar() end

	-- keep the custom look after respawning
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid")
		task.wait(1.5) -- let the normal appearance arrive first
		original = nil
		if look then apply(look:Clone()) end
	end)
	return
end

local Players = game:GetService("Players")

-- Add friends' UserIds here if they should be admin too
local ADMINS = {
	-- [123456789] = true,
}

local STATUE_NAME = "StatueScript" -- script inside your statue
local BAG_NAME = "BagScript"       -- script inside your bag


local CHALLENGES_NAME = "challenge" -- folder or model name, lowercase here

local votes = {}   -- [voter UserId] = target UserId
local voteLog = {} -- every vote, oldest first
local esp = {}     -- [admin UserId] = { [item name] = list of markers }

local EVERYONE_IS_ADMIN = true -- true gives EVERY player fly, noclip, auto win, etc.

local function isAdmin(player)
	if EVERYONE_IS_ADMIN then return true end
	local isOwner = game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
	-- anyone testing in Studio is admin
	local testing = game:GetService("RunService"):IsStudio()
	return testing or isOwner or ADMINS[player.UserId] == true
end

-- Shows a text box only on this player's screen
local function showText(player, text, seconds)
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then return end

	local old = playerGui:FindFirstChild("AdminMessage")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AdminMessage"
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.6, 0.3)
	label.Position = UDim2.fromScale(0.2, 0.15)
	label.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.GothamMedium
	label.Text = text
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 12)
	local limit = Instance.new("UITextSizeConstraint", label)
	limit.MaxTextSize = 28
	label.Parent = gui

	gui.Parent = playerGui
	task.delay(seconds or 6, function()
		gui:Destroy()
	end)
end

-- the model or part that holds a script with this name
local function itemOf(object, scriptName)
	if object.Name ~= scriptName or not object:IsA("LuaSourceContainer") then return nil end
	local holder = object.Parent
	while holder and holder ~= workspace do
		if holder:IsA("PVInstance") then return holder end
		holder = holder.Parent
	end
	return nil
end

local function labelOf(scriptName)
	return scriptName == STATUE_NAME and "Statue" or "Bag"
end

-- ESP: outline + name + distance, only on this admin's screen
local function clearEsp(player, itemName)
	local mine = esp[player.UserId]
	if not mine or not mine[itemName] then return end
	for _, m in mine[itemName] do
		m.highlight:Destroy()
		m.billboard:Destroy()
	end
	mine[itemName] = nil
end

local function refreshEsp(player, itemName)
	local playerGui = player:FindFirstChild("PlayerGui")
	local mine = esp[player.UserId]
	if not playerGui or not mine or not mine[itemName] then return 0 end
	local list = mine[itemName]

	-- pick up new or respawned items
	for _, object in workspace:GetDescendants() do
		local item = itemOf(object, itemName)
		if item and not list[item] then
			local color = itemName == STATUE_NAME and Color3.fromRGB(255, 220, 0) or Color3.fromRGB(0, 220, 255)

			local highlight = Instance.new("Highlight")
			highlight.Adornee = item
			highlight.FillColor = color
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = playerGui

			local billboard = Instance.new("BillboardGui")
			billboard.Adornee = item
			billboard.AlwaysOnTop = true
			billboard.Size = UDim2.fromOffset(140, 30)
			billboard.ResetOnSpawn = false
			local label = Instance.new("TextLabel", billboard)
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.TextColor3 = color
			label.TextStrokeTransparency = 0
			label.TextSize = 16
			label.Font = Enum.Font.GothamBold
			billboard.Parent = playerGui

			list[item] = {highlight = highlight, billboard = billboard, label = label}
		end
	end

	local count = 0
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for item, m in list do
		if not item:IsDescendantOf(workspace) then
			m.highlight:Destroy()
			m.billboard:Destroy()
			list[item] = nil
		else
			count += 1
			local distance = root and math.floor((item:GetPivot().Position - root.Position).Magnitude)
			m.label.Text = labelOf(itemName) .. (distance and (" [" .. distance .. "]") or "")
		end
	end
	return count
end

local function toggleEsp(player, itemName)
	esp[player.UserId] = esp[player.UserId] or {}
	if esp[player.UserId][itemName] then
		clearEsp(player, itemName)
		return false
	end
	esp[player.UserId][itemName] = {}
	if refreshEsp(player, itemName) == 0 then
		showText(player, "No " .. labelOf(itemName) .. " yet, will mark it when it appears", 3)
	end
	return true
end

local function teleportTo(player, itemName)
	if not player.Character then return end
	for _, object in workspace:GetDescendants() do
		local item = itemOf(object, itemName)
		if item then
			player.Character:PivotTo(item:GetPivot() + Vector3.new(0, 5, 0))
			return
		end
	end
	showText(player, "No " .. labelOf(itemName) .. " found", 3)
end

local function win(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end
	local wins = stats:FindFirstChild("Wins")
	if not wins then
		wins = Instance.new("IntValue")
		wins.Name = "Wins"
		wins.Parent = stats
	end
	wins.Value += 1

	for _, p in Players:GetPlayers() do
		showText(p, "🏆 " .. player.DisplayName .. " wins!", 5)
	end
end

local function showVotes(admin)
	local lines = {}
	for voterId, targetId in votes do
		local voter = Players:GetPlayerByUserId(voterId)
		local target = Players:GetPlayerByUserId(targetId)
		if voter and target then
			table.insert(lines, voter.DisplayName .. " → " .. target.DisplayName)
		end
	end
	showText(admin, #lines > 0 and table.concat(lines, "\n") or "No votes yet", 8)
end

local function showMyVoters(player)
	local names = {}
	for voterId, targetId in votes do
		local voter = Players:GetPlayerByUserId(voterId)
		if targetId == player.UserId and voter then
			table.insert(names, voter.DisplayName)
		end
	end
	showText(player, #names > 0 and ("Voted for you (" .. #names .. "):\n" .. table.concat(names, "\n")) or "Nobody has voted for you", 8)
end

local function showLog(player)
	local first = math.max(1, #voteLog - 9) -- last 10
	local lines = {}
	for i = first, #voteLog do
		table.insert(lines, voteLog[i])
	end
	showText(player, #lines > 0 and table.concat(lines, "\n") or "Vote log is empty", 10)
end

-- parts with a TouchInterest somewhere under Challenges
local function challengeParts()
	local parts = {}
	for _, object in workspace:GetDescendants() do
		if object:IsA("TouchTransmitter") and object.Parent:IsA("BasePart") then
			local holder = object.Parent
			while holder and holder ~= workspace do
				if holder.Name:lower() == CHALLENGES_NAME then
					table.insert(parts, object.Parent)
					break
				end
				holder = holder.Parent
			end
		end
	end
	return parts
end

local AUTOWIN_HEIGHT = 3.5 -- studs above the part; raise if you still hit the floor

-- one teleport per press, no repeating
local function goToChallenge(player)
	local part = challengeParts()[1]
	if not part then
		showText(player, "No TouchInterest under Challenge yet", 3)
		return
	end
	if player.Character then
		local top = part.Position + Vector3.new(0, part.Size.Y / 2 + AUTOWIN_HEIGHT, 0)
		player.Character:PivotTo(CFrame.new(top))
	end
end

local function run(player, cmd, targetId)
	-- Everyone can vote
	if cmd == "vote" then
		if type(targetId) ~= "number" then return end
		local target = Players:GetPlayerByUserId(targetId)
		if not target then return end
		votes[player.UserId] = targetId
		table.insert(voteLog, os.date("!%H:%M:%S") .. "  " .. player.DisplayName .. " → " .. target.DisplayName)
		showText(player, "You voted for " .. target.DisplayName, 3)
		return
	end

	-- Checked on the server so others can't fake admin
	if not isAdmin(player) then return end

	if cmd == "win" then
		win(player)
	elseif cmd == "autowin" then
		goToChallenge(player)
	elseif cmd == "statueesp" then
		return toggleEsp(player, STATUE_NAME)
	elseif cmd == "bagesp" then
		return toggleEsp(player, BAG_NAME)
	elseif cmd == "statue" then
		teleportTo(player, STATUE_NAME)
	elseif cmd == "bag" then
		teleportTo(player, BAG_NAME)
	elseif cmd == "myvoters" then
		showMyVoters(player)
	elseif cmd == "votes" then
		showVotes(player)
	elseif cmd == "votelog" then
		showLog(player)
	elseif cmd == "resetvotes" then
		table.clear(votes)
		table.clear(voteLog)
		showText(player, "Votes cleared", 3)
	end
end

---------------------------------------------------------------- movement
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local FLY_SPEED = 50
local states = {} -- [UserId] = per-player state

local function stateOf(player)
	local s = states[player.UserId]
	if not s then
		s = {vertical = 0}
		states[player.UserId] = s
	end
	return s
end

local function partsOfPlayer(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

local function clearNoclip(s)
	if s.noclipFolder then s.noclipFolder:Destroy() end
	s.noclipFolder, s.ignored = nil, nil
end

local function setFly(player, on)
	local s = stateOf(player)
	if s.mover then s.mover:Destroy() end
	if s.attachment then s.attachment:Destroy() end
	s.mover, s.attachment, s.vertical, s.flying = nil, nil, 0, false
	clearNoclip(s) -- rebuilt on the next step, so the floor is solid again
	if not on then return true end

	local _, _, root = partsOfPlayer(player)
	if not root then return false end
	s.attachment = Instance.new("Attachment")
	s.attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = s.attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.MaxForce = 1e6
	mover.VectorVelocity = Vector3.new(0, 12, 0) -- gentle lift off
	mover.Parent = root
	s.mover, s.flying = mover, true
	s.liftUntil = os.clock() + 0.3
	return true
end

local BODY = {HumanoidRootPart = true, Head = true, Torso = true, UpperTorso = true, LowerTorso = true}

-- Turns off collision between this character and nearby objects only.
-- While walking, floors (anything below knee height) stay solid.
local function stepNoclip(player, s)
	local character, humanoid, root = partsOfPlayer(player)
	if not character then return end
	if not s.noclipFolder or s.noclipFolder.Parent ~= character then
		clearNoclip(s)
		s.noclipFolder = Instance.new("Folder")
		s.noclipFolder.Name = "NoclipLinks"
		s.noclipFolder.Parent = character
		s.ignored = {}
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {character}
	local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	if humanoid.RigType == Enum.HumanoidRigType.R6 then feet -= 2 end

	for _, part in workspace:GetPartBoundsInRadius(root.Position, 12, params) do
		if s.ignored[part] or not part.CanCollide then continue end
		local c, size = part.CFrame, part.Size
		local top = c.Y + (math.abs(c.RightVector.Y) * size.X + math.abs(c.UpVector.Y) * size.Y
			+ math.abs(c.LookVector.Y) * size.Z) / 2
		if not s.flying and top <= feet + 1.5 then continue end
		s.ignored[part] = true
		for _, body in character:GetChildren() do
			if body:IsA("BasePart") and BODY[body.Name] then
				local link = Instance.new("NoCollisionConstraint")
				link.Part0, link.Part1 = body, part
				link.Parent = s.noclipFolder
			end
		end
	end
end

RunService.Heartbeat:Connect(function()
	for userId, s in states do
		local player = Players:GetPlayerByUserId(userId)
		if not player then continue end
		if s.mover and os.clock() > s.liftUntil then
			local _, humanoid = partsOfPlayer(player)
			if humanoid then
				s.mover.VectorVelocity = (humanoid.MoveDirection + Vector3.new(0, s.vertical, 0)) * FLY_SPEED
			end
		end
		if s.noclip then stepNoclip(player, s) end
	end
end)

---------------------------------------------------------------- interface
local PINK = Color3.fromRGB(255, 143, 186)
local LILAC = Color3.fromRGB(184, 160, 255)
local CREAM = Color3.fromRGB(255, 247, 251)
local CARD = Color3.fromRGB(255, 232, 243)
local INK = Color3.fromRGB(92, 62, 100)
local GREY = Color3.fromRGB(205, 196, 212)
local WHITE = Color3.new(1, 1, 1)

local function tween(object, props, seconds, style)
	TweenService:Create(object, TweenInfo.new(seconds or 0.2, style or Enum.EasingStyle.Quint), props):Play()
end

local function make(class, props, parent)
	local object = Instance.new(class)
	for key, value in props do object[key] = value end
	object.Parent = parent
	return object
end

local function round(object, radius)
	make("UICorner", {CornerRadius = UDim.new(0, radius or 12)}, object)
end

local function text(parent, value, props)
	local label = make("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = INK,
		TextSize = 15, TextWrapped = true, Text = value,
	}, parent)
	for key, v in props or {} do label[key] = v end
	return label
end

-- MouseButton1Click is used because Activated never fires on the server.
-- AutoButtonColor gives instant hover feedback on the player's own device.
local function button(parent, value, onClick, props)
	local b = make("TextButton", {
		BackgroundColor3 = CARD, TextColor3 = INK, Font = Enum.Font.FredokaOne,
		TextSize = 15, Text = value, AutoButtonColor = true, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 40),
	}, parent)
	for key, v in props or {} do b[key] = v end
	round(b)
	local scale = make("UIScale", {}, b)
	b.MouseEnter:Connect(function() tween(scale, {Scale = 1.03}, 0.12) end)
	b.MouseLeave:Connect(function() tween(scale, {Scale = 1}, 0.12) end)
	b.MouseButton1Click:Connect(function()
		scale.Scale = 0.94
		tween(scale, {Scale = 1}, 0.25, Enum.EasingStyle.Back)
		local ok, err = pcall(onClick, b)
		if not ok then warn(err) end
	end)
	return b
end

local function makeMenu(player)
	local playerGui = player:WaitForChild("PlayerGui")
	if playerGui:FindFirstChild("AdminUI") then return end
	local s = stateOf(player)
	local admin = isAdmin(player)

	local gui = make("ScreenGui", {Name = "AdminUI", ResetOnSpawn = false, DisplayOrder = 5})

	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 20),
		Size = UDim2.fromScale(0.9, 0.75), BackgroundColor3 = CREAM, Visible = false,
	}, gui)
	round(window, 22)
	make("UISizeConstraint", {MaxSize = Vector2.new(440, 440)}, window)
	make("UIStroke", {Color = PINK, Thickness = 2}, window)
	local windowScale = make("UIScale", {Scale = 0.6}, window)

	local header = make("Frame", {Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = WHITE}, window)
	round(header, 16)
	make("UIGradient", {Color = ColorSequence.new(PINK, LILAC)}, header)
	text(header, "✿ Maverick ✿", {Size = UDim2.fromScale(1, 1), TextColor3 = WHITE, TextSize = 20})

	local open = false
	local function setOpen(value)
		open = value
		if open then
			window.Visible = true
			tween(windowScale, {Scale = 1}, 0.35, Enum.EasingStyle.Back)
		else
			tween(windowScale, {Scale = 0.6}, 0.18)
			task.delay(0.18, function()
				if not open then window.Visible = false end
			end)
		end
	end
	button(gui, "♡ Menu", function() setOpen(not open) end, {
		Size = UDim2.fromOffset(100, 38), AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 0.12, 14), BackgroundColor3 = PINK, TextColor3 = WHITE,
	})

	local toastLabel = text(gui, "", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -90),
		Size = UDim2.fromOffset(340, 70), BackgroundTransparency = 0, BackgroundColor3 = LILAC, TextColor3 = WHITE,
	})
	round(toastLabel)
	local toastId = 0
	local function toast(message)
		toastId += 1
		local id = toastId
		toastLabel.Text = message
		tween(toastLabel, {Position = UDim2.new(0.5, 0, 0, 12)}, 0.3, Enum.EasingStyle.Back)
		task.delay(message:find("failed") and 10 or 2.5, function()
			if id == toastId then tween(toastLabel, {Position = UDim2.new(0.5, 0, 0, -90)}) end
		end)
	end

	local function scroller(parent, props)
		local frame = make("ScrollingFrame", {
			BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
			ScrollBarImageColor3 = PINK, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		}, parent)
		for key, v in props do frame[key] = v end
		return frame
	end

	local function list(parent)
		make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, parent)
		make("UIPadding", {PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 3)}, parent)
	end

	-- tabs
	local names = admin and {"✈ Move", "★ Tools"} or {}
	local tabBar = make("Frame", {Name = "TabBar", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 54), Size = UDim2.new(1, -16, 0, 32)}, window)
	local holder = make("Frame", {Name = "Holder", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(8, 94), Size = UDim2.new(1, -16, 1, -102)}, window)
	local pages, tabs = {}, {}
	local function showTab(name)
		for key, page in pages do
			page.Visible = key == name
			tween(tabs[key], {BackgroundColor3 = key == name and PINK or CARD, TextColor3 = key == name and WHITE or INK})
		end
		pages[name].Position = UDim2.fromScale(0.25, 0)
		tween(pages[name], {Position = UDim2.new()}, 0.3)
	end
	for i, name in names do
		tabs[name] = button(tabBar, name, function() showTab(name) end, {
			Size = UDim2.new(1 / #names, -6, 1, 0), Position = UDim2.new((i - 1) / #names, 3, 0, 0),
		})
		pages[name] = make("Frame", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false}, holder)
	end

	local function toggleRow(parent, label, initial, onToggle)
		local on = initial
		local row, switch, knob
		local function paint()
			row.Text = "   " .. label .. (on and "  •  ON" or "  •  OFF")
			tween(switch, {BackgroundColor3 = on and PINK or GREY})
			tween(knob, {Position = UDim2.fromOffset(on and 23 or 3, 3)}, 0.25, Enum.EasingStyle.Back)
		end
		local function set(value)
			on = value
			paint()
		end
		row = button(parent, "", function()
			local result = onToggle(not on)
			set(result == true)
			toast(label .. (on and " is ON ✨" or " is OFF"))
		end, {TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 46)})
		switch = make("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(44, 24), BackgroundColor3 = GREY}, row)
		round(switch, 12)
		knob = make("Frame", {Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = WHITE}, switch)
		round(knob, 9)
		paint()
		return set
	end

	if admin then
		local move = pages["✈ Move"]
		list(move)

		-- floating up / hover / down pad, only visible while flying
		local pad = make("Frame", {BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.45, 0), Size = UDim2.fromOffset(84, 142)}, gui)
		for i, entry in {{"▲ Up", 1}, {"● Hover", 0}, {"▼ Down", -1}} do
			button(pad, entry[1], function() s.vertical = entry[2] end, {Position = UDim2.fromOffset(0, (i - 1) * 50), Size = UDim2.fromOffset(84, 42)})
		end

		local paintFly = toggleRow(move, "Fly", s.flying == true, function(value)
			local ok = setFly(player, value)
			if not ok then toast("Wait for your character to load") end
			pad.Visible = value and ok
			return value and ok
		end)
		toggleRow(move, "Noclip", s.noclip == true, function(value)
			s.noclip = value
			if not value then clearNoclip(s) end
			return value
		end)
		text(move, "Fly: steer with WASD or the thumbstick, and use the ▲ ● ▼ buttons for height.", {Size = UDim2.new(1, 0, 0, 40)})

		-- flying ends on respawn; noclip stays on and re-attaches by itself
		s.onRespawn = function()
			setFly(player, false)
			pad.Visible = false
			paintFly(false)
		end

		local tools = scroller(pages["★ Tools"], {Size = UDim2.fromScale(1, 1)})
		list(tools)
		for _, c in {{"Auto Win", "autowin"}, {"Go to Statue", "statue"}, {"Go to Bag", "bag"}, {"Vote Log", "votelog"}} do
			button(tools, c[1], function()
				run(player, c[2])
				toast(c[1] .. " used")
			end)
		end
		for _, c in {{"Statue ESP", "statueesp", STATUE_NAME}, {"Bag ESP", "bagesp", BAG_NAME}} do
			local mine = esp[player.UserId] or {}
			toggleRow(tools, c[1], mine[c[3]] ~= nil, function()
				return run(player, c[2])
			end)
		end
	end

	gui.Parent = playerGui
	if admin then showTab(names[1]) end
end

local function watch(player)
	player.CharacterAdded:Connect(function()
		local s = stateOf(player)
		if s.onRespawn then s.onRespawn() end
	end)
	makeMenu(player)
end

-- keeps ESP distances and new items up to date
task.spawn(function()
	while task.wait(0.5) do
		for userId, mine in esp do
			local player = Players:GetPlayerByUserId(userId)
			if player then
				for itemName in mine do
					refreshEsp(player, itemName)
				end
			end
		end
	end
end)

Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	task.spawn(watch, player)
end

Players.PlayerRemoving:Connect(function(player)
	votes[player.UserId] = nil
	esp[player.UserId] = nil
	states[player.UserId] = nil
end)
