# City in Pieces

A first-person Godot playtest about rebuilding a ward, one repair at a time. Version 0.2 expands the route to nine jobs across three districts.

## Play on Windows

Extract the entire Windows x64 ZIP, then open `City in Pieces.exe`. Keep `City in Pieces.pck` beside the executable.

| Control | Action |
| --- | --- |
| WASD or arrow keys | Move |
| Mouse | Look |
| Left mouse or Space | Hold to pull scattered pieces into place |
| E | Open the shop at a Tool Station |
| Q | Activate Overdrive after clearing Starter Row |
| Tab | Open or close the Work Log and map |
| Shift | Sprint |
| Esc | Pause or close a menu |
| F11 | Toggle fullscreen |

Start with a bench, planter, and bike rack in Starter Row. Their payouts cover an early upgrade. The market adds a café, cart, and fountain. At Canal Walk, restore the notice board and footbridge before crossing to the clock tower. The café and tower each have three paid assembly stages.

Tool Stations sell the Boosted Coil for faster pulls, the Long Lens for another four metres of reach, and the Dual Fork for two pieces per wave. Overdrive adds an extra piece per wave and faster pulls for six seconds, then recharges. Salvage Caches double the next six piece payouts after pickup. The Work Log shows available jobs, restored jobs, Tool Stations, and revealed caches.

## Design references

- Reinvest the earnings from a small first task into a tool upgrade. [Moon Sweepers on Steam](https://store.steampowered.com/app/5335510/Moon_Sweepers/)
- Keep the core first-person interaction simple and put item effects and prices together in the shop. [A Game About Digging a Hole on Steam](https://store.steampowered.com/app/3244220/A_Game_About_Digging_A_Hole/)
- Let new areas serve as tests for different upgrades. [To The Core on Steam](https://store.steampowered.com/app/1988550/To_The_Core/)

## Open the project

Import `project.godot` in Godot 4.5.1 and press F5. The project uses the GL Compatibility renderer. The matching export templates and the **Windows Desktop** preset build the executable and separate PCK. Include the Godot engine and font licenses with any distributed build.
