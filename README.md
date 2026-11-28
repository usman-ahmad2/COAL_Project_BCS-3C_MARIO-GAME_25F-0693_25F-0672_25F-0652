# Super Mario Engine

A single-player side-scrolling platform game written entirely in **x86 16-bit assembly (NASM)** for **DOSBox**.
No libraries, no engine: VGA Mode 13h graphics, our own keyboard and timer interrupt handlers, fixed-point physics and a state machine, all built by hand.

Course: EL2003 - Computer Organization and Assembly Language (Semester Project)

---

## 1. Team

| Name | Roll No. 
|------|----------
| `Usman Ahmad` | `<25F-0693>` 
| `M Haris` | `<25F-0672>`
| `M Omer Imran` | `<25F-0652>`
---

## 2. Repository contents

| File | Purpose |
|------|---------|
| `mario.asm` | Complete source code (single file) |
| `MARIO.COM` | Assembled game (.COM, entry at 100h) |
| `README.md` | This file |

---

## 3. Build and run

**Requirements:** NASM and DOSBox 0.74-3 or later.

**Build** (from the project folder):

```
nasm -f bin mario.asm -o MARIO.COM
```

or simply run `build.bat`. The program assembles with no warnings or errors (`nasm -w+all`).

**Run in DOSBox:**

```
mount c <path-to-project-folder>
c:
MARIO.COM
```

For smooth speed set `cycles=max` in the DOSBox configuration file (`[cpu]` section).

---

## 4. Controls

| Key | Scan code | Action |
|-----|-----------|--------|
| Left / Right arrow | 4Bh / 4Dh | Move |
| Left Shift | 2Ah | Run |
| Space | 39h | Jump (hold = higher jump) |
| Up arrow, Z, X, Ctrl | 48h, 2Ch, 2Dh, 1Dh | Also jump (extra keys, see deviations) |
| Up / Down arrow | 48h / 50h | Move the menu highlight |
| Enter | 1Ch | Select in menus, continue on end screens |
| P | 19h | Pause / resume |
| Esc | 01h | Back to title / exit from the title |

### Debug keys (as allowed by Section 7.7 of the manual)

| Key | Effect |
|-----|--------|
| F1 | Sets the clock to 5 seconds (to test death by time) |
| F2 | Sets coins to 99 (next coin gives an extra life) |
| F3 | Makes Mario Super (HP = 2) |

---

## 5. Game summary

- Mario starts with **3 lives**, as **Small Mario (HP 1)**, with **300 seconds**.
- Collect coins (+200), stomp enemies (stomp chain 100 ... 8000, then 1-UP), kick shells (+400), shell kills (+500), mushrooms (+1000), bricks as Super Mario (+50), touch the flag (100 to 5000 by height), time left x 50 at the end.
- An enemy touch turns Super Mario into Small Mario (2 s blinking invulnerability); an enemy touch as Small Mario, a pit, or the clock reaching 0 costs a life.
- Level: 60 x 12 tiles with 2 pits (2 and 3 wide), 2 pipes (2 and 3 high), 4 coin blocks, 2 mushroom blocks (one early), 3 brick groups, 16 free coins, 4 Goombas, 2 Koopas, four stair steps and a 7-tile flag pole with a base block and castle.
- 100 coins = 1 extra life (max 99 lives). Score is 32-bit and clamped at 999,999.

---

## 6. Game states (state machine with a jump table)

| State | Entered when | Left when |
|-------|--------------|-----------|
| TITLE | Program start, after Game Over, after Level Complete | Enter on START -> PLAYING; Enter on EXIT or Esc -> EXIT |
| PLAYING | New game, after the Life-lost screen | P -> PAUSED; Mario dies -> DYING; flag touched -> WIN; Esc -> TITLE |
| PAUSED | P pressed while playing | P -> PLAYING; Esc -> TITLE. Updates and clock are frozen, picture stays with "PAUSED" |
| DYING | Mario dies | Animation finished -> LIFE LOST (lives left) or GAME OVER |
| LIFE LOST | After the death animation | After about 2 s the level is reset -> PLAYING |
| WIN | Flag pole touched | Slide down the pole and walk to the castle -> LEVEL COMPLETE |
| LEVEL COMPLETE | After the win sequence | Enter -> TITLE |
| GAME OVER | Last life lost | Enter or Esc -> TITLE |
| EXIT | Exit chosen from the title | Vectors restored, text mode, return to DOS |

The frame order in PLAYING follows Section 5.13: update Mario, update enemies, resolve entities, collect coins, clock and invulnerability, flag/death checks, camera, draw into the frame buffer, copy to video memory.

---

## 7. Memory choices

- **One 64 KB .COM segment** holds code, data, tables and the stack.
- **Frame buffer (64,000 bytes) lives in a second segment.** At start the program shrinks its own block to 64 KB (`INT 21h AH=4Ah`, 1000h paragraphs) and then allocates 0FA0h paragraphs (`INT 21h AH=48h`). The segment is freed at exit (`AH=49h`).
- Everything is drawn into the frame buffer. It is cleared with `REP STOSW` and copied to `A000h` with one `REP MOVSW` per timer tick.
- **Two maps:** the original map (`omap`, never changed) and a working map (`wmap`, changed by blocks and coins). `ResetMap` restores the working map with one `REP MOVSW`. Both are 720 bytes in the BSS area after the code.
- The level is written as text in the source and translated to tile codes at start-up with `REPNE SCASB`.
- Sprites are stored as 16-character rows. A 128-byte table converts each character to a palette index (index 0 = transparent). A custom VGA palette is loaded at start (`INT 10h AX=1012h`).
- Text uses the BIOS 8x8 ROM font (`INT 10h AX=1130h BH=3`) drawn pixel by pixel into the frame buffer.

---

## 8. How the main parts work

| Topic | Implementation |
|-------|----------------|
| Keyboard | Own `INT 09h` handler reads port 60h, ignores `E0h/E1h` prefixes and the fake shift codes, keeps a 128-byte "held" table and a 128-byte "pressed" table, sends EOI, `IRET`. |
| Timer | Own `INT 08h` handler. The PIT is set to divisor 39321 (30.34 Hz). The handler counts ticks and chains to the original BIOS handler on 3 of every 5 ticks, so the DOS clock keeps its normal 18.2 Hz. The game loop waits for the tick counter to change. |
| Clock | One second = 3034 / 100 frames (accumulator), so the HUD time falls by 1 per real second at 30.34 Hz. |
| Fixed point | Velocities are signed 8.8 words. Positions are 24-bit (two words); whole pixels = `(high << 8) | (low >> 8)`. Helpers: `LoadWhole`, `StoreWhole`, `AddVel`. |
| Collision | `GetTile` and `SolidRect` read the working map. `BodyMoveX` / `BodyMoveY` move one axis at a time, snap to walls and floors and report landing or head hits. Entities use `Overlap`. |
| Enemies | Table of 10 fixed-size records (16 bytes): type, state, x, y, speed, timer. Used for Goombas, Koopas, shells and mushrooms. |
| Score | `AddScore(points)` with `ADD/ADC` on a 32-bit value, clamped to 999,999. Numbers are drawn by repeated division by 10 (remainders pushed and popped in reverse). |
| Parameters | Drawing and collision procedures take their inputs on the stack (`push` args, `ret n`). |
| Exit | Restores the timer rate, both interrupt vectors, text mode, frees the frame buffer and returns to DOS. |

### Module map

| Module | Main procedures |
|--------|-----------------|
| 1 Skeleton | `start`, `QuitGame`, constants |
| 2 Video and colours | palette setup, `PutPixel`, `FillRect` |
| 3 Map and tiles | `GetTile`, `DrawMap`, `InitMap`, `ResetMap` |
| 4 Sprites | `DrawSprite` (mirroring, clipping, blink) |
| 5 Frame buffer | `ClearFrame`, `FlipFrame` |
| 6 Camera | `UpdateCamera`, scrolling in `DrawMap` |
| 7 Keyboard | `Int09Handler`, `ClearKeys`, `ClearPressed` |
| 8 Timer | `Int08Handler`, clock in `St_Playing` |
| 9 Physics | `UpdateMario` |
| 10 Collision | `SolidRect`, `BodyMoveX`, `BodyMoveY`, `BodyProbe`, `Overlap` |
| 11 Enemies | `UpdateEnemies`, `UpdateOneEnemy`, `ResolveEntities`, `HandleContact`, `KickShell` |
| 12 Blocks and items | `TriggerBlock`, `SpawnMushroom`, `SpawnCoinFx`, `CollectCoins` |
| 13 Score and HUD | `AddScore`, `AddCoin`, `AddLife`, `DrawNumber`, `DrawHUD` |
| 14 States and screens | `St_*` handlers, `DrawTitle`, `DrawPauseBox`, `DrawGameOver`, `DrawComplete` |
| 15 Win, lose, restart | `St_Dying`, `St_Win`, `ResetLevel`, `NewGame`, `QuitGame` |

---

## 9. Deviations from the manual

1. **Position format:** velocities are 8.8, but positions are 24-bit (16.8, two words). A 16-bit 8.8 value only reaches 256 pixels and the level is 960 pixels wide.
2. **Tuned physics constants** (allowed as "suggested"): walk acceleration 0030h, friction 0020h, max walk 0260h, max run 0400h, jump start -6.0 (FA00h). Gravity (0040h), cut-off (FE00h), max fall (0400h), stomp bounce (FD00h), enemy and shell speeds follow Appendix A.5. The checks of Section 5.2 (3-tile pipe, 3-tile pit, "?" block, four stairs) were kept in mind when tuning.
3. **Extra jump keys** (Up, Z, X, Ctrl) and a **6-frame jump input buffer** (a jump pressed just before landing still happens).
4. **Frame rate:** the PIT runs at 30.34 Hz (slightly above 30 fps).
5. **Flag pole contact:** the level is won when Mario's right edge reaches the pole column. Points come from the map row of his feet (rows 2-3: 5000, 4: 2000, 5: 800, 6-7: 400, 8 and below: 100).
6. **Win sequence:** Mario slides down to the base block, then walks into the castle door.
7. Pit deaths wait at least 1 s before the Life-lost screen.
8. Text uses the BIOS ROM font instead of a custom bitmap font.

---

## 10. Bonus features

- Walking animation (Mario alternates run and stand frames; Goomba flips while walking)
- "Hurry" blink: the TIME value blinks red below 100
- Coin pop-up from "?" blocks with a "200" score pop-up above the block

---

## 11. Testing checklist (Section 7.7 of the manual)

Tick each row after testing in DOSBox.

| No. | Test | Expected result | Done |
|-----|------|-----------------|------|
| 1 | Title menu with Up / Down and Enter | Highlight moves; START begins; EXIT leaves to DOS | [ ] |
| 2 | Walk, run, jump; tap and hold Space | Momentum, run speed, higher jump when held, no double jump | [ ] |
| 3 | Walk past the middle, back left, then to the end | Scrolls only past the middle, never left, left edge blocks, stops at the end | [ ] |
| 4 | Map coin and coin "?" block | +200 each, COINS +1, block becomes empty | [ ] |
| 5 | Mushroom block and mushroom | +1000, Super Mario, two hearts | [ ] |
| 6 | Brick as Small, then as Super | Small: nothing. Super: breaks, +50 | [ ] |
| 7 | Stomp a Goomba, then two in one jump | +100; then +100, +200 | [ ] |
| 8 | Enemy touch as Super | Becomes Small, blinks about 2 s | [ ] |
| 9 | Enemy touch as Small | Death animation, lives -1, Life-lost screen, restart as Small, time 300 | [ ] |
| 10 | Fall into a pit (also as Super) | Death, same as above | [ ] |
| 11 | Clock reaches 0 (F1) | Mario dies | [ ] |
| 12 | Stomp a Koopa, kick the shell into a Goomba | Shell; kick +400; shell kill +500; moving shell hurts Mario | [ ] |
| 13 | Collect 100 coins (F2) | Lives +1, coins back to 0 | [ ] |
| 14 | Flag at the top and near the bottom | 5000 and 100; slide; Level Complete with time x 50 bonus | [ ] |
| 15 | Pause with P, resume, Esc | Frozen; resume continues; Esc returns to the title | [ ] |
| 16 | Lose all lives, start a new game | Game Over with score; Enter -> title; new game has score 0 and 3 lives | [ ] |
| 17 | Exit the game | Text mode returns, DOS keyboard works, DOSBox does not hang | [ ] |

---

## 12. Known limitations

1. The clock is counted per frame (not from the tick difference), so if DOSBox cannot keep up with the frame rate the game and the HUD time both run slower.
2. A few helper procedures return values in DX or use registers and global variables instead of stack parameters (`IsStomp`, `EnemyDist`, `LoadWhole`, `StoreWhole`, `AddVel`).
3. The four full-screen drawing procedures (title, life lost, game over, level complete) do not save every register they use.
4. The limit of 8 active enemies is not enforced in code; the level only has 6 enemies and at most 2 mushrooms.
5. No sound, no parallax clouds and no brick-bump animation.
6. Text uses the BIOS ROM font, which needs a VGA BIOS that supports `INT 10h AX=1130h` (DOSBox does).

---

## 13. Original work

All sprites, tiles, screens and the level are original artwork and design created by our team. No third-party libraries, game engines or existing game sources were used.
