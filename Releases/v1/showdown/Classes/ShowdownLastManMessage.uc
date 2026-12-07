class ShowdownLastManMessage extends CriticalEventPlus;

var localized string LastManString;

static function string GetString(
    optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1,
    optional PlayerReplicationInfo RelatedPRI_2,
    optional Object OptionalObject
)
{
    return default.LastManString;
}

static function color GetColor(
    optional int Switch,
    optional PlayerReplicationInfo RelatedPRI_1,
    optional PlayerReplicationInfo RelatedPRI_2
)
{
    if ((RelatedPRI_1 != None) && (RelatedPRI_1.Team != None))
        return class'ShowdownChatMessage'.Static.GetConsoleColor(RelatedPRI_1);

    return default.DrawColor;
}

defaultproperties
{
    LastManString="LAST MAN STANDING!"
    Lifetime=4
    DrawColor=(R=255,G=230,B=90,A=255)
}
