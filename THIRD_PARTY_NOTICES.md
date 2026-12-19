# Yandaxi assets and licenses

The in-game phone display uses VISE 0.9.0. Its render target lifecycle was informed by [Ober Driver](https://github.com/armaku-mods/OberDriver/blob/main/scripts/lib/ober_phone.luau) and VICEHUSTLING. Yandaxi draws its own interface.

The [MIT License](LICENSE) applies to Yandaxi’s original code, interface, documentation, and order alert. Third-party components retain their own license terms and attribution.

| Material | Source and use | License |
|---|---|---|
| Ober Driver | [Armaku, revision 0daacc6](https://github.com/armaku-mods/OberDriver/tree/0daacc608601651a6247962d7eaffd0c94a129ae/scripts/lib). Yandaxi adapts stop coordinates, NPC logic, door selection, greetings, route checks, GPS, and payment. | [MIT, © 2026 Armaku](scripts/media/yandaxi/Ober-LICENSE.txt) |
| VISE | [letilav0, version 0.5.0](https://github.com/letilav0/VISE/tree/v0.5.0). Place names were checked against [world_poi_catalog.hpp](https://github.com/letilav0/VISE/blob/v0.5.0/plugins/vise-menu/src/world_poi_catalog.hpp). The locale plug-in builds against the VISE SDK. Install the VISE runtime separately. | [MIT, © 2026 letilav0](scripts/media/yandaxi/VISE-LICENSE.txt) |
| PT Sans Bold | [ParaType](https://github.com/google/fonts/tree/main/ofl/ptsans). The source includes the font and the interface uses it in the digit textures. | [SIL Open Font License 1.1, © 2010 ParaType Ltd.](scripts/media/yandaxi/OFL.txt) |

The VISE catalog cites [gta6-runtime-hashes](https://github.com/shyncf-source/gta6-runtime-hashes). Yandaxi includes a selection of in-game place names and coordinates. The original database, game, VODKA, and mod loader are available separately. The game plays the NPC dialogue and gestures.

The public order alert is synthesized by `tools/chime.py`. The [Yandex Taxi alert on Zvukipro](https://zvukipro.com/situacii/1631-zvuki-taksometra.html) served as a reference for the rhythm and tone. The repository and public ZIP exclude the original recording. See the [source’s terms of use](https://zvukipro.com/uslovija-ispolzovanija.html). README and browser demo screenshots come from Yandaxi with test data.

References to GTA VI, Rockstar Games, Take-Two Interactive, and Yandex identify the products and their owners. Yandaxi’s license grants rights only to the project’s own material.
