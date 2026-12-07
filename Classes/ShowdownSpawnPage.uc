class ShowdownSpawnPage extends GUIPage;

// The draft is picked on the map: click a spawn pin. The HUD draws the whole
// screen; this page only routes the mouse and tracks the pick sent to the server.

// Map clicks are normally taken by ShowdownSpawnInteraction (the GUIController
// keeps mouse buttons natively); the button below is a fallback catcher.
var automated GUIButton b_MapClick;
var PlayerReplicationInfo LastPicker;
var int PendingSpawnIndex;
var bool bPickPending;
var float PickSentTime;

function bool DrawSelector(Canvas C)
{
    local ShowdownHUD HUD;
    local ShowdownGameReplicationInfo GRI;
    local ShowdownPlayerController PC;

    PC = ShowdownPlayerController(PlayerOwner());
    if (PC == None)
        return false;
    HUD = ShowdownHUD(PC.myHUD);
    GRI = ShowdownGameReplicationInfo(PC.Level.GRI);
    if (HUD == None || GRI == None)
        return false;

    if (LastPicker != GRI.ActivePicker)
    {
        LastPicker = GRI.ActivePicker;
        bPickPending = false;
    }
    // A pick the server rejected (turn changed, start just taken) must not lock
    // the screen: still our turn 2s later means it did not land, so allow another.
    if (bPickPending && (PC.Level.TimeSeconds - PickSentTime > 2.0))
        bPickPending = false;

    HUD.DraftMouseX = Controller.MouseX;
    HUD.DraftMouseY = Controller.MouseY;
    HUD.DraftNotice = "";
    if (bPickPending)
        HUD.DraftNotice = "SPAWN " $ string(PendingSpawnIndex + 1) $ " LOCKED IN - WAITING FOR SERVER";
    HUD.DrawSpawnMap(C, GRI);
    return false;
}

function bool SubmitPick(int Index)
{
    local ShowdownPlayerController PC;

    PC = ShowdownPlayerController(PlayerOwner());
    if (PC == None || bPickPending || !PC.SelectSpawnFromMenu(Index))
        return false;
    PendingSpawnIndex = Index;
    bPickPending = true;
    PickSentTime = PC.Level.TimeSeconds;
    return true;
}

// Pick whatever pin is under the given screen position.
function bool SubmitPickAt(float X, float Y)
{
    local ShowdownHUD HUD;
    local ShowdownGameReplicationInfo GRI;
    local int Index;

    HUD = ShowdownHUD(PlayerOwner().myHUD);
    GRI = ShowdownGameReplicationInfo(PlayerOwner().Level.GRI);
    if (HUD == None || GRI == None)
        return false;
    Index = HUD.FindSpawnAt(GRI, X, Y);
    if (Index < 0)
        return false;
    return SubmitPick(Index);
}

// Pick the pin the player sees highlighted; fall back to a hit-test at the
// cursor if the HUD has not drawn a hover this frame.
function bool SubmitHoveredPick()
{
    local ShowdownHUD HUD;

    HUD = ShowdownHUD(PlayerOwner().myHUD);
    if (HUD != None && HUD.HoveredSpawnIndex >= 0)
        return SubmitPick(HUD.HoveredSpawnIndex);
    return SubmitPickAt(Controller.MouseX, Controller.MouseY);
}

// The press is handled as well as the click: OnClick only fires when the
// release lands on the control that took the press, and a press is enough.
function HandleMapPress(GUIComponent Sender, bool bRepeat)
{
    if (!bRepeat)
        SubmitHoveredPick();
}

function bool HandleMapClick(GUIComponent Sender)
{
    SubmitHoveredPick();
    return true;
}

function bool HandleKeyEvent(out byte Key, out byte State, float Delta)
{
    // Fallback in case a mouse press does reach the page.
    if (Key != 1 || State != 1)
        return false;
    return SubmitHoveredPick();
}

defaultproperties
{
    Begin Object Class=GUIButton Name=MapClickCatcher
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        Caption=""
        StyleName="NoBackground"
        bTabStop=False
        bBoundToParent=True
        bScaleToParent=True
        OnClick=HandleMapClick
        OnMousePressed=HandleMapPress
    End Object
    b_MapClick=MapClickCatcher

    bRenderWorld=True
    bPauseIfPossible=False
    bCaptureInput=True
    bRequire640x480=False
    bAllowedAsLast=True
    OnDraw=DrawSelector
    OnKeyEvent=HandleKeyEvent
    OnClick=HandleMapClick
    OnMousePressed=HandleMapPress
    Background=None
    OpenSound=None
    CloseSound=None
}
