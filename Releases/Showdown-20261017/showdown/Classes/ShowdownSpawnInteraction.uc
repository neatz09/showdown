class ShowdownSpawnInteraction extends Interaction;

var ShowdownPlayerController Controller;
var GUIController MenuController;

function Initialized()
{
    if (ViewportOwner != None)
        Controller = ShowdownPlayerController(ViewportOwner.Actor);
    bActive = true;
    bVisible = false;
    bRequiresTick = true;
}

function Tick(float DeltaTime)
{
    local ShowdownGameReplicationInfo GRI;
    local GUIPage SpawnPage;
    local bool bShouldOpen;

    if ((Controller == None) || (ViewportOwner == None)
        || (ViewportOwner.GUIController == None))
        return;

    MenuController = GUIController(ViewportOwner.GUIController);
    if (MenuController == None)
        return;

    GRI = ShowdownGameReplicationInfo(Controller.Level.GRI);
    bShouldOpen = (GRI != None) && GRI.bSpawnDraftActive;

    SpawnPage = MenuController.FindMenuByClass(class'ShowdownSpawnPage');
    if (bShouldOpen)
    {
        if (SpawnPage == None)
            MenuController.OpenMenu(string(class'ShowdownSpawnPage'));

    }
    else if (SpawnPage != None)
        MenuController.RemoveMenu(SpawnPage);
}
