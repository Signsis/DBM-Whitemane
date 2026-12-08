local mod	= DBM:NewMod("FlameLeviathan", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202100300")

mod:SetCreatureID(33113)

mod:RegisterCombat("yell", L.YellPull)

mod:RegisterEventsInCombat(
	"SPELL_AURA_APPLIED 62396 62475 62374 62297 62399 64482 9251172 65075 9251191 65076 9251192 65077 9251193",
	"SPELL_AURA_APPLIED_DOSE 62399",
	"SPELL_AURA_REMOVED 62396 62374",
	"SPELL_SUMMON 62907",
	"CHAT_MSG_MONSTER_YELL"
)

local warnHodirsFury		= mod:NewTargetAnnounce(62297, 3)
local pursueTargetWarn		= mod:NewAnnounce("PursueWarn", 2, 62374)
local warnNextPursueSoon	= mod:NewAnnounce("warnNextPursueSoon", 3, 62374)
local warnOverload			= mod:NewAnnounce("warnOverload", 2, 62399)
local warnTowers			= mod:NewAnnounce("warnTowers", 1, 65075)

local warnSystemOverload	= mod:NewSpecialWarningSpell(62475)
local pursueSpecWarn		= mod:NewSpecialWarning("SpecialPursueWarnYou", nil, nil, 2, 4)
local warnWardofLife		= mod:NewSpecialWarning("warnWardofLife")

local timerSystemOverload	= mod:NewBuffActiveTimer(20, 62475, nil, nil, nil, 6)
local timerPursued			= mod:NewNextTimer(30, 62374)
local timerFlameVents		= mod:NewCastTimer(10, 62396, nil, nil, nil, 2, nil, DBM_COMMON_L.INTERRUPT_ICON)
local timerFlameVentsCD		= mod:NewCDTimer(20, 62396, nil, nil, nil, 2)
local timerNextWardOfLife	= mod:NewNextTimer(29, 62907, nil, nil, nil, 1)

-- Hard mode: one timer per tower still standing at the pull
local timerHodirsFury		= mod:NewNextTimer(20, 62533, nil, nil, nil, 2)
local timerFreyasWard		= mod:NewNextTimer(30, 62906, nil, nil, nil, 1)
local timerMimironsInferno	= mod:NewNextTimer(42, 62909, nil, nil, nil, 2)
local timerThorimsHammer	= mod:NewNextTimer(60, 62911, nil, nil, nil, 2)
local timerThorimsHammerCD	= mod:NewCDTimer(60, 62911, nil, nil, nil, 2) -- 60-120s

local guids = {}
local towerStarted = {}

-- overloaded circuits that shut the Leviathan down: 2 on 10 players, 4 on 25, blended in between
local function overloadsNeeded(self)
	if self:IsDifficulty("normal10", "heroic10") then
		return 2
	elseif self:IsDifficulty("heroic25") then
		return 4
	end
	return DBM:FlexCount(2, 4, self:GetFlexSize() or 25)
end

local function checkN(self)
	return self:CorrectFlexSizeFromHealth(33113, 23000000, 55000000)
end

local function delayTimer(timer, seconds, ...)
	if timer:IsStarted(...) then
		timer:AddTime(seconds, ...)
	end
end
local function buildGuidTable(self)
	table.wipe(guids)
	for uId in DBM:GetGroupMembers() do
		local name, server = GetUnitName(uId, true)
		local fullName = name .. (server and server ~= "" and ("-" .. server) or "")
		guids[UnitGUID(uId.."pet") or "none"] = fullName
	end
end

function mod:OnCombatStart(delay)
	buildGuidTable(self)
	self.vb.overloads = 0
	self.vb.towers = 0
	table.wipe(towerStarted)
	timerFlameVentsCD:Start(20-delay)
	if self:IsFlex() then
		self:Schedule(1.5, checkN, self)
	end
	self:Schedule(2, function()
		if self.vb.towers > 0 then
			warnTowers:Show(self.vb.towers)
		end
	end)
end

function mod:OnTimerRecovery()
	buildGuidTable(self)
end

function mod:SPELL_AURA_APPLIED(args)
	local spellId = args.spellId
	if spellId == 62396 then		-- Flame Vents
		timerFlameVents:Start()
		timerFlameVentsCD:Start()
	elseif spellId == 62475 then	-- Systems Shutdown / Overload
		self.vb.overloads = 0
		timerSystemOverload:Start()
		-- every pending ability waits out the 20s shutdown
		delayTimer(timerFlameVentsCD, 20)
		if timerFreyasWard:IsStarted() then
			delayTimer(timerNextWardOfLife, 20) -- the wards have not appeared yet
		end
		delayTimer(timerHodirsFury, 20)
		delayTimer(timerFreyasWard, 20)
		delayTimer(timerMimironsInferno, 20)
		delayTimer(timerThorimsHammer, 20)
		delayTimer(timerThorimsHammerCD, 20)
		timerPursued:Cancel()
		warnNextPursueSoon:Cancel()
		timerPursued:Start(20)
		warnNextPursueSoon:Schedule(15)
		warnSystemOverload:Show()
	elseif spellId == 62374 then	-- Pursued
		local target = guids[args.destGUID]
		warnNextPursueSoon:Schedule(25)
		timerPursued:Start()
		if target then
			pursueTargetWarn:Show(target)
			if target == UnitName("player") then
				pursueSpecWarn:Show()
			end
		end
	elseif spellId == 62297 then	-- Hodir's Fury (Person is frozen)
		local target = guids[args.destGUID]
		if target then
			warnHodirsFury:Show(target)
		end
	elseif spellId == 62399 then	-- Overload Circuit on the Leviathan
		if args:GetDestCreatureID() == 33113 then
			self.vb.overloads = self.vb.overloads + 1
			warnOverload:Show(self.vb.overloads, overloadsNeeded(self))
		end
	elseif args:GetDestCreatureID() == 33113 then	-- tower buffs of the towers still standing
		if args:IsSpellID(65077, 9251193) and not towerStarted.frost then
			towerStarted.frost = true
			self.vb.towers = self.vb.towers + 1
			timerHodirsFury:Start()
		elseif args:IsSpellID(64482, 9251172) and not towerStarted.life then
			towerStarted.life = true
			self.vb.towers = self.vb.towers + 1
			timerFreyasWard:Start()
			timerNextWardOfLife:Start(35) -- the wards summon 5s after they appear, then every 29s
		elseif args:IsSpellID(65075, 9251191) and not towerStarted.flames then
			towerStarted.flames = true
			self.vb.towers = self.vb.towers + 1
			timerMimironsInferno:Start()
		elseif args:IsSpellID(65076, 9251192) and not towerStarted.storms then
			towerStarted.storms = true
			self.vb.towers = self.vb.towers + 1
			timerThorimsHammer:Start()
		end
	end
end
mod.SPELL_AURA_APPLIED_DOSE = mod.SPELL_AURA_APPLIED

function mod:SPELL_AURA_REMOVED(args)
	local spellId = args.spellId
	if spellId == 62396 then
		timerFlameVents:Stop()
	elseif spellId == 62374 then	-- Pursued
		local target = guids[args.destGUID]
		timerPursued:Stop(target)
	end
end

function mod:SPELL_SUMMON(args)
	if args.spellId == 62907 and self:AntiSpam(3, 1) then		-- Ward of Life spawned (Creature id: 34275)
		warnWardofLife:Show()
		timerNextWardOfLife:Start()
	end
end

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if msg == L.YellThorimsHammer then
		timerThorimsHammer:Cancel()
		timerThorimsHammerCD:Start() -- 60-120s
	end
end
