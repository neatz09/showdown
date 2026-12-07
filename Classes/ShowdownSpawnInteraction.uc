class ShowdownSpawnInteraction extends Interaction;

// Map clicks on the spawn draft. The GUI page never sees the mouse button
// (GUIController eats it natively), so this interaction sits first in the
// global list and turns a left press into a pick of the highlighted pin.
// It keeps no actor reference: the player is looked up on every event, so it
// is safe across map changes and does nothing outside a Showdown draft.

function Initialized()
{
    bActive = true;
    bVisible = false;
    bRequiresTick = false;
}

static function Install(Player P)
{
    local InteractionMaster M;
    local Interaction Inter;
    local int i;

    if (P == None || P.InteractionMaster == None)
        return;
    M = P.InteractionMaster;
    for (i = 0; i < M.GlobalInteractions.Length; i++)
        if (ShowdownSpawnInteraction(M.GlobalInteractions[i]) != None)
            return;

    Inter = M.AddInteraction(string(default.Class));
    if (Inter == None)
        return;
    Inter.ViewportOwner = P;
    // Move to the front of the global list so it is offered input first.
    for (i = M.GlobalInteractions.Length - 1; i > 0; i--)
        M.GlobalInteractions[i] = M.GlobalInteractions[i - 1];
    M.GlobalInteractions[0] = Inter;
}

function bool KeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
    local GUIController MenuController;
    local ShowdownSpawnPage Page;

    if (Key != IK_LeftMouse || Action != IST_Press)
        return false;
    if (ViewportOwner == None || ViewportOwner.Actor == None)
        return false;
    MenuController = GUIController(ViewportOwner.GUIController);
    if (MenuController == None)
        return false;
    Page = ShowdownSpawnPage(MenuController.FindMenuByClass(class'ShowdownSpawnPage'));
    if (Page == None)
        return false;
    // Consume the press only when it locked in a pick.
    return Page.SubmitHoveredPick();
}
