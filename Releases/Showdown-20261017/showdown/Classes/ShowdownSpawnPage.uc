class ShowdownSpawnPage extends GUIPage;

var automated GUIListBox lb_SpawnPointsLeft;
var automated GUIListBox lb_SpawnPointsRight;
var string SpawnListSignature;
var PlayerReplicationInfo LastPicker;
var int PendingSpawnIndex;
var bool bPickPending;

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    Super.InitComponent(MyController, MyOwner);
    lb_SpawnPointsLeft.List.OnDrawItem = DrawLeftItem;
    lb_SpawnPointsRight.List.OnDrawItem = DrawRightItem;
    lb_SpawnPointsLeft.List.GetItemHeight = RowHeight;
    lb_SpawnPointsRight.List.GetItemHeight = RowHeight;
    lb_SpawnPointsLeft.List.bHotTrack = true;
    lb_SpawnPointsRight.List.bHotTrack = true;
    lb_SpawnPointsLeft.List.bHotTrackSound = false;
    lb_SpawnPointsRight.List.bHotTrackSound = false;
    lb_SpawnPointsLeft.List.bDrawSelectionBorder = false;
    lb_SpawnPointsRight.List.bDrawSelectionBorder = false;
    SetTimer(0.15, true);
    UpdateSpawnList();
}

event Timer()
{
    UpdateSpawnList();
}

function float RowHeight(Canvas C)
{
    return FMax(22, C.SizeY * 0.039);
}

function string GetSpawnListSignature(ShowdownGameReplicationInfo GRI)
{
    local string Signature;
    local int i;
    Signature = string(GRI.RoundNumber) $ ":" $ string(GRI.SpawnCount)
        $ ":" $ string(GRI.bTeamAreaSpawns);
    if (PlayerOwner().PlayerReplicationInfo != None)
        Signature = Signature $ ":" $ string(PlayerOwner().PlayerReplicationInfo.Team);
    for (i = 0; i < GRI.SpawnCount; i++)
        Signature = Signature $ ":" $ string(GRI.GetSpawnState(i))
            $ ":" $ string(GRI.GetSpawnTeam(i)) $ ":" $ string(GRI.GetSpawnLocation(i));
    for (i = 0; i < GRI.WeaponCount; i++)
        Signature = Signature $ ":" $ string(GRI.GetWeaponType(i))
            $ ":" $ string(GRI.GetWeaponLocation(i));
    return Signature;
}

function UpdateSpawnList()
{
    local ShowdownGameReplicationInfo GRI;
    local ShowdownHUD HUD;
    local string Signature, Entry;
    local int i, Available, LeftCount, Added;
    if (PlayerOwner() == None || lb_SpawnPointsLeft.List == None || lb_SpawnPointsRight.List == None)
        return;
    GRI = ShowdownGameReplicationInfo(PlayerOwner().Level.GRI);
    HUD = ShowdownHUD(PlayerOwner().myHUD);
    if (GRI == None || HUD == None || !GRI.bSpawnDraftActive)
        return;
    if (LastPicker != GRI.ActivePicker)
    {
        LastPicker = GRI.ActivePicker;
        bPickPending = false;
    }
    Signature = GetSpawnListSignature(GRI);
    if (Signature == SpawnListSignature)
        return;
    SpawnListSignature = Signature;
    lb_SpawnPointsLeft.List.Clear();
    lb_SpawnPointsRight.List.Clear();
    for (i = 0; i < GRI.SpawnCount; i++)
        if (GRI.IsSpawnAvailable(i, PlayerOwner().PlayerReplicationInfo))
            Available++;
    LeftCount = (Available + 1) / 2;
    for (i = 0; i < GRI.SpawnCount; i++)
    {
        if (!GRI.IsSpawnAvailable(i, PlayerOwner().PlayerReplicationInfo))
            continue;
        Entry = "START " $ string(i+1) $ "  /  " $ HUD.SpawnDescription(GRI,i);
        if (Added < LeftCount)
            lb_SpawnPointsLeft.List.Add(Entry,,string(i));
        else
            lb_SpawnPointsRight.List.Add(Entry,,string(i));
        Added++;
    }
    if (Available == 0)
        lb_SpawnPointsLeft.List.Add("No available starts",,"-1");
}

function bool DrawSelector(Canvas C)
{
    local ShowdownHUD HUD;
    local ShowdownGameReplicationInfo GRI;
    local ShowdownPlayerController PC;
    local float X,Y,D,Best,SX,SY;
    local color OldColor;
    local byte OldStyle;
    local font OldFont;
    local int i;
    PC = ShowdownPlayerController(PlayerOwner());
    if (PC == None)
        return false;
    HUD = ShowdownHUD(PC.myHUD);
    GRI = ShowdownGameReplicationInfo(PC.Level.GRI);
    if (HUD == None || GRI == None)
        return false;
    SX=C.FontScaleX; SY=C.FontScaleY; OldColor=C.DrawColor; OldStyle=C.Style; OldFont=C.Font;
    HUD.HoveredSpawnIndex = -1;
    HUD.DrawSpawnMap(C,GRI);
    Best = 484;
    for (i=0;i<GRI.SpawnCount;i++)
    {
        if (!GRI.IsSpawnAvailable(i,PC.PlayerReplicationInfo))
            continue;
        HUD.GetShowdownMapPosition(GRI,GRI.GetSpawnLocation(i),X,Y);
        D = Square(Controller.MouseX-X) + Square(Controller.MouseY-Y);
        if (D < Best)
        {
            Best = D;
            HUD.HoveredSpawnIndex = i;
        }
    }
    if (HUD.HoveredSpawnIndex >= 0)
    {
        i = HUD.HoveredSpawnIndex;
        HUD.GetShowdownMapPosition(GRI,GRI.GetSpawnLocation(i),X,Y);
        C.Style = 5;
        C.Font = HUD.GetConsoleFont(C);
        C.FontScaleX=FClamp(720.0/C.SizeY,1.0,1.5); C.FontScaleY=C.FontScaleX;
        HUD.DrawSpawnMarker(C,GRI,i,X,Y);
        HUD.Label(C,"START " $ string(i+1) $ " / " $ HUD.SpawnDescription(GRI,i),C.SizeX*0.59,C.SizeY*0.675,C.MakeColor(108,218,222,255),C.SizeX*0.35);
    }
    if (bPickPending)
    {
        C.Font = HUD.GetConsoleFont(C);
        C.FontScaleX=FClamp(720.0/C.SizeY,1.0,1.5); C.FontScaleY=C.FontScaleX;
        HUD.Label(C,"START " $ string(PendingSpawnIndex+1) $ " SENT - WAITING FOR SERVER",C.SizeX*0.35,C.SizeY*0.635,C.MakeColor(108,218,222,255));
    }
    C.FontScaleX=SX; C.FontScaleY=SY; C.DrawColor=OldColor; C.Style=OldStyle; C.Font=OldFont;
    return false;
}

function DrawLeftItem(Canvas C,int Item,float X,float Y,float W,float H,bool Selected,bool Pending)
{
    DrawSpawnItem(C,lb_SpawnPointsLeft.List,Item,X,Y,W,H,Selected,Pending);
}

function DrawRightItem(Canvas C,int Item,float X,float Y,float W,float H,bool Selected,bool Pending)
{
    DrawSpawnItem(C,lb_SpawnPointsRight.List,Item,X,Y,W,H,Selected,Pending);
}

function DrawSpawnItem(Canvas C,GUIList List,int Item,float X,float Y,float W,float H,bool Selected,bool Pending)
{
    local ShowdownHUD HUD;
    local float SX,SY;
    local color OldColor;
    local byte OldStyle;
    local font OldFont;
    HUD = ShowdownHUD(PlayerOwner().myHUD);
    if (HUD == None || !List.IsValidIndex(Item))
        return;
    SX=C.FontScaleX; SY=C.FontScaleY; OldColor=C.DrawColor; OldStyle=C.Style; OldFont=C.Font;
    C.Font=HUD.GetConsoleFont(C);
    C.FontScaleX=FClamp(720.0/C.SizeY,1.0,1.5); C.FontScaleY=C.FontScaleX;
    C.Style=5;
    HUD.Panel(C,X,Y,W,H-2,C.MakeColor(19,34,49,245));
    if (Selected || Pending)
    {
        HUD.Panel(C,X,Y,W,H-2,C.MakeColor(35,65,80,255));
        HUD.Panel(C,X,Y,2,H-2,C.MakeColor(108,218,222,255));
    }
    HUD.Label(C,List.Elements[Item].Item,X+10,Y+3,C.MakeColor(214,232,242,255),W-20);
    C.FontScaleX=SX; C.FontScaleY=SY; C.DrawColor=OldColor; C.Style=OldStyle; C.Font=OldFont;
}

function bool SubmitPick(int Index)
{
    local ShowdownPlayerController PC;
    PC=ShowdownPlayerController(PlayerOwner());
    if (PC == None || !PC.SelectSpawnFromMenu(Index))
        return false;
    PendingSpawnIndex=Index;
    bPickPending=true;
    return true;
}

function bool HandleSpawnClick(GUIComponent Sender)
{
    local GUIList List;
    if (Sender == lb_SpawnPointsLeft)
        List=lb_SpawnPointsLeft.List;
    else if (Sender == lb_SpawnPointsRight)
        List=lb_SpawnPointsRight.List;
    if (List != None && List.IsValid())
        SubmitPick(int(List.GetExtra()));
    return true;
}

function bool HandleKeyEvent(out byte Key,out byte State,float Delta)
{
    local ShowdownHUD HUD;
    if (Key != 1 || State != 1)
        return false;
    HUD=ShowdownHUD(PlayerOwner().myHUD);
    if (HUD != None && HUD.HoveredSpawnIndex >= 0)
        return SubmitPick(HUD.HoveredSpawnIndex);
    return false;
}

defaultproperties
{
    Begin Object Class=ShowdownSpawnListBox Name=SpawnPointListLeft
        WinLeft=0.35
        WinTop=0.715
        WinWidth=0.295
        WinHeight=0.21
        TabOrder=0
        bVisibleWhenEmpty=True
        OnClick=HandleSpawnClick
    End Object
    lb_SpawnPointsLeft=SpawnPointListLeft

    Begin Object Class=ShowdownSpawnListBox Name=SpawnPointListRight
        WinLeft=0.655
        WinTop=0.715
        WinWidth=0.295
        WinHeight=0.21
        TabOrder=1
        bVisibleWhenEmpty=True
        OnClick=HandleSpawnClick
    End Object
    lb_SpawnPointsRight=SpawnPointListRight

    bRenderWorld=True
    bPauseIfPossible=False
    bCaptureInput=True
    bRequire640x480=False
    bAllowedAsLast=True
    OnDraw=DrawSelector
    OnKeyEvent=HandleKeyEvent
    Background=None
    OpenSound=None
    CloseSound=None
}
