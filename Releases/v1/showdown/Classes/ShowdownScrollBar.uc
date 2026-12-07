class ShowdownScrollBar extends GUIVertScrollBar;

function InitComponent(GUIController MyController,GUIComponent MyOwner)
{
    Super.InitComponent(MyController,MyOwner);
    MyDecreaseButton.OnDraw=DrawDecrease;
    MyIncreaseButton.OnDraw=DrawIncrease;
    MyGripButton.OnDraw=DrawGrip;
    MyScrollZone.OnDraw=DrawTrack;
}

function bool DrawPart(Canvas C,GUIComponent Part,color Tint,optional string Caption)
{
    local color OldColor;
    local byte OldStyle;
    local float W,H;
    OldColor=C.DrawColor;OldStyle=C.Style;
    C.Style=5;C.DrawColor=Tint;
    C.SetPos(Part.ActualLeft()+3,Part.ActualTop()+1);
    C.DrawTile(Texture'Engine.WhiteTexture',FMax(1,Part.ActualWidth()-6),FMax(1,Part.ActualHeight()-2),0,0,1,1);
    if(Caption!="")
    {
        C.DrawColor=C.MakeColor(108,218,222,255);
        C.StrLen(Caption,W,H);
        C.SetPos(Part.ActualLeft()+(Part.ActualWidth()-W)*0.5,Part.ActualTop()+(Part.ActualHeight()-H)*0.5);
        C.DrawText(Caption,false);
    }
    C.DrawColor=OldColor;C.Style=OldStyle;
    return true;
}

function bool DrawDecrease(Canvas C){return DrawPart(C,MyDecreaseButton,C.MakeColor(25,43,59,255),"-");}
function bool DrawIncrease(Canvas C){return DrawPart(C,MyIncreaseButton,C.MakeColor(25,43,59,255),"+");}
function bool DrawGrip(Canvas C){return DrawPart(C,MyGripButton,C.MakeColor(73,125,144,255));}
function bool DrawTrack(Canvas C){return DrawPart(C,MyScrollZone,C.MakeColor(17,30,43,255));}

defaultproperties
{
    WinWidth=0.016
}
