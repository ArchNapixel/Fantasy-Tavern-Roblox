local Players = game:GetService("Players")
local Map = require(script.Parent.Map)

local plots = Map.build()
local owners: {[Player]: Part} = {}

local function assign(player: Player)
	for _, plot in plots do
		if plot:GetAttribute("OwnerId") == 0 then
			plot:SetAttribute("OwnerId", player.UserId)
			plot.BillboardGui.Label.Text = player.DisplayName .. "'s Tavern"
			owners[player] = plot
			return
		end
	end
	player:Kick("Tavern is full (5 players max).")
end

local function release(player: Player)
	local plot = owners[player]
	if not plot then return end
	owners[player] = nil
	plot:SetAttribute("OwnerId", 0)
	plot.BillboardGui.Label.Text = "Unclaimed Land"
	-- ponytail: leaves any built items behind; clear the plot's build folder here once building exists
end

local function onPlayer(player: Player)
	assign(player)
	player.CharacterAdded:Connect(function(char)
		local plot = owners[player]
		if plot then char:PivotTo(plot.CFrame + Vector3.new(0, 5, 0)) end
	end)
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(release)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
