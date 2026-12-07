class ShowdownConfig extends Object config(Showdown);

var config float SpawnPickTime;
var config int RoundTimeLimit;
var config int GoalScore;
var config bool bImmediatePowerups;
var config bool bDisableRedeemer;
var config int SuddenDeathHealthDamage;
var config int SuddenDeathArmorDamage;
var config int StartingHealth;
var config int StartingArmor;
var config int MaxHealth;
var config int MaxArmor;

defaultproperties
{
    SpawnPickTime=15.000000
    RoundTimeLimit=180
    GoalScore=5
    bImmediatePowerups=false
    bDisableRedeemer=true
    SuddenDeathHealthDamage=5
    SuddenDeathArmorDamage=5
    StartingHealth=100
    StartingArmor=0
    MaxHealth=100
    MaxArmor=150
}
