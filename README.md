# Nothing but the Hue

*You must tell the truth, but you choose which truth.*

A duel for two about colors and their real names, for iPhone, iPad, and Mac. The table shows 30 colors and 30 names, and nothing says which belongs to which. Each player hides one color. Every answer is true, but the player giving it chooses which truth to tell, from cards that run out.

Play against three bots, share one device, take turns through Game Center, or play the daily duel, which is the same for everyone.

- **The rules:** [docs/RULES.md](docs/RULES.md)
- **Why they are what they are:** [docs/DECISIONS.md](docs/DECISIONS.md) and [docs/BALANCE.md](docs/BALANCE.md)
- **What is done and what is next:** [STATUS.md](STATUS.md)
- **Working in this repository:** [AGENTS.md](AGENTS.md)

The names and colors come from Robert Ridgway's *Color Standards and Color Nomenclature* (1912), which is in the public domain in the United States.

## Build It

`make test` runs the rules and the game logic on macOS or Linux with Swift 6.2. `make app` builds the app, and needs Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Web Pages

This game has no public web page yet. When it gets one, list its address here (one line for each site that has a page). Update every page on the list whenever a release or another change that visitors can see goes public. That includes its release notes.
