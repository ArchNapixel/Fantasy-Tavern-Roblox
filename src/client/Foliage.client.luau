-- Client-side foliage life, kept cheap: only willow/moss strands swing (a few trees, ~20 updates/s),
-- far trees swap to a 2-part stand-in, and a small pool of leaves falls from real canopies.
-- Tuning lives in ReplicatedStorage.Shared.Quality.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Q = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Quality"))

type Strand = {part: BasePart, base: CFrame, pivot: Vector3, phase: number, amp: number}
type Tree = {model: Instance, root: Vector3, detail: Instance?, lod: Instance?, strands: {Strand}, range: number, near: boolean, dist: number}
local trees: {[Instance]: Tree} = {}

local function add(m: Instance)
	local root = m:GetAttribute("Root")
	if not root then return end
	local detail = m:FindFirstChild("Detail")
	local strands: {Strand} = {}
	for _, p in (detail or m):GetChildren() do
		if p:IsA("BasePart") and p.Name == "Strand" then
			local cf = p.CFrame
			table.insert(strands, {part = p, base = cf, pivot = cf:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0)),
				phase = (cf.X + cf.Z) * 0.05, amp = 0.09 * math.min(1, 25 / p.Size.Y)})
		end
	end
	trees[m] = {model = m, root = root, detail = detail, lod = m:FindFirstChild("Lod"), strands = strands,
		range = m.Name == "Willow" and Q.willowRange or Q.swayRange, near = true, dist = 0}
end
for _, m in CollectionService:GetTagged("SwayTree") do add(m) end
CollectionService:GetInstanceAddedSignal("SwayTree"):Connect(add)
CollectionService:GetInstanceRemovedSignal("SwayTree"):Connect(function(m)
	local tr = trees[m]
	if tr and tr.detail and not tr.near then tr.detail:Destroy() end -- parked detail would otherwise leak
	trees[m] = nil
end)

-- falling leaves: pooled flat parts that spawn under real canopies (a ray from the sky must hit a "Leaf")
local leaves = {}
for _ = 1, Q.fallingLeaves do
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.Material, p.Position = Vector3.new(0.9, 0.08, 0.6), Enum.Material.SmoothPlastic, Vector3.new(0, -500, 0)
	p.Parent = workspace
	table.insert(leaves, {part = p, alive = false, x = 0, y = 0, z = 0, ph = 0})
end

local acc, spawnAcc = 0, 0
local active: {Tree} = {}

RunService.RenderStepped:Connect(function(dt)
	local t, cam = os.clock(), workspace.CurrentCamera.CFrame.Position

	acc += dt
	if acc >= 1 / Q.swayHz then
		acc = 0
		table.clear(active)
		for _, tr in trees do
			tr.dist = (tr.root - cam).Magnitude
			-- level of detail: park the full tree far away, show 2 parts instead (hysteresis stops flicker)
			if tr.lod and tr.detail then
				if tr.near and tr.dist > Q.lodHide then
					tr.near, tr.detail.Parent, tr.lod.Parent = false, nil, tr.model
				elseif not tr.near and tr.dist < Q.lodShow then
					tr.near, tr.detail.Parent, tr.lod.Parent = true, tr.model, nil
				end
			end
			if tr.near and tr.dist < tr.range and #tr.strands > 0 then table.insert(active, tr) end
		end
		table.sort(active, function(a, b) return a.dist < b.dist end)
		for i = 1, math.min(#active, Q.swayTrees) do
			local tr = active[i]
			local wind = math.sin(t * 0.7 + (tr.root.X + tr.root.Z) * 0.01) * 0.03
			for _, s in tr.strands do
				local a = math.sin(t * 1.1 + s.phase) * s.amp + wind
				s.part.CFrame = CFrame.new(s.pivot) * CFrame.Angles(a * 0.6, 0, a) * CFrame.new(-s.pivot) * s.base
			end
		end
	end

	spawnAcc += dt
	local canSpawn = spawnAcc > 0.15 -- at most one raycast per 0.15 s
	for _, l in leaves do
		if not l.alive and canSpawn then
			canSpawn, spawnAcc = false, 0
			local x, z = cam.X + (math.random() * 2 - 1) * 50, cam.Z + (math.random() * 2 - 1) * 50
			local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -200, 0))
			if hit and hit.Instance.Name == "Leaf" then
				l.alive, l.x, l.y, l.z, l.ph = true, x, hit.Position.Y - math.random() * 12, z, math.random() * 6.28
				l.part.Color = hit.Instance.Color
			end
		end
		if l.alive then
			l.y -= 2.2 * dt
			l.x += math.sin(t * 0.9 + l.ph) * 1.6 * dt
			l.z += math.cos(t * 0.7 + l.ph) * 1.2 * dt
			local pos = Vector3.new(l.x, l.y, l.z)
			if l.y < 0.3 or (pos - cam).Magnitude > 80 then
				l.alive = false
				l.part.Position = Vector3.new(0, -500, 0)
			else
				l.part.CFrame = CFrame.new(pos) * CFrame.Angles(t + l.ph, t * 0.6, l.ph)
			end
		end
	end
end)
