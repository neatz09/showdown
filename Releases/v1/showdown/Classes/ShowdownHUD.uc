class ShowdownHUD extends HudCTeamDeathMatch;

var transient float MapLeft;
var transient float MapTop;
var transient float MapWidth;
var transient float MapHeight;
var transient int HoveredSpawnIndex;
var transient bool bLoggedWeaponMarkerState;
var transient byte LastLoggedWeaponCount;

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

simulated function Message(PlayerReplicationInfo PRI, coerce string Msg, name MsgType)
{
    local Class<LocalMessage> LocalMessageClass;

    switch (MsgType)
    {
        case 'Say':
            if (PRI == None)
                return;
            Msg = PRI.PlayerName $ ": " $ Msg;
            LocalMessageClass = class'ShowdownChatMessage';
            break;
        case 'TeamSay':
            if (PRI == None)
                return;
            Msg = PRI.PlayerName $ "(" $ PRI.GetLocationName() $ "): " $ Msg;
            LocalMessageClass = class'ShowdownChatMessage';
            break;
        default:
            Super.Message(PRI, Msg, MsgType);
            return;
    }

    AddTextMessage(Msg, LocalMessageClass, PRI);
}

simulated event PostRender(Canvas C)
{
    local ShowdownGameReplicationInfo GRI;

    Super.PostRender(C);

    GRI = ShowdownGameReplicationInfo(Level.GRI);
    if (GRI == None)
        return;

    if (!GRI.bSpawnDraftActive && GRI.ShowdownRoundState == 3)
        DrawSuddenDeath(C, GRI);
}

simulated function GetShowdownMapBounds(out float OutLeft, out float OutTop, out float OutWidth, out float OutHeight)
{
    OutLeft = MapLeft;
    OutTop = MapTop;
    OutWidth = MapWidth;
    OutHeight = MapHeight;
}

simulated function bool GetShowdownMapPosition(ShowdownGameReplicationInfo GRI, vector WorldLocation, out float OutX, out float OutY)
{
    local float RangeX, RangeY, Scale, InnerW, InnerH;
    if (GRI == None || MapWidth <= 0 || MapHeight <= 0)
        return false;
    RangeX = FMax(1.0, GRI.MapMax.X - GRI.MapMin.X);
    RangeY = FMax(1.0, GRI.MapMax.Y - GRI.MapMin.Y);
    InnerW = FMax(1.0, MapWidth - 72.0);
    InnerH = FMax(1.0, MapHeight - 96.0);
    Scale = FMin(InnerW / RangeX, InnerH / RangeY);
    OutX = MapLeft + MapWidth * 0.5 + (WorldLocation.X - (GRI.MapMin.X + GRI.MapMax.X) * 0.5) * Scale;
    OutY = MapTop + MapHeight * 0.5 + 8 - (WorldLocation.Y - (GRI.MapMin.Y + GRI.MapMax.Y) * 0.5) * Scale;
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

simulated function DrawSpawnMarker(Canvas C, ShowdownGameReplicationInfo GRI, int Index, float X, float Y)
{
    local color Tint;
    local float R,W,H;
    local string LabelText;
    local bool Available;
    Available = GRI.GetSpawnState(Index) == 0;
    Tint = TeamTint(C,255);
    if (!Available)
        Tint = TeamTint(C,GRI.GetSpawnOwnerTeam(Index));
    else if (!GRI.IsSpawnAvailable(Index,PlayerOwner.PlayerReplicationInfo))
        Tint = C.MakeColor(103,116,133,255);
    R = 12;
    if (HoveredSpawnIndex == Index && Available)
    {
        R = 15 + 1.5 * Sin(Level.TimeSeconds * 4);
        Panel(C,X-R-3,Y-R-3,2*R+6,2*R+6,C.MakeColor(Tint.R,Tint.G,Tint.B,45));
    }
    Panel(C,X-R,Y-R,2*R,2*R,Tint);
    Panel(C,X-R+2,Y-R+2,2*R-4,2*R-4,C.MakeColor(14,25,39,255));
    if (!Available)
        Panel(C,X-R+2,Y+R-5,2*R-4,3,Tint);
    LabelText = string(Index+1);
    C.StrLen(LabelText,W,H);
    Label(C,LabelText,X-W*0.5,Y-H*0.5,Tint);
}

simulated function DrawWeaponMarker(Canvas C, byte WeaponType, float X, float Y)
{
    local float SourceU;
    local float SourceV;
    local float SourceWidth;
    local float SourceHeight;

    C.DrawColor = C.MakeColor(8, 12, 18, 235);
    C.SetPos(X - 16, Y - 13);
    C.DrawTile(Texture'Engine.BlackTexture', 32, 26, 0, 0, 1, 1);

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

    C.DrawColor = C.MakeColor(8, 12, 18, 235);
    C.SetPos(X - 16, Y - 13);
    C.DrawTile(Texture'Engine.BlackTexture', 32, 26, 0, 0, 1, 1);
    C.DrawColor = MarkerColor;
    C.SetPos(X - DrawWidth * 0.5, Y - DrawHeight * 0.5);
    C.DrawTile(Material'HudContent.Generic.HUD', DrawWidth, DrawHeight,
        SourceU, SourceV, SourceWidth, SourceHeight);
}

simulated function DrawSpawnMap(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local int i, SecondsLeft;
    local float X,Y,W,H,OldScaleX,OldScaleY;
    local color OldColor;
    local byte OldStyle;
    local font OldFont;
    local string Status;

    OldColor=C.DrawColor; OldStyle=C.Style; OldFont=C.Font;
    OldScaleX=C.FontScaleX; OldScaleY=C.FontScaleY;
    C.Style=ERenderStyle.STY_Alpha;
    C.Font=GetConsoleFont(C);
    C.FontScaleX=FClamp(720.0/C.SizeY,1.0,1.5);
    C.FontScaleY=C.FontScaleX;
    Panel(C,0,0,C.SizeX,C.SizeY,C.MakeColor(5,10,19,230));
    Label(C,"S H O W D O W N  /  v" $ class'ShowdownGame'.static.GetReleaseVersion(),C.SizeX*0.04,C.SizeY*0.035,C.MakeColor(236,244,255,255));
    Label(C,"SPAWN DRAFT  /  ROUND " $ GRI.RoundNumber,C.SizeX*0.04,C.SizeY*0.075,C.MakeColor(108,218,222,255));
    Label(C,Level.Title,C.SizeX*0.62,C.SizeY*0.055,C.MakeColor(145,166,191,255),C.SizeX*0.34);
    DrawDraftOrder(C,GRI);

    MapLeft=C.SizeX*0.34; MapTop=C.SizeY*0.14;
    MapWidth=C.SizeX*0.62; MapHeight=C.SizeY*0.49;
    Panel(C,MapLeft,MapTop,MapWidth,MapHeight,C.MakeColor(13,23,37,245));
    Panel(C,MapLeft,MapTop,MapWidth,2,C.MakeColor(76,168,181,255));
    for (i=1;i<10;i++)
    {
        Panel(C,MapLeft+MapWidth*i/10,MapTop+32,1,MapHeight-52,C.MakeColor(40,65,85,65));
        if(i<6)
            Panel(C,MapLeft+14,MapTop+32+(MapHeight-52)*i/6,MapWidth-28,1,C.MakeColor(40,65,85,65));
    }
    Label(C,"TACTICAL OVERVIEW",MapLeft+14,MapTop+10,C.MakeColor(145,166,191,255));
    SecondsLeft=GRI.SelectionSecondsRemaining;
    Status=string(SecondsLeft) $ "s";
    if (GRI.SpawnDraftWarning!="")
        Status="PAUSED";
    C.StrLen(Status,W,H);
    Label(C,Status,MapLeft+MapWidth-W-14,MapTop+10,C.MakeColor(108,218,222,255));
    if (SecondsLeft<=3 && GRI.SpawnDraftWarning=="")
        Label(C,Status,MapLeft+MapWidth-W-14,MapTop+10,C.MakeColor(255,159,90,255));
    for(i=0;i<GRI.WeaponCount;i++)
    {
        GetShowdownMapPosition(GRI,GRI.GetWeaponLocation(i),X,Y);
        DrawWeaponMarker(C,GRI.GetWeaponType(i),X,Y);
    }
    for(i=0;i<GRI.PowerupCount;i++)
    {
        GetShowdownMapPosition(GRI,GRI.GetPowerupLocation(i),X,Y);
        DrawPowerupMarker(C,GRI.GetPowerupType(i),X,Y);
    }
    for(i=0;i<GRI.SpawnCount;i++)
    {
        GetShowdownMapPosition(GRI,GRI.GetSpawnLocation(i),X,Y);
        DrawSpawnMarker(C,GRI,i,X,Y);
    }
    Label(C,"CYAN: OPEN    RED / BLUE: CLAIMED",MapLeft+14,MapTop+MapHeight-22,C.MakeColor(145,166,191,255));
    Panel(C,MapLeft,C.SizeY*0.66,MapWidth,C.SizeY*0.28,C.MakeColor(13,23,37,245));
    Label(C,"AVAILABLE STARTS",MapLeft+14,C.SizeY*0.675,C.MakeColor(145,166,191,255));
    Label(C,"Click a marker or list entry to lock your start.  Unchosen starts are assigned when time expires.",C.SizeX*0.04,C.SizeY*0.962,C.MakeColor(145,166,191,255),C.SizeX*0.92);
    C.DrawColor=OldColor; C.Style=OldStyle; C.Font=OldFont;
    C.FontScaleX=OldScaleX; C.FontScaleY=OldScaleY;
}

simulated function DrawDraftOrder(Canvas C, ShowdownGameReplicationInfo GRI)
{
    local float L,T,W,H,RowH,Y,TextW,TextH;
    local int i,First,Visible;
    local color Tint;
    local PlayerReplicationInfo PRI;
    local string Status;
    L=C.SizeX*0.04; T=C.SizeY*0.14; W=C.SizeX*0.28; H=C.SizeY*0.80;
    Panel(C,L,T,W,H,C.MakeColor(13,23,37,245));
    Panel(C,L,T,3,H,C.MakeColor(57,91,115,255));
    Label(C,"PICK ORDER",L+14,T+14,C.MakeColor(145,166,191,255));
    Status="Waiting for players";
    if (GRI.ActivePicker != None)
    {
        Status=GRI.ActivePicker.PlayerName $ " is choosing";
        if (GRI.ActivePicker == PlayerOwner.PlayerReplicationInfo)
            Status="YOUR TURN - CHOOSE A START";
    }
    if (GRI.SpawnDraftWarning!="")
        Status=GRI.SpawnDraftWarning;
    Label(C,Status,L+14,T+H-44,C.MakeColor(108,218,222,255),W-28);
    Label(C,"One life. Make your opening count.",L+14,T+H-23,C.MakeColor(145,166,191,255),W-28);
    RowH=FMax(24,C.SizeY*0.058);
    Visible=Max(1,int((H-106)/RowH));
    First=Max(0,Min(int(GRI.DraftPlayerIndex)-Visible/2,int(GRI.DraftPlayerCount)-Visible));
    for(i=First;i<Min(int(GRI.DraftPlayerCount),First+Visible);i++)
    {
        Y=T+46+(i-First)*RowH;
        PRI=GRI.GetDraftPlayer(i);
        if(PRI==None)continue;
        Tint=TeamTint(C,255);
        if(PRI.Team!=None)Tint=TeamTint(C,PRI.Team.TeamIndex);
        if(i==GRI.DraftPlayerIndex)
        {
            Panel(C,L+10,Y,W-20,RowH-4,C.MakeColor(28,48,65,255));
            Panel(C,L+10,Y,3,RowH-4,Tint);
        }
        Label(C,string(i+1),L+20,Y+5,C.MakeColor(145,166,191,255));
        Label(C,PRI.PlayerName,L+48,Y+5,Tint,W-112);
        Status="NEXT";
        if(i<GRI.DraftPlayerIndex)Status="SET";
        if(i==GRI.DraftPlayerIndex)Status="PICK";
        C.StrLen(Status,TextW,TextH);
        Label(C,Status,L+W-TextW-18,Y+5,C.MakeColor(145,166,191,255));
    }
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
