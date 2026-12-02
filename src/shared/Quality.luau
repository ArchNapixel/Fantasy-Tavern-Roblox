-- One place to trade looks for frame rate. Lower numbers = faster. Read by the server (building) and client (animation).
return {
	-- world size (server, at startup)
	trees = 20,          -- big forest trees, placed in a few groves
	clumpBlobs = 2,      -- leaf blobs per branch tip
	forkChance = 0.6,    -- how bushy branches are (0-1)
	willowStrands = 1.3, -- average hanging strands per willow branch node
	crystals = 15,       -- scattered crystal clusters (each has a light)
	lampLightEvery = 2,  -- every Nth lamp pair has a real light
	motes = 120,         -- drifting light specks over the whole vale

	-- animation (client)
	swayHz = 20,         -- animation updates per second
	swayTrees = 3,       -- at most this many trees animate at once
	swayRange = 70,      -- studs from camera
	willowRange = 110,   -- the great willow is huge, so it animates from further
	fallingLeaves = 10,  -- falling leaf pool size

	-- level of detail (client): beyond lodHide a tree shows as trunk + one blob; back to full under lodShow
	lodShow = 170,
	lodHide = 210,
}
