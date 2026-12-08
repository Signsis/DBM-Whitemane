local mod	= DBM:NewMod("XT002", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202100100")
mod:SetCreatureID(33293)
mod:SetUsedIcons(1, 2)

mod:RegisterCombat("combat")

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 62776 9251120",
	"SPELL_AURA_APPLIED 62775 63018 65121 63024 64234 9251133 9251160 63849 65737 64193 9251157 9251203",
	"SPELL_AURA_REMOVED 63018 65121 63024 64234 9251133 9251160 63849",
	"SPELL_DAMAGE 46264 64208 64206",
	"SPELL_MISSED 46264 64208 64206"
)

-- General
local enrageTimer					= mod:NewBerserkTimer(600)
local timerAchieve					= mod:NewAchievementTimer(205, 2937)

mod:AddRangeFrameOption(12, nil, true)
mod:AddBoolOption("YellGravityBombCountdown", true, "announce")

-- Stage One
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(1))
local warnLightBomb					= mod:NewTargetNoFilterAnnounce(65121, 3)
local warnGravityBomb				= mod:NewTargetNoFilterAnnounce(64234, 3)

local specWarnTympanicTantrum		= mod:NewSpecialWarningSpell(62776, nil, nil, nil, 1, 2)
local specWarnLightBomb				= mod:NewSpecialWarningMoveAway(65121, nil, nil, nil, 1, 2)
local yellLightBomb					= mod:NewYell(65121)
local specWarnGravityBomb			= mod:NewSpecialWarningMoveAway(64234, nil, nil, nil, 1, 2)
local yellGravityBomb				= mod:NewYell(64234)

local timerTympanicTantrumCast		= mod:NewCastTimer(2, 62776)
local timerTympanicTantrum			= mod:NewBuffActiveTimer(7, 62776, nil, nil, nil, 5, nil, DBM_COMMON_L.HEALER_ICON)
local timerTympanicTantrumCD		= mod:NewCDTimer(60, 62776, nil, nil, nil, 2, nil, DBM_COMMON_L.HEALER_ICON, true, 3)

local timerGravityBombCD			= mod:NewCDTimer(10, 64234, nil, nil, nil, 3, nil, nil, true)
local timerLightBombCD				= mod:NewCDTimer(10, 65121, nil, nil, nil, 3, nil, nil, true)

local timerLightBomb				= mod:NewTargetTimer(9, 65121, nil, nil, nil, 3)
local timerGravityBomb				= mod:NewTargetTimer(9, 64234, nil, nil, nil, 3)

mod:AddSetIconOption("SetIconOnLightBombTarget", 65121, true, true, {1})
mod:AddSetIconOption("SetIconOnGravityBombTarget", 64234, true, true, {2})

-- Stage Two
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(2))
local timerHeart					= mod:NewCastTimer(30, 63849, nil, nil, nil, 6, nil, DBM_COMMON_L.DAMAGE_ICON)

-- Hard Mode
mod:AddTimerLine(DBM_COMMON_L.HEROIC_ICON..DBM_CORE_L.HARD_MODE)
local warnHardMode					= mod:NewSpellAnnounce(64193, 3)
local specWarnLifeSpark				= mod:NewSpecialWarningSwitch(64210, "Dps", nil, nil, 1, 2)
local specWarnConsumption			= mod:NewSpecialWarningGTFO(64206, nil, nil, nil, 1, 8)--Hard mode void zone dropped by Gravity Bomb

mod.vb.hardMode = false

-- 25-player Heroic runs the bombs twice as fast, every other mode alternates them 10s apart
local function bombGap(self)
	return self:IsDifficulty("heroic25") and 5 or 10
end

function mod:OnCombatStart(delay)
	self:SetStage(1)
	self.vb.hardMode = false
	enrageTimer:Start(-delay)
	timerAchieve:Start()
	timerTympanicTantrumCD:Start(60-delay)
	timerGravityBombCD:Start(bombGap(self)-delay) -- first bomb 10-15s (5-10s in 25-player Heroic)
	if self.Options.RangeFrame then
		DBM.RangeCheck:Show(12)
	end
end

function mod:OnCombatEnd()
	if self.Options.RangeFrame then
		DBM.RangeCheck:Hide()
	end
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(62776, 9251120) then					-- Tympanic Tantrum (aoe damage + daze)
		specWarnTympanicTantrum:Show()
		specWarnTympanicTantrum:Play("aesoon")
		timerTympanicTantrumCast:Start()
		timerTympanicTantrumCD:Start()
		if not self:IsHeroic() then
			-- outside Heroic no bomb comes during the 2s cast and 8s channel
			for _, timer in ipairs({timerGravityBombCD, timerLightBombCD}) do
				if timer:IsStarted() and timer:GetRemaining() < 10 then
					timer:Start(10)
				end
			end
		end
	end
end

function mod:YellGravity(msg)
	SendChatMessage(msg, "SAY")
end

function mod:SPELL_AURA_APPLIED(args)
	local spellId = args.spellId
	if spellId == 62775 and args.auraType == "DEBUFF" then	-- Tympanic Tantrum
		if self:IsHeroic() then
			timerTympanicTantrum:Start(11)
		else
			timerTympanicTantrum:Start()
		end
	elseif args:IsSpellID(63018, 65121) then	-- Light Bomb
		timerLightBombCD:Stop()
		timerGravityBombCD:Start(bombGap(self))
		if args:IsPlayer() then
			specWarnLightBomb:Show()
			specWarnLightBomb:Play("runout")
			yellLightBomb:Yell()
		end
		if self.Options.SetIconOnLightBombTarget then
			self:SetIcon(args.destName, 1)
		end
		warnLightBomb:Show(args.destName)
		timerLightBomb:Start(args.destName)
	elseif args:IsSpellID(63024, 64234, 9251133, 9251160) then		-- Gravity Bomb
		timerGravityBombCD:Stop()
		timerLightBombCD:Start(bombGap(self))
		if args:IsPlayer() then
			specWarnGravityBomb:Show()
			specWarnGravityBomb:Play("runout")
			yellGravityBomb:Yell()
			if self.Options.YellGravityBombCountdown then
				self:UnscheduleMethod("YellGravity")

				self:ScheduleMethod(3, "YellGravity", "6")
				self:ScheduleMethod(4, "YellGravity", "5")
				self:ScheduleMethod(5, "YellGravity", "4")
				self:ScheduleMethod(6, "YellGravity", "3")
				self:ScheduleMethod(7, "YellGravity", "2")
				self:ScheduleMethod(8, "YellGravity", "1")
				self:ScheduleMethod(9, "YellGravity", "Clear")
			end
		end
		if self.Options.SetIconOnGravityBombTarget then
			self:SetIcon(args.destName, 2)
		end
		warnGravityBomb:Show(args.destName)
		timerGravityBomb:Start(args.destName)
	elseif spellId == 63849 then	-- Exposed Heart
		self:SetStage(2)
		timerTympanicTantrumCD:Stop()
		timerTympanicTantrum:Stop()
		timerGravityBombCD:Stop()
		timerLightBombCD:Stop()
		timerHeart:Start()
	elseif args:IsSpellID(65737, 64193, 9251157, 9251203) then	-- Heartbreak (hard mode)
		self.vb.hardMode = true
		warnHardMode:Show()
	end
end

function mod:SPELL_AURA_REMOVED(args)
	if args:IsSpellID(63018, 65121) then	-- Light Bomb
		if self.Options.SetIconOnLightBombTarget then
			self:SetIcon(args.destName, 0)
		end
		if self.vb.hardMode then
			specWarnLifeSpark:Show()
			specWarnLifeSpark:Play("killmob")
		end
	elseif args:IsSpellID(63024, 64234, 9251133, 9251160) then	-- Gravity Bomb
		if self.Options.SetIconOnGravityBombTarget then
			self:SetIcon(args.destName, 0)
		end
		if args:IsPlayer() and self.Options.YellGravityBombCountdown then
            self:UnscheduleMethod("YellGravity")
            SendChatMessage("Clear", "SAY")
        end
	elseif args.spellId == 63849 then	-- Exposed Heart
		self:SetStage(1)
		timerHeart:Stop()
		timerTympanicTantrumCD:Start(64) -- heart closes (+4s), then tantrum 60s
		timerGravityBombCD:Start(4 + bombGap(self)) -- 10-15s after the 4s wake-up (5-10s in 25-player Heroic)
	end
end

function mod:SPELL_DAMAGE(_, _, _, destGUID, _, _, spellId)
	if (spellId == 46264 or spellId == 64208 or spellId == 64206) and destGUID == UnitGUID("player") and self:AntiSpam() then
		specWarnConsumption:Show()
		specWarnConsumption:Play("watchfeet")
	end
end
mod.SPELL_MISSED = mod.SPELL_DAMAGE
