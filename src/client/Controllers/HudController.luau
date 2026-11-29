--!strict
-- HudController: shooting input, HUD, shop UI. Never decides damage/points.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local HudController = {}

function HudController.start()
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
	local remotes = ReplicatedStorage:WaitForChild("ZombieRemotes")
	local shootEvent = remotes:WaitForChild("Shoot") :: RemoteEvent
	local shopFunction = remotes:WaitForChild("Shop") :: RemoteFunction

	local player = Players.LocalPlayer
	local mouse = player:GetMouse()
	local leaderstats = player:WaitForChild("leaderstats")
	local pointsValue = leaderstats:WaitForChild("Điểm") :: IntValue

	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- dùng thanh máu riêng
	end)

	-- =====================================================================
	-- TIỆN ÍCH TẠO GUI
	-- =====================================================================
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

	local DARK = Color3.fromRGB(20, 20, 22)
	local RED = Color3.fromRGB(230, 70, 70)
	local WHITE = Color3.new(1, 1, 1)

	local gui = make("ScreenGui", { Name = "ZombieHUD", ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))

	-- ----- Khung trên: đợt + trạng thái -----
	local top = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(0, 340, 0, 66),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
	}, gui)
	corner(top)
	local waveLabel = make("TextLabel", {
		Size = UDim2.new(1, 0, 0.55, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = RED,
		Text = "SINH TỒN ZOMBIE",
	}, top)
	local statusLabel = make("TextLabel", {
		Position = UDim2.new(0, 0, 0.55, 0),
		Size = UDim2.new(1, 0, 0.4, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextScaled = true,
		TextColor3 = WHITE,
		Text = "Đang chờ...",
	}, top)
	local deadLabel = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Size = UDim2.new(0, 340, 0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 200, 90),
		TextStrokeTransparency = 0.5,
		Text = "Bạn đã gục – sẽ hồi sinh khi hết đợt",
		Visible = false,
	}, gui)

	-- ----- Thanh máu (dưới trái) -----
	local hpBack = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		Size = UDim2.new(0, 260, 0, 28),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
	}, gui)
	corner(hpBack)
	local hpFill = make("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(90, 200, 90),
	}, hpBack)
	corner(hpFill)
	local hpText = make("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = WHITE,
		TextStrokeTransparency = 0.6,
		Text = "100 / 100",
		ZIndex = 2,
	}, hpBack)

	-- ----- Điểm (dưới phải) -----
	local pointsLabel = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(0, 200, 0, 36),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 215, 80),
		Text = "💰 0",
	}, gui)
	corner(pointsLabel)

	local shopButton = make("TextButton", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -60),
		Size = UDim2.new(0, 200, 0, 36),
		BackgroundColor3 = RED,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = WHITE,
		Text = "🛒 Cửa hàng [B]",
	}, gui)
	corner(shopButton)

	-- ----- Bảng cửa hàng -----
	local shopPanel = make("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -104),
		Size = UDim2.new(0, 300, 0, 190),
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
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, shopPanel)

	local function shopItemButton(order: number): TextButton
		local b = make("TextButton", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = Color3.fromRGB(45, 45, 50),
			Font = Enum.Font.GothamMedium,
			TextSize = 16,
			TextWrapped = true,
			TextColor3 = WHITE,
			Text = "",
		}, shopPanel)
		corner(b, 6)
		return b
	end
	local damageBtn = shopItemButton(1)
	local fireRateBtn = shopItemButton(2)
	local healBtn = shopItemButton(3)

	-- ----- Thông báo nhỏ + banner lớn -----
	local toast = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -60),
		Size = UDim2.new(0, 360, 0, 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = WHITE,
		TextStrokeTransparency = 0.4,
		TextTransparency = 1,
		TextStrokeColor3 = Color3.new(),
		Text = "",
	}, gui)

	local banner = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.35, 0),
		Size = UDim2.new(0, 600, 0, 80),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = RED,
		TextStrokeTransparency = 0.3,
		TextTransparency = 1,
		Text = "",
	}, gui)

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

	-- =====================================================================
	-- CẬP NHẬT HUD
	-- =====================================================================
	local function isAlive(): boolean
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end

	local function updateTop()
		local state = workspace:GetAttribute("State") or "Waiting"
		local wave = workspace:GetAttribute("Wave") or 0
		waveLabel.Text = if wave > 0 then ("ĐỢT " .. wave) else "SINH TỒN ZOMBIE"

		if state == "Intermission" then
			statusLabel.Text = "Đợt tiếp theo sau " .. (workspace:GetAttribute("Timer") or 0) .. "s – mua đồ đi!"
		elseif state == "Wave" then
			statusLabel.Text = "Còn " .. (workspace:GetAttribute("ZombiesLeft") or 0) .. " zombie"
		elseif state == "GameOver" then
			statusLabel.Text = "Kỷ lục: " .. (workspace:GetAttribute("BestWave") or 0) .. " đợt"
		else
			statusLabel.Text = "Đang chờ người chơi..."
		end

		deadLabel.Visible = state == "Wave" and not isAlive()
	end

	local function updateShop()
		local points = pointsValue.Value
		pointsLabel.Text = "💰 " .. points

		local function fill(btn: TextButton, itemId: string, extra: string)
			local item = Config.Shop[itemId]
			local level = player:GetAttribute(itemId .. "Level") or 0
			if level >= item.MaxLevel then
				btn.Text = item.Title .. " (TỐI ĐA)\n" .. extra
				btn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
			else
				local cost = Config.getUpgradeCost(itemId, level)
				btn.Text = item.Title .. " cấp " .. level .. "/" .. item.MaxLevel .. " – " .. cost .. " điểm\n" .. extra
				btn.BackgroundColor3 = if points >= cost then Color3.fromRGB(50, 110, 60) else Color3.fromRGB(45, 45, 50)
			end
		end

		local dmgLevel = player:GetAttribute("DamageLevel") or 0
		local frLevel = player:GetAttribute("FireRateLevel") or 0
		fill(damageBtn, "Damage", "Hiện tại: " .. Config.getDamage(dmgLevel) .. " sát thương/phát")
		fill(fireRateBtn, "FireRate", string.format("Hiện tại: %.1f phát/giây", 1 / Config.getFireDelay(frLevel)))

		local healCost = Config.Shop.Heal.Cost
		healBtn.Text = Config.Shop.Heal.Title .. " – " .. healCost .. " điểm"
		healBtn.BackgroundColor3 = if points >= healCost then Color3.fromRGB(50, 110, 60) else Color3.fromRGB(45, 45, 50)
	end

	local lastState = workspace:GetAttribute("State")
	workspace:GetAttributeChangedSignal("State"):Connect(function()
		local state = workspace:GetAttribute("State")
		if state ~= lastState then
			if state == "Wave" then
				showBanner("ĐỢT " .. (workspace:GetAttribute("Wave") or 0) .. " BẮT ĐẦU!")
			elseif state == "GameOver" then
				showBanner("GAME OVER")
			elseif state == "Intermission" and lastState == "Wave" then
				showBanner("SỐNG SÓT! +" .. Config.WAVE_BONUS * (workspace:GetAttribute("Wave") or 0) .. " điểm")
			end
			lastState = state
		end
		updateTop()
	end)
	for _, attr in ipairs({ "Wave", "Timer", "ZombiesLeft", "BestWave" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(updateTop)
	end
	pointsValue.Changed:Connect(updateShop)
	player:GetAttributeChangedSignal("DamageLevel"):Connect(updateShop)
	player:GetAttributeChangedSignal("FireRateLevel"):Connect(updateShop)

	-- ----- Nút cửa hàng -----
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

	-- =====================================================================
	-- NHÂN VẬT, MÁU, SÚNG
	-- =====================================================================
	local firing = false
	local lastShot = 0
	local hookedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local healthConn: RBXScriptConnection? = nil

	local function hookTool(tool: Instance)
		if not tool:IsA("Tool") or tool.Name ~= Config.GUN_NAME or hookedTools[tool] then
			return
		end
		hookedTools[tool] = true
		tool.Activated:Connect(function()
			firing = true
		end)
		tool.Deactivated:Connect(function()
			firing = false
		end)
		tool.Unequipped:Connect(function()
			firing = false
		end)
	end

	local function onCharacter(char: Model)
		firing = false
		mouse.TargetFilter = char

		for _, child in ipairs(char:GetChildren()) do
			hookTool(child)
		end
		char.ChildAdded:Connect(hookTool)

		local hum = char:WaitForChild("Humanoid") :: Humanoid
		local function updateHealth()
			local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
			hpFill.Size = UDim2.new(ratio, 0, 1, 0)
			hpFill.BackgroundColor3 = Color3.fromRGB(230, 70, 70):Lerp(Color3.fromRGB(90, 200, 90), ratio)
			hpText.Text = math.ceil(hum.Health) .. " / " .. hum.MaxHealth
			updateTop()
		end
		if healthConn then
			healthConn:Disconnect()
		end
		healthConn = hum.HealthChanged:Connect(updateHealth)
		updateHealth()
	end

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	-- Bắn liên thanh khi giữ chuột (server vẫn tự kiểm tra tốc độ bắn)
	RunService.Heartbeat:Connect(function()
		if not firing then
			return
		end
		local char = player.Character
		if not char or not char:FindFirstChild(Config.GUN_NAME) or not isAlive() then
			firing = false
			return
		end
		local now = os.clock()
		if now - lastShot < Config.getFireDelay(player:GetAttribute("FireRateLevel") or 0) then
			return
		end
		lastShot = now
		shootEvent:FireServer(mouse.Hit.Position)
	end)

	-- Phím tắt
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			toggleShop()
		end
	end)

	updateTop()
	updateShop()
end

return HudController
