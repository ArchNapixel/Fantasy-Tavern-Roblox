-- Client-side foliage life, kept cheap: the willow's hanging strands swing (with a wind gust that rolls through
-- every ~14 s), updated ~20 times a second with one BulkMoveTo, and a small pool of leaves falls from its crown.
-- Tuning lives in ReplicatedStorage.Shared.Quality.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Q = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Quality"))

-- one moving part; bits under a strand share its pivot, phase and amplitude so they swing as one piece
type Entry = {part: BasePart, base: CFrame, pivot: Vector3, phase: number, amp: number, front: number}
type Tree = {root: Vector3, entries: {Entry}, parts: {BasePart}, cframes: {CFrame}, range: number, dist: number}
local trees: {[Instance]: Tree} = {}

local function add(m: Instance)
	local root = m:GetAttribute("Root")
	if not root then return end
	local entries: {Entry} = {}
	local parts: {BasePart} = {}
	for _, p in (m:FindFirstChild("Detail") or m):GetChildren() do
		if p:IsA("BasePart") and p.Name == "Strand" then
			local pivot = p.CFrame:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0))
			local phase, amp = (pivot.X + pivot.Z) * 0.05, 0.09 * math.min(1, 25 / p.Size.Y)
			local front = (pivot.X * 0.7 + pivot.Z * 0.7) / 25 -- where the gust reaches this strand
			for _, q in {p, table.unpack(p:GetChildren())} do
				if q:IsA("BasePart") then
					table.insert(entries, {part = q, base = q.CFrame, pivot = pivot, phase = phase, amp = amp, front = front})
					table.insert(parts, q)
				end
			end
		end
	end
	trees[m] = {root = root, entries = entries, parts = parts, cframes = table.create(#parts),
		range = m.Name == "Willow" and Q.willowRange or Q.swayRange, dist = 0}
end
for _, m in CollectionService:GetTagged("SwayTree") do add(m) end
CollectionService:GetInstanceAddedSignal("SwayTree"):Connect(add)
CollectionService:GetInstanceRemovedSignal("SwayTree"):Connect(function(m) trees[m] = nil end)

-- falling leaves: pooled flat parts that spawn under the crown (a ray from the sky must hit a "Leaf" ribbon)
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
			if tr.dist < tr.range and #tr.parts > 0 then table.insert(active, tr) end
		end
		table.sort(active, function(a, b) return a.dist < b.dist end)
		local cycle = t % 14 -- a gust rolls across every 14 s
		for i = 1, math.min(#active, Q.swayTrees) do
			local tr = active[i]
			local wind = math.sin(t * 0.7 + (tr.root.X + tr.root.Z) * 0.01) * 0.03
			for k, e in tr.entries do
				local gust = 0.08 * math.exp(-((cycle - 4 - e.front) ^ 2) * 0.8)
				local a = math.sin(t * 1.1 + e.phase) * e.amp + wind + gust
				tr.cframes[k] = CFrame.new(e.pivot) * CFrame.Angles(a * 0.6, 0, a) * CFrame.new(-e.pivot) * e.base
			end
			workspace:BulkMoveTo(tr.parts, tr.cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
