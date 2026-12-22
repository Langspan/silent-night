# Silent Night

Every December 24, one man breaks into about two billion homes. Nearly always, nobody wakes up.
When it goes wrong, someone has to go in and get him.

*Silent Night* is a realistic first-person tactical shooter. Santa Claus is being held in a dark,
snowed-in house. You lead a four-person team of elves. Pick how each pair gets in, find him, and walk
him out to the tree line.

- **Seven ways in:** the chimney, two doors, two ground-floor windows and two rope entries.
- **Light and sound matter:** captors notice what they could really see and hear.
- **A squad:** Juniper covers you. Birch and Hale go in on your go code.
- **It changes each time:** Santa's room and the guards' routes are different every mission.

## Play

Install [Godot 4.8 or newer](https://godotengine.org/download) (standard, not .NET), then:

```sh
godot --path .
```

Controls are in the pause menu (Esc). F1 opens live tuning sliders.

### Workshop issue

- **J** sends out a wind-up drummer. Tap again to stop him and play. A nearby
  patrol can leave its post to investigate. The Burgermeister stays with Santa. You get two toys.
- **Y** behind an unaware or distracted guard takes hold of him. Move slowly with
  him between you and incoming fire. You need both hands. Hold **F** for one second
  to cuff him or tap **Y** to release. Letting go of **F** cancels the cuff.
  A quiet grab can briefly show the shoulder and wrists from the side. Turn away
  to look around immediately. Choose **Reduced motion** in the pause menu to
  stay in first person. Night vision also keeps the first-person view.
- Hold **B** at a door to place Gift Wrap. **T** detonates your charges and calls
  Bravo. **G** throws a flash bauble. Keep clear of the blast.

## Develop

`sh tools/check.sh` runs everything: format, lint, project rules, types, and tests that include a bot
winning whole missions with real key and mouse input. Design and story live in
[docs/GAME_BIBLE.md](docs/GAME_BIBLE.md).

## Credits

Third-party models are CC0 or CC BY and listed in [assets/CREDITS.md](assets/CREDITS.md).
