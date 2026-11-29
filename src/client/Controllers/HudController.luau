--!strict
-- HudController: shooting input, ammo/reload, HUD, boss bar, hit markers and shop UI.
-- Never decides damage, ammo or points — it only displays what the server replicated.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local HudController = {}

local DARK = Color3.fromRGB(20, 20, 22)
local RED = Color3.fromRGB(230, 70, 70)
local WHITE = Color3.new(1, 1, 1)
local GREEN_BTN = Color3.fromRGB(50, 110, 60)
local GREY_BTN = Color3.fromRGB(45, 45, 50)
local MAX_BTN = Color3.fromRGB(60, 60, 60)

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
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	props.TextColor3 = props.TextColor3 or WHITE
	return make("TextLabel", props, parent)
end

function HudController.start()
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
	local remotes = ReplicatedStorage:WaitForChild("ZombieRemotes")
	local shootEvent = remotes:WaitForChild("Shoot") :: RemoteEvent
	local reloadEvent = remotes:WaitForChild("Reload") :: RemoteEvent
	local shopFunction = remotes:WaitForChild("Shop") :: RemoteFunction
	local hitEvent = remotes:WaitForChild("Hit") :: RemoteEvent

	local player = Players.LocalPlayer
	local mouse = player:GetMouse()
	local leaderstats = player:WaitForChild("leaderstats")
	local pointsValue = leaderstats:WaitForChild("Điểm") :: IntValue

	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- custom health bar instead
	end)

	local gui = make("ScreenGui", { Name = "ZombieHUD", ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))

	-- ===== Top: wave + status =====
	local top = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(0, 340, 0, 66),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
	}, gui)
	corner(top)
	local waveLabel = label({
		Size = UDim2.new(1, 0, 0.55, 0),
		Font = Enum.Font.GothamBlack,
		TextColor3 = RED,
		Text = "SINH TỒN ZOMBIE",
	}, top)
	local statusLabel = label({
		Position = UDim2.new(0, 0, 0.55, 0),
		Size = UDim2.new(1, 0, 0.4, 0),
		Font = Enum.Font.GothamMedium,
		Text = "Đang chờ...",
	}, top)

	-- ===== Boss bar =====
	local bossBack = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 82),
		Size = UDim2.new(0, 420, 0, 22),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
		Visible = false,
	}, gui)
	corner(bossBack, 6)
	local bossFill = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(170, 30, 30) }, bossBack)
	corner(bossFill, 6)
	local bossText = label({ Size = UDim2.new(1, 0, 1, 0), Text = "BOSS", TextStrokeTransparency = 0.5, ZIndex = 2 }, bossBack)

	local deadLabel = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 110),
		Size = UDim2.new(0, 340, 0, 24),
		TextColor3 = Color3.fromRGB(255, 200, 90),
		TextStrokeTransparency = 0.5,
		Text = "Bạn đã gục – sẽ hồi sinh khi hết đợt",
		Visible = false,
	}, gui)

	-- ===== Health (bottom left) =====
	local hpBack = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		Size = UDim2.new(0, 260, 0, 28),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
	}, gui)
	corner(hpBack)
	local hpFill = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(90, 200, 90) }, hpBack)
	corner(hpFill)
	local hpText = label({ Size = UDim2.new(1, 0, 1, 0), TextStrokeTransparency = 0.6, Text = "100 / 100", ZIndex = 2 }, hpBack)

	-- ===== Ammo (bottom left, above health) =====
	local ammoLabel = label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -50),
		Size = UDim2.new(0, 260, 0, 34),
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.5,
		Text = "",
	}, gui)

	-- ===== Points + shop button (bottom right) =====
	local pointsLabel = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(0, 220, 0, 36),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.fromRGB(255, 215, 80),
		Text = "💰 0",
	}, gui)
	corner(pointsLabel)

	local shopButton = make("TextButton", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -60),
		Size = UDim2.new(0, 220, 0, 36),
		BackgroundColor3 = RED,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = WHITE,
		Text = "🛒 Cửa hàng [B]",
	}, gui)
	corner(shopButton)

	-- ===== Shop panel =====
	local shopPanel = make("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -104),
		Size = UDim2.new(0, 320, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, gui)
	corner(shopPanel)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	}, shopPanel)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, shopPanel)

	local order = 0
	local function section(text: string)
		order += 1
		label({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, 20), TextColor3 = Color3.fromRGB(255, 215, 80), Text = text }, shopPanel)
	end
	local function shopButtonRow(): TextButton
		order += 1
		local b = make("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 46),
			BackgroundColor3 = GREY_BTN,
			Font = Enum.Font.GothamMedium,
			TextSize = 15,
			TextWrapped = true,
			TextColor3 = WHITE,
			Text = "",
		}, shopPanel)
		corner(b, 6)
		return b
	end

	section("NÂNG CẤP")
	local damageBtn = shopButtonRow()
	local fireRateBtn = shopButtonRow()
	local healBtn = shopButtonRow()
	section("SÚNG")
	local weaponBtns: { [string]: TextButton } = {}
	for _, id in ipairs(Config.WEAPON_ORDER) do
		if Config.Weapons[id].Cost > 0 then
			weaponBtns[id] = shopButtonRow()
		end
	end

	-- ===== Toast, banner, hit marker =====
	local toast = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -60),
		Size = UDim2.new(0, 380, 0, 30),
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		Text = "",
	}, gui)
	local banner = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.35, 0),
		Size = UDim2.new(0, 600, 0, 80),
		Font = Enum.Font.GothamBlack,
		TextColor3 = RED,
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
	gui.IgnoreGuiInset = true -- so the hit marker lines up with the mouse

	local function showToast(text: string, good: boolean)
		toast.Text = text
		toast.TextColor3 = if good then Color3.fromRGB(120, 255, 120) else Color3.fromRGB(255, 120, 120)
		toast.TextTransparency = 0
		toast.TextStrokeTransparency = 0.4
		TweenService:Create(toast, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end

	local function showBanner(text: string)
		banner.Text = text
		banner.TextTransparency = 0
		banner.TextStrokeTransparency = 0.3
		banner.Size = UDim2.new(0, 400, 0, 55)
		TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.new(0, 600, 0, 80) }):Play()
		TweenService:Create(banner, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.5), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end

	hitEvent.OnClientEvent:Connect(function(headshot: boolean, kill: boolean)
		hitMarker.Position = UDim2.fromOffset(mouse.X, mouse.Y)
		hitMarker.TextColor3 = if kill then RED elseif headshot then Color3.fromRGB(255, 215, 80) else WHITE
		hitMarker.TextTransparency = 0
		hitMarker.Size = UDim2.new(0, if kill then 38 else 26, 0, if kill then 38 else 26)
		TweenService:Create(hitMarker, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
	end)

	-- =====================================================================
	-- HUD UPDATES
	-- =====================================================================
	local function isAlive(): boolean
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end

	local function updateTop()
		local state = workspace:GetAttribute("State") or "Waiting"
		local wave = (workspace:GetAttribute("Wave") or 0) :: number
		waveLabel.Text = if wave > 0 then ("ĐỢT " .. wave) else "SINH TỒN ZOMBIE"

		if state == "Intermission" then
			local nextWave = wave + 1
			local bossNote = if Config.isBossWave(nextWave) then " ⚠ BOSS!" else ""
			statusLabel.Text = "Đợt tiếp theo sau " .. (workspace:GetAttribute("Timer") or 0) .. "s" .. bossNote
		elseif state == "Wave" then
			statusLabel.Text = "Còn " .. (workspace:GetAttribute("ZombiesLeft") or 0) .. " zombie"
		elseif state == "GameOver" then
			statusLabel.Text = "Kỷ lục: " .. (workspace:GetAttribute("BestWave") or 0) .. " đợt"
		else
			statusLabel.Text = "Đang chờ người chơi..."
		end
		deadLabel.Visible = state == "Wave" and not isAlive()
	end

	local function updateBoss()
		local hp = (workspace:GetAttribute("BossHealth") or 0) :: number
		local max = (workspace:GetAttribute("BossMaxHealth") or 1) :: number
		bossBack.Visible = hp > 0
		bossFill.Size = UDim2.new(math.clamp(hp / math.max(max, 1), 0, 1), 0, 1, 0)
		bossText.Text = "BOSS  " .. hp .. " / " .. max
	end

	local function updateShop()
		local points = pointsValue.Value
		pointsLabel.Text = "💰 " .. points

		local function fillUpgrade(btn: TextButton, itemId: string, detail: string)
			local item = (Config.Shop :: any)[itemId]
			local level = (player:GetAttribute(itemId .. "Level") or 0) :: number
			if level >= item.MaxLevel then
				btn.Text = item.Title .. " (TỐI ĐA)\n" .. detail
				btn.BackgroundColor3 = MAX_BTN
			else
				local cost = Config.getUpgradeCost(itemId, level)
				btn.Text = item.Title .. " cấp " .. level .. "/" .. item.MaxLevel .. " – " .. cost .. " điểm\n" .. detail
				btn.BackgroundColor3 = if points >= cost then GREEN_BTN else GREY_BTN
			end
		end

		local dmgLevel = (player:GetAttribute("DamageLevel") or 0) :: number
		local frLevel = (player:GetAttribute("FireRateLevel") or 0) :: number
		fillUpgrade(damageBtn, "Damage", string.format("Hiện tại: x%.2f sát thương", Config.getDamageMultiplier(dmgLevel)))
		fillUpgrade(fireRateBtn, "FireRate", string.format("Hiện tại: bắn nhanh x%.2f", 1 / (Config.Shop.FireRate.Multiplier ^ frLevel)))

		local healCost = Config.Shop.Heal.Cost
		healBtn.Text = Config.Shop.Heal.Title .. " – " .. healCost .. " điểm"
		healBtn.BackgroundColor3 = if points >= healCost then GREEN_BTN else GREY_BTN

		for id, btn in pairs(weaponBtns) do
			local w = Config.Weapons[id]
			local stats = string.format("%d sát thương x%d viên · băng %d", w.Damage, w.Pellets, w.MagSize)
			if player:GetAttribute("Owns_" .. id) then
				btn.Text = w.Name .. " (ĐÃ CÓ)\n" .. stats
				btn.BackgroundColor3 = MAX_BTN
			else
				btn.Text = w.Name .. " – " .. w.Cost .. " điểm\n" .. stats
				btn.BackgroundColor3 = if points >= w.Cost then GREEN_BTN else GREY_BTN
			end
		end
	end

	local lastState = workspace:GetAttribute("State")
	workspace:GetAttributeChangedSignal("State"):Connect(function()
		local state = workspace:GetAttribute("State")
		if state ~= lastState then
			local wave = (workspace:GetAttribute("Wave") or 0) :: number
			if state == "Wave" then
				showBanner(if Config.isBossWave(wave) then "⚠ ĐỢT " .. wave .. ": BOSS XUẤT HIỆN!" else "ĐỢT " .. wave .. " BẮT ĐẦU!")
			elseif state == "GameOver" then
				showBanner("GAME OVER")
			elseif state == "Intermission" and lastState == "Wave" then
				showBanner("SỐNG SÓT! +" .. Config.WAVE_BONUS * wave .. " điểm")
			end
			lastState = state
		end
		updateTop()
	end)
	for _, attr in ipairs({ "Wave", "Timer", "ZombiesLeft", "BestWave" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(updateTop)
	end
	workspace:GetAttributeChangedSignal("BossHealth"):Connect(updateBoss)
	workspace:GetAttributeChangedSignal("BossMaxHealth"):Connect(updateBoss)
	pointsValue.Changed:Connect(updateShop)
	player.AttributeChanged:Connect(updateShop)

	-- ===== Shop actions =====
	local function toggleShop()
		shopPanel.Visible = not shopPanel.Visible
	end
	shopButton.Activated:Connect(toggleShop)

	local function buy(itemId: string)
		local ok, success, message = pcall(function()
			return shopFunction:InvokeServer(itemId)
		end)
		if ok then
			showToast(message or "", success == true)
		else
			showToast("Lỗi kết nối", false)
		end
	end
	damageBtn.Activated:Connect(function()
		buy("Damage")
	end)
	fireRateBtn.Activated:Connect(function()
		buy("FireRate")
	end)
	healBtn.Activated:Connect(function()
		buy("Heal")
	end)
	for id, btn in pairs(weaponBtns) do
		btn.Activated:Connect(function()
			buy(id)
		end)
	end

	-- =====================================================================
	-- CHARACTER, HEALTH, WEAPONS
	-- =====================================================================
	local firing = false
	local lastShot = 0
	local hookedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local charConns: { RBXScriptConnection } = {}
	local toolConns: { RBXScriptConnection } = {}

	local function equippedWeapon(): Tool?
		local char = player.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute("WeaponId") then
			return tool
		end
		return nil
	end

	local function updateAmmo()
		local tool = equippedWeapon()
		if not tool then
			ammoLabel.Text = ""
			return
		end
		if tool:GetAttribute("Reloading") then
			ammoLabel.Text = tool.Name .. "  ·  Đang nạp đạn..."
			ammoLabel.TextColor3 = Color3.fromRGB(255, 200, 90)
		else
			local ammo = (tool:GetAttribute("Ammo") or 0) :: number
			ammoLabel.Text = tool.Name .. "  ·  " .. ammo .. " / " .. (tool:GetAttribute("MaxAmmo") or 0)
			ammoLabel.TextColor3 = if ammo == 0 then RED else WHITE
		end
	end

	local function hookTool(child: Instance)
		if not child:IsA("Tool") or not child:GetAttribute("WeaponId") then
			return
		end
		updateAmmo()
		if hookedTools[child] then
			return
		end
		hookedTools[child] = true
		child.Activated:Connect(function()
			firing = true
		end)
		child.Deactivated:Connect(function()
			firing = false
		end)
		child.Unequipped:Connect(function()
			firing = false
			task.defer(updateAmmo)
		end)
		child.AttributeChanged:Connect(updateAmmo)
	end

	local function onCharacter(char: Model)
		firing = false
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
			task.defer(updateAmmo)
		end))

		local hum = char:WaitForChild("Humanoid") :: Humanoid
		local function updateHealth()
			local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
			hpFill.Size = UDim2.new(ratio, 0, 1, 0)
			hpFill.BackgroundColor3 = Color3.fromRGB(230, 70, 70):Lerp(Color3.fromRGB(90, 200, 90), ratio)
			hpText.Text = math.ceil(hum.Health) .. " / " .. hum.MaxHealth
			updateTop()
		end
		table.insert(charConns, hum.HealthChanged:Connect(updateHealth))
		updateHealth()
		updateAmmo()
	end

	-- Tools added to the backpack (e.g. bought weapons) also need hooking
	local function onBackpack(backpack: Instance)
		for _, c in ipairs(toolConns) do
			c:Disconnect()
		end
		table.clear(toolConns)
		for _, child in ipairs(backpack:GetChildren()) do
			hookTool(child)
		end
		table.insert(toolConns, backpack.ChildAdded:Connect(hookTool))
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

	-- Hold to fire (the server still enforces fire rate and ammo)
	RunService.Heartbeat:Connect(function()
		if not firing then
			return
		end
		local tool = equippedWeapon()
		if not tool or not isAlive() then
			firing = false
			return
		end
		if tool:GetAttribute("Reloading") then
			return
		end
		local weaponId = tool:GetAttribute("WeaponId") :: string
		local now = os.clock()
		if now - lastShot < Config.getFireDelay(weaponId, (player:GetAttribute("FireRateLevel") or 0) :: number) then
			return
		end
		lastShot = now
		if ((tool:GetAttribute("Ammo") or 0) :: number) <= 0 then
			reloadEvent:FireServer()
			return
		end
		shootEvent:FireServer(mouse.Hit.Position)
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			toggleShop()
		elseif input.KeyCode == Enum.KeyCode.R then
			reloadEvent:FireServer()
		end
	end)

	updateTop()
	updateBoss()
	updateShop()
	updateAmmo()
end

return HudController
