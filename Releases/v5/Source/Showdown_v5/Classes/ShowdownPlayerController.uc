class ShowdownPlayerController extends xPlayer;

// Showdown's default controller. All draft logic lives in ShowdownPlayerLink so
// Showdown also works under mods that install their own controller; this class
// only keeps the console command for picking a spawn by number.

exec function ShowdownPick(int SpawnIndex)
{
    local ShowdownPlayerLink L;

    L = class'ShowdownPlayerLink'.static.FindFor(self);
    if (L != None && SpawnIndex >= 1)
        L.ServerSelectSpawn(SpawnIndex - 1);
}
