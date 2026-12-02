-- Winding mossy paths: painted into the terrain (earthy centre, cobble patches, mossy shoulders), then decorated
-- with stepping stones, mushroom lanterns, rune stones, roadside undergrowth, fireflies, signposts and arches.
-- Routes: MAIN runs west arch -> willow shore -> bridge -> east arch; NORTH branches off to the citadel gate.
local Q = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Quality"))
local Trees = require(script.Parent.Trees)
local Paths = {}

local MAIN = {{-292, 8}, {-250, 34}, {-200, 64}, {-145, 88}, {-90, 100}, {-45, 90}, {0, 84}, {45, 92}, {84, 110}, {133, 110},
	{165, 106}, {205, 85}, {250, 52}, {292, 8}}
local NORTH = {{205, 85}, {215, 40}, {185, -10}, {150, -60}, {125, -110}, {90, -165}, {50, -210}, {0, -244}}
local ROW = {{-168, 77}, {-160, 40}, {-160, -30}, {-160, -120}, {-160, -215}, {-160, -242}} -- Tavern Row, lined by the 5 plots
local GATE = Vector3.new(0, 0, -244) -- citadel plaza

local ARCANE, VIOLET = Color3.fromRGB(110, 205, 255), Color3.fromRGB(185, 120, 255)
local MOSS = Color3.fromRGB(78, 130, 98)

local curves: {{Vector3}} = {}

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ^ 3)
end

-- smooth centreline through the control points, ~step studs apart, with a gentle sideways wander that fades out
-- near the bridge (it must meet the deck straight) and at both ends
local function sample(points: {{number}}, step: number, phase: number, bridge: Vector3): {Vector3}
	local V: {Vector3} = {}
	for _, p in points do table.insert(V, Vector3.new(p[1], 0, p[2])) end
	local line: {Vector3} = {}
	for i = 1, #V - 1 do
		local p0, p1, p2, p3 = V[math.max(i - 1, 1)], V[i], V[i + 1], V[math.min(i + 2, #V)]
		local n = math.max(1, math.ceil((p2 - p1).Magnitude / step))
		for k = 0, n - 1 do table.insert(line, catmull(p0, p1, p2, p3, k / n)) end
	end
	table.insert(line, V[#V])
	local len = {0}
	for i = 2, #line do len[i] = len[i - 1] + (line[i] - line[i - 1]).Magnitude end
	local total = len[#line]
	local out: {Vector3} = {}
	for i, p in line do
		local tan = line[math.min(i + 1, #line)] - line[math.max(i - 1, 1)]
		local normal = Vector3.new(-tan.Z, 0, tan.X).Unit
		local fade = math.min(1, math.max(0, (p - bridge).Magnitude / 30 - 1), math.min(len[i], total - len[i]) / 30)
		out[i] = p + normal * math.sin(len[i] / 55 + phase) * 5 * fade
	end
	return out
end

-- distance from (x, z) to the nearest path centreline point (math.huge before paint)
function Paths.distance(x: number, z: number): number
	local best = math.huge
	for _, c in curves do
		for _, p in c do
			local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
			if d < best then best = d end
		end
	end
	return math.sqrt(best)
end

-- paint all paths into the terrain. Call before the river/ponds carve through it.
function Paths.paint(bridge: Vector3)
	curves = {sample(MAIN, 4, 0, bridge), sample(NORTH, 4, 2, bridge), sample(ROW, 4, 4, bridge)}
	local t = workspace.Terrain
	t:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(80, 74, 96))
	local r = Random.new(5)
	local function fill(x: number, z: number, rad: number, mat: Enum.Material)
		t:FillCylinder(CFrame.new(x, -2, z), 4, rad, mat)
	end
	-- separate passes so wide moss shoulders never overwrite the earthy centre
	for _, c in curves do for _, p in c do fill(p.X, p.Z, 8, Enum.Material.LeafyGrass) end end
	for _, c in curves do for _, p in c do fill(p.X, p.Z, 4.8, Enum.Material.Mud) end end
	for _, c in curves do
		for i = 1, #c, 3 do fill(c[i].X + r:NextNumber(-2.5, 2.5), c[i].Z + r:NextNumber(-2.5, 2.5), 2.2, Enum.Material.Cobblestone) end
	end
	fill(GATE.X, GATE.Z, 11, Enum.Material.Cobblestone)
end

local function block(parent: Instance, props: {[string]: any}): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end

-- flat stepping stone on the path, half the time with a flat moss pad on top
local function stone(parent: Instance, at: Vector3, r: Random)
	local w, d = r:NextNumber(1.4, 2.6), r:NextNumber(1, 2)
	local cf = CFrame.new(at.X, 0.15, at.Z) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0)
	block(parent, {Name = "Stepstone", Size = Vector3.new(w, 0.3, d), CFrame = cf, Material = Enum.Material.Slate, Color = Color3.fromRGB(95, 100, 130)})
	if r:NextNumber() < 0.5 then
		block(parent, {Name = "MossPad", Size = Vector3.new(w * 0.8, 0.12, d * 0.8), CFrame = cf * CFrame.new(0, 0.2, 0),
			Material = Enum.Material.Grass, Color = MOSS})
	end
end

-- knee-high standing stone facing the path, with a glowing rune
local function runeStone(parent: Instance, base: Vector3, facing: Vector3, col: Color3)
	local cf = CFrame.lookAt(Vector3.new(base.X, 0, base.Z), Vector3.new(base.X, 0, base.Z) + facing)
	block(parent, {Name = "RuneStone", Size = Vector3.new(1.8, 3.4, 0.9), CFrame = cf * CFrame.new(0, 1.7, 0),
		Material = Enum.Material.Slate, Color = Color3.fromRGB(75, 82, 112), CanCollide = true, CastShadow = true})
	block(parent, {Name = "Rune", Size = Vector3.new(0.22, 1.6, 0.1), CFrame = cf * CFrame.new(0, 2, -0.46), Material = Enum.Material.Neon, Color = col})
	block(parent, {Name = "Rune", Size = Vector3.new(0.22, 0.8, 0.1), CFrame = cf * CFrame.new(0.3, 2.5, -0.46) * CFrame.Angles(0, 0, 0.7),
		Material = Enum.Material.Neon, Color = col})
end

-- wooden signpost: one plank per sign, each pointing toward its target and readable from both sides
local function signpost(parent: Instance, base: Vector3, signs: {{any}})
	block(parent, {Name = "SignPost", Size = Vector3.new(0.8, 8, 0.8), Position = Vector3.new(base.X, 4, base.Z), Material = Enum.Material.Wood,
		Color = Color3.fromRGB(110, 78, 50), CanCollide = true})
	for i, s in signs do
		local d = (s[2] :: Vector3) - base
		local plank = block(parent, {Name = "Sign", Size = Vector3.new(6.4, 1.5, 0.3),
			CFrame = CFrame.new(base.X, 7.2 - (i - 1) * 1.9, base.Z) * CFrame.Angles(0, math.atan2(-d.Z, d.X), 0) * CFrame.new(3.4, 0, 0),
			Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(120, 88, 58)})
		for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.Parent = face, plank
			local lbl = Instance.new("TextLabel")
			lbl.Size, lbl.BackgroundTransparency, lbl.TextScaled = UDim2.fromScale(1, 1), 1, true
			lbl.Text, lbl.TextColor3, lbl.Font = s[1] .. " >>", Color3.fromRGB(255, 225, 150), Enum.Font.Fondamento
			lbl.Parent = gui
		end
	end
end

-- point on curve c nearest (x, z), pushed `side * 9` studs sideways
local function beside(c: {Vector3}, x: number, z: number, side: number): Vector3
	local bi, best = 1, math.huge
	for i, p in c do
		local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
		if d < best then bi, best = i, d end
	end
	local tan = c[math.min(bi + 1, #c)] - c[math.max(bi - 1, 1)]
	return c[bi] + Vector3.new(-tan.Z, 0, tan.X).Unit * side * 9
end

-- env = {lamp, fireflies, arch, bridge}, supplied by Map (they live there)
function Paths.decorate(parent: Instance, r: Random, env: any)
	local lampN, runeN = 0, 0
	for _, c in curves do
		local s, nextStone, nextLamp, nextRune, nextGrow, nextFly = 0, 0, 15, 40, 30, 60
		for i, p in c do
			if i > 1 then s += (p - c[i - 1]).Magnitude end
			local tan = c[math.min(i + 1, #c)] - c[math.max(i - 1, 1)]
			local normal = Vector3.new(-tan.Z, 0, tan.X).Unit
			local nearBridge = (p - env.bridge).Magnitude < 24
			if s >= nextStone then
				nextStone = s + 11
				stone(parent, p + normal * r:NextNumber(-3.2, 3.2), r)
			end
			if s >= nextLamp and not nearBridge then
				nextLamp = s + 30
				lampN += 1
				local side = lampN % 2 == 0 and 1 or -1
				local at = p + normal * side * 7.5
				env.lamp(parent, at.X, at.Z, lampN % 2 == 0 and ARCANE or VIOLET, lampN % Q.lampLightEvery == 0)
			end
			if s >= nextRune and not nearBridge then
				nextRune = s + 52
				runeN += 1
				local side = runeN % 2 == 0 and 1 or -1
				runeStone(parent, p + normal * side * 9, -normal * side, runeN % 2 == 0 and VIOLET or ARCANE)
			end
			if s >= nextGrow and not nearBridge then
				nextGrow = s + 60
				Trees.undergrowth(parent, r, p, 13, Q.undergrowth, env.avoid)
			end
			if s >= nextFly then
				nextFly = s + 90
				env.fireflies(parent, p + Vector3.new(0, 6, 0), Vector3.new(60, 12, 60), Q.pathFireflies)
			end
		end
	end

	local m = curves[1]
	env.arch(parent, CFrame.lookAt(m[1], m[1] + (m[2] - m[1]))) -- west arch, facing along the path
	env.arch(parent, CFrame.lookAt(m[#m], m[#m] + (m[#m] - m[#m - 1]))) -- east arch
	env.lamp(parent, GATE.X - 12, GATE.Z + 6, ARCANE, true)
	env.lamp(parent, GATE.X + 12, GATE.Z + 6, VIOLET, true)

	local WEST, EAST = Vector3.new(-292, 0, 8), Vector3.new(292, 0, 8)
	signpost(parent, beside(m, 0, 90, 1), {{"Willow Spring", Vector3.zero}, {"West Arch", WEST}, {"East Arch", EAST}})
	signpost(parent, beside(m, -168, 77, 1), {{"Tavern Row", Vector3.new(-160, 0, -240)}, {"Willow Spring", Vector3.zero}, {"West Arch", WEST}})
	signpost(parent, beside(m, 205, 85, 1), {{"Citadel", GATE}, {"East Arch", EAST}, {"Bridge", env.bridge}})
	signpost(parent, GATE + Vector3.new(14, 0, 12), {{"Willow Spring", Vector3.zero}, {"Bridge", env.bridge}})
end

return Paths
