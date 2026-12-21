local mod	= DBM:NewMod("IronCouncil", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20220714133232")
mod:SetCreatureID(32867, 32927, 32857)
mod:SetUsedIcons(1, 2, 3, 4, 5, 6, 7, 8)

mod:RegisterCombat("combat")

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 61920 63479 61879 61903 63493 62274 63489 62273 61973 9251101 9251141 9251215",
	"SPELL_CAST_SUCCESS 63490 62269 61869 63481 9251106 9251143",
	"SPELL_AURA_APPLIED 62269 63490 62277 63967 64637 61888 63486 61887 61912 63494 63483 61915 9251106 9251143 9251102 61903 63493",
	"SPELL_AURA_REMOVED 64637 61888 63483 61915 61912 63494 9251102",
	"UNIT_DIED"
)

mod:SetBossHealthInfo(
	32867, L.Steelbreaker,
	32927, L.RunemasterMolgeim,
	32857, L.StormcallerBrundir
)

-- General
local enrageTimer				= mod:NewBerserkTimer(600)

mod:AddRangeFrameOption(20, nil, true)
local greenCount = 0

-- Stormcaller Brundir
-- High Voltage ... 63498
mod:AddTimerLine(L.StormcallerBrundir)
local warnChainlight			= mod:NewSpellAnnounce(64215, 2, nil, false, 2)

local specwarnLightningTendrils	= mod:NewSpecialWarningRun(63486, nil, nil, nil, 4, 2)
local specwarnOverload			= mod:NewSpecialWarningRun(63481, nil, nil, nil, 4, 2)
local specWarnLightningWhirl	= mod:NewSpecialWarningInterrupt(63483, "HasInterrupt", nil, nil, 1, 2)

local timerOverload				= mod:NewCastTimer(6, 63481, nil, nil, nil, 2, nil, DBM_COMMON_L.IMPORTANT_ICON)
local timerOverloadCD			= mod:NewCDTimer(60, 63481, nil, nil, nil, 2, nil, DBM_COMMON_L.IMPORTANT_ICON, true, 1)
local timerLightningWhirl		= mod:NewCastTimer(5, 63483, nil, nil, nil, 4, nil, DBM_COMMON_L.INTERRUPT_ICON)
local timerLightningWhirlCD		= mod:NewCDTimer(10, 63483, nil, nil, nil, nil, nil, nil, true)
local timerLightningTendrils	= mod:NewBuffActiveTimer(16, 63486, nil, nil, nil, 6)
local timerLightningTendrilsCD	= mod:NewCDTimer(53, 63486, nil, nil, nil, 6) -- first 15-16 s after the second kill, then 35 s plus the 18 s the flight pushes it back
local timerChainLightningCD		= mod:NewCDTimer(9, 64215, nil, false, nil, 3, nil, nil, true) -- 9-17 s
mod:AddBoolOption("AlwaysWarnOnOverload", false, "announce", nil, nil, nil, 63481)

-- Runemaster Molgeim
-- Lightning Blast ... don't know, maybe 63491
mod:AddTimerLine(L.RunemasterMolgeim)
local warnRuneofPower			= mod:NewTargetNoFilterAnnounce(64320, 2)
local warnRuneofDeathIn10Sec	= mod:NewSoonAnnounce(63490, 3)
local warnRuneofDeath			= mod:NewSpellAnnounce(63490, 2)
local warnShieldofRunes			= mod:NewSpellAnnounce(62274, 2)
local warnRuneofSummoning		= mod:NewSpellAnnounce(62273, 3)

local specwarnRuneofDeath		= mod:NewSpecialWarningMove(63490, nil, nil, nil, 1, 2)
local specWarnRuneofShields		= mod:NewSpecialWarningDispel(62274, "MagicDispeller", nil, nil, 1, 2)

--local timerRuneofShields		= mod:NewBuffActiveTimer(15, 62274, nil, nil, nil, 5, nil, DBM_COMMON_L.MAGIC_ICON)
local timerRuneofShieldsCD		= mod:NewCDTimer(27, 62274, "Shield of Runes CD", nil, nil, 5, nil, DBM_COMMON_L.MAGIC_ICON, true) -- 27-34 s, first 20 s
local timerRuneofDeath			= mod:NewCDTimer(30, 63490, "Rune of Death", nil, nil, 3, nil, nil, true)
local timerRuneofPowerCast		= mod:NewCastTimer(1.5, 61973, nil, nil, nil, 5, nil, DBM_COMMON_L.TANK_ICON)  -- One log review (2022/07/05) - 60.0
local timerRuneofPowerCD		= mod:NewCDTimer(30, 61973, "Rune of Power CD", nil, nil, 5, nil, DBM_COMMON_L.TANK_ICON, true)  -- One log review (2022/07/05) - 60.0
local timerRuneofSummoning		= mod:NewCDTimer(20, 62273, nil, nil, nil, 1, nil, nil, true)

-- Steelbreaker
-- High Voltage ... don't know what to show here - 63498
mod:AddTimerLine(L.Steelbreaker)
local warnFusionPunch			= mod:NewSpellAnnounce(61903, 4)
local warnOverwhelmingPower		= mod:NewTargetAnnounce(61888, 2)
local warnStaticDisruption		= mod:NewTargetAnnounce(63494, 3)

local timerOverwhelmingPower	= mod:NewTargetTimer(25, 61888, nil, nil, nil, 5, nil, DBM_COMMON_L.TANK_ICON..DBM_COMMON_L.DEADLY_ICON, nil, 3)
local timerFusionPunchCast		= mod:NewCastTimer(3, 61903, nil, nil, nil, 5, nil, DBM_COMMON_L.TANK_ICON..DBM_COMMON_L.MAGIC_ICON)
local timerFusionPunchActive	= mod:NewTargetTimer(4, 61903, nil, nil, nil, 5, nil, DBM_COMMON_L.TANK_ICON..DBM_COMMON_L.MAGIC_ICON)
local timerFusionPunchCD		= mod:NewCDTimer(15, 61903, nil, nil, nil, 5, nil, DBM_COMMON_L.TANK_ICON..DBM_COMMON_L.MAGIC_ICON, true) -- 15-20 s
local timerStaticDisruptionCD	= mod:NewCDTimer(10, 61912, nil, nil, nil, 3, nil, nil, true) -- 10-12 s, first 20 s after the first kill
mod:AddSetIconOption("SetIconOnOverwhelmingPower", 61888, false, false, {8})
mod:AddSetIconOption("SetIconOnStaticDisruption", 63494, false, false, {1, 2, 3, 4, 5, 6, 7})

-- Hard Mode
mod:AddTimerLine(DBM_COMMON_L.HEROIC_ICON..DBM_CORE_L.HARD_MODE)
local warnSupercharge			= mod:NewSpellAnnounce(61920, 3)

mod:GroupSpells(64320, 61973) -- Rune of Power, buff and cast

local disruptTargets = {}
mod.vb.disruptIcon = 7
local runemasterAlive = true
local brundirAlive = true
local steelbreakerAlive = true

local function StartGreenRuneTimer(time, count)
    local timer = timerRuneofDeath:Start(time)
    if timer then
        timer:SetText("Rune of Death (|cffffffff" .. count .. "|r)")
    end
end

local function ResetRange(self)
	if self.Options.RangeFrame then
		DBM.RangeCheck:DisableBossMode()
	end
end

local function timerRuneofPowertimerbar(time)
    timerRuneofPowerCD:Stop()
    local timer = timerRuneofPowerCD:Start(time)
    if timer then
        timer:SetText("Rune of Power CD")
        timer:SetColor({r = 0.25, g = 0.55, b = 1})
    end
end

local function TimerRuneofPowerCasttimerbar(time)     -- to jest do koloru bara Rune of Power cast
    timerRuneofPowerCast:Stop()
    local timer = timerRuneofPowerCast:Start(time)
    if timer then
        timer:SetText("Rune of Power")
        timer:SetColor({r = 0.25, g = 0.55, b = 1})
    end
end

function mod:OnCombatStart(delay)
	enrageTimer:Start(-delay)
	greenCount = 1
	timerFusionPunchCD:Start(15-delay)
	timerRuneofShieldsCD:Start(20-delay)
	timerRuneofPowertimerbar(30-delay)
	timerChainLightningCD:Start(9-delay)
	timerOverloadCD:Start(40-delay)
	table.wipe(disruptTargets)
	self.vb.disruptIcon = 7
	self.vb.deaths = 0
	runemasterAlive = true
	brundirAlive = true
	steelbreakerAlive = true
end

function mod:OnCombatEnd()
	DBM.RangeCheck:Hide()
end

local function warnStaticDisruptionTargets(self)
	warnStaticDisruption:Show(table.concat(disruptTargets, "<, >"))
	table.wipe(disruptTargets)
	self.vb.disruptIcon = 7
end

function mod:SPELL_CAST_START(args)
	local spellId = args.spellId
	if spellId == 61920 then -- Supercharge - Unleashes one last burst of energy as the caster dies, increasing all allies damage by 25% and granting them an additional ability.
		warnSupercharge:Show()
	elseif args:IsSpellID(63479, 61879, 9251101, 9251141) then	-- Chain light
		warnChainlight:Show()
		timerChainLightningCD:Start()
	elseif args:IsSpellID(61903, 63493) then	-- Fusion Punch
		warnFusionPunch:Show()
		timerFusionPunchCast:Start()
		timerFusionPunchCD:Start()
	elseif args:IsSpellID(62274, 63489, 9251215) then	-- Shield of Runes
		warnShieldofRunes:Show()
		timerRuneofShieldsCD:Start()
	elseif spellId == 62273 then			-- Rune of Summoning
		warnRuneofSummoning:Show()
		timerRuneofSummoning:Start()
	elseif spellId == 61973 then	-- Rune of Power (cast success not fired on Warmane, and not correct to check target after cast either)
		TimerRuneofPowerCasttimerbar(1.5)
		timerRuneofPowertimerbar(30)
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	if args:IsSpellID(63490, 62269, 9251106, 9251143) then		-- Rune of Death
		warnRuneofDeath:Show()
		greenCount = greenCount + 1
		StartGreenRuneTimer(30, greenCount)
		warnRuneofDeathIn10Sec:Schedule(20)
	elseif args:IsSpellID(61869, 63481) then	-- Overload
		timerOverload:Start()
		timerOverloadCD:Start()
		if self.Options.AlwaysWarnOnOverload or UnitGUID("target") == args.sourceGUID or self:CheckTankDistance(args.sourceGUID, 15) then
			specwarnOverload:Show()
			specwarnOverload:Play("justrun")
		end
		if self.Options.RangeFrame then
			if self:IsHeroic() then
				DBM.RangeCheck:SetBossRange(30, self:GetBossUnitByCreatureId(32857))
			else
				DBM.RangeCheck:SetBossRange(20, self:GetBossUnitByCreatureId(32857))
			end
			self:Schedule(6.5, ResetRange, self)
		end
	end
end

function mod:SPELL_AURA_APPLIED(args)
	if args:IsSpellID(61903, 63493) then		-- Fusion Punch
		timerFusionPunchActive:Start(args.destName)
	elseif args:IsSpellID(62269, 63490, 9251106, 9251143) then	-- Rune of Death - move away from it
		if args:IsPlayer() then
			specwarnRuneofDeath:Show()
			specwarnRuneofDeath:Play("runaway")
		end
	elseif args:IsSpellID(62277, 63967) and not args:IsDestTypePlayer() then		-- Shield of Runes
		specWarnRuneofShields:Show(args.destName)
		specWarnRuneofShields:Play("dispelboss")
		--timerRuneofShields:Start()
	elseif args:IsSpellID(64637, 61888, 9251102) then	-- Overwhelming Power
		warnOverwhelmingPower:Show(args.destName)
		if args:IsPlayer() then
			if self.Options.RangeFrame then
				DBM.RangeCheck:Show(20)
			end
		end
		if self:IsDifficulty("normal10", "heroic10") then
			timerOverwhelmingPower:Start(60, args.destName)
		else
			timerOverwhelmingPower:Start(35, args.destName)
		end
		if self.Options.SetIconOnOverwhelmingPower then
			if self:IsDifficulty("normal10", "heroic10") then
				self:SetIcon(args.destName, 8, 60) -- skull for 60 seconds (until meltdown)
			else
				self:SetIcon(args.destName, 8, 35) -- skull for 35 seconds (until meltdown)
			end
		end
	elseif args:IsSpellID(63486, 61887) then	-- Lightning Tendrils
		timerLightningTendrils:Start()
		timerLightningTendrilsCD:Start()
		specwarnLightningTendrils:Show()
		specwarnLightningTendrils:Play("justrun")
	elseif args:IsSpellID(61912, 63494) then	-- Static Disruption (Hard Mode)
		timerStaticDisruptionCD:Start()
		disruptTargets[#disruptTargets + 1] = args.destName
		if self.Options.SetIconOnStaticDisruption and self.vb.disruptIcon > 0 then
			self:SetIcon(args.destName, self.vb.disruptIcon, 20)
		end
		self.vb.disruptIcon = self.vb.disruptIcon - 1
		self:Unschedule(warnStaticDisruptionTargets)
		self:Schedule(0.3, warnStaticDisruptionTargets, self)
	elseif args:IsSpellID(63483, 61915) then	-- Lightning Whirl
		timerLightningWhirl:Start()
		timerLightningWhirlCD:Start()
		if self:CheckInterruptFilter(args.destGUID, false, true) then
			specWarnLightningWhirl:Show(args.destName)
			specWarnLightningWhirl:Play("kickcast")
		end
	end
end

function mod:SPELL_AURA_REMOVED(args)
	if args:IsSpellID(64637, 61888, 9251102) then	-- Overwhelming Power
		if self.Options.SetIconOnOverwhelmingPower then
			self:SetIcon(args.destName, 0)
		end
	elseif args:IsSpellID(63483, 61915) then	-- LightningWhirl
		timerLightningWhirl:Stop()
	elseif args:IsSpellID(61912, 63494) then	-- Static Disruption (Hard Mode)
		if self.Options.SetIconOnStaticDisruption then
			self:SetIcon(args.destName, 0)
		end
	end
end

function mod:UNIT_DIED(args)
	local cid = self:GetCIDFromGUID(args.destGUID)
	if cid ~= 32867 and cid ~= 32927 and cid ~= 32857 then return end
	self.vb.deaths = self.vb.deaths + 1
	if self:AntiSpam(5, "supercharge") then
		warnSupercharge:Show()
	end
	if cid == 32867 then		--Steelbreaker
		steelbreakerAlive = false
		timerFusionPunchCast:Cancel()
		timerFusionPunchCD:Cancel()
		timerStaticDisruptionCD:Cancel()
	elseif cid == 32927 then	--Runemaster Molgeim
		runemasterAlive = false
		timerRuneofDeath:Cancel()
		warnRuneofDeathIn10Sec:Cancel()
		timerRuneofPowerCD:Cancel()
		timerRuneofShieldsCD:Cancel()
		timerRuneofSummoning:Cancel()
		timerRuneofPowerCast:Cancel()
	elseif cid == 32857 then	--Stormcaller Brundir
		brundirAlive = false
		timerOverload:Cancel()
		timerOverloadCD:Cancel()
		timerLightningWhirl:Cancel()
		timerLightningWhirlCD:Cancel()
		timerLightningTendrilsCD:Cancel()
		timerChainLightningCD:Cancel()
	end
	if self.vb.deaths == 1 then
		-- second phase for the survivors
		if steelbreakerAlive then
			timerStaticDisruptionCD:Start(20)
		end
		if runemasterAlive then
			StartGreenRuneTimer(35, greenCount)
			warnRuneofDeathIn10Sec:Cancel()
			warnRuneofDeathIn10Sec:Schedule(25)
		end
		if brundirAlive then
			timerLightningWhirlCD:Start(20) -- 20-40 s
		end
	elseif self.vb.deaths == 2 then
		-- third phase for the last one standing
		if runemasterAlive then
			timerRuneofSummoning:Start(20)
		elseif brundirAlive then
			timerLightningTendrilsCD:Start(15) -- 15-16 s
		end
	end
end