class ShowdownScoreBoard extends ScoreBoardTeamDeathMatch;

function DrawShowdownPlayerRow(int PlayerIndex, int RowIndex, bool bOwner, Canvas Canvas, int NameXPos, int ScoreXPos, int HeaderOffsetY, int PlayerBoxSizeY, int BoxSpaceY, int NameMaxPos, font MainFont, font StatsFont)
{
    local PlayerReplicationInfo PRI;
    local string PlayerName, StatsText, StatusText;
    local float XL, YL, StatsYL, RowY;

    PRI = PRIArray[PlayerIndex];
    if (PRI == None)
        return;

    Canvas.Font = MainFont;
    PlayerName = PRI.PlayerName;
    Canvas.StrLen(PlayerName, XL, YL);
    if (XL > NameMaxPos)
        PlayerName = Left(PlayerName, int(NameMaxPos / XL * Len(PlayerName)));

    if (bOwner)
        Canvas.DrawColor = HUDClass.default.GoldColor;
    else
        Canvas.DrawColor = HUDClass.default.WhiteColor;

    RowY = HeaderOffsetY + (PlayerBoxSizeY + BoxSpaceY) * RowIndex + 0.5 * PlayerBoxSizeY - 0.5 * YL;
    Canvas.SetPos(NameXPos, RowY);
    Canvas.DrawText(PlayerName, true);

    if (PRI.bOutOfLives)
        StatusText = OutText;
    else
        StatusText = "Points: "$INT(PRI.Score);

    Canvas.SetPos(ScoreXPos, RowY);
    Canvas.DrawText(StatusText, true);

    Canvas.Font = StatsFont;
    StatsText = "Kills: "$PRI.Kills$"  Deaths: "$INT(PRI.Deaths);
    Canvas.StrLen(StatsText, XL, StatsYL);
    Canvas.SetPos(NameXPos, RowY + YL);
    Canvas.DrawText(StatsText, true);
}

function DrawTeam(int TeamNum, int PlayerCount, int OwnerOffset, Canvas Canvas, int FontReduction, int BoxSpaceY, int PlayerBoxSizeY, int HeaderOffsetY)
{
    local int i, NetXPos, NameXPos, ScoreXPos, BoxXPos, BoxWidth, LastLine, NameMaxPos;
    local float XL, YL, IconScale, ScoreBackScale, ScoreYL;
    local font MainFont, StatsFont;
    local int SymbolUSize, SymbolVSize;

    MainFont = Canvas.Font;
    BoxWidth = 0.47 * Canvas.ClipX;
    BoxXPos = 0.5 * (0.5 * Canvas.ClipX - BoxWidth);
    BoxWidth = 0.5 * Canvas.ClipX - 2 * BoxXPos;
    BoxXPos = BoxXPos + TeamNum * 0.5 * Canvas.ClipX;
    NameXPos = BoxXPos + 0.05 * BoxWidth;
    ScoreXPos = BoxXPos + 0.55 * BoxWidth;
    NetXPos = BoxXPos + 0.76 * BoxWidth;

    Canvas.Style = ERenderStyle.STY_Alpha;
    Canvas.DrawColor = HUDClass.default.WhiteColor;
    Canvas.SetPos(BoxXPos, HeaderOffsetY);
    Canvas.DrawTileStretched(TeamBoxMaterial[TeamNum], BoxWidth, PlayerCount * (PlayerBoxSizeY + BoxSpaceY));

    IconScale = Canvas.ClipX / 4096;
    ScoreBackScale = Canvas.ClipX / 1024;
    if (GRI.TeamSymbols[TeamNum] != None)
    {
        SymbolUSize = GRI.TeamSymbols[TeamNum].USize;
        SymbolVSize = GRI.TeamSymbols[TeamNum].VSize;
    }
    else
    {
        SymbolUSize = 256;
        SymbolVSize = 256;
    }
    Canvas.DrawColor = 0.75 * HUDClass.default.WhiteColor;
    Canvas.SetPos(BoxXPos, HeaderOffsetY - SymbolVSize * IconScale - BoxSpaceY);
    Canvas.DrawTileStretched(Material'InterfaceContent.ScoreBoxA', BoxWidth, SymbolVSize * IconScale + 2 * BoxSpaceY);

    Canvas.Style = ERenderStyle.STY_Normal;
    Canvas.DrawColor = TeamColors[TeamNum];
    Canvas.SetPos((0.25 + 0.5 * TeamNum) * Canvas.ClipX - (SymbolUSize + 32) * IconScale, HeaderOffsetY - SymbolVSize * IconScale - BoxSpaceY);
    if (GRI.TeamSymbols[TeamNum] != None)
        Canvas.DrawIcon(GRI.TeamSymbols[TeamNum], IconScale);

    Canvas.Font = HUDClass.static.LargerFontThan(MainFont);
    Canvas.StrLen("TEST", XL, ScoreYL);
    Canvas.SetPos((0.25 + 0.5 * TeamNum) * Canvas.ClipX + 32 * IconScale, HeaderOffsetY - 0.5 * SymbolVSize * IconScale - 0.5 * ScoreYL - BoxSpaceY);
    Canvas.DrawText(int(GRI.Teams[TeamNum].Score));
    Canvas.Font = MainFont;

    if (PlayerCount <= 0)
        return;

    if (TeamNum == 0)
        Canvas.DrawColor = HUDClass.default.RedColor;
    else
        Canvas.DrawColor = HUDClass.default.BlueColor;

    if (OwnerOffset >= PlayerCount)
        LastLine = PlayerCount + 1;
    else
        LastLine = PlayerCount;
    for (i = 1; i < LastLine; i++)
    {
        Canvas.SetPos(NameXPos, HeaderOffsetY + (PlayerBoxSizeY + BoxSpaceY) * i - 0.5 * BoxSpaceY);
        Canvas.DrawTileStretched(Material'InterfaceContent.ButtonBob', 0.9 * BoxWidth, ScoreBackScale * 3);
    }

    NameMaxPos = 0.95 * (ScoreXPos - NameXPos);
    StatsFont = GetSmallFontFor(Canvas.ClipX, FontReduction + 1);
    for (i = 0; i < PlayerCount; i++)
    {
        if (i == OwnerOffset)
            DrawShowdownPlayerRow(i, i, true, Canvas, NameXPos, ScoreXPos, HeaderOffsetY, PlayerBoxSizeY, BoxSpaceY, NameMaxPos, MainFont, StatsFont);
        else
            DrawShowdownPlayerRow(i, i, false, Canvas, NameXPos, ScoreXPos, HeaderOffsetY, PlayerBoxSizeY, BoxSpaceY, NameMaxPos, MainFont, StatsFont);
    }

    if (OwnerOffset >= PlayerCount)
    {
        Canvas.Style = ERenderStyle.STY_Alpha;
        Canvas.DrawColor = HUDClass.default.WhiteColor;
        Canvas.SetPos(BoxXPos, HeaderOffsetY + (PlayerBoxSizeY + BoxSpaceY) * PlayerCount);
        Canvas.DrawTileStretched(TeamBoxMaterial[TeamNum], BoxWidth, PlayerBoxSizeY);
        Canvas.Style = ERenderStyle.STY_Normal;
        DrawShowdownPlayerRow(OwnerOffset, PlayerCount, true, Canvas, NameXPos, ScoreXPos, HeaderOffsetY, PlayerBoxSizeY, BoxSpaceY, NameMaxPos, MainFont, StatsFont);
    }

    if (Level.NetMode != NM_Standalone)
    {
        Canvas.Font = MainFont;
        Canvas.StrLen("Test", XL, YL);
        DrawNetInfo(Canvas, FontReduction, HeaderOffsetY, PlayerBoxSizeY, BoxSpaceY, HeaderOffsetY + 0.5 * PlayerBoxSizeY - 0.5 * YL, OwnerOffset, PlayerCount, NetXPos);
    }
}

defaultproperties
{
    OutText="OUT"
}
