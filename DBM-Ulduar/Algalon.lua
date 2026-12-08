local mod	= DBM:NewMod("Algalon", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202143000")
mod:SetCreatureID(32871)
mod:RegisterCombat("yell", L.YellPull)
-- Algalon never dies: at 3.5% he turns friendly and leaves the boss frame. The kill is read from that
-- boss frame drop at low health; Supermassive Fail (17 s later) and the outro yell (30 s later) are the
-- fallbacks, so the wipe check waits past the yell.
mod:SetWipeTime(35)

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 64584 64443 64487",
	"SPELL_CAST_SUCCESS 65108 64122 64598 62301",
	"SPELL_AURA_APPLIED 64412",
	"SPELL_AURA_APPLIED_DOSE 64412",
	"SPELL_AURA_REMOVED 64412",
	"SPELL_DAMAGE 65108 64122",
	"SPELL_MISSED 65108 64122",
	"CHAT_MSG_RAID_BOSS_EMOTE",
	"CHAT_MSG_MONSTER_YELL",
	"UNIT_SPELLCAST_SUCCEEDED boss1 target focus",
	"UNIT_HEALTH boss1",
	"INSTANCE_ENCOUNTER_ENGAGE_UNIT"
)

local warnPhase2				= mod:NewPhaseAnnounce(2, 2, nil, nil, nil, nil, nil, 2)
local warnPhase2Soon			= mod:NewPrePhaseAnnounce(2, 2)
local announcePreBigBang		= mod:NewPreWarnAnnounce(64584, 10, 3)
local announceBlackHole			= mod:NewSpellAnnounce(65108, 2)
local announcePhasePunch		= mod:NewStackAnnounce(64412, 4, nil, "Tank|Healer")

local specwarnStarLow			= mod:NewSpecialWarning("warnStarLow", "Tank|Healer", nil, nil, 1, 2)
local specWarnPhasePunch		= mod:NewSpecialWarningStack(64412, nil, 4, nil, nil, 1, 6)
local specWarnBigBang			= mod:NewSpecialWarningSpell(64584, nil, nil, nil, 3, 2)
local specWarnCosmicSmash		= mod:NewSpecialWarningDodge(64596, nil, nil, nil, 2, 2)

local timerNextBigBang			= mod:NewNextTimer(90.0, 64584, nil, nil, nil, 2) -- 90 s after the intro, then every 90.5 s
local timerBigBangCast			= mod:NewCastTimer(8, 64584, nil, nil, nil, 2, nil, DBM_COMMON_L.DEADLY_ICON)
local timerNextCollapsingStar	= mod:NewTimer(60, "NextCollapsingStar", "Interface\\Icons\\INV_Enchant_EssenceCosmicGreater", nil, nil, 2, DBM_COMMON_L.HEALER_ICON) -- first 16.5 s after the intro, then every 60 s
local timerNextConstellations	= mod:NewTimer(50, "NextConstellations", "Interface\\Icons\\Spell_Arcane_StarFire", nil, nil, 1) -- first 50.5 s after the intro, then every 50 s
local timerCDCosmicSmash		= mod:NewCDTimer(25.5, 64596, nil, nil, nil, 3, nil, nil, true) -- first 25 s after the intro, then every 25.5 s
local timerCastCosmicSmash		= mod:NewCastTimer(4.5, 64596)
local timerPhasePunch			= mod:NewTargetTimer(45, 64412, nil, "Tank", 2, 5, nil, DBM_COMMON_L.TANK_ICON)
local timerNextPhasePunch		= mod:NewNextTimer(15.5, 64412, nil, "Tank", 2, 5, nil, DBM_COMMON_L.TANK_ICON)
local enrageTimer				= mod:NewBerserkTimer(360) -- Ascend to the Heavens: 360 s after the intro, 300 s on Heroic

local warned_star = {}
local stars = {}
local stars_hp = {}
local star_num = 1
local lastAlgalonHP
mod.vb.ascended = false
mod.vb.warned_preP2 = false
mod.vb.collapsingStartCount = 0

local function ConstellationLoop(self)
	timerNextConstellations:Start(50)
	self:Schedule(50, ConstellationLoop, self)
end

local function PullStart(self)
	self:SetStage(1)
	stars = {}
	warned_star = {}
	stars_hp = {}
	star_num = 1
	lastAlgalonHP = nil
	self.vb.ascended = false
	self.vb.warned_preP2 = false
	self.vb.collapsingStartCount = 0
	timerNextCollapsingStar:Start(16.5)
	timerNextPhasePunch:Start(15.5)
	timerCDCosmicSmash:Start(25)
	timerNextConstellations:Start(50.5)
	self:Unschedule(ConstellationLoop)
	self:Schedule(50.5, ConstellationLoop, self)
	announcePreBigBang:Schedule(80)
	timerNextBigBang:Start(90)
	enrageTimer:Start(self:IsHeroic() and 300 or 360)
end

function mod:OnCombatEnd()
	self:Unschedule(ConstellationLoop)
	DBM.BossHealth:Clear()
end

function mod:SPELL_CAST_START(args)
	if args:IsSpellID(64584, 64443) then	-- Big Bang
		timerBigBangCast:Start()
		timerNextBigBang:Start(90.5)
		announcePreBigBang:Schedule(80.5)
		specWarnBigBang:Show()
		specWarnBigBang:Play("findshelter")
	elseif args.spellId == 64487 then	-- Ascend to the Heavens: the berserk wipe
		self.vb.ascended = true
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	if args:IsSpellID(65108, 64122) then	-- Black Hole Explosion
		announceBlackHole:Show()
	elseif args:IsSpellID(64598, 62301) then	-- Cosmic Smash
		timerCastCosmicSmash:Start()
		timerCDCosmicSmash:Start()
		specWarnCosmicSmash:Show()
		specWarnCosmicSmash:Play("watchstep")
	end
end

function mod:SPELL_AURA_APPLIED(args)
	if args.spellId == 64412 then
		timerNextPhasePunch:Start()
		local amount = args.amount or 1
		if args:IsPlayer() and amount >= 4 then
			specWarnPhasePunch:Show(args.amount)
			specWarnPhasePunch:Play("stackhigh")
		end
		timerPhasePunch:Start(args.destName)
		announcePhasePunch:Show(args.destName, amount)
	end
end
mod.SPELL_AURA_APPLIED_DOSE = mod.SPELL_AURA_APPLIED

function mod:SPELL_AURA_REMOVED(args)
	if args.spellId == 64412 then
		timerPhasePunch:Cancel(args.destName)
	end
end

function mod:SPELL_DAMAGE(sourceGUID, _, _, _, _, _, spellId)
	if (spellId == 65108 or spellId == 64122) and self:AntiSpam(2, spellId .. sourceGUID) then	-- Black Hole Explosion
		if stars[sourceGUID] then
			local id = stars[sourceGUID]
			DBM.BossHealth:RemoveBoss(id)
		else
			DBM.BossHealth:RemoveLowest()
		end
	end
end
mod.SPELL_MISSED = mod.SPELL_DAMAGE

function mod:CHAT_MSG_RAID_BOSS_EMOTE(msg)
	if msg == L.Emote_CollapsingStar or msg:find(L.Emote_CollapsingStar) then
		self.vb.collapsingStartCount = self.vb.collapsingStartCount + 1
		timerNextCollapsingStar:Start()
	end
end

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if msg == L.FirstPull or msg:find(L.FirstPull) then -- Hacky workaround to the first pull since its different
		timerNextCollapsingStar:Stop()
		timerNextConstellations:Stop()
		timerNextPhasePunch:Stop()
		self:Unschedule(ConstellationLoop)
		timerCDCosmicSmash:Stop()
		announcePreBigBang:Cancel()
		timerNextBigBang:Stop()
		enrageTimer:Stop()
		self:Schedule(8, PullStart, self)
	elseif msg == L.YellPull or msg:find(L.YellPull) then
		self:Schedule(8, PullStart, self)
	elseif msg == L.YellKill then
		DBM:EndCombat(self)
	elseif msg == L.Phase2 or msg:find(L.Phase2) then
		self:SetStage(2)
		self.vb.warned_preP2 = true
		timerNextCollapsingStar:Stop()
		timerNextConstellations:Stop()
		self:Unschedule(ConstellationLoop)
		warnPhase2:Show()
		warnPhase2:Play("ptwo")
		DBM.BossHealth:Clear()
		DBM.BossHealth:AddBoss(32871)
	end
end

function mod:UNIT_HEALTH(uId)
	local cid = self:GetUnitCreatureId(uId)
	local guid = UnitGUID(uId)
	if cid == 32871 and UnitHealthMax(uId) > 0 then
		lastAlgalonHP = UnitHealth(uId) / UnitHealthMax(uId)
	end
	if cid == 32871 and UnitHealth(uId) / UnitHealthMax(uId) <= 0.23 and not self.vb.warned_preP2 then
		self.vb.warned_preP2 = true
		warnPhase2Soon:Show()
	elseif cid == 32955 and UnitHealth(uId) / UnitHealthMax(uId) <= 0.25 and not warned_star[guid] then
		warned_star[guid] = true
		specwarnStarLow:Show()
	end
end

-- Supermassive Fail is sent to the client only in the outro (the pull's cast is triggered and never sent)
function mod:UNIT_SPELLCAST_SUCCEEDED(_, spellName)
	if (spellName == GetSpellInfo(65311) or spellName == GetSpellInfo(65256)) and self:IsInCombat() then
		DBM:EndCombat(self)
	end
end

local function anyoneAlive()
	for uId in DBM:GetGroupMembers() do
		if not UnitIsDeadOrGhost(uId) then
			return true
		end
	end
	return false
end

-- The win drops the boss frame at 3.5% (a stale reading up to 10% for a player phased out by a hole);
-- an evade drops it too, but only after the raid died or Ascend to the Heavens.
function mod:INSTANCE_ENCOUNTER_ENGAGE_UNIT()
	if UnitExists("boss1") or not lastAlgalonHP or lastAlgalonHP > 0.1 or self.vb.ascended then return end
	if anyoneAlive() then
		DBM:EndCombat(self)
	end
end

mod:RegisterOnUpdateHandler(function(self)
	if not self:IsInCombat() then return end
		for uId in DBM:GetGroupMembers() do
			local target = uId .."target"

			if self:GetUnitCreatureId(target) == 32955 then
				local targetGUID = UnitGUID(target)

				if not stars[targetGUID] then
					stars[targetGUID] = L.CollapsingStar .. " №" .. star_num
					do
						local last = 100
						local function getStarPercent()
							local trackingGUID = targetGUID

							for uId in DBM:GetGroupMembers() do
								local unitId = uId .. "target"
								if trackingGUID == UnitGUID(unitId) and mod:GetCIDFromGUID(trackingGUID) == 32955 then
									last = math.floor(UnitHealth(unitId)/UnitHealthMax(unitId) * 100)
									stars_hp[trackingGUID] = last
									if not warned_star[trackingGUID] and last < 25 then
										warned_star[trackingGUID] = true
										specwarnStarLow:Show()
										specwarnStarLow:Play("aesoon")
									end
									return last
								end
							end
							return stars_hp[trackingGUID]
						end
						DBM.BossHealth:AddBoss(getStarPercent, stars[targetGUID])
					end
					star_num = star_num + 1
				end
			end
		end
end, 0.1)
