namespace HookWeapon {
    const string WeaponName = "weapon_hook";
    const string BeamSprite = "sprites/shockwave.spr";
    const string BarbedWireSprite = "sprites/spike_trail.spr";

    const string SpriteDirectory = "hookwars/";

    const string VModel = "models/hookwars/v_fist.mdl";
    const string PModel = "models/hookwars/null.mdl";
    const string WModel = "models/hookwars/w_hook.mdl";
    const string HookModel = "models/hookwars/w_hook.mdl";
    const string SoundHit = "hookwars/stab.ogg";
    const string SoundRelease = "hookwars/swoosh.ogg";
    const string SoundReturn = "hookwars/swoosh.ogg";

    dictionary HookCooldown;
    dictionary HookInUse;
    dictionary HookUsageTime;
    dictionary PlayerGoldValues;
    dictionary PlayerIsHooked;
    dictionary ShareCooldown;
    dictionary BarbedWireCooldown;
    dictionary TouchOfUndeathCooldown;

    class weapon_hook : ScriptBasePlayerWeaponEntity {
        private CBasePlayer@ m_pPlayer {
            get const { return cast<CBasePlayer@>( self.m_hPlayer.GetEntity() ); }
            set { self.m_hPlayer = EHandle( @value ); }
        }

        void Spawn() {
            self.Precache();
            g_EntityFuncs.SetModel(self, WModel);
            self.m_iClip = -1;
            self.m_flNextPrimaryAttack = self.m_flNextSecondaryAttack = g_Engine.time; // Initialize attack times
            self.FallInit();
        }

        void Precache() {
            self.PrecacheCustomModels();
            g_Game.PrecacheModel(VModel);
            g_Game.PrecacheModel(PModel);
            g_Game.PrecacheModel(WModel);
            g_Game.PrecacheModel(HookModel);
            g_Game.PrecacheModel(BeamSprite);
            g_Game.PrecacheModel(BarbedWireSprite);
            g_SoundSystem.PrecacheSound(SoundHit);
            g_SoundSystem.PrecacheSound(SoundRelease);
            g_SoundSystem.PrecacheSound(SoundReturn);
            g_SoundSystem.PrecacheSound("weapons/xbow_hit1.wav");
            g_Game.PrecacheGeneric("sprites/" + SpriteDirectory + self.pev.classname + ".txt");
        }

        bool GetItemInfo(ItemInfo& out info) {
            info.iMaxAmmo1 = -1;
            info.iAmmo1Drop = -1;
            info.iMaxAmmo2 = -1;
            info.iAmmo2Drop = -1;
            info.iMaxClip = -1;
            info.iSlot = 0;
            info.iPosition = 5;
            info.iId = g_ItemRegistry.GetIdForName(self.pev.classname);
            info.iWeight = 5;
            return true;
        }

        bool AddToPlayer(CBasePlayer@ pPlayer) {
            if (!BaseClass.AddToPlayer(pPlayer))
                return false;

            @m_pPlayer = pPlayer;

            CustomKeyvalues@ pCustom = pPlayer.GetCustomKeyvalues();
            if (!pCustom.GetKeyvalue("$i_extradmg").Exists()) {
                pCustom.SetKeyvalue("$i_extradmg", 0);
            }
            if (!pCustom.GetKeyvalue("$i_pulldmgitem").Exists()) {
                pCustom.SetKeyvalue("$i_pulldmgitem", 0);
            }
            if (!pCustom.GetKeyvalue("$i_grappler").Exists()) {
                pCustom.SetKeyvalue("$i_grappler", 0);
            }
            if (!pCustom.GetKeyvalue("$i_twirlupgrade").Exists()) {
                pCustom.SetKeyvalue("$i_twirlupgrade", 0);
            }
            if (!pCustom.GetKeyvalue("$i_hookspeedupgrade").Exists()) {
                pCustom.SetKeyvalue("$i_hookspeedupgrade", 0);
            }
            if (!pCustom.GetKeyvalue("$i_pullspeedupgrade").Exists()) {
                pCustom.SetKeyvalue("$i_pullspeedupgrade", 0);
            }
            if (!pCustom.GetKeyvalue("$i_hookcooldown").Exists()) {
                pCustom.SetKeyvalue("$i_hookcooldown", 0);
            }
            if (!pCustom.GetKeyvalue("$i_lifestealhookitem").Exists()) {
                pCustom.SetKeyvalue("$i_lifestealhookitem", 0);
            }
            if (!pCustom.GetKeyvalue("$i_gold").Exists()) {
                pCustom.SetKeyvalue("$i_gold", 0);
            }
            if (!pCustom.GetKeyvalue("$i_techiesscope").Exists()) {
                pCustom.SetKeyvalue("$i_techiesscope", 0);
            }
            if (pCustom.GetKeyvalue("$i_techiesscope").GetInteger() == 1) {
                pCustom.SetKeyvalue("$i_techiesScopeEnabled", 1);
            }
            if (!pCustom.GetKeyvalue("$i_coinhook").Exists()) {
                pCustom.SetKeyvalue("$i_coinhook", 0);
            }
            if (!pCustom.GetKeyvalue("$i_agility").Exists()) {
                pCustom.SetKeyvalue("$i_agility", 0);
            }
            if (!pCustom.GetKeyvalue("$i_willtowin").Exists()) {
                pCustom.SetKeyvalue("$i_willtowin", 0);
            }
            

            NetworkMessage message(MSG_ONE, NetworkMessages::WeapPickup, pPlayer.edict());
            message.WriteLong(self.m_iId);
            message.End();

            return true;
        }

        bool Deploy() {
            bool result = self.DefaultDeploy(VModel, PModel, 0, "crowbar");
            self.m_flNextSecondaryAttack = self.m_flNextPrimaryAttack = g_Engine.time;
            return result;
        }

        void Holster(int skiplocal) {
            self.m_fInReload = false;
            SetThink(null);
            BaseClass.Holster(skiplocal);
        }

        void PrimaryAttack() {
            // Check if this is a new button press
            if ((m_pPlayer.m_afButtonPressed & IN_ATTACK) == 0) {
                return;
            }

            float currentTime = g_Engine.time;

            if (self.m_flNextPrimaryAttack > currentTime) {
                return; // Still in cooldown
            }

            if (PlayerIsHooked.exists(m_pPlayer.entindex()) && bool(PlayerIsHooked[m_pPlayer.entindex()])) {
                return; // Prevent hooking if the player is currently hooked
            }

            if (HookInUse.exists(m_pPlayer.entindex()) && bool(HookInUse[m_pPlayer.entindex()])) {
                return; // Prevent hooking if any hook is already in use
            }

            if (ShareCooldown.exists(m_pPlayer.entindex()) && float(ShareCooldown[m_pPlayer.entindex()]) > currentTime) {
                return; // Prevent attack if shared cooldown is active
            }

            self.m_flNextPrimaryAttack = currentTime + 0.2;

            CustomKeyvalues@ pCustom = m_pPlayer.GetCustomKeyvalues();
            int hookCooldown = pCustom.GetKeyvalue("$i_hookcooldown").GetInteger();
            float cooldownReduction = Math.min(hookCooldown * 0.1, 2.0); // Cap reduction at 2.0 seconds
            float cooldownTime = Math.max(3.0 - cooldownReduction, 1.0); // Cap cooldown time at 1 second

            float lastHookTime = -1.0;
            if (HookUsageTime.exists(m_pPlayer.entindex())) {
                lastHookTime = float(HookUsageTime[m_pPlayer.entindex()]);
            }

            float cooldownTimeLeft = lastHookTime + cooldownTime - currentTime;

            if (cooldownTimeLeft > 0.0) {
                ShowCooldownHUDMessage(m_pPlayer, cooldownTimeLeft);
                g_Scheduler.SetTimeout(@this, "UpdateCooldownHUDMessage", 0.1, EHandle(m_pPlayer), lastHookTime, cooldownTime);
                return;
            }

            self.m_flNextPrimaryAttack = currentTime + cooldownTime;
            ShareCooldown[m_pPlayer.entindex()] = currentTime + cooldownTime;

            FireHook();

            ShowCooldownHUDMessage(m_pPlayer, cooldownTime);
            g_Scheduler.SetTimeout(@this, "UpdateCooldownHUDMessage", 0.1, EHandle(m_pPlayer), currentTime, cooldownTime);
        }

        void ShowCooldownHUDMessage(CBasePlayer@ pPlayer, float cooldownTimeLeft) {
            HUDTextParams params;
            params.x = -1.0;
            params.y = 1.0;
            params.effect = 0;
            params.r1 = 255;
            params.g1 = 255;
            params.b1 = 255;
            params.a1 = 0;
            params.r2 = 255;
            params.g2 = 255;
            params.b2 = 255;
            params.a2 = 0;
            params.fadeinTime = 0.0;
            params.fadeoutTime = 0.0;
            params.holdTime = 0.2;
            params.fxTime = 0.5;
            params.channel = 4;

            string message = "Hook cooldown: " + formatFloat(cooldownTimeLeft, "", 1, 1) + " seconds.";
            g_PlayerFuncs.HudMessage(pPlayer, params, message);
        }

        void UpdateCooldownHUDMessage(EHandle hPlayer, float startTime, float cooldownTime) {
            if (!hPlayer.IsValid())
                return;

            CBasePlayer@ pPlayer = cast<CBasePlayer@>(hPlayer.GetEntity());
            float currentTime = g_Engine.time;

            float cooldownTimeLeft = Math.max(cooldownTime - (currentTime - startTime), 0.0);

            ShowCooldownHUDMessage(pPlayer, cooldownTimeLeft);

            if (cooldownTimeLeft > 0.0) {
                g_Scheduler.SetTimeout(@this, "UpdateCooldownHUDMessage", 0.1, hPlayer, startTime, cooldownTime);
            }
        }

		void FireHook() {
			Math.MakeVectors(m_pPlayer.pev.v_angle);
			Vector vecSrc = m_pPlayer.GetGunPosition() + g_Engine.v_forward * 48;
			Vector vecDir = g_Engine.v_forward;

			dictionary keyvalues = {
				{"origin", vecSrc.ToString()},
				{"angles", m_pPlayer.pev.v_angle.ToString()}
			};

			CBaseEntity@ pHookEnt = g_EntityFuncs.CreateEntity("hook_entity", keyvalues, true);
			hook_entity@ pHook = cast<hook_entity@>(CastToScriptClass(pHookEnt));
			@pHook.m_pOwner = m_pPlayer;
			pHook.m_bIsGrappler = false;  // Indicate this is from primary attack (hook)
			pHook.pev.vuser1 = vecSrc;  // Store the initial position

			// Check for explosive chance and apply glow
			CustomKeyvalues@ pCustom = m_pPlayer.GetCustomKeyvalues();
			int explosiveHook = pCustom.GetKeyvalue("$i_explosivehook").GetInteger();

            // Set initial angles based on the pitch condition
            Vector adjustedAngles = m_pPlayer.pev.v_angle;
            if (adjustedAngles.x > -5.0 && adjustedAngles.x < 10.0) {
                adjustedAngles.x += 5.0;
            } else if (adjustedAngles.x <= -7.0 && adjustedAngles.x > -25.0) {
                adjustedAngles.x += 25.0;
            } else if (adjustedAngles.x <= -25.0) {
                adjustedAngles.x += 60.0;
            } else if (adjustedAngles.x >= 15.0 && adjustedAngles.x < 35.0) {
                adjustedAngles.x -= 45.0;
            } else if (adjustedAngles.x >= 35.0) {
                adjustedAngles.x -= 90.0;
            }
            pHook.pev.angles = adjustedAngles;
			
			// Roll 10% chance when the hook is fired
			if (explosiveHook == 1 && Math.RandomLong(1, 10) == 1) {
				pHook.m_bIsExplosive = true;
				pHook.pev.renderfx = kRenderFxGlowShell;
				pHook.pev.rendercolor = Vector(255, 128, 0); // Orange color
				pHook.pev.renderamt = 255;
			}

			// Corrected speed calculations
			int hookSpeedUpgrade = pCustom.GetKeyvalue("$i_hookspeedupgrade").GetInteger();
			
			// Base speeds
			int baseMinSpeed = 1800;
			int baseMaxSpeed = 2500;
			
			// Adjust speeds based on upgrades
			int minSpeed = baseMinSpeed + hookSpeedUpgrade * 50;
			int maxSpeed = baseMaxSpeed + hookSpeedUpgrade * 50;
			
			// Apply a maximum cap to the speed
			int maxSpeedCap = 3500;
			if (maxSpeed > maxSpeedCap) {
				maxSpeed = maxSpeedCap;
			}
			
			// Ensure minSpeed does not exceed maxSpeed
			if (minSpeed > maxSpeed) {
				minSpeed = maxSpeed;
			}
			
			// Calculate random speed within the range
			int randomSpeed = Math.RandomLong(minSpeed, maxSpeed);
			pHook.pev.velocity = vecDir * randomSpeed;

			// Store the speed in the entity's pev.speed
			pHook.pev.speed = randomSpeed;

			// Set angular velocity to spin around the Z-axis only
			pHook.pev.avelocity = Vector(0, 0, -450);  // Z-axis spin (forward)

			g_SoundSystem.EmitSoundDyn(m_pPlayer.edict(), CHAN_ITEM, SoundRelease, 1, ATTN_NORM, 0, PITCH_NORM);

			self.SendWeaponAnim(3);
			m_pPlayer.SetAnimation(PLAYER_ATTACK1);

			pHook.CreateBeamTrail();

			HookInUse[m_pPlayer.entindex()] = true;  // Track hook use
		}

        void SecondaryAttack() {
            float currentTime = g_Engine.time;

            // The same as when holding the primary attack
            if (m_pPlayer.pev.button & IN_ATTACK != 0) {
                return;
            }

            if (PlayerIsHooked.exists(m_pPlayer.entindex()) && bool(PlayerIsHooked[m_pPlayer.entindex()])) {
                return;
            }

            // Check if any hook is already in use
            if (HookInUse.exists(m_pPlayer.entindex())) {
                return; // Prevent grappling if any hook is already in use
            }

            // Check if there's a shared cooldown
            if (ShareCooldown.exists(m_pPlayer.entindex()) && float(ShareCooldown[m_pPlayer.entindex()]) > currentTime) {
                return; // Prevent attack if shared cooldown is active
            }

            CustomKeyvalues@ pCustom = m_pPlayer.GetCustomKeyvalues();
            int grappler = pCustom.GetKeyvalue("$i_grappler").GetInteger();

            if (grappler == 1) {
                // Set the next allowed attack time immediately to prevent rapid re-firing
                self.m_flNextSecondaryAttack = currentTime + 0.2;

                GrapplerAttack();

                // Calculate the cooldown time after the attack with upgrade consideration
                int hookCooldown = pCustom.GetKeyvalue("$i_hookcooldown").GetInteger();
                float cooldownReduction = Math.min(hookCooldown * 0.1, 2.0); // Cap reduction at 2.0 seconds
                float cooldownTime = Math.max(3.0 - cooldownReduction, 1.0); // Cap cooldown time at 1 second

                self.m_flNextSecondaryAttack = currentTime + cooldownTime;

                // Set the shared cooldown
                ShareCooldown[m_pPlayer.entindex()] = currentTime + cooldownTime;
            }
        }

        void GrapplerAttack() {
            float currentTime = g_Engine.time;

            CustomKeyvalues@ pCustom = m_pPlayer.GetCustomKeyvalues();
            int hookCooldown = pCustom.GetKeyvalue("$i_hookcooldown").GetInteger();
            float cooldownReduction = Math.min(hookCooldown * 0.1, 2.0); // Cap reduction at 2.0 seconds
            float cooldownTime = Math.max(3.0 - cooldownReduction, 1.0); // Cap cooldown time at 1 second

            if (HookCooldown.exists(m_pPlayer.entindex())) {
                ShowCooldownHUDMessage(m_pPlayer, cooldownTime);
                return;
            }

            float lastHookTime;
            if (!HookUsageTime.exists(m_pPlayer.entindex())) {
                lastHookTime = -1.0;
            } else {
                HookUsageTime.get(m_pPlayer.entindex(), lastHookTime);
            }

            float cooldownTimeLeft = lastHookTime + cooldownTime - currentTime;

            if (cooldownTimeLeft > 0.0) {
                ShowCooldownHUDMessage(m_pPlayer, cooldownTimeLeft);
                g_Scheduler.SetTimeout(@this, "UpdateCooldownHUDMessage", 0.1, EHandle(m_pPlayer), lastHookTime, cooldownTime);
                return;
            }

            HookUsageTime[m_pPlayer.entindex()] = currentTime;
            self.m_flNextSecondaryAttack = currentTime + cooldownTime; // Cooldown time with upgrade consideration

            FireGrapplerHook();

            ShowCooldownHUDMessage(m_pPlayer, cooldownTime); // Update cooldown time message with upgrade consideration
            g_Scheduler.SetTimeout(@this, "UpdateCooldownHUDMessage", 0.1, EHandle(m_pPlayer), currentTime, cooldownTime);
        }

		void FireGrapplerHook() {
			Math.MakeVectors(m_pPlayer.pev.v_angle);
			Vector vecSrc = m_pPlayer.GetGunPosition() + g_Engine.v_forward * 48;
			Vector vecDir = g_Engine.v_forward;

			dictionary keyvalues = {
				{"origin", vecSrc.ToString()},
				{"angles", m_pPlayer.pev.v_angle.ToString()}
			};

			CBaseEntity@ pHookEnt = g_EntityFuncs.CreateEntity("hook_entity", keyvalues, true);
			hook_entity@ pHook = cast<hook_entity@>(CastToScriptClass(pHookEnt));
			@pHook.m_pOwner = m_pPlayer;
			pHook.m_bIsGrappler = true;  // Indicate this is from secondary attack (grappler)
			pHook.pev.vuser1 = vecSrc;  // Store the initial position

			// Check for explosive chance and apply glow
			CustomKeyvalues@ pCustom = m_pPlayer.GetCustomKeyvalues();
			int explosiveHook = pCustom.GetKeyvalue("$i_explosivehook").GetInteger();

			// Set initial angles based on the pitch condition
            Vector adjustedAngles = m_pPlayer.pev.v_angle;
            if (adjustedAngles.x > -5.0 && adjustedAngles.x < 10.0) {
                // Adjust pitch if pitch is between -5 and 10 degrees
                adjustedAngles.x += 5.0;
            } else if (adjustedAngles.x <= -7.0 && adjustedAngles.x > -25.0) {
                // Adjust pitch if pitch is between -7 and -25 degrees
                adjustedAngles.x += 25.0;
            } else if (adjustedAngles.x <= -25.0) {
                // Adjust pitch if pitch is less than or equal to -25 degrees
                adjustedAngles.x += 60.0;
            } else if (adjustedAngles.x >= 15.0 && adjustedAngles.x < 35.0) {
                // Adjust pitch if pitch is between 15 and 35 degrees
                adjustedAngles.x -= 45.0;
            } else if (adjustedAngles.x >= 35.0) {
                // Adjust pitch if pitch is greater than or equal to 35 degrees
                adjustedAngles.x -= 90.0;
            }
            pHook.pev.angles = adjustedAngles;

			// Roll 10% chance when the hook is fired
			if (explosiveHook == 1 && Math.RandomLong(1, 10) == 1) {
				pHook.m_bIsExplosive = true;
				pHook.pev.renderfx = kRenderFxGlowShell;
				pHook.pev.rendercolor = Vector(255, 128, 0); // Orange color
				pHook.pev.renderamt = 255; // Full brightness
			}

			// Corrected speed calculations
			int hookSpeedUpgrade = pCustom.GetKeyvalue("$i_hookspeedupgrade").GetInteger();
			
			// Base speeds
			int baseMinSpeed = 1800;
			int baseMaxSpeed = 2500;
			
			// Adjust speeds based on upgrades
			int minSpeed = baseMinSpeed + hookSpeedUpgrade * 50;
			int maxSpeed = baseMaxSpeed + hookSpeedUpgrade * 50;
			
			// Apply a maximum cap to the speed
			int maxSpeedCap = 3500;
			if (maxSpeed > maxSpeedCap) {
				maxSpeed = maxSpeedCap;
			}
			
			// Ensure minSpeed does not exceed maxSpeed
			if (minSpeed > maxSpeed) {
				minSpeed = maxSpeed;
			}
			
			// Calculate random speed within the range
			int randomSpeed = Math.RandomLong(minSpeed, maxSpeed);
			pHook.pev.velocity = vecDir * randomSpeed;

			// Store the speed in the entity's pev.speed
			pHook.pev.speed = randomSpeed;

			// Set angular velocity to spin around the Z-axis only
			pHook.pev.avelocity = Vector(0, 0, -450);  // Z-axis spin (forward)

			g_SoundSystem.EmitSoundDyn(m_pPlayer.edict(), CHAN_ITEM, SoundRelease, 1, ATTN_NORM, 0, PITCH_NORM);

			self.SendWeaponAnim(3);
			m_pPlayer.SetAnimation(PLAYER_ATTACK1);

			pHook.CreateBeamTrail();

			HookInUse[m_pPlayer.entindex()] = true;  // Track grappler hook use
		}
    }
    class hook_entity : ScriptBaseEntity {
        CBasePlayer@ m_pOwner;
        EHandle m_hTarget;
        EHandle m_hBeam;
        EHandle m_hBarbedWireBeam;
        bool m_bReturning = false;
        float m_flReturnTimeout = 0.0;
        bool m_bIsGrappler = false;
        bool m_bReturnSoundPlayed = false;
		bool m_bIsExplosive = false;

        void Spawn() {
            Precache();
            g_EntityFuncs.SetModel(self, HookModel);
            self.pev.movetype = MOVETYPE_FLY;
            self.pev.solid = SOLID_BBOX;
            self.pev.gravity = 0.0;
            g_EntityFuncs.SetSize(self.pev, Vector(-4, -4, -4), Vector(4, 4, 4));

            SetTouch(TouchFunction(this.HookTouch));
            SetThink(ThinkFunction(this.FlyThink));
            self.pev.nextthink = g_Engine.time;

            m_flReturnTimeout = g_Engine.time + 3.0;
        }

        void Precache() {
            g_Game.PrecacheModel(HookModel);
            g_Game.PrecacheModel(BeamSprite);
            g_Game.PrecacheModel(BarbedWireSprite);
            g_SoundSystem.PrecacheSound(SoundHit);
        }

        void FlyThink() {
            CustomKeyvalues@ pCustom = m_pOwner.GetCustomKeyvalues();
            int hookSpeedUpgrade = pCustom.GetKeyvalue("$i_hookspeedupgrade").GetInteger();
            int returnSpeed = 1800 + hookSpeedUpgrade * 50; // Calculate return speed based on hook speed upgrades

            if (m_bReturning) {
                Vector vecDir = (m_pOwner.pev.origin - self.pev.origin).Normalize();
                self.pev.velocity = vecDir * returnSpeed; // Use dynamic return speed
                self.pev.solid = SOLID_NOT;

                if (!m_bReturnSoundPlayed) {
                    PlayReturnSound();
                    m_bReturnSoundPlayed = true;
                }

                if ((self.pev.origin - m_pOwner.pev.origin).Length() <= 64.0) {
                    RemoveBeam();
                    HookWeapon::HookInUse.delete(m_pOwner.entindex());
                    PlayerIsHooked[m_pOwner.entindex()] = false;
                    g_EntityFuncs.Remove(self);
                    return;
                }
            } else {
                if (m_hTarget.IsValid()) {
                    self.pev.origin = m_hTarget.GetEntity().pev.origin;

                    float distance = (m_pOwner.pev.origin - self.pev.origin).Length();
                    if (distance <= 64.0) {
                        self.pev.velocity = g_vecZero;
                        m_hTarget.GetEntity().pev.velocity = g_vecZero;
                        RemoveBeam();
                        g_Scheduler.SetTimeout(@this, "CleanupAndRemoveHook", 0.0);
                        HookWeapon::HookInUse.delete(m_pOwner.entindex());
                        PlayerIsHooked[m_pOwner.entindex()] = false;
                        return;
                    }
                } else {
                    float maxDistance = 2100.0;
                    if ((self.pev.origin - self.pev.vuser1).Length() > maxDistance) {
                        m_bReturning = true;
                        self.pev.solid = SOLID_NOT;

                        if (!m_bReturnSoundPlayed) {
                            PlayReturnSound();
                            m_bReturnSoundPlayed = true;
                        }
                    }
                }
            }

            if (m_hBarbedWireBeam.IsValid()) {
                CheckBeamCollisions();
            }

            if (m_hBeam.IsValid()) {
                CBeam@ pBeam = cast<CBeam@>(m_hBeam.GetEntity());
                if (pBeam !is null) {
                    pBeam.pev.origin = m_pOwner.pev.origin; // Update beam's origin
                    pBeam.SetStartEntity(m_pOwner);
                    pBeam.SetEndEntity(self);
                }
            }

            if (m_hBarbedWireBeam.IsValid()) {
                CBeam@ pBarbedWireBeam = cast<CBeam@>(m_hBarbedWireBeam.GetEntity());
                if (pBarbedWireBeam !is null) {
                    pBarbedWireBeam.pev.origin = m_pOwner.pev.origin; // Update barbed wire beam's origin
                    pBarbedWireBeam.SetStartEntity(m_pOwner);
                    pBarbedWireBeam.SetEndEntity(self);
                }
            }

            if (g_Engine.time > m_flReturnTimeout) {
                CleanupAndRemoveHook();
                return;
            }

            self.pev.nextthink = g_Engine.time;
        }

        void PlayReturnSound() {
            if (m_pOwner !is null) {
                g_SoundSystem.EmitSoundDyn(m_pOwner.edict(), CHAN_ITEM, SoundReturn, 1.0, ATTN_NORM, 0, PITCH_NORM);
                g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_ITEM, SoundReturn, 1.0, ATTN_NORM, 0, PITCH_NORM);
            }
        }

        void CheckBeamCollisions() {
            if (m_pOwner is null)
                return;

            Vector vecStart = m_pOwner.pev.origin + m_pOwner.pev.view_ofs; // Start from the owner's eyes
            Vector vecEnd = self.pev.origin; // End at the hook's position

            array<CBaseEntity@> entitiesInBeam;

            // Find all players in the vicinity of the beam
            CBasePlayer@ pPlayer = null;
            for (int iPlayer = 1; iPlayer <= g_Engine.maxClients; ++iPlayer) {
                @pPlayer = g_PlayerFuncs.FindPlayerByIndex(iPlayer);

                if (pPlayer !is null && pPlayer.IsConnected() && pPlayer.IsAlive() && pPlayer.entindex() != m_pOwner.entindex()) {
                    // Check if player is close to the beam line
                    float distance = DistanceFromLine(pPlayer.pev.origin, vecStart, vecEnd);
                    if (distance <= 32.0) {
                        entitiesInBeam.insertLast(pPlayer);
                    }
                }
            }

            // Apply damage to players in the beam
            for (uint i = 0; i < entitiesInBeam.length(); i++) {
                CBasePlayer@ pHit = cast<CBasePlayer@>(entitiesInBeam[i]);
                if (pHit !is null) {
                    string cooldownKey = "" + pHit.entindex() + "_" + m_pOwner.entindex();
                    float lastDamageTime = 0.0;
                    if (BarbedWireCooldown.exists(cooldownKey)) {
                        lastDamageTime = float(BarbedWireCooldown[cooldownKey]);
                    }

                    if (g_Engine.time - lastDamageTime >= 0.5) { // Damage once per 0.5 second
                        ApplyBarbedWireDamage(pHit, m_pOwner);
                        BarbedWireCooldown[cooldownKey] = g_Engine.time;
                    }
                }
            }
        }

        float DistanceFromLine(Vector point, Vector lineStart, Vector lineEnd) {
            Vector line = lineEnd - lineStart;
            Vector direction = line.Normalize();
            Vector v = point - lineStart;
            float d = DotProduct(v, direction);
            if (d < 0.0)
                return (point - lineStart).Length();
            else if (d > line.Length())
                return (point - lineEnd).Length();
            else
                return ((lineStart + direction * d) - point).Length();
        }

        void ApplyBarbedWireDamage(CBaseEntity@ pTarget, CBasePlayer@ pOwner) {
            if (pTarget is null || pOwner is null)
                return;

            CustomKeyvalues@ pOwnerCustom = pOwner.GetCustomKeyvalues();

            int barbedWireUpgrade = pOwnerCustom.GetKeyvalue("$i_barbedwire").GetInteger();

            if (barbedWireUpgrade == 0)
                return; // The owner doesn't have the barbed wire upgrade

            // Retrieve the stored random noise value for damage calculation
            int randomNoise = pOwnerCustom.GetKeyvalue("$i_randomNoise").GetInteger();
            float totalDamage = float(randomNoise); // Use the random noise value as the total damage

            // Apply damage to the target
            pTarget.TakeDamage(pOwner.pev, pOwner.pev, totalDamage, DMG_GENERIC);

            // Add blood effect
            CreateBloodEffect(pTarget);
        }

        void HookTouch(CBaseEntity@ pOther) {
            // Check if we hit the sky texture
            if (g_EngineFuncs.PointContents(self.pev.origin) == CONTENTS_SKY) {
                // Start returning the hook
                m_bReturning = true;

                // Play the return sound once if not already played
                if (!m_bReturnSoundPlayed) {
                    PlayReturnSound();
                    m_bReturnSoundPlayed = true;
                }

                g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_STATIC, "weapons/xbow_hit1.wav", 1, ATTN_NORM * 0.6, 0, PITCH_NORM);
                for (int i = 0; i < 7; i++) {
                    g_Utility.Sparks(self.pev.origin);
                }
                return;
            }

            if (m_bReturning || pOther.entindex() == m_pOwner.entindex())
                return;

            float travelDistance = (self.pev.origin - self.pev.vuser1).Length();
            float displayTravelDistance = Math.Ceil(travelDistance); // Ceil the travel distance for display
            CustomKeyvalues@ pCustom = m_pOwner.GetCustomKeyvalues();

            // Retrieve upgrade values
            int extraDamage = pCustom.GetKeyvalue("$i_extradmg").GetInteger();
            int pullDmgItem = pCustom.GetKeyvalue("$i_pulldmgitem").GetInteger();
            int lifeStealHook = pCustom.GetKeyvalue("$i_lifestealhookitem").GetInteger();
            int techiesScope = pCustom.GetKeyvalue("$i_techiesscope").GetInteger();
            int techiesScopeEnabled = pCustom.GetKeyvalue("$i_techiesScopeEnabled").GetInteger();
            int coinHook = pCustom.GetKeyvalue("$i_coinhook").GetInteger();
            int willToWin = pCustom.GetKeyvalue("$i_willtowin").GetInteger();
            int explosiveHook = pCustom.GetKeyvalue("$i_explosivehook").GetInteger();
            int healHook = pCustom.GetKeyvalue("$i_healhook").GetInteger();
            int touchOfUndeath = pCustom.GetKeyvalue("$i_touchofundeath").GetInteger();

            // Define maximum hook distance
            float maxHookDistance = 2100.0;

            int distanceDamage = 0;
            int maxHpDamage = 0;
            int totalDamage = 0;
            bool hookSuccess = false;

            if (m_bIsExplosive) {
                g_EntityFuncs.CreateExplosion(self.pev.origin, self.pev.angles, m_pOwner.edict(), 165, true);
                m_bIsExplosive = false; // Prevent multiple explosions
            }

            if (pOther.IsBreakable()) {
                // Handle breakable objects
                totalDamage = 50 + extraDamage;
                pOther.TakeDamage(self.pev, m_pOwner.pev, totalDamage, DMG_NEVERGIB);
                hookSuccess = true;
                m_bReturning = true;

                // Emit sound for hit
                g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_STATIC, "weapons/xbow_hit1.wav", 1, ATTN_NORM * 0.6, 0, PITCH_NORM);

                // Generate sparks
                for (int i = 0; i < 7; i++) {
                    g_Utility.Sparks(self.pev.origin);
                }

            } else if (pOther.IsPlayer() || pOther.IsMonster()) {
                // Handle players or NPCs
                CustomKeyvalues@ pTargetCustom = pOther.GetCustomKeyvalues();
                int agility = pTargetCustom.GetKeyvalue("$i_agility").GetInteger(); // Retrieve agility value of the target

                // Calculate chance to negate hook damage based on agility of the target
                int agilityNegationChance = Math.min(agility * 5, 40); // Cap at 40%
                bool damageNegated = Math.RandomLong(0, 100) < agilityNegationChance;

                // Cap distance damage
                if (pullDmgItem == 1) {
                    distanceDamage = int(Math.Ceil(Math.min((travelDistance / maxHookDistance) * 60.0, 60.0))); // Capped at 60
                    maxHpDamage = int(pOther.pev.max_health * 0.1); // Add 10% of max HP only if pullDmgItem is active
                }

                totalDamage = 50 + extraDamage + distanceDamage + maxHpDamage;

                // Will to Win bonus damage adjustment
                if (m_pOwner.pev.health < (m_pOwner.pev.max_health * 0.5) && willToWin > 0) {
                    int willToWinBonus = 5 + (willToWin * 1);
                    totalDamage += totalDamage * willToWinBonus / 100;
                }

                if (touchOfUndeath == 1) {
                    ApplyTouchOfUndeathDebuff(pOther, m_pOwner);
                }

                if (damageNegated) {
                    int damageReductionPercentage = 30 + (agilityNegationChance / 5) * 6.25; // 30% initial, 6.25% per point, up to 80%
                    totalDamage *= (1.0 - damageReductionPercentage / 100.0);

                    // Make the player glow to indicate damage reduction
                    pOther.pev.renderfx = kRenderFxGlowShell;
                    pOther.pev.rendercolor = Vector(255, 255, 0); // Yellow color
                    pOther.pev.renderamt = 25; // Set brightness

                    // Schedule removal of glow effect
                    g_Scheduler.SetTimeout(@this, "RemoveGlow", 2.0, EHandle(pOther));
                }

                // Emit sound for hit
                g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_WEAPON, SoundHit, 1, ATTN_NORM * 0.5, 0, PITCH_NORM);

                pOther.TakeDamage(self.pev, m_pOwner.pev, totalDamage, DMG_NEVERGIB);
                m_hTarget = pOther;
                self.pev.solid = SOLID_NOT;
                SpawnBlood(pOther);

                // Set the hooked flag for the player
                if (pOther.IsPlayer()) {
                    CBasePlayer@ pPlayer = cast<CBasePlayer@>(pOther);
                    if (pPlayer !is null) {
                        PlayerIsHooked[pPlayer.entindex()] = true; // Mark player as hooked
                    }
                }

                if (pOther.IsPlayer() && pOther.pev.team != m_pOwner.pev.team) {
                    // Update score and gold
                    m_pOwner.pev.frags += 1;
                    int currentGold = pCustom.GetKeyvalue("$i_gold").GetInteger();
                    int extraGold = 5 + coinHook; // Extra gold based on coinHook upgrade
                    pCustom.SetKeyvalue("$i_gold", currentGold + extraGold);
                    currentGold += extraGold; // Update currentGold with extraGold

                    // Display total gold message
                    g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Total Gold: " + currentGold + "\n");
                }

                if (lifeStealHook == 1 && !damageNegated) {
                    int lifestealAmount = int(Math.Ceil(totalDamage * 0.2));
                    m_pOwner.pev.health = Math.min(m_pOwner.pev.max_health, m_pOwner.pev.health + lifestealAmount);
                }

                if (healHook == 1 && pOther.IsPlayer() && pOther.pev.team == m_pOwner.pev.team) {
                    int maxDamage = 50 + extraDamage; // Base damage + extra damage upgrades
                    int healAmount = int(maxDamage * 0.5); // 50% of max damage
                    pOther.pev.health = Math.min(pOther.pev.max_health, pOther.pev.health + healAmount);
                }

                hookSuccess = true;

                if (m_bIsGrappler) {
                    // Secondary attack: Pull the player to the target entity
                    PullPlayerToTarget(self.pev.origin);
                } else {
                    // Primary attack: Pull the entity towards the player
                    PullEntityToOwner(pOther);
                }

                HookCooldown[pOther.entindex()] = true;
            } else {
                // Handle BSP surfaces and objects
                if (m_bIsGrappler) {
                    // Secondary attack: Pull the player to the collision point
                    PullPlayerToCollisionPoint(self.pev.origin);

                    hookSuccess = true; // Consider this a successful hook for display purposes

                    // Emit sound for hit
                    g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_STATIC, "weapons/xbow_hit1.wav", 1, ATTN_NORM * 0.6, 0, PITCH_NORM);

                    // Generate sparks
                    for (int i = 0; i < 7; i++) {
                        g_Utility.Sparks(self.pev.origin);
                    }
                    
                    self.pev.velocity = g_vecZero;
                    self.pev.solid = SOLID_NOT;
                    m_bReturning = false;
                    } else {
                    // Primary attack: Start returning the hook
                    m_bReturning = true;

                    if (!m_bReturnSoundPlayed) {
                        PlayReturnSound();
                        m_bReturnSoundPlayed = true;
                    }

                    // Emit sound and effects for return
                    for (int i = 0; i < 7; i++) {
                        g_Utility.Sparks(self.pev.origin);
                    }
                    g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_STATIC, "weapons/xbow_hit1.wav", 1, ATTN_NORM * 0.6, 0, PITCH_NORM);
                        }
                    }

            // Display hook statistics if Techies Scope is enabled
            if (techiesScope == 1 && techiesScopeEnabled == 1) {
            float hookSpeed = self.pev.speed;
            if (hookSuccess) {
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hook Speed: " + hookSpeed + " units/sec\n");
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hook Travel Distance: " + displayTravelDistance + " units\n");
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Maximum Damage Dealt: " + totalDamage + "\n");

                if (pullDmgItem == 1) {
                    g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Base Dmg: " + (50 + extraDamage) + ", Distance Dmg: " + distanceDamage + ", Max HP Dmg: " + maxHpDamage + ", Total: " + totalDamage + "\n");
                }
                if (pOther.IsPlayer()) {
                    int remainingHealth = int(pOther.pev.health);
                    g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hooked Player's Remaining Health: " + remainingHealth + "\n");
                }
                if (healHook == 1 && pOther.pev.team == m_pOwner.pev.team) {
                    int maxDamage = 50 + extraDamage; // Base damage + extra damage upgrades
                    int healAmount = int(maxDamage * 0.5); // 50% of max damage
                    g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Healed " + healAmount + " health to " + pOther.pev.netname + ".\n");
                }
            } else if (travelDistance >= maxHookDistance) {
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hook Speed: " + hookSpeed + " units/sec\n");
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hook Travel Distance: " + displayTravelDistance + " units\n");
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Maximum Damage Dealt: 0\n");
            } else {
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hook Speed: " + hookSpeed + " units/sec\n");
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Hook Travel Distance: " + displayTravelDistance + " units\n");
                g_PlayerFuncs.ClientPrint(m_pOwner, HUD_PRINTTALK, "Maximum Damage Dealt: 0\n");
                }
            }
        }

        void ApplyTouchOfUndeathDebuff(CBaseEntity@ pTarget, CBasePlayer@ pOwner) {
            if (pTarget is null || !pTarget.IsPlayer())
                return;

            CBasePlayer@ pPlayer = cast<CBasePlayer@>(pTarget);
            if (pPlayer is null || pPlayer.pev.team == pOwner.pev.team)
                return; // Do not apply to ally players

            string cooldownKey = "" + pPlayer.entindex() + "_" + pOwner.entindex();
            if (TouchOfUndeathCooldown.exists(cooldownKey) && float(TouchOfUndeathCooldown[cooldownKey]) > g_Engine.time)
                return; // Cooldown is active

            // Store original max speed
            CustomKeyvalues@ pPlayerCustom = pPlayer.GetCustomKeyvalues();
            float originalSpeed = pPlayer.GetMaxSpeed();
            pPlayerCustom.SetKeyvalue("originalSpeed", originalSpeed);
            
            // Store the original damage amplifier
            pPlayerCustom.SetKeyvalue("originalDamageAmplifier", pPlayer.m_flEffectDamage);

            // Apply debuff: Reduce movement speed by 40%
            float newSpeed = originalSpeed * 0.6;
            pPlayer.SetMaxSpeed(newSpeed);

            // Apply damage reduction
            pPlayer.m_flEffectDamage *= 0.55; // Reduce damage output by 45%

            // Apply gray glow effect
            pPlayer.pev.renderfx = kRenderFxGlowShell;
            pPlayer.pev.rendercolor = Vector(128, 128, 128); // Grayish color
            pPlayer.pev.rendermode = kRenderNormal;
            pPlayer.pev.renderamt = 25; // Set brightness

            // Notify the player about the debuff
            g_PlayerFuncs.ClientPrint(pPlayer, HUD_PRINTCENTER, "Afflicted by Touch of Undeath!\n");

            // Schedule the debuff removal
            g_Scheduler.SetTimeout(@this, "RemoveTouchOfUndeathDebuff", 5.0, EHandle(pPlayer));

            // Add a cooldown to prevent immediate reapplication
            TouchOfUndeathCooldown[cooldownKey] = g_Engine.time + 5.0;
        }

        void RemoveTouchOfUndeathDebuff(EHandle hPlayer) {
            if (!hPlayer.IsValid())
                return;

            CBasePlayer@ pPlayer = cast<CBasePlayer@>(hPlayer.GetEntity());
            if (pPlayer is null)
                return;

            CustomKeyvalues@ pPlayerCustom = pPlayer.GetCustomKeyvalues();

            // Restore original max speed
            float originalSpeed = pPlayerCustom.GetKeyvalue("originalSpeed").GetFloat();
            pPlayer.SetMaxSpeed(originalSpeed);
            
            // Restore original damage amplifier
            pPlayer.m_flEffectDamage = pPlayerCustom.GetKeyvalue("originalDamageAmplifier").GetFloat();

            // Remove gray glow effect
            pPlayer.pev.renderfx = kRenderFxNone;
            pPlayer.pev.rendercolor = Vector(0, 0, 0);
            pPlayer.pev.renderamt = 0;
            pPlayer.pev.rendermode = kRenderNormal;
        }

        void RemoveGlow(EHandle hPlayer) {
            if (!hPlayer.IsValid())
                return;

            CBaseEntity@ pPlayer = hPlayer.GetEntity();
            pPlayer.pev.renderfx = kRenderFxNone;
            pPlayer.pev.rendercolor = Vector(0, 0, 0);
            pPlayer.pev.renderamt = 0;
        }

        void PullEntityToOwner(CBaseEntity@ pTarget) {
            if (m_pOwner is null || pTarget is null)
                return;

            g_Scheduler.SetTimeout(@this, "ContinuePulling", 0.0, EHandle(pTarget));
            SpawnBlood(pTarget);
        }

        void ContinuePulling(EHandle hTarget) {
            if (!hTarget.IsValid() || m_pOwner is null)
                return;

            CBaseEntity@ pTarget = hTarget.GetEntity();
            float distance = (m_pOwner.pev.origin - pTarget.pev.origin).Length();

            if (distance <= 64.0) {
                pTarget.pev.velocity = g_vecZero;
                RemoveBeam();
                g_Scheduler.SetTimeout(@this, "CleanupAndRemoveHook", 0.0);
                HookCooldown.delete(pTarget.entindex());
                return;
            }

            CustomKeyvalues@ pCustom = m_pOwner.GetCustomKeyvalues();
            int pullSpeedUpgrade = pCustom.GetKeyvalue("$i_pullspeedupgrade").GetInteger();
            int pullSpeed = 1800 + pullSpeedUpgrade * 50; // Increase pulling speed by 50 for each upgrade

            Vector vecDir = (m_pOwner.pev.origin - pTarget.pev.origin).Normalize();
            pTarget.pev.velocity = vecDir * pullSpeed;
            pTarget.pev.velocity.z += 60;

            g_Scheduler.SetTimeout(@this, "ContinuePulling", 0.02, hTarget);
            SpawnBlood(pTarget);
        }

        void PullPlayerToTarget(Vector collisionPoint) {
            if (m_pOwner is null)
                return;

            g_Scheduler.SetTimeout(@this, "ContinuePullingPlayerToTarget", 0.0, collisionPoint);
        }

        void PullPlayerToCollisionPoint(Vector collisionPoint) {
            if (m_pOwner is null)
                return;

            g_Scheduler.SetTimeout(@this, "ContinuePullingPlayerToCollisionPoint", 0.0, collisionPoint);
        }

        void ContinuePullingPlayerToCollisionPoint(Vector collisionPoint) {
            if (m_pOwner is null)
                return;

            float distance = (m_pOwner.pev.origin - collisionPoint).Length();

            if (distance <= 64.0) {
                m_pOwner.pev.velocity = g_vecZero;
                RemoveBeam();
                g_Scheduler.SetTimeout(@this, "CleanupAndRemoveHook", 0.0);
                return;
            }

            CustomKeyvalues@ pCustom = m_pOwner.GetCustomKeyvalues();
            int pullSpeedUpgrade = pCustom.GetKeyvalue("$i_pullspeedupgrade").GetInteger();
            int pullSpeed = 1800 + pullSpeedUpgrade * 50; // Increase pulling speed by 50 for each upgrade

            Vector vecDir = (collisionPoint - m_pOwner.pev.origin).Normalize();
            m_pOwner.pev.velocity = vecDir * pullSpeed; // Pulling speed
            m_pOwner.pev.velocity.z += 60; // Add slight upward velocity in z-axis

            g_Scheduler.SetTimeout(@this, "ContinuePullingPlayerToCollisionPoint", 0.02, collisionPoint);
        }

        void ContinuePullingPlayerToTarget(Vector collisionPoint) {
            if (m_pOwner is null)
                return;

            float distance = (m_pOwner.pev.origin - collisionPoint).Length();

            if (distance <= 24.0) {
                m_pOwner.pev.velocity = g_vecZero;
                RemoveBeam();
                g_Scheduler.SetTimeout(@this, "CleanupAndRemoveHook", 0.0);
                return;
            }

            CustomKeyvalues@ pCustom = m_pOwner.GetCustomKeyvalues();
            int pullSpeedUpgrade = pCustom.GetKeyvalue("$i_pullspeedupgrade").GetInteger();
            int pullSpeed = 1800 + pullSpeedUpgrade * 50; // Increase pulling speed by 50 for each upgrade

            Vector vecDir = (collisionPoint - m_pOwner.pev.origin).Normalize();
            m_pOwner.pev.velocity = vecDir * pullSpeed; // Pulling speed
            m_pOwner.pev.velocity.z += 60; // Add slight upward velocity in z-axis

            g_Scheduler.SetTimeout(@this, "ContinuePullingPlayerToTarget", 0.02, collisionPoint);
        }

        void SpawnBlood(CBaseEntity@ pTarget) {
            if (pTarget is null)
                return;

            Vector bloodOrigin = pTarget.pev.origin;
            Vector bloodDirection = g_Engine.v_forward;
            int bloodColor = BLOOD_COLOR_RED;
            int bloodAmount = Math.RandomLong(60, 100);
            g_Utility.BloodDrips(bloodOrigin, bloodDirection, bloodColor, bloodAmount);
        }

        void CreateBloodEffect(CBaseEntity@ pTarget) {
            if (pTarget is null)
                return;

            Vector bloodOrigin = pTarget.pev.origin;
            int bloodColor = pTarget.BloodColor();

            // Get the number of curl upgrades
            CustomKeyvalues@ pOwnerCustom = m_pOwner.GetCustomKeyvalues();
            int hookCurlUpgrades = pOwnerCustom.GetKeyvalue("$i_hookcurl").GetInteger();

            // Calculate the blood amount
            int bloodAmount = 60 + hookCurlUpgrades * 5;

            // Create the blood effect
            g_Utility.BloodDrips(bloodOrigin, g_vecZero, bloodColor, bloodAmount);
        }

        void CleanupAndRemoveHook() {
            g_SoundSystem.EmitSoundDyn(self.edict(), CHAN_BODY, SoundReturn, 1, ATTN_NORM, 0, PITCH_NORM);
            RemoveBeam();

            if (m_hTarget.IsValid()) {
                HookCooldown.delete(m_hTarget.GetEntity().entindex());
                PlayerIsHooked[m_hTarget.GetEntity().entindex()] = false; // Mark target player as not hooked
            }

            // Unset the hook-in-use flag for the player
            if (m_pOwner !is null) {
                HookWeapon::HookInUse.delete(m_pOwner.entindex());
                PlayerIsHooked[m_pOwner.entindex()] = false; // Mark player as not hooked
            }

            m_hTarget = null;
            @m_pOwner = null;
            self.pev.velocity = g_vecZero;
            self.pev.movetype = MOVETYPE_NONE;
            self.pev.solid = SOLID_BBOX;
            g_EntityFuncs.Remove(self);
        }

        void CreateBeamTrail() {
            CBeam@ pBeam = g_EntityFuncs.CreateBeam(BeamSprite, 12);
            if (pBeam !is null) {
                pBeam.SetColor(75, 75, 75);
                pBeam.SetBrightness(255);

                CustomKeyvalues@ pCustom = m_pOwner.GetCustomKeyvalues();
                int twirlUpgrade = pCustom.GetKeyvalue("$i_twirlupgrade").GetInteger();
                int barbedWireUpgrade = pCustom.GetKeyvalue("$i_barbedwire").GetInteger();

                int minNoise = 2 + twirlUpgrade * 1; // Increase min noise by 1 for each upgrade
                int maxNoise = 6 + twirlUpgrade * 1; // Increase max noise by 1 for each upgrade
                int randomNoise = Math.RandomLong(minNoise, maxNoise);
                pBeam.SetNoise(randomNoise);

                pBeam.SetScrollRate(150);
                pBeam.pev.rendermode = kRenderTransAlpha;
                pBeam.pev.renderamt = 255;
                pBeam.SetFlags(BEAM_FSINE | BEAM_FSOLID);
                pBeam.EntsInit(m_pOwner, self);
                pBeam.pev.spawnflags |= 1;
                m_hBeam = EHandle(pBeam);

                // Store the randomNoise value in custom keyvalues to use it for damage calculation
                pCustom.SetKeyvalue("$i_randomNoise", randomNoise);

                // Check for barbed wire upgrade and create an additional beam
                if (barbedWireUpgrade > 0) {
                    CreateBarbedWireBeam(twirlUpgrade);
                }
            }
        }

        void CreateBarbedWireBeam(int twirlUpgrade) {
            CBeam@ pBarbedWireBeam = g_EntityFuncs.CreateBeam(BarbedWireSprite, 5);
            if (pBarbedWireBeam !is null) {
                pBarbedWireBeam.SetColor(200, 200, 200);
                pBarbedWireBeam.SetBrightness(255);

                // Calculate noise based on twirl upgrade
                int minNoise = 2 + twirlUpgrade * 1; // Increase min noise by 1 for each upgrade
                int maxNoise = 6 + twirlUpgrade * 1; // Increase max noise by 1 for each upgrade
                int randomNoise = Math.RandomLong(minNoise, maxNoise);
                pBarbedWireBeam.SetNoise(randomNoise);

                pBarbedWireBeam.SetScrollRate(200);
                pBarbedWireBeam.pev.rendermode = kRenderTransAlpha;
                pBarbedWireBeam.pev.renderamt = 255;
                pBarbedWireBeam.SetFlags(BEAM_FSINE);
                pBarbedWireBeam.EntsInit(m_pOwner, self);
                pBarbedWireBeam.pev.spawnflags |= 1;
                m_hBarbedWireBeam = EHandle(pBarbedWireBeam);
            }
        }

        void RemoveBeam() {
            if (m_hBeam.IsValid()) {
                CBeam@ pBeam = cast<CBeam@>(m_hBeam.GetEntity());
                if (pBeam !is null) {
                    pBeam.pev.effects |= EF_NODRAW; // Hide beam immediately
                    g_EntityFuncs.Remove(pBeam);
                }
                m_hBeam = null;
            }

            if (m_hBarbedWireBeam.IsValid()) {
                CBeam@ pBarbedWireBeam = cast<CBeam@>(m_hBarbedWireBeam.GetEntity());
                if (pBarbedWireBeam !is null) {
                    pBarbedWireBeam.pev.effects |= EF_NODRAW;
                    g_EntityFuncs.Remove(pBarbedWireBeam);
                }
                m_hBarbedWireBeam = null;
            }
        }
    }
    
    void CheckAndUpdateGold(CBasePlayer@ pPlayer) {
        CustomKeyvalues@ pCustom = pPlayer.GetCustomKeyvalues();
        int currentGold = pCustom.GetKeyvalue("$i_gold").GetInteger();

        int playerIndex = pPlayer.entindex();
        if (!PlayerGoldValues.exists(playerIndex)) {
            // Initialize with the current gold value
            PlayerGoldValues[playerIndex] = currentGold;
        }

        int previousGold = int(PlayerGoldValues[playerIndex]);

        if (currentGold < previousGold) {
            // Gold value has decreased, notify player
            PlayerGoldValues[playerIndex] = currentGold;
            g_PlayerFuncs.ClientPrint(pPlayer, HUD_PRINTTALK, "You have: " + currentGold + " gold." +"\n");
        } else {
            // Update the gold value in the dictionary
            PlayerGoldValues[playerIndex] = currentGold;
        }
    }

    void RegisterHookWeapon() {
        g_CustomEntityFuncs.RegisterCustomEntity("HookWeapon::weapon_hook", WeaponName);
        g_ItemRegistry.RegisterWeapon(WeaponName, SpriteDirectory);
        g_CustomEntityFuncs.RegisterCustomEntity("HookWeapon::hook_entity", "hook_entity");
        
        g_Hooks.RegisterHook(Hooks::Player::ClientSay, @ClientSay);
        g_Hooks.RegisterHook(Hooks::Player::PlayerPostThink, @PlayerPostThink);
    }

    HookReturnCode PlayerPostThink(CBasePlayer@ pPlayer) {
        CheckAndUpdateGold(pPlayer);
        return HOOK_CONTINUE;
    }
    
    HookReturnCode ClientSay(SayParameters@ pParams) {
        CBasePlayer@ pPlayer = pParams.GetPlayer();
        const CCommand@ pArgs = pParams.GetArguments();

        if (pArgs.ArgC() > 0) {
            string command = pArgs.Arg(0).ToLowercase();
            CustomKeyvalues@ pCustom = pPlayer.GetCustomKeyvalues();
            int techiesScope = pCustom.GetKeyvalue("$i_techiesscope").GetInteger();

            if (techiesScope == 1) {
                if (command == "/on") {
                    pCustom.SetKeyvalue("$i_techiesScopeEnabled", 1);
                    g_PlayerFuncs.SayText(pPlayer, "Techies Scopes enabled.\n");
                    pParams.ShouldHide = true;
                } else if (command == "/off") {
                    pCustom.SetKeyvalue("$i_techiesScopeEnabled", 0);
                    g_PlayerFuncs.SayText(pPlayer, "Techies Scopes disabled.\n");
                    pParams.ShouldHide = true;
                }
            }
        }
        return HOOK_CONTINUE;
    }
}
