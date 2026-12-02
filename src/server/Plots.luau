-- Five 80x80 tavern plots along Tavern Row (the road at x = -160): three on the west side, two on the east.
-- Each has a flat golden floor, a low stone wall with a 10-stud gate facing the road, glowing corner pillars,
-- foundation stones marking the build area, and a gate nameplate + lantern that show the owner.
-- A glowing home pad by the willow spawn teleports owners to their gate. Players beyond five are visitors (no plot).
local Players = game:GetService("Players")
local Plots = {}

local SIZE, H = 80, 40
local ROW_X = -160
local CENTRES = {{-215, -25}, {-215, -120}, {-215, -215}, {-105, -120}, {-105, -215}} -- {x, z}
local PAD = Vector3.new(-16, 0, 70) -- home pad, beside the willow spawn

local STONE, DARK, MARBLE = Color3.fromRGB(165, 160, 175), Color3.fromRGB(85, 82, 100), Color3.fromRGB(230, 226, 236)
local GOLD, ARCANE, WOOD = Color3.fromRGB(230, 185, 85), Color3.fromRGB(110, 205, 255), Color3.fromRGB(110, 78, 50)

type Entry = {marker: Part, labels: {TextLabel}, lantern: Part, glow: PointLight, gate: Vector3, center: Vector3}
local entries: {Entry} = {}
local owned: {[number]: number} = {} -- UserId -> plot index

-- true if (x, z) is inside a plot (or the home pad) grown by `pad` studs; used to keep scatter objects out
function Plots.contains(x: number, z: number, pad: number): boolean
	for _, c in CENTRES do
		if math.abs(x - c[1]) < H + pad and math.abs(z - c[2]) < H + pad then return true end
	end
	return (x - PAD.X) ^ 2 + (z - PAD.Z) ^ 2 < (8 + pad) ^ 2
end

local function block(parent: Instance, props: {[string]: any}): Part
	local p = Instance.new("Part")
	p.Anchored, p.TopSurface, p.BottomSurface = true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end

local function label(parent: Instance, face: Enum.NormalId, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.Parent = face, parent
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.TextScaled, l.Text, l.TextColor3, l.Font =
		UDim2.fromScale(1, 1), 1, true, text, color, Enum.Font.Fondamento
	l.Parent = gui
	return l
end

local function show(i: number, name: string?)
	local e = entries[i]
	for _, l in e.labels do l.Text = name and (name .. "'s Tavern") or "Unclaimed Land" end
	e.lantern.Color = name and GOLD or Color3.fromRGB(70, 72, 95)
	e.lantern.Material = name and Enum.Material.Neon or Enum.Material.SmoothPlastic
	e.glow.Enabled = name ~= nil
end

local function buildPlot(folder: Instance, i: number)
	local c = CENTRES[i]
	local center = Vector3.new(c[1], 0, c[2])
	local front = c[1] < ROW_X and Vector3.xAxis or -Vector3.xAxis
	local cf = CFrame.lookAt(center, center + front) -- local -Z faces the road, so the gate is at z = -H
	workspace.Terrain:FillBlock(CFrame.new(c[1], -2, c[2]), Vector3.new(SIZE, 4, SIZE), Enum.Material.Ground)

	local function put(props: {[string]: any}, pos: Vector3, rot: CFrame?): Part
		props.CFrame = cf * CFrame.new(pos) * (rot or CFrame.identity)
		return block(folder, props)
	end

	-- wall: back, both sides, and the front in two halves around the gate
	local function wall(size: Vector3, pos: Vector3)
		put({Name = "PlotWall", Size = size, Material = Enum.Material.Cobblestone, Color = STONE}, pos)
	end
	wall(Vector3.new(SIZE, 3, 2), Vector3.new(0, 1.5, H))
	for _, sx in {-H, H} do wall(Vector3.new(2, 3, SIZE), Vector3.new(sx, 1.5, 0)) end
	for _, sx in {-22.5, 22.5} do wall(Vector3.new(35, 3, 2), Vector3.new(sx, 1.5, -H)) end

	-- corner pillars with orbs (only the two road-side ones carry a real light) and foundation stones
	for _, sx in {-H, H} do
		for _, sz in {-H, H} do
			put({Name = "PlotPillar", Size = Vector3.new(4, 7, 4), Material = Enum.Material.Cobblestone, Color = STONE}, Vector3.new(sx, 3.5, sz))
			put({Name = "PlotPillarCap", Size = Vector3.new(5, 0.6, 5), Material = Enum.Material.Slate, Color = DARK}, Vector3.new(sx, 7.3, sz))
			local orb = put({Name = "PlotOrb", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.8, Material = Enum.Material.Neon,
				Color = ARCANE, CanCollide = false, CastShadow = false}, Vector3.new(sx, 8.7, sz))
			if sz == -H then
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness, l.Parent = ARCANE, 30, 1.5, orb
			end
			local fx, fz = sx > 0 and H - 6 or 6 - H, sz > 0 and H - 6 or 6 - H -- stones inside the corner, off the wall
			put({Name = "Foundation", Size = Vector3.new(6, 0.4, 6), Material = Enum.Material.Marble, Color = MARBLE, CanCollide = false}, Vector3.new(fx, 0.2, fz))
			put({Name = "FoundationRune", Size = Vector3.new(3, 0.1, 3), Material = Enum.Material.Neon, Color = ARCANE, CanCollide = false, CastShadow = false},
				Vector3.new(fx, 0.45, fz))
		end
	end

	-- gate: marble posts, lintel, hanging nameplate, lantern that lights up when claimed
	for _, sx in {-6.5, 6.5} do
		put({Name = "GatePost", Size = Vector3.new(3, 9, 3), Material = Enum.Material.Marble, Color = MARBLE}, Vector3.new(sx, 4.5, -H))
		put({Name = "GatePostCap", Size = Vector3.new(3.8, 0.6, 3.8), Material = Enum.Material.Metal, Color = GOLD}, Vector3.new(sx, 9.3, -H))
	end
	put({Name = "GateLintel", Size = Vector3.new(16, 1.5, 3), Material = Enum.Material.Marble, Color = MARBLE}, Vector3.new(0, 10.4, -H))
	local sign = put({Name = "Nameplate", Size = Vector3.new(9, 2.4, 0.4), Material = Enum.Material.WoodPlanks, Color = WOOD, CanCollide = false},
		Vector3.new(0, 8.4, -H))
	local labels = {label(sign, Enum.NormalId.Front, "", GOLD), label(sign, Enum.NormalId.Back, "", GOLD)}
	local lantern = put({Name = "GateLantern", Size = Vector3.new(1.4, 2, 1.4), CanCollide = false, CastShadow = false}, Vector3.new(-4.6, 5.5, -H))
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = GOLD, 28, 2, lantern

	local marker = block(folder, {Name = "Plot" .. i, Size = Vector3.new(SIZE, 1, SIZE), Position = Vector3.new(c[1], 0, c[2]),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false})
	marker:SetAttribute("OwnerId", 0)

	entries[i] = {marker = marker, labels = labels, lantern = lantern, glow = glow, center = center, gate = center + front * (H + 8)}
	show(i, nil)
end

-- glowing pad by the willow: owners step on it to return to their plot's gate
local function buildPad(folder: Instance)
	local spin = CFrame.new(PAD + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	block(folder, {Name = "HomePadBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 10, 10), CFrame = spin,
		Material = Enum.Material.Marble, Color = MARBLE, CanTouch = false})
	local glowPad = block(folder, {Name = "HomePad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 7, 7),
		CFrame = spin + Vector3.new(0, 0.3, 0), Material = Enum.Material.Neon, Color = ARCANE, Transparency = 0.2, CastShadow = false})
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = ARCANE, 20, 1.5, glowPad
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset, gui.MaxDistance, gui.Adornee, gui.Parent = UDim2.fromOffset(220, 50), Vector3.new(0, 5, 0), 90, glowPad, glowPad
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.TextScaled, l.Text, l.TextColor3, l.Font =
		UDim2.fromScale(1, 1), 1, true, "Home - return to your tavern", ARCANE, Enum.Font.Fondamento
	l.Parent = gui

	local last: {[Player]: number} = {}
	glowPad.Touched:Connect(function(hit: BasePart)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		local i = plr and owned[plr.UserId]
		if not plr or not i or os.clock() - (last[plr] or 0) < 3 then return end
		last[plr] = os.clock()
		local e = entries[i]
		hit.Parent:PivotTo(CFrame.lookAt(e.gate + Vector3.new(0, 3, 0), e.center + Vector3.new(0, 3, 0)))
	end)
	Players.PlayerRemoving:Connect(function(plr) last[plr] = nil end)
end

function Plots.build(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	for i = 1, #CENTRES do buildPlot(folder, i) end
	buildPad(folder)
	folder.Parent = parent
end

-- give the player the first free plot; returns its index, or nil when all five are taken (they stay a visitor)
function Plots.assign(player: Player): number?
	for i, e in entries do
		if e.marker:GetAttribute("OwnerId") == 0 then
			e.marker:SetAttribute("OwnerId", player.UserId)
			owned[player.UserId] = i
			show(i, player.DisplayName)
			return i
		end
	end
	return nil
end

function Plots.release(player: Player)
	local i = owned[player.UserId]
	if not i then return end
	owned[player.UserId] = nil
	entries[i].marker:SetAttribute("OwnerId", 0)
	show(i, nil)
end

return Plots
