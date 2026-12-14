--[[
	GameManager
	------------------------------------------------
	A complete server-side game management system.

	Features:
		1. Leaderstats - Tracks Coins and Stage for every player.
		2. Coin Spawner - Spawns collectible coins around the map
		   that rotate, glow, and award currency when touched.
		3. Day/Night Cycle - Smoothly transitions the sky over time
		   for atmosphere.
		4. Welcome Messages - Greets players when they join and
		   announces when they leave.

	This script belongs in ServerScriptService and runs on the
	server, so all values it tracks are authoritative and safe
	from client-side tampering.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

-- =======================================================
-- CONFIGURATION
-- Change these values to tune the game without editing
-- any of the logic below.
-- =======================================================

local CONFIG = {
	CoinReward = 5,            -- Coins awarded per coin collected
	MaxCoinsInWorld = 15,        -- How many coins can exist at once
	CoinRespawnDelay = 4,        -- Seconds before a new coin spawns
	CoinSpawnRadius = 80,        -- How far from the origin coins appear
	CoinHeight = 4,              -- How high above the ground coins float
	DayNightCycleMinutes = 3,   -- Length of one full day/night cycle
	StartingCoins = 0,          -- Coins a brand new player begins with
}

-- Keeps track of every coin currently in the world so we can
-- manage counts and clean up when needed.
local activeCoins = {}

-- =======================================================
-- LEADERSTATS
-- Creates a stats folder inside each player that automatically
-- shows up on the Roblox leaderboard in the top-right corner.
-- =======================================================

local function setupLeaderstats(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = CONFIG.StartingCoins
	coins.Parent = leaderstats

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = leaderstats
end

-- =======================================================
-- COIN SYSTEM
-- Builds a spinning, glowing coin part. When a player touches
-- it, they earn coins, the coin disappears, and a replacement
-- is scheduled to spawn a few seconds later.
-- =======================================================

local function createCoin()
	local coin = Instance.new("Part")
	coin.Name = "Coin"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.4, 2.5, 2.5)
	coin.Material = Enum.Material.Neon
	coin.Color = Color3.fromRGB(255, 200, 60)
	coin.Anchored = true
	coin.CanCollide = false
	coin.CastShadow = false

	-- Pick a random position within the configured radius.
	local angle = math.random() * math.pi * 2
	local distance = math.random() * CONFIG.CoinSpawnRadius
	local x = math.cos(angle) * distance
	local z = math.sin(angle) * distance
	coin.CFrame = CFrame.new(x, CONFIG.CoinHeight, z)
		* CFrame.Angles(0, math.rad(90), 0)

	-- Add a soft point light so coins are easy to spot at night.
	local light = Instance.new("PointLight")
	light.Color = coin.Color
	light.Range = 8
	light.Brightness = 2
	light.Parent = coin

	-- Spin the coin forever using a heartbeat-driven loop.
	task.spawn(function()
		while coin.Parent do
			coin.CFrame = coin.CFrame * CFrame.Angles(0, math.rad(3), 0)
			task.wait(0.03)
		end
	end)

	-- Award coins to the first player who touches this coin.
	local collected = false
	coin.Touched:Connect(function(otherPart)
		if collected then return end

		local character = otherPart.Parent
		if not character then return end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then return end

		local player = Players:GetPlayerFromCharacter(character)
		if not player then return end

		-- Double-check the stats exist before writing to them.
		local stats = player:FindFirstChild("leaderstats")
		local coinsValue = stats and stats:FindFirstChild("Coins")
		if not coinsValue then return end

		collected = true
		coinsValue.Value += CONFIG.CoinReward

		-- Shrink the coin away for a satisfying pickup effect.
		local shrink = TweenService:Create(
			coin,
			TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Size = Vector3.new(0.05, 0.3, 0.3) }
		)
		shrink:Play()
		shrink.Completed:Wait()
		coin:Destroy()

		activeCoins[coin] = nil

		-- Schedule a replacement coin after a short delay.
		task.delay(CONFIG.CoinRespawnDelay, function()
			local newCoin = createCoin()
			if newCoin then
				activeCoins[newCoin] = true
			end
		end)
	end)

	coin.Parent = workspace
	return coin
end

-- Fill the world with the initial batch of coins.
for _ = 1, CONFIG.MaxCoinsInWorld do
	local coin = createCoin()
	if coin then
		activeCoins[coin] = true
	end
end

-- =======================================================
-- DAY / NIGHT CYCLE
-- Slowly rotates the clock time so the world has a natural
-- rhythm. The cycle length is controlled by the config above.
-- =======================================================

local secondsPerDay = CONFIG.DayNightCycleMinutes * 60
local hoursPerSecond = 24 / secondsPerDay

task.spawn(function()
	while true do
		Lighting.ClockTime = (Lighting.ClockTime + hoursPerSecond) % 24
		task.wait(1)
	end
end)

-- =======================================================
-- PLAYER LIFECYCLE
-- Welcome players when they join and say goodbye when they
-- leave. Also handles players already in the game before this
-- script started running.
-- =======================================================

local function onPlayerAdded(player)
	setupLeaderstats(player)
	print(player.Name .. " has joined the game. Welcome!")
end

local function onPlayerRemoving(player)
	print(player.Name .. " has left the game. See you next time!")
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Handle anyone who joined before the connections were made.
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
	
end
