class ShowdownPlayerLoginMenu extends UT2K4PlayerLoginMenu;

function AddPanels()
{
    Panels[0].ClassName = "Showdown_v5.ShowdownTab_PlayerLoginControls";
    Super.AddPanels();
}