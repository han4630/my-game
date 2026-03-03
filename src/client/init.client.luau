local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local Events = ReplicatedStorage:WaitForChild("Events")
local RequestMoveEvent = Events:WaitForChild("RequestMove")
local GameStateEvent   = Events:WaitForChild("GameState")
local MoveResultEvent  = Events:WaitForChild("MoveResult")
local GameOverEvent    = Events:WaitForChild("GameOver")

-- ===================== 상태 =====================
local stairDirections = {}
local currentStairIndex = 1
local nextDir = "Right"
local score = 0
local timeLimit = 2.0
local timeLeft = 2.0
local alive = false
local canInput = false

-- ===================== GUI 생성 =====================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "InfiniteStairsGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player.PlayerGui

-- 점수 라벨
local scoreLabel = Instance.new("TextLabel")
scoreLabel.Name = "ScoreLabel"
scoreLabel.Size = UDim2.new(0, 200, 0, 50)
scoreLabel.Position = UDim2.new(0.5, -100, 0, 20)
scoreLabel.BackgroundTransparency = 1
scoreLabel.TextColor3 = Color3.new(1, 1, 1)
scoreLabel.TextStrokeTransparency = 0
scoreLabel.Font = Enum.Font.GothamBold
scoreLabel.TextSize = 36
scoreLabel.Text = "0"
scoreLabel.Parent = screenGui

-- 방향 표시 (큰 화살표)
local dirFrame = Instance.new("Frame")
dirFrame.Name = "DirFrame"
dirFrame.Size = UDim2.new(0, 300, 0, 100)
dirFrame.Position = UDim2.new(0.5, -150, 0.6, 0)
dirFrame.BackgroundTransparency = 1
dirFrame.Parent = screenGui

local dirLabel = Instance.new("TextLabel")
dirLabel.Name = "DirLabel"
dirLabel.Size = UDim2.new(1, 0, 1, 0)
dirLabel.BackgroundTransparency = 1
dirLabel.TextColor3 = Color3.new(1, 1, 0)
dirLabel.TextStrokeTransparency = 0
dirLabel.Font = Enum.Font.GothamBold
dirLabel.TextSize = 72
dirLabel.Text = ""
dirLabel.Parent = dirFrame

-- 타이머 바
local timerBarBg = Instance.new("Frame")
timerBarBg.Size = UDim2.new(0.6, 0, 0, 14)
timerBarBg.Position = UDim2.new(0.2, 0, 0.85, 0)
timerBarBg.BackgroundColor3 = Color3.new(0.2, 0.2, 0.2)
timerBarBg.Parent = screenGui

local timerBar = Instance.new("Frame")
timerBar.Size = UDim2.new(1, 0, 1, 0)
timerBar.BackgroundColor3 = Color3.new(0.2, 0.9, 0.3)
timerBar.Parent = timerBarBg

-- 게임오버 UI
local gameOverFrame = Instance.new("Frame")
gameOverFrame.Size = UDim2.new(0, 360, 0, 200)
gameOverFrame.Position = UDim2.new(0.5, -180, 0.35, 0)
gameOverFrame.BackgroundColor3 = Color3.new(0.1, 0.1, 0.1)
gameOverFrame.BackgroundTransparency = 0.3
gameOverFrame.Visible = false
gameOverFrame.Parent = screenGui

local goTitle = Instance.new("TextLabel")
goTitle.Size = UDim2.new(1, 0, 0.4, 0)
goTitle.BackgroundTransparency = 1
goTitle.TextColor3 = Color3.new(1, 0.3, 0.3)
goTitle.Font = Enum.Font.GothamBold
goTitle.TextSize = 42
goTitle.Text = "GAME OVER"
goTitle.Parent = gameOverFrame

local goScore = Instance.new("TextLabel")
goScore.Size = UDim2.new(1, 0, 0.35, 0)
goScore.Position = UDim2.new(0, 0, 0.4, 0)
goScore.BackgroundTransparency = 1
goScore.TextColor3 = Color3.new(1, 1, 1)
goScore.Font = Enum.Font.Gotham
goScore.TextSize = 28
goScore.Text = "점수: 0"
goScore.Parent = gameOverFrame

local retryLabel = Instance.new("TextLabel")
retryLabel.Size = UDim2.new(1, 0, 0.25, 0)
retryLabel.Position = UDim2.new(0, 0, 0.75, 0)
retryLabel.BackgroundTransparency = 1
retryLabel.TextColor3 = Color3.new(0.7, 0.7, 0.7)
retryLabel.Font = Enum.Font.Gotham
retryLabel.TextSize = 20
retryLabel.Text = "리스폰하면 재시작"
retryLabel.Parent = gameOverFrame

-- ===================== 카메라 설정 =====================
local function updateCamera()
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	camera.CameraType = Enum.CameraType.Scriptable
	local camOffset = Vector3.new(0, 8, 28)
	camera.CFrame = CFrame.new(hrp.Position + camOffset, hrp.Position)
end

-- ===================== 방향 UI 업데이트 =====================
local function updateDirUI()
	if nextDir == "Left" then
		dirLabel.Text = "◀  A / ←"
		dirLabel.TextColor3 = Color3.new(0.4, 0.8, 1)
	else
		dirLabel.Text = "D / →  ▶"
		dirLabel.TextColor3 = Color3.new(1, 0.6, 0.2)
	end
end

-- ===================== 플레이어 이동 (트윈) =====================
local function movePlayerToStair(stairIndex)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local x = (stairDirections[stairIndex] == "Left") and -GameConfig.STAIR_X_OFFSET or GameConfig.STAIR_X_OFFSET
	local y = stairIndex * GameConfig.STAIR_Y_STEP + GameConfig.STAIR_HEIGHT / 2 + 2.5
	local targetPos = Vector3.new(x, y, 0)

	local tween = TweenService:Create(
		hrp,
		TweenInfo.new(GameConfig.TWEEN_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.new(targetPos) }
	)
	tween:Play()
end

-- ===================== 서버 이벤트 수신 =====================
GameStateEvent.OnClientEvent:Connect(function(data)
	stairDirections = data.stairDirections
	currentStairIndex = data.currentStair
	nextDir = data.nextDir
	timeLimit = data.timeLimit
	timeLeft = timeLimit
	score = 0
	alive = true
	canInput = true

	scoreLabel.Text = "0"
	gameOverFrame.Visible = false
	updateDirUI()
end)

MoveResultEvent.OnClientEvent:Connect(function(data)
	if data.success then
		currentStairIndex = data.newStairIndex
		nextDir = data.nextDir
		score = data.score
		timeLimit = data.timeLimit
		timeLeft = timeLimit

		scoreLabel.Text = tostring(score)
		movePlayerToStair(currentStairIndex)
		updateDirUI()

		-- 점수 팝업 효과
		local tweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Bounce)
		local enlargeTween = TweenService:Create(scoreLabel, tweenInfo, { TextSize = 48 })
		local shrinkTween = TweenService:Create(scoreLabel, tweenInfo, { TextSize = 36 })
		enlargeTween:Play()
		enlargeTween.Completed:Connect(function() shrinkTween:Play() end)
	else
		-- 이쪽은 서버가 GameOver를 따로 보내므로 보통 도달 안 함
	end
	canInput = true
end)

GameOverEvent.OnClientEvent:Connect(function(data)
	alive = false
	canInput = false
	dirLabel.Text = ""
	timerBar.Size = UDim2.new(0, 0, 1, 0)

	goScore.Text = "점수: " .. tostring(data.score)
	gameOverFrame.Visible = true
end)

-- ===================== 입력 처리 =====================
local inputCooldown = false

local function handleMove(direction)
	if not alive or not canInput or inputCooldown then return end
	inputCooldown = true
	canInput = false

	RequestMoveEvent:FireServer(direction)

	task.delay(0.05, function()
		inputCooldown = false
	end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		handleMove("Left")
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		handleMove("Right")
	end
end)

-- 모바일 터치: 화면 왼쪽/오른쪽으로 구분
UserInputService.TouchTapInWorld:Connect(function(position, processed)
	if processed then return end
	local midX = camera.ViewportSize.X / 2
	if position.X < midX then
		handleMove("Left")
	else
		handleMove("Right")
	end
end)

-- ===================== 매 프레임: 타이머 + 카메라 =====================
RunService.RenderStepped:Connect(function(dt)
	updateCamera()

	if not alive then return end

	timeLeft = timeLeft - dt
	local ratio = math.clamp(timeLeft / timeLimit, 0, 1)
	timerBar.Size = UDim2.new(ratio, 0, 1, 0)

	-- 타이머 색상: 많으면 초록, 적으면 빨강
	timerBar.BackgroundColor3 = Color3.new(1 - ratio, ratio * 0.9, 0.1)

	if timeLeft <= 0 and alive then
		-- 시간 초과 → 강제 낙사
		alive = false
		canInput = false
		local char = player.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 100, 0))
			end
		end
	end
end)
