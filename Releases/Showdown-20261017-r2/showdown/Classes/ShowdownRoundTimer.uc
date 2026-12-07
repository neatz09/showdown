class ShowdownRoundTimer extends Info;

var ShowdownGame Showdown;

function Initialize(ShowdownGame NewShowdown)
{
    Showdown = NewShowdown;
    SetTimer(1.0, true);
}

function Timer()
{
    if (Showdown == None)
    {
        Destroy();
        return;
    }

    Showdown.ServerTimerTick();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
