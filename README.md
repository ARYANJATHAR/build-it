# City in Pieces

Rebuild Ward 07 piece by piece in a first-person Godot restoration game. Start with street furniture and a car, then restore the Canal Walk, Harbor Yard, Garden Quarter, and Transit Works. The campaign has 19 jobs across six districts.

## Play

Extract the Windows x64 ZIP and open `City in Pieces.exe`. Keep `City in Pieces.pck` in the same folder.

| Control | Action |
| --- | --- |
| WASD or arrow keys | Move |
| Mouse | Look |
| Left mouse or Space | Tap to pick up a part, then tap again to fit it. |
| E | Shop at a Tool Station |
| Q | Use Overdrive after Starter Row |
| Tab | Open the Ward Map and district travel |
| Shift | Sprint |
| Esc | Pause or close a menu |
| F11 | Toggle fullscreen |

Restore all jobs in a district to unlock the next. Use the Ward Map to travel to Harbor Yard, Garden Quarter, and Transit Works as they open. Earn coins for repairs and buy a faster coil, a longer lens, or the Dual Fork. The Boosted Coil fits parts 30% faster, the Long Lens adds 4 m of reach, and the Dual Fork widens your aim. Overdrive briefly adds 3 m of reach and reduces fitting time. Salvage Caches double the next six piece payouts.

Aim at a highlighted fragment and tap left mouse or Space. Aim at its outline on the building and tap again to fit it. You can fit pieces from the current stage in any order. Opening a menu puts a carried fragment back on the ground.

Repairs, coins, and upgrades autosave. Continue from the title screen. Pause and choose **New game** if you want to clear the save and start over.

## Open the source

Import `project.godot` in Godot 4.5.1 and press F5. The project uses the GL Compatibility renderer. Install the matching export templates and use the **Windows Desktop** preset for a new build. Distribute the EXE and PCK together with applicable notices.

## Design references

- An early task pays for a tool upgrade. [Moon Sweepers on Steam](https://store.steampowered.com/app/5335510/Moon_Sweepers/)
- Tool effects and prices are visible together. [A Game About Digging a Hole on Steam](https://store.steampowered.com/app/3244220/A_Game_About_Digging_A_Hole/)
- New areas give each upgrade a reason to exist. [To The Core on Steam](https://store.steampowered.com/app/1988550/To_The_Core/)
