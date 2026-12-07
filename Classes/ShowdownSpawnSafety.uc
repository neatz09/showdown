class ShowdownSpawnSafety extends Actor;

static function bool Hazardous(PhysicsVolume V)
{
    return V != None && (V.bWaterVolume || V.bDestructive
        || (V.bPainCausing && V.DamagePerSec > 0));
}

static function bool Validate(ShowdownGame G,PlayerStart Anchor,vector Offset,float Radius,float Height,out vector Candidate)
{
    local vector HitLocation,HitNormal,Top,Corner,Extent,Delta;
    local Actor Hit;
    local PlayerStart OtherStart;
    local ShowdownSpawnSafety Clearance;
    local PhysicsVolume V;
    local int i;
    local bool Safe;
    Top=Anchor.Location+Offset+vect(0,0,64);
    Hit=G.Trace(HitLocation,HitNormal,Top-vect(0,0,256),Top,true);
    if (Hit == None || HitNormal.Z < 0.75 || Mover(Hit) != None
        || (!Hit.bWorldGeometry && !Hit.bStatic && LevelInfo(Hit)==None))
        return false;
    Candidate=HitLocation;
    Candidate.Z+=Height+2;
    if (Abs(Candidate.Z-Anchor.Location.Z)>48)
        return false;
    Extent.X=Radius;Extent.Y=Radius;Extent.Z=Height;
    // Sweep a full player volume from the authored start, never through a wall.
    if (G.Trace(HitLocation,HitNormal,Candidate,Anchor.Location,true,Extent) != None)
        return false;
    for (i=0;i<G.SpawnPointCount;i++)
    {
        OtherStart=G.GetSpawnPoint(i);
        if (OtherStart == None)
            continue;
        Delta=Candidate-OtherStart.Location;
        if (Abs(Delta.Z)<2*Height+8 && Square(Delta.X)+Square(Delta.Y)<Square(2*Radius+40))
            return false;
    }
    // All four corners must have support on this floor, not over a ledge.
    for (i=0;i<4;i++)
    {
        Corner=Candidate;
        Corner.X+=(2*(i%2)-1)*Radius;
        Corner.Y+=(2*(i/2)-1)*Radius;
        Hit=G.Trace(HitLocation,HitNormal,Corner-vect(0,0,1)*(Height+14),Corner,true);
        if (Hit == None || HitNormal.Z<0.75 || Mover(Hit)!=None
            || (!Hit.bWorldGeometry && !Hit.bStatic && LevelInfo(Hit)==None)
            || Abs(HitLocation.Z-(Candidate.Z-Height-2))>8)
            return false;
    }
    Clearance=G.Spawn(class'ShowdownSpawnSafety',,,Candidate);
    if (Clearance == None)
        return false;
    Clearance.SetCollisionSize(Radius,Height);
    Safe=VSize(Clearance.Location-Candidate)<1 && Clearance.SetLocation(Candidate+vect(0,0,0.5));
    if (Hazardous(Clearance.PhysicsVolume))
        Safe=false;
    foreach Clearance.TouchingActors(class'PhysicsVolume',V)
        if (Hazardous(V))
            Safe=false;
    Clearance.Destroy();
    return Safe;
}

defaultproperties
{
    bHidden=True
    RemoteRole=ROLE_None
    bCollideActors=True
    bCollideWorld=True
    bBlockActors=True
    bCollideWhenPlacing=True
    bUseCylinderCollision=True
    CollisionRadius=30
    CollisionHeight=48
}
