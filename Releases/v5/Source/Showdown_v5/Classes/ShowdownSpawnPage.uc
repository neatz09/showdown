class ShowdownSpawnPage extends GUIPage;

// The draft is picked on the map: click a spawn pin. ShowdownOverlay draws the
// whole screen; this page only routes the mouse and tracks the pick sent to the
// server through the player's ShowdownPlayerLink.

// Map clicks arrive through ShowdownSpawnInteraction: the GUIController keeps
// mouse buttons natively, so neither this page nor its controls ever see them.
var PlayerReplicationInfo LastPicker;
var int PendingSpawnIndex;
var bool bPickPending;
var float PickSentTime;

function ShowdownOverlay Overlay()
{
    return class'ShowdownOverlay'.static.FindFor(PlayerOwner());
}

function ShowdownPlayerLink Link()
{
    return class'ShowdownPlayerLink'.static.FindFor(PlayerOwner());
}

function bool DrawSelector(Canvas C)
{
    local ShowdownOverlay HUD;
    local ShowdownGameReplicationInfo GRI;
    local PlayerController PC;
    local ShowdownPlayerLink L;

    PC = PlayerOwner();
    if (PC == None)
        return false;
    HUD = Overlay();
    L = Link();
    GRI = ShowdownGameReplicationInfo(PC.Level.GRI);
    if (HUD == None || L == None || GRI == None)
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
    else if (L.HasRecentAutoSpawn())
        HUD.DraftNotice = HUD.AutoSpawnText(GRI, L.AutoSpawnIndex);
    HUD.DrawSpawnMap(C, GRI);
    return false;
}

function bool SubmitPick(int Index)
{
    local ShowdownPlayerLink L;

    L = Link();
    if (L == None || bPickPending || !L.SelectSpawnFromMenu(Index))
        return false;
    PendingSpawnIndex = Index;
    bPickPending = true;
    PickSentTime = L.Level.TimeSeconds;
    return true;
}

// Pick whatever pin is under the given screen position.
function bool SubmitPickAt(float X, float Y)
{
    local ShowdownOverlay HUD;
    local ShowdownGameReplicationInfo GRI;
    local int Index;

    HUD = Overlay();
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
function bool SubmitRandomPick()
{
    local ShowdownOverlay HUD;
    local int Index;

    HUD = Overlay();
    if (HUD == None)
        return false;
    Index = HUD.PickRandomSpawn(ShowdownGameReplicationInfo(PlayerOwner().Level.GRI));
    if (Index < 0)
        return false;
    return SubmitPick(Index);
}

function bool SubmitHoveredPick()
{
    local ShowdownOverlay HUD;

    HUD = Overlay();
    if (HUD != None && HUD.bRandomButtonShown && HUD.IsOverRandomButton(Controller.MouseX, Controller.MouseY))
        return SubmitRandomPick();
    if (HUD != None && HUD.HoveredSpawnIndex >= 0)
        return SubmitPick(HUD.HoveredSpawnIndex);
    return SubmitPickAt(Controller.MouseX, Controller.MouseY);
}

defaultproperties
{
    bRenderWorld=True
    bPauseIfPossible=False
    bCaptureInput=True
    bRequire640x480=False
    bAllowedAsLast=True
    OnDraw=DrawSelector
    Background=None
    OpenSound=None
    CloseSound=None
}
