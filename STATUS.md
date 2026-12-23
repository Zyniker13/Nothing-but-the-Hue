# Status

**Version 0.1.0: the whole game is written and tested, and it plays from start to finish on a simulated iPhone and iPad. Nobody has played it on a real device yet.**

## Done

- The rules, the dealer, three bots, and the balance report
- Playing against a bot, on a shared device, and through Game Center
- The daily duel, with a result to share
- A guided first duel, the rules, and scores
- Screens for iPhone, iPad, and Mac
- Tests of the rules and game logic on Linux, and tests that play whole duels through the screens

## Next

1. Look at the Mac app's window, which CI builds but does not take pictures of.
2. Play it with people. The bots show that duels are fair and that they end, not that they are fun.
3. Try Game Center with two real accounts.

## Before a Release

- A bundle ID (`Config/Bundle.xcconfig` holds a placeholder), signing, and a store record
- The operating system's age check at launch
- Sound and touch feedback
- iCloud, so that scores follow the player
- Store text and pictures
