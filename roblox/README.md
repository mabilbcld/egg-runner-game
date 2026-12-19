# Egg Runner — Roblox Project

Ready-to-run Roblox Studio / Rojo project for **Egg Runner**, featuring:
- **7 Colored 3D Egg Pedestals** (Common White, Uncommon Green, Rare Blue, Epic Purple, Legendary Yellow, Mythic Red, Secret Obsidian) with `ProximityPrompt` inspection modals showing all 6 animals, speeds, drop chances, cost, and an **Open Egg** button.
- **42 Speed-Ordered Companion Animals** (slowest = highest drop %, fastest = lowest drop %), up to **9 equipped** running in 3D formation beside your character, with **Delete** and **Equip Best for Race** buttons.
- **10-Rarity 3D Trail Effect Shop** (Common White → Secret Zebra → Divine Red & Black → Eternal Rainbow → Elemental Galaxy) attaching real Roblox `Trail` instances to your character and boosting rarer egg drop chances.
- **7 Boss Running Competitions** (Easy through Impossible) on a 3D race track with `DataStoreService` persistence and `leaderstats`.

---

## Option A: Run & Build with Rojo (Recommended)

1. Install [Rojo](https://rojo.space/) and the Rojo plugin in Roblox Studio.
2. From this folder (`roblox-egg-runner/`), either:
   - **Live sync into Roblox Studio:**
     ```bash
     rojo serve
     ```
     Then click **Connect** in the Rojo plugin inside Roblox Studio.
   - **Build a `.rbxlx` place file directly:**
     ```bash
     rojo build -o EggRunner.rbxlx
     ```
     Then double-click `EggRunner.rbxlx` to open it in Roblox Studio.
3. Press **Play (F5)** in Roblox Studio to test!

---

## Option B: Copy-Paste Directly into Roblox Studio (No Rojo Needed)

1. Open Roblox Studio and create a new **Baseplate** place.
2. In **Explorer**, create these 3 scripts:
   - Under `ReplicatedStorage`, create a `Folder` named `EggRunnerShared`, and inside it a `ModuleScript` named `GameConfig` → paste `src/ReplicatedStorage/GameConfig.luau`.
   - Under `ServerScriptService`, create a `Script` named `GameServer` → paste `src/ServerScriptService/GameServer.server.luau`.
   - Under `StarterPlayer` → `StarterPlayerScripts`, create a `LocalScript` named `GameClient` → paste `src/StarterPlayer/StarterPlayerScripts/GameClient.client.luau`.
3. Press **Play (F5)** to test!

---

## Hosting & Publishing on Roblox

1. In Roblox Studio, go to **File → Publish to Roblox...** and create a new Experience.
2. Open **Game Settings → Security** and enable **Enable Studio Access to API Services** so `DataStoreService` saves player progress during Studio testing.
3. Set your Experience to **Public** in **Creator Hub** when ready to share and host for players!
