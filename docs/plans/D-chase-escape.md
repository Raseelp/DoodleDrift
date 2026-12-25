# The chase's earned escape (built 2026-12-24)

**Raseel's idea:** when the police are too close, something that gets you away for 3 or 4 seconds. They catch up again. It has to be earned with drift points; using it drains them, and the next one is earned again.

## As built (this wins over the plan below)
Raseel took all three picks: the burst, started by a tap on the ring, and only the rim drains, never the score. `escape.gd`, on or off with `ESCAPE` in chase.gd. Police side: `LEFT`, `BACK_IN`, `LETS_GO` in police.gd. Rim, flame and hint: chase_gauge.gd.
- 3.5 s; up to 1.45 times the car's speed, 1.14 times in a sharp bend.
- With only the speed, half the bursts ended over a red line. So during it the car turns as much quicker as it goes (the same line round a bend) and is nudged back when it is about to leave the road (`MINDS`, `STEERS`). With that: 1 of 12, a beginner.
- Robot drivers: first one after 12 to 34 s; the police fall about 50 m back and are close again after about 11 s; runs last about a third to a half longer than without, and still end caught.
- The two-minute prize doesn't fill the rim. Points made during the burst don't either.
- "tap the ring for speed" is shown until it has been used once ([ui] escape_done).
- If the police come into the rush (part 2): police.gd asks `g.escape`, so rush.gd needs that variable too (null).
- Sounds are ones the game had (the turbo's hiss, the swoosh, lower).

## Changed 2026-12-24, asked by Raseel (this wins over everything else here)
- Quicker to earn: 2,000 drift points for the first, 1,200 more for each after it (it was 3,000 and 2,000). Robots: the first after 9 to 25 s (it was 11 to 28).
- Drifting during the burst fills it again and it goes on. At most 0.6 s for each second that burns (`REFILLS`), so that it always ends: robots that drift through it get 5 to 7.5 s instead of 3.5, never more than 8.75. These points don't count for the next rim.
- The police aren't put back nearer (`LOSES`) while it burns: that took 15 to 20 m of the lead away in the middle of it.
- 6 getaways by robots: the garage is reached about as often as before; the fifth is still not a given.

## Recommended
- **Earn:** drift points also fill a thin gold rim round the police ring. Full: the ring shows a flame. The big score is never taken away, only the rim empties.
- **Cost:** 3,000 drift points for the first, 2,000 more for each one after (5,000, 7,000 ...). The test drivers make 100 to 600 a second: about 30 s for a beginner's first, 10 to 15 s for a good driver's. To be measured.
- **Use:** a tap on the ring. One at a time, kept until it is used. It works while the ring is red: that is the moment it is for.
- **What it does:** 3.5 s of flames and extra speed (about a third more), less of it in a sharp bend so that it doesn't throw you over the red line. The caught ring empties. The police fall about 50 m back and are on you again about 10 s later.
- **While it burns, drift points don't fill the rim** (no endless chain of them).

## To mind when building
- The police drive as fast as you did at each place (police.gd `drove`): the burst must not be noted there, or they would burst too.
- Steering is a finger held left or right: a tap that starts on the ring must not steer (drift.gd `_unhandled_input`, `touches`, `fingers`).
- chase_gauge.gd `_keep`: the rim's value has to be in the ring's key or it isn't drawn again.
- Own file and own switch (`WITH`).

## The made-up players (my reading of their notes, not a new study and no evidence)
- For it: Arjun, Sofia, Kenji (a choice of when), Tom (good to film), Imran, Hugo.
- Would miss it unless it is shown: Priya, George, Hugo. So the first full rim needs one plain hint ("tap"), once.
- One thumb (Priya): the ring in the middle is in reach of either thumb.
- Emma, Meera: don't play the chase; just drive stays without it.
