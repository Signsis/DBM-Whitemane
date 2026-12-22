local mod	= DBM:NewMod("Kologarn", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202141000")
mod:SetCreatureID(32930)
mod:SetUsedIcons(5, 6, 7, 8)

mod:RegisterCombat("combat")

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 63573 64006",
	"SPELL_CAST_SUCCESS 63356 64003 62166 63981 63783 63982 63343 63701",
	"SPELL_SUMMON 63343 63701",
	"SPELL_AURA_APPLIED 64290 64292 9251161 9251162 64002 63355 9251202 9251138",
	"SPELL_AURA_APPLIED_DOSE 64002 63355 9251202 9251138",
	"SPELL_AURA_REMOVED 64290 64292 9251161 9251162",
	"SPELL_DAMAGE 63783 63982",
	"SPELL_MISSED 63783 63982",
	"CHAT_MSG_RAID_BOSS_EMOTE",
	"CHAT_MSG_MONSTER_YELL",
	"UNIT_SPELLCAST_SUCCEEDED boss1",
	"CHAT_MSG_RAID_BOSS_WHISPER",
	"CHAT_MSG_SAY"
)

mod:SetBossHealthInfo(
	32930, L.Health_Body,
	32934, L.Health_Right_Arm,
	32933, L.Health_Left_Arm
)

-- General
local timerTimeForDisarmed		= mod:NewTimer(10, "achievementDisarmed")	-- 10 HC / 12 nonHC

--NOTE: Two crunch armors are setup to appear in gui twice on purpose, because they are very different mechanically. One is meant to be ignored and one is meant to be tank swap
-- Kologarn
mod:AddTimerLine(L.name)
local warnCrunchArmor			= mod:NewStackAnnounce(64002, 2, nil, "Tank|Healer")

local specWarnCrunchArmor2		= mod:NewSpecialWarningStack(64002, nil, 2, nil, 2, 1, 6)
local specWarnEyebeam			= mod:NewSpecialWarningRun(63346, nil, nil, nil, 4, 2)
local yellBeam					= mod:NewYell(63346)

local timerCrunch10				= mod:NewTargetTimer(6, 63355)
local timerNextSmash			= mod:NewCDTimer(16, 64003, nil, "Tank", nil, 5, nil, DBM_COMMON_L.TANK_ICON, true) -- the next arm attack comes 6 s after a smash, 10 s after a grip, 12 s after a shockwave, picked at random, never the same twice in a row
local timerNextEyebeam			= mod:NewCDTimer(25, 63346, "Focused Eyebeam CD", nil, nil, 3, nil, nil, true) -- 25-30 s

mod:AddSetIconOption("SetIconOnEyebeamTarget", 63346, true, false, {8})

-- Right Arm
mod:AddTimerLine(L.Health_Right_Arm)
local warnGrip					= mod:NewTargetNoFilterAnnounce(64292, 2)

local timerNextGrip				= mod:NewCDTimer(16, 62166, "Stone Grip CD", nil, nil, 3, nil, nil, true) -- 16 s at the earliest
local timerRespawnRightArm		= mod:NewTimer(45, "timerRightArm", nil, nil, nil, 1)

mod:AddSetIconOption("SetIconOnGripTarget", 64292, true, false, {7, 6, 5})

-- Left Arm
mod:AddTimerLine(L.Health_Left_Arm)
local timerNextShockwave		= mod:NewCDTimer(18, 63982, "Shockwave CD", nil, nil, 2, nil, nil, true) -- 18 s at the earliest
local timerRespawnLeftArm		= mod:NewTimer(45, "timerLeftArm", nil, nil, nil, 1)

-- 5/23 00:33:48.648  SPELL_AURA_APPLIED,0x0000000000000000,nil,0x80000000,0x0480000001860FAC,"Hâzzad",0x4000512,63355,"Crunch Armor",0x1,DEBUFF
-- 6/3 21:41:56.140 UNIT_DIED,0x0000000000000000,nil,0x80000000,0xF1500080A60274A0,"Rechter Arm",0xa48

mod:GroupSpells(64292, 62166) -- Stone Grip aura and cast

mod.vb.disarmActive = false
mod.vb.leftArm = true
mod.vb.rightArm = true
local gripTargets = {}

local function armReset(self)
	self.vb.disarmActive = false
end

local function leftArmBack(self)
	self.vb.leftArm = true
end

local function rightArmBack(self)
	self.vb.rightArm = true
end

local armAttackGap = {smash = 6, grip = 10, sweep = 12}

local function timerNextEyebeamtimerbar(time)
    timerNextEyebeam:Stop()
    local timer = timerNextEyebeam:Start(time)
    if timer then
        timer:SetText("Focused Eyebeam CD")
        timer:SetColor({r = 0.25, g = 0.55, b = 1})    -- niebieski kolor bara
    end
end

-- Starts every arm attack that can come next at the known gap, and the one just used at the soonest it can come again
local function armAttack(self, kind)
	local gap = armAttackGap[kind]
	local soonest
	local available = {smash = true, grip = self.vb.rightArm, sweep = self.vb.leftArm}
	for other, otherGap in pairs(armAttackGap) do
		if other ~= kind and available[other] and (not soonest or otherGap < soonest) then
			soonest = otherGap
		end
	end
	local timers = {smash = timerNextSmash, grip = timerNextGrip, sweep = timerNextShockwave}
	for other, timer in pairs(timers) do
		if other == kind then
			timer:Start(gap + (soonest or gap))
		elseif available[other] then
			timer:Start(gap)
		end
	end
end

local function GripAnnounce(self)
	warnGrip:Show(table.concat(gripTargets, "<, >"))
	table.wipe(gripTargets)
end

function mod:OnCombatStart(delay)
	self.vb.disarmActive = false
	self.vb.leftArm = true
	self.vb.rightArm = true
	table.wipe(gripTargets)
	timerNextSmash:Start(10-delay) -- first arm attack, one of smash, grip and shockwave
	timerNextShockwave:Start(10-delay)
	timerNextGrip:Start(10-delay)
	timerNextEyebeamtimerbar(25-delay)
end

local crunchDurations = {
	[63355] = 20,
	[64002] = 45,
	[9251138] = 20,
	[9251202] = 45,
}

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(63573, 64006) then -- One-Armed Overhead Smash
		armAttack(self, "smash")
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	if args:IsSpellID(63356, 64003) then -- Overhead Smash
		armAttack(self, "smash")
	elseif args:IsSpellID(62166, 63981) then -- Stone Grip
		armAttack(self, "grip")
	elseif args:IsSpellID(63783, 63982) then -- Shockwave
		if self:AntiSpam(3, "sweep") then
			armAttack(self, "sweep")
		end
	elseif args:IsSpellID(63343, 63701) and self:AntiSpam(5, "eyebeam") then -- Focused Eyebeam summons
		timerNextEyebeam:Start()
	end
end
mod.SPELL_SUMMON = mod.SPELL_CAST_SUCCESS

function mod:SPELL_AURA_APPLIED(args)
	if args:IsSpellID(64290, 64292, 9251161, 9251162) then
		if self.Options.SetIconOnGripTarget then
			self:SetIcon(args.destName, 8 - #gripTargets, 10)
		end
		table.insert(gripTargets, args.destName)
		self:Unschedule(GripAnnounce)
		if #gripTargets >= 3 then
			GripAnnounce(self)
		else
			self:Schedule(0.3, GripAnnounce, self)
		end
	elseif args:IsSpellID(64002, 63355, 9251202, 9251138) then	-- Crunch Armor
		local amount = args.amount or 1
		if amount >= 2 then
			if args:IsPlayer() then
				specWarnCrunchArmor2:Show(amount)
				specWarnCrunchArmor2:Play("stackhigh")
			else
				warnCrunchArmor:Show(args.destName, amount)
			end
		else
			warnCrunchArmor:Show(args.destName, amount)
		end
		timerCrunch10:Start(crunchDurations[args.spellId] or 20, args.destName)
	end
end
mod.SPELL_AURA_APPLIED_DOSE = mod.SPELL_AURA_APPLIED

function mod:SPELL_AURA_REMOVED(args)
	if args:IsSpellID(64290, 64292, 9251161, 9251162) then
		self:SetIcon(args.destName, 0)
	end
end

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if msg == L.Yell_Trigger_arm_right or msg:find(L.Yell_Trigger_arm_right) then 		-- right arm
		timerRespawnRightArm:Start()
		timerNextGrip:Cancel()
		self.vb.rightArm = false
		self:Unschedule(rightArmBack)
		self:Schedule(45, rightArmBack, self)
		if not self.vb.leftArm then
			timerNextSmash:Cancel()
		end
		if not self.vb.disarmActive then
			self.vb.disarmActive = true
			if self:IsDifficulty("normal10", "heroic10") then
				timerTimeForDisarmed:Start(12)
				self:Schedule(12, armReset, self)
			else
				timerTimeForDisarmed:Start()
				self:Schedule(10, armReset, self)
			end
		end
	elseif msg == L.Yell_Trigger_arm_left or msg:find(L.Yell_Trigger_arm_left) then		-- left arm
		timerRespawnLeftArm:Start()
		timerNextShockwave:Cancel()
		self.vb.leftArm = false
		self:Unschedule(leftArmBack)
		self:Schedule(45, leftArmBack, self)
		if not self.vb.rightArm then
			timerNextSmash:Cancel()
		end
		if not self.vb.disarmActive then
			self.vb.disarmActive = true
			if self:IsDifficulty("normal10", "heroic10") then
				timerTimeForDisarmed:Start(12)
				self:Schedule(12, armReset, self)
			else
				timerTimeForDisarmed:Start()
				self:Schedule(10, armReset, self)
			end
		end
	end
end

function mod:CHAT_MSG_RAID_BOSS_WHISPER(msg, _, _, _, target)
	if msg == L.FocusedEyebeam or msg:find(L.FocusedEyebeam) then
		if self:AntiSpam(5, "eyebeam") then
			timerNextEyebeam:Start()
		end
		specWarnEyebeam:Show()
		specWarnEyebeam:Play("justrun")
		specWarnEyebeam:ScheduleVoice(1, "keepmove")
		yellBeam:Yell()
	end
end

function mod:SPELL_DAMAGE(_, _, _, destGUID, destName, _, spellId)
	if (spellId == 63982 or spellId == 63783) and self:AntiSpam(3, "sweep") then
		armAttack(self, "sweep")
	end
end
mod.SPELL_MISSED = mod.SPELL_DAMAGE

function mod:UNIT_SPELLCAST_SUCCEEDED(_, spellName)
	if spellName == GetSpellInfo(63726) then -- Pacify Self (End Combat, since there isn't a UNIT_DIED for OnMobKill to run)
		DBM:EndCombat(self)
	end
end

function mod:CHAT_MSG_SAY(msg)
	if not mod:IsInCombat() then return end
	if type(msg) == "string" and msg:find("Focused Eyebeam on", 1, true) then
		if self:AntiSpam(5, "eyebeam_say") then
			timerNextEyebeamtimerbar(25)
		end
	end
end