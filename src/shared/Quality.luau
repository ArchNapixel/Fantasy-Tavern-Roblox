-- One place to trade looks for frame rate. Lower numbers = faster. Read by the server (building) and client (animation).
return {
	-- world size (server, at startup)
	lobeRibbons = 12,    -- ribbons forming each of the willow's 15 crown domes
	lobeStrands = 14,    -- hanging strands per crown dome (3 parts each)
	forkChance = 0.6,    -- how many thin twigs fork off the willow's branches (0-1)
	rootDetail = 1,      -- willow roots: 1 = glowing veins, 0 = plain roots
	reeds = 44,          -- golden reed tufts on the island and pool shore (5 parts each)
	reflections = 40,    -- glowing streaks on the pool faking the curtain's reflection
	crystals = 15,       -- scattered crystal clusters (each has a light)
	lampLightEvery = 2,  -- every Nth lamp pair has a real light
	motes = 120,         -- drifting light specks over the whole vale
	fireflies = 10,      -- particles/second for the firefly area around the willow
	pathFireflies = 14,  -- particles/second for each firefly area along the paths
	nightBrightness = 0.6, -- 0 = darkest night, 1 = brightest moonlit ground (mountains, castle, isles)
	undergrowth = 1,     -- ferns/clover/mushrooms around the willow (0 = none, 2 = double)
	mossPatches = 60,    -- leafy moss patches painted into the ground

	-- animation (client)
	swayHz = 20,         -- animation updates per second
	swayTrees = 3,       -- at most this many trees animate at once
	swayRange = 70,      -- studs from camera
	willowRange = 110,   -- the great willow is huge, so it animates from further
	fallingLeaves = 10,  -- falling leaf pool size
}
