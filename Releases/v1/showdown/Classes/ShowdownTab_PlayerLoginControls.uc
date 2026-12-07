class ShowdownTab_PlayerLoginControls extends UT2K4Tab_PlayerLoginControls;

function float ItemHeight(Canvas C)
{
    local float XL, YL, StatsYL;
    local eFontScale F;

    if (bTeamGame)
        F = FNS_Medium;
    else
        F = FNS_Large;

    PlayerStyle.TextSize(C, MSAT_Blurry, "Wqz,", XL, YL, F);
    PlayerStyle.TextSize(C, MSAT_Blurry, "Kills: 00  Deaths: 00", XL, StatsYL, FNS_Small);
    return YL + StatsYL + (YL * 0.2);
}

function DrawPlayerItem(PlayerReplicationInfo PRI, Canvas Canvas, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local eMenuState m;
    local eFontScale F;
    local string StatusText, StatsText, PointsText;
    local float XL, YL, StatsXL, StatsYL, PointsXL, PointsYL, NameWidth;

    if (bTeamGame)
        F = FNS_Medium;
    else
        F = FNS_Large;

    if (PRI == None)
        return;

    Y += H * 0.08;
    H -= H * 0.16;

    if (bSelected)
    {
        Canvas.SetPos(X, Y);
        Canvas.SetDrawColor(32, 32, 128, 255);
        Canvas.DrawTile(Controller.DefaultPens[0], W, H, 0, 0, 2, 2);
        m = MSAT_Focused;
    }
    else
        m = MSAT_Blurry;

    if (PRI.bOutOfLives)
        StatusText = "OUT";
    else
        StatusText = "";

    PlayerStyle.TextSize(Canvas, m, "Wqz,", XL, YL, F);
    if (PRI.bOutOfLives)
        PlayerStyle.TextSize(Canvas, m, StatusText, XL, YL, F);
    NameWidth = FMax(0.0, W - XL - 4.0);
    PlayerStyle.DrawText(Canvas, m, X, Y, NameWidth, YL, TXTA_Left, PRI.PlayerName, F);
    if (PRI.bOutOfLives)
        PlayerStyle.DrawText(Canvas, m, X + W - XL, Y, XL, YL, TXTA_Right, StatusText, F);

    Y += YL;
    StatsText = "Kills: "$PRI.Kills$"  Deaths: "$INT(PRI.Deaths);
    PointsText = "Points: "$INT(PRI.Score);
    PlayerStyle.TextSize(Canvas, m, StatsText, StatsXL, StatsYL, FNS_Small);
    PlayerStyle.TextSize(Canvas, m, PointsText, PointsXL, PointsYL, FNS_Small);

    if (StatsXL + PointsXL + 4.0 < W)
    {
        PlayerStyle.DrawText(Canvas, m, X, Y, W - PointsXL - 4.0, StatsYL, TXTA_Left, StatsText, FNS_Small);
        PlayerStyle.DrawText(Canvas, m, X + W - PointsXL, Y, PointsXL, PointsYL, TXTA_Right, PointsText, FNS_Small);
    }
    else
        PlayerStyle.DrawText(Canvas, m, X, Y, W, StatsYL, TXTA_Left, StatsText, FNS_Small);
}