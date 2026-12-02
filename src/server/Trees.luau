-- Big fantasy trees built from parts: twisting trunks, root flare, forking arched branches, leaf clumps.
-- Models are tagged "SwayTree" with a Root attribute; the client (Foliage.client.luau) animates their
-- "Leaf" and "Strand" parts and spawns falling leaves from "Leaf" parts.
local Q = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Quality"))
local Trees = {}

local BARK = {Color3.fromRGB(78, 66, 80), Color3.fromRGB(92, 74, 74), Color3.fromRGB(70, 62, 86)}
local OAK_LEAF = {Color3.fromRGB(34, 96, 104), Color3.fromRGB(46, 122, 112), Color3.fromRGB(62, 146, 126), Color3.fromRGB(38, 84, 122)}
local SPIRIT_LEAF = {Color3.fromRGB(150, 235, 240), Color3.fromRGB(190, 225, 255), Color3.fromRGB(170, 200, 255)}
local WILLOW_LEAF = {Color3.fromRGB(70, 130, 220), Color3.fromRGB(100, 165, 240), Color3.fromRGB(85, 110, 215)}
local WILLOW_STRAND = {Color3.fromRGB(100, 185, 255), Color3.fromRGB(150, 220, 255), Color3.fromRGB(120, 145, 255)}
local MOSS = Color3.fromRGB(78, 130, 98)
local CAPS = {Color3.fromRGB(140, 215, 255), Color3.fromRGB(190, 150, 255), Color3.fromRGB(255, 170, 235)}

-- anchored, non-colliding, non-touching part; override anything via props
local function make(parent: Instance, props: {[string]: any}): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch = true, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end

local function rv(r: Random): Vector3
	return Vector3.new(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1))
end

local function glow(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = color, range, brightness, parent
end

-- soft drifting specks (default sparkle texture) from the volume of `part`
local function drift(part: Part, color: Color3, rate: number, fall: number)
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Lifetime, e.Speed = rate, NumberRange.new(7, 10), NumberRange.new(0, 1)
	e.Acceleration, e.LightEmission, e.Size = Vector3.new(0, -fall, 0), 1, NumberSequence.new(0.5)
	e.Color = ColorSequence.new(color)
	e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(1, 1)})
	e.Parent = part
end

-- one limb segment: a cylinder from a to b
local function limb(ctx, a: Vector3, b: Vector3, rad: number, solid: boolean?)
	local len = (b - a).Magnitude
	make(ctx.parent, {Name = "Limb", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len + rad * 0.6, rad * 2, rad * 2),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0),
		Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = solid or false})
end

-- leaf clump: a few big flattened blobs
local function clump(ctx, p: Vector3, size: number)
	local r = ctx.r
	for _ = 1, Q.clumpBlobs do
		local sz = size * r:NextNumber(0.8, 1.2)
		make(ctx.parent, {Name = "Leaf", Shape = Enum.PartType.Ball, Size = Vector3.new(sz, sz * r:NextNumber(0.6, 0.85), sz),
			Position = p + rv(r) * size * 0.35, Material = ctx.leafMat, Transparency = ctx.leafAlpha,
			Color = ctx.leaf[r:NextInteger(1, #ctx.leaf)], CastShadow = false})
	end
end

-- thin vertical strand hanging from p (moss on oaks, curtains on willows); the client swings it as a pendulum
local function hang(ctx, p: Vector3, len: number, thick: number, color: Color3, neon: boolean)
	make(ctx.parent, {Name = "Strand", Size = Vector3.new(thick, len, thick), Position = p - Vector3.new(0, len / 2, 0),
		Material = neon and Enum.Material.Neon or Enum.Material.Grass, Color = color,
		Transparency = neon and 0.2 or 0, CastShadow = false, CanQuery = false})
end

-- one branch: curvy chain of limbs that forks sideways and ends in a leaf clump.
-- g is per-step gravity (negative droops); n overrides the segment count
local function grow(ctx, p: Vector3, dir: Vector3, len: number, rad: number, depth: number, g: number, foliage: boolean, n: number?)
	local r = ctx.r
	local count = n or math.max(2, math.floor(len / (4 + rad * 1.5)))
	local step = len / count
	for i = 1, count do
		dir = (dir + rv(r) * 0.22 + Vector3.new(0, g, 0)).Unit
		local q = p + dir * step
		local ri = rad * (1 - 0.6 * i / count)
		limb(ctx, p, q, ri)
		if ctx.node then ctx.node(q, ri, depth) end
		if depth > 0 and i < count and r:NextNumber() < Q.forkChance then
			grow(ctx, q, (dir * 0.6 + rv(r) + Vector3.new(0, 0.3, 0)).Unit, len * r:NextNumber(0.45, 0.65), ri * 0.7, depth - 1, g, foliage)
		end
		p = q
	end
	if foliage then clump(ctx, p, ctx.leafSize * (depth == 0 and 1 or 1.25)) end
end

-- twisting trunk from base up H studs; returns its points (1 = buried base, last = top). lean pushes the top sideways
local function trunk(ctx, base: Vector3, H: number, R0: number, ph: number, lean: Vector3?): {Vector3}
	local pts, n = {base - Vector3.new(0, 5, 0)}, 7
	for i = 1, n do
		local f = i / n
		pts[i + 1] = base + Vector3.new(math.sin(i * 0.8 + ph) * H * 0.07 * f, H * f, math.cos(i * 0.65 + ph) * H * 0.07 * f)
			+ (lean or Vector3.zero) * f
		limb(ctx, pts[i], pts[i + 1], R0 * (1 - 0.45 * f), true)
	end
	return pts
end

-- roots creeping out from the trunk foot and diving into the ground
local function roots(ctx, pos: Vector3, count: number, R0: number, len: number, skip: number?, skipAngle: number?)
	local r = ctx.r
	for k = 1, count do
		local a = k / count * 2 * math.pi + r:NextNumber(-0.25, 0.25)
		local far = skip and math.abs((a - skip + math.pi) % (2 * math.pi) - math.pi) < (skipAngle or 0.5)
		if not far then
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			grow(ctx, pos + out * R0 * 0.5 + Vector3.new(0, R0 * 0.9, 0), out + Vector3.new(0, 0.3, 0),
				r:NextNumber(0.75, 1.25) * len, R0 * 0.45, 0, -0.16, false, 4)
		end
	end
end

-- far-away stand-in: one trunk + one big blob. The client swaps it with the "Detail" folder by distance
local function addLod(m: Model, pos: Vector3, H: number, R0: number, bark: Color3, leaf: Color3, mat: Enum.Material, alpha: number, blob: number, blobY: number)
	local lod = Instance.new("Folder")
	lod.Name = "Lod"
	make(lod, {Name = "LodTrunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(H, R0 * 1.6, R0 * 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, H / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Wood, Color = bark})
	make(lod, {Name = "LodLeaf", Shape = Enum.PartType.Ball, Size = Vector3.new(blob, blob * 0.55, blob), Position = pos + Vector3.new(0, blobY, 0),
		Material = mat, Color = leaf, Transparency = alpha, CastShadow = false})
	lod.Parent = m
end

local function finish(m: Model, parent: Instance, pos: Vector3, still: boolean?)
	m:SetAttribute("Root", pos)
	if not still then m:AddTag("SwayTree") end
	m.Parent = parent
end

-- ancient oak / glowing spirit tree
local function build(kind: string, parent: Instance, pos: Vector3, r: Random, scale: number?, still: boolean?): Model
	local s = scale or r:NextNumber(0.9, 1.3)
	local spirit = kind == "Spirit"
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = kind, Enum.ModelStreamingMode.Atomic
	local detail = Instance.new("Folder")
	detail.Name, detail.Parent = "Detail", m
	local ctx: any = {parent = detail, r = r, bark = spirit and Color3.fromRGB(205, 210, 232) or BARK[r:NextInteger(1, #BARK)],
		leaf = spirit and SPIRIT_LEAF or OAK_LEAF, leafMat = spirit and Enum.Material.Neon or Enum.Material.Grass,
		leafAlpha = spirit and 0.35 or 0, leafSize = 19 * s}
	ctx.node = function(q: Vector3, ri: number, depth: number)
		if not spirit and depth <= 1 and r:NextNumber() < 0.08 then -- hanging moss
			hang(ctx, q - Vector3.new(0, ri, 0), r:NextNumber(5, 10) * s, 0.4, MOSS, false)
		end
	end

	local H, R0, ph = r:NextNumber(36, 50) * s, r:NextNumber(4.5, 6.5) * s, r:NextNumber(0, 6.28)
	local pts = trunk(ctx, pos, H, R0, ph)
	roots(ctx, pos, 6, R0, 19 * s)

	local nb = r:NextInteger(5, 7) -- sweeping primary branches from the upper trunk
	for k = 1, nb do
		local a = k / nb * 2 * math.pi + r:NextNumber(-0.4, 0.4)
		local i = r:NextInteger(4, #pts)
		local rad = R0 * (1 - 0.45 * (i - 1) / 7) * 0.55
		grow(ctx, pts[i], Vector3.new(math.cos(a), 0.55, math.sin(a)), r:NextNumber(26, 40) * s, rad, 2, -0.07, true)
	end
	grow(ctx, pts[#pts], Vector3.new(0, 1, 0), 16 * s, R0 * 0.4, 1, -0.02, true)
	clump(ctx, pts[#pts] + Vector3.new(0, 6 * s, 0), 26 * s)

	if not spirit then -- moss on the trunk foot
		for _ = 1, 4 do
			local a, sz = r:NextNumber(0, 6.28), r:NextNumber(2, 4) * s
			make(detail, {Name = "Moss", Shape = Enum.PartType.Ball, Size = Vector3.new(sz, sz * 0.4, sz), Material = Enum.Material.Grass, Color = MOSS,
				Position = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * R0 * r:NextNumber(0.9, 1.5) + Vector3.new(0, r:NextNumber(0.5, 3), 0)})
		end
	else
		local blob = detail:FindFirstChild("Leaf")
		if blob then glow(blob, Color3.fromRGB(150, 225, 255), 40, 1.5) end
	end
	if not still then addLod(m, pos, H, R0, ctx.bark, ctx.leaf[1], ctx.leafMat, ctx.leafAlpha, 62 * s, H + 8 * s) end
	finish(m, parent, pos, still)
	return m
end

function Trees.oak(parent: Instance, pos: Vector3, r: Random, scale: number?, still: boolean?): Model
	return build("Oak", parent, pos, r, scale, still)
end

function Trees.spirit(parent: Instance, pos: Vector3, r: Random, scale: number?, still: boolean?): Model
	return build("Spirit", parent, pos, r, scale, still)
end

-- weeping willow: three leaning trunks, rising arched branches, curtains of glowing blue strands down to the ground
function Trees.willow(parent: Instance, pos: Vector3, r: Random, scale: number?): Model
	local s = scale or 1
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = "Willow", Enum.ModelStreamingMode.Atomic
	local detail = Instance.new("Folder")
	detail.Name, detail.Parent = "Detail", m
	local ctx: any = {parent = detail, r = r, bark = Color3.fromRGB(96, 98, 130), leaf = WILLOW_LEAF,
		leafMat = Enum.Material.Grass, leafAlpha = 0.1, leafSize = 16 * s}
	ctx.node = function(q: Vector3)
		local len = q.Y - pos.Y - r:NextNumber(1, 5)
		if len < 10 * s then return end
		local n = math.floor(Q.willowStrands) + (r:NextNumber() < Q.willowStrands % 1 and 1 or 0)
		for _ = 1, n do
			hang(ctx, q + Vector3.new(r:NextNumber(-3, 3), 0, r:NextNumber(-3, 3)) * s, len, 0.9 * math.max(s, 0.7),
				WILLOW_STRAND[r:NextInteger(1, #WILLOW_STRAND)], true)
		end
	end

	-- tall, thick trunk so the crown clearly stands on it
	local H, R0, ph = 36 * s, 7.5 * s, r:NextNumber(0, 6.28)
	local pts = trunk(ctx, pos, H, R0, ph)
	for k = 1, 2 do -- side trunks leaning outward
		local a = ph + k * 2.1
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		trunk(ctx, pos + out * R0 * 0.8, H * 0.75, R0 * 0.55, ph + k, out * H * 0.2)
	end
	roots(ctx, pos, 8, R0, 24 * s)

	local nb = 8
	for k = 1, nb do -- branches rise and arch outward first; the drooping comes from the strands
		local a = k / nb * 2 * math.pi + r:NextNumber(-0.3, 0.3)
		grow(ctx, pts[r:NextInteger(6, #pts)], Vector3.new(math.cos(a), 0.9, math.sin(a)), r:NextNumber(30, 42) * s, R0 * 0.45, 1, -0.05, true)
	end
	clump(ctx, pts[#pts] + Vector3.new(0, 4 * s, 0), 24 * s)

	local orb = make(detail, {Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.one * 3 * s, Position = pos + Vector3.new(0, H * 0.9, 0),
		Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 210, 255), Transparency = 0.3})
	glow(orb, Color3.fromRGB(120, 185, 255), 60, 2.5)
	local petals = make(detail, {Name = "Petals", Size = Vector3.new(90 * s, 1, 90 * s), Position = pos + Vector3.new(0, 36 * s, 0),
		Transparency = 1, CanQuery = false})
	drift(petals, Color3.fromRGB(170, 225, 255), 25, 1.5)
	addLod(m, pos, H, R0, ctx.bark, WILLOW_LEAF[1], Enum.Material.Grass, 0.1, 85 * s, H + 14 * s)
	finish(m, parent, pos)
	return m
end

-- hollow elder tree: walk in through the glowing doorway (facing `faceTo`) to a lit chamber under the canopy
function Trees.elder(parent: Instance, pos: Vector3, r: Random, faceTo: Vector3): Model
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = "Elder", Enum.ModelStreamingMode.Atomic
	local ctx: any = {parent = m, r = r, bark = BARK[1], leaf = OAK_LEAF, leafMat = Enum.Material.Grass, leafAlpha = 0, leafSize = 24}
	ctx.node = function(q: Vector3, ri: number, depth: number)
		if depth <= 1 and r:NextNumber() < 0.12 then hang(ctx, q - Vector3.new(0, ri, 0), r:NextNumber(5, 10), 0.4, MOSS, false) end
	end
	local R, H, N = 9, 32, 9
	local door = math.atan2(faceTo.Z - pos.Z, faceTo.X - pos.X)
	local w = 2 * R * math.tan(math.pi / N) + 1.5
	local mid = pos + Vector3.new(0, H / 2, 0)
	for i = 1, N - 1 do -- ring of bark slabs, one slab left out for the door
		local a = door + i * 2 * math.pi / N
		make(m, {Name = "Bark", Size = Vector3.new(w, H, 3.5), CFrame = CFrame.lookAt(pos + Vector3.new(math.cos(a) * R, H / 2, math.sin(a) * R), mid),
			Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = true})
	end
	local out = Vector3.new(math.cos(door), 0, math.sin(door))
	local side = Vector3.new(-out.Z, 0, out.X)
	local doorAt = pos + out * R
	make(m, {Name = "Lintel", Size = Vector3.new(w * 0.55, H - 9, 3.5), CFrame = CFrame.lookAt(doorAt + Vector3.new(0, 9 + (H - 9) / 2, 0), mid),
		Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = true})
	for _, sd in {-2.4, 2.4} do -- glowing gold door frame
		make(m, {Name = "DoorPost", Size = Vector3.new(0.5, 9, 0.5), Position = doorAt + out * 1.8 + side * sd + Vector3.new(0, 4.5, 0),
			Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 205, 110)})
	end
	make(m, {Name = "DoorBar", Size = Vector3.new(0.5, 0.5, 5.3), CFrame = CFrame.lookAt(doorAt + out * 1.8 + Vector3.new(0, 9, 0), doorAt + out * 1.8 + side + Vector3.new(0, 9, 0)),
		Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 205, 110)})
	make(m, {Name = "Roof", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 22, 22), CFrame = CFrame.new(pos + Vector3.new(0, H + 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = true})
	make(m, {Name = "Floor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 15, 15), CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = Enum.Material.Grass, Color = MOSS, CanCollide = true})
	local core = make(m, {Name = "Heart", Size = Vector3.new(2.5, 4, 2.5), CFrame = CFrame.new(pos + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0.8, 0),
		Material = Enum.Material.Neon, Color = Color3.fromRGB(140, 215, 255), Transparency = 0.1})
	core:SetAttribute("Bob", 0.8)
	core:SetAttribute("Spin", 1)
	core:AddTag("Float")
	glow(core, Color3.fromRGB(140, 215, 255), 40, 2)

	roots(ctx, pos, 8, 6, 20, door, 0.6)
	for k = 1, 7 do -- huge crown
		local a = k / 7 * 2 * math.pi + r:NextNumber(-0.3, 0.3)
		grow(ctx, pos + Vector3.new(math.cos(a) * 5, H, math.sin(a) * 5), Vector3.new(math.cos(a), 0.55, math.sin(a)), r:NextNumber(30, 42), 4.2, 2, -0.07, true)
	end
	clump(ctx, pos + Vector3.new(0, H + 8, 0), 32)
	finish(m, parent, pos)
	return m
end

-- ring of glowing mushrooms around a sparkling centre
function Trees.fairyRing(parent: Instance, pos: Vector3, r: Random): Model
	local m = Instance.new("Model")
	m.Name = "FairyRing"
	for i = 1, 14 do
		local a, d, h = i / 14 * 2 * math.pi + r:NextNumber(-0.1, 0.1), 8 + r:NextNumber(-0.8, 0.8), r:NextNumber(1.6, 3.2)
		local at = pos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		make(m, {Name = "Stem", Size = Vector3.new(0.5, h, 0.5), Position = at + Vector3.new(0, h / 2, 0), Color = Color3.fromRGB(235, 235, 245)})
		make(m, {Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(h * 1.2, h * 0.6, h * 1.2), Position = at + Vector3.new(0, h, 0),
			Material = Enum.Material.Neon, Color = CAPS[r:NextInteger(1, #CAPS)], CastShadow = false})
	end
	local core = make(m, {Name = "Core", Size = Vector3.new(10, 1, 10), Position = pos + Vector3.new(0, 1, 0), Transparency = 1, CanQuery = false})
	drift(core, Color3.fromRGB(200, 190, 255), 12, -1.5) -- rises
	glow(core, Color3.fromRGB(170, 190, 255), 28, 1.5)
	m.Parent = parent
	return m
end

-- scatter `count` big trees (mostly oaks, some spirit trees) in a few groves around random centres, leaving open meadows.
-- ok(x, z) says where trees may stand; trunks stay at least 24 studs apart
function Trees.forest(parent: Instance, r: Random, count: number, half: Vector2, ok: (number, number) -> boolean)
	local centres: {Vector2} = {}
	for _ = 1, 400 do
		if #centres >= math.ceil(count / 5) then break end
		local x, z = r:NextNumber(-half.X, half.X), r:NextNumber(-half.Y, half.Y)
		if ok(x, z) then table.insert(centres, Vector2.new(x, z)) end
	end
	if #centres == 0 then return end
	local placed: {Vector2} = {}
	for _ = 1, count * 80 do
		if #placed >= count then break end
		local c = centres[r:NextInteger(1, #centres)]
		local a, d = r:NextNumber(0, 2 * math.pi), math.sqrt(r:NextNumber()) * 50
		local x, z = c.X + math.cos(a) * d, c.Y + math.sin(a) * d
		local good = math.abs(x) < half.X and math.abs(z) < half.Y and ok(x, z)
		if good then
			for _, q in placed do
				if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < 576 then good = false break end
			end
		end
		if good then
			table.insert(placed, Vector2.new(x, z))
			if r:NextNumber() < 0.15 then Trees.spirit(parent, Vector3.new(x, 0, z), r) else Trees.oak(parent, Vector3.new(x, 0, z), r) end
		end
	end
end

return Trees
