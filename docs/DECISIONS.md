# Decisions

## 1. A Direct Hit Must Be Admitted

"Mine is darker" is not true of a color pointed at exactly, so a player who points at the hidden color or name is told so, and no card is played for that half. The alternative, "mine is no lighter," is exact but dull, and people hear "darker" anyway. This also makes some first questions exciting. It shortens duels a little: a median of five questions, where the design's test found about seven.

## 2. When Both Are Right, the Surer Call Wins

The design gives both players the same number of turns. In tests, that left 9 to 49 percent of duels as dead heats, depending on the bots, and some of those came from a lucky last guess. Comparing how many pairs each caller still had to choose from settles many of them in favor of the player who knew. The number stays hidden until the duel ends, because it would tell the rival something.

## 3. An Extra Question Is an Extra Action

After a wrong call, the rival's next turn has two actions instead of one. Either may be a question or a call, so nobody is made to ask something they don't need.

## 4. The Dealer Avoids Ties and Near-Grays

A hue answer about a gray would be true but meaningless, and a tie would make "lighter or darker" false both ways. The dealer leaves such colors out, so no answer needs an exception.

## 5. The Game Crosses Out for You

Whatever an answer rules out is crossed out at once. The interesting choices are which question to ask and which truth to tell. Bookkeeping isn't one of them, and it would punish anyone who finds two colors hard to compare. Before a question, the game also shows what each card would leave.

## 6. Online Duels Trust Both Apps

A Game Center match carries the table's seed and every move, including which color each player kept. The app never shows the rival's, but someone who takes the match data apart could read it. Hiding it would mean keeping each secret on one device only, and then a player who changes from iPhone to iPad would lose the match. For a friendly duel with no prizes, the second problem is worse. Every move is checked when a match is loaded, so an altered record is refused.

## 7. Sorting Is the Cue Beside Color

A color game can't avoid color, but it can say the same thing twice. Colors can be put in order by lightness, boldness, or hue, which turns each comparison into a place on the table. VoiceOver describes each color in words and says whether it is ruled out, and ruled-out colors carry a cross as well as fading.

## 8. Bots See Only What a Player Sees

Bots are given the same `PlayerView` as the screen. They differ in how they choose, not in what they know:

- The **apprentice** points at anything still possible, answers with any card, and calls too soon.
- The **journeyman** asks questions that split the table well, but answers with any card.
- The **master** also reckons with the cards that are down, gives away as little as it can, and hides the color that is hardest to find.

No bot knows what a peacock looks like. That edge is left to people.

## 9. Every Player Is Asked for an Age Range, and Nothing Depends on It

App store age laws ask an app to check a player's age range with Apple. The shared check does that at launch, for players in the United States, whether or not Apple says a law applies to them. The game has no accounts, servers, or age-limited content, so every answer, including no answer, leaves everything open. The app never keeps, shows, or sends the range. The check runs only in a signed build on a real device, so neither the simulator nor CI can show Apple's sheet.

## 10. Lighter Colors Sound Higher

Pointing at a color strikes a note, and the note rises with lightness, so the ear has a cue beside the eye. Boldness and hue stay silent, because three meanings in one note would be a puzzle of its own. All sounds are drawn in code from a five-note scale. They follow the silent switch, mix with the player's own music, and can be turned off on the home screen.

## 11. Each Device Keeps Its Own Scorebook in iCloud

Every device writes only its own book to iCloud's small shared store, and the app shows all of them added together. One shared total would lose results whenever two devices played while out of touch. An online match counts once by its ID, however many devices open it. If the same day's duel was played on two devices before they could talk, the longer try stands, so a second try can't improve a day. Unfinished duels stay on their device.
