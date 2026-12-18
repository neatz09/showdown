class ShowdownTieGame extends ShowdownGame;

var bool bAllowStart;
var bool bManualStart;
var int ManualReadyTicks;

function InitGame(string Options, out string Error)
{
    Super.InitGame(Options, Error);
    // Manual play-test: no probe mutator, start as soon as two players are in.
    if (HasOption(Options, "TieManual"))
    {
        bAllowStart = True;
        bManualStart = True;
        Log("SHOWDOWNTIE manual mode: no scripted picks");
    }
}

function StartMatch()
{
    if (bAllowStart && !GameReplicationInfo.bMatchHasBegun && NumPlayers >= 2)
        Super.StartMatch();
}

// Manual mode: start the match ourselves once both players have been in for 3s,
// instead of waiting on the engine's net-game wait and countdown.
function ServerTimerTick()
{
    if (bManualStart && !GameReplicationInfo.bMatchHasBegun)
    {
        if (NumPlayers >= 2)
            ManualReadyTicks++;
        else
            ManualReadyTicks = 0;
        if (ManualReadyTicks >= 3)
        {
            Log("SHOWDOWNTIE manual start players=" $ NumPlayers);
            StartMatch();
        }
        return;
    }
    Super.ServerTimerTick();
}

defaultproperties
{
    bDelayedStart=False
}
