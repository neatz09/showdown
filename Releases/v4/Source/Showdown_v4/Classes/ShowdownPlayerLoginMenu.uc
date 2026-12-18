class ShowdownPlayerLoginMenu extends UT2K4PlayerLoginMenu;

function AddPanels()
{
    Panels[0].ClassName = "Showdown_v4.ShowdownTab_PlayerLoginControls";
    Super.AddPanels();
}