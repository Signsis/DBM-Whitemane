local mod	= DBM:NewMod("Freya", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202120000")

mod:SetCreatureID(32906)
mod:RegisterCombat("combat")
mod:RegisterKill("yell", L.YellKill)
mod:SetUsedIcons(4, 5, 6, 7, 8)

mod:RegisterEvents(
	"CHAT_MSG_MONSTER_YELL"
)
mod:RegisterEventsInCombat(
	"SPELL_CAST_START 62437 62859 62623 62872",
	"SPELL_CAST_SUCCESS 62678 62873 62619 63571 62589 9251114 9251146 64604 64648 63601 62451 62865 9251110 9251124 62862 62439",
	"SPELL_AURA_APPLIED 62283 62438 62439 62861 62862 62930 9251107 9251125 62451 62865 9251110 9251124 64600",
	"SPELL_AURA_REMOVED 62519 62283 62438 62439 62861 62862 62930 9251107 9251125 63571 62589 9251114 9251146",
	"UNIT_DIED",
	"CHAT_MSG_RAID_BOSS_EMOTE"
)

-- Trash: 33430 Guardian Lasher (flower)
-- 33355 (nymph)
-- 33354 (tree)

--
-- Elder Stonebark (ground tremor / fist of stone)
-- Elder Brightleaf (unstable sunbeam)

-- General
local warnSimulKill				= mod:NewAnnounce("WarnSimulKill", 1)

local timerEnrage				= mod:NewBerserkTimer(600)
local timerWaveCD				= mod:NewCDTimer(60, 62678, nil, nil, nil, 1, nil, nil, true)

-- Stage One
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(1))
local warnNatureFury			= mod:NewTargetAnnounce(63571, 2)

local specWarnLifebinder		= mod:NewSpecialWarningSwitch(62869, "Dps", nil, nil, 1, 2)
local specWarnNatureFury		= mod:NewSpecialWarningMoveAway(63571, nil, nil, nil, 1, 2)
local yellNatureFury			= mod:NewYell(63571)

-- local timerAlliesOfNature		= mod:NewNextTimer(60, 62678, nil, nil, nil, 1, 62947, DBM_COMMON_L.IMPORTANT_ICON..DBM_COMMON_L.DAMAGE_ICON) -- No CD. Not going to implement
local timerSimulKill			= mod:NewTimer(10, "TimerSimulKill", nil, nil, nil, 5, DBM_COMMON_L.DAMAGE_ICON, nil, nil, nil, nil, nil, nil, 62678)
local timerNatureFury			= mod:NewTargetTimer(7.9, 63571, nil, nil, nil, 3) -- ~5s variance (25 man HM log 2022/07/17) - 13.6, 7.9, 8.8, 11.7, 11.7, 12.9, 11.4
local timerLifebinderCD			= mod:NewCDTimer(35, 62584, nil, nil, nil, 1, nil, DBM_COMMON_L.IMPORTANT_ICON, true) -- 35-45
local timerSunbeamCD				= mod:NewCDTimer(30, 62872, nil, nil, nil, 3, nil, nil, true)

mod:AddRangeFrameOption(8, 63571)
mod:AddSetIconOption("SetIconOnFury", 63571, false, false, {7, 8})

-- Stage Two
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(2))
local warnPhase2				= mod:NewPhaseAnnounce(2, 3, nil, nil, nil, nil, nil, 2)

local specWarnNatureBombSummon	= mod:NewSpecialWarningMove(64604) -- Nature Bomb (Summon) - Move away from area of effect when Nature Bomb is summoned

local timerNextNatureBombSummon	= mod:NewCDTimer(15, 64604, nil, nil, nil, 2, nil, nil, true) -- 15-20
local timerNatureBombExplosion	= mod:NewCastTimer(10, 64587, 34539, nil, nil, 2)

-- Hard Mode
mod:AddTimerLine(DBM_COMMON_L.HEROIC_ICON..DBM_CORE_L.HARD_MODE)
local warnUnstableBeamSoon		= mod:NewSoonAnnounce(62865, 3) -- Hard mode Sun Beam Elder Brightleaf Alive
local warnIronRoots				= mod:NewTargetNoFilterAnnounce(62438, 2) -- Hard mode Elder Ironbranch Alive

local yellIronRoots				= mod:NewYell(62438)
local specWarnGroundTremor		= mod:NewSpecialWarningCast(62859, "SpellCaster", nil, 2, 1, 2)	-- Hard mode Elder Stonebark Alive
local specWarnUnstableBeam		= mod:NewSpecialWarningMove(62865, nil, nil, nil, 1, 2)	-- Hard mode Elder Brightleaf Alive

local timerGroundTremorCD		= mod:NewCDTimer(25, 62859, nil, nil, nil, 2, nil, nil, true) -- 25-38
local timerIronRootsCD			= mod:NewCDTimer(30, 62438, nil, nil, nil, 3, nil, nil, true) -- 30-38
local timerUnstableBeamCD		= mod:NewCDTimer(30, 62865, nil, nil, nil, 2, nil, nil, true) -- 30-38

mod:AddSetIconOption("SetIconOnRoots", 62438, false, false, {6, 5, 4})

mod:GroupSpells(64587, 64604) -- Nature Bomb, internal Nature Bomb summon ID

local adds = {}
mod.vb.altIcon = true
mod.vb.iconId = 6
mod.vb.waves = 0
mod.vb.isHardMode = false

local function elderAlive(key)
	local elders = DBM:GetModByName("Freya_Elders")
	return not (elders and elders.vb and elders.vb[key])
end

function mod:OnCombatStart(delay)
	self.vb.altIcon = true
	self.vb.iconId = 6
	self.vb.waves = 0
	self:SetStage(1)
	if self:IsDifficulty("heroic10", "heroic25") then
		timerEnrage:Start(480-delay)
	else
		timerEnrage:Start(-delay)
	end
	table.wipe(adds)
	timerWaveCD:Start(10-delay)
	timerLifebinderCD:Start(30-delay)
	timerSunbeamCD:Start(23-delay) -- 23-29
end

function mod:OnCombatEnd(wipe)
	if not wipe then
		if DBT:GetBar(L.TrashRespawnTimer) then
			DBT:CancelBar(L.TrashRespawnTimer)
		end
	end
	if self.Options.HealthFrame then
		DBM.BossHealth:Hide()
	end
	if self.Options.RangeFrame then
		DBM.RangeCheck:Hide()
	end
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(62437, 62859) then
		specWarnGroundTremor:Show()
		specWarnGroundTremor:Play("stopcast")
		timerGroundTremorCD:Start()
	elseif args:IsSpellID(62623, 62872) then
		timerSunbeamCD:Start()
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	local spellId = args.spellId
	if args:IsSpellID(63571, 62589, 9251114, 9251146) then -- Nature's Fury
		if self.Options.SetIconOnFury then
			self.vb.altIcon = not self.vb.altIcon	--Alternates between Skull and X
			self:SetIcon(args.destName, self.vb.altIcon and 7 or 8, 10)
		end
		if args:IsPlayer() then -- only cast on players; no need to check destFlags
			specWarnNatureFury:Show()
			specWarnNatureFury:Play("runout")
			yellNatureFury:Yell()
			if self.Options.RangeFrame then
				DBM.RangeCheck:Show(8)
			end
		else
			warnNatureFury:Show(args.destName)
		end
		timerNatureFury:Start(args.destName)
	elseif spellId == 64604 then -- Nature Bomb selector
		if self.vb.phase < 2 then
			self:SetStage(2)
			warnPhase2:Show()
			warnPhase2:Play("ptwo")
			timerWaveCD:Stop()
		end
		timerNextNatureBombSummon:Start()
	elseif spellId == 64648 then -- Nature Bomb launched at a player
		if args:IsPlayer() then
			specWarnNatureBombSummon:Show()
		end
	elseif args:IsSpellID(62862, 62439) then -- Strengthened Iron Roots
		timerIronRootsCD:Start()
	elseif args:IsSpellID(62451, 62865, 9251110, 9251124) and self:GetCIDFromGUID(args.sourceGUID) == 33170 and self:AntiSpam(5, 2) then -- Unstable Energy (Sun Beam) of Freya
		timerUnstableBeamCD:Start()
		warnUnstableBeamSoon:Schedule(27)
	end
end

function mod:SPELL_AURA_APPLIED(args)
	if args:IsSpellID(62283, 62438, 62439, 62861, 62862, 62930, 9251107, 9251125) then --  Roots
		warnIronRoots:CombinedShow(0.5, args.destName)
		if args:IsPlayer() then
			yellIronRoots:Yell()
		end
		self.vb.iconId = self.vb.iconId - 1
		if self.Options.SetIconOnRoots then
			self:SetIcon(args.destName, self.vb.iconId, 15)
		end
	elseif args:IsSpellID(62451, 62865, 9251110, 9251124) and args:IsPlayer() then
		specWarnUnstableBeam:Show()
		specWarnUnstableBeam:Play("runaway")
	elseif args.spellId == 64600 then -- Nature Bomb lands
		if self:AntiSpam(3, 3) then
			timerNatureBombExplosion:Start()
		end
	end
end

function mod:SPELL_AURA_REMOVED(args)
	if args.spellId == 62519 then
		warnPhase2:Show()
		warnPhase2:Play("ptwo")
		self:SetStage(2)
		timerWaveCD:Stop()
		timerNextNatureBombSummon:Start(15)
	elseif args:IsSpellID(62283, 62438, 62439, 62861, 62862, 62930, 9251107, 9251125) then
		if self.Options.SetIconOnRoots then
			self:RemoveIcon(args.destName)
		end
		self.vb.iconId = self.vb.iconId + 1
	elseif args:IsSpellID(63571, 62589, 9251114, 9251146) then -- Nature's Fury
		if self.Options.SetIconOnFury then
			self:RemoveIcon(args.destName)
		end
		if args:IsPlayer() and self.Options.RangeFrame then
			DBM.RangeCheck:Hide()
		end
	end
end

function mod:UNIT_DIED(args)
	local cid = self:GetCIDFromGUID(args.destGUID)
	if cid == 33202 or cid == 32916 or cid == 32919 then
		if self.Options.HealthFrame then
			DBM.BossHealth:RemoveBoss(cid)
		end
		if self:AntiSpam(17, 1) then
			timerSimulKill:Start()
			warnSimulKill:Show()
		end
		adds[cid] = nil
		local counter = 0
		for _, _ in pairs(adds) do
			counter = counter + 1
		end
		if counter == 0 then
			timerSimulKill:Stop()
		end
	end
end

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if msg == L.YellPullNormal then -- Yell fires before IEEU, so set HM variable here instead of OnCombatStart
		self.vb.isHardMode = false
	elseif msg == L.YellPullHard then
		self.vb.isHardMode = true
		if elderAlive("stonebarkDead") then
			timerGroundTremorCD:Start(30)
		end
		if elderAlive("ironbranchDead") then
			timerIronRootsCD:Start(15)
		end
		if elderAlive("brightleafDead") then
			timerUnstableBeamCD:Start(45)
			warnUnstableBeamSoon:Schedule(42)
		end
 	elseif msg == L.SpawnYell then
		adds[33202] = true
		adds[32916] = true
		adds[32919] = true
	end
end

function mod:CHAT_MSG_RAID_BOSS_EMOTE(msg)
	if strmatch(msg, L.EmoteWave) then
		self.vb.waves = self.vb.waves + 1
		if self.vb.waves < 6 then
			timerWaveCD:Start()
		else
			timerWaveCD:Stop()
		end
	elseif strmatch(msg, L.EmoteLGift) then
		specWarnLifebinder:Show()
		specWarnLifebinder:Play("targetchange")
		timerLifebinderCD:Start()
	end
end
