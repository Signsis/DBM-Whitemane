local mod	= DBM:NewMod("Ignis", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202100000")
mod:SetCreatureID(33118)
mod:SetUsedIcons(8)

mod:RegisterCombat("combat")

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 62680 63472 9251117 9251139 62488",
	"SPELL_CAST_SUCCESS 62546 62548 63476 63474",
	"SPELL_AURA_APPLIED 62717 63477 62382 67114",
	"SPELL_AURA_REMOVED 62717 63477"
)

local warnSlagPot				= mod:NewTargetNoFilterAnnounce(63477, 3)
local warnConstruct				= mod:NewCountAnnounce(62488, 2)

local specWarnFlameJetsCast		= mod:NewSpecialWarningCast(63472, "SpellCaster", nil, nil, 2, 2)
local specWarnFlameBrittle		= mod:NewSpecialWarningSwitch(62382, "Dps", nil, nil, 1, 2)

local timerFlameJetsCast		= mod:NewCastTimer(2.7, 63472, nil, nil, nil, 5, nil, DBM_COMMON_L.IMPORTANT_ICON)
local timerFlameJetsCooldown	= mod:NewCDTimer(25, 63472, nil, nil, nil, 2, nil, DBM_COMMON_L.IMPORTANT_ICON, true)
local timerActivateConstruct	= mod:NewCDCountTimer(40, 62488, nil, nil, nil, 1, nil, nil, true)
local timerScorchCooldown		= mod:NewCDTimer(20, 63473, nil, nil, nil, 5, nil, nil, true)
local timerSlagPotCD			= mod:NewCDTimer(24, 63477, nil, nil, nil, 3, nil, nil, true)
local timerSlagPot				= mod:NewTargetTimer(10, 63477, nil, nil, nil, 3, nil, DBM_COMMON_L.DEADLY_ICON)
local timerAchieve				= mod:NewAchievementTimer(240, 2930)
local berserkTimer				= mod:NewBerserkTimer(800)

local soundAuraMastery			= mod:NewSound(63472, "soundConcAuraMastery")

mod:AddSetIconOption("SlagPotIcon", 63477, false, false, {8})

mod.vb.ConstructCount = 0

-- Grab is tried every 24s (10 players) to 9s (25 players), blended by rate in between; a try while
-- the last pot (10s) still holds its victim fails, so the next pot waits for the first try after ~14s
local function slagPotPeriod(self)
	local period
	if self:IsDifficulty("normal10", "heroic10") then
		period = 24
	elseif self:IsDifficulty("heroic25") then
		period = 9
	else
		period = DBM:FlexPeriod(24, 9, self:GetFlexSize() or 25)
	end
	if period < 14 then
		period = period * math.ceil(14 / period)
	end
	return period
end

local function checkN(self)
	return self:CorrectFlexSizeFromHealth(33118, 5580000, 17000000)
end

local function isBuffOwner(uId, spellId)
	if not uId and not spellId then return end
	local _, _, _, _, _, _, _, unitCaster = DBM:UnitBuff(uId, spellId)
	if unitCaster == uId then
		return true
	else
		return false
	end
end

function mod:OnCombatStart(delay)
	self.vb.ConstructCount = 0
	timerAchieve:Start()
	if self:IsHeroic() then
		timerActivateConstruct:Start(30-delay, 1)
		berserkTimer:Start(600-delay)
	else
		timerActivateConstruct:Start(40-delay, 1)
		berserkTimer:Start(800-delay)
	end
	timerScorchCooldown:Start(12-delay)
	timerFlameJetsCooldown:Start(32-delay)
	timerSlagPotCD:Start(25-delay)
	if self:IsFlex() then
		self:Schedule(1.5, checkN, self)
	end
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(62680, 63472, 9251117, 9251139) then		-- Flame Jets
		timerFlameJetsCast:Start()
		specWarnFlameJetsCast:Show()
		if self.Options.soundConcAuraMastery and isBuffOwner("player", 19746) then -- Concentration Aura Mastery by a Paladin will negate the interrupt effect of Flame Jets
			soundAuraMastery:Play("Interface\\AddOns\\DBM-Core\\sounds\\PlayerAbilities\\AuraMastery.ogg")
		else
			specWarnFlameJetsCast:Play("stopcast")
		end
		timerFlameJetsCooldown:Start()
	elseif args.spellId == 62488 then		-- Activate Construct
		self.vb.ConstructCount = self.vb.ConstructCount + 1
		warnConstruct:Show(self.vb.ConstructCount)
		if self.vb.ConstructCount < 20 then
			local period = self:IsHeroic() and 30 or 40
			timerActivateConstruct:Start(period, self.vb.ConstructCount + 1)
			berserkTimer:Stop()
			berserkTimer:Start((20 - self.vb.ConstructCount) * period)
		end
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	if args:IsSpellID(62546, 63474) then	-- Scorch cast
		self:AntiSpam(6, 2)
		timerScorchCooldown:Start()
	elseif args:IsSpellID(62548, 63476) and self:AntiSpam(6, 2) then	-- scorched ground only, cast missed
		timerScorchCooldown:Start(17)
	end
end

function mod:SPELL_AURA_APPLIED(args)
	if args:IsSpellID(62717, 63477) then		-- Slag Pot
		warnSlagPot:Show(args.destName)
		timerSlagPot:Start(args.destName)
		timerSlagPotCD:Start(slagPotPeriod(self))
		if self.Options.SlagPotIcon then
			self:SetIcon(args.destName, 8, 10)
		end
	elseif args:IsSpellID(62382, 67114) and self:AntiSpam(5, 1) then
		specWarnFlameBrittle:Show()
		specWarnFlameBrittle:Play("killmob")
	end
end

function mod:SPELL_AURA_REMOVED(args)
	if args:IsSpellID(62717, 63477) then		-- Slag Pot
		if self.Options.SlagPotIcon then
			self:SetIcon(args.destName, 0)
		end
	end
end
