local mod	= DBM:NewMod("Razorscale", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202100200")
mod:SetCreatureID(33186)

mod:RegisterCombat("combat_yell", L.YellAir, L.YellCommander)

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 63317 64021 9251136 9251153 63236 64016 64023",
	"SPELL_AURA_APPLIED 64771",
	"SPELL_AURA_APPLIED_DOSE 64771",
	"SPELL_DAMAGE 64733 64704 9251180 9251183",
	"SPELL_MISSED 64733 64704 9251180 9251183",
	"CHAT_MSG_MONSTER_YELL",
	"CHAT_MSG_RAID_BOSS_EMOTE",
	"UNIT_SPELLCAST_SUCCEEDED boss1"
)

-- General
local enrageTimer					= mod:NewBerserkTimer(720)

-- Stage One
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(1))
local warnTurretsReadySoon			= mod:NewAnnounce("warnTurretsReadySoon", 1, 48642)
local warnTurretsReady				= mod:NewAnnounce("warnTurretsReady", 3, 48642)
local warnDevouringFlame			= mod:NewTargetAnnounce(63236, 2, nil, false)--Very spammy, requires turning on AND disabling target filter. Power user setting

local specWarnDevouringFlame		= mod:NewSpecialWarningMove(64733, nil, nil, nil, 1, 2)
local specWarnDevouringFlameYou		= mod:NewSpecialWarningYou(64733, false, nil, nil, 1, 2)
local specWarnDevouringFlameNear	= mod:NewSpecialWarningClose(64733, false, nil, nil, 1, 2)
local yellDevouringFlame			= mod:NewYell(64733)

local timerTurret1					= mod:NewTimer(53, "timerTurret1", 48642, nil, nil, 5, DBM_COMMON_L.IMPORTANT_ICON)
local timerTurret2					= mod:NewTimer(73, "timerTurret2", 48642, nil, nil, 5, DBM_COMMON_L.IMPORTANT_ICON)
local timerTurret3					= mod:NewTimer(93, "timerTurret3", 48642, nil, nil, 5, DBM_COMMON_L.IMPORTANT_ICON)
local timerTurret4					= mod:NewTimer(113, "timerTurret4", 48642, nil, nil, 5, DBM_COMMON_L.IMPORTANT_ICON)
local timerAdds						= mod:NewTimer(40, "timerAdds", 62899, nil, nil, 1)
local timerDevouringFlameCD			= mod:NewCDTimer(6, 63236, nil, nil, nil, 3, nil, nil, true)

-- Stage Two
mod:AddTimerLine(DBM_CORE_L.SCENARIO_STAGE:format(2))
local warnFuseArmor					= mod:NewStackAnnounce(64771, 2, nil, "Tank")

local specWarnFuseArmor				= mod:NewSpecialWarningStack(64771, nil, 2, nil, nil, 1, 6)
local specWarnFuseArmorOther		= mod:NewSpecialWarningTaunt(64771, nil, nil, nil, 1, 2)

local timerDeepBreathCooldown		= mod:NewCDTimer(15, 64021, nil, nil, nil, 5, nil, nil, true) -- 15-18s
local timerDeepBreathCast			= mod:NewCastTimer(2.5, 64021)
local timerGrounded					= mod:NewTimer(36.5, "timerGrounded", nil, nil, nil, 6)
local timerFuseArmorCD				= mod:NewCDTimer(10, 64771, nil, "Tank", nil, 5, nil, DBM_COMMON_L.TANK_ICON, true) -- 10-15s
local timerFlameBuffetCD			= mod:NewCDTimer(10, 64016, nil, nil, nil, 2, nil, nil, true) -- 10-15s

mod:GroupSpells(63236, 64733) -- Devouring Flame (cast and damage)

local combattime = 0
local isGrounded = false
local permaGround = false
local turretLarge = false

-- four harpoons in 25-player Heroic and in Normal from 18 players, two otherwise
local function isLarge(self)
	if self:IsDifficulty("heroic25") then
		return true
	elseif self:IsDifficulty("heroic10", "normal10") then
		return false
	end
	return (self:GetFlexSize() or 25) >= 18
end

local function startTurrets(self, delay)
	turretLarge = isLarge(self)
	warnTurretsReadySoon:Cancel()
	warnTurretsReady:Cancel()
	if turretLarge then
		warnTurretsReadySoon:Schedule(93-delay)
		warnTurretsReady:Schedule(113-delay)
		timerTurret1:Start(-delay) -- 53
		timerTurret2:Start(-delay) -- 73
		timerTurret3:Start(-delay) -- 93
		timerTurret4:Start(-delay) -- 113
	else
		warnTurretsReadySoon:Schedule(51.8-delay)
		warnTurretsReady:Schedule(71.8-delay)
		timerTurret1:Start(51.8-delay)
		timerTurret2:Start(71.8-delay)
	end
end

local function checkN(self)
	local n = self:CorrectFlexSizeFromHealth(33186, 3560000, 10000000)
	if n and not isGrounded and not permaGround and isLarge(self) ~= turretLarge then
		startTurrets(self, GetTime() - combattime)
	end
end

function mod:FlameTarget(targetname)
	if not targetname then return end
	if targetname == UnitName("player") then
		specWarnDevouringFlameYou:Show()
		specWarnDevouringFlameYou:Play("targetyou")
		yellDevouringFlame:Yell()
	elseif self:CheckNearby(11, targetname) then
		specWarnDevouringFlameNear:Show(targetname)
		specWarnDevouringFlameNear:Play("runaway")
	else
		warnDevouringFlame:Show(targetname)
	end
end

function mod:OnCombatStart(delay)
	self:SetStage(1)
	isGrounded = false
	permaGround = false
	if self:IsHeroic() then
		enrageTimer:Start(420-delay)
	else
		enrageTimer:Start(-delay)
	end
	combattime = GetTime() - delay
	startTurrets(self, delay)
	timerAdds:Start(6-delay)
	timerDevouringFlameCD:Start(9-delay)
	if self:IsFlex() then
		self:Schedule(1.5, checkN, self)
	end
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(63317, 64021, 9251136, 9251153) then	-- Flame Breath
		timerDeepBreathCast:Start()
		if permaGround then
			timerDeepBreathCooldown:Start()
			-- a Devouring Flame due within 3.5s waits until 4.5s after the breath
			if timerDevouringFlameCD:GetRemaining() < 3.5 then
				timerDevouringFlameCD:Start(4.5)
			end
		end
	elseif args.spellId == 63236 then
		timerDevouringFlameCD:Start(permaGround and 10 or 6)
		self:BossTargetScanner(args.sourceGUID, "FlameTarget", 0.1, 12)
	elseif args:IsSpellID(64016, 64023) then	-- Flame Buffet
		timerFlameBuffetCD:Start()
	end
end

function mod:SPELL_AURA_APPLIED(args)
	if args.spellId == 64771 then		-- Fuse Armor
		local amount = args.amount or 1
		if amount >= 2 then
			if args:IsPlayer() then
				specWarnFuseArmor:Show(args.amount)
				specWarnFuseArmor:Play("stackhigh")
			else
				local _, _, _, _, _, _, expireTime = DBM:UnitDebuff("player", args.spellName)
				local remaining
				if expireTime then
					remaining = expireTime-GetTime()
				end
				if not UnitIsDeadOrGhost("player") and (not remaining or remaining and remaining < 12) then
					specWarnFuseArmorOther:Show(args.destName)
					specWarnFuseArmorOther:Play("tauntboss")
				else
					warnFuseArmor:Show(args.destName, amount)
				end
			end
		else
			warnFuseArmor:Show(args.destName, amount)
		end
	end
end
mod.SPELL_AURA_APPLIED_DOSE = mod.SPELL_AURA_APPLIED

function mod:SPELL_DAMAGE(_, _, _, destGUID, _, _, spellId)
	if (spellId == 64733 or spellId == 64704 or spellId == 9251180 or spellId == 9251183) and destGUID == UnitGUID("player") and self:AntiSpam() then
		specWarnDevouringFlame:Show()
		specWarnDevouringFlame:Play("runaway")
	end
end
mod.SPELL_MISSED = mod.SPELL_DAMAGE

function mod:CHAT_MSG_RAID_BOSS_EMOTE(emote)
	if emote == L.EmotePhase2 or emote:find(L.EmotePhase2) then
		-- phase2
		self:SetStage(2)
		isGrounded = true
		permaGround = true
		timerTurret1:Stop()
		timerTurret2:Stop()
		timerTurret3:Stop()
		timerTurret4:Stop()
		timerGrounded:Stop()
		timerAdds:Stop()
		timerDeepBreathCooldown:Stop()
		timerDevouringFlameCD:Stop()
		warnTurretsReadySoon:Cancel()
		warnTurretsReady:Cancel()
		timerFuseArmorCD:Start(15)
		timerDeepBreathCooldown:Start(18) -- 18s, then 15-18s
		timerDevouringFlameCD:Start(22) -- 22s, then 10-12s
		timerFlameBuffetCD:Start(10) -- 10-15s
	end
end

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if isGrounded and (msg == L.YellAir or msg == L.YellAir2) and GetTime() - combattime > 30 then
		isGrounded = false
		timerDeepBreathCooldown:Stop()
		startTurrets(self, 0)
		timerAdds:Start(12) -- she takes off with the yell and is back in the air about 6s later
		timerDevouringFlameCD:Start(15)
	elseif msg == L.YellGround then
		timerGrounded:Start()
		timerDeepBreathCooldown:Start(30) -- the breath that ends the ground phase
		timerAdds:Stop()
		timerDevouringFlameCD:Stop()
		isGrounded = true
	end
end

function mod:UNIT_SPELLCAST_SUCCEEDED(_, spellName)
	if spellName == GetSpellInfo(64821) then--Fuse Armor
		timerFuseArmorCD:Start()
	end
end
