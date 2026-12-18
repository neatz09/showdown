class ShowdownGameReplicationInfo extends GameReplicationInfo;

var byte ShowdownRoundState;
var int RoundNumber;
var int RoundTimeRemaining;
var bool bSpawnDraftActive;
var float SelectionEndTime;
var int SelectionSecondsRemaining;
var bool bTeamAreaSpawns;
var string SpawnDraftWarning;
var PlayerReplicationInfo ActivePicker;
var byte DraftPlayerCount;
var byte DraftPlayerIndex;
var PlayerReplicationInfo DraftPlayers[64];
var int SuddenDeathHealthDamage;
var int SuddenDeathArmorDamage;
var byte SpawnCount;
var vector SpawnLocations[64];
var byte SpawnTeams[64];
var byte SpawnStates[64];
var byte SpawnOwnerTeams[64];
var byte WeaponCount;
var vector WeaponLocations[64];
var byte WeaponTypes[64];
var byte PowerupCount;
var vector PowerupLocations[64];
var byte PowerupTypes[64];
// End-of-round summary: kills in order, then who was left standing.
var int SummaryRound;           // round the summary describes (0 = none yet)
var byte SummaryWinnerTeam;     // 0 red, 1 blue, 255 draw
var byte SummaryKillCount;
var string SummaryKiller[16];
var string SummaryVictim[16];
var string SummaryWeapon[16];
var byte SummaryKillerTeam[16];
var byte SummaryVictimTeam[16];
var byte SurvivorCount;
var string SurvivorName[16];
var byte SurvivorTeam[16];
var int SurvivorHealth[16];
var int SurvivorArmor[16];
var vector MapMin;
var vector MapMax;

function ClearRoundSummary()
{
    SummaryKillCount = 0;
    SurvivorCount = 0;
}

function AddRoundKill(string Killer, byte KillerTeam, string Victim, byte VictimTeam, string Weapon)
{
    if (SummaryKillCount >= ArrayCount(SummaryKiller))
        return;
    SummaryKiller[SummaryKillCount] = Killer;
    SummaryKillerTeam[SummaryKillCount] = KillerTeam;
    SummaryVictim[SummaryKillCount] = Victim;
    SummaryVictimTeam[SummaryKillCount] = VictimTeam;
    SummaryWeapon[SummaryKillCount] = Weapon;
    SummaryKillCount++;
}

function AddRoundSurvivor(string PlayerName, byte Team, int Health, int Armor)
{
    if (SurvivorCount >= ArrayCount(SurvivorName))
        return;
    SurvivorName[SurvivorCount] = PlayerName;
    SurvivorTeam[SurvivorCount] = Team;
    SurvivorHealth[SurvivorCount] = Health;
    SurvivorArmor[SurvivorCount] = Armor;
    SurvivorCount++;
}

function SetDraftPlayer(int Index, PlayerReplicationInfo Player)
{
    if ((Index < 0) || (Index >= ArrayCount(DraftPlayers)))
        return;

    DraftPlayers[Index] = Player;
}

function SetSpawnPoint(int Index, vector Location, byte Team, byte State)
{
    if ((Index < 0) || (Index >= ArrayCount(SpawnLocations)))
        return;

    SpawnLocations[Index] = Location;
    SpawnTeams[Index] = Team;
    SpawnStates[Index] = State;
    SpawnOwnerTeams[Index] = 255;
}

function SetSpawnState(int Index, byte State, byte OwnerTeam)
{
    if ((Index < 0) || (Index >= ArrayCount(SpawnStates)))
        return;

    SpawnStates[Index] = State;
    SpawnOwnerTeams[Index] = OwnerTeam;
}

function SetWeaponMarker(int Index, vector Location, byte WeaponType)
{
    if ((Index < 0) || (Index >= ArrayCount(WeaponLocations)))
        return;

    WeaponLocations[Index] = Location;
    WeaponTypes[Index] = WeaponType;
}

function SetPowerupMarker(int Index, vector Location, byte PowerupType)
{
    if ((Index < 0) || (Index >= ArrayCount(PowerupLocations)))
        return;

    PowerupLocations[Index] = Location;
    PowerupTypes[Index] = PowerupType;
}

simulated function vector GetSpawnLocation(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(SpawnLocations)))
        return vect(0,0,0);

    return SpawnLocations[Index];
}

simulated function byte GetSpawnTeam(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(SpawnTeams)))
        return 255;

    return SpawnTeams[Index];
}

simulated function byte GetSpawnState(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(SpawnStates)))
        return 1;

    return SpawnStates[Index];
}

simulated function byte GetSpawnOwnerTeam(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(SpawnOwnerTeams)))
        return 255;

    return SpawnOwnerTeams[Index];
}

simulated function vector GetWeaponLocation(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(WeaponLocations)))
        return vect(0,0,0);

    return WeaponLocations[Index];
}

simulated function byte GetWeaponType(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(WeaponTypes)))
        return 0;

    return WeaponTypes[Index];
}

simulated function vector GetPowerupLocation(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(PowerupLocations)))
        return vect(0,0,0);

    return PowerupLocations[Index];
}

simulated function byte GetPowerupType(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(PowerupTypes)))
        return 0;

    return PowerupTypes[Index];
}

simulated function PlayerReplicationInfo GetDraftPlayer(int Index)
{
    if ((Index < 0) || (Index >= ArrayCount(DraftPlayers)))
        return None;

    return DraftPlayers[Index];
}

simulated function bool IsSpawnAvailable(int Index, PlayerReplicationInfo Player)
{
    if ((Index < 0) || (Index >= SpawnCount) || (GetSpawnState(Index) != 0))
        return false;
    return !bTeamAreaSpawns || ((Player != None) && (Player.Team != None)
        && (GetSpawnTeam(Index) == Player.Team.TeamIndex));
}

replication
{
    reliable if ( bNetDirty && (Role == ROLE_Authority) )
        ShowdownRoundState, RoundNumber, RoundTimeRemaining, bSpawnDraftActive,
        SelectionEndTime, SelectionSecondsRemaining, bTeamAreaSpawns, SpawnDraftWarning, ActivePicker, DraftPlayerCount, DraftPlayerIndex,
        DraftPlayers, SuddenDeathHealthDamage,
        SuddenDeathArmorDamage, SpawnCount, SpawnLocations, SpawnTeams,
        SpawnStates, SpawnOwnerTeams, WeaponCount, WeaponLocations, WeaponTypes,
        PowerupCount, PowerupLocations, PowerupTypes, MapMin, MapMax,
        SummaryRound, SummaryWinnerTeam, SummaryKillCount, SummaryKiller, SummaryVictim,
        SummaryWeapon, SummaryKillerTeam, SummaryVictimTeam, SurvivorCount, SurvivorName,
        SurvivorTeam, SurvivorHealth, SurvivorArmor;
}

defaultproperties
{
    RemoteRole=ROLE_SimulatedProxy
}
