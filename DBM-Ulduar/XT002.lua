local mod	= DBM:NewMod("XT002", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20221010223308")
mod:SetCreatureID(33293)
mod:SetUsedIcons(1, 2)

mod:RegisterCombat("combat")

mod:RegisterEvents(
	"CHAT_MSG_MONSTER_YELL"
)

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 62776 9251120",
	"SPELL_AURA_APPLIED 62775 63018 65121 63024 64234 63849 9251133 9251160",
	"SPELL_AURA_REMOVED 63018 65121 63024 64234 63849 9251133 9251160",
	"SPELL_DAMAGE 46264 64208 64206",
	"SPELL_MISSED 46264 64208 64206"
)

-- General
local enrageTimer					= mod:NewBerserkTimer(600)
local timerAchieve					= mod:NewAchievementTimer(205, 2937)

mod:AddRangeFrameOption(12, nil, true)
mod:AddBoolOption("YellGravityBombCountdown", true, "announce", nil, nil, nil, 64234)    
local tantrumCount = 0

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
local timerTympanicTantrumCD		= mod:NewCDTimer(60, 62776, "Tympanic Tantrum", nil, nil, 2, nil, DBM_COMMON_L.HEALER_ICON, true, 3) -- S3 FM Log review 2022/07/17 - " Tympanic Tantrum-62776-npc:33293 = pull:60.0/Stage 1/60.0, Stage 2/6.6, Stage 1/29.0, 35.9/64.9/71.5, 60.0, 60.0, 60.0, 60.1, 60.0", -- [1]

local timerLightBomb				= mod:NewTargetTimer(9, 65121, nil, nil, nil, 3)
local timerGravityBomb				= mod:NewTargetTimer(9, 64234, nil, nil, nil, 3)

mod:AddSetIconOption("SetIconOnLightBombTarget", 65121, true, true, {1})
mod:AddSetIconOption("SetIconOnGravityBombTarget", 64234, true, true, {2})
local XT002_YELL_PULL = "New toys? For me? I promise I won't break them this time!"
local XT002_YELL_PULL_Espaniol = "Prometo no romperlos esta vez!"
local XT002_YELL_PULL_Germany = "sie dieses Mal nicht zu zerbrechen!"
local XT002_YELL_PULL_Spanish = "esta vez no los romper"
local XT002_YELL_PULL_French = "je ne les casserai pas"
local XT002_YELL_PULL_Russia = "этот раз я их не поломаю"
local XT002_YELL_PULL_Korean =  "이번엔 진짜로 안 망가뜨릴게"           -- języki do startu walki, OnCombatStart robi bari na inne bossy
local XT002_YELL_PULL_Chinese = "吗？我保证这次不会把它们弄坏了"

-- Stage Two
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(2))
local timerHeart					= mod:NewCastTimer(30, 63849, nil, nil, nil, 6, nil, DBM_COMMON_L.DAMAGE_ICON)

-- Hard Mode
mod:AddTimerLine(DBM_COMMON_L.HEROIC_ICON..DBM_CORE_L.HARD_MODE)
local specWarnConsumption			= mod:NewSpecialWarningGTFO(64206, nil, nil, nil, 1, 8)--Hard mode void zone dropped by Gravity Bomb

function mod:OnCombatStart(delay)

end

function mod:OnCombatEnd()
	if self.Options.RangeFrame then
		DBM.RangeCheck:Hide()
	end
end

local function StartTantrumTimer(time, count)
    local timer = timerTympanicTantrumCD:Start(time)
    if timer then
        timer:SetText("Tympanic Tantrum (|cffffffff" .. count .. "|r)")
    end
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(62776, 9251120) then					-- Tympanic Tantrum (aoe damage + daze)
		tantrumCount = tantrumCount + 1
		specWarnTympanicTantrum:Show()
		specWarnTympanicTantrum:Play("aesoon")
		timerTympanicTantrumCast:Start()
		StartTantrumTimer(60, tantrumCount)
	end
end

function mod:YellGravity(msg)           -- Metoda wysy aj ca odliczanie na /say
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
		timerHeart:Start()
	end
end

function mod:SPELL_AURA_REMOVED(args)
	if args:IsSpellID(63018, 65121) then	-- Light Bomb
		if self.Options.SetIconOnLightBombTarget then
			self:SetIcon(args.destName, 0)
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
		StartTantrumTimer(64, tantrumCount)
	end
end

function mod:SPELL_DAMAGE(_, _, _, destGUID, _, _, spellId)
	if (spellId == 64208 or spellId == 46264 or spellId == 64206) and destGUID == UnitGUID("player") and self:AntiSpam() then
		specWarnConsumption:Show()
		specWarnConsumption:Play("watchfeet")
	end
end
mod.SPELL_MISSED = mod.SPELL_DAMAGE

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if not msg then return end
	if msg:find(XT002_YELL_PULL, 1, true) or msg:find(XT002_YELL_PULL_Espaniol, 1, true) or msg:find(XT002_YELL_PULL_Germany) or msg:find(XT002_YELL_PULL_Spanish) or msg:find(XT002_YELL_PULL_French) or msg:find(XT002_YELL_PULL_Russia) or msg:find(XT002_YELL_PULL_Korean) or msg:find(XT002_YELL_PULL_Chinese) then
		self:SetStage(1)
		tantrumCount = 1
		enrageTimer:Start()
		timerAchieve:Start()
		StartTantrumTimer(60, tantrumCount)
		if self.Options.RangeFrame then
			DBM.RangeCheck:Show(12)
		end
	end
end

if RaidBossEmoteFrame then
    local originalOnEvent = RaidBossEmoteFrame:GetScript("OnEvent")
    RaidBossEmoteFrame:SetScript("OnEvent", function(self, event, msg, ...)
        if mod:IsInCombat() and msg:find("cause the earth to quake") then
            return
        end
        
        if originalOnEvent then
            originalOnEvent(self, event, msg, ...)
        end
    end)
end