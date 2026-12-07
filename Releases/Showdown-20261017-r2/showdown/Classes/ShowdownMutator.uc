class ShowdownMutator extends DMMutator;

function PostBeginPlay()
{
    Super.PostBeginPlay();
    class'ShowdownConfig'.static.StaticSaveConfig();
}

defaultproperties
{
    bAddToServerPackages=True
}
