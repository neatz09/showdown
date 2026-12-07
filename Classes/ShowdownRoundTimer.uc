class ShowdownRoundTimer extends Info;

var ShowdownGame RoundGame;

function Initialize(ShowdownGame NewShowdown)
{
    RoundGame = NewShowdown;
    SetTimer(1.0, true);
}

function Timer()
{
    if (RoundGame == None)
    {
        Destroy();
        return;
    }

    RoundGame.ServerTimerTick();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
