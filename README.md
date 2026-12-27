# Autograph Aviation

Rent or buy a private jet in GTA VI Port Project story mode. Manage bookings, hangar storage and flight logs from the terminal desk or your in-game phone.

**[Download v1.1 for Windows](https://github.com/xaviercurry208-create/Autograph-Aviation/releases/download/v1.1/Autograph-Aviation-1.1.zip)** · [Full guide and troubleshooting](README%20FIRST.txt)

## Requirements

- Windows x64 and a working VODKA installation. Tested on game build 1.0.2.1.
- [VISE](https://github.com/letilav0/VISE) with Luau, UI Kit, world navigation, prompts and door helpers. Tested with VISE 1.1.
- [Phone Kit](https://github.com/dazacode/phone-kit) for the optional phone app. The desk works on its own.

## Install and fly

1. Return any rental, store your jet, save and close the game.
2. Extract the entire ZIP outside the game folder. Run `Install.cmd` if VODKA is in `%USERPROFILE%\Downloads\vodka-win64`. Otherwise, drag the folder containing `vise_core.dll` onto `Install.cmd`.
3. Start story mode. Press **F10** or **LB / L1 + D-pad Left** to find the counter. Approach on foot with weapons put away. You can also open **Autograph** on the phone.

| Jet | Flat rental | Purchase with storage |
| --- | ---: | ---: |
| Shamal | $12,500 | $1,250,000 |
| Nimbus | $25,000 | $1,950,000 |

Reserve at the terminal and take the pilot seat within three minutes to pay. Choose 15, 30, 60 or 120 minutes, or leave the flight open-ended. Guest counts appear on the booking and in the log only.

![Autograph phone app showing aircraft selection, rental options, confirmation, boarding, flight history and purchase](docs/Autograph.png)

## Uninstall

Close the game and run `Uninstall.cmd` from the extracted folder. For a custom installation, drag the same VODKA folder onto it. The uninstaller keeps your saves and restores a recognized earlier version if setup backed it up.

## Source

[Flight service](scripts/autograph.luau) · [Phone app](scripts/phone_kit/apps/autograph) · [Installer and uninstaller](Setup.ps1)

The installer checks the exact release files. If you edit the source, follow the manual installation instructions in the [guide](README%20FIRST.txt).
