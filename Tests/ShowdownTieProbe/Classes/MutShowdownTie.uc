class MutShowdownTie extends Mutator;

var PlayerController Players[2];
var ShowdownTieClient Clients[2];
var int Completed[2];
var int Stage, Reports, Failures;
var float StageTime;
var int ScoreRed, ScoreBlue;
var bool bManual;

function Check(bool Pass, string Detail)
{
    Reports++;
    if (!Pass)
        Failures++;
    Log("SHOWDOWNTIE passed=" $ Pass $ " " $ Detail);
}

function ClientDone(PlayerController PC, int Command)
{
    if (PC == Players[0]) Completed[0] = Command;
    if (PC == Players[1]) Completed[1] = Command;
}

function PostBeginPlay()
{
    Super.PostBeginPlay();
    bManual = Level.Game.HasOption(Level.GetLocalURL(), "TieManual");
    SetTimer(0.1, True);
}

function KillPawn(Controller Victim, Controller Killer)
{
    local Pawn KillerPawn;
    if (Victim == None || Victim.Pawn == None)
        return;
    if (Killer != None)
        KillerPawn = Killer.Pawn;
    Victim.Pawn.TakeDamage(1000, KillerPawn, Victim.Pawn.Location, vect(0,0,0), class'DamTypeRocket');
}

function NextStage()
{
    Stage++;
    StageTime = Level.TimeSeconds;
    Log("SHOWDOWNTIE stage=" $ Stage);
}

function SnapshotScores(ShowdownGame G)
{
    ScoreRed = int(G.Teams[0].Score);
    ScoreBlue = int(G.Teams[1].Score);
}

function bool Waited(float Seconds)
{
    return Level.TimeSeconds - StageTime >= Seconds;
}

function ShowdownGameReplicationInfo GRI(ShowdownGame G)
{
    return ShowdownGameReplicationInfo(G.GameReplicationInfo);
}

function Command(int Cmd)
{
    if (Clients[0] != None) Clients[0].Command = Cmd;
    if (Clients[1] != None) Clients[1].Command = Cmd;
}

function Timer()
{
    local Controller C;
    local ShowdownGame G;
    local int Side;

    G = ShowdownGame(Level.Game);
    if (G == None)
        return;

    if (Stage == 0)
    {
        for (C = Level.ControllerList; C != None; C = C.NextController)
            if (PlayerController(C) != None && C.PlayerReplicationInfo != None && C.PlayerReplicationInfo.Team != None)
            {
                Side = C.PlayerReplicationInfo.Team.TeamIndex;
                if (Side < 2 && Players[Side] == None)
                {
                    Players[Side] = PlayerController(C);
                    Clients[Side] = Spawn(class'ShowdownTieClient', C);
                    Clients[Side].Probe = Self;
                }
            }
        if (Clients[0] != None && Clients[1] != None && Clients[0].bReady && Clients[1].bReady)
        {
            ShowdownTieGame(G).bAllowStart = True;
            G.StartMatch();
            NextStage();
            if (bManual)
            {
                Log("SHOWDOWNTIE manual mode: no scripted picks");
                Stage = 1000;
            }
        }
        return;
    }
    if (bManual)
        return;

    // Round 1: both pick through the map; then a same-frame trade, red dies first.
    if (Stage == 1) { Command(1); NextStage(); return; }
    if (Stage == 2)
    {
        if (G.RoundState != 2) { if (Waited(60)) { Check(false, "round 1 never started"); Stage = 99; } return; }
        Check(Players[0].Pawn != None && Players[1].Pawn != None, "both players spawn after map picks");
        Check(G.GetAssignedSpawnIndex(Players[0]) != G.GetAssignedSpawnIndex(Players[1]), "picks are distinct starts");
        NextStage(); return;
    }
    if (Stage == 3 && Waited(2))
    {
        SnapshotScores(G);
        KillPawn(Players[0], Players[1]);
        KillPawn(Players[1], Players[0]);
        NextStage(); return;
    }
    if (Stage == 4 && Waited(1.5))
    {
        Check(G.RoundState == 4, "same-frame trade (red first) ends the round (state=" $ G.RoundState $ ")");
        Check(int(G.Teams[0].Score) == ScoreRed && int(G.Teams[1].Score) == ScoreBlue, "same-frame trade awards no point (draw)");
        Check(GRI(G).SummaryRound == 1 && GRI(G).SummaryWinnerTeam == 255 && GRI(G).SummaryKillCount == 2 && GRI(G).SurvivorCount == 0,
            "draw summary: 2 kills, nobody standing (kills=" $ GRI(G).SummaryKillCount $ " survivors=" $ GRI(G).SurvivorCount $ ")");
        Command(2);
        NextStage(); return;
    }
    if (Stage == 5)
    {
        if (G.RoundState == 1 && G.RoundNumber == 2) { Check(true, "next round drafts after the draw"); NextStage(); }
        else if (Waited(15)) { Check(false, "stuck after draw: state=" $ G.RoundState @ "round=" $ G.RoundNumber); Stage = 99; }
        return;
    }

    // Round 2: same-frame trade, blue dies first.
    if (Stage == 6) { Command(3); NextStage(); return; }
    if (Stage == 7)
    {
        if (G.RoundState != 2) { if (Waited(60)) { Check(false, "round 2 never started"); Stage = 99; } return; }
        NextStage(); return;
    }
    if (Stage == 8 && Waited(2))
    {
        SnapshotScores(G);
        KillPawn(Players[1], Players[0]);
        KillPawn(Players[0], Players[1]);
        NextStage(); return;
    }
    if (Stage == 9 && Waited(1.5))
    {
        Check(G.RoundState == 4 && int(G.Teams[0].Score) == ScoreRed && int(G.Teams[1].Score) == ScoreBlue,
            "same-frame trade (blue first) is also a draw");
        NextStage(); return;
    }
    if (Stage == 10)
    {
        if (G.RoundState == 1 && G.RoundNumber == 3) { Check(true, "next round drafts after the second draw"); NextStage(); }
        else if (Waited(15)) { Check(false, "stuck after second draw"); Stage = 99; }
        return;
    }

    // Round 3: ordinary kill still scores.
    if (Stage == 11) { Command(5); NextStage(); return; }
    if (Stage == 12)
    {
        if (G.RoundState != 2) { if (Waited(60)) { Check(false, "round 3 never started"); Stage = 99; } return; }
        NextStage(); return;
    }
    if (Stage == 13 && Waited(2))
    {
        SnapshotScores(G);
        KillPawn(Players[0], Players[1]);
        NextStage(); return;
    }
    if (Stage == 14 && Waited(1.5))
    {
        Check(G.RoundState == 4 && int(G.Teams[1].Score) == ScoreBlue + 1 && int(G.Teams[0].Score) == ScoreRed,
            "single kill gives blue the round (state=" $ G.RoundState @ "blue " $ ScoreBlue $ "->" $ int(G.Teams[1].Score)
            @ "red " $ ScoreRed $ "->" $ int(G.Teams[0].Score) $ ")");
        Check(GRI(G).SummaryRound == 3 && GRI(G).SummaryWinnerTeam == 1 && GRI(G).SummaryKillCount == 1
            && GRI(G).SummaryKiller[0] == Players[1].PlayerReplicationInfo.PlayerName
            && GRI(G).SummaryVictim[0] == Players[0].PlayerReplicationInfo.PlayerName
            && GRI(G).SummaryWeapon[0] == "Rocket Launcher",
            "win summary lists the kill (" $ GRI(G).SummaryKiller[0] @ "[" $ GRI(G).SummaryWeapon[0] $ "]" @ GRI(G).SummaryVictim[0] $ ")");
        Check(GRI(G).SurvivorCount == 1 && GRI(G).SurvivorName[0] == Players[1].PlayerReplicationInfo.PlayerName
            && GRI(G).SurvivorHealth[0] > 0, "win summary lists the survivor with health (" $ GRI(G).SurvivorHealth[0] $ " HP)");
        Command(6);
        NextStage(); return;
    }
    if (Stage == 15)
    {
        if (G.RoundState == 1 && G.RoundNumber == 4) { NextStage(); }
        else if (Waited(15)) { Check(false, "stuck after normal round"); Stage = 99; }
        return;
    }

    // Round 4: last enemy disconnects mid-round.
    if (Stage == 16) { Command(7); NextStage(); return; }
    if (Stage == 17)
    {
        if (G.RoundState != 2) { if (Waited(60)) { Check(false, "round 4 never started"); Stage = 99; } return; }
        NextStage(); return;
    }
    if (Stage == 18 && Waited(2))
    {
        SnapshotScores(G);
        Clients[1].Command = 9;
        NextStage(); return;
    }
    if (Stage == 19)
    {
        if (G.RoundState == 4 || G.bGameEnded)
        {
            Check(int(G.Teams[0].Score) == ScoreRed + 1, "red wins when the last blue disconnects (" $ Level.TimeSeconds - StageTime $ "s)");
            NextStage();
        }
        else if (Waited(10)) { Check(false, "round not resolved after disconnect: state=" $ G.RoundState); NextStage(); }
        return;
    }
    if (Stage == 20)
    {
        Log("SHOWDOWNTIE summary reports=" $ Reports @ "failures=" $ Failures);
        NextStage();
        ConsoleCommand("exit");
    }
    if (Stage == 99)
    {
        Log("SHOWDOWNTIE summary reports=" $ Reports @ "failures=" $ Failures @ "(aborted)");
        Stage = 100;
        ConsoleCommand("exit");
    }
}
