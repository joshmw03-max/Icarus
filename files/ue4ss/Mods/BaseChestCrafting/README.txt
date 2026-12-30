BASE CHEST CRAFTING 1.2.0
Benches, hand crafting and repairs in Icarus use the materials stored in the chests around them.
Tested with Icarus 3.1.2.161811 and UE4SS 4.0.0.

INSTALL
1. In Steam, right-click ICARUS > Manage > Browse local files, then open Icarus\Binaries\Win64.
2. Download UE4SS_v4.0.0.zip from https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0 and extract it there.
   You should now have dwmapi.dll and a "ue4ss" folder next to Icarus-Win64-Shipping.exe.
3. Extract this mod in the same folder. It adds ue4ss\Mods\BaseChestCrafting.

USE
Open a bench, or your own crafting screen, and craft as usual. There is no key to press.
The backpack is used first, then the chests, starting with the closest one.
Repairs work the same way: repair the item as usual, with the material in a chest near you. Everything else the game
asks for, such as a bench or electricity, is still needed.
Open settings.txt in the mod folder to change the range (50 meters), leave fridges out or turn repairs off.

MULTIPLAYER
Install UE4SS and the mod on the server (or on the PC of who hosts) and on the PC of each player who wants to use it.
On a dedicated server the folder is Icarus\Binaries\Win64, next to IcarusServer-Win64-Shipping.exe. Restart the server.
Everybody follows the settings.txt of the server. Players without the mod keep playing normally, without the chests.
On a server without the mod, chests are not used. Right after joining it can take about 10 seconds to start working.
The game only sends to each player the chests up to about 150 meters away, so there is no use in a longer range.
To repair with the chests, the server also needs version 1.2.0 or newer.
Crafting was tested on a dedicated server with one player. Repairs there were only tested in a simulation. Orders of two players at the same time were only tested in a simulation.

UNINSTALL
Close the game and delete ue4ss\Mods\BaseChestCrafting. Nothing is stored in your save.

GOOD TO KNOW
- Do not use it together with another mod that crafts from chests: the same chest could be counted twice.
- If a chest has a stack above the normal limit, large orders skip that chest so no items are lost. Split the stack to use it.
- After a game update, if the mod no longer fits, it turns itself off and says so in ue4ss\UE4SS.log.
- The mod does not change any file of the game and does not connect to the internet.

THANKS
Two open source mods were studied while making this one: NearbyCrafting by Dogeio (MIT) and
Icarus Vanilla+ Bench Fetch by javidigani (Apache 2.0). The code here was written separately.
