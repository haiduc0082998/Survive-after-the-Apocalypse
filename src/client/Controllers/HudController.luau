--!strict
-- HudController: input (melee swing, guns, eat/drink/bandage, reload), HUD (day/night, generator,
-- health, hunger, thirst, inventory, boss), notifications and the workbench panel.
-- Never decides anything — it only displays what the server replicated.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local HudController = {}

local DARK = Color3.fromRGB(20, 20, 22)
local RED = Color3.fromRGB(230, 70, 70)
local ORANGE = Color3.fromRGB(255, 160, 60)
local GOLD = Color3.fromRGB(255, 215, 80)
local WHITE = Color3.new(1, 1, 1)
local GREEN_BTN = Color3.fromRGB(50, 110, 60)
local GREY_BTN = Color3.fromRGB(45, 45, 50)
local DONE_BTN = Color3.fromRGB(60, 60, 60)

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(className)
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function corner(o: Instance, r: number?)
	make("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
end

local function label(props: { [string]: any }, parent: Instance): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.GothamBold
	if props.TextScaled == nil then
		props.TextScaled = true
	end
	props.TextColor3 = props.TextColor3 or WHITE
	return make("TextLabel", props, parent)
end

-- A labelled progress bar; returns (frame, fill, text)
local function bar(parent: Instance, pos: UDim2, size: UDim2, color: Color3, anchor: Vector2?): (Frame, Frame, TextLabel)
	local back = make("Frame", {
		AnchorPoint = anchor or Vector2.new(0, 0),
		Position = pos,
		Size = size,
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
	}, parent)
	corner(back, 6)
	local fill = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = color }, back)
	corner(fill, 6)
	local text = label({ Size = UDim2.new(1, 0, 1, 0), TextStrokeTransparency = 0.5, ZIndex = 2, Text = "" }, back)
	return back, fill, text
end

local function formatTime(seconds: number): string
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function HudController.start()
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
	local remotes = ReplicatedStorage:WaitForChild("CityRemotes")
	local shootEvent = remotes:WaitForChild("Shoot") :: RemoteEvent
	local reloadEvent = remotes:WaitForChild("Reload") :: RemoteEvent
	local swingEvent = remotes:WaitForChild("Swing") :: RemoteEvent
	local useEvent = remotes:WaitForChild("Use") :: RemoteEvent
	local craftFunction = remotes:WaitForChild("Craft") :: RemoteFunction
	local hitEvent = remotes:WaitForChild("Hit") :: RemoteEvent
	local notifyEvent = remotes:WaitForChild("Notify") :: RemoteEvent

	local player = Players.LocalPlayer
	local mouse = player:GetMouse()

	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	local gui = make("ScreenGui", { Name = "CityHUD", ResetOnSpawn = false, IgnoreGuiInset = true }, player:WaitForChild("PlayerGui"))

	-- ===== Top: day/night + status =====
	local top = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.new(0, 360, 0, 66),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
	}, gui)
	corner(top)
	local phaseLabel = label({ Size = UDim2.new(1, 0, 0.55, 0), Font = Enum.Font.GothamBlack, TextColor3 = GOLD, Text = Config.GAME_NAME }, top)
	local statusLabel = label({
		Position = UDim2.new(0, 0, 0.55, 0),
		Size = UDim2.new(1, 0, 0.4, 0),
		Font = Enum.Font.GothamMedium,
		Text = "Đang chờ...",
	}, top)

	local _, fireFill, fireText = bar(gui, UDim2.new(0.5, 0, 0, 116), UDim2.new(0, 360, 0, 20), ORANGE, Vector2.new(0.5, 0))
	local bossBack, bossFill, bossText = bar(gui, UDim2.new(0.5, 0, 0, 142), UDim2.new(0, 420, 0, 22), Color3.fromRGB(170, 30, 30), Vector2.new(0.5, 0))
	bossBack.Visible = false

	local warnLabel = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 170),
		Size = UDim2.new(0, 420, 0, 24),
		TextColor3 = Color3.fromRGB(255, 120, 120),
		TextStrokeTransparency = 0.4,
		Text = "",
		Visible = false,
	}, gui)

	-- ===== Bottom left: tool, hunger, health =====
	local toolLabel = label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -152),
		Size = UDim2.new(0, 280, 0, 30),
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.5,
		Text = "",
	}, gui)
	local infectBack, infectFill, infectText = bar(gui, UDim2.new(0, 16, 1, -118), UDim2.new(0, 280, 0, 24), Color3.fromRGB(150, 70, 200), Vector2.new(0, 1))
	infectBack.Visible = false
	local staminaBack, staminaFill = bar(gui, UDim2.new(0.5, 0, 1, -22), UDim2.new(0, 240, 0, 8), Color3.fromRGB(230, 220, 120), Vector2.new(0.5, 1))
	staminaBack.Visible = false

	-- red flash when hurt
	local hurtFlash = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(180, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 0,
	}, gui)

	-- radio broadcast line
	local radioLabel = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -190),
		Size = UDim2.new(0, 640, 0, 26),
		Font = Enum.Font.GothamMedium,
		TextColor3 = Color3.fromRGB(200, 230, 200),
		TextStrokeTransparency = 0.5,
		TextTransparency = 1,
		Text = "",
	}, gui)
	local _, thirstFill, thirstText = bar(gui, UDim2.new(0, 16, 1, -84), UDim2.new(0, 280, 0, 24), Color3.fromRGB(70, 150, 230), Vector2.new(0, 1))
	local _, hungerFill, hungerText = bar(gui, UDim2.new(0, 16, 1, -50), UDim2.new(0, 280, 0, 24), ORANGE, Vector2.new(0, 1))
	local _, hpFill, hpText = bar(gui, UDim2.new(0, 16, 1, -16), UDim2.new(0, 280, 0, 28), Color3.fromRGB(90, 200, 90), Vector2.new(0, 1))

	-- ===== Bottom right: resources =====
	local resPanel = make("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(0, 230, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
	}, gui)
	corner(resPanel)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, resPanel)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, resPanel)
	local resLabels: { [string]: TextLabel } = {}
	for i, res in ipairs(Config.ITEMS) do
		resLabels[res] = label({
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
		}, resPanel)
	end
	label({
		LayoutOrder = 9,
		Size = UDim2.new(1, 0, 0, 34),
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 190),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "F ăn · G uống · H băng · V thuốc\nR nạp · C bàn · Shift chạy · L đèn",
	}, resPanel)

	-- ===== Crafting panel =====
	local craftPanel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.55, 0),
		Size = UDim2.new(0, 380, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.08,
		Visible = false,
	}, gui)
	corner(craftPanel)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, craftPanel)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, craftPanel)
	label({ LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 26), Font = Enum.Font.GothamBlack, TextColor3 = GOLD, Text = "🔨 NÂNG CẤP CĂN CỨ & CHẾ TẠO" }, craftPanel)

	local craftBtns: { [string]: TextButton } = {}
	for i, id in ipairs(Config.RECIPE_ORDER) do
		local b = make("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 48),
			BackgroundColor3 = GREY_BTN,
			Font = Enum.Font.GothamMedium,
			TextSize = 15,
			TextWrapped = true,
			TextColor3 = WHITE,
			Text = "",
		}, craftPanel)
		corner(b, 6)
		craftBtns[id] = b
	end
	local closeBtn = make("TextButton", {
		LayoutOrder = 99,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = RED,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = WHITE,
		Text = "Đóng",
	}, craftPanel)
	corner(closeBtn, 6)

	-- ===== Toast, banner, hit marker =====
	local toast = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.new(0, 420, 0, 30),
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		Text = "",
	}, gui)
	local banner = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.38, 0),
		Size = UDim2.new(0, 640, 0, 80),
		Font = Enum.Font.GothamBlack,
		TextColor3 = GOLD,
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		Text = "",
	}, gui)
	local hitMarker = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, 26, 0, 26),
		Font = Enum.Font.GothamBlack,
		Text = "✕",
		TextTransparency = 1,
		ZIndex = 5,
	}, gui)

	local function showToast(text: string, good: boolean)
		toast.Text = text
		toast.TextColor3 = if good then Color3.fromRGB(140, 255, 140) else Color3.fromRGB(255, 130, 130)
		toast.TextTransparency = 0
		toast.TextStrokeTransparency = 0.4
		TweenService:Create(toast, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end

	local function showBanner(text: string, color: Color3)
		banner.Text = text
		banner.TextColor3 = color
		banner.TextTransparency = 0
		banner.TextStrokeTransparency = 0.3
		banner.Size = UDim2.new(0, 420, 0, 55)
		TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.new(0, 640, 0, 80) }):Play()
		TweenService:Create(banner, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 2), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end

	notifyEvent.OnClientEvent:Connect(function(message: string, good: boolean)
		showToast(message, good)
	end)

	hitEvent.OnClientEvent:Connect(function(headshot: boolean, kill: boolean)
		local mousePos = UserInputService:GetMouseLocation()
		hitMarker.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
		hitMarker.TextColor3 = if kill then RED elseif headshot then GOLD else WHITE
		hitMarker.TextTransparency = 0
		hitMarker.Size = UDim2.new(0, if kill then 38 else 26, 0, if kill then 38 else 26)
		TweenService:Create(hitMarker, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
	end)

	-- =====================================================================
	-- HUD UPDATES
	-- =====================================================================
	local function getRoot(): BasePart?
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root else nil
	end

	local function isAlive(): boolean
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end

	local function inFireLight(): boolean
		local root = getRoot()
		local radius = (workspace:GetAttribute("LightRadius") or 0) :: number
		if not root or radius <= 0 then
			return false
		end
		local camp = Config.BASE_POSITION
		return Vector3.new(root.Position.X - camp.X, 0, root.Position.Z - camp.Z).Magnitude < radius
	end

	local function updateTop()
		local state = workspace:GetAttribute("State") or "Waiting"
		local day = (workspace:GetAttribute("Day") or 0) :: number
		local timer = (workspace:GetAttribute("Timer") or 0) :: number

		if state == "Day" then
			phaseLabel.Text = "☀ NGÀY " .. day .. "  ·  " .. formatTime(timer)
			phaseLabel.TextColor3 = GOLD
			local bossNote = if Config.isBossNight(day) then "  ⚠ Đêm nay có " .. Config.BOSS_NAME .. "!" else ""
			statusLabel.Text = "Lục nhà tìm đồ, đập đồ lấy vật liệu" .. bossNote
		elseif state == "Night" then
			phaseLabel.Text = "🌙 ĐÊM " .. day .. "  ·  " .. formatTime(timer)
			phaseLabel.TextColor3 = Color3.fromRGB(150, 170, 255)
			statusLabel.Text = (workspace:GetAttribute("Zombies") or 0) .. " zombie ngoài kia"
		elseif state == "GameOver" then
			phaseLabel.Text = "BẠN ĐÃ GỤC"
			phaseLabel.TextColor3 = RED
			statusLabel.Text = "Kỷ lục: " .. (workspace:GetAttribute("BestNight") or 0) .. " đêm"
		elseif state == "Victory" then
			phaseLabel.Text = "🏆 CHIẾN THẮNG!"
			phaseLabel.TextColor3 = GOLD
			statusLabel.Text = "Đã sống sót " .. Config.NIGHTS_TO_WIN .. " đêm"
		else
			phaseLabel.Text = Config.GAME_NAME
			phaseLabel.TextColor3 = GOLD
			statusLabel.Text = "Sống sót " .. Config.NIGHTS_TO_WIN .. " đêm để chiến thắng"
		end

		if state == "Night" and not isAlive() then
			warnLabel.Text = "Bạn đã gục – sẽ hồi sinh lúc bình minh"
			warnLabel.Visible = true
		elseif state == "Night" and not inFireLight() then
			warnLabel.Text = "⚠ Bạn đang ở ngoài ánh đèn căn cứ!"
			warnLabel.Visible = true
		else
			warnLabel.Visible = false
		end
	end

	local function updateFire()
		local fuel = (workspace:GetAttribute("Fuel") or 0) :: number
		local max = (workspace:GetAttribute("MaxFuel") or 1) :: number
		local lvl = (workspace:GetAttribute("LightLevel") or 1) :: number
		local ratio = math.clamp(fuel / math.max(max, 1), 0, 1)
		fireFill.Size = UDim2.new(ratio, 0, 1, 0)
		fireFill.BackgroundColor3 = RED:Lerp(ORANGE, ratio)
		fireText.Text = if fuel > 0
			then string.format("⚡ Máy phát · đèn cấp %d · xăng %d%%", lvl, math.floor(ratio * 100))
			else "⚡ MÁY PHÁT HẾT XĂNG! Đèn đã tắt!"
	end

	local function updateBoss()
		local hp = (workspace:GetAttribute("BossHealth") or 0) :: number
		local max = (workspace:GetAttribute("BossMaxHealth") or 1) :: number
		bossBack.Visible = hp > 0
		bossFill.Size = UDim2.new(math.clamp(hp / math.max(max, 1), 0, 1), 0, 1, 0)
		bossText.Text = Config.BOSS_NAME .. "  " .. hp .. " / " .. max
	end

	local function updateResources()
		for _, res in ipairs(Config.ITEMS) do
			resLabels[res].Text = Config.ITEM_ICONS[res] .. " " .. Config.ITEM_NAMES[res] .. ": " .. (player:GetAttribute(res) or 0)
		end
		local infection = (player:GetAttribute("Infection") or 0) :: number
		infectBack.Visible = infection > 0
		infectFill.Size = UDim2.new(math.clamp(infection / Config.INFECT_MAX, 0, 1), 0, 1, 0)
		infectText.Text = if infection >= Config.INFECT_MAX
			then "☣ NHIỄM NẶNG! Uống kháng sinh (V)"
			else "☣ Nhiễm trùng: " .. math.floor(infection) .. "%"
		local thirst = (player:GetAttribute("Thirst") or 0) :: number
		thirstFill.Size = UDim2.new(math.clamp(thirst / Config.THIRST_MAX, 0, 1), 0, 1, 0)
		thirstText.Text = if thirst <= 0 then "💧 KHÁT KHÔ! Uống nước đi (G)" else "💧 Nước: " .. math.floor(thirst)
		local hunger = (player:GetAttribute("Hunger") or 0) :: number
		local ratio = math.clamp(hunger / Config.HUNGER_MAX, 0, 1)
		hungerFill.Size = UDim2.new(ratio, 0, 1, 0)
		hungerText.Text = if hunger <= 0 then "🥫 ĐÓI LẢ! Ăn gì đi (F)" else "🥫 No: " .. math.floor(hunger)
	end

	local LEVEL_ATTR = { Light = "LightLevel", Fence = "FenceLevel", Turret = "TurretLevel" }

	local function updateCraft()
		for id, btn in pairs(craftBtns) do
			local recipe = Config.Recipes[id]
			local attr = (LEVEL_ATTR :: any)[id]
			local level = if attr then ((workspace:GetAttribute(attr) or 0) :: number) else 0
			local cost = Config.getRecipeCost(id, level)
			local title = if attr then recipe.Title .. " (cấp " .. level .. "/" .. Config.getMaxLevel(id) .. ")" else recipe.Title
			if not cost then
				btn.Text = title .. "  · TỐI ĐA\n" .. recipe.Desc
				btn.BackgroundColor3 = DONE_BTN
			else
				local affordable = true
				for item, need in pairs(cost) do
					if ((player:GetAttribute(item) or 0) :: number) < need then
						affordable = false
					end
				end
				btn.Text = title .. "   " .. Config.formatCost(cost) .. "\n" .. recipe.Desc
				btn.BackgroundColor3 = if affordable then GREEN_BTN else GREY_BTN
			end
		end
	end

	local lastState = workspace:GetAttribute("State")
	workspace:GetAttributeChangedSignal("State"):Connect(function()
		local state = workspace:GetAttribute("State")
		local day = (workspace:GetAttribute("Day") or 0) :: number
		if state ~= lastState then
			if state == "Night" then
				if Config.isBossNight(day) then
					showBanner("⚠ ĐÊM " .. day .. ": " .. Config.BOSS_NAME .. " ĐANG TỚI!", RED)
				else
					showBanner("🌙 ĐÊM " .. day .. " – về căn cứ, ở trong ánh đèn!", Color3.fromRGB(150, 170, 255))
				end
			elseif state == "Day" then
				showBanner(if day == 1 then "☀ NGÀY 1 – lục nhà tìm đồ, kiếm xăng!" else "☀ TRỜI SÁNG! Ngày " .. day, GOLD)
			elseif state == "GameOver" then
				showBanner("TẤT CẢ ĐÃ GỤC", RED)
			elseif state == "Victory" then
				showBanner("🏆 SỐNG SÓT " .. Config.NIGHTS_TO_WIN .. " ĐÊM!", GOLD)
			end
			lastState = state
		end
		updateTop()
	end)
	for _, attr in ipairs({ "Day", "Timer", "Zombies", "BestNight" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(updateTop)
	end
	for _, attr in ipairs({ "Fuel", "MaxFuel", "LightLevel" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(updateFire)
	end
	for _, attr in ipairs({ "LightLevel", "FenceLevel", "TurretLevel" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(updateCraft)
	end
	workspace:GetAttributeChangedSignal("Radio"):Connect(function()
		local line = workspace:GetAttribute("Radio")
		if typeof(line) ~= "string" then
			return
		end
		radioLabel.Text = "📻 " .. line
		radioLabel.TextTransparency = 0
		radioLabel.TextStrokeTransparency = 0.5
		TweenService:Create(radioLabel, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 9), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end)
	workspace:GetAttributeChangedSignal("BossHealth"):Connect(updateBoss)
	workspace:GetAttributeChangedSignal("BossMaxHealth"):Connect(updateBoss)
	player.AttributeChanged:Connect(function()
		updateResources()
		updateCraft()
	end)

	-- ===== Crafting =====
	local function nearBench(): boolean
		local root = getRoot()
		return root ~= nil and (root.Position - (Config.BASE_POSITION + Vector3.new(0, 0.4, 0) + Config.BENCH_OFFSET)).Magnitude <= Config.CRAFT_RANGE
	end

	local function openCraft()
		updateCraft()
		craftPanel.Visible = true
	end
	closeBtn.Activated:Connect(function()
		craftPanel.Visible = false
	end)

	-- The bench's ProximityPrompt (key C) opens the panel
	local function hookPrompt(pr: Instance)
		if pr:IsA("ProximityPrompt") and pr.Name == "CraftPrompt" then
			pr.Triggered:Connect(openCraft)
		end
	end
	local baseFolder = workspace:WaitForChild("Base")
	for _, d in ipairs(baseFolder:GetDescendants()) do
		hookPrompt(d)
	end
	baseFolder.DescendantAdded:Connect(hookPrompt)

	for id, btn in pairs(craftBtns) do
		btn.Activated:Connect(function()
			local ok, success, message = pcall(function()
				return craftFunction:InvokeServer(id)
			end)
			if ok then
				showToast(message or "", success == true)
			else
				showToast("Lỗi kết nối", false)
			end
		end)
	end

	-- =====================================================================
	-- CHARACTER + TOOLS
	-- =====================================================================
	local holding = false
	local lastAction = 0
	local hookedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local charConns: { RBXScriptConnection } = {}
	local packConns: { RBXScriptConnection } = {}

	local function equippedTool(): Tool?
		local char = player.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		return tool
	end

	local function updateTool()
		local tool = equippedTool()
		if not tool then
			toolLabel.Text = ""
		elseif tool:GetAttribute("MeleeId") then
			toolLabel.Text = "🔧 " .. tool.Name
			toolLabel.TextColor3 = WHITE
		elseif tool:GetAttribute("Reloading") then
			toolLabel.Text = tool.Name .. "  ·  Đang nạp đạn..."
			toolLabel.TextColor3 = Color3.fromRGB(255, 200, 90)
		else
			local ammo = (tool:GetAttribute("Ammo") or 0) :: number
			toolLabel.Text = tool.Name .. "  ·  " .. ammo .. " / " .. (tool:GetAttribute("MaxAmmo") or 0) .. "  (" .. (player:GetAttribute("Ammo") or 0) .. " dự trữ)"
			toolLabel.TextColor3 = if ammo == 0 then RED else WHITE
		end
	end

	player:GetAttributeChangedSignal("Ammo"):Connect(updateTool)

	local function hookTool(child: Instance)
		if not child:IsA("Tool") then
			return
		end
		updateTool()
		if hookedTools[child] then
			return
		end
		hookedTools[child] = true
		child.Activated:Connect(function()
			holding = true
		end)
		child.Deactivated:Connect(function()
			holding = false
		end)
		child.Unequipped:Connect(function()
			holding = false
			task.defer(updateTool)
		end)
		child.AttributeChanged:Connect(updateTool)
	end

	-- Flashlight (client-only light on your head)
	local flashlightOn = false
	local function applyFlashlight(char: Model?)
		local head = char and char:FindFirstChild("Head")
		if not head then
			return
		end
		local light = head:FindFirstChild("Flashlight")
		if flashlightOn and not light then
			local spot = Instance.new("SpotLight")
			spot.Name = "Flashlight"
			spot.Range = 50
			spot.Angle = 55
			spot.Brightness = 3
			spot.Shadows = true
			spot.Color = Color3.fromRGB(255, 245, 220)
			spot.Face = Enum.NormalId.Front
			spot.Parent = head
		elseif not flashlightOn and light then
			light:Destroy()
		end
	end

	local function onCharacter(char: Model)
		holding = false
		craftPanel.Visible = false
		mouse.TargetFilter = char
		for _, c in ipairs(charConns) do
			c:Disconnect()
		end
		table.clear(charConns)

		for _, child in ipairs(char:GetChildren()) do
			hookTool(child)
		end
		table.insert(charConns, char.ChildAdded:Connect(hookTool))
		table.insert(charConns, char.ChildRemoved:Connect(function()
			task.defer(updateTool)
		end))

		local hum = char:WaitForChild("Humanoid") :: Humanoid
		local lastHealth = hum.Health
		hum.WalkSpeed = Config.WALK_SPEED
		local function updateHealth()
			if hum.Health < lastHealth - 0.5 then
				hurtFlash.BackgroundTransparency = 0.65
				TweenService:Create(hurtFlash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			end
			lastHealth = hum.Health
			local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
			hpFill.Size = UDim2.new(ratio, 0, 1, 0)
			hpFill.BackgroundColor3 = RED:Lerp(Color3.fromRGB(90, 200, 90), ratio)
			hpText.Text = "❤ " .. math.ceil(hum.Health) .. " / " .. hum.MaxHealth
			updateTop()
		end
		table.insert(charConns, hum.HealthChanged:Connect(updateHealth))
		applyFlashlight(char)
		-- avatar loading can replace the Head; re-attach the flashlight if so
		table.insert(charConns, char.ChildAdded:Connect(function(child)
			if child.Name == "Head" then
				applyFlashlight(char)
			end
		end))
		updateHealth()
		updateTool()
	end

	local function onBackpack(backpack: Instance)
		for _, c in ipairs(packConns) do
			c:Disconnect()
		end
		table.clear(packConns)
		for _, child in ipairs(backpack:GetChildren()) do
			hookTool(child)
		end
		table.insert(packConns, backpack.ChildAdded:Connect(hookTool))
	end
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			onBackpack(child)
		end
	end)
	local existingBackpack = player:FindFirstChildOfClass("Backpack")
	if existingBackpack then
		onBackpack(existingBackpack)
	end

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	-- Hold to keep swinging/firing (the server still enforces every rate limit)
	RunService.Heartbeat:Connect(function()
		if craftPanel.Visible and not nearBench() then
			craftPanel.Visible = false
		end
		if not holding then
			return
		end
		local tool = equippedTool()
		if not tool or not isAlive() then
			holding = false
			return
		end
		local now = os.clock()
		local meleeId = tool:GetAttribute("MeleeId")
		local weaponId = tool:GetAttribute("WeaponId")
		if typeof(meleeId) == "string" and Config.Melee[meleeId] then
			if now - lastAction >= Config.Melee[meleeId].SwingDelay then
				lastAction = now
				swingEvent:FireServer()
			end
		elseif typeof(weaponId) == "string" and Config.Weapons[weaponId] then
			if tool:GetAttribute("Reloading") or now - lastAction < Config.Weapons[weaponId].FireDelay then
				return
			end
			lastAction = now
			if ((tool:GetAttribute("Ammo") or 0) :: number) <= 0 then
				reloadEvent:FireServer()
			else
				shootEvent:FireServer(mouse.Hit.Position)
			end
		end
	end)

	-- warning text depends on where you stand, refresh it a few times a second
	task.spawn(function()
		while true do
			task.wait(0.3)
			updateTop()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			useEvent:FireServer("Food")
		elseif input.KeyCode == Enum.KeyCode.G then
			useEvent:FireServer("Water")
		elseif input.KeyCode == Enum.KeyCode.H then
			useEvent:FireServer("Bandage")
		elseif input.KeyCode == Enum.KeyCode.V then
			useEvent:FireServer("Medicine")
		elseif input.KeyCode == Enum.KeyCode.L then
			flashlightOn = not flashlightOn
			applyFlashlight(player.Character)
			showToast(if flashlightOn then "🔦 Bật đèn pin" else "🔦 Tắt đèn pin", true)
		elseif input.KeyCode == Enum.KeyCode.R then
			reloadEvent:FireServer()
		elseif input.KeyCode == Enum.KeyCode.C and not nearBench() then
			showToast("Hãy tới bàn chế tạo ở căn cứ", false)
		end
	end)

	-- Sprint with Shift (stamina drains while running)
	local stamina = Config.STAMINA_MAX
	local exhausted = false
	RunService.RenderStepped:Connect(function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		-- out of breath: must recover 30% before sprinting again
		if stamina <= 0 then
			exhausted = true
		elseif stamina >= Config.STAMINA_MAX * 0.3 then
			exhausted = false
		end
		local wantsSprint = not exhausted
			and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
			and hum.MoveDirection.Magnitude > 0.1
		if wantsSprint then
			stamina = math.max(0, stamina - Config.STAMINA_DRAIN * dt)
		else
			stamina = math.min(Config.STAMINA_MAX, stamina + Config.STAMINA_REGEN * dt)
		end
		local speed = if wantsSprint then Config.SPRINT_SPEED else Config.WALK_SPEED
		if hum.WalkSpeed ~= speed then
			hum.WalkSpeed = speed
		end
		staminaBack.Visible = stamina < Config.STAMINA_MAX
		staminaFill.Size = UDim2.new(stamina / Config.STAMINA_MAX, 0, 1, 0)
	end)

	updateTop()
	updateFire()
	updateBoss()
	updateResources()
	updateCraft()
	updateTool()
end

return HudController
