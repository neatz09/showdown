class ShowdownGame extends xTeamGame;

const ReleaseVersion = "5";

const SHOWDOWN_DRAFTING = 1;
const SHOWDOWN_IN_PROGRESS = 2;
const SHOWDOWN_SUDDEN_DEATH = 3;
const SHOWDOWN_ROUND_OVER = 4;
const SHOWDOWN_WEAPON_SHIELD = 1;
const SHOWDOWN_WEAPON_ASSAULT = 2;
const SHOWDOWN_WEAPON_BIO = 3;
const SHOWDOWN_WEAPON_SHOCK = 4;
const SHOWDOWN_WEAPON_LINK = 5;
const SHOWDOWN_WEAPON_MINIGUN = 6;
const SHOWDOWN_WEAPON_FLAK = 7;
const SHOWDOWN_WEAPON_ROCKET = 8;
const SHOWDOWN_WEAPON_SNIPER = 9;
const SHOWDOWN_WEAPON_REDEEMER = 10;
const SHOWDOWN_WEAPON_PAINTER = 11;
const SHOWDOWN_WEAPON_ONS_GRENADE = 12;
const SHOWDOWN_POWERUP_SHIELD = 1;
const SHOWDOWN_POWERUP_SUPER_SHIELD = 2;
const SHOWDOWN_POWERUP_UDAMAGE = 3;
const SHOWDOWN_POWERUP_BIG_KEG = 4;
const SHOWDOWN_WEAPON_UNKNOWN = 255;
const SHOWDOWN_MAX_WEAPON_MARKERS = 64;
const SHOWDOWN_MAX_POWERUP_MARKERS = 64;
const SHOWDOWN_ROUND_COUNTDOWN_DELAY = 7;

struct ShowdownSpreeState
{
    var Controller Player;
    var int Spree;
};

var float SpawnPickTime;
var int RoundTimeLimit;
var bool bImmediatePowerups;
var bool bDisableRedeemer;
var int SuddenDeathHealthDamage;
var int SuddenDeathArmorDamage;
var int StartingHealth;
var int StartingArmor;
var int MaxHealth;
var int MaxArmor;

var ShowdownGameReplicationInfo ShowdownGRI;
var ShowdownRoundTimer RoundTimer;
var PlayerStart SpawnPoints[64];
var Controller SpawnOwners[64];
var Controller DraftPlayers[64];
var int SpawnPointCount;
var int DraftPlayerCount;
var int DraftPlayerIndex;
var float DraftEndTime;
var float RoundEndTime;
var float RoundTransitionEndTime;
var byte RoundState;
var int RoundNumber;
var int DraftFirstTeam;
var bool bRoundWinnerScored;
var bool bRedLastManAnnounced;
var bool bBlueLastManAnnounced;
var bool bRoundCheckPending;
var float RoundCheckTime;
var bool bRoundContested;
var array<ShowdownSpreeState> MatchSpreeStates;

struct ShowdownLoosePickup
{
    var class<Pickup> PickupClass;
    var vector Location;
    var rotator Rotation;
    var Pickup Item;
    var InventorySpot Marker;
    var xPickUpBase PickupSource;
    var float Desireability;
    var bool bCollideActors;
    var bool bBlockActors;
    var bool bBlockPlayers;
    var bool bDelayed;
};
var array<ShowdownLoosePickup> RoundPickups;
var bool bAdvanceDraftAfterLogout;
var bool bSpawnCapacityBlocked;
var float CapacityRetryTime;

static function string GetReleaseVersion()
{
    return ReleaseVersion;
}

function InitGame(string Options, out string Error)
{
    Super.InitGame(Options, Error);
    SpawnPickTime = class'ShowdownConfig'.default.SpawnPickTime;
    RoundTimeLimit = class'ShowdownConfig'.default.RoundTimeLimit;
    GoalScore = class'ShowdownConfig'.default.GoalScore;
    bImmediatePowerups = class'ShowdownConfig'.default.bImmediatePowerups;
    bDisableRedeemer = class'ShowdownConfig'.default.bDisableRedeemer;
    SuddenDeathHealthDamage = class'ShowdownConfig'.default.SuddenDeathHealthDamage;
    SuddenDeathArmorDamage = class'ShowdownConfig'.default.SuddenDeathArmorDamage;
    StartingHealth = class'ShowdownConfig'.default.StartingHealth;
    StartingArmor = class'ShowdownConfig'.default.StartingArmor;
    MaxHealth = class'ShowdownConfig'.default.MaxHealth;
    MaxArmor = class'ShowdownConfig'.default.MaxArmor;
    bWeaponStay = false;
    TimeLimit = 0;
    GoalScore = Max(1, GoalScore);
    SpawnPickTime = FMax(0.0, SpawnPickTime);
    RoundTimeLimit = Max(1, RoundTimeLimit);
    // Zero health drain would make a tied sudden death last forever.
    SuddenDeathHealthDamage = Max(1, SuddenDeathHealthDamage);
    SuddenDeathArmorDamage = Max(0, SuddenDeathArmorDamage);
    MaxHealth = Max(1, MaxHealth);
    MaxArmor = Max(0, MaxArmor);
    StartingHealth = Clamp(StartingHealth, 1, MaxHealth);
    StartingArmor = Clamp(StartingArmor, 0, MaxArmor);
    UseCompatibleHUDForMods();
}

// Mods such as WSUT only swap in their own HUD when the game uses a stock one.
// All Showdown drawing is a HUD overlay (ShowdownOverlay), so when such a mod is
// running, hand it the stock team HUD and let it install its own; Showdown's
// screens still draw on top. Matched by name: no compile-time dependency.
function UseCompatibleHUDForMods()
{
    local Mutator M;

    for (M = BaseMutator; M != None; M = M.NextMutator)
        if (M.IsA('MutUTComp'))
        {
            HUDType = "xInterface.HudCTeamDeathmatch";
            log("SHOWDOWN HUD left to" @ M.Class @ "(Showdown draws as an overlay)");
            return;
        }
}

function PostBeginPlay()
{
    Super.PostBeginPlay();
    Log("SHOWDOWN version " $ ReleaseVersion);

    ShowdownGRI = ShowdownGameReplicationInfo(GameReplicationInfo);
    if (BroadcastHandler != None)
        BroadcastHandler.bMuteSpectators = false;
    AddGameModifier(Spawn(class'XGame.UDamageRules'));
    RoundTimer = Spawn(class'ShowdownRoundTimer');
    if (RoundTimer != None)
        RoundTimer.Initialize(self);
}

function StartMatch()
{
    MatchSpreeStates.Length = 0;
    CaptureRoundPickups();
    InitializeSpawnPoints();
    DisableRedeemerChargers();
    DraftPlayerCount = 0;
    DraftPlayerIndex = 0;
    DraftFirstTeam = Rand(2);
    AddCurrentPlayersToDraft();
    RoundNumber = 1;
    RoundState = SHOWDOWN_DRAFTING;
    bRoundWinnerScored = false;
    bRoundCheckPending = false;
    PublishSpawnState();

    Super.StartMatch();

    AddCurrentPlayersToDraft();
    BeginNextDraftTurn();
}

// Every human player gets a ShowdownPlayerLink, so the draft, picks and HUD
// overlay work whatever controller and HUD classes the server ends up using.
event PostLogin(PlayerController NewPlayer)
{
    Super.PostLogin(NewPlayer);
    if (NewPlayer != None && class'ShowdownPlayerLink'.static.FindFor(NewPlayer) == None)
        Spawn(class'ShowdownPlayerLink', NewPlayer);
}

function Logout(Controller Exiting)
{
    local int i;
    local bool bWasPicker;
    local ShowdownPlayerLink L;

    L = class'ShowdownPlayerLink'.static.FindFor(Exiting);
    if (L != None)
        L.Destroy();

    bWasPicker = (RoundState == SHOWDOWN_DRAFTING)
        && (DraftPlayerIndex < DraftPlayerCount) && (DraftPlayers[DraftPlayerIndex] == Exiting);
    for (i = 0; i < DraftPlayerCount; i++)
        if (DraftPlayers[i] == Exiting)
            DraftPlayers[i] = None;
    for (i = 0; i < SpawnPointCount; i++)
        if (SpawnOwners[i] == Exiting)
        {
            SpawnOwners[i] = None;
            ShowdownGRI.SetSpawnState(i, 0, 255);
        }
    Super.Logout(Exiting);
    if (bWasPicker)
    {
        DraftPlayerIndex++;
        // Controller removal completes after Logout. Advance on the next server tick.
        bAdvanceDraftAfterLogout = true;
    }
    // The departing controller is still in the list here; judge on the next frame.
    RequestRoundCheck();
    PublishSpawnState();
}

function RegisterRoundPickup(Pickup P)
{
    local int i;
    if (P == None || P.bDeleteMe || P.bDropped || P.Inventory != None)
        return;
    if (bDisableRedeemer && WeaponPickup(P) != None
        && ClassIsChildOf(P.InventoryType,class'Redeemer'))
        return;
    for (i=0; i<RoundPickups.Length; i++)
        if (RoundPickups[i].Item == P)
            return;
    i=RoundPickups.Length;
    RoundPickups.Length=i+1;
    RoundPickups[i].PickupClass=P.Class;
    RoundPickups[i].Location=P.Location;
    RoundPickups[i].Rotation=P.Rotation;
    RoundPickups[i].Item=P;
    RoundPickups[i].Marker=P.myMarker;
    RoundPickups[i].PickupSource=P.PickupBase;
    RoundPickups[i].Desireability=P.MaxDesireability;
    RoundPickups[i].bCollideActors=P.bCollideActors;
    RoundPickups[i].bBlockActors=P.bBlockActors;
    RoundPickups[i].bBlockPlayers=P.bBlockPlayers;
    RoundPickups[i].bDelayed=(P.PickupBase != None && P.PickupBase.bDelayedSpawn)
        || (P.myMarker != None && P.myMarker.bSuperPickup);
}

function CaptureRoundPickups()
{
    local Pickup P;
    RoundPickups.Length=0;
    foreach AllActors(class'Pickup',P)
        RegisterRoundPickup(P);
}

function RestoreRoundPickups()
{
    local int i;
    local Pickup P;
    local xPickUpBase PickupSource;
    foreach DynamicActors(class'Pickup',P)
        if (P.bDropped)
            P.Destroy();
    for (i=0; i<RoundPickups.Length; i++)
    {
        P=RoundPickups[i].Item;
        if (P == None || P.bDeleteMe)
            P=Spawn(RoundPickups[i].PickupClass,,,RoundPickups[i].Location,RoundPickups[i].Rotation);
        RoundPickups[i].Item=P;
        if (P == None)
            continue;
        P.SetTimer(0,false);
        P.LifeSpan=0;
        // Retained actors keep their settled/based map transform. Repositioning
        // them to an earlier snapshot can lift ammo back above a sloping floor.
        P.MaxDesireability=RoundPickups[i].Desireability;
        P.SetCollision(RoundPickups[i].bCollideActors,RoundPickups[i].bBlockActors,RoundPickups[i].bBlockPlayers);
        P.PickupBase=RoundPickups[i].PickupSource;
        P.myMarker=RoundPickups[i].Marker;
        if (P.PickupBase != None)
            P.PickupBase.myPickup=P;
        if (P.myMarker != None)
            P.myMarker.markedItem=P;
        P.bHidden=false;
        if (RoundPickups[i].bDelayed && !bImmediatePowerups)
            P.GotoState('WaitingForMatch');
        else
            P.GotoState('Pickup');
        P.NetUpdateTime=Level.TimeSeconds-1;
    }
    // Include bases whose pickup was absent when the match started.
    foreach AllActors(class'xPickUpBase',PickupSource)
    {
        if (PickupSource.PowerUp == None || PickupSource.myPickup != None
            || (bDisableRedeemer && IsRedeemerWeaponBase(xWeaponBase(PickupSource))))
            continue;
        PickupSource.SpawnPickup();
        RegisterRoundPickup(PickupSource.myPickup);
        if (PickupSource.bDelayedSpawn && !bImmediatePowerups && PickupSource.myPickup != None)
            PickupSource.myPickup.GotoState('WaitingForMatch');
    }
}

function bool ShouldRespawn(Pickup Other)
{
    local int i;
    if (Other == None || Other.bDropped || Other.Inventory != None)
        return false;
    for (i=0; i<RoundPickups.Length; i++)
        if (RoundPickups[i].Item == Other)
        {
            // Pickup.SetRespawn calls StartSleeping after this returns. Disabled's
            // StartSleeping is empty, so the original actor stays dormant all round.
            Other.SetTimer(0,false);
            Other.LifeSpan=0;
            Other.GotoState('Disabled');
            Other.NetUpdateTime=Level.TimeSeconds-1;
            return true;
        }
    return false;
}

function RestartPlayer(Controller aPlayer)
{
    if ((aPlayer != None) && (aPlayer.PlayerReplicationInfo != None)
        && aPlayer.PlayerReplicationInfo.bOutOfLives)
        return;

    if (IsDraftPlayer(aPlayer))
    {
        if (RoundState == SHOWDOWN_DRAFTING)
        {
            if (GetAssignedSpawnIndex(aPlayer) < 0)
                AddDraftPlayer(aPlayer);
            else
                Super.RestartPlayer(aPlayer);
            return;
        }

        if ((RoundState == SHOWDOWN_IN_PROGRESS) || (RoundState == SHOWDOWN_SUDDEN_DEATH))
            return;

        if (GetAssignedSpawnIndex(aPlayer) < 0)
            AssignFallbackSpawn(aPlayer);
    }

    Super.RestartPlayer(aPlayer);
}

function NavigationPoint FindPlayerStart(Controller Player, optional byte InTeam, optional string incomingName)
{
    local int SpawnIndex;

    SpawnIndex = GetAssignedSpawnIndex(Player);
    if ((SpawnIndex >= 0) && (SpawnPoints[SpawnIndex] != None))
        return SpawnPoints[SpawnIndex];

    return Super.FindPlayerStart(Player, InTeam, incomingName);
}

function bool SelectSpawn(Controller Player, int SpawnIndex)
{
    if (RoundState != SHOWDOWN_DRAFTING)
        return false;
    if ((DraftPlayerIndex >= DraftPlayerCount) || (DraftPlayers[DraftPlayerIndex] != Player))
        return false;
    if (!CanClaimSpawn(Player, SpawnIndex))
        return false;

    ClaimAndSpawn(Player, SpawnIndex);
    return true;
}

function ScoreKill(Controller Killer, Controller Other)
{
    Super.ScoreKill(Killer, Other);
}

function MarkRoundPlayerOut(Controller Player)
{
    local PlayerController PlayerController;

    if ((Player == None) || (Player.PlayerReplicationInfo == None))
        return;

    Player.PlayerReplicationInfo.bOutOfLives = true;
    Player.PlayerReplicationInfo.NumLives = 1;
    PlayerController = PlayerController(Player);
    if (PlayerController != None)
    {
        PlayerController.GotoState('Spectating');
        PlayerController.ServerViewNextPlayer();
    }
}

function Killed(Controller Killer, Controller KilledController, Pawn KilledPawn, class<DamageType> DamageType)
{
    RecordRoundKill(Killer, KilledController, DamageType);
    Super.Killed(Killer, KilledController, KilledPawn, DamageType);
    MarkRoundPlayerOut(KilledController);
    BroadcastPlayerOut(KilledController);
    RequestRoundCheck();
}

function string RoundKillWeapon(Controller Killer, Controller Victim, class<DamageType> DamageType)
{
    local class<WeaponDamageType> WeaponDamage;

    if ((RoundState == SHOWDOWN_SUDDEN_DEATH) && (Killer == None))
        return "Sudden death";
    if ((Killer == None) || (Killer == Victim))
        return "Suicide";
    WeaponDamage = class<WeaponDamageType>(DamageType);
    if ((WeaponDamage != None) && (WeaponDamage.default.WeaponClass != None)
        && (WeaponDamage.default.WeaponClass.default.ItemName != ""))
        return WeaponDamage.default.WeaponClass.default.ItemName;
    return "Killed";
}

function RecordRoundKill(Controller Killer, Controller Victim, class<DamageType> DamageType)
{
    local string KillerName;
    local byte KillerTeam;

    if ((ShowdownGRI == None) || !IsDraftPlayer(Victim)
        || ((RoundState != SHOWDOWN_IN_PROGRESS) && (RoundState != SHOWDOWN_SUDDEN_DEATH)))
        return;
    KillerName = "";
    KillerTeam = 255;
    if ((Killer != None) && (Killer != Victim) && (Killer.PlayerReplicationInfo != None))
    {
        KillerName = Killer.PlayerReplicationInfo.PlayerName;
        KillerTeam = GetControllerTeamIndex(Killer);
    }
    ShowdownGRI.AddRoundKill(KillerName, KillerTeam, Victim.PlayerReplicationInfo.PlayerName,
        GetControllerTeamIndex(Victim), RoundKillWeapon(Killer, Victim, DamageType));
}

// Snapshot who is left standing and publish the summary for this round.
function PublishRoundSummary(byte WinnerTeam)
{
    local Controller C;

    if (ShowdownGRI == None)
        return;
    ShowdownGRI.SurvivorCount = 0;
    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsLivingDraftPlayer(C) && (C.PlayerReplicationInfo != None))
            ShowdownGRI.AddRoundSurvivor(C.PlayerReplicationInfo.PlayerName, GetControllerTeamIndex(C),
                Max(0, C.Pawn.Health), int(C.Pawn.ShieldStrength));
    ShowdownGRI.SummaryWinnerTeam = WinnerTeam;
    ShowdownGRI.SummaryRound = RoundNumber;
}

// Deaths in one frame (splash trades, sudden-death drain) must be judged together,
// otherwise the order Killed() runs in decides the result. Defer to the next frame.
function RequestRoundCheck()
{
    if (bRoundWinnerScored
        || ((RoundState != SHOWDOWN_IN_PROGRESS) && (RoundState != SHOWDOWN_SUDDEN_DEATH)))
        return;
    if (!bRoundCheckPending)
        RoundCheckTime = Level.TimeSeconds;
    bRoundCheckPending = true;
}

event Tick(float DeltaTime)
{
    Super.Tick(DeltaTime);
    if (bRoundCheckPending && (Level.TimeSeconds > RoundCheckTime))
        ResolveRoundCheck();
}

function bool IsRoundDecided()
{
    if (CountLivingPlayers() == 0)
        return true;
    // A round that started with one side empty (solo/test server) is only over
    // once nobody is left, as before.
    return bRoundContested
        && ((CountLivingPlayersOnTeam(0) == 0) || (CountLivingPlayersOnTeam(1) == 0));
}

function ResolveRoundCheck()
{
    local Controller RoundWinner;

    bRoundCheckPending = false;
    if (bGameEnded || bRoundWinnerScored
        || ((RoundState != SHOWDOWN_IN_PROGRESS) && (RoundState != SHOWDOWN_SUDDEN_DEATH)))
        return;

    RoundWinner = None;
    if (bRoundContested)
        RoundWinner = FindRoundWinner();
    if (RoundWinner != None)
    {
        PublishRoundSummary(GetControllerTeamIndex(RoundWinner));
        AnnounceLastManStanding();
        BroadcastRoundResult(RoundWinner);
        AwardRoundPoint(RoundWinner);
        if (bRoundWinnerScored)
            return;
    }

    if (CountLivingPlayers() == 0)
    {
        // Both sides wiped out together: a draw. No point, straight to the next round.
        bRoundWinnerScored = true;
        PublishRoundSummary(255);
        BroadcastDrawResult();
        QueueNextRound();
        return;
    }

    AnnounceLastManStanding();
}

function ServerTimerTick()
{
    if (bGameEnded)
        return;

    // Watchdog: a round can also be decided without a Killed() call (last enemy
    // disconnects or goes spectator). Never leave a decided round running.
    if (((RoundState == SHOWDOWN_IN_PROGRESS) || (RoundState == SHOWDOWN_SUDDEN_DEATH))
        && !bRoundWinnerScored && IsRoundDecided())
    {
        ResolveRoundCheck();
        if (RoundState == SHOWDOWN_ROUND_OVER || bGameEnded)
            return;
    }

    if (RoundState == SHOWDOWN_DRAFTING)
    {
        if (bAdvanceDraftAfterLogout)
        {
            bAdvanceDraftAfterLogout = false;
            BeginNextDraftTurn();
        }
        else if ((DraftPlayerIndex < DraftPlayerCount)
            && !IsDraftPlayer(DraftPlayers[DraftPlayerIndex]))
        {
            BeginNextDraftTurn();
        }
        else if (DraftPlayerIndex >= DraftPlayerCount)
        {
            BeginNextDraftTurn();
        }
        else if (bSpawnCapacityBlocked)
        {
            if (Level.TimeSeconds>=CapacityRetryTime)
                BeginNextDraftTurn();
        }
        else if (Bot(DraftPlayers[DraftPlayerIndex]) != None)
        {
            SelectBotSpawn(DraftPlayers[DraftPlayerIndex]);
        }
        else if (Level.TimeSeconds >= DraftEndTime)
        {
            AutoAssignTimedOutPick(DraftPlayers[DraftPlayerIndex]);
        }
        if (RoundState == SHOWDOWN_DRAFTING)
            PublishSpawnState();
    }
    else if (RoundState == SHOWDOWN_IN_PROGRESS)
    {
        if (Level.TimeSeconds >= RoundEndTime)
            BeginSuddenDeath();
        else
            PublishSpawnState();
    }
    else if (RoundState == SHOWDOWN_SUDDEN_DEATH)
    {
        ApplySuddenDeathDamage();
        PublishSpawnState();
    }
    else if (RoundState == SHOWDOWN_ROUND_OVER)
    {
        if (Level.TimeSeconds >= RoundTransitionEndTime)
            BeginNextRound();
    }
}

function BeginSuddenDeath()
{
    RoundState = SHOWDOWN_SUDDEN_DEATH;
    PublishSpawnState();
    ApplySuddenDeathDamage();
}

function ApplySuddenDeathDamage()
{
    local Controller C;
    local Pawn Target;

    for (C = Level.ControllerList; C != None; C = C.NextController)
    {
        if (RoundState != SHOWDOWN_SUDDEN_DEATH)
            return;

        if (!IsLivingDraftPlayer(C))
            continue;

        Target = C.Pawn;
        DrainArmor(Target, SuddenDeathArmorDamage);
        Target.Health -= SuddenDeathHealthDamage;
        Target.NetUpdateTime = Level.TimeSeconds - 1.0;
        if (Target.Health <= 0)
            Target.KilledBy(None);
    }

    if ((RoundState == SHOWDOWN_SUDDEN_DEATH) && (CountLivingPlayers() == 0))
        RequestRoundCheck();
}

function DrainArmor(Pawn Target, int Amount)
{
    local Inventory Inv;
    local Armor ArmorPiece;
    local float Remaining;

    if ((Target == None) || (Amount <= 0))
        return;

    Remaining = Amount;
    if (Target.ShieldStrength > 0)
    {
        if (Target.ShieldStrength <= Remaining)
        {
            Remaining -= Target.ShieldStrength;
            Target.ShieldStrength = 0;
        }
        else
        {
            Target.ShieldStrength -= Remaining;
            return;
        }
    }

    for (Inv = Target.Inventory; (Inv != None) && (Remaining > 0); Inv = Inv.Inventory)
    {
        ArmorPiece = Armor(Inv);
        if (ArmorPiece == None)
            continue;

        if (ArmorPiece.Charge <= Remaining)
        {
            Remaining -= ArmorPiece.Charge;
            ArmorPiece.Destroy();
        }
        else
        {
            ArmorPiece.Charge -= Remaining;
            return;
        }
    }
}

function int CountLivingPlayers()
{
    local Controller C;
    local int LivingCount;

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsLivingDraftPlayer(C))
            LivingCount++;

    return LivingCount;
}

function byte GetWeaponMarkerType(class<Weapon> WeaponClass)
{
    if (WeaponClass == None)
        return 0;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.ShieldGun'))
        return SHOWDOWN_WEAPON_SHIELD;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.AssaultRifle'))
        return SHOWDOWN_WEAPON_ASSAULT;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.BioRifle'))
        return SHOWDOWN_WEAPON_BIO;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.ShockRifle'))
        return SHOWDOWN_WEAPON_SHOCK;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.LinkGun'))
        return SHOWDOWN_WEAPON_LINK;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.Minigun'))
        return SHOWDOWN_WEAPON_MINIGUN;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.FlakCannon'))
        return SHOWDOWN_WEAPON_FLAK;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.RocketLauncher'))
        return SHOWDOWN_WEAPON_ROCKET;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.SniperRifle'))
        return SHOWDOWN_WEAPON_SNIPER;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.Redeemer'))
        return SHOWDOWN_WEAPON_REDEEMER;
    if (ClassIsChildOf(WeaponClass, class'XWeapons.Painter'))
        return SHOWDOWN_WEAPON_PAINTER;
    if (ClassIsChildOf(WeaponClass, class'Onslaught.ONSGrenadeLauncher'))
        return SHOWDOWN_WEAPON_ONS_GRENADE;

    if (ClassIsChildOf(WeaponClass, class'UTClassic.ClassicSniperRifle'))
        return 13;

    return SHOWDOWN_WEAPON_UNKNOWN;
}

function byte GetPowerupMarkerType(class<Pickup> PickupClass)
{
    if (PickupClass == None)
        return 0;
    if (ClassIsChildOf(PickupClass, class'XPickups.SuperShieldPack'))
        return SHOWDOWN_POWERUP_SUPER_SHIELD;
    if (ClassIsChildOf(PickupClass, class'XPickups.ShieldPack'))
        return SHOWDOWN_POWERUP_SHIELD;
    if (ClassIsChildOf(PickupClass, class'XPickups.UDamagePack'))
        return SHOWDOWN_POWERUP_UDAMAGE;
    if (ClassIsChildOf(PickupClass, class'XPickups.SuperHealthPack'))
        return SHOWDOWN_POWERUP_BIG_KEG;

    return 0;
}

function InitializeSpawnPoints()
{
    local PlayerStart Start;
    local PlayerStart SpawnPoint;
    local xWeaponBase WeaponBase;
    local xPickUpBase PowerupBase;
    local byte WeaponMarkerType;
    local byte PowerupMarkerType;
    local int i;
    local int WeaponBaseCount;
    local int PowerupBaseCount;
    local bool bHaveBounds;
    local vector MapMin;
    local vector MapMax;

    SpawnPointCount = 0;
    for (i = 0; i < ArrayCount(SpawnPoints); i++)
    {
        SpawnPoints[i] = None;
        SpawnOwners[i] = None;
    }

    foreach AllActors(class'PlayerStart', Start)
    {
        // Revalidate overflow positions each round as doors and hazards may change.
        if (ShowdownOverflowStart(Start)!=None)
        {
            Start.Destroy();
            continue;
        }
        if ((SpawnPointCount >= ArrayCount(SpawnPoints)) || !Start.bEnabled)
            continue;

        SpawnPoints[SpawnPointCount] = Start;
        if (!bHaveBounds)
        {
            MapMin = Start.Location;
            MapMax = Start.Location;
            bHaveBounds = true;
        }
        else
        {
            MapMin.X = FMin(MapMin.X, Start.Location.X);
            MapMin.Y = FMin(MapMin.Y, Start.Location.Y);
            MapMax.X = FMax(MapMax.X, Start.Location.X);
            MapMax.Y = FMax(MapMax.Y, Start.Location.Y);
        }
        SpawnPointCount++;
    }

    if (ShowdownGRI != None)
    {
        ShowdownGRI.WeaponCount = 0;
        ShowdownGRI.PowerupCount = 0;
        foreach AllActors(class'xWeaponBase', WeaponBase)
        {
            WeaponBaseCount++;
            WeaponMarkerType = GetWeaponMarkerType(WeaponBase.WeaponType);
            if ((WeaponMarkerType == 0)
                || (ShowdownGRI.WeaponCount >= SHOWDOWN_MAX_WEAPON_MARKERS))
                continue;

            ShowdownGRI.SetWeaponMarker(ShowdownGRI.WeaponCount,
                WeaponBase.Location, WeaponMarkerType);
            if (!bHaveBounds)
            {
                MapMin = WeaponBase.Location;
                MapMax = WeaponBase.Location;
                bHaveBounds = true;
            }
            else
            {
                MapMin.X = FMin(MapMin.X, WeaponBase.Location.X);
                MapMin.Y = FMin(MapMin.Y, WeaponBase.Location.Y);
                MapMax.X = FMax(MapMax.X, WeaponBase.Location.X);
                MapMax.Y = FMax(MapMax.Y, WeaponBase.Location.Y);
            }
            ShowdownGRI.WeaponCount++;
        }
        foreach AllActors(class'xPickUpBase', PowerupBase)
        {
            PowerupBaseCount++;
            PowerupMarkerType = GetPowerupMarkerType(PowerupBase.PowerUp);
            if ((PowerupMarkerType == 0)
                || (ShowdownGRI.PowerupCount >= SHOWDOWN_MAX_POWERUP_MARKERS))
                continue;

            ShowdownGRI.SetPowerupMarker(ShowdownGRI.PowerupCount,
                PowerupBase.Location, PowerupMarkerType);
            if (!bHaveBounds)
            {
                MapMin = PowerupBase.Location;
                MapMax = PowerupBase.Location;
                bHaveBounds = true;
            }
            else
            {
                MapMin.X = FMin(MapMin.X, PowerupBase.Location.X);
                MapMin.Y = FMin(MapMin.Y, PowerupBase.Location.Y);
                MapMax.X = FMax(MapMax.X, PowerupBase.Location.X);
                MapMax.Y = FMax(MapMax.Y, PowerupBase.Location.Y);
            }
            ShowdownGRI.PowerupCount++;
        }
        log("SHOWDOWN_MARKER server bases="$WeaponBaseCount
            @"count="$ShowdownGRI.WeaponCount
            @"powerupBases="$PowerupBaseCount
            @"powerups="$ShowdownGRI.PowerupCount
            @"min="$MapMin @"max="$MapMax);
    }

    if (!bHaveBounds)
    {
        MapMin = vect(-1,-1,-1);
        MapMax = vect(1,1,1);
    }

    if (ShowdownGRI != None)
    {
        ShowdownGRI.SpawnCount = SpawnPointCount;
        ShowdownGRI.MapMin = MapMin;
        ShowdownGRI.MapMax = MapMax;
        for (i = 0; i < SpawnPointCount; i++)
        {
            SpawnPoint = SpawnPoints[i];
            ShowdownGRI.SetSpawnPoint(i, SpawnPoint.Location, SpawnPoint.TeamNumber, 0);
        }
    }
}

function AddCurrentPlayersToDraft()
{
    local Controller CurrentController;
    local int TeamToPick;
    local bool bAdded;

    if ((DraftFirstTeam >= 0) && (DraftFirstTeam < 2))
    {
        TeamToPick = DraftFirstTeam;
        while (true)
        {
            if (AddRandomDraftPlayerOnTeam(TeamToPick))
            {
                TeamToPick = 1 - TeamToPick;
                continue;
            }

            bAdded = AddRandomDraftPlayerOnTeam(1 - TeamToPick);
            if (!bAdded)
                break;
        }
    }

    for (CurrentController = Level.ControllerList; CurrentController != None;
        CurrentController = CurrentController.NextController)
        if (IsDraftPlayer(CurrentController)
            && ((CurrentController.PlayerReplicationInfo.Team == None)
            || (CurrentController.PlayerReplicationInfo.Team.TeamIndex >= 2)))
            AddDraftPlayer(CurrentController);
}

function bool AddRandomDraftPlayerOnTeam(int TeamIndex)
{
    local Controller CurrentController;
    local int CandidateCount;
    local int Selection;

    if ((TeamIndex < 0) || (TeamIndex >= 2)
        || (DraftPlayerCount >= ArrayCount(DraftPlayers)))
        return false;

    for (CurrentController = Level.ControllerList; CurrentController != None;
        CurrentController = CurrentController.NextController)
    {
        if (!IsDraftPlayer(CurrentController)
            || IsDraftPlayerQueued(CurrentController)
            || (CurrentController.PlayerReplicationInfo.Team == None)
            || (CurrentController.PlayerReplicationInfo.Team.TeamIndex != TeamIndex))
            continue;

        CandidateCount++;
    }

    if (CandidateCount <= 0)
        return false;

    Selection = Rand(CandidateCount);
    for (CurrentController = Level.ControllerList; CurrentController != None;
        CurrentController = CurrentController.NextController)
    {
        if (!IsDraftPlayer(CurrentController)
            || IsDraftPlayerQueued(CurrentController)
            || (CurrentController.PlayerReplicationInfo.Team == None)
            || (CurrentController.PlayerReplicationInfo.Team.TeamIndex != TeamIndex))
            continue;

        if (Selection == 0)
        {
            AddDraftPlayer(CurrentController);
            return true;
        }

        Selection--;
    }

    return false;
}

function bool IsDraftPlayerQueued(Controller Player)
{
    local int PlayerIndex;

    for (PlayerIndex = 0; PlayerIndex < DraftPlayerCount; PlayerIndex++)
        if (DraftPlayers[PlayerIndex] == Player)
            return true;

    return false;
}

function AddDraftPlayer(Controller C)
{
    if (!IsDraftPlayer(C))
        return;

    if (IsDraftPlayerQueued(C))
        return;

    if (DraftPlayerCount < ArrayCount(DraftPlayers))
    {
        DraftPlayers[DraftPlayerCount] = C;
        DraftPlayerCount++;
    }
}

function bool AllDraftPlayersAssigned()
{
    local int i;

    if (DraftPlayerCount <= 0)
        return false;

    for (i = 0; i < DraftPlayerCount; i++)
        if (IsDraftPlayer(DraftPlayers[i]) && (GetAssignedSpawnIndex(DraftPlayers[i]) < 0))
            return false;

    return true;
}

function bool IsDraftPlayer(Controller C)
{
    return (C != None) && C.bIsPlayer && (C.PlayerReplicationInfo != None)
        && !C.PlayerReplicationInfo.bOnlySpectator;
}

function bool SelectBotSpawn(Controller Player)
{
    local int SpawnIndex;

    if ((Player == None) || (Bot(Player) == None))
        return false;

    SpawnIndex = FindFallbackSpawn(Player);
    if (SpawnIndex < 0)
    {
        log("SHOWDOWN bot has no valid spawn player="$Player.PlayerReplicationInfo.PlayerName);
        return false;
    }

    log("SHOWDOWN bot select player="$Player.PlayerReplicationInfo.PlayerName
        @"index="$SpawnIndex);
    return SelectSpawn(Player, SpawnIndex);
}

function BeginNextDraftTurn()
{
    local Controller Player;

    AddCurrentPlayersToDraft();

    while (DraftPlayerIndex < DraftPlayerCount)
    {
        Player = DraftPlayers[DraftPlayerIndex];
        if (IsDraftPlayer(Player) && (GetAssignedSpawnIndex(Player) < 0))
            break;
        DraftPlayerIndex++;
    }

    if (DraftPlayerIndex >= DraftPlayerCount)
    {
        if (AllDraftPlayersAssigned())
            StartRound();
        return;
    }

    if (FindFallbackSpawn(Player)<0 && !CreateOverflowStart(Player))
    {
        if (!bSpawnCapacityBlocked)
            Broadcast(self,"Spawn draft paused: no safe overflow start. Waiting for a free start.",'CriticalEvent');
        bSpawnCapacityBlocked=true;
        CapacityRetryTime=Level.TimeSeconds+5;
        DraftEndTime=0;
        PublishSpawnState();
        return;
    }
    bSpawnCapacityBlocked=false;
    DraftEndTime = Level.TimeSeconds + SpawnPickTime;
    PublishSpawnState();
}

function PlayerStart GetSpawnPoint(int Index)
{
    if (Index<0 || Index>=SpawnPointCount)
        return None;
    return SpawnPoints[Index];
}

function bool CreateOverflowStart(Controller Player)
{
    local PlayerStart Anchor;
    local ShowdownOverflowStart AddedStart;
    local class<Pawn> PlayerClass;
    local vector Offset,Candidate;
    local float Radius,Height,Angle;
    local int i,Ring,Direction,AuthoredCount;

    if (SpawnPointCount>=ArrayCount(SpawnPoints))
        return false;
    PlayerClass=Player.PawnClass;
    if (PlayerClass == None)
        PlayerClass=GetDefaultPlayerClass(Player);
    Radius=30;Height=48;
    if (PlayerClass != None)
    {
        Radius=FMax(Radius,PlayerClass.default.CollisionRadius+4);
        Height=FMax(Height,PlayerClass.default.CollisionHeight+4);
    }
    AuthoredCount=SpawnPointCount;
    for (i=0;i<AuthoredCount;i++)
    {
        Anchor=SpawnPoints[i];
        if (Anchor == None || !Anchor.bEnabled || ShowdownOverflowStart(Anchor)!=None
            || (bSpawnInTeamArea && Anchor.TeamNumber!=GetControllerTeamIndex(Player)))
            continue;
        for (Ring=0;Ring<4;Ring++)
            for (Direction=0;Direction<12;Direction++)
            {
                Angle=Direction*Pi/6;
                Offset.X=Cos(Angle)*(2*Radius+52+Ring*64);
                Offset.Y=Sin(Angle)*(2*Radius+52+Ring*64);
                if (!class'ShowdownSpawnSafety'.static.Validate(self,Anchor,Offset,Radius,Height,Candidate))
                    continue;
                AddedStart=Spawn(class'ShowdownOverflowStart',,,Candidate,Anchor.Rotation);
                if (AddedStart == None)
                    continue;
                AddedStart.SourceStart=Anchor;
                AddedStart.TeamNumber=Anchor.TeamNumber;
                SpawnPoints[SpawnPointCount]=AddedStart;
                SpawnOwners[SpawnPointCount]=None;
                ShowdownGRI.SetSpawnPoint(SpawnPointCount,Candidate,AddedStart.TeamNumber,0);
                SpawnPointCount++;
                ShowdownGRI.SpawnCount=SpawnPointCount;
                ShowdownGRI.MapMin.X=FMin(ShowdownGRI.MapMin.X,Candidate.X);
                ShowdownGRI.MapMin.Y=FMin(ShowdownGRI.MapMin.Y,Candidate.Y);
                ShowdownGRI.MapMax.X=FMax(ShowdownGRI.MapMax.X,Candidate.X);
                ShowdownGRI.MapMax.Y=FMax(ShowdownGRI.MapMax.Y,Candidate.Y);
                log("SHOWDOWN overflow start added source="$Anchor@"location="$Candidate);
                return true;
            }
    }
    return false;
}

function bool CanClaimSpawn(Controller Player, int SpawnIndex)
{
    if (!IsDraftPlayer(Player) || (SpawnIndex < 0) || (SpawnIndex >= SpawnPointCount))
        return false;
    if (SpawnPoints[SpawnIndex] == None || !SpawnPoints[SpawnIndex].bEnabled || SpawnOwners[SpawnIndex] != None)
        return false;
    if (bSpawnInTeamArea && (Player.PlayerReplicationInfo != None)
        && (Player.PlayerReplicationInfo.Team != None)
        && (SpawnPoints[SpawnIndex].TeamNumber != Player.PlayerReplicationInfo.Team.TeamIndex))
        return false;

    return true;
}

function int FindFallbackSpawn(Controller Player)
{
    local int i;
    local int AvailableCount;
    local int Selection;

    for (i = 0; i < SpawnPointCount; i++)
        if (CanClaimSpawn(Player, i))
            AvailableCount++;

    if (AvailableCount <= 0)
        return -1;

    Selection = Rand(AvailableCount);
    for (i = 0; i < SpawnPointCount; i++)
    {
        if (!CanClaimSpawn(Player, i))
            continue;
        if (Selection == 0)
            return i;
        Selection--;
    }

    return -1;
}

function byte GetControllerTeamIndex(Controller Player)
{
    if ((Player != None) && (Player.PlayerReplicationInfo != None)
        && (Player.PlayerReplicationInfo.Team != None))
        return Player.PlayerReplicationInfo.Team.TeamIndex;

    return 255;
}

function ClaimAndSpawn(Controller Player, int SpawnIndex)
{
    if ((Player == None) || (DraftPlayerIndex >= DraftPlayerCount))
        return;

    if (!CanClaimSpawn(Player, SpawnIndex))
    {
        if (IsDraftPlayer(Player))
            log("SHOWDOWN no free valid spawn for "$Player.PlayerReplicationInfo.PlayerName);
        return;
    }

    SpawnOwners[SpawnIndex] = Player;
    Player.StartSpot = SpawnPoints[SpawnIndex];
    if (ShowdownGRI != None)
        ShowdownGRI.SetSpawnState(SpawnIndex, 1, GetControllerTeamIndex(Player));

    DraftPlayerIndex++;
    BeginNextDraftTurn();
}

// The picker ran out of time: take the fallback start for them and say so,
// otherwise they spawn somewhere they never chose with no explanation.
function AutoAssignTimedOutPick(Controller Player)
{
    local int SpawnIndex;

    SpawnIndex = FindFallbackSpawn(Player);
    ClaimAndSpawn(Player, SpawnIndex);
    if ((SpawnIndex >= 0) && (GetAssignedSpawnIndex(Player) == SpawnIndex)
        && (class'ShowdownPlayerLink'.static.FindFor(Player) != None))
        class'ShowdownPlayerLink'.static.FindFor(Player).ClientSpawnAutoAssigned(SpawnIndex);
}

function AssignFallbackSpawn(Controller Player)
{
    local int SpawnIndex;

    SpawnIndex = FindFallbackSpawn(Player);
    if (SpawnIndex >= 0)
    {
        SpawnOwners[SpawnIndex] = Player;
        Player.StartSpot = SpawnPoints[SpawnIndex];
        if (ShowdownGRI != None)
            ShowdownGRI.SetSpawnState(SpawnIndex, 1, GetControllerTeamIndex(Player));
    }
}

function int GetAssignedSpawnIndex(Controller Player)
{
    local int i;

    if (Player == None)
        return -1;

    for (i = 0; i < SpawnPointCount; i++)
        if (SpawnOwners[i] == Player)
            return i;

    return -1;
}

function StartRound()
{
    local Controller C;

    if (!AllDraftPlayersAssigned())
        return;

    RoundState = SHOWDOWN_IN_PROGRESS;
    bSpawnCapacityBlocked=false;
    DraftEndTime = 0.0;
    RoundEndTime = Level.TimeSeconds + RoundTimeLimit;

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsDraftPlayer(C) && (GetAssignedSpawnIndex(C) >= 0))
        {
            Super.RestartPlayer(C);
            if (C.Pawn!=None && ShowdownOverflowStart(C.StartSpot)!=None)
                C.Pawn.Anchor=ShowdownOverflowStart(C.StartSpot).SourceStart;
            ResetRoundVitals(C.Pawn);
            RestoreRoundSpree(C);
        }

    bRoundContested = (CountLivingPlayersOnTeam(0) > 0) && (CountLivingPlayersOnTeam(1) > 0);
    bRoundCheckPending = false;
    if (ShowdownGRI != None)
        ShowdownGRI.ClearRoundSummary();
    ResetRoundPowerupSpawns();
    PublishSpawnState();
}

function int GetMatchSpree(Controller Player)
{
    local int StateIndex;

    if (Player == None)
        return 0;

    for (StateIndex = 0; StateIndex < MatchSpreeStates.Length; StateIndex++)
        if (MatchSpreeStates[StateIndex].Player == Player)
            return MatchSpreeStates[StateIndex].Spree;

    return 0;
}

function SetMatchSpree(Controller Player, int SpreeCount)
{
    local int StateIndex;

    if (Player == None)
        return;

    if (SpreeCount < 0)
        SpreeCount = 0;

    for (StateIndex = 0; StateIndex < MatchSpreeStates.Length; StateIndex++)
        if (MatchSpreeStates[StateIndex].Player == Player)
        {
            MatchSpreeStates[StateIndex].Spree = SpreeCount;
            return;
        }

    StateIndex = MatchSpreeStates.Length;
    MatchSpreeStates.Length = StateIndex + 1;
    MatchSpreeStates[StateIndex].Player = Player;
    MatchSpreeStates[StateIndex].Spree = SpreeCount;
}

function CaptureRoundSpree(Controller Player)
{
    if ((Player == None) || (Player.PlayerReplicationInfo == None))
        return;

    if (Player.PlayerReplicationInfo.bOutOfLives || (Player.Pawn == None))
        SetMatchSpree(Player, 0);
    else
        SetMatchSpree(Player, Player.Pawn.GetSpree());
}

function RestoreRoundSpree(Controller Player)
{
    local int SavedSpree;

    if ((Player == None) || (Player.Pawn == None))
        return;

    SavedSpree = GetMatchSpree(Player);
    while (Player.Pawn.GetSpree() < SavedSpree)
        Player.Pawn.IncrementSpree();
}

function ResetRoundVitals(Pawn PlayerPawn)
{
    local Inventory Inv;
    local Armor ArmorPiece;
    local xPawn XPlayerPawn;

    if (PlayerPawn == None)
        return;

    PlayerPawn.HealthMax = MaxHealth;
    PlayerPawn.Health = StartingHealth;
    PlayerPawn.ShieldStrength = StartingArmor;
    XPlayerPawn = xPawn(PlayerPawn);
    if (XPlayerPawn != None)
    {
        XPlayerPawn.ShieldStrengthMax = MaxArmor;
        XPlayerPawn.SmallShieldStrength = StartingArmor;
    }
    for (Inv = PlayerPawn.Inventory; Inv != None; Inv = Inv.Inventory)
    {
        ArmorPiece = Armor(Inv);
        if (ArmorPiece != None)
            ArmorPiece.Charge = ArmorPiece.Default.Charge;
    }
}

static function PrecacheGameAnnouncements(AnnouncerVoice V, bool bRewardSounds)
{
    Super.PrecacheGameAnnouncements(V, bRewardSounds);
    if (!bRewardSounds)
    {
        V.PrecacheSound('last_man_standing');
        V.PrecacheSound('Draw_Game');
        V.PrecacheSound('NewRoundIn');
        V.PrecacheSound('Three');
        V.PrecacheSound('Two');
        V.PrecacheSound('One');
    }
}

static function FillPlayInfo(PlayInfo PlayInfo)
{
    Super.FillPlayInfo(PlayInfo);
    PlayInfo.AddSetting(default.RulesGroup, "RoundTimeLimit", "Showdown round time in seconds", 10, 1, "Text", "4;1:3600",,,True);
    PlayInfo.AddSetting(default.RulesGroup, "bImmediatePowerups", "Immediate Powerups", 10, 1, "Check",,,,True);
    PlayInfo.AddSetting(default.RulesGroup, "bDisableRedeemer", "Disable Redeemer", 10, 1, "Check",,,,True);
    PlayInfo.AddSetting(default.RulesGroup, "SuddenDeathHealthDamage", "Sudden-death health damage per second", 10, 1, "Text", "3;1:999",,,True);
    PlayInfo.AddSetting(default.RulesGroup, "SuddenDeathArmorDamage", "Sudden-death armor damage per second", 10, 1, "Text", "3;0:999",,,True);
}

function GetServerDetails(out ServerResponseLine ServerState)
{
    Super.GetServerDetails(ServerState);
    AddServerDetail(ServerState, "ShowdownVersion", ReleaseVersion);
    AddServerDetail(ServerState, "RoundTimeLimit", RoundTimeLimit);
    AddServerDetail(ServerState, "bImmediatePowerups", bImmediatePowerups);
    AddServerDetail(ServerState, "bDisableRedeemer", bDisableRedeemer);
    AddServerDetail(ServerState, "SuddenDeathHealthDamage", SuddenDeathHealthDamage);
    AddServerDetail(ServerState, "SuddenDeathArmorDamage", SuddenDeathArmorDamage);
}

function Controller FindLastStandingPlayer()
{
    local Controller C;
    local Controller LastPlayer;
    local int LivingCount;

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsLivingDraftPlayer(C))
        {
            LastPlayer = C;
            LivingCount++;
        }

    if (LivingCount == 1)
        return LastPlayer;

    return None;
}

function Controller FindRoundWinner()
{
    local Controller C;
    local int TeamLiving[2];

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsLivingDraftPlayer(C) && (C.PlayerReplicationInfo.Team != None)
            && (C.PlayerReplicationInfo.Team.TeamIndex < 2))
            TeamLiving[C.PlayerReplicationInfo.Team.TeamIndex]++;

    if ((TeamLiving[0] > 0) && (TeamLiving[1] == 0))
        return FindLivingPlayerOnTeam(0);
    if ((TeamLiving[1] > 0) && (TeamLiving[0] == 0))
        return FindLivingPlayerOnTeam(1);

    return None;
}

function Controller FindLivingPlayerOnTeam(int TeamIndex)
{
    local Controller C;

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsLivingDraftPlayer(C) && (C.PlayerReplicationInfo.Team != None)
            && (C.PlayerReplicationInfo.Team.TeamIndex == TeamIndex))
            return C;

    return None;
}

function int CountLivingPlayersOnTeam(int TeamIndex)
{
    local Controller C;
    local int LivingCount;

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsLivingDraftPlayer(C) && (C.PlayerReplicationInfo.Team != None)
            && (C.PlayerReplicationInfo.Team.TeamIndex == TeamIndex))
            LivingCount++;

    return LivingCount;
}

function string GetShowdownTeamName(byte TeamIndex)
{
    if (TeamIndex == 0)
        return "Red";
    if (TeamIndex == 1)
        return "Blue";
    return "Neutral";
}

function string GetShowdownTeamColorCode(byte TeamIndex)
{
    if (TeamIndex == 0)
        return class'ShowdownColorDeathMessage'.Static.ColorCode(class'ShowdownChatMessage'.Default.RedTeamColor);
    if (TeamIndex == 1)
        return class'ShowdownColorDeathMessage'.Static.ColorCode(class'ShowdownChatMessage'.Default.BlueTeamColor);
    return class'ShowdownColorDeathMessage'.Static.ColorCode(class'ShowdownChatMessage'.Default.DrawColor);
}

function string GetShowdownWhiteColorCode()
{
    return class'ShowdownColorDeathMessage'.Static.ColorCode(class'ShowdownChatMessage'.Default.DrawColor);
}

function BroadcastPlayerOut(Controller Eliminated)
{
    local byte EliminatedTeam;

    if ((Eliminated == None) || (Eliminated.PlayerReplicationInfo == None)
        || (Eliminated.PlayerReplicationInfo.Team == None))
        return;

    EliminatedTeam = Eliminated.PlayerReplicationInfo.Team.TeamIndex;
    if (EliminatedTeam >= 2)
        return;

    Broadcast(self,
        GetShowdownTeamColorCode(EliminatedTeam)
        $ StripColor(Eliminated.PlayerReplicationInfo.PlayerName)
        $ " (" $ GetShowdownTeamName(EliminatedTeam) $ ") is out!"
        $ GetShowdownWhiteColorCode(), 'Say');
}

function BroadcastRoundResult(Controller Winner)
{
    local Controller CurrentController;
    local byte WinnerTeam;
    local name WinnerAnnouncement;
    local string WinnerText;

    if ((Winner == None) || (Winner.PlayerReplicationInfo == None)
        || (Winner.PlayerReplicationInfo.Team == None))
        return;

    WinnerTeam = Winner.PlayerReplicationInfo.Team.TeamIndex;
    if (WinnerTeam >= 2)
        return;

    if (Teams[WinnerTeam].Score + 1 >= GoalScore)
        WinnerText = " team wins the match!";
    else
        WinnerText = " team wins the round!";

    Broadcast(self,
        GetShowdownTeamColorCode(WinnerTeam)
        $ GetShowdownTeamName(WinnerTeam)
        $ WinnerText
        $ GetShowdownWhiteColorCode(), 'CriticalEvent');

    if (WinnerTeam == 0)
        WinnerAnnouncement = 'red_team_wins_the_round';
    else
        WinnerAnnouncement = 'blue_team_wins_the_round';

    for (CurrentController = Level.ControllerList;
        CurrentController != None;
        CurrentController = CurrentController.NextController)
        if (PlayerController(CurrentController) != None)
            PlayerController(CurrentController).QueueAnnouncement(WinnerAnnouncement, 1);
}

function BroadcastDrawResult()
{
    local Controller CurrentController;

    Broadcast(self, GetShowdownWhiteColorCode() $ "DRAW!" $ GetShowdownWhiteColorCode(), 'CriticalEvent');
    for (CurrentController = Level.ControllerList;
        CurrentController != None;
        CurrentController = CurrentController.NextController)
        if (PlayerController(CurrentController) != None)
            PlayerController(CurrentController).QueueAnnouncement('Draw_Game', 1);
}

function AnnounceLastManStanding()
{
    local int TeamIndex;
    local Controller LastMan;
    local PlayerController LastManController;

    for (TeamIndex = 0; TeamIndex < 2; TeamIndex++)
    {
        if (((TeamIndex == 0) && bRedLastManAnnounced)
            || ((TeamIndex == 1) && bBlueLastManAnnounced)
            || (CountLivingPlayersOnTeam(TeamIndex) != 1)
            || (CountLivingPlayersOnTeam(1 - TeamIndex) <= 0))
            continue;

        LastMan = FindLivingPlayerOnTeam(TeamIndex);
        if (LastMan == None)
            continue;

        if (TeamIndex == 0)
            bRedLastManAnnounced = true;
        else
            bBlueLastManAnnounced = true;
        LastManController = PlayerController(LastMan);
        if ((LastManController != None) && IsLivingDraftPlayer(LastMan))
        {
            LastManController.ReceiveLocalizedMessage(
                class'ShowdownLastManMessage', 0, LastMan.PlayerReplicationInfo);
            LastManController.QueueAnnouncement('last_man_standing', 1);
        }
    }
}

function bool IsLivingDraftPlayer(Controller C)
{
    return IsDraftPlayer(C) && !C.PlayerReplicationInfo.bOutOfLives
        && (C.Pawn != None) && (C.Pawn.Health > 0);
}

function bool CanSpectate(PlayerController Viewer, bool bOnlySpectator, actor ViewTarget)
{
    local Controller TargetController;
    local Pawn TargetPawn;

    if (bOnlySpectator)
        return Super.CanSpectate(Viewer, bOnlySpectator, ViewTarget);

    if ((Viewer == None) || (Viewer.PlayerReplicationInfo == None))
        return false;

    TargetController = Controller(ViewTarget);
    if (TargetController != None)
        return IsLivingDraftPlayer(TargetController)
            && (TargetController.PlayerReplicationInfo.Team == Viewer.PlayerReplicationInfo.Team);

    TargetPawn = Pawn(ViewTarget);
    return (TargetPawn != None) && IsLivingDraftPlayer(TargetPawn.Controller)
        && (TargetPawn.Controller.PlayerReplicationInfo.Team == Viewer.PlayerReplicationInfo.Team);
}

function bool AllowBecomeActivePlayer(PlayerController Player)
{
    if ((Player != None) && (Player.PlayerReplicationInfo != None)
        && Player.PlayerReplicationInfo.bOutOfLives
        && ((RoundState == SHOWDOWN_IN_PROGRESS) || (RoundState == SHOWDOWN_SUDDEN_DEATH)))
        return false;

    return Super.AllowBecomeActivePlayer(Player);
}

function AwardRoundPoint(Controller Winner, optional bool bEndMatch)
{
    local int TeamIndex;

    if (bRoundWinnerScored || !IsDraftPlayer(Winner)
        || (Winner.PlayerReplicationInfo.Team == None))
        return;

    TeamIndex = Winner.PlayerReplicationInfo.Team.TeamIndex;
    if (TeamIndex >= 2)
        return;

    bRoundWinnerScored = true;
    DraftFirstTeam = 1 - TeamIndex;
    Teams[TeamIndex].Score += 1;
    Teams[TeamIndex].NetUpdateTime = Level.TimeSeconds - 1.0;
    TeamScoreEvent(TeamIndex, 1, "showdown_round");

    if (bEndMatch || (Teams[TeamIndex].Score >= GoalScore))
    {
        RoundState = SHOWDOWN_ROUND_OVER;
        PublishSpawnState();
        EndGame(Winner.PlayerReplicationInfo, "teamscorelimit");
        return;
    }

    QueueNextRound();
}

function QueueNextRound()
{
    RoundState = SHOWDOWN_ROUND_OVER;
    RoundTransitionEndTime = Level.TimeSeconds + SHOWDOWN_ROUND_COUNTDOWN_DELAY;
    PublishSpawnState();
    QueueRoundStartCountdown();
}

function QueueRoundStartCountdown()
{
    local Controller CurrentController;

    for (CurrentController = Level.ControllerList;
        CurrentController != None;
        CurrentController = CurrentController.NextController)
        if (PlayerController(CurrentController) != None)
        {
            PlayerController(CurrentController).QueueAnnouncement('NewRoundIn', 1);
            PlayerController(CurrentController).QueueAnnouncement('Three', 1);
            PlayerController(CurrentController).QueueAnnouncement('Two', 1);
            PlayerController(CurrentController).QueueAnnouncement('One', 1);
        }
}

function ResetRoundInventories()
{
    local Controller C;
    local Pawn PlayerPawn;

    for (C = Level.ControllerList; C != None; C = C.NextController)
    {
        if (!IsDraftPlayer(C) || (C.Pawn == None))
            continue;

        PlayerPawn = C.Pawn;
        while (PlayerPawn.Inventory != None)
            PlayerPawn.Inventory.Destroy();
        PlayerPawn.Weapon = None;
        PlayerPawn.PendingWeapon = None;
        PlayerPawn.SelectedItem = None;
    }
}

function ResetRoundWeaponSpawns()
{
    // RestoreRoundPickups resets retained weapons alongside every other map pickup.
    DisableRedeemerChargers();
}

function bool IsRedeemerWeaponBase(xWeaponBase WeaponBase)
{
    return (WeaponBase != None)
        && (WeaponBase.WeaponType != None)
        && ClassIsChildOf(WeaponBase.WeaponType, class'Redeemer');
}

function DisableRedeemerChargers()
{
    local xWeaponBase WeaponBase;

    if (!bDisableRedeemer)
        return;

    foreach AllActors(class'xWeaponBase', WeaponBase)
    {
        if (!IsRedeemerWeaponBase(WeaponBase))
            continue;

        WeaponBase.SetTimer(0.0, false);
        if (WeaponBase.myPickup != None)
            WeaponBase.myPickup.Destroy();
        WeaponBase.myPickup = None;
        WeaponBase.PowerUp = None;
        if (WeaponBase.myMarker != None)
        {
            WeaponBase.myMarker.markedItem = None;
            WeaponBase.myMarker.bSuperPickup = false;
        }
    }
}

function ResetRoundPowerupSpawns()
{
    local xPickUpBase PowerupBase;
    local Pickup PowerupPickup;

    if (!bImmediatePowerups)
    {
        foreach AllActors(class'xPickUpBase', PowerupBase)
            if (xWeaponBase(PowerupBase) == None && PowerupBase.myPickup != None
                && PowerupBase.myPickup.IsInState('WaitingForMatch'))
                PowerupBase.myPickup.MatchStarting();
        return;
    }

    foreach AllActors(class'xPickUpBase', PowerupBase)
    {
        if (xWeaponBase(PowerupBase) != None)
            continue;

        PowerupPickup = PowerupBase.myPickup;
        if ((PowerupPickup == None) || PowerupPickup.bDeleteMe)
        {
            PowerupBase.myPickup = None;
            PowerupBase.SpawnPickup();
            PowerupPickup = PowerupBase.myPickup;
        }

        if (PowerupPickup != None)
        {
            PowerupPickup.bHidden = false;
            PowerupPickup.LifeSpan = 0.0;
            PowerupPickup.SetTimer(0.0, false);
            if (PowerupPickup.myMarker != None)
                PowerupPickup.myMarker.bSuperPickup = false;
            PowerupPickup.NetUpdateTime = Level.TimeSeconds - 1.0;
            PowerupPickup.GotoState('Pickup', 'Begin');
        }
    }
}

function ResetRoundTimers()
{
    DraftEndTime = 0.0;
    RoundEndTime = 0.0;
    RoundTransitionEndTime = 0.0;
    if (RoundTimer != None)
        RoundTimer.SetTimer(1.0, true);
}

function BeginNextRound()
{
    local Controller C;
    local Pawn OldPawn;

    RoundState = SHOWDOWN_ROUND_OVER;
    ResetRoundTimers();
    bSpawnCapacityBlocked=false;
    PublishSpawnState();

    ResetRoundInventories();
    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsDraftPlayer(C))
        {
            CaptureRoundSpree(C);
            if (C.Pawn == None)
                continue;
            OldPawn = C.Pawn;
            C.UnPossess();
            OldPawn.Destroy();
        }

    ResetRoundWeaponSpawns();
    RestoreRoundPickups();
    InitializeSpawnPoints();
    DraftPlayerCount = 0;
    DraftPlayerIndex = 0;
    ResetRoundLives();
    AddCurrentPlayersToDraft();
    RoundNumber++;
    RoundState = SHOWDOWN_DRAFTING;
    bRoundWinnerScored = false;
    bRoundCheckPending = false;
    bRedLastManAnnounced = false;
    bBlueLastManAnnounced = false;
    PublishSpawnState();
    BeginNextDraftTurn();
}

function ResetRoundLives()
{
    local Controller C;

    for (C = Level.ControllerList; C != None; C = C.NextController)
        if (IsDraftPlayer(C) && (C.PlayerReplicationInfo != None))
        {
            C.PlayerReplicationInfo.bOutOfLives = false;
            C.PlayerReplicationInfo.NumLives = 0;
        }
}

function PublishSpawnState()
{
    local int i;
    local Controller DraftPlayer;
    local PlayerReplicationInfo DraftPRI;

    if (ShowdownGRI == None)
        return;

    ShowdownGRI.ShowdownRoundState = RoundState;
    ShowdownGRI.RoundNumber = RoundNumber;
    ShowdownGRI.SuddenDeathHealthDamage = SuddenDeathHealthDamage;
    ShowdownGRI.SuddenDeathArmorDamage = SuddenDeathArmorDamage;
    ShowdownGRI.bSpawnDraftActive = (RoundState == SHOWDOWN_DRAFTING);
    ShowdownGRI.SelectionEndTime = DraftEndTime;
    ShowdownGRI.SelectionSecondsRemaining = Max(0, int(DraftEndTime - Level.TimeSeconds + 0.99));
    ShowdownGRI.bTeamAreaSpawns = bSpawnInTeamArea;
    ShowdownGRI.SpawnDraftWarning="";
    if (bSpawnCapacityBlocked)
        ShowdownGRI.SpawnDraftWarning="NO SAFE OVERFLOW START - WAITING FOR A FREE START";
    ShowdownGRI.ActivePicker = None;
    if ((RoundState == SHOWDOWN_DRAFTING) && (DraftPlayerIndex < DraftPlayerCount)
        && (DraftPlayers[DraftPlayerIndex] != None))
    {
        DraftPlayer = DraftPlayers[DraftPlayerIndex];
        ShowdownGRI.ActivePicker = DraftPlayer.PlayerReplicationInfo;
    }
    ShowdownGRI.DraftPlayerCount = DraftPlayerCount;
    ShowdownGRI.DraftPlayerIndex = DraftPlayerIndex;
    for (i = 0; i < ArrayCount(DraftPlayers); i++)
    {
        DraftPlayer = DraftPlayers[i];
        if ((i < DraftPlayerCount) && (DraftPlayer != None))
        {
            DraftPRI = DraftPlayer.PlayerReplicationInfo;
            ShowdownGRI.SetDraftPlayer(i, DraftPRI);
        }
        else
            ShowdownGRI.SetDraftPlayer(i, None);
    }

    if (RoundState == SHOWDOWN_IN_PROGRESS)
        ShowdownGRI.RoundTimeRemaining = Max(0, int(RoundEndTime - Level.TimeSeconds + 0.5));
    else
        ShowdownGRI.RoundTimeRemaining = 0;

    for (i = 0; i < SpawnPointCount; i++)
        if (SpawnOwners[i] != None)
            ShowdownGRI.SetSpawnState(i, 1, GetControllerTeamIndex(SpawnOwners[i]));

    ShowdownGRI.NetUpdateTime = Level.TimeSeconds - 1.0;
}

defaultproperties
{
    SpawnPickTime=15.000000
    RoundTimeLimit=180
    GoalScore=5
    bImmediatePowerups=false
    bDisableRedeemer=true
    SuddenDeathHealthDamage=5
    SuddenDeathArmorDamage=5
    GameName="Showdown v5"
    Acronym="SD"
    Description="A round-based team battle with one-time pickups and player-selected starting locations."
    DeathMessageClass=class'ShowdownColorDeathMessage'
    HUDType="Showdown_v5.ShowdownHUD"
    LoginMenuClass="Showdown_v5.ShowdownPlayerLoginMenu"
    PlayerControllerClassName="Showdown_v5.ShowdownPlayerController"
    GameReplicationInfoClass=class'ShowdownGameReplicationInfo'
    MutatorClass="Showdown_v5.ShowdownMutator"
    ScoreBoardType="Showdown_v5.ShowdownScoreBoard"
    TimeLimit=0
    bWeaponStay=false
    bScoreTeamKills=false
    bDelayedStart=true
}
