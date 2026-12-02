local Players = game:GetService("Players")
require(script.Parent.Map).build()
local Plots = require(script.Parent.Plots)

-- first free plot on join; when all five are taken the player is a visitor (no plot)
Players.PlayerAdded:Connect(Plots.assign)
Players.PlayerRemoving:Connect(Plots.release)
for _, p in Players:GetPlayers() do Plots.assign(p) end
