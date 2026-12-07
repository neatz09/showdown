class ShowdownChatMessage extends SayMessagePlus;

static function color GetConsoleColor(PlayerReplicationInfo RelatedPRI_1)
{
    if ((RelatedPRI_1 == None) || (RelatedPRI_1.Team == None))
        return default.DrawColor;

    if (RelatedPRI_1.Team.TeamIndex == 0)
        return default.RedTeamColor;

    return default.BlueTeamColor;
}

defaultproperties
{
    DrawColor=(R=255,G=255,B=255,A=255)
    RedTeamColor=(R=220,G=70,B=70,A=255)
    BlueTeamColor=(R=70,G=130,B=235,A=255)
}
