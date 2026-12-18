class ShowdownPlayerLink extends Actor;

// One per human player, owned by their PlayerController and replicated only to
// that player. It carries everything Showdown needs from the player controller
// (spawn picks up, auto-assign notices down, opening the draft screen and
// attaching the HUD overlay) so Showdown works with any controller class,
// including ones a mod such as WSUT installs.

// Set when the server picked our start because the draft timer ran out.
var int AutoSpawnIndex;
var float AutoSpawnTime;
var bool bLoggedSpawnMenuState;
var bool bLoggedSpawnMenuEntry;

replication
{
    reliable if (Role < ROLE_Authority)
        ServerSelectSpawn;
    reliable if (Role == ROLE_Authority)
        ClientSpawnAutoAssigned;
}

// The link for this controller (server side, or the local player's on a client).
static function ShowdownPlayerLink FindFor(Controller C)
{
    local ShowdownPlayerLink L;

    if (C == None)
        return None;
    foreach C.DynamicActors(class'ShowdownPlayerLink', L)
        if (L.Owner == C)
            return L;
    return None;
}

simulated function PlayerController PC()
{
    return PlayerController(Owner);
}

// True only where this link's player is the one sitting at this machine.
simulated function bool IsLocalPlayer()
{
    return (Level.NetMode != NM_DedicatedServer) && (PC() != None) && (Viewport(PC().Player) != None);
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

function ServerSelectSpawn(int SpawnIndex)
{
    local ShowdownGame Game;

    if (Level.NetMode == NM_Client || PC() == None)
        return;

    log("SHOWDOWNMENU server select index="$SpawnIndex
        @"player="$PC().PlayerReplicationInfo);

    Game = ShowdownGame(Level.Game);
    if (Game != None)
        Game.SelectSpawn(PC(), SpawnIndex);
}

simulated function bool SelectSpawnFromMenu(int SpawnIndex)
{
    local ShowdownGameReplicationInfo GRI;
    local PlayerReplicationInfo PRI;

    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None || PC() == None)
    {
        log("SHOWDOWNMENU select rejected no gri index="$SpawnIndex);
        return false;
    }
    PRI = PC().PlayerReplicationInfo;
    if (!GRI.bSpawnDraftActive)
    {
        log("SHOWDOWNMENU select rejected draft inactive index="$SpawnIndex);
        return false;
    }
    if (GRI.ActivePicker != PRI)
    {
        log("SHOWDOWNMENU select rejected not active picker index="$SpawnIndex
            @"activePicker="$GRI.ActivePicker
            @"localPRI="$PRI);
        return false;
    }
    if ((SpawnIndex < 0) || (SpawnIndex >= GRI.SpawnCount))
    {
        log("SHOWDOWNMENU select rejected invalid index="$SpawnIndex
            @"count="$GRI.SpawnCount);
        return false;
    }
    if (!GRI.IsSpawnAvailable(SpawnIndex, PRI))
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
    local PlayerController P;

    P = PC();
    if (!bLoggedSpawnMenuEntry)
    {
        log("SHOWDOWNMENU link controller="$P.Class
            @"hud="$P.myHUD
            @"netMode="$Level.NetMode);
        bLoggedSpawnMenuEntry = true;
    }

    // Re-attaches automatically if a mod replaces the HUD mid-game.
    class'ShowdownOverlay'.static.AttachTo(P, self);

    if ((P.Player == None) || (P.Player.GUIController == None))
        return;
    MenuController = GUIController(P.Player.GUIController);
    if (MenuController == None)
        return;
    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None)
        return;

    SpawnPage = MenuController.FindMenuByClass(class'ShowdownSpawnPage');
    if (GRI.bSpawnDraftActive)
    {
        class'ShowdownSpawnInteraction'.static.Install(P.Player);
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

simulated function Tick(float DeltaTime)
{
    if (IsLocalPlayer())
        UpdateShowdownMenu();
}

defaultproperties
{
    AutoSpawnIndex=-1
    RemoteRole=ROLE_SimulatedProxy
    bOnlyRelevantToOwner=True
    bAlwaysRelevant=True
    bHidden=True
}
