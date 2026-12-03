# BeastCare

BeastCare is a Hunter pet-care addon for **WoW Forever**. Version 1.0 focuses on WoW Forever and does not support Classic Era or TBC Anniversary.

## Features

- **Pet status** (`/bc status`): name, family, level, health, experience, training points, happiness, accepted food types and loyalty.
- **Pet ability guide** (`/bc abilities`): shows tame-learned abilities for your active pet, including ranks, pet-level requirements and known tame sources. 
- **Feeding reminders** for Content and Unhappy pets, with an optional sound and a configurable repeat interval.
- **Loyalty change notifications** when the pet's loyalty title changes.
- **Feed Pet Effect and Mend Pet timers** with draggable windows. The Mend Pet timer can be switched off in the options.
- **Pet inspection** (`/bc inspect`) for the selected player's pet, when the inspection module is installed and available.
- **Options panel**, command menu and minimap button for quick access.
- Settings and timer-window positions are saved.

## Commands

| Command | Description |
|---|---|
| `/bc` or `/beastcare` | Show the addon version and basic help. |
| `/bc help` | List available commands. |
| `/bc status` | Show active pet status. |
| `/bc abilities` | Open the pet ability guide. Open Beast Training first. |
| `/bc inspect` | Inspect the selected player's pet, if the inspection module is available. |
| `/bc settings` | Show current settings. |
| `/bc options` | Open BeastCare options. |
| `/bc menu` | Toggle the command menu. |
| `/bc interval 20` | Set the warning interval in seconds (5–60). |
| `/bc warnings on` or `/bc warnings off` | Enable or disable feeding warnings. |
| `/bc sound on` or `/bc sound off` | Enable or disable warning sounds. |
| `/bc feedwindow reset` | Reset the Feed Pet Effect timer position. |
| `/bc mendwindow reset` | Reset the Mend Pet timer position. |

## Installation

1. Download and extract the BeastCare release.
2. Copy the complete `BeastCare` addon folder into your WoW Forever AddOns directory:

   ```text
   World of Warcraft\_classic_era_\Interface\AddOns\BeastCare\
   ```

   Use the AddOns folder for your WoW Forever client if its directory name differs.
3. Ensure all files included in the release remain together in the `BeastCare` folder.
4. Start the game and enable **BeastCare** in the AddOns list at the character-selection screen.

## Supported game version

- **WoW Forever**
- Interface version: `16001`

BeastCare 1.0 is intended for WoW Forever only. It is not intended for Classic Era or TBC Anniversary.

## Version history

### 1.0.0

- WoW Forever-only release.
- Includes pet status, feeding warnings, pet ability guide, loyalty notifications and pet buff timers.
- Provides a command menu, minimap button and options panel.


### 1.1.0
- Fixed minimap button positioning. Its position stays around the minimap edge and is saved when you drag it.
- Updated the Pet Ability Guide layout:
- Shows the Hunter’s next rank first, with tame-source suggestions where available.
- Shows ranks the pet is too low level to learn, followed by lower ranks the Hunter can still learn.
- Uses more visible section headings and no longer lists ranks already trained on the pet.
- Moved the Pet Ability Guide into its own `BeastCare_guide.lua` file.


### 1.1.1
- Fixed the menu constantly popping up

## Author

Created by **ThuraNL (PalletjeNL)**.
