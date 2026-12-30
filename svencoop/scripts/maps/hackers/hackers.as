#include "ns/weapon_ns_shotgun"
#include "ns/weapon_ns_knife"
#include "ns/weapon_ns_grenadegun"

void MapInit()
{
	NS_SHOTGUN::Register();
	NS_KNIFE::Register();
	NS_GRENADEGUN::Register();
}