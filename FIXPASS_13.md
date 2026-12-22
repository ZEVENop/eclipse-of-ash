# URGENT FIX PASS — 13 defects (user phone playtest, 2026-12-21)

Stop adding new features. Fix all 13 so the game runs smoothly, plays properly, looks like real Dark Fantasy. User phone showed 15-17 FPS in intro/village (reported drops to 5 FPS).

1. Performance emergency (5 FPS -> stable 45-60 Android): Mobile/Compatibility renderer, lightweight shaders, real-time directional/omni shadows OFF in village/forest (blob shadows only), cut rain particles, distance culling ~60-80m behind fog (trees/props/NPCs/rain), fewer dynamic lights/overdraw, merge static village geometry.
2. Collisions: solid aligned static shapes on all houses/walls/fences/props/hills; player+horse never walk through walls, sink, or clip inside buildings/hills.
3. Bridges/stairs: single smooth invisible sloped Ramp CollisionShape3D, floor_max_angle + step-up smoothing; player+horse walk/gallop up/down without snagging/jumping.
4. Lighting: remove neon-red ground + magenta sky wash; deep indigo/blue-grey night, subtle moonlight, muted earthy ground, warm amber pools only near lanterns/campfires.
5. Demon Moon redesign: no flat 2D smiley sticker; moody textured crimson Blood Moon, cratered, dark-red halo, faint menacing face blended into texture.
6. Trees: replace puffy pink/purple balloon trees with dark medieval pine/oak, dark bark, textured dark-green foliage.
7. Monster placement: 50-80m clear buffer outside gates; Goblins in hidden camps/nests (tents, totems, campfire, loot crates) deeper in forests/behind hills/side trails for bounty tracking.
8. Kingdom Map rebuild: illustrated medieval parchment, terrain regions, forests/mountains/rivers, village icons, castle silhouettes, legend, player arrow, working fast-travel pins. No beige line diagram.
9. HUD cleanup: MAP button not covering Mission/Gold text; CREW as clean circular icon in top row (BAG/QUEST/CAM/PAUSE/CHILL); DRAW/SHEATHE near right actions with sword icon; shrink bottom weapon text, remove "(G)" PC hint on mobile; nameplates small/proximity.
10. Knight redesign from ground up: no stiff shiny purple/red boxy toy, stick legs, neon-blue shield. ~1.8m, 7.5-head, waist < shoulders, sturdy thighs/calves; matte weathered dark steel, edge wear; closed-visor great helm/sallet; layered pauldrons, gauntlets, tassets, belt, boots; tattered muted crimson/charcoal cape swaying; heater shield ~0.65m muted iron/wood/crimson, back-slung sheathed; weathered longsword in leather hip scabbard.
11. Camera: spring-arm/raycast collision outside walls; smooth FPP/TPP, pitch clamp, hide body/arms/cape in FPP, zero clipping.
12. Sheathing/safe villages: sheathed in safe/Chill/riding, clean FPP, auto-draw "shing!" on combat/ATK/BLK; strictly no monsters inside gates.
13. Combat/SFX/loot: HP bars decrease, damage numbers, hit flash, knockback, vignette/shake, procedural SFX, bouncy glowing loot; boss bar hide/reset on leaving arena/respawn.
