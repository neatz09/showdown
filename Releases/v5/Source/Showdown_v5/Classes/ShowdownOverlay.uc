class ShowdownOverlay extends HudOverlay;

// Everything Showdown draws: the spawn draft screen, round summary, sudden-death
// line and auto-assign notice. It is a HUD overlay rather than a HUD subclass so
// it draws on top of whichever HUD the game runs (Showdown's own, or one a mod
// such as WSUT swaps in). ShowdownPlayerLink attaches it on the owning client.

var PlayerController PlayerOwner;
var ShowdownPlayerLink Link;

var transient float MapLeft;
var transient float MapTop;
var transient float MapWidth;
var transient float MapHeight;
var transient int HoveredSpawnIndex;
// RANDOM button on the draft map (screen rect, set each frame it is drawn).
var transient float RandomButtonX, RandomButtonY, RandomButtonW, RandomButtonH;
var transient bool bRandomButtonShown, bRandomButtonHover;
var transient bool bLoggedWeaponMarkerState;
var transient byte LastLoggedWeaponCount;

// Floor plan, rasterised client-side from the map's path network.
const FLOOR_RES = 72;
const FLOOR_NODES_PER_FRAME = 48;
const SPAWN_PIN_LIFT = 17;

var transient float DraftMouseX;
var transient float DraftMouseY;
var transient string DraftNotice;

var transient array<NavigationPoint> FloorNodes;
var transient array<byte> FloorCells;
var transient array<int> FloorRunRow;
var transient array<int> FloorRunX0;
var transient array<int> FloorRunX1;
var transient int FloorCols;
var transient int FloorRows;
var transient int FloorBuildIndex;
var transient float FloorCell;
var transient vector FloorMin;
var transient bool bFloorStarted;
var transient bool bFloorReady;
var transient bool bHaveFloorBounds;

// Spawn pin screen positions for this frame, nudged apart where starts stack.
var transient float SpawnScreenX[64];
var transient float SpawnScreenY[64];
var transient int SpawnScreenCount;

const SHOWDOWN_WEAPON_SHIELD = 1;
const SHOWDOWN_WEAPON_ASSAULT = 2;
const SHOWDOWN_WEAPON_BIO = 3;
const SHOWDOWN_WEAPON_SHOCK = 4;
const SHOWDOWN_WEAPON_LINK = 5;
const SHOWDOWN_WEAPON_MINIGUN = 6;
const SHOWDOWN_WEAPON_FLAK = 7;
const SHOWDOWN_WEAPON_ROCKET = 8;
const SHOWDOWN_WEAPON_SNIPER = 9;
const SHOWDOWN_WEAPON_REDEEMER = 10;
const SHOWDOWN_WEAPON_PAINTER = 11;
const SHOWDOWN_WEAPON_ONS_GRENADE = 12;
const SHOWDOWN_POWERUP_SHIELD = 1;
const SHOWDOWN_POWERUP_SUPER_SHIELD = 2;
const SHOWDOWN_POWERUP_UDAMAGE = 3;
const SHOWDOWN_POWERUP_BIG_KEG = 4;

// The overlay on this player's current HUD, if attached.
static function ShowdownOverlay FindFor(PlayerController PC)
{
    local int i;

    if (PC == None || PC.myHUD == None)
        return None;
    for (i = 0; i < PC.myHUD.Overlays.Length; i++)
        if (ShowdownOverlay(PC.myHUD.Overlays[i]) != None)
            return ShowdownOverlay(PC.myHUD.Overlays[i]);
    return None;
}

// Add the overlay to the player's HUD (again after the HUD is replaced).
static function ShowdownOverlay AttachTo(PlayerController PC, ShowdownPlayerLink NewLink)
{
    local ShowdownOverlay O;

    if (PC == None || PC.myHUD == None)
        return None;
    O = FindFor(PC);
    if (O == None)
    {
        O = PC.Spawn(class'ShowdownOverlay', PC.myHUD);
        if (O == None)
            return None;
        O.PlayerOwner = PC;
        PC.myHUD.AddHudOverlay(O);
    }
    O.Link = NewLink;
    return O;
}

simulated function font GetFontSizeIndex(Canvas C, int FontSize)
{
    return HUD(Owner).GetFontSizeIndex(C, FontSize);
}

simulated function font GetConsoleFont(Canvas C)
{
    return class'HUD'.static.GetConsoleFont(C);
}

simulated function Render(Canvas C)
{
    local ShowdownGameReplicationInfo GRI;

    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None || HUD(Owner) == None || PlayerOwner == None)
        return;

    if (!GRI.bSpawnDraftActive && GRI.ShowdownRoundState == 3)
        DrawSuddenDeath(C, GRI);
    if (!GRI.bSpawnDraftActive)
        DrawAutoSpawnNotice(C, GRI);
    if (!GRI.bSpawnDraftActive && (GRI.ShowdownRoundState == 4)
        && (GRI.SummaryRound > 0) && (GRI.SummaryRound == GRI.RoundNumber) && !HUD(Owner).bShowScoreBoard)
        DrawRoundSummary(C, GRI);
}

simulated function color SummaryNameTint(Canvas C, byte Team)
{
    if (Team > 1)
        return C.MakeColor(200, 204, 210, 255);
    return TeamTint(C, Team);
}

// Between rounds: the result, every kill in order, and who was left standing.
simulated function DrawRoundSummary(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local color OldColor, Grey, White;
    local byte OldStyle;
    local font OldFont;
    local float OldScaleX, OldScaleY;
    local float PanelX, PanelY, PanelW, PanelH, LineH, TitleH, X, Y, W, H, WeaponW, Pad;
    local int i;
    local string Title, Stats;
    local color TitleTint;

    OldColor = C.DrawColor;
    OldStyle = C.Style;
    OldFont = C.Font;
    OldScaleX = C.FontScaleX;
    OldScaleY = C.FontScaleY;
    C.Style = ERenderStyle.STY_Alpha;
    Grey = C.MakeColor(170, 174, 182, 255);
    White = C.MakeColor(255, 255, 255, 255);

    C.Font = GetConsoleFont(C);
    C.FontScaleX = FClamp(720.0 / C.SizeY, 1.0, 1.5);
    C.FontScaleY = C.FontScaleX;
    C.StrLen("Ag", W, LineH);
    LineH += 4;
    Pad = 14;
    TitleH = LineH * 1.5 + 6;
    PanelW = FMax(C.SizeX * 0.40, 420);
    PanelH = TitleH + Pad * 1.5
        + LineH * (2.5 + Max(1, GRI.SummaryKillCount) + Max(1, GRI.SurvivorCount));
    PanelX = (C.SizeX - PanelW) * 0.5;
    PanelY = C.SizeY * 0.17;
    Panel(C, PanelX, PanelY, PanelW, PanelH, C.MakeColor(0, 0, 0, 185));

    if (GRI.SummaryWinnerTeam == 0)
        Title = "RED WINS ROUND " $ GRI.SummaryRound;
    else if (GRI.SummaryWinnerTeam == 1)
        Title = "BLUE WINS ROUND " $ GRI.SummaryRound;
    else
        Title = "ROUND " $ GRI.SummaryRound $ " - DRAW";
    TitleTint = C.MakeColor(255, 214, 40, 255);
    if (GRI.SummaryWinnerTeam <= 1)
        TitleTint = TeamTint(C, GRI.SummaryWinnerTeam);
    Panel(C, PanelX, PanelY, PanelW, TitleH, C.MakeColor(TitleTint.R / 4, TitleTint.G / 4, TitleTint.B / 4, 220));
    C.StrLen(Title, W, H);
    Label(C, Title, PanelX + (PanelW - W) * 0.5, PanelY + (TitleH - H) * 0.5, TitleTint);

    X = PanelX + Pad;
    Y = PanelY + TitleH + Pad * 0.5;
    Label(C, "KILLS", X, Y, Grey);
    Y += LineH;
    if (GRI.SummaryKillCount == 0)
    {
        Label(C, "None", X + 10, Y, White);
        Y += LineH;
    }
    for (i = 0; i < GRI.SummaryKillCount; i++)
    {
        W = 0;
        if (GRI.SummaryKiller[i] != "")
        {
            Label(C, GRI.SummaryKiller[i], X + 10, Y, SummaryNameTint(C, GRI.SummaryKillerTeam[i]));
            C.StrLen(GRI.SummaryKiller[i] $ "  ", W, H);
        }
        Label(C, "[" $ GRI.SummaryWeapon[i] $ "]", X + 10 + W, Y, Grey);
        C.StrLen("[" $ GRI.SummaryWeapon[i] $ "]  ", WeaponW, H);
        W += WeaponW;
        Label(C, GRI.SummaryVictim[i], X + 10 + W, Y, SummaryNameTint(C, GRI.SummaryVictimTeam[i]));
        Y += LineH;
    }

    Y += LineH * 0.5;
    Label(C, "STILL STANDING", X, Y, Grey);
    Y += LineH;
    if (GRI.SurvivorCount == 0)
        Label(C, "Nobody", X + 10, Y, White);
    for (i = 0; i < GRI.SurvivorCount; i++)
    {
        Label(C, GRI.SurvivorName[i], X + 10, Y, SummaryNameTint(C, GRI.SurvivorTeam[i]));
        Stats = GRI.SurvivorHealth[i] $ " HP   " $ GRI.SurvivorArmor[i] $ " ARMOR";
        C.StrLen(Stats, W, H);
        Label(C, Stats, PanelX + PanelW - Pad - W, Y, White);
        Y += LineH;
    }

    C.DrawColor = OldColor;
    C.Style = OldStyle;
    C.Font = OldFont;
    C.FontScaleX = OldScaleX;
    C.FontScaleY = OldScaleY;
}

simulated function string AutoSpawnText(ShowdownGameReplicationInfo GRI, int SpawnIndex)
{
    return "TIME UP - AUTO-ASSIGNED SPAWN " $ string(SpawnIndex + 1) $ "  -  " $ SpawnDescription(GRI, SpawnIndex);
}

// If the last pick of the draft was auto-assigned the draft screen closes at
// once, so repeat the notice over the start of the round.
simulated function DrawAutoSpawnNotice(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local color OldColor;
    local byte OldStyle;
    local font OldFont;
    local float OldScaleX, OldScaleY, W, H, X, Y;
    local string LabelText;

    if (Link == None || !Link.HasRecentAutoSpawn())
        return;

    OldColor = C.DrawColor;
    OldStyle = C.Style;
    OldFont = C.Font;
    OldScaleX = C.FontScaleX;
    OldScaleY = C.FontScaleY;

    C.Style = ERenderStyle.STY_Alpha;
    C.Font = GetConsoleFont(C);
    C.FontScaleX = FClamp(720.0 / C.SizeY, 1.0, 1.5);
    C.FontScaleY = C.FontScaleX;
    LabelText = AutoSpawnText(GRI, Link.AutoSpawnIndex);
    C.StrLen(LabelText, W, H);
    X = (C.SizeX - W) * 0.5;
    Y = C.SizeY * 0.22;
    Panel(C, X - 12, Y - 6, W + 24, H + 12, C.MakeColor(0, 0, 0, 170));
    Label(C, LabelText, X, Y, C.MakeColor(255, 214, 40, 255));

    C.DrawColor = OldColor;
    C.Style = OldStyle;
    C.Font = OldFont;
    C.FontScaleX = OldScaleX;
    C.FontScaleY = OldScaleY;
}

simulated function bool GetShowdownMapPosition(ShowdownGameReplicationInfo GRI, vector WorldLocation, out float OutX, out float OutY)
{
    local float RangeX, RangeY, Scale, InnerW, InnerH;
    local vector ViewMin, ViewMax;
    if (GRI == None || MapWidth <= 0 || MapHeight <= 0)
        return false;
    ViewMin = GRI.MapMin;
    ViewMax = GRI.MapMax;
    if (bHaveFloorBounds)
    {
        ViewMin.X = FMin(ViewMin.X, FloorMin.X);
        ViewMin.Y = FMin(ViewMin.Y, FloorMin.Y);
        ViewMax.X = FMax(ViewMax.X, FloorMin.X + FloorCols * FloorCell);
        ViewMax.Y = FMax(ViewMax.Y, FloorMin.Y + FloorRows * FloorCell);
    }
    RangeX = FMax(1.0, ViewMax.X - ViewMin.X);
    RangeY = FMax(1.0, ViewMax.Y - ViewMin.Y);
    InnerW = FMax(1.0, MapWidth - 40.0);
    InnerH = FMax(1.0, MapHeight - 40.0);
    Scale = FMin(InnerW / RangeX, InnerH / RangeY);
    OutX = MapLeft + MapWidth * 0.5 + (WorldLocation.X - (ViewMin.X + ViewMax.X) * 0.5) * Scale;
    OutY = MapTop + MapHeight * 0.5 - (WorldLocation.Y - (ViewMin.Y + ViewMax.Y) * 0.5) * Scale;
    return true;
}

simulated function Panel(Canvas C, float X, float Y, float W, float H, color Tint)
{
    C.DrawColor = Tint;
    C.SetPos(X,Y);
    C.DrawTile(Texture'Engine.WhiteTexture',W,H,0,0,1,1);
}

simulated function Label(Canvas C, string LabelText, float X, float Y, color Tint, optional float MaxWidth)
{
    local float W,H;
    local bool bTruncated;
    C.DrawColor = Tint;
    if (MaxWidth > 0)
    {
        C.StrLen(LabelText,W,H);
        while (W > MaxWidth && Len(LabelText) > 0)
        {
            LabelText = Left(LabelText,Len(LabelText)-1);
            C.StrLen(LabelText $ "...",W,H);
            bTruncated = true;
        }
        if (bTruncated)
            LabelText = LabelText $ "...";
    }
    C.SetPos(X,Y);
    C.DrawText(LabelText,false);
}

simulated function color TeamTint(Canvas C, byte TeamIndex)
{
    if (TeamIndex == 0)
        return C.MakeColor(245,91,105,255);
    if (TeamIndex == 1)
        return C.MakeColor(97,164,255,255);
    return C.MakeColor(108,218,222,255);
}

simulated function string WeaponName(byte Kind)
{
    switch (Kind)
    {
        case 1: return "Shield";
        case 2: return "Assault";
        case 3: return "Bio";
        case 4: return "Shock";
        case 5: return "Link";
        case 6: return "Minigun";
        case 7: return "Flak";
        case 8: return "Rockets";
        case 9: return "Lightning";
        case 10: return "Redeemer";
        case 11: return "Ion painter";
        case 12: return "Grenades";
        case 13: return "Sniper";
    }
    return "Weapon";
}

simulated function string SpawnDescription(ShowdownGameReplicationInfo GRI, int Index)
{
    local int i, Nearest;
    local float Distance, Best;
    Best = 1000000000;
    Nearest = -1;
    for (i=0; i<GRI.WeaponCount; i++)
    {
        Distance = VSize(GRI.GetSpawnLocation(Index) - GRI.GetWeaponLocation(i));
        if (Distance < Best)
        {
            Best = Distance;
            Nearest = i;
        }
    }
    if (Nearest >= 0)
        return "near " $ WeaponName(GRI.GetWeaponType(Nearest));
    return "Map start";
}

simulated function DrawWeaponMarker(Canvas C, byte WeaponType, float X, float Y)
{
    local float SourceU;
    local float SourceV;
    local float SourceWidth;
    local float SourceHeight;


    switch (WeaponType)
    {
    case SHOWDOWN_WEAPON_SHIELD:
        SourceU = 169;
        SourceV = 39;
        SourceWidth = 72;
        SourceHeight = 38;
        break;
    case SHOWDOWN_WEAPON_ASSAULT:
        SourceU = 245;
        SourceV = 39;
        SourceWidth = 84;
        SourceHeight = 40;
        break;
    case SHOWDOWN_WEAPON_BIO:
        SourceU = 179;
        SourceV = 127;
        SourceWidth = 62;
        SourceHeight = 48;
        break;
    case SHOWDOWN_WEAPON_SHOCK:
        SourceU = 250;
        SourceV = 110;
        SourceWidth = 80;
        SourceHeight = 35;
        break;
    case SHOWDOWN_WEAPON_LINK:
        SourceU = 169;
        SourceV = 78;
        SourceWidth = 75;
        SourceHeight = 46;
        break;
    case SHOWDOWN_WEAPON_MINIGUN:
        SourceU = 246;
        SourceV = 80;
        SourceWidth = 86;
        SourceHeight = 26;
        break;
    case SHOWDOWN_WEAPON_FLAK:
        SourceU = 169;
        SourceV = 172;
        SourceWidth = 76;
        SourceHeight = 36;
        break;
    case SHOWDOWN_WEAPON_ROCKET:
        SourceU = 253;
        SourceV = 146;
        SourceWidth = 80;
        SourceHeight = 35;
        break;
    case SHOWDOWN_WEAPON_SNIPER:
    case 13:
        SourceU = 246;
        SourceV = 182;
        SourceWidth = 85;
        SourceHeight = 28;
        break;
    case SHOWDOWN_WEAPON_REDEEMER:
        SourceU = 4;
        SourceV = 350;
        SourceWidth = 106;
        SourceHeight = 45;
        break;
    case SHOWDOWN_WEAPON_PAINTER:
        SourceU = 0;
        SourceV = 407;
        SourceWidth = 118;
        SourceHeight = 35;
        break;
    case SHOWDOWN_WEAPON_ONS_GRENADE:
        SourceU = 434;
        SourceV = 253;
        SourceWidth = 72;
        SourceHeight = 39;
        break;
    default:
        C.DrawColor = C.MakeColor(240, 220, 100, 255);
        C.SetPos(X - 12, Y - 10);
        C.DrawTile(Texture'Engine.WhiteTexture', 24, 20, 0, 0, 1, 1);
        C.DrawColor = C.MakeColor(20, 24, 30, 255);
        C.SetPos(X - 6, Y - 10);
        C.DrawText("W");
        return;
    }

    // No backing box: a soft shadow of the icon itself keeps it readable on the floor.
    C.DrawColor = C.MakeColor(0, 0, 0, 150);
    C.SetPos(X - 13, Y - 10);
    C.DrawTile(Material'HudContent.Generic.HUD', 28, 22,
        SourceU, SourceV, SourceWidth, SourceHeight);
    C.DrawColor = C.MakeColor(255, 255, 255, 255);
    C.SetPos(X - 14, Y - 11);
    C.DrawTile(Material'HudContent.Generic.HUD', 28, 22,
        SourceU, SourceV, SourceWidth, SourceHeight);
}

simulated function DrawPowerupMarker(Canvas C, byte PowerupType, float X, float Y)
{
    local float SourceU;
    local float SourceV;
    local float SourceWidth;
    local float SourceHeight;
    local float DrawWidth;
    local float DrawHeight;
    local color MarkerColor;

    switch (PowerupType)
    {
    case SHOWDOWN_POWERUP_SHIELD:
        SourceU = 0;
        SourceV = 248;
        SourceWidth = 68;
        SourceHeight = 62;
        DrawWidth = 24;
        DrawHeight = 22;
        MarkerColor = C.MakeColor(70, 150, 235, 255);
        break;
    case SHOWDOWN_POWERUP_SUPER_SHIELD:
        SourceU = 0;
        SourceV = 248;
        SourceWidth = 68;
        SourceHeight = 62;
        DrawWidth = 24;
        DrawHeight = 22;
        MarkerColor = C.MakeColor(90, 210, 255, 255);
        break;
    case SHOWDOWN_POWERUP_UDAMAGE:
        SourceU = 0;
        SourceV = 164;
        SourceWidth = 73;
        SourceHeight = 82;
        DrawWidth = 20;
        DrawHeight = 22;
        MarkerColor = C.MakeColor(205, 90, 235, 255);
        break;
    case SHOWDOWN_POWERUP_BIG_KEG:
        SourceU = 74;
        SourceV = 165;
        SourceWidth = 49;
        SourceHeight = 51;
        DrawWidth = 21;
        DrawHeight = 22;
        MarkerColor = C.MakeColor(90, 220, 125, 255);
        break;
    default:
        return;
    }

    C.DrawColor = C.MakeColor(0, 0, 0, 150);
    C.SetPos(X - DrawWidth * 0.5 + 1, Y - DrawHeight * 0.5 + 1);
    C.DrawTile(Material'HudContent.Generic.HUD', DrawWidth, DrawHeight,
        SourceU, SourceV, SourceWidth, SourceHeight);
    C.DrawColor = MarkerColor;
    C.SetPos(X - DrawWidth * 0.5, Y - DrawHeight * 0.5);
    C.DrawTile(Material'HudContent.Generic.HUD', DrawWidth, DrawHeight,
        SourceU, SourceV, SourceWidth, SourceHeight);
}

// ---------------------------------------------------------------------------
// Spawn draft screen: live level behind, title bar, team banners and rosters,
// and a floor-plan map in the middle where the start pins are clicked.
// ---------------------------------------------------------------------------

simulated function StartFloorPlan()
{
    local NavigationPoint N;
    local vector NMin, NMax;
    local int Count;

    bFloorStarted = true;
    FloorNodes.Length = 0;
    foreach AllActors(class'NavigationPoint', N)
    {
        if (N.bDeleteMe)
            continue;
        FloorNodes[FloorNodes.Length] = N;
        if (Count == 0)
        {
            NMin = N.Location;
            NMax = N.Location;
        }
        else
        {
            NMin.X = FMin(NMin.X, N.Location.X);
            NMin.Y = FMin(NMin.Y, N.Location.Y);
            NMax.X = FMax(NMax.X, N.Location.X);
            NMax.Y = FMax(NMax.Y, N.Location.Y);
        }
        Count++;
    }
    // No path network on this client: keep the plain map backdrop.
    if (Count < 2)
    {
        FloorNodes.Length = 0;
        return;
    }
    NMin.X -= 256;
    NMin.Y -= 256;
    NMax.X += 256;
    NMax.Y += 256;
    FloorCell = FMax(16.0, FMax(NMax.X - NMin.X, NMax.Y - NMin.Y) / FLOOR_RES);
    FloorCols = int((NMax.X - NMin.X) / FloorCell) + 1;
    FloorRows = int((NMax.Y - NMin.Y) / FloorCell) + 1;
    FloorMin = NMin;
    FloorCells.Length = 0;
    FloorCells.Length = FloorCols * FloorRows;
    FloorBuildIndex = 0;
    bHaveFloorBounds = true;
    log("SHOWDOWNMENU floor plan nodes="$Count@"cols="$FloorCols@"rows="$FloorRows@"cell="$FloorCell);
}

simulated function StampFloor(vector P, float Radius)
{
    local int X, Y, CX, CY, Reach;
    local float FX, FY, Limit;

    FX = (P.X - FloorMin.X) / FloorCell;
    FY = (P.Y - FloorMin.Y) / FloorCell;
    CX = int(FX);
    CY = int(FY);
    Reach = int(Radius / FloorCell + 0.5);
    Limit = Square(Radius / FloorCell) + 0.5;
    for (Y = CY - Reach; Y <= CY + Reach; Y++)
    {
        if ((Y < 0) || (Y >= FloorRows))
            continue;
        for (X = CX - Reach; X <= CX + Reach; X++)
        {
            if ((X < 0) || (X >= FloorCols))
                continue;
            if (Square(X + 0.5 - FX) + Square(Y + 0.5 - FY) <= Limit)
                FloorCells[Y * FloorCols + X] = 1;
        }
    }
}

// Rasterise a slice of the path network each frame so no single frame stalls.
simulated function StepFloorPlan()
{
    local NavigationPoint N;
    local ReachSpec Spec;
    local vector Delta;
    local float Radius, NodeRadius, Len, Flat;
    local int i, Step, Steps, LastNode;

    LastNode = Min(FloorNodes.Length, FloorBuildIndex + FLOOR_NODES_PER_FRAME);
    while (FloorBuildIndex < LastNode)
    {
        N = FloorNodes[FloorBuildIndex];
        FloorBuildIndex++;
        if (N == None)
            continue;
        NodeRadius = 64;
        for (i = 0; i < N.PathList.Length; i++)
        {
            Spec = N.PathList[i];
            if ((Spec == None) || (Spec.End == None) || Spec.bForced || (Spec.Distance > 1600))
                continue;
            Delta = Spec.End.Location - N.Location;
            Flat = Sqrt(Square(Delta.X) + Square(Delta.Y));
            // Lifts, jump pads and drops would paint floor over open air.
            if ((Abs(Delta.Z) > 64) && (Abs(Delta.Z) > 0.7 * Flat))
                continue;
            Radius = FClamp(Spec.CollisionRadius * 1.25, 40, 160);
            NodeRadius = FMax(NodeRadius, Radius);
            Len = VSize(Delta);
            Steps = Max(1, int(Len / FloorCell));
            for (Step = 1; Step < Steps; Step++)
                StampFloor(N.Location + Delta * (float(Step) / float(Steps)), Radius);
        }
        StampFloor(N.Location, NodeRadius);
    }
    if (FloorBuildIndex >= FloorNodes.Length)
        FinishFloorPlan();
}

// Merge filled cells into horizontal runs: a few hundred tiles to draw per frame.
simulated function FinishFloorPlan()
{
    local int X, Y, RunStart, i;

    FloorRunRow.Length = 0;
    FloorRunX0.Length = 0;
    FloorRunX1.Length = 0;
    for (Y = 0; Y < FloorRows; Y++)
    {
        RunStart = -1;
        for (X = 0; X <= FloorCols; X++)
        {
            if ((X < FloorCols) && (FloorCells[Y * FloorCols + X] != 0))
            {
                if (RunStart < 0)
                    RunStart = X;
            }
            else if (RunStart >= 0)
            {
                i = FloorRunRow.Length;
                FloorRunRow[i] = Y;
                FloorRunX0[i] = RunStart;
                FloorRunX1[i] = X - 1;
                RunStart = -1;
            }
        }
    }
    FloorNodes.Length = 0;
    FloorCells.Length = 0;
    bFloorReady = true;
    log("SHOWDOWNMENU floor plan ready runs="$FloorRunRow.Length);
}

simulated function DrawFloorPlan(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local int i;
    local vector P0, P1;
    local float X0, Y0, X1, Y1;

    if (!bFloorReady)
        return;
    C.DrawColor = C.MakeColor(206, 210, 214, 220);
    for (i = 0; i < FloorRunRow.Length; i++)
    {
        P0.X = FloorMin.X + FloorRunX0[i] * FloorCell;
        P0.Y = FloorMin.Y + (FloorRunRow[i] + 1) * FloorCell;
        P1.X = FloorMin.X + (FloorRunX1[i] + 1) * FloorCell;
        P1.Y = FloorMin.Y + FloorRunRow[i] * FloorCell;
        GetShowdownMapPosition(GRI, P0, X0, Y0);
        GetShowdownMapPosition(GRI, P1, X1, Y1);
        C.SetPos(X0, Y0);
        C.DrawTile(Texture'Engine.WhiteTexture', FMax(1, X1 - X0 + 0.5), FMax(1, Y1 - Y0 + 0.5), 0, 0, 1, 1);
    }
}

simulated function CacheSpawnPositions(ShowdownGameReplicationInfo GRI)
{
    local int i, j, Stack;
    local float X, Y;

    SpawnScreenCount = Min(GRI.SpawnCount, ArrayCount(SpawnScreenX));
    for (i = 0; i < SpawnScreenCount; i++)
    {
        GetShowdownMapPosition(GRI, GRI.GetSpawnLocation(i), X, Y);
        // Starts stacked on different floors share XY; fan them out so each is clickable.
        Stack = 0;
        for (j = 0; j < i; j++)
            if ((Abs(SpawnScreenX[j] - X - Stack * 22) < 18) && (Abs(SpawnScreenY[j] - Y) < 18))
                Stack++;
        SpawnScreenX[i] = X + Stack * 22;
        SpawnScreenY[i] = Y;
    }
}

simulated function bool GetSpawnScreenPosition(int Index, out float X, out float Y)
{
    if ((Index < 0) || (Index >= SpawnScreenCount))
        return false;
    X = SpawnScreenX[Index];
    Y = SpawnScreenY[Index];
    return true;
}

simulated function int FindSpawnAt(ShowdownGameReplicationInfo GRI, float PX, float PY)
{
    local int i, Best;
    local float D, BestD;

    Best = -1;
    BestD = 400;
    if ((GRI == None) || (PlayerOwner == None))
        return -1;
    for (i = 0; i < SpawnScreenCount; i++)
    {
        if (!GRI.IsSpawnAvailable(i, PlayerOwner.PlayerReplicationInfo))
            continue;
        D = Square(PX - SpawnScreenX[i]) + Square(PY - (SpawnScreenY[i] - SPAWN_PIN_LIFT));
        if (D < BestD)
        {
            BestD = D;
            Best = i;
        }
    }
    return Best;
}

simulated function ShadowLabel(Canvas C, string LabelText, float X, float Y, color Tint, optional float MaxWidth)
{
    Label(C, LabelText, X + 2, Y + 2, C.MakeColor(0, 0, 0, 170), MaxWidth);
    Label(C, LabelText, X, Y, Tint, MaxWidth);
}

simulated function Outline(Canvas C, float X, float Y, float W, float H, float T, color Tint)
{
    Panel(C, X, Y, W, T, Tint);
    Panel(C, X, Y + H - T, W, T, Tint);
    Panel(C, X, Y, T, H, Tint);
    Panel(C, X + W - T, Y, T, H, Tint);
}

simulated function string ClockText(int Seconds)
{
    local int Minutes;

    Seconds = Max(0, Seconds);
    Minutes = Seconds / 60;
    Seconds = Seconds - Minutes * 60;
    return Right("0" $ Minutes, 2) $ ":" $ Right("0" $ Seconds, 2);
}

simulated function DrawSpawnPin(Canvas C, ShowdownGameReplicationInfo GRI, int Index, float X, float Y)
{
    local color Tint, TextTint;
    local float R, W, H, Top, TipW;
    local int Row;
    local bool bOpen, bMine, bHover;
    local string LabelText;

    bOpen = GRI.GetSpawnState(Index) == 0;
    bMine = bOpen && GRI.IsSpawnAvailable(Index, PlayerOwner.PlayerReplicationInfo);
    bHover = bMine && (HoveredSpawnIndex == Index);
    if (!bOpen)
        Tint = TeamTint(C, GRI.GetSpawnOwnerTeam(Index));
    else if (bMine)
        Tint = C.MakeColor(150, 156, 166, 255);
    else
        Tint = C.MakeColor(90, 94, 102, 150);
    TextTint = C.MakeColor(255, 255, 255, 255);
    if (bOpen && !bMine)
        TextTint = C.MakeColor(190, 194, 200, 150);

    R = 11;
    if (bHover)
        R = 14 + 1.5 * Sin(Level.TimeSeconds * 6);
    Top = Y - 6 - 2 * R;

    // Shadow, optional hover ring, head, then a tapered tip on the exact start spot.
    Panel(C, X - R + 2, Top + 2, 2 * R, 2 * R, C.MakeColor(0, 0, 0, 110));
    if (bHover)
        Outline(C, X - R - 3, Top - 3, 2 * R + 6, 2 * R + 6, 2, C.MakeColor(255, 214, 40, 255));
    Panel(C, X - R, Top, 2 * R, 2 * R, Tint);
    for (Row = 0; Row < 6; Row++)
    {
        TipW = 2 * R * 0.55 * (1.0 - Row / 6.0);
        Panel(C, X - TipW * 0.5, Y - 6 + Row, TipW, 1, Tint);
    }
    LabelText = string(Index + 1);
    C.StrLen(LabelText, W, H);
    Label(C, LabelText, X - W * 0.5, Top + R - H * 0.5, TextTint);
}

simulated function DrawDraftTitle(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local string MapText, RoundText, ClockLabel;
    local float MW, RW, CW, H, Gap, BoxW, BoxX, BoxY;
    local color ClockTint;

    C.Font = GetFontSizeIndex(C, 0);
    MapText = "SHOWDOWN in " $ Level.Title;
    RoundText = "Round " $ GRI.RoundNumber;
    ClockLabel = ClockText(GRI.SelectionSecondsRemaining);
    ClockTint = C.MakeColor(255, 255, 255, 255);
    if (GRI.SpawnDraftWarning != "")
        ClockLabel = "PAUSED";
    else if (GRI.SelectionSecondsRemaining <= 3)
        ClockTint = C.MakeColor(255, 120, 60, 255);
    C.StrLen(MapText, MW, H);
    C.StrLen(RoundText, RW, H);
    C.StrLen(ClockLabel, CW, H);
    Gap = H;
    BoxW = MW + RW + CW + Gap * 2 + 32;
    BoxX = (C.SizeX - BoxW) * 0.5;
    BoxY = C.SizeY * 0.035;
    Panel(C, BoxX, BoxY, BoxW, H + 10, C.MakeColor(14, 15, 18, 225));
    Panel(C, BoxX, BoxY + H + 8, BoxW, 2, C.MakeColor(70, 72, 78, 255));
    Label(C, MapText, BoxX + 16, BoxY + 5, C.MakeColor(236, 238, 242, 255));
    Label(C, RoundText, BoxX + 16 + MW + Gap, BoxY + 5, C.MakeColor(255, 214, 40, 255));
    Label(C, ClockLabel, BoxX + 16 + MW + RW + Gap * 2, BoxY + 5, ClockTint);
}

simulated function DrawTeamBanner(Canvas C, ShowdownGameReplicationInfo GRI, int TeamIndex)
{
    local float L, T, W, H, TipW, SliceW, SliceH, X, TW, TH;
    local int k, Score;
    local color Fill, Edge;
    local string NameText, TeamScoreText;

    T = C.SizeY * 0.095;
    H = C.SizeY * 0.068;
    W = C.SizeX * 0.395;
    TipW = H * 0.5;
    if (TeamIndex == 0)
    {
        L = C.SizeX * 0.02 + TipW;
        Fill = C.MakeColor(196, 22, 26, 235);
        Edge = C.MakeColor(255, 70, 70, 255);
        NameText = "RED";
    }
    else
    {
        L = C.SizeX * 0.98 - TipW - W;
        Fill = C.MakeColor(28, 36, 206, 235);
        Edge = C.MakeColor(90, 120, 255, 255);
        NameText = "BLUE";
    }
    Panel(C, L, T, W, H, Fill);
    Panel(C, L, T, W, 2, Edge);
    Panel(C, L, T + H - 2, W, 2, Edge);

    // Arrow tip on the outer end, built from shrinking slices.
    SliceW = TipW / 8.0;
    for (k = 0; k < 8; k++)
    {
        SliceH = H * (1.0 - k / 8.0);
        if (TeamIndex == 0)
            X = L - (k + 1) * SliceW;
        else
            X = L + W + k * SliceW;
        Panel(C, X, T + (H - SliceH) * 0.5, SliceW + 0.5, SliceH, Fill);
    }

    Score = 0;
    if (GRI.Teams[TeamIndex] != None)
        Score = int(GRI.Teams[TeamIndex].Score);
    TeamScoreText = string(Score);

    C.Font = GetFontSizeIndex(C, 3);
    C.StrLen(NameText, TW, TH);
    if (TeamIndex == 0)
        ShadowLabel(C, NameText, L + W * 0.32 - TW * 0.5, T + (H - TH) * 0.5, C.MakeColor(255, 255, 255, 255));
    else
        ShadowLabel(C, NameText, L + W * 0.68 - TW * 0.5, T + (H - TH) * 0.5, C.MakeColor(255, 255, 255, 255));

    // Score sits on the inner end, against the centre of the screen.
    C.StrLen(TeamScoreText, TW, TH);
    if (TeamIndex == 0)
        X = L + W - TW - H * 0.4;
    else
        X = L + H * 0.4;
    Panel(C, X - 8, T, TW + 16, H, C.MakeColor(0, 0, 0, 70));
    ShadowLabel(C, TeamScoreText, X, T + (H - TH) * 0.5, C.MakeColor(255, 255, 255, 255));
}

simulated function DrawTeamRoster(Canvas C, ShowdownGameReplicationInfo GRI, int TeamIndex)
{
    local float L, T, W, RowH, Y, TW, TH, Bottom;
    local int i, Shown;
    local PlayerReplicationInfo PRI;
    local string Status;
    local color NameTint, StatusTint;

    W = C.SizeX * 0.265;
    if (TeamIndex == 0)
        L = C.SizeX * 0.05;
    else
        L = C.SizeX * 0.95 - W;
    T = C.SizeY * 0.19;
    Bottom = C.SizeY * 0.86;
    C.Font = GetConsoleFont(C);
    C.FontScaleX = FClamp(720.0 / C.SizeY, 1.0, 1.5);
    C.FontScaleY = C.FontScaleX;
    C.StrLen("Ag", TW, TH);
    RowH = TH + 12;

    Panel(C, L, T, W, RowH - 4, C.MakeColor(226, 228, 232, 235));
    Label(C, "PLAYER", L + 12, T + 4, C.MakeColor(20, 22, 26, 255));
    C.StrLen("DRAFT", TW, TH);
    Label(C, "DRAFT", L + W - TW - 12, T + 4, C.MakeColor(20, 22, 26, 255));

    Y = T + RowH;
    for (i = 0; i < GRI.DraftPlayerCount; i++)
    {
        PRI = GRI.GetDraftPlayer(i);
        if ((PRI == None) || (PRI.Team == None) || (PRI.Team.TeamIndex != TeamIndex))
            continue;
        if (Y + RowH > Bottom)
            break;
        Shown++;
        NameTint = C.MakeColor(235, 238, 242, 255);
        StatusTint = C.MakeColor(150, 156, 166, 255);
        Status = "#" $ string(i + 1);
        if (i < GRI.DraftPlayerIndex)
        {
            Status = "SET";
            StatusTint = C.MakeColor(235, 238, 242, 255);
        }
        Panel(C, L, Y, W, RowH - 2, C.MakeColor(0, 0, 0, 135));
        if (i == GRI.DraftPlayerIndex)
        {
            Status = "PICKING";
            StatusTint = C.MakeColor(255, 214, 40, 255);
            Panel(C, L, Y, W, RowH - 2, C.MakeColor(255, 214, 40, 45));
            Panel(C, L, Y, 4, RowH - 2, C.MakeColor(255, 214, 40, 255));
        }
        if (PRI == PlayerOwner.PlayerReplicationInfo)
            NameTint = TeamTint(C, TeamIndex);
        C.StrLen(Status, TW, TH);
        Label(C, PRI.PlayerName, L + 14, Y + 5, NameTint, W - TW - 40);
        Label(C, Status, L + W - TW - 12, Y + 5, StatusTint);
        Y += RowH;
    }
    if (Shown == 0)
    {
        Panel(C, L, Y, W, RowH - 2, C.MakeColor(0, 0, 0, 100));
        Label(C, "No players", L + 14, Y + 5, C.MakeColor(150, 156, 166, 255));
    }
}

simulated function DrawDraftFooter(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local string Prompt;
    local float W, H, BoxW, BoxH, BoxX, BoxY;
    local color PromptTint;

    Panel(C, 0, C.SizeY * 0.925, C.SizeX, C.SizeY * 0.075, C.MakeColor(10, 11, 14, 215));
    PromptTint = C.MakeColor(255, 214, 40, 255);
    Prompt = "WAITING FOR PLAYERS";
    if (GRI.ActivePicker != None)
    {
        Prompt = Caps(GRI.ActivePicker.PlayerName) $ " IS PICKING";
        PromptTint = C.MakeColor(235, 238, 242, 255);
        if (GRI.ActivePicker == PlayerOwner.PlayerReplicationInfo)
        {
            Prompt = "YOUR TURN - CLICK A SPAWN POINT";
            PromptTint = C.MakeColor(255, 214, 40, 255);
        }
    }
    if (GRI.SpawnDraftWarning != "")
    {
        Prompt = GRI.SpawnDraftWarning;
        PromptTint = C.MakeColor(255, 120, 60, 255);
    }
    C.Font = GetFontSizeIndex(C, 1);
    C.StrLen(Prompt, W, H);
    BoxW = W + 40;
    BoxH = H + 10;
    BoxX = (C.SizeX - BoxW) * 0.5;
    BoxY = C.SizeY * 0.9625 - BoxH * 0.5;
    Outline(C, BoxX, BoxY, BoxW, BoxH, 2, PromptTint);
    Label(C, Prompt, BoxX + 20, BoxY + 5, PromptTint);
}

simulated function DrawSpawnMap(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local int i;
    local float X, Y, W, H, OldScaleX, OldScaleY;
    local color OldColor;
    local byte OldStyle;
    local font OldFont;
    local string Caption;

    OldColor = C.DrawColor;
    OldStyle = C.Style;
    OldFont = C.Font;
    OldScaleX = C.FontScaleX;
    OldScaleY = C.FontScaleY;
    C.Style = ERenderStyle.STY_Alpha;

    if (!bFloorStarted)
        StartFloorPlan();
    else if (!bFloorReady && bHaveFloorBounds)
        StepFloorPlan();

    // Light dim only: the live level stays visible behind the draft.
    Panel(C, 0, 0, C.SizeX, C.SizeY, C.MakeColor(0, 0, 0, 60));

    DrawDraftTitle(C, GRI);
    DrawTeamBanner(C, GRI, 0);
    DrawTeamBanner(C, GRI, 1);
    DrawTeamRoster(C, GRI, 0);
    DrawTeamRoster(C, GRI, 1);

    MapWidth = C.SizeX * 0.36;
    MapHeight = C.SizeY * 0.62;
    MapLeft = (C.SizeX - MapWidth) * 0.5;
    MapTop = C.SizeY * 0.215;
    Panel(C, MapLeft, MapTop, MapWidth, MapHeight, C.MakeColor(0, 0, 0, 130));
    DrawFloorPlan(C, GRI);

    for (i = 0; i < GRI.WeaponCount; i++)
    {
        GetShowdownMapPosition(GRI, GRI.GetWeaponLocation(i), X, Y);
        DrawWeaponMarker(C, GRI.GetWeaponType(i), X, Y);
    }
    for (i = 0; i < GRI.PowerupCount; i++)
    {
        GetShowdownMapPosition(GRI, GRI.GetPowerupLocation(i), X, Y);
        DrawPowerupMarker(C, GRI.GetPowerupType(i), X, Y);
    }

    C.Font = GetConsoleFont(C);
    C.FontScaleX = FClamp(720.0 / C.SizeY, 1.0, 1.5);
    C.FontScaleY = C.FontScaleX;
    CacheSpawnPositions(GRI);
    HoveredSpawnIndex = -1;
    if ((GRI.ActivePicker != None) && (GRI.ActivePicker == PlayerOwner.PlayerReplicationInfo))
        HoveredSpawnIndex = FindSpawnAt(GRI, DraftMouseX, DraftMouseY);
    bRandomButtonShown = (GRI.ActivePicker != None) && (GRI.ActivePicker == PlayerOwner.PlayerReplicationInfo);
    bRandomButtonHover = bRandomButtonShown && IsOverRandomButton(DraftMouseX, DraftMouseY);
    if (bRandomButtonHover)
        HoveredSpawnIndex = -1;
    for (i = 0; i < SpawnScreenCount; i++)
        if (i != HoveredSpawnIndex)
            DrawSpawnPin(C, GRI, i, SpawnScreenX[i], SpawnScreenY[i]);
    if (HoveredSpawnIndex >= 0)
        DrawSpawnPin(C, GRI, HoveredSpawnIndex, SpawnScreenX[HoveredSpawnIndex], SpawnScreenY[HoveredSpawnIndex]);
    if (bRandomButtonShown)
        DrawRandomButton(C);

    Caption = DraftNotice;
    if ((Caption == "") && bRandomButtonHover)
        Caption = "PICK A RANDOM OPEN SPAWN";
    if ((Caption == "") && (HoveredSpawnIndex >= 0))
        Caption = "SPAWN " $ string(HoveredSpawnIndex + 1) $ "  -  " $ SpawnDescription(GRI, HoveredSpawnIndex);
    if (Caption != "")
    {
        C.StrLen(Caption, W, H);
        Panel(C, MapLeft, MapTop + MapHeight, MapWidth, H + 8, C.MakeColor(0, 0, 0, 170));
        Label(C, Caption, MapLeft + (MapWidth - W) * 0.5, MapTop + MapHeight + 4, C.MakeColor(255, 214, 40, 255), MapWidth - 16);
    }

    DrawDraftFooter(C, GRI);
    DrawDraftCursor(C);

    C.DrawColor = OldColor;
    C.Style = OldStyle;
    C.Font = OldFont;
    C.FontScaleX = OldScaleX;
    C.FontScaleY = OldScaleY;
}

// Bottom-right corner inside the map panel; the floor plan keeps a margin there.
simulated function DrawRandomButton(Canvas C)
{
    local float TW, TH;
    local color Fill, Edge;

    C.StrLen("RANDOM", TW, TH);
    RandomButtonW = TW + 28;
    RandomButtonH = TH + 12;
    RandomButtonX = MapLeft + MapWidth - RandomButtonW - 10;
    RandomButtonY = MapTop + MapHeight - RandomButtonH - 10;
    Fill = C.MakeColor(40, 44, 52, 220);
    Edge = C.MakeColor(150, 156, 166, 255);
    if (bRandomButtonHover)
    {
        Fill = C.MakeColor(70, 62, 20, 235);
        Edge = C.MakeColor(255, 214, 40, 255);
    }
    Panel(C, RandomButtonX, RandomButtonY, RandomButtonW, RandomButtonH, Fill);
    Outline(C, RandomButtonX, RandomButtonY, RandomButtonW, RandomButtonH, 2, Edge);
    Label(C, "RANDOM", RandomButtonX + (RandomButtonW - TW) * 0.5, RandomButtonY + (RandomButtonH - TH) * 0.5, C.MakeColor(255, 255, 255, 255));
}

simulated function bool IsOverRandomButton(float PX, float PY)
{
    return (RandomButtonW > 0) && (PX >= RandomButtonX) && (PX <= RandomButtonX + RandomButtonW)
        && (PY >= RandomButtonY) && (PY <= RandomButtonY + RandomButtonH);
}

// Any start this player may still take, chosen uniformly; -1 if none.
simulated function int PickRandomSpawn(ShowdownGameReplicationInfo GRI)
{
    local int i, Seen, Choice;

    Choice = -1;
    if ((GRI == None) || (PlayerOwner == None))
        return -1;
    for (i = 0; i < GRI.SpawnCount; i++)
        if (GRI.IsSpawnAvailable(i, PlayerOwner.PlayerReplicationInfo))
        {
            Seen++;
            if (Rand(Seen) == 0)
                Choice = i;
        }
    return Choice;
}

// The GUI controller does not show its pointer over the draft, so draw one at
// the position the pin hit-test uses: what is under the arrow is what is picked.
simulated function DrawDraftCursor(Canvas C)
{
    local Material Cursor;
    local float Size;

    Cursor = Material'InterfaceContent.Menu.MouseCursor';
    if (Cursor == None)
        return;
    Size = FMax(1, Cursor.MaterialUSize()) * FClamp(C.SizeY / 720.0, 1.0, 2.0);
    C.Style = ERenderStyle.STY_Alpha;
    C.DrawColor = C.MakeColor(255, 255, 255, 255);
    C.SetPos(DraftMouseX, DraftMouseY);
    C.DrawTile(Cursor, Size, Size, 0, 0, Cursor.MaterialUSize(), Cursor.MaterialVSize());
}

simulated function DrawSuddenDeath(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local color OldColor;
    local byte OldStyle;
    local font OldFont;
    local string LabelText;

    OldColor = C.DrawColor;
    OldStyle = C.Style;
    OldFont = C.Font;

    C.Style = ERenderStyle.STY_Alpha;
    C.Font = GetConsoleFont(C);
    C.DrawColor = C.MakeColor(255, 85, 45, 255);
    LabelText = "SUDDEN DEATH  HEALTH -"$GRI.SuddenDeathHealthDamage$"  ARMOR -"$GRI.SuddenDeathArmorDamage;
    C.SetPos(C.SizeX * 0.04, C.SizeY * 0.14);
    C.DrawText(LabelText);

    C.DrawColor = OldColor;
    C.Style = OldStyle;
    C.Font = OldFont;
}
