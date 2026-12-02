-- Client-side foliage life: sways trees near the camera and rains leaves from their canopies.
-- Server tags each tree Model "SwayTree" (Root attribute); we animate its "Leaf" blobs and "Strand" pendulums.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

type Entry = {part: BasePart, base: CFrame, strand: boolean, phase: number, pivot: Vector3, amp: number}
local trees: {[Instance]: {root: Vector3, parts: {Entry}, range: number}} = {}

local function add(m: Instance)
	local root = m:GetAttribute("Root")
	if not root then return end
	local list: {Entry} = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Leaf" or p.Name == "Strand") then
			local cf, strand = p.CFrame, p.Name == "Strand"
			table.insert(list, {part = p, base = cf, strand = strand, phase = (cf.X + cf.Z) * 0.05,
				pivot = strand and cf:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0)) or root,
				amp = strand and 0.09 * math.min(1, 25 / p.Size.Y) or 0})
		end
	end
	trees[m] = {root = root, parts = list, range = m.Name == "Willow" and 260 or 150}
end
for _, m in CollectionService:GetTagged("SwayTree") do add(m) end
CollectionService:GetInstanceAddedSignal("SwayTree"):Connect(add)
CollectionService:GetInstanceRemovedSignal("SwayTree"):Connect(function(m) trees[m] = nil end)

-- falling leaves: pooled flat parts that spawn under real canopies (a ray from the sky must hit a "Leaf")
local leaves = {}
for _ = 1, 36 do
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.Material, p.Position = Vector3.new(0.9, 0.08, 0.6), Enum.Material.SmoothPlastic, Vector3.new(0, -500, 0)
	p.Parent = workspace
	table.insert(leaves, {part = p, alive = false, x = 0, y = 0, z = 0, ph = 0})
end

RunService.RenderStepped:Connect(function(dt)
	local t, cam = os.clock(), workspace.CurrentCamera.CFrame.Position

	for _, tr in trees do
		if (tr.root - cam).Magnitude < tr.range then
			local wind = math.sin(t * 0.7 + (tr.root.X + tr.root.Z) * 0.01) * 0.012 -- whole-tree lean
			for _, e in tr.parts do
				local a = e.strand and math.sin(t * 1.1 + e.phase) * e.amp + wind * 3 or wind + math.sin(t * 1.7 + e.phase) * 0.006
				e.part.CFrame = CFrame.new(e.pivot) * CFrame.Angles(a * 0.6, 0, a) * CFrame.new(-e.pivot) * e.base
			end
		end
	end

	local tries = 4 -- cap raycasts per frame
	for _, l in leaves do
		if not l.alive and tries > 0 then
			tries -= 1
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
