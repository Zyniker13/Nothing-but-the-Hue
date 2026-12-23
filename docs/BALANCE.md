# Balance

From `make sim DUELS=2000`, which plays 2,000 duels at each pairing of bots. "Questions" counts the player who asked more.

| First player | Second player | First wins | Second wins | Dead heat | Questions, median | Questions, most |
| --- | --- | --- | --- | --- | --- | --- |
| Apprentice | Apprentice | 43% | 47% | 10% | 5 | 10 |
| Journeyman | Journeyman | 36% | 34% | 30% | 4 | 7 |
| Master | Master | 35% | 43% | 22% | 5 | 8 |
| Apprentice | Journeyman | 19% | 68% | 13% | 5 | 7 |
| Journeyman | Apprentice | 67% | 20% | 13% | 4 | 7 |
| Journeyman | Master | 23% | 57% | 20% | 5 | 7 |
| Master | Journeyman | 48% | 22% | 31% | 5 | 7 |
| Apprentice | Master | 9% | 86% | 5% | 5 | 9 |
| Master | Apprentice | 82% | 10% | 8% | 5 | 8 |

What it shows:

- **Duels always end.** None needed more than 10 questions from either player.
- **Skill decides.** Each bot beats the one below it from either seat.
- **The seats are close to even.** Between masters, the second player has a small edge, because a player about to lose may gamble, and a gamble serves the second player better. The first turn changes sides when you play again.
- **Dead heats are common between equals**, at 10 to 30 percent.

These are bots, not people. A person who knows that a peacock is blue has an edge that no bot has.
