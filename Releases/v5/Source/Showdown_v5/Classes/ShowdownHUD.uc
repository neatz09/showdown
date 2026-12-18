class ShowdownHUD extends HudCTeamDeathMatch;

// Showdown's default HUD only adds team-coloured chat. Everything else Showdown
// draws lives in ShowdownOverlay, which works on any HUD.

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
