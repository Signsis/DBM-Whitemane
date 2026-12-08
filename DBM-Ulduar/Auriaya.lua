local mod	= DBM:NewMod("Auriaya", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202140000")

mod:SetCreatureID(33515)
mod:RegisterCombat("combat")

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 64678 64389 64386 9251165 64688 64422 9251170 9251179 64449",
	"SPELL_CAST_SUCCESS 64459 64675 9251171 9251178",
	"SPELL_AURA_APPLIED 64396 9251167 64455 64458 64676",
	"SPELL_AURA_REMOVED_DOSE 64455",
	"SPELL_DAMAGE 64459 64675 9251171 9251178",
	"SPELL_MISSED 64459 64675 9251171 9251178",
	"UNIT_DIED"
)

local warnSwarm			= mod:NewTargetAnnounce(64396, 2)
local warnFearSoon		= mod:NewSoonAnnounce(64386, 1)
local warnCatDied		= mod:NewAnnounce("WarnCatDied", 3, 64455, nil, nil, nil, 64455)
local warnCatDiedOne	= mod:NewAnnounce("WarnCatDiedOne", 3, 64455, nil, nil, nil, 64455)

local specWarnFear		= mod:NewSpecialWarningSpell(64386, nil, nil, nil, 2, 2)
local specWarnBlast		= mod:NewSpecialWarningInterrupt(64389, "HasInterrupt", nil, 2, 1, 2)
local specWarnVoid		= mod:NewSpecialWarningMove(64675, nil, nil, nil, 1, 2)
local specWarnSonic		= mod:NewSpecialWarningMoveTo(64688, nil, nil, nil, 2, 2)

local enrageTimer		= mod:NewBerserkTimer(600)
local timerDefender		= mod:NewNextCountTimer(36, 64447, nil, nil, nil, 1) -- first the activation (40-55 s), then the rise 36 s after each death
local timerFear			= mod:NewCastTimer(64386, nil, nil, nil, 4)
local timerFearCD		= mod:NewCDTimer(38, 64386, nil, nil, nil, 4, nil, nil, true) -- first 28-32 s, then 38 s
local timerSwarmCD		= mod:NewCDTimer(38, 64396, nil, nil, nil, 1, nil, nil, true) -- first 45 s, then 38 s
local timerSonicCD		= mod:NewCDTimer(30, 64688, nil, nil, nil, 2, nil, DBM_COMMON_L.DEADLY_ICON, true) -- first 55 s, then 30 s; moved to 4 s after a screech when it would fall within 4 s of one
local timerSonic		= mod:NewCastTimer(64688, nil, nil, nil, 2)

mod:GroupSpells(64447, 64455) -- Activate Feral Defender, Feral Essence

mod.vb.catLives = 9
mod.vb.nextSonic = 0
local seepingSeen = {}

function mod:OnCombatStart(delay)
	self.vb.catLives = 9
	self.vb.nextSonic = GetTime() + 55 - delay
	table.wipe(seepingSeen)
	enrageTimer:Start(-delay)
	timerSonicCD:Start(55-delay)
	timerSwarmCD:Start(45-delay)
	timerDefender:Start(40-delay, self.vb.catLives) -- 40-55 s
	timerFearCD:Start(28-delay) -- 28-32 s
	warnFearSoon:Schedule(23-delay)
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(64678, 64389) then -- Sentinel Blast
		specWarnBlast:Show(args.sourceName)
		specWarnBlast:Play("kickcast")
	elseif args:IsSpellID(64386, 9251165) then -- Terrifying Screech
		specWarnFear:Show()
		specWarnFear:Play("fearsoon")
		timerFear:Start()
		timerFearCD:Start()
		warnFearSoon:Cancel()
		warnFearSoon:Schedule(33)
		if self.vb.nextSonic - GetTime() <= 4 then -- a Sonic Screech due within 4 s moves to 4 s after the fear
			self.vb.nextSonic = GetTime() + 4
			timerSonicCD:Start(4)
		end
	elseif args:IsSpellID(64688, 64422, 9251170, 9251179) then --Sonic Screech
		specWarnSonic:Show(TANK)
		specWarnSonic:Play("gathershare")
		timerSonic:Start()
		timerSonicCD:Start()
		self.vb.nextSonic = GetTime() + 30
	elseif args.spellId == 64449 then -- Activate Feral Defender
		timerDefender:Stop()
	end
end

-- The Feral Defender feigns its first eight deaths; each one leaves a Seeping Feral Essence pool
function mod:DefenderDown(guid, riseIn)
	if not guid or seepingSeen[guid] or self:GetCIDFromGUID(guid) ~= 34098 then return end
	seepingSeen[guid] = true
	if self.vb.catLives <= 0 then return end
	self.vb.catLives = self.vb.catLives - 1
	if self.vb.catLives > 0 then
		timerDefender:Start(riseIn, self.vb.catLives)
		if self.vb.catLives == 1 then
			warnCatDiedOne:Show()
		else
			warnCatDied:Show(self.vb.catLives)
		end
		if self.Options.HealthFrame then
			DBM.BossHealth:RemoveBoss(34035)
			DBM.BossHealth:AddBoss(34035, L.Defender:format(self.vb.catLives))
		end
	elseif self.Options.HealthFrame then
		DBM.BossHealth:RemoveBoss(34035)
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	self:DefenderDown(args.sourceGUID, 35)
end

function mod:SPELL_AURA_APPLIED(args)
	local spellId = args.spellId
	if spellId == 64396 or spellId == 9251167 then -- Guardian Swarm
		warnSwarm:Show(args.destName)
		timerSwarmCD:Start()
	elseif spellId == 64455 then -- Feral Essence
		if self.Options.HealthFrame and self.vb.catLives > 0 then
			DBM.BossHealth:RemoveBoss(34035)
			DBM.BossHealth:AddBoss(34035, L.Defender:format(self.vb.catLives))
		end
	elseif spellId == 64458 or spellId == 64676 then -- Seeping Feral Essence
		self:DefenderDown(args.destGUID, 36)
	end
end

function mod:SPELL_AURA_REMOVED_DOSE(args)
	if args.spellId == 64455 and args.amount and args.amount + 1 < self.vb.catLives then -- stacks = lives left - 1 as it rises
		self.vb.catLives = args.amount + 1
	end
end

function mod:SPELL_DAMAGE(sourceGUID, _, _, destGUID, _, _, spellId)
	self:DefenderDown(sourceGUID, 35)
	if (spellId == 64459 or spellId == 64675 or spellId == 9251171 or spellId == 9251178) and destGUID == UnitGUID("player") and self:AntiSpam(3) then -- Feral Defender Void Zone
		specWarnVoid:Show()
		specWarnVoid:Play("runaway")
	end
end
mod.SPELL_MISSED = mod.SPELL_DAMAGE

function mod:UNIT_DIED(args)
	if self:GetCIDFromGUID(args.destGUID) == 34035 then -- only the ninth death is a real one
		self.vb.catLives = 0
		timerDefender:Stop()
		if self.Options.HealthFrame then
			DBM.BossHealth:RemoveBoss(34035)
		end
	end
end
