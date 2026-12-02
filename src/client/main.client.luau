-- Bobs and spins anything tagged "Float" (gems, floating isles). Client-side so it costs no replication.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local floats: {[PVInstance]: {base: CFrame, phase: number}} = {}
local function add(i: PVInstance) floats[i] = {base = i:GetPivot(), phase = math.random() * 6.28} end
for _, i in CollectionService:GetTagged("Float") do add(i) end
CollectionService:GetInstanceAddedSignal("Float"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Float"):Connect(function(i) floats[i] = nil end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i, d in floats do
		local bob = math.sin(t + d.phase) * (i:GetAttribute("Bob") or 0.5)
		local spin = t * (i:GetAttribute("Spin") or 1)
		i:PivotTo(CFrame.new(d.base.Position + Vector3.new(0, bob, 0)) * CFrame.Angles(0, spin, 0) * d.base.Rotation)
	end
end)
