class ShowdownPlayerLoginMenu extends UT2K4PlayerLoginMenu;

function AddPanels()
{
    Panels[0].ClassName = "showdown.ShowdownTab_PlayerLoginControls";
    Super.AddPanels();
}