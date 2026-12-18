class ShowdownPlayerController extends xPlayer;

var bool bLoggedSpawnMenuState;
var bool bLoggedSpawnMenuEntry;
// Set when the server picked our start because the draft timer ran out.
var int AutoSpawnIndex;
var float AutoSpawnTime;

replication
{
    reliable if (Role < ROLE_Authority)
        ServerSelectSpawn;
    reliable if (Role == ROLE_Authority)
        ClientSpawnAutoAssigned;
}

simulated function ClientSpawnAutoAssigned(int SpawnIndex)
{
    AutoSpawnIndex = SpawnIndex;
    AutoSpawnTime = Level.TimeSeconds;
    log("SHOWDOWNMENU auto-assigned index="$SpawnIndex);
}

// True for a few seconds after the server auto-assigned our start.
simulated function bool HasRecentAutoSpawn()
{
    return (AutoSpawnIndex >= 0) && (Level.TimeSeconds - AutoSpawnTime < 5.0);
}

exec function ShowdownPick(int SpawnIndex)
{
    if (SpawnIndex >= 1)
        ServerSelectSpawn(SpawnIndex - 1);
}

function ServerSelectSpawn(int SpawnIndex)
{
    local ShowdownGame Game;

    if (Level.NetMode == NM_Client)
        return;

    log("SHOWDOWNMENU server select index="$SpawnIndex
        @"player="$PlayerReplicationInfo);

    Game = ShowdownGame(Level.Game);
    if (Game != None)
        Game.SelectSpawn(self, SpawnIndex);
}

function bool SelectSpawnFromMenu(int SpawnIndex)
{
    local ShowdownGameReplicationInfo GRI;

    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None)
    {
        log("SHOWDOWNMENU select rejected no gri index="$SpawnIndex);
        return false;
    }
    if (!GRI.bSpawnDraftActive)
    {
        log("SHOWDOWNMENU select rejected draft inactive index="$SpawnIndex);
        return false;
    }
    if (GRI.ActivePicker != PlayerReplicationInfo)
    {
        log("SHOWDOWNMENU select rejected not active picker index="$SpawnIndex
            @"activePicker="$GRI.ActivePicker
            @"localPRI="$PlayerReplicationInfo);
        return false;
    }
    if ((SpawnIndex < 0) || (SpawnIndex >= GRI.SpawnCount))
    {
        log("SHOWDOWNMENU select rejected invalid index="$SpawnIndex
            @"count="$GRI.SpawnCount);
        return false;
    }
    if (!GRI.IsSpawnAvailable(SpawnIndex, PlayerReplicationInfo))
    {
        log("SHOWDOWNMENU select rejected claimed index="$SpawnIndex
            @"state="$GRI.GetSpawnState(SpawnIndex));
        return false;
    }

    log("SHOWDOWNMENU select accepted index="$SpawnIndex);
    ServerSelectSpawn(SpawnIndex);
    return true;
}

simulated function UpdateShowdownMenu()
{
    local ShowdownGameReplicationInfo GRI;
    local GUIController MenuController;
    local GUIPage SpawnPage;
    local bool bOpened;
    local bool bHasGUIController;

    if (!bLoggedSpawnMenuEntry)
    {
        if (Player != None)
            bHasGUIController = Player.GUIController != None;

        log("SHOWDOWNMENU update player="$Player
            @"hasGUIController="$bHasGUIController
            @"gri="$(Level.GRI != None)
            @"netMode="$Level.NetMode);
        bLoggedSpawnMenuEntry = true;
    }

    if ((Player == None) || (Player.GUIController == None))
        return;

    MenuController = GUIController(Player.GUIController);
    if (MenuController == None)
        return;

    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None)
        return;

    SpawnPage = MenuController.FindMenuByClass(class'ShowdownSpawnPage');
    if (GRI.bSpawnDraftActive)
    {
        class'ShowdownSpawnInteraction'.static.Install(Player);
        if (SpawnPage == None)
        {
            bOpened = MenuController.OpenMenu(string(class'ShowdownSpawnPage'));
            SpawnPage = MenuController.FindMenuByClass(class'ShowdownSpawnPage');
            if (!bLoggedSpawnMenuState || bOpened || (SpawnPage != None))
            {
                log("SHOWDOWNMENU open="$bOpened
                    @"page="$SpawnPage
                    @"activePage="$MenuController.ActivePage
                    @"controllerActive="$MenuController.bActive);
                bLoggedSpawnMenuState = true;
            }
        }

    }
    else
    {
        bLoggedSpawnMenuState = false;
        if (SpawnPage != None)
            MenuController.RemoveMenu(SpawnPage);
    }
}

event PlayerTick(float DeltaTime)
{
    Super.PlayerTick(DeltaTime);
    UpdateShowdownMenu();
}

defaultproperties
{
    AutoSpawnIndex=-1
}
