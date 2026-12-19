# Yandaxi Taxi — GTA 6 Taxi Driver Mod

**[Download for Windows](https://github.com/benzobak83/Yandaxi/releases)** · **[Try a trip in your browser](https://benzobak83.github.io/Yandaxi/)** · [Русский](README.ru.md)

Drive your own car or motorcycle as a taxi in GTA VI story mode. Open the yellow app with the checkered stripe on your in-game phone, accept a nearby fare and follow the GPS.

**По-русски:** Yandaxi Taxi добавляет работу таксистом в одиночный режим GTA VI: принимай заказы в игровом телефоне, вези пассажиров по GPS и получай оплату, чаевые и оценки.

<a href="https://benzobak83.github.io/Yandaxi/"><img src="docs/img/en/home.png" width="24%" alt="Go online"> <img src="docs/img/en/offer.png" width="24%" alt="Trip from Key Lento Mini-Mart to The Rusty Anchor"> <img src="docs/img/en/drive.png" width="24%" alt="GPS distance to drop-off"> <img src="docs/img/en/receipt.png" width="24%" alt="Five stars and $34 including a tip"></a>

**[Explore 0.4.6-beta.1](RELEASE.md#english)** · [Settings and controls](INSTALL.txt). The demo and screenshots show an earlier version.

- **Choose your fare.** Routes draw from 362 stops. Compare pickup and passenger distances and see the price including local demand.
- **Earn your stars.** Regular customers tip more often on good rides. Stop on time and complete a rush order for five stars.
- **Keep driving with the phone closed.** The mini receipt and next offer can appear together. Reopen receipts and reviews in Earnings.

## Installation

Version 0.4.6-beta.1 requires Windows x64, GTA VI 1.0.2.1, VODKA and [VISE 0.9.0 with Luau](https://github.com/letilav0/VISE/releases/tag/v0.9.0). Keep `game_tick = frame` under `[vise]` in `vise.ini`.

Yandaxi Taxi now appears on your character’s in-game phone. If the screen is unavailable, the app switches to a compact view. With the phone stowed, press **Enter / A** to accept a new offer or **Delete / X** to skip it.

1. Close the game. Download `Yandaxi-….zip` under **Assets** on the [releases page](https://github.com/benzobak83/Yandaxi/releases) and extract it to a new folder.
2. Run **Install.cmd**, choose **Русский** or **English**, then select **vodka.exe**. The installer copies Yandaxi Taxi and enables the VISE overlay. It backs up `vise.ini` before making any changes to it.
3. Start the game. In free roam, get behind the wheel and open **Yandaxi Taxi** (**Yandaxi** in earlier builds) on your phone.

<details>
<summary><b>No Install.cmd in your ZIP? Install manually</b></summary>

For older releases, close the game and open the folder containing `vodka.exe`. VISE with Luau adds `vise_core.dll`, `vise.ini` and `plugins/vise-luau.asi`. In `vise.ini`, set `enable_overlay = true` under `[vise]`. Copy the extracted `scripts` and `plugins` folders next to `vodka.exe`, merging folders. Replace only Yandaxi Taxi files. Skip `scripts/media/yandaxi/order.wav` if you use a custom alert.

</details>

## Your first fare

**Make a separate save before your first trip.** This beta pays your character in-game money.

1. Pick a car or motorcycle with a free passenger seat. Finish active missions and lose any wanted level.
2. Select **Go online**. When the alert sounds, press **Enter / A / ×** within 15 seconds to accept.
3. Follow the GPS. Stop when prompted, leave the door clear and watch for the yellow arrow above your passenger.
4. Once they’re in, the GPS switches to the destination. Stop there and let them out to get paid. Search resumes after payment. To go offline, open Yandaxi Taxi and press **Enter / A / ×** on the receipt or **Delete / X / □** while searching.

To switch languages, run **Install.cmd** again and complete the installation. Without a saved preference, Yandaxi Taxi uses Russian on Russian-language Windows and English otherwise. The [browser demo](https://benzobak83.github.io/Yandaxi/) follows your browser language and pauses the order timer.

## Driver’s guide

<details>
<summary><b>Keyboard and controller shortcuts</b></summary>

| Action | Keyboard | Xbox | PlayStation |
|---|---|---|---|
| Go online, accept, confirm | Enter | A | × |
| Close or go back | Backspace | B | ○ |
| Skip, go offline or take another order | Delete | X | □ |
| Open Earnings or Profile from Home | Q / E | ← / → | ← / → |
| Change class or browse receipts | Q / E | ← / → | ← / → |
| Remove the deadline before accepting | Q | ← | ← |
| Open session settings from Profile | Q + E | ↑ | ↑ |
| In Profile, toggle or play the alert | Enter / Delete | A / X | × / □ |
| Cancel an accepted order | Delete twice | X twice | □ twice |

Arrows mean the D-pad. Release the button between presses. In the cancellation dialog, press Enter, A or × to continue driving.

</details>

<details>
<summary><b>Orders, ratings and custom alerts</b></summary>

- Searches take 2–10 seconds. You still get an offer if the game can’t calculate a route. A `~` marks an estimated pickup distance. Dispatch avoids the last four routes, including reverse trips.
- Choose your class in Profile. Passenger distance, driver rating and demand affect the fare. Some vehicles qualify for Economy only. Without a measured route, Economy pays $24 and Comfort pays $32, adjusted for demand.
- On ordinary trips, new damage, sustained skids, hard turns and driving over 120 km/h for three seconds can cost stars. Tips range from $1 to $10. On-time rush trips multiply any tip by 3–10.
- Earnings shows 30 recent paid trips. Switching characters or restarting the script clears that history. Your rating uses up to 100 recent scores across all characters.
- Replace `scripts/media/yandaxi/order.wav` with a 16-bit mono PCM WAV at 44.1 kHz to change the chime.

</details>

<details>
<summary><b>Missing icon, stuck passenger or missing payment?</b></summary>

- **No icon.** Reopen the phone and check for a free app slot. Check `scripts/yandaxi.luau` and the overlay setting. In `vise.log`, search for `[Yandaxi]`. The entry `tile registered` confirms the app requested a slot. If you see `grid full`, free up a slot.
- **No route after accepting a ride.** Check whether another taxi mod is using GPS slot 3.
- **No passenger.** Stay parked within 16 m of pickup. Leave the front passenger door clear. Turn the camera if the entire area is in view. Boarding and retries share 30 seconds from the first stop.
- **Payment unconfirmed.** Check BuckMe and cash. Yandaxi Taxi skips a second attempt to avoid paying twice.

</details>

<details>
<summary><b>Update or uninstall</b></summary>

Close the game. To update, run **Install.cmd** from the new extracted ZIP. It keeps your alert sound and rating. To uninstall, delete `plugins/yandaxi-locale.asi`, `plugins/yandaxi-locale.ini`, `scripts/yandaxi.luau`, the `scripts/lib/yandaxi_*.luau` files and `scripts/media/yandaxi/`. Keep `scripts/.data/yandaxi.json` to retain your rating. Money earned stays in your save.

</details>

[Report a bug](https://github.com/benzobak83/Yandaxi/issues/new/choose) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

Thanks to [Armaku](https://github.com/armaku-mods/OberDriver) for Ober Driver and [letilav0](https://github.com/letilav0/VISE) for VISE. Yandaxi Taxi’s code and original assets use the [MIT License](LICENSE). See [third-party notices](THIRD_PARTY_NOTICES.md).

Yandaxi Taxi is an independent, unofficial mod with no affiliation with Rockstar Games, Take-Two Interactive or Yandex.
