local mod	= DBM:NewMod("Mimiron", "DBM-Ulduar")
local L		= mod:GetLocalizedStrings()

mod:SetRevision("20261202120000")
mod:SetCreatureID(33432)
mod:SetUsedIcons(1, 2, 3, 4, 5, 6, 7, 8)

mod:RegisterCombat("yell", L.YellPull, L.YellPullAlt)
mod:RegisterCombat("yell", L.YellHardPull)
mod:RegisterKill("yell", L.YellKilled)

mod:RegisterEvents(
	"CHAT_MSG_MONSTER_YELL"
)

mod:RegisterEventsInCombat(
	"SPELL_CAST_START 63631 64529 62997 9251129 9251173 64623 64383 9251164 63811",
	"SPELL_CAST_SUCCESS 63027 63414 65192 63036 9251135",
	"SPELL_AURA_APPLIED 63666 65026 64529 62997 9251129 9251173",
	"SPELL_AURA_REMOVED 63666 65026",
	"SPELL_SUMMON 63811",
	"UNIT_SPELLCAST_CHANNEL_STOP boss1 boss2 boss3 boss4",
	"UNIT_SPELLCAST_SUCCEEDED boss1 boss2 boss3",
	"CHAT_MSG_LOOT"
)

local blastWarn					= mod:NewTargetAnnounce(64529, 4)
local shellWarn					= mod:NewTargetAnnounce(63666, 2)
local lootannounce				= mod:NewAnnounce("MagneticCore", 1, 64444)
local warnBombSpawn				= mod:NewAnnounce("WarnBombSpawn", 3, 63811)
local warnFlamesSoon			= mod:NewSoonAnnounce(64566, 1)

local specWarnShockBlast		= mod:NewSpecialWarningRun(63631, nil, nil, nil, 4, 2)
local specWarnRocketStrike		= mod:NewSpecialWarningDodge(64402, nil, nil, nil, 2, 2)
local specWarnDarkGlare			= mod:NewSpecialWarningDodge(63293, nil, nil, nil, 3, 2)
local specWarnPlasmaBlast		= mod:NewSpecialWarningDefensive(64529, nil, nil, nil, 1, 2)
local specWarnFrostBomb			= mod:NewSpecialWarningDodge(64623, nil, nil, nil, 1, 2)

local timerEnrage 				= mod:NewBerserkTimer(600)
local timerHardmode				= mod:NewTimer(600, "TimerHardmode", 64582)
local timerP1					= mod:NewTimer(8, "TimeToPhase1", nil, nil, nil, 6)
local timerP1toP2				= mod:NewTimer(39.75, "TimeToPhase2", nil, nil, nil, 6)
local timerP2toP3				= mod:NewTimer(17, "TimeToPhase3", nil, nil, nil, 6)
local timerP3toP4				= mod:NewTimer(27, "TimeToPhase4", nil, nil, nil, 6)
local timerProximityMines		= mod:NewCDTimer(30, 63027, "Proximity Mines CD", nil, nil, 3, nil, nil, true)
local timerShockBlast			= mod:NewCastTimer(4, 63631, nil, nil, nil, 2)
local timerRocketStrikeCD		= mod:NewCDTimer(25, 63036, nil, nil, nil, 3)
local timerSpinUp				= mod:NewCastTimer(4, 63414, nil, nil, nil, 3, nil, DBM_CORE_L.DEADLY_ICON)
local timerDarkGlareCast		= mod:NewCastTimer(10, 63274, nil, nil, nil, 3, nil, DBM_CORE_L.DEADLY_ICON)
local timerNextDarkGlare		= mod:NewNextTimer(31.5, 63414, nil, nil, nil, 3, nil, DBM_CORE_L.DEADLY_ICON)
local timerNextShockblast		= mod:NewNextTimer(30, 63631, "Shock Blast CD", nil, nil, 2, nil, nil, true)
local timerPlasmaBlastCD		= mod:NewCDTimer(45, 64529, nil, "Tank|Healer", 2, 5)
local timerShell				= mod:NewBuffActiveTimer(6, 63666, nil, "Healer", 2, 5, nil, DBM_CORE_L.HEALER_ICON)
local timerNextFlameSuppressant	= mod:NewNextTimer(60, 64570, "Flame Suppressant CD", nil, nil, 3)
local timerNextFlameSuppressantP2	= mod:NewCDTimer(5, 65192, "Flame Suppressant CD", nil, nil, 3, nil, nil, true) -- 5-15
local timerNextFlames			= mod:NewNextTimer(30, 64566, "Flames CD", nil, nil, nil, nil, nil, true)
local timerNextFrostBomb		= mod:NewCDTimer(30, 64623, "Frost Bomb CD", nil, nil, 3, nil, DBM_CORE_L.HEROIC_ICON, true) -- 30-35
local timerBombExplosion		= mod:NewCastTimer(15, 65333, nil, nil, nil, 3)
local timerBombBotSpawn			= mod:NewCDTimer(15, 63811, "Bomb Bot CD", nil, nil, nil, nil, nil, true)
local timerSelfRepair			= mod:NewCastSourceTimer(15, 64383, nil, nil, nil, 7, nil, DBM_COMMON_L.IMPORTANT_ICON)

mod:AddBoolOption("AutoChangeLootToFFA", true)
mod:AddSetIconOption("SetIconOnNapalm", 65026, false, false, {1, 2, 3, 4, 5, 6, 7})
mod:AddSetIconOption("SetIconOnPlasmaBlast", 64529, false, false, {8})
mod:AddRangeFrameOption("6")

local lootmethod, _, masterlooterRaidID
mod.vb.hardmode = false
mod.vb.napalmShellIcon = 7
local spinningUp = DBM:GetSpellInfo(63414)
local lastSpinUp = 0
mod.vb.is_spinningUp = false
local napalmShellTargets = {}

local function NextFrostBombtimerbar(time)         -- to jest do koloru bara frost bomby
    timerNextFrostBomb:Stop()
    local timer = timerNextFrostBomb:Start(time)
    if timer then
        timer:SetText("Frost Bomb CD")
        timer:SetColor({r = 0.25, g = 0.55, b = 1})    -- niebieski
    end
end

local function TimerBombExplosiontimerbar(time)     -- to jest do koloru bara exploaion
    timerBombExplosion:Stop()
    local timer = timerBombExplosion:Start(time)
    if timer then
        timer:SetText("Explosion")
        timer:SetColor({r = 0.25, g = 0.55, b = 1})
    end
end

local function ResetRange(self)
	if self.Options.RangeFrame then
		DBM.RangeCheck:DisableBossMode()
	end
end

local function Flames(self)	-- Flames
	timerNextFlames:Start()
	self:Schedule(30, Flames, self)
	warnFlamesSoon:Schedule(20)
end

local function warnNapalmShellTargets(self)
	shellWarn:Show(table.concat(napalmShellTargets, "<, >"))
	table.wipe(napalmShellTargets)
	self.vb.napalmShellIcon = 7
end

local function show_warning_for_spinup(self)
	if self.vb.is_spinningUp then
		specWarnDarkGlare:Show()
		specWarnDarkGlare:Play("watchstep")
		specWarnDarkGlare:ScheduleVoice(1, "keepmove")
	end
end


-- Bomb Bot comes every 15 s, later while the unit is casting; a cast skipped under Magnetic Core keeps the cycle
local function BombBotSkipped(self)
	if self.vb.phase == 3 then
		timerBombBotSpawn:Start(11.5)
		self:Schedule(15, BombBotSkipped, self)
	end
end

local function NextPhase(self)
	self:SetStage(0)
	if self.vb.phase == 1 then
		if self.Options.HealthFrame then
			DBM.BossHealth:Clear()
			DBM.BossHealth:AddBoss(33432, L.MobPhase1)
		end
	elseif self.vb.phase == 2 then
		timerNextShockblast:Stop()
		timerProximityMines:Stop()
		timerPlasmaBlastCD:Stop()
		timerNextFlameSuppressant:Stop()
		timerP1toP2:Start()
		timerNextDarkGlare:Start(69.75)
		timerRocketStrikeCD:Start(55.75)
		if self.Options.HealthFrame then
			DBM.BossHealth:Clear()
			DBM.BossHealth:AddBoss(33651, L.MobPhase2)
		end
		if self.Options.RangeFrame then
			DBM.RangeCheck:Hide()
		end
		if self.vb.hardmode then
            NextFrostBombtimerbar(40.75)
            timerNextFlameSuppressantP2:Start(46.75)
        end
	elseif self.vb.phase == 3 then
		if self.Options.AutoChangeLootToFFA and DBM:GetRaidRank() == 2 then
			SetLootMethod("freeforall")
		end
		timerDarkGlareCast:Cancel()
		timerNextDarkGlare:Cancel()
		timerNextFrostBomb:Cancel()
		timerNextFlameSuppressantP2:Cancel()
		timerP2toP3:Start()
		timerBombBotSpawn:Start(32)
		self:Schedule(35.5, BombBotSkipped, self)
		if self.Options.HealthFrame then
			DBM.BossHealth:Clear()
			DBM.BossHealth:AddBoss(33670, L.MobPhase3)
		end
	elseif self.vb.phase == 4 then
		if self.Options.AutoChangeLootToFFA and DBM:GetRaidRank() == 2 then
			if masterlooterRaidID then
				SetLootMethod(lootmethod, "raid"..masterlooterRaidID)
			else
				SetLootMethod(lootmethod)
			end
		end
		timerBombBotSpawn:Cancel()
		self:Unschedule(BombBotSkipped)
		timerP3toP4:Start(26.8)
		timerProximityMines:Start(32.8)
		timerNextShockblast:Start(56.8)
		timerNextDarkGlare:Start(71.8)
		timerRocketStrikeCD:Start(42.8)
		if self.Options.HealthFrame then
			DBM.BossHealth:Show(L.name)
			DBM.BossHealth:AddBoss(33670, L.MobPhase3)
			DBM.BossHealth:AddBoss(33651, L.MobPhase2)
			DBM.BossHealth:AddBoss(33432, L.MobPhase1)
		end
		if self.vb.hardmode then
            NextFrostBombtimerbar(27.8)
        end
	end
end

function mod:OnCombatStart(delay)
	self.vb.phase = 0
	self.vb.hardmode = false
	if self:IsDifficulty("heroic10", "heroic25") then
		timerEnrage:Start(480-delay)
	else
		timerEnrage:Start(-delay)
	end
	timerP1:Start()
	-- Plasma Blast (3 s cast, 6 s channel) holds the first Shock Blast back
	timerNextShockblast:Start(32-delay)
	timerProximityMines:Start(14-delay)
	self.vb.is_spinningUp = false
	self.vb.napalmShellIcon = 7
	table.wipe(napalmShellTargets)
	self:SetWipeTime(20)
	NextPhase(self)
	timerPlasmaBlastCD:Start(23-delay)
	if DBM:GetRaidRank() == 2 then
		lootmethod, _, masterlooterRaidID = GetLootMethod()
	end
	if self.Options.RangeFrame then
		DBM.RangeCheck:Show(6)
	end
end

function mod:OnCombatEnd()
	timerNextShockblast:Stop()
	timerBombBotSpawn:Cancel()
	self:Unschedule(BombBotSkipped)
	self:Unschedule(Flames)
	if self.Options.HealthFrame then
		DBM.BossHealth:Hide()
	end
	if self.Options.RangeFrame then
		DBM.RangeCheck:Hide()
	end
	if self.Options.AutoChangeLootToFFA and DBM:GetRaidRank() == 2 then
		if masterlooterRaidID then
			SetLootMethod(lootmethod, "raid"..masterlooterRaidID)
		else
			SetLootMethod(lootmethod)
		end
	end
end

function mod:SPELL_CAST_START(args)
	local spellId = args.spellId
	if spellId == 63631 then -- Shock Blast
		specWarnShockBlast:Show()
		specWarnShockBlast:Play("runout")
		timerShockBlast:Start()
		timerNextShockblast:Start()
		timerProximityMines:Start(10)
		if self.Options.RangeFrame then
			DBM.RangeCheck:SetBossRange(15, self:GetBossUnitByCreatureId(33432))
			self:Schedule(4.5, ResetRange, self)
		end
	elseif args:IsSpellID(64529, 62997, 9251129, 9251173) then	-- Plasma Blast
		local tanking, status = UnitDetailedThreatSituation("player", "boss1")--Change boss unitID if it's not boss 1
		if tanking or (status == 3) then
			specWarnPlasmaBlast:Play("defensive")
		end
		specWarnPlasmaBlast:Show()
		timerPlasmaBlastCD:Start()
	elseif spellId == 64623 then	-- Frost Bomb
		specWarnFrostBomb:Show()
		specWarnFrostBomb:Play("bombsoon")
		TimerBombExplosiontimerbar(15)
		timerNextFrostBomb:Start()
	elseif spellId == 64383 or spellId == 9251164 then -- Self Repair (phase 4)
		if spellId == 9251164 or self:IsDifficulty("heroic10", "heroic25") then
			timerSelfRepair:Start(10, args.sourceName)
		else
			timerSelfRepair:Start(args.sourceName)
		end
	elseif spellId == 63811 then -- Bomb Bot
		timerBombBotSpawn:Start()
		self:Unschedule(BombBotSkipped)
		self:Schedule(18.5, BombBotSkipped, self)
	end
end

function mod:SPELL_CAST_SUCCESS(args)
	local spellId = args.spellId
	if spellId == 63027 then				-- Proximity Mines
		timerProximityMines:Start()
	elseif spellId == 63414 then			-- Spinning UP (before Dark Glare)
		self.vb.is_spinningUp = true
		timerSpinUp:Start()
		timerDarkGlareCast:Schedule(4)
		timerNextDarkGlare:Schedule(14)			-- 4 (cast spinup) + 10 sec (cast dark glare)
		DBM:Schedule(0.15, show_warning_for_spinup, self)	-- wait 0.15 and then announce it, otherwise it will sometimes fail
		lastSpinUp = GetTime()
	elseif spellId == 65192 then	-- Flame Suppressant CD (phase 2)
		timerNextFlameSuppressantP2:Start()
	elseif (spellId == 63036 or spellId == 9251135) and self:AntiSpam(5, 3) then	-- Rocket Strike
		specWarnRocketStrike:Show()
		specWarnRocketStrike:Play("watchstep")
		timerRocketStrikeCD:Start()
	end
end

function mod:SPELL_AURA_APPLIED(args)
	if args:IsSpellID(63666, 65026) and args:IsDestTypePlayer() then	-- Napalm Shell
		napalmShellTargets[#napalmShellTargets + 1] = args.destName
		timerShell:Start()
		if self.Options.SetIconOnNapalm and self.vb.napalmShellIcon > 0 then
			self:SetIcon(args.destName, self.vb.napalmShellIcon, 6)
		end
		self.vb.napalmShellIcon = self.vb.napalmShellIcon - 1
		self:Unschedule(warnNapalmShellTargets)
		self:Schedule(0.3, warnNapalmShellTargets, self)
	elseif args:IsSpellID(64529, 62997, 9251129, 9251173) then	-- Plasma Blast
		blastWarn:Show(args.destName)
		if self.Options.SetIconOnPlasmaBlast then
			self:SetIcon(args.destName, 8, 6)
		end
	end
end

function mod:SPELL_AURA_REMOVED(args)
	if args:IsSpellID(63666, 65026) then -- Napalm Shell
		if self.Options.SetIconOnNapalm then
			self:SetIcon(args.destName, 0)
		end
	end
end

function mod:SPELL_SUMMON(args)
	if args.spellId == 63811 then -- Bomb Bot
		warnBombSpawn:Show()
	end
end

function mod:UNIT_SPELLCAST_CHANNEL_STOP(unit, spellName)
	if spellName == spinningUp and GetTime() - lastSpinUp < 3.9 then
		self.vb.is_spinningUp = false
		self:SendSync("SpinUpFail")
	end
end

function mod:CHAT_MSG_LOOT(msg)
	local player, itemID = msg:match(L.LootMsg)
	if player and itemID and tonumber(itemID) == 46029 and self:IsInCombat() then
		player = DBM:GetUnitFullName(player) or UnitName("player") -- prevents nil string if the player is the one looting it: "You" receive loot...
		self:SendSync("LootMsg", player)
	end
end

function mod:CHAT_MSG_MONSTER_YELL(msg)
	if msg == L.YellPhase2 or msg:find(L.YellPhase2) then -- register Phase 2
		self:SendSync("Phase2")
		self:SetWipeTime(20)
	elseif msg == L.YellPhase3 or msg:find(L.YellPhase3) then -- register Phase 3
		self:SendSync("Phase3")
		self:SetWipeTime(20)
	elseif msg == L.YellPhase4 or msg:find(L.YellPhase4) then -- register Phase 4
		self:SendSync("Phase4")
		self:SetWipeTime(20)
	elseif msg == L.YellHardPull or msg:find(L.YellHardPull) then -- register HARDMODE
		timerEnrage:Stop()
		timerP1:Start(13)
		self.vb.hardmode = true
		self:SetWipeTime(35)
		if self:IsDifficulty("heroic10", "heroic25") then
			timerHardmode:Start(480)
		else
			timerHardmode:Start(600)
		end
		timerPlasmaBlastCD:Start(28)
		timerProximityMines:Start(19)
		timerNextFlames:Start(7)
		timerNextFlameSuppressant:Start(73)
		self:Schedule(7, Flames, self)
		warnFlamesSoon:Schedule(2)
		timerNextShockblast:Start(37)
	elseif msg == L.YellKilled or msg:find(L.YellKilled) then -- register kill
		timerEnrage:Stop()
		timerHardmode:Stop()
		timerNextFlames:Stop()
		self:Unschedule(Flames)
		timerNextFrostBomb:Stop()
		timerNextDarkGlare:Stop()
		timerProximityMines:Stop()
		warnFlamesSoon:Cancel()
		warnFlamesSoon:Cancel()
	end
end

function mod:UNIT_SPELLCAST_SUCCEEDED(uId, spellName)
	if (spellName == GetSpellInfo(64402) or spellName == GetSpellInfo(65034)) and self:AntiSpam(5, 3) then--P2, P4 Rocket Strike
		specWarnRocketStrike:Show()
		specWarnRocketStrike:Play("watchstep")
		timerRocketStrikeCD:Start()
	end
end

function mod:OnSync(event, args)
	if event == "SpinUpFail" then
		self.vb.is_spinningUp = false
		timerSpinUp:Cancel()
		timerDarkGlareCast:Cancel()
		timerNextDarkGlare:Cancel()
		specWarnDarkGlare:Cancel()
	elseif event == "Phase2" and self.vb.phase == 1 then -- alternate localized-dependent detection
		NextPhase(self)
	elseif event == "Phase3" and self.vb.phase == 2 then
		NextPhase(self)
	elseif event == "Phase4" and self.vb.phase == 3 then
		NextPhase(self)
	elseif event == "LootMsg" and args and self:AntiSpam(2, 1) then
		lootannounce:Show(args)
	end
end