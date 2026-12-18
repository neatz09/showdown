class ShowdownTieClient extends Actor;

var MutShowdownTie Probe;
var int Command, LastCommand;
var bool bReady;
var float Changed;
var int Step;
var bool bReportedClasses;

replication
{
    reliable if (Role == ROLE_Authority)
        Command;
    reliable if (Role < ROLE_Authority)
        Ready, Report, Done;
}

function Ready() { bReady = True; }
function Report(bool Pass, string Detail) { Probe.Check(Pass, PlayerController(Owner).PlayerReplicationInfo.PlayerName $ ": " $ Detail); }
function Done(int Cmd) { Probe.ClientDone(PlayerController(Owner), Cmd); }

simulated function PostNetBeginPlay()
{
    Super.PostNetBeginPlay();
    if (Level.NetMode == NM_Client)
        SetTimer(0.1, True);
}

simulated function int FirstOpenPin(ShowdownOverlay HUD, ShowdownGameReplicationInfo GRI, PlayerController PC, out float X, out float Y)
{
    local int i;
    for (i = 0; i < GRI.SpawnCount; i++)
        if (GRI.IsSpawnAvailable(i, PC.PlayerReplicationInfo) && HUD.GetSpawnScreenPosition(i, X, Y))
        {
            Y -= 17;
            return i;
        }
    return -1;
}

simulated function bool HasClickInteraction(PlayerController PC)
{
    local int i;

    if (PC.Player == None || PC.Player.InteractionMaster == None)
        return false;
    for (i = 0; i < PC.Player.InteractionMaster.GlobalInteractions.Length; i++)
        if (ShowdownSpawnInteraction(PC.Player.InteractionMaster.GlobalInteractions[i]) != None)
            return true;
    return false;
}

simulated function Timer()
{
    local PlayerController PC;
    local ShowdownPlayerLink L;
    local ShowdownGameReplicationInfo GRI;
    local ShowdownOverlay HUD;
    local ShowdownSpawnPage Page;
    local GUIController GUI;
    local float X, Y;
    local int Pin;

    PC = PlayerController(Owner);
    if (PC == None || PC.myHUD == None || PC.Player == None)
        return;
    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None)
        return;
    if (!bReady)
    {
        PC.ClientCloseMenu(True, True);
        PC.MyHUD.bShowScoreBoard = False;
        bReady = True;
        Ready();
    }
    HUD = class'ShowdownOverlay'.static.FindFor(PC);
    L = class'ShowdownPlayerLink'.static.FindFor(PC);
    if (HUD == None || L == None)
        return;
    if (!bReportedClasses)
    {
        bReportedClasses = True;
        Report(True, "draft overlay attached (controller=" $ PC.Class $ " hud=" $ PC.myHUD.Class $ ")");
    }
    GUI = GUIController(PC.Player.GUIController);
    Page = ShowdownSpawnPage(GUI.FindMenuByClass(class'ShowdownSpawnPage'));

    // Command 7 for Blue: do not pick. The draft timer runs out, the server
    // auto-assigns a start and must tell this client which one.
    if (Command == 7 && LastCommand != 7 && PC.PlayerReplicationInfo.Team != None
        && PC.PlayerReplicationInfo.Team.TeamIndex == 1)
    {
        if (L.AutoSpawnIndex < 0)
            return;
        // Let the notice render for a moment, then capture it.
        if (Step < 5)
        {
            Step++;
            if (Step == 5)
                PC.ConsoleCommand("shot");
            return;
        }
        Step = 0;
        Report(GRI.GetSpawnState(L.AutoSpawnIndex) != 0 && GRI.GetSpawnOwnerTeam(L.AutoSpawnIndex) == 1,
            "timed-out pick is auto-assigned and the client is told (spawn " $ (L.AutoSpawnIndex + 1) $ ")");
        Report(InStr(HUD.AutoSpawnText(GRI, L.AutoSpawnIndex), "AUTO-ASSIGNED") >= 0, "auto-assign notice text is built");
        LastCommand = Command;
        Done(Command);
        return;
    }
    // Command 1: when it is my turn, hover a pin, screenshot, click it.
    if ((Command == 1 || Command == 3 || Command == 5 || Command == 7) && LastCommand != Command)
    {
        if (GRI.ActivePicker != PC.PlayerReplicationInfo || Page == None)
        {
            Step = 0;
            return;
        }
        if (Changed == 0)
        {
            Changed = Level.TimeSeconds;
            return;
        }
        if (Level.TimeSeconds - Changed < 2.5)
            return;
        Pin = FirstOpenPin(HUD, GRI, PC, X, Y);
        if (Step == 0)
        {
            Report(HUD.bFloorReady && HUD.FloorRunRow.Length > 0, "floor plan built from path network (runs=" $ HUD.FloorRunRow.Length $ ")");
            Report(HUD.SpawnScreenCount == GRI.SpawnCount && GRI.SpawnCount > 0, "every spawn has a pin (" $ HUD.SpawnScreenCount $ "/" $ GRI.SpawnCount $ ")");
            Report(Pin >= 0, "an open pin is on screen");
            Step = 1;
            return;
        }
        if (Step == 1)
        {
            Report(HUD.FindSpawnAt(GRI, X, Y) == Pin, "hit-test on the pin head finds that pin");
            PC.ConsoleCommand("shot");
            Step = 2;
            return;
        }
        Report(HasClickInteraction(PC), "map click interaction is installed");
        if (Command == 5)
        {
            Report(HUD.bRandomButtonShown && HUD.RandomButtonW > 0, "RANDOM button is shown on my turn");
            Report(Page.SubmitRandomPick() && Page.bPickPending, "RANDOM button submits a pick");
        }
        else
            Report(Page.SubmitPickAt(X, Y) && Page.bPickPending, "map click on the pin submits the pick");
        LastCommand = Command;
        Changed = 0;
        Step = 0;
        Done(Command);
        return;
    }
    // Command 2+: screenshot on request.
    if ((Command == 2 || Command == 4 || Command == 6 || Command == 8 || Command == 9) && Command != LastCommand)
    {
        if (Changed == 0)
        {
            Changed = Level.TimeSeconds;
            return;
        }
        if (Level.TimeSeconds - Changed < 1.0)
            return;
        if (Command == 6 && PC.PlayerReplicationInfo.Team != None && PC.PlayerReplicationInfo.Team.TeamIndex == 1)
            Report(GRI.SummaryRound == 3 && GRI.SummaryWinnerTeam == 1 && GRI.SummaryKillCount == 1
                && GRI.SurvivorCount == 1 && GRI.SurvivorName[0] == PC.PlayerReplicationInfo.PlayerName,
                "round summary reaches the client (round=" $ GRI.SummaryRound $ " kills=" $ GRI.SummaryKillCount $ " survivors=" $ GRI.SurvivorCount $ ")");
        if (Command == 9)
            PC.ConsoleCommand("disconnect");
        else
            PC.ConsoleCommand("shot");
        LastCommand = Command;
        Changed = 0;
        Done(Command);
    }
}

defaultproperties
{
    RemoteRole=ROLE_SimulatedProxy
    bOnlyRelevantToOwner=True
    bAlwaysRelevant=True
    bHidden=True
}
