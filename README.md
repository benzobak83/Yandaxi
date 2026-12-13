# Yandaxi — Taxi Driver Mod for GTA VI

Drive a taxi in single-player GTA VI on PC. Open Yandaxi on the in-game phone, accept an order, and follow the GPS. Pick up your passenger and drop them off to get paid, earn a rating, and possibly receive a tip.

**По-русски:** Yandaxi добавляет работу таксистом в одиночный режим GTA VI: принимай заказы в игровом телефоне, вези пассажиров по GPS и получай оплату, чаевые и оценки.

**[Try the browser demo](https://benzobak83.github.io/Yandaxi/)** · **[Download for Windows](https://github.com/benzobak83/Yandaxi/releases)**

<a href="https://benzobak83.github.io/Yandaxi/"><img src="docs/img/en/home.png" width="24%" alt="Yandaxi home screen with the Go online button"> <img src="docs/img/en/offer.png" width="24%" alt="Order from Key Lento Mini-Mart to The Rusty Anchor"> <img src="docs/img/en/drive.png" width="24%" alt="Trip in progress with the distance to the drop-off zone"> <img src="docs/img/en/receipt.png" width="24%" alt="$34 receipt with a tip and five stars"></a>

*The screenshots use test data. Select one to try a ride in the browser.*

## Requirements

| Component | Supported version |
|---|---|
| Operating system | Windows x64 |
| Game | GTA VI 1.0.2.1, single-player |
| Runner | VODKA 0.7.0 |
| Mod loader | [VISE 0.5.0](https://github.com/letilav0/VISE/releases/tag/v0.5.0) with Luau and the overlay enabled |

This beta pays your character in-game money. Make a separate save before your first trip. The game, VODKA, and VISE are separate downloads. Compatibility testing covers the versions above.

## Installation

1. Close the game and find the folder containing `vodka.exe`. If you already have VISE, you should see `vise_core.dll`, `vise.ini`, and `plugins/vise-luau.asi`. Otherwise, install [VISE](https://github.com/letilav0/VISE/releases/tag/v0.5.0).
2. Open `vise.ini` and set `enable_overlay = true` in the `[vise]` section. Add the setting if it is missing, then save the file.
3. Extract the mod ZIP. Copy the `scripts` and `plugins` folders into the folder containing `vodka.exe` and merge the folders. When updating, replace only Yandaxi files.
4. Check for `scripts/yandaxi.luau` and `plugins/yandaxi-locale.asi` next to `vodka.exe` in their respective folders.
5. Start the game, enter free roam, and find the yellow **Yandaxi** icon on the phone.

Yandaxi uses Russian when your Windows display language is Russian. It uses English for all other languages and when the Windows language is unavailable. The web demo uses your browser’s preferred language with the same fallback.

## Your first trip

1. Get behind the wheel of an undamaged vehicle with a free passenger seat. A two-seater works. Finish any active mission and lose your wanted level first.
2. Open Yandaxi on the phone and select **Go online**. You have **15 seconds** to accept after the alert. The timer is paused in the browser demo.
3. Follow the in-game GPS. The distance counts down to the edge of the stopping area. Stop when prompted and leave room by the door. A yellow arrow marks the passenger as they approach.
4. Wait for the passenger to get in and for the GPS to switch to the drop-off. Drive there and stop in the green zone again.
5. After a confirmed payment, the next search starts automatically, even with the phone closed. Both searches take 2–10 seconds. The receipt appears for the first two seconds and stays available in Earnings. Mark a ride as your last to end the shift after payment.

## Controls

| Action | Keyboard | Xbox | PlayStation |
|---|---|---|---|
| Go online, accept, confirm | Enter | A | × |
| Close the phone or go back | Backspace | B | ○ |
| Skip, go offline, or take another order from the receipt | Delete | X | □ |
| Open Earnings or Profile from Home | Q / E | ← / → | ← / → |
| Change ride class or browse receipts | Q / E | ← / → | ← / → |
| In Profile, toggle or play the alert | Enter / Delete | A / X | × / □ |
| Mark the current ride as your last order | E | → | → |
| Cancel an accepted order | Delete twice | X twice | □ twice |

Controller arrows refer to the D-pad. Release the button between presses. When the cancel dialog is open, press Enter, A, or × to continue the trip.

## Orders, fares, and ratings

- **362 locations.** Pickup is selected from nearby options. Each set of five consecutive offers has different routes, counting both directions of a route as a repeat. Individual stops may recur.
- **Economy costs $24 and Comfort costs $32.** Choose a class in Profile. The fare is fixed regardless of distance, and waiting is free. Tips are $2, with the chance based on your trip rating.
- **Driving affects ratings.** New damage, sustained skids, hard turns, and driving over 120 km/h for three seconds can lower your rating. Existing damage and normal braking carry no penalty.
- **Earnings** shows up to 30 paid trips from the current session. Your rating uses up to 100 recent scores across all characters. Switching characters or restarting the script clears trip history and keeps your rating.

## Order alert

In Profile, press Delete, X, or □ to hear the alert. The public release uses a synthesized chime. To keep a custom sound when updating, back up `scripts/media/yandaxi/order.wav` and restore it after installation. Use a 16-bit mono PCM WAV file at 44.1 kHz.

## Troubleshooting

<details>
<summary><b>The Yandaxi icon is missing</b></summary>

Check the script path, the overlay setting, and whether the app grid has a free slot. Close and reopen the phone. Search for `[Yandaxi]` in `vise.log` next to `vodka.exe`. The `tile registered` entry confirms that the mod requested an icon. If the log says `grid full`, free up an app slot.

</details>

<details>
<summary><b>No route appears or the passenger won’t get in</b></summary>

Try a neighboring street. Avoid running other taxi mods that use GPS slot 3 at the same time. Stop within 16 m of the pickup and leave room by the door. In a coupe, leave space on the right.

Yandaxi looks for pedestrians within 48 m and retries spawning on safe ground. Once stopped, it can pick up people on unpaved lots. If you see **Finding a passenger**, stay parked. If someone cannot reach a door for 16 seconds, Yandaxi looks for another passenger.

Passengers greet you, say goodbye and may complain about speed, sharp turns or damage. Subtitles work even when the NPC lacks the voice line. Some passengers also make small talk.

</details>

<details>
<summary><b>The receipt says “Payment unconfirmed” or “Unavailable”</b></summary>

Check your BuckMe balance and cash. Yandaxi skips a second payment attempt when the result is unclear because the game may already have credited the money. If vehicle damage data is unavailable, you still receive the base fare and the rating and tip are skipped.

</details>

<details>
<summary><b>Updating or uninstalling</b></summary>

Close the game. To update, back up your previous copy and repeat the installation. To uninstall, remove `plugins/yandaxi-locale.asi`, `scripts/yandaxi.luau`, the five `scripts/lib/yandaxi_*.luau` files, and `scripts/media/yandaxi/`. Keep `scripts/.data/yandaxi.json` if you want to preserve your rating. Money already paid stays in your save.

</details>

[Report a bug](https://github.com/benzobak83/Yandaxi/issues/new/choose) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

## Credits and licenses

Thanks to [Armaku](https://github.com/armaku-mods/OberDriver) for Ober Driver and [letilav0](https://github.com/letilav0/VISE) for VISE. Yandaxi’s code and original assets are distributed under the [MIT License](LICENSE). See the [third-party notices](THIRD_PARTY_NOTICES.md).

Yandaxi is an independent, unofficial mod with no affiliation with Rockstar Games, Take-Two Interactive, or Yandex.
