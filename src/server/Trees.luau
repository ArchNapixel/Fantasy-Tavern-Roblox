-- The great willow, a fairy ring and ground cover, built from parts. No foliage is ever a sphere:
-- the crown is domes of flat ribbons, the drape is hanging ribbon strands, ground leaves are flat cards.
-- The willow Model is tagged "SwayTree" with a Root attribute; the client (Foliage.client.luau) swings its
-- "Strand" parts (and the "StrandBit" parts parented under them) and rains leaves from its "Leaf" ribbons.
local Q = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Quality"))
local Trees = {}

local BARK = Color3.fromRGB(92, 68, 50) -- dark bronze, like the reference
local WILLOW_TOP = Color3.fromRGB(165, 232, 255)
local WILLOW_RIM = Color3.fromRGB(70, 150, 225)
local WILLOW_CURTAIN = {Color3.fromRGB(80, 165, 235), Color3.fromRGB(100, 190, 245), Color3.fromRGB(70, 140, 220)}
local WILLOW_TIP = Color3.fromRGB(215, 245, 255)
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

-- flat strip from a to b with its broad face turned toward `normal`
local function ribbon(parent: Instance, a: Vector3, b: Vector3, width: number, color: Color3, mat: Enum.Material, alpha: number, normal: Vector3, name: string): Part
	return make(parent, {Name = name, Size = Vector3.new(width, 0.25, (b - a).Magnitude + 0.4),
		CFrame = CFrame.lookAt((a + b) / 2, b, normal), Material = mat, Color = color, Transparency = alpha, CastShadow = false})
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

-- crooked branch: chain of limbs that wanders a little and forks off thin side twigs
local function grow(ctx, p: Vector3, dir: Vector3, len: number, rad: number, depth: number)
	local r = ctx.r
	local count = math.max(2, math.floor(len / (4 + rad * 1.5)))
	local step = len / count
	for i = 1, count do
		dir = (dir + rv(r) * 0.22).Unit
		local q = p + dir * step
		local ri = rad * (1 - 0.6 * i / count)
		limb(ctx, p, q, ri)
		if depth > 0 and i < count and r:NextNumber() < Q.forkChance then
			grow(ctx, q, (dir * 0.6 + rv(r) + Vector3.new(0, 0.2, 0)).Unit, len * r:NextNumber(0.35, 0.55), ri * 0.6, depth - 1)
		end
		p = q
	end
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

-- one root: 8 short overlapping cylinders. It starts high on the flare, swoops down, hugs the ground half-buried
-- and dives under, thinning to a fine tip. `dive` pushes it down faster (roots that sink into the pool).
-- Moss sits on top; thin glowing veins run along the first segments.
local function root(ctx, base: Vector3, a: number, len: number, rad: number, h0: number, dive: number)
	local r = ctx.r
	local n, ph = 8, r:NextNumber(0, 6.28)
	local fwd = Vector3.new(math.cos(a), 0, math.sin(a))
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	local prevP, prevR
	for i = 0, n do
		local t = i / n
		local ri = math.max(0.3, rad * (1 - 0.85 * t))
		local y = h0 * (1 - t) ^ 3 + ri * 0.3 - 3 * math.max(0, t - 0.7) - dive * t ^ 1.5
		local p = base + fwd * (len * t) + side * math.sin(t * 3 + ph) * len * 0.1 * t + Vector3.new(0, y, 0)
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
		end
		prevP, prevR = p, ri
	end
end

-- one crown lobe: a dome of flat ribbons radiating from its top (bright cap fading to a deeper rim),
-- then a curtain of hanging ribbon strands from its rim. Each strand = body ("Strand") + an outward bend at the
-- top and a glowing near-white tip, both parented under the body so the client swings all three together.
local function lobe(ctx, C: Vector3, R: number, groundY: number)
	local r = ctx.r
	local n = Q.lobeRibbons
	local top = C + Vector3.new(0, R * 0.55, 0)
	local w = 2 * math.pi * R / n * 1.25
	for k = 1, n do
		local phi = k / n * 2 * math.pi + r:NextNumber(-0.15, 0.15)
		local out = Vector3.new(math.cos(phi), 0, math.sin(phi))
		local mid = C + out * R * 0.75 + Vector3.new(0, R * 0.35, 0)
		local rim = C + out * R * r:NextNumber(0.95, 1.1) - Vector3.new(0, R * 0.05, 0)
		local glint = k % 3 == 0
		ribbon(ctx.parent, top, mid, w * 0.7, WILLOW_TOP, glint and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			glint and 0.45 or 0.1, (mid - C).Unit, "Leaf")
		ribbon(ctx.parent, mid, rim, w, WILLOW_TOP:Lerp(WILLOW_RIM, 0.6), Enum.Material.SmoothPlastic, 0.12, (rim - C).Unit, "Leaf")
	end

	for j = 1, Q.lobeStrands do
		local th = j / Q.lobeStrands * 2 * math.pi + r:NextNumber(-0.12, 0.12)
		local out = Vector3.new(math.cos(th), 0, math.sin(th))
		local e = C + out * R * r:NextNumber(0.85, 1.05) - Vector3.new(0, R * 0.05, 0)
		local bend = e + out * R * 0.15 - Vector3.new(0, R * 0.25, 0)
		local len = math.max(4, (bend.Y - groundY) * r:NextNumber(0.35, 0.95)) -- staggered: jagged fringe
		local frame = CFrame.lookAt(bend, bend + out) * CFrame.Angles(0, r:NextNumber(-0.6, 0.6), 0) -- random yaw: never all edge-on
		local col = WILLOW_CURTAIN[r:NextInteger(1, #WILLOW_CURTAIN)]
		local body = make(ctx.parent, {Name = "Strand", Size = Vector3.new(0.8, len, 0.12), CFrame = frame * CFrame.new(0, -len / 2, 0),
			Material = Enum.Material.SmoothPlastic, Color = col, Transparency = 0.2, CastShadow = false, CanQuery = false})
		local bit = ribbon(body, e, bend, 0.8, col, Enum.Material.SmoothPlastic, 0.2, out, "StrandBit")
		bit.CanQuery = false
		local tl = r:NextNumber(1.5, 3)
		make(body, {Name = "StrandBit", Size = Vector3.new(0.6, tl, 0.12), CFrame = frame * CFrame.new(0, -len - tl / 2, 0),
			Material = Enum.Material.Neon, Color = WILLOW_TIP, Transparency = 0.25, CastShadow = false, CanQuery = false})
	end
end

local function finish(m: Model, parent: Instance, pos: Vector3)
	m:SetAttribute("Root", pos)
	m:AddTag("SwayTree")
	m.Parent = parent
end

-- the great weeping willow (reference: glowing cyan willow on a golden island at night).
-- A dark bronze flared trunk on a mound (top at pos.Y + 2), roots spilling into the water, many thin crooked
-- branches reaching up to 15 ribbon lobes in 3 tiers, each lobe with its own curtain, and a warm golden core light.
function Trees.willow(parent: Instance, pos: Vector3, r: Random, scale: number?): Model
	local s = scale or 1
	local u = s / 1.8 -- lobe layout was designed at scale 1.8
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = "Willow", Enum.ModelStreamingMode.Atomic
	local detail = Instance.new("Folder")
	detail.Name, detail.Parent = "Detail", m
	local ctx: any = {parent = detail, r = r, bark = BARK, rootBark = BARK:Lerp(Color3.fromRGB(30, 40, 40), 0.3)}

	local H, R0, ph = 36 * s, 7.5 * s, r:NextNumber(0, 6.28)
	local pts = trunk(ctx, pos, H, R0, ph)
	flare(ctx, pos, R0)
	for k = 1, 2 do -- side trunks leaning outward
		local a = ph + k * 2.1
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		trunk(ctx, pos + out * R0 * 0.8, H * 0.75, R0 * 0.55, ph + k, out * H * 0.2)
	end

	for k = 1, 9 do
		local a = k / 9 * 2 * math.pi + r:NextNumber(-0.2, 0.2)
		local start = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * R0 * 1.2 + Vector3.new(0, 2, 0) -- +2: mound top
		if k % 3 == 0 then
			root(ctx, start, a, 9 * s, R0 * 0.3, R0 * 0.8, 4) -- sinks into the pool
		else
			root(ctx, start, a, r:NextNumber(0.8, 1.2) * 14 * s, R0 * 0.35, R0 * 0.8, 0) -- spills over the mound
		end
	end

	local tiers = { -- {count, ring radius, height, lobe radius}; lower tiers wider so their curtains cascade in front
		{3, 12, 92, 20}, {5, 30, 80, 20}, {7, 46, 64, 18},
	}
	for ti, tier in tiers do
		for k = 1, tier[1] do
			local a = k / tier[1] * 2 * math.pi + ti * 0.7 + r:NextNumber(-0.2, 0.2)
			local R = tier[4] * u * r:NextNumber(0.9, 1.1)
			local C = pos + Vector3.new(math.cos(a) * tier[2] * u, tier[3] * u * r:NextNumber(0.95, 1.05), math.sin(a) * tier[2] * u)
			local from = pts[r:NextInteger(4, #pts)]
			local to = C - Vector3.new(0, R * 0.2, 0)
			grow(ctx, from, ((to - from).Unit + Vector3.new(0, 0.15, 0)).Unit, (to - from).Magnitude, R0 * 0.22, 1)
			lobe(ctx, C, R, pos.Y)
		end
	end

	local core = make(detail, {Name = "Core", Size = Vector3.one, Position = pos + Vector3.new(0, H * 0.85, 0), Transparency = 1, CanQuery = false})
	glow(core, Color3.fromRGB(255, 200, 120), 60, 3) -- warm golden heart behind the trunk, against the cool crown
	local petals = make(detail, {Name = "Petals", Size = Vector3.new(90 * s, 1, 90 * s), Position = pos + Vector3.new(0, 36 * s, 0),
		Transparency = 1, CanQuery = false})
	drift(petals, Color3.fromRGB(170, 225, 255), 25, 1.5)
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

-- fern: five flat arching fronds (also used as the vale's bushes)
function Trees.fern(parent: Instance, at: Vector3, r: Random)
	local sc, yaw = r:NextNumber(0.8, 1.4), r:NextNumber(0, 6.28)
	local col = Color3.fromRGB(42 + r:NextInteger(0, 20), 120 + r:NextInteger(0, 25), 105)
	for k = 0, 4 do
		make(parent, {Name = "Frond", Size = Vector3.new(0.5 * sc, 0.1, 3.4 * sc),
			CFrame = CFrame.new(at) * CFrame.Angles(0, yaw + k * 1.2566, 0) * CFrame.new(0, 0.9 * sc, -1.3 * sc) * CFrame.Angles(math.rad(25), 0, 0),
			Material = Enum.Material.Grass, Color = col, CastShadow = false})
	end
end

local function clover(parent: Instance, at: Vector3, r: Random)
	for _ = 1, 4 do
		local c = at + Vector3.new(r:NextNumber(-3, 3), 0, r:NextNumber(-3, 3))
		local col = Color3.fromRGB(50 + r:NextInteger(0, 20), 140 + r:NextInteger(0, 25), 100)
		for k = 0, 2 do -- three flat leaf cards
			local a = k * 2.094
			make(parent, {Name = "Clover", Size = Vector3.new(0.6, 0.12, 0.9),
				CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 0.5, 0.35, math.sin(a) * 0.5)) * CFrame.Angles(0, math.pi / 2 - a, 0),
				Material = Enum.Material.Grass, Color = col, CastShadow = false})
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
function Trees.undergrowth(parent: Instance, r: Random, pos: Vector3, radius: number, amount: number, avoid: ((Vector3) -> boolean)?)
	local f = Instance.new("Folder")
	f.Name = "Undergrowth"
	local function spot(): Vector3
		local p
		for _ = 1, 6 do -- retry a few times when the spot is unwanted (e.g. on a path)
			local a, d = r:NextNumber(0, 6.28), r:NextNumber(0.5, 1) * radius
			p = Vector3.new(pos.X + math.cos(a) * d, 0.1, pos.Z + math.sin(a) * d)
			if not avoid or not avoid(p) then break end
		end
		return p
	end
	for _ = 1, math.ceil(3 * amount) do Trees.fern(f, spot(), r) end
	for _ = 1, math.ceil(2 * amount) do clover(f, spot(), r) end
	for _ = 1, math.ceil(1 * amount) do shrooms(f, spot(), r) end
	f.Parent = parent
end

return Trees
