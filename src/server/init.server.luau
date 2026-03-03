local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

-- ===================== RemoteEvent 셋업 =====================
local Events = Instance.new("Folder")
Events.Name = "Events"
Events.Parent = ReplicatedStorage

local function makeEvent(name)
	local e = Instance.new("RemoteEvent")
	e.Name = name
	e.Parent = Events
	return e
end

local RequestMoveEvent  = makeEvent("RequestMove")   -- client → server: "Left" | "Right"
local GameStateEvent    = makeEvent("GameState")     -- server → client: 게임 초기 데이터
local MoveResultEvent   = makeEvent("MoveResult")    -- server → client: { success, nextDir, score, timeLimit }
local GameOverEvent     = makeEvent("GameOver")      -- server → client: { score }

-- ===================== 계단 생성 =====================
local StairFolder = Instance.new("Folder")
StairFolder.Name = "Stairs"
StairFolder.Parent = workspace

-- 계단 방향 시퀀스 생성 (서버 전역 공유)
local stairDirections = {} -- [index] = "Left" | "Right"
math.randomseed(os.time())

local function buildStairSequence()
	stairDirections = {}
	local last = "Left"
	for i = 1, GameConfig.POOL_SIZE do
		if i == 1 then
			stairDirections[i] = "Left"
		else
			-- 70% 확률로 반대, 30% 확률로 같은 방향
			if math.random() < 0.7 then
				stairDirections[i] = (last == "Left") and "Right" or "Left"
			else
				stairDirections[i] = last
			end
		end
		last = stairDirections[i]
	end
end

buildStairSequence()

-- 계단 Part 생성 및 캐싱
local stairParts = {} -- [index] = Part

local function getStairPosition(index)
	local x = (stairDirections[index] == "Left") and -GameConfig.STAIR_X_OFFSET or GameConfig.STAIR_X_OFFSET
	local y = index * GameConfig.STAIR_Y_STEP
	return Vector3.new(x, y, 0)
end

local function createStairPart(index)
	local part = Instance.new("Part")
	part.Name = "Stair_" .. index
	part.Anchored = true
	part.Size = Vector3.new(GameConfig.STAIR_WIDTH, GameConfig.STAIR_HEIGHT, GameConfig.STAIR_DEPTH)
	part.Position = getStairPosition(index)
	part.BrickColor = BrickColor.new("Medium stone grey")
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = StairFolder
	return part
end

-- 미리 모든 계단 생성
for i = 1, GameConfig.POOL_SIZE do
	stairParts[i] = createStairPart(i)
end

-- 장애물 (콘) 생성 - 일부 계단 위
local function addObstacle(stairIndex)
	local stair = stairParts[stairIndex]
	if not stair then return end
	local cone = Instance.new("Part")
	cone.Name = "Obstacle_" .. stairIndex
	cone.Shape = Enum.PartType.Cylinder
	cone.Anchored = true
	cone.Size = Vector3.new(0.5, 3, 0.5)
	cone.BrickColor = BrickColor.new("Bright red")
	cone.Material = Enum.Material.Neon
	cone.Position = stair.Position + Vector3.new(0, 2, 0)
	cone.Parent = StairFolder
end

for i = GameConfig.OBSTACLE_START_STAIR, GameConfig.POOL_SIZE do
	if math.random() < GameConfig.OBSTACLE_CHANCE then
		addObstacle(i)
	end
end

-- ===================== 플레이어 상태 =====================
local playerStates = {} -- [userId] = { stairIndex, score, alive }

local function getTimeLimit(score)
	local t = GameConfig.BASE_TIME_LIMIT - score * GameConfig.TIME_DECREASE_PER_STAIR
	return math.max(t, GameConfig.MIN_TIME_LIMIT)
end

local function initPlayer(player)
	-- 스폰 위치: 첫 번째 계단 위
	local spawnPos = getStairPosition(1) + Vector3.new(0, GameConfig.STAIR_HEIGHT / 2 + 2.5, 0)
	local char = player.Character or player.CharacterAdded:Wait()
	local hrp = char:WaitForChild("HumanoidRootPart")
	hrp.CFrame = CFrame.new(spawnPos)

	playerStates[player.UserId] = {
		stairIndex = 1,
		score = 0,
		alive = true,
	}

	-- 클라이언트에 초기 상태 전송
	GameStateEvent:FireClient(player, {
		stairDirections = stairDirections,
		currentStair = 1,
		nextDir = stairDirections[2],
		timeLimit = getTimeLimit(0),
	})
end

-- ===================== 이동 처리 =====================
RequestMoveEvent.OnServerEvent:Connect(function(player, direction)
	local state = playerStates[player.UserId]
	if not state or not state.alive then return end

	local nextIndex = state.stairIndex + 1
	if nextIndex > GameConfig.POOL_SIZE then
		-- 모든 계단 클리어 (사실상 무한이므로 리셋)
		nextIndex = 1
	end

	local expectedDir = stairDirections[nextIndex]

	if direction == expectedDir then
		-- 성공
		state.stairIndex = nextIndex
		state.score = state.score + 1

		local newNextIndex = nextIndex + 1
		local newNextDir = stairDirections[newNextIndex] or "Left"
		local newTimeLimit = getTimeLimit(state.score)

		MoveResultEvent:FireClient(player, {
			success = true,
			newStairIndex = nextIndex,
			nextDir = newNextDir,
			score = state.score,
			timeLimit = newTimeLimit,
		})
	else
		-- 실패 → 낙사
		state.alive = false
		GameOverEvent:FireClient(player, { score = state.score })
	end
end)

-- ===================== 낙사 감지 (Y < 0 이면 사망) =====================
RunService.Heartbeat:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		local state = playerStates[player.UserId]
		if state and state.alive then
			local char = player.Character
			if char then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp and hrp.Position.Y < 0 then
					state.alive = false
					GameOverEvent:FireClient(player, { score = state.score })
				end
			end
		end
	end
end)

-- ===================== 플레이어 이벤트 =====================
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		initPlayer(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	playerStates[player.UserId] = nil
end)
