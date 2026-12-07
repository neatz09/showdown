class ShowdownPlayerController extends xPlayer;

var bool bLoggedSpawnMenuState;
var bool bLoggedSpawnMenuEntry;

replication
{
    reliable if (Role < ROLE_Authority)
        ServerSelectSpawn;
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

function bool SelectSpawnAtScreenPosition(float MouseX, float MouseY)
{
    local ShowdownGameReplicationInfo GRI;
    local ShowdownHUD HUD;
    local float Left;
    local float Top;
    local float Width;
    local float Height;
    local float X;
    local float Y;
    local float DeltaX;
    local float DeltaY;
    local float DistanceSquared;
    local float BestDistanceSquared;
    local vector SpawnLocation;
    local int i;
    local int BestIndex;

    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if ((GRI == None) || !GRI.bSpawnDraftActive
        || (GRI.ActivePicker != PlayerReplicationInfo))
        return false;

    HUD = ShowdownHUD(myHUD);
    if (HUD == None)
        return false;

    HUD.GetShowdownMapBounds(Left, Top, Width, Height);
    if ((Width <= 0.0) || (Height <= 0.0)
        || (MouseX < Left) || (MouseX > Left + Width)
        || (MouseY < Top) || (MouseY > Top + Height))
        return false;

    BestDistanceSquared = 484.0;
    BestIndex = -1;
    for (i = 0; i < GRI.SpawnCount; i++)
    {
        if (!GRI.IsSpawnAvailable(i, PlayerReplicationInfo))
            continue;

        SpawnLocation = GRI.GetSpawnLocation(i);
        if (!HUD.GetShowdownMapPosition(GRI, SpawnLocation, X, Y))
            continue;
        DeltaX = MouseX - X;
        DeltaY = MouseY - Y;
        DistanceSquared = DeltaX * DeltaX + DeltaY * DeltaY;
        if (DistanceSquared < BestDistanceSquared)
        {
            BestDistanceSquared = DistanceSquared;
            BestIndex = i;
        }
    }

    if (BestIndex < 0)
        return false;

    return SelectSpawnFromMenu(BestIndex);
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
