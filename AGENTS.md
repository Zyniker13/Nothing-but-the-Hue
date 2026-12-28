# Working in This Repository

Read [STATUS.md](STATUS.md) first, then [docs/DECISIONS.md](docs/DECISIONS.md).

## Layout

| Folder | Holds |
| --- | --- |
| `Sources/HueCore` | The rules, the dealer, what each player may see, and the bots |
| `Sources/HueGame` | Everything else that needs no screen: wording, saved duels, the daily duel, the lesson, scores, and online turns |
| `Sources/duel-sim` | Plays bots against each other |
| `App/Shared` | The screens (SwiftUI) and Game Center |
| `App/UITests` | Plays whole duels through the screens |
| `Packages/ColorBook` | The names, colors, and random numbers. **A shared copy: never edit it here.** `make lint` checks that it is unchanged |

## Rules

- Change `main` by pull request only. `make lint` and `make test` pass first, and CI is green before a merge.
- Every change in behavior comes with a test, and every bug fix starts with a test that fails without it. Never skip or loosen a test to get green.
- `HueCore` and `HueGame` are deterministic: all randomness goes through `SeededRNG`, and nothing in them reads the clock.
- Screens and bots get a `PlayerView`, never the `Duel` itself, so neither can use the rival's secret.
- A change that makes an old seed or saved duel play out differently raises `DuelRecord.currentRules`.
- Words that describe a duel live in `Wording`, so the screen and VoiceOver agree.
- Sounds are drawn by `Synth` in `HueGame`. The app carries no recordings.
- A decision that changes the rules or the design gets an entry in `docs/DECISIONS.md`.
- No names that need a license. This repository is public.
- Never commit secrets, signing files, email addresses, or anything about the machines used to build it.
- Use the serial comma everywhere.
