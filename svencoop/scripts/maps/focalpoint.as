#include "opfor/nvision"
#include "opfor/weapon_knife"
#include "portal_house_r/weapon_ofshockrifle"
#include "point_checkpoint"

void MapInit()
{
	NightVision::Config( RGBA( 179, 242, 175 ) );
	RegisterKnife();// Register original Opposing Force knife weapon
	RegisterOPSHOCK();
}
void ActivateSurvival( CBaseEntity@ pActivator, CBaseEntity@ pCaller,
	USE_TYPE useType, float flValue )
{
	g_SurvivalMode.Activate();
}
void DisableSurvival( CBaseEntity@ pActivator, CBaseEntity@ pCaller, 
	USE_TYPE useType, float flValue )
{
    g_SurvivalMode.Disable();
}