-- The great willow, a fairy ring and ground cover, built from parts.
-- The willow Model is tagged "SwayTree" with a Root attribute; the client (Foliage.client.luau) swings its
-- "Strand" parts, swaps it for a cheap stand-in at distance, and rains leaves from its "Leaf" blobs.
-- (Oaks, spirit trees, the hollow elder and the forest scatterer were removed for now; see git history.)
local Q = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Quality"))
local Trees = {}

local WILLOW_LEAF = {Color3.fromRGB(70, 130, 220), Color3.fromRGB(100, 165, 240), Color3.fromRGB(85, 110, 215)}
local WILLOW_STRAND = {Color3.fromRGB(60, 110, 190), Color3.fromRGB(75, 135, 205), Color3.fromRGB(65, 95, 185)}
local WILLOW_GLINT = Color3.fromRGB(130, 200, 255)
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

-- one limb segment: a cylinder from a to b, with a round joint at b on thick limbs (hides the flat tube end)
local function limb(ctx, a: Vector3, b: Vector3, rad: number, solid: boolean?)
	local len = (b - a).Magnitude
	make(ctx.parent, {Name = "Limb", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len + rad * 0.6, rad * 2, rad * 2),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0),
		Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = solid or false})
	if rad > 1.4 then
		make(ctx.parent, {Name = "Limb", Shape = Enum.PartType.Ball, Size = Vector3.one * rad * 2, Position = b,
			Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = solid or false})
	end
end

-- leaf clump: several smaller tilted blobs in two layers (darker underside, lighter bluer top), slightly see-through
local function clump(ctx, p: Vector3, size: number)
	local r = ctx.r
	for i = 1, Q.clumpBlobs do
		local top = i > Q.clumpBlobs / 2
		local sz = size * r:NextNumber(0.45, 0.8)
		local c = ctx.leaf[r:NextInteger(1, #ctx.leaf)]
		if top then c = c:Lerp(Color3.fromRGB(190, 235, 255), 0.18) end
		local o = rv(r)
		make(ctx.parent, {Name = "Leaf", Shape = Enum.PartType.Ball, Size = Vector3.new(sz, sz * r:NextNumber(0.4, 0.7), sz),
			CFrame = CFrame.new(p + Vector3.new(o.X * size * 0.5, (top and 0.18 or -0.12) * size + o.Y * size * 0.15, o.Z * size * 0.5))
				* CFrame.Angles(r:NextNumber(-0.5, 0.5), r:NextNumber(0, 6.28), r:NextNumber(-0.5, 0.5)),
			Material = ctx.leafMat, Transparency = ctx.leafAlpha + 0.12, Color = c, CastShadow = false})
	end
end

-- thin vertical strand hanging from p; the client swings it as a pendulum
local function hang(ctx, p: Vector3, len: number, thick: number, color: Color3, mat: Enum.Material, alpha: number)
	make(ctx.parent, {Name = "Strand", Size = Vector3.new(thick, len, thick), Position = p - Vector3.new(0, len / 2, 0),
		Material = mat, Color = color, Transparency = alpha, CastShadow = false, CanQuery = false})
end

-- one branch: curvy chain of limbs that forks sideways and ends in a leaf clump.
-- g is per-step gravity (negative droops)
local function grow(ctx, p: Vector3, dir: Vector3, len: number, rad: number, depth: number, g: number)
	local r = ctx.r
	local count = math.max(2, math.floor(len / (4 + rad * 1.5)))
	local step = len / count
	for i = 1, count do
		dir = (dir + rv(r) * 0.22 + Vector3.new(0, g, 0)).Unit
		local q = p + dir * step
		local ri = rad * (1 - 0.6 * i / count)
		limb(ctx, p, q, ri)
		if ctx.node then ctx.node(q) end
		if depth > 0 and i < count and r:NextNumber() < Q.forkChance then
			grow(ctx, q, (dir * 0.6 + rv(r) + Vector3.new(0, 0.3, 0)).Unit, len * r:NextNumber(0.45, 0.65), ri * 0.7, depth - 1, g)
		end
		p = q
	end
	if depth ~= 1 or r:NextNumber() < 0.5 then clump(ctx, p, ctx.leafSize * (depth == 0 and 1 or 1.25)) end -- inner forks stay bare so branches show
end

-- twisting trunk from base up H studs; returns its points (1 = buried base, last = top). lean pushes the top sideways
local function trunk(ctx, base: Vector3, H: number, R0: number, ph: number, lean: Vector3?): {Vector3}
	local pts, n = {base - Vector3.new(0, 5, 0)}, 7
	for i = 1, n do
		local f = i / n
		pts[i + 1] = base + Vector3.new(math.sin(i * 0.8 + ph) * H * 0.12 * f, H * f, math.cos(i * 0.65 + ph) * H * 0.12 * f)
			+ (lean or Vector3.zero) * f
		limb(ctx, pts[i], pts[i + 1], R0 * (1 - 0.45 * f), true)
	end
	return pts
end

-- stepped flare so the trunk widens into its roots instead of poking out of the ground
local function flare(ctx, pos: Vector3, R0: number)
	for k = 0, 6 do
		local rad = R0 * (1 + 0.9 * (1 - k / 6) ^ 2)
		make(ctx.parent, {Name = "Flare", Shape = Enum.PartType.Cylinder, Size = Vector3.new(R0 * 0.45, rad * 2, rad * 2),
			CFrame = CFrame.new(pos + Vector3.new(0, k * R0 * 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Material = Enum.Material.Wood, Color = ctx.bark, CanCollide = true})
	end
end

-- one root: ~8 short overlapping cylinders. It starts high on the flare, swoops down to the ground, hugs it half-buried,
-- and dives under, thinning to a fine tip. `dive` pushes it down faster (roots that sink into the spring pool).
-- Side roots branch off the outer half; moss sits on top; thin glowing veins run along the first segments.
local function root(ctx, base: Vector3, a: number, len: number, rad: number, h0: number, depth: number, dive: number)
	local r = ctx.r
	local n, ph = 8, r:NextNumber(0, 6.28)
	local fwd = Vector3.new(math.cos(a), 0, math.sin(a))
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	local prevP, prevR
	for i = 0, n do
		local t = i / n
		local ri = math.max(0.3, rad * (1 - 0.85 * t))
		local y = h0 * (1 - t) ^ 3 + ri * 0.3 - 3 * math.max(0, t - 0.7) - dive * t ^ 1.5
		local ground = base + fwd * (len * t) + side * math.sin(t * 3 + ph) * len * 0.1 * t
		local p = ground + Vector3.new(0, y, 0)
		if prevP then
			local d, rr = (p - prevP).Magnitude, (prevR + ri) / 2
			make(ctx.parent, {Name = "Root", Shape = Enum.PartType.Cylinder, Size = Vector3.new(d + rr * 0.5, rr * 2, rr * 2),
				CFrame = CFrame.lookAt((prevP + p) / 2, p) * CFrame.Angles(0, math.pi / 2, 0), Material = Enum.Material.Wood, Color = ctx.rootBark})
			if Q.rootDetail >= 1 and rr > 0.9 and i <= 6 then -- glowing vein along the top
				local lift = Vector3.new(0, rr * 0.8, 0)
				make(ctx.parent, {Name = "Vein", Size = Vector3.new(0.18, 0.18, d), CFrame = CFrame.lookAt((prevP + p) / 2 + lift, p + lift),
					Material = Enum.Material.Neon, Color = Color3.fromRGB(90, 200, 255), Transparency = 0.3, CastShadow = false})
			end
			if (i == 2 or i == 4) and r:NextNumber() < 0.5 then
				make(ctx.parent, {Name = "Moss", Shape = Enum.PartType.Ball, Size = Vector3.new(rr * 1.6, rr * 0.5, rr * 1.6),
					Position = p + Vector3.new(0, rr * 0.8, 0), Material = Enum.Material.Grass, Color = MOSS})
			end
			if depth > 0 and (i == 4 or i == 5) and r:NextNumber() < 0.5 * Q.rootDetail then -- side root, from the ground-hugging part
				root(ctx, ground, a + (r:NextNumber() < 0.5 and 0.8 or -0.8), len * 0.45, rr * 0.7, 0, depth - 1, 0)
			end
		end
		prevP, prevR = p, ri
	end
end

-- root arch: both feet in the ground, apex high enough to walk under; thick at the feet, thinner at the top
local function arch(ctx, center: Vector3, a: number, width: number, apex: number, rad: number)
	local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
	local prevP, prevR
	for i = 0, 10 do
		local t = i / 10
		local p = center + tangent * (t - 0.5) * width + Vector3.new(0, apex * math.sin(math.pi * t) - 1.2, 0)
		local ri = rad * (0.7 + 0.5 * (1 - math.sin(math.pi * t)))
		if prevP then
			local d, rr = (p - prevP).Magnitude, (prevR + ri) / 2
			make(ctx.parent, {Name = "Root", Shape = Enum.PartType.Cylinder, Size = Vector3.new(d + rr * 0.5, rr * 2, rr * 2),
				CFrame = CFrame.lookAt((prevP + p) / 2, p) * CFrame.Angles(0, math.pi / 2, 0), Material = Enum.Material.Wood, Color = ctx.rootBark})
		end
		prevP, prevR = p, ri
	end
	make(ctx.parent, {Name = "Moss", Shape = Enum.PartType.Ball, Size = Vector3.new(rad * 2.4, rad, rad * 2.4),
		Position = center + Vector3.new(0, apex - 0.5 + rad * 0.5, 0), Material = Enum.Material.Grass, Color = MOSS})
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

local function finish(m: Model, parent: Instance, pos: Vector3)
	m:SetAttribute("Root", pos)
	m:AddTag("SwayTree")
	m.Parent = parent
end

-- weeping willow standing in a spring pool (pool radius should be ~40 at scale 1.8): a flared trunk, roots that swoop
-- from the flare over the water to the bank (a few sink into the pool), root arches to walk under, rising arched
-- branches, and clusters of hanging blue strands.
function Trees.willow(parent: Instance, pos: Vector3, r: Random, scale: number?): Model
	local s = scale or 1
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = "Willow", Enum.ModelStreamingMode.Atomic
	local detail = Instance.new("Folder")
	detail.Name, detail.Parent = "Detail", m
	local bark = Color3.fromRGB(130, 135, 175)
	local ctx: any = {parent = detail, r = r, bark = bark, rootBark = bark:Lerp(Color3.fromRGB(40, 60, 70), 0.35),
		leaf = WILLOW_LEAF, leafMat = Enum.Material.Grass, leafAlpha = 0.1, leafSize = 16 * s}
	ctx.node = function(q: Vector3) -- some branch points get a cluster of 2-4 strands of varied length
		local base = q.Y - pos.Y - r:NextNumber(1, 5)
		if base < 10 * s or r:NextNumber() > Q.willowNodes then return end
		for _ = 1, r:NextInteger(2, 4) do
			local glint = r:NextNumber() < 0.2 -- only a few strands glow
			hang(ctx, q + Vector3.new(r:NextNumber(-1.5, 1.5), 0, r:NextNumber(-1.5, 1.5)) * s, base * r:NextNumber(0.45, 1),
				(glint and 0.45 or 0.55) * math.max(s, 0.7), glint and WILLOW_GLINT or WILLOW_STRAND[r:NextInteger(1, #WILLOW_STRAND)],
				glint and Enum.Material.Neon or Enum.Material.SmoothPlastic, glint and 0.35 or 0.25)
		end
	end

	local H, R0, ph = 36 * s, 7.5 * s, r:NextNumber(0, 6.28)
	local pts = trunk(ctx, pos, H, R0, ph)
	flare(ctx, pos, R0)
	for k = 1, 2 do -- side trunks leaning outward
		local a = ph + k * 2.1
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		trunk(ctx, pos + out * R0 * 0.8, H * 0.75, R0 * 0.55, ph + k, out * H * 0.2)
	end

	local nr = 9
	for k = 1, nr do
		local a = k / nr * 2 * math.pi + r:NextNumber(-0.2, 0.2)
		local start = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * R0 * 1.2
		if k % 3 == 0 then -- sinks into the spring pool
			root(ctx, start, a, 9 * s, R0 * 0.3, R0 * 0.8, 0, 4)
		else -- sweeps over the water to the bank, then hugs the ground
			root(ctx, start, a, r:NextNumber(0.8, 1.2) * 28 * s, R0 * 0.35, R0 * 0.8, Q.rootDetail >= 0.5 and 1 or 0, 0)
		end
	end
	for k = 1, math.floor(3 * Q.rootDetail + 0.5) do -- root arches on the far bank
		local a = k / 3 * 2 * math.pi + r:NextNumber(-0.4, 0.4)
		arch(ctx, pos + Vector3.new(math.cos(a), 0, math.sin(a)) * 52 * s / 1.8, a, 16, 9, 2.2)
	end

	local nb = 8
	for k = 1, nb do -- branches rise and arch outward first; the drooping comes from the strands
		local a = k / nb * 2 * math.pi + r:NextNumber(-0.3, 0.3)
		grow(ctx, pts[r:NextInteger(6, #pts)], Vector3.new(math.cos(a), 0.9, math.sin(a)), r:NextNumber(30, 42) * s, R0 * 0.55, 1, -0.05)
	end
	clump(ctx, pts[#pts] + Vector3.new(0, 4 * s, 0), 24 * s)

	local orb = make(detail, {Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.one * 3 * s, Position = pos + Vector3.new(0, H * 0.9, 0),
		Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 210, 255), Transparency = 0.3})
	glow(orb, Color3.fromRGB(120, 185, 255), 60, 2.5)
	local petals = make(detail, {Name = "Petals", Size = Vector3.new(90 * s, 1, 90 * s), Position = pos + Vector3.new(0, 36 * s, 0),
		Transparency = 1, CanQuery = false})
	drift(petals, Color3.fromRGB(170, 225, 255), 25, 1.5)
	local disc = make(detail, {Name = "Glow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 90 * s, 90 * s), -- soft blue pool of light on the ground
		CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Neon,
		Color = Color3.fromRGB(80, 150, 255), Transparency = 0.88, CastShadow = false, CanQuery = false})
	glow(disc, Color3.fromRGB(110, 170, 255), 55, 1.4)
	addLod(m, pos, H, R0, bark, WILLOW_LEAF[1], Enum.Material.Grass, 0.1, 85 * s, H + 14 * s)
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

local function fern(parent: Instance, at: Vector3, r: Random)
	local sc, yaw = r:NextNumber(0.8, 1.4), r:NextNumber(0, 6.28)
	local col = Color3.fromRGB(42 + r:NextInteger(0, 20), 120 + r:NextInteger(0, 25), 105)
	for k = 0, 4 do -- five arching fronds
		make(parent, {Name = "Frond", Size = Vector3.new(0.5 * sc, 0.1, 3.4 * sc),
			CFrame = CFrame.new(at) * CFrame.Angles(0, yaw + k * 1.2566, 0) * CFrame.new(0, 0.9 * sc, -1.3 * sc) * CFrame.Angles(math.rad(25), 0, 0),
			Material = Enum.Material.Grass, Color = col, CastShadow = false})
	end
end

local function clover(parent: Instance, at: Vector3, r: Random)
	for _ = 1, 4 do
		local c = at + Vector3.new(r:NextNumber(-3, 3), 0, r:NextNumber(-3, 3))
		local col = Color3.fromRGB(50 + r:NextInteger(0, 20), 140 + r:NextInteger(0, 25), 100)
		for k = 0, 2 do -- three-leaf clover
			local a = k * 2.094
			make(parent, {Name = "Clover", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 0.18, 1.1),
				Position = c + Vector3.new(math.cos(a) * 0.6, 0.35, math.sin(a) * 0.6), Material = Enum.Material.Grass, Color = col, CastShadow = false})
		end
	end
end

local function shrooms(parent: Instance, at: Vector3, r: Random)
	for _ = 1, 3 do
		local p, h = at + Vector3.new(r:NextNumber(-2, 2), 0, r:NextNumber(-2, 2)), r:NextNumber(0.9, 2.2)
		make(parent, {Name = "Stem", Size = Vector3.new(0.35, h, 0.35), Position = p + Vector3.new(0, h / 2, 0), Color = Color3.fromRGB(235, 235, 248)})
		make(parent, {Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(h * 1.2, h * 0.6, h * 1.2), Position = p + Vector3.new(0, h, 0),
			Material = Enum.Material.Neon, Color = CAPS[r:NextInteger(1, #CAPS)], CastShadow = false})
	end
end

-- ferns, clover patches and glowing mushroom clusters on the ground between `radius * 0.5` and `radius` of pos.
-- amount scales how many (Quality.undergrowth)
function Trees.undergrowth(parent: Instance, r: Random, pos: Vector3, radius: number, amount: number)
	local f = Instance.new("Folder")
	f.Name = "Undergrowth"
	local function spot(): Vector3
		local a, d = r:NextNumber(0, 6.28), r:NextNumber(0.5, 1) * radius
		return Vector3.new(pos.X + math.cos(a) * d, 0.1, pos.Z + math.sin(a) * d)
	end
	for _ = 1, math.ceil(3 * amount) do fern(f, spot(), r) end
	for _ = 1, math.ceil(2 * amount) do clover(f, spot(), r) end
	for _ = 1, math.ceil(1 * amount) do shrooms(f, spot(), r) end
	f.Parent = parent
end

return Trees
