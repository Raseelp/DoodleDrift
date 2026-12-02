# How each car should drift: research and proposal

> **2026-12-02: the realistic handling (sections 2-9) was dropped as not fun.** What the game has now is section 10: every car drifts, and a car's tier decides how easy it is. The earlier sections are kept as research.

Status: **built** (2026-12-01), in `vehicles.gd` (`slide_step`, the specs and the numbers worked out from them) and `drift.gd` (`_steer`, `_trip`, `_roll_step`). The "classic" handling and its settings are gone. Section 8 has what was built and measured.

## 1. What's wrong today

**Every car drifts the same way. Only the numbers are scaled.** The default "flow" handling (`drift.gd _steer_flow`) works like this:

- Hold a side and the slide angle springs towards a target angle.
- Let go and the same spring pulls it straight again.
- Each car only changes how big that target angle is, how stiff the spring is, how fast the line bends, and its speed and pull.
- There is no understeer and no oversteer, and front-drive cars swing their tail out almost like rear-drive ones.

The game's numbers per car today (from `Vehicles.handling`):

| Car | Top speed | Full pull up to | Pull (accel) | Slide angle | Time to full pull |
|---|---|---|---|---|---|
| Polo | 280 | **174** | **64** | 31–48° | 2.7 s |
| Tiida | 275 | 170 | 63 | 31–48° | 2.7 s |
| Datsun | 262 | 190 | 72 | 35–54° | 2.6 s |
| Evo | 330 | 250 | 140 | 32–50° | 1.8 s |
| S14 | 326 | 277 | 152 | 35–54° | 1.8 s |
| R34 | 330 | 259 | 146 | 33–51° | 1.8 s |
| Mustang | 330 | 289 | 175 | 35–54° | 1.7 s |
| Polestar | 330 | 284 | 174 | 32–50° | 1.6 s |
| Shelby | 386 | 347 | 226 | 35–54° | 1.5 s |

**Why the Polo feels undriftable.** Its pull is worked out straight from the real car's 0–100 time (11.6 s) and power-to-weight, so it pulls at less than half the Evo's rate and only up to 174. Every drift scrubs speed down to the shared floor of 140, and it can barely climb back. So it sits just above the floor and is never really fast enough to slide.

A real Polo driven hard is still quick enough to throw sideways. It just won't *hold* a drift. That difference is what's missing: **the difference between cars should be how they slide, not whether they move.**

## 2. What real cars do when you drift them

These are the effects that matter, in plain words.

**Understeer and oversteer**
- **Understeer:** the front tyres give up first. You turn and the car keeps going wider than you asked.
  - Front-drive and all-wheel-drive cars do this under power, because the front tyres steer and push at the same time.
  - Most road cars are tuned to understeer a little on purpose, because it's safe.
- **Oversteer:** the rear tyres give up first and the tail swings out. That's what a drift is.
- **Snap oversteer:** the rear lets go suddenly and with little warning. It happens with lots of power, a short wheelbase, or weight moving off the rear.

**How a slide starts**
- **Power-over:** rear-drive cars break the rear tyres loose with throttle. You need power for this.
- **Weight transfer:** a flick away then towards the turn (the Scandinavian flick or feint), braking, or lifting off the throttle moves weight onto the front. The rear goes light and slides. This works for any car, and it's the *only* real way for a front-drive car.
- **Lift-off oversteer:** in a front-drive car, lifting off in a fast corner lightens the rear and it steps out. Most of a front-drive "drift" comes from this.
- **Handbrake:** locks the rear wheels. In rear-drive cars it helps keep a drift going. In front-drive cars it only *starts* one, which then dies.

**Holding the slide**
- **Rear-drive with a limited-slip differential:** both rear wheels push together, so throttle holds the angle. This is a proper drift car.
- **Open differential** (most daily cars): the unloaded inside wheel just spins ("one-wheel peel"). The slide is inconsistent and hard to hold.
- **Front-drive:** power goes to the front, which pulls the car *straight*. A slide can't be held on throttle; it fades and the car straightens itself.
- **All-wheel drive:**
  - Mash the throttle and an all-wheel-drive car mostly understeers, because the front wheels drag it straight.
  - Getting one sideways takes commitment (a hard flick, high speed), and you get a shallower "four-wheel drift".
  - A rear-biased system (the R34's) behaves like rear-drive until the fronts join in and pull it straight.

**Wheelbase, weight and inertia**
- **Short wheelbase:** quick to rotate and quick to transition, but twitchy, with less time to catch a spin.
- **Long wheelbase:** resists rotation and is stable once sideways, but slow side to side.
- **Heavy cars:** slow to start swinging, and slow to stop. Once sideways, momentum carries the slide on wide and long.

**How the power arrives**
- **Big naturally aspirated engines and electric motors:** instant, predictable throttle. Easy to adjust the angle with the pedal.
- **Turbo:** the power arrives late and sometimes all at once. It can upset the car mid-slide, so the driver applies throttle earlier.
- **Huge power on a road car:** wheelspin at any speed. The tail comes out easily, but too much spins it.

**Grip and tyres**
- Old cars on narrow tyres have low grip. They slide early and at low speed, but don't have the power to keep it going: "momentum drifting".
- Reviews of the period C110 say it actually *understeered* stock. It only slides once it's provoked.

**Catching the slide**
- Counter-steer (steering into the slide) plus throttle balance hold the angle.
- If the angle goes past what the steering can catch, the car spins. Drift cars fit extra steering lock for exactly that reason.

## 3. Each car, as it would really behave sideways

| Car | What it is | Entry | Holding a drift | Letting go | Feel to aim for |
|---|---|---|---|---|---|
| **VW Polo** | Light front-drive daily car, small engine, open diff | Understeers on power. Slides only on a lift-off or a flick | Can't hold it: the front pulls it straight within a second | Snaps straight fast | Quick and light, eager, short wheelbase. Short shallow slides you keep re-starting with flicks. Fun, but you're fighting it |
| **Nissan Tiida** | Heavier, longer front-drive family car | More understeer than the Polo | Even shorter slides, lazier | Straightens steadily | Like the Polo but softer and wider: the "comfortable" one |
| **Datsun 240K** | Light 1970s rear-drive, low power, narrow tyres | Easy to provoke at low speed. Stock it pushes a bit first | Slides easily but can't keep up speed on power: momentum drifting | Slow, soft, wallowy catch | Loose and floaty, big lazy angles, loses speed in long slides. A classic you drive with momentum |
| **Red Evo** | All-wheel drive, 50/50 split, turbo four | Understeers unless you flick hard | Shallow "four-wheel drift" that wants to pull straight | Fronts pull it straight quickly | Grippy and precise, hard to get sideways, stable when it is. Turbo: pull arrives late |
| **Silvia S14** | Light rear-drive drift car, limited-slip diff | Easy: the tail comes out on demand | Holds steady angle on throttle | Predictable catch | The benchmark: easiest proper drifting, quick transitions, deep angles |
| **Skyline R34** | Rear-biased all-wheel drive, twin turbo, heavy nose | Starts like rear-drive | Fronts join in and drag it back: medium angle, self-catching | Catches itself | Fast and secure, harder to hold big angles. Turbo lag on exit |
| **Mustang GT** (drift build) | Big V8, limited-slip diff, long, heavy nose | Power-over on demand | Long, stable, smoky slides, steered with the throttle | Slow, heavy swing back | Big and lazy in transitions, fast and stable in long sweepers. Too much angle with too much power can spin it |
| **Polestar 1** | 2.35 t hybrid, all-wheel drive, instant electric torque to the rear | Slow to start swinging, but the rear motors kick the tail out with little warning | Momentum carries the slide very wide | Very slow to stop the swing, and overshoots | A freight train: hard to start, hard to stop, huge wide arcs |
| **Shelby GT500** | 662 hp stock road car, very heavy nose | Understeers on entry, then snaps loose under power | Twitchy: power keeps pushing the angle up | Can overshoot into a slide the other way | The hardest car: fast and violent, punishes holding too long |

## 4. How to put this in a one-touch game

The controls stay as they are: hold a side, switch sides, let go, with the throttle always on. The differences live in how the car answers.

### A. Speed: compress, don't copy

Real performance is squeezed into a band where every car can drift:

- **Every car** reaches drift speed comfortably. The weakest car's pull should be roughly 70–80% of the Evo's, not 46%.
- **Top speed** spread of about ±15%.
- **Speed lost to a drift is per car.** A light, low-power car (Polo, Datsun) loses speed in a long slide and has to straighten up to recover. That's the real penalty of low power, and it's felt as a *style* of driving rather than an inability to drift.
- **The drift speed floor becomes per car** instead of 140 for everyone.

### B. New behaviours

1. **Understeer on entry.** When you first hold a side at speed, a front-drive, all-wheel-drive or front-heavy car turns less than asked for a moment: the line goes wide before the rear lets go.
   - Strongest: Polo, Tiida, Evo, Shelby.
   - Weakest: S14, Datsun at low speed.
2. **How the slide starts.**
   - **Rear-drive:** holding a side brings the tail out on its own (power-over).
   - **Front-drive and all-wheel drive:** the slide comes from weight transfer. A quick flick (switching sides) gets a bigger, faster slide than a plain hold. That rewards the real technique without new controls.
3. **How long a slide can be held.**
   - **Rear-drive with a limited-slip differential:** the angle holds as long as you hold.
   - **Front-drive:** the angle decays after about 0.5–1 s even while held; you re-flick to keep sliding.
   - **All-wheel drive:** the angle holds but is capped lower.
4. **How it straightens when you let go.** Today a spring pulls every car straight the same way. Instead, per car:
   - **How fast it straightens:** front-drive and all-wheel drive pull straight quickly; rear-drive lets you release slowly.
   - **Whether it overshoots:**
     - Heavy cars (Polestar, Mustang, Shelby) can swing past straight into a small slide the other way, before settling. That's the real snap-back.
     - Light cars settle cleanly.
5. **Too much angle.** A per-car limit on how far it can go before it starts to spin.
   - High power plus short or front-heavy (Shelby) reaches it quickly.
   - Low power (Polo, Datsun) can barely get there.
   - What happens at the limit is a question for you, below.
6. **How the power arrives coming out of a slide.**
   - **Turbo cars (Evo, R34, S14):** pull returns after a short delay.
   - **V8s and the Polestar:** pull returns at once.
7. **Weight in transitions.** How fast the angle can swing from one side to the other. Light and short is quick (Polo, S14); heavy and long is slow (Polestar, Mustang).

### C. What the player feels, cheapest to dearest

- **Polo (free):** quick and fun. It slides with flicks and keeps wanting to go straight, so you learn the rhythm of flicking.
- **Tiida and Datsun:** two different ways to work around low power.
- **Evo:** grip and precision.
- **S14:** "real" drifting finally feels easy.
- **R34:** fast and safe.
- **Mustang:** big smoky slides.
- **Polestar:** momentum.
- **Shelby:** the beast that rewards skill.

Buying a better car feels like getting more control, which is what you described.

### D. How it would be built (later)

- **New real specs per car** in `vehicles.gd`:
  - differential: open, limited-slip, or all-wheel with its front/rear split;
  - power delivery: naturally aspirated, turbo or electric;
  - tyre grip.
- **New derived numbers** in `Vehicles.handling`:
  - entry understeer;
  - how long a held slide lasts;
  - maximum angle and spin limit;
  - how fast it straightens and how much it overshoots;
  - turbo delay;
  - per-car speed floor and speed lost while sliding;
  - a compressed speed band.
- **Code:** `_steer_flow` (and `_steer_classic`) gain these few terms. With the Evo's own specs, the Evo should drive exactly as now, as with the current formulas.
- **Testing:** a throwaway bot run on each car (hold, switch, release patterns) measuring angle, line width, speed kept and settling time. That shows the differences are real and that every car can finish a road.

## 5. Decisions (Raseel, 2026-12-01)

1. **Losing control is worked out, not scripted.** No hard-coded "wobble" or "spin" effect: what happens comes from the car's own physics at that moment (section 6).
2. **Front-drive slides fade on their own** while held (explained below; open for confirmation).
3. **Speed band** (explained below; open for confirmation).
4. **Flicks rewarded for front-drive and all-wheel-drive cars: yes.**
5. **The "classic" handling mode is removed.** Flow is the only handling:
   - `_steer_classic`;
   - the `HANDLING` setting row and its constant;
   - the classic-only constants;
   - the hold-delay setting, which only classic used.

**What "fading" means.** Hold a side in a rear-drive car and it stays sideways as long as you hold. In a front-drive car (Polo, Tiida), even while you keep holding, the slide slowly shrinks by itself over about a second and the car straightens. The front wheels are pulling it straight, as a real one does. To keep sliding, you flick again: switch sides and back.

**What the "speed band" means.** The range from the slowest car to the fastest.
- **Today the band is very wide:** the Polo gets 46% of the Evo's pull and tops out at 174.
- **The proposal:** squeeze it so the slowest car still has about 75% of the Evo's pull, and every car's top speed is within about 15% of the others.
- **Cheap cars still feel slower,** but always fast enough to drift.

## 6. When a slide goes wrong: what a real car does

From the research, these are the things that really happen when a driver loses it. Each one has a physical cause that the game can compute from the car and the moment, rather than picking an effect.

| What happens | Real cause | What decides it in the game (computed, per car, per moment) |
|---|---|---|
| **Wobble, then it gathers itself** | The angle overshoots and the tyres find grip again | The angle went just past what the car can catch; light cars with grip settle |
| **Fishtail or tank-slapper:** the tail swings one way, then harder the other, back and forth | Catching too hard or too late, so grip returns with the car still yawing and it snaps the other way. Each swing can grow | Yaw momentum (weight × wheelbase) against how hard the tyres bite back. Heavy cars (Polestar, Mustang, Shelby) swing hardest; a quick side switch at the wrong moment feeds it |
| **Spin (half or full)** | The angle passes what counter-steer can hold; the rear keeps coming round. Power or braking makes it worse | Angle past the car's catch limit, with power still pushing the rear (Shelby most, Polo can barely get there). Ends facing wrong, slowed right down; you drive on |
| **Understeer plough:** the car runs straight on, off the line | The front tyres give up; turning harder does nothing | Front-drive and all-wheel-drive entry at speed, front-heavy cars. The line goes wide, maybe onto the edge |
| **Off the road sideways, then trip and roll** | A car sliding sideways that hits grass, a kerb or an edge digs in and tips over. On a flat road a normal car can't roll from sliding alone: its tyres can't grip hard enough | Only when sliding sideways off the road or into something. How easily it tips comes from the car's track width against its height, its "stability factor". Tall, narrow cars tip first |
| **Stalls the slide and bogs down** | Too little power to keep the rear spinning, so the slide dies and the speed falls | Low power for its weight (Datsun, Polo): a long slide drains speed |

**How tippy each car is** (track width ÷ twice the centre-of-gravity height, estimated from each model; lower tips more easily):

| Car | Stability factor |
|---|---|
| Polo | 1.28 (tips most easily) |
| Tiida | 1.38 |
| Evo | 1.37 |
| Shelby | 1.40 |
| Datsun | 1.43 |
| R34 | 1.48 |
| Mustang | 1.83 |
| Polestar | 1.84 |
| S14 | 1.86 (hardest to tip) |

These are estimates. The centre of gravity is taken as 37% of each car's roof height; real values vary.

**How it would be built:**
- The car gets a small amount of real yaw momentum and a tyre grip that saturates and comes back.
- Wobble, fishtail, spin or plough then *emerge* from those numbers, instead of being picked.
- A roll is only possible when the car is sideways off the road or hits something, and how likely it is follows from the stability factor and the sideways speed.
- **Whether a roll ends the run** like a crash, or the car lands back on its wheels and carries on, is still your call. A real low-speed roll often ends upright.

## 7. Still open

- **Fading front-drive slides:** confirm, now that it's explained.
- **The speed band:** confirm, now that it's explained.
- **A roll:** does it end the run (like hitting the edge now), or can a slow one land back on its wheels and carry on?

## Sources

- Front-drive sliding, lift-off oversteer and the handbrake: [The Drive: can you drift a front-wheel-drive car](https://www.thedrive.com/news/27898/can-you-drift-a-front-wheel-drive-car), [The Drive: what is oversteer](https://www.thedrive.com/cars-101/39817/what-is-oversteer), [The Drive: front-wheel-drive oversteer](https://www.thedrive.com/article/13027/a-lesson-in-front-wheel-drive-oversteer-mash-the-gas), [AnandTech forum: lift-off oversteer](https://forums.anandtech.com/threads/how-does-lift-off-oversteer-work.1439045), [Car From Japan: FWD drifting](https://carfromjapan.com/article/easy-techniques-to-perform-fwd-drifting)
- All-wheel-drive drifting and torque split: [Motor1: drifting an AWD car](https://www.motor1.com/news/731976/how-to-drift-awd-car/), [Audi: drifting with torque rear](https://www.audi.com/en/media-releases/getting-the-hang-of-itdrifting-with-torque-rear-in-all-wheel-and-rear-wheel-drive-14985), [CAR: Audi RS3 torque splitter](https://carmagazine.co.uk/car-news/tech/audi-rs3-torque-splitter-drift-mode), [GTPlanet: AWD drifting](https://www.gtplanet.net/forum/threads/the-dedicated-thread-to-awd-drifting.73217/page-5), [DSMTuners: AWD drift](https://www.dsmtuners.com/threads/awd-drift.384654/page-2)
- Differentials: [Jalopnik: limited-slip differential](https://jalopnik.com/2121839/what-is-limited-slip-differential-how-it-works/), [Motor1: what is a limited-slip differential](https://www.motor1.com/features/797355/what-is-a-limited-slip-differential/), [Drifted: LSD vs open diff](https://www.drifted.com/limited-slip-differential-vs-open-differential-whats-the-best-for-drifting/), [Car Throttle: differentials explained](https://www.carthrottle.com/post/engineering-explained-the-best-kinds-of-differential-and-whats-most-suitable-for-you)
- Drift techniques: [Wikipedia: drifting](https://wikipedia.com/wiki/Drift_car), [Drifted: how to drift](https://drifted.com/how-to-drift), [SLR Speed: drift techniques](https://slrspeed.com/blogs/news/drifting-techniques-explained-clutch-kick-to-flick), [Car Throttle: ways to initiate a drift](https://www.carthrottle.com/comment/3272849)
- Wheelbase: [Wikipedia: wheelbase](https://Www.Wikipedia.org/wiki/Wheelbase), [Jalopnik: long vs short wheelbase](https://jalopnik.com/2080381/difference-between-long-short-wheelbase-handling/), [Formula1.com: wheelbase](https://www.formula1.com/en/latest/features/2017/5/wheelbase---the-design-characteristic-that-might-hurt-mercedes-i.html), [Gran Turismo: mechanics](https://gran-turismo.com/us/gt7/apex/mechanics/01)
- Turbo vs naturally aspirated: [CarBuzz: turbo lag](https://carbuzz.com/car-advice/what-is-turbo-lag), [GTPlanet: turbo vs NA drifting](https://www.gtplanet.net/forum/threads/turbo-vs-na-driting.74902), [Rennlist: turbos](https://rennlist.com/forums/991-gt3/892583-wtf-is-the-angst-over-turbos.html)
- Mustang: [Wards](https://www.wardsauto.com/node/51556), [KBB: 2024 Mustang GT](https://www.kbb.com/car-news/driving-the-2024-ford-mustang-gt), [The Drive: Mustang RTR](https://www.thedrive.com/car-reviews/2026-ford-mustang-rtr-review.md). Nothing specific was found for the Shelby GT500; its row is reasoned from its power, weight and nose-heavy balance.
- Polestar 1: [evo](https://www.evo.co.uk/polestar/22796/polestar-1-2019-2022-review-history-and-specs-of-a-modern-unicorn), [Yahoo: tested](https://autos.yahoo.com/tested-2020-polestar-1-star-120000952.html), [SlashGear](https://www.slashgear.com/869988/polestar-1-review-goodbye-hurts/)
- Datsun 240K / C110: [ClassicZCars: getting the C110 to handle](https://classiczcars.com/topic/13541-getting-the-c110-to-handle), [Speedhunters: the irresistible Kenmeri](https://www.speedhunters.com/?p=261802)
- Losing control, fishtailing, spins: [Wikipedia: fishtailing](https://www.wikipedia.org/wiki/Fishtailing), [Wikipedia: understeer and oversteer](https://Www.wikipedia.org/wiki/Oversteer), [Rennlist: anatomy of a tankslapper](https://rennlist.com/forums/racing-and-drivers-education-forum/359906-anatomy-of-a-tankslapper.html), [Auto Express: understeer and oversteer](https://www.autoexpress.co.uk/tips-advice/89238/how-control-understeer-and-oversteer-your-car), [Driving Fast](https://drivingfast.net/?p=231), [YourMechanic: fishtailing](https://www.yourmechanic.com/article/what-to-do-if-your-car-fishtails-by-valerie-johnston)
- Rollover: [National Academies: rollover and static stability factor](https://www.nationalacademies.org/read/10308/chapter/4), [Wikipedia: vehicle rollover](https://en.wikipedia.org/wiki/Vehicle_rollover), [IIHS comment to NHTSA](https://www.iihs.org/media/b7399b3d-5439-4d74-9ea2-decf3a1c277b/MdGmfA/RegulatoryComments/nhtsa_ds_akl_082201.pdf)
- Arcade handling: [EA: Need for Speed Heat handling model](https://ea.com/games/need-for-speed/need-for-speed-heat/news/under-the-hood-the-handling-model), [Gamepressure: NFS Unbound handling tuning](https://www.gamepressure.com/need-for-speed-unbound/handling-tuning-and-drifting/zd10705)

Many drift sources are enthusiast guides and forums. Where they agree (front-drive can't hold a power drift, open diffs make slides inconsistent, all-wheel drive understeers on power, heavy and long cars are stable but slow to transition), the report treats it as solid. Anything specific to a single car and unconfirmed is marked as reasoned, not sourced.

## 8. What was built (2026-12-01)

- **Per-car specs** (`vehicles.gd`):
  - `rear`: the power's front/rear split;
  - `diff`: the differential;
  - `power`: turbo, NA, supercharged or electric;
  - `lock`: steering lock, degrees;
  - `mu`: tyre grip;
  - `h`: height.
- **The slide:** one physical step per 1/120 s (`Vehicles.slide_step`).
  - The body's angle swings with its own weight.
  - The driver (the held side) works the steering and throttle, with limited strength that is gone past the lock, and eases the throttle near the lock, late and only partly.
  - The rear tyres pull it straight until they're sliding, and less under power.
  - Power pushes a rear-driven slide wider.
  - Driven front wheels drag it straight.
  - A fresh press or a switch throws the weight onto the nose for a moment (the flick).
- **The travel bends** on grip (the front wheels steering) and by the slide, never more than the tyres can pull sideways, so understeer at speed comes out on its own.
- **Spin:** past side-on, all four tyres skid, there's no throttle, and the chain is banked ("SPIN"). Crawling, the car rolls where its nose points and steers like any car.
- **Tipping and rolling:** sideways off the road, the tyres dig into the soft paper. When that sideways grip beats the car's stability factor, a box as wide as its track and twice its centre-of-gravity height turns over its edge:
  - the slide pushes it, its weight pulls it back;
  - each side it lands on keeps 40% of the turn;
  - it can lift and drop back, or go onto its side, its roof, and round;
  - upright, it drives on; otherwise it's a crash ("Rolled over").
- **Drawing:** seen from above, the car is squeezed across to its box's width at that angle, and goes dark as its underside shows.
- **Turbo:** after a lift, the pull comes back as the turbo spools up (0.6 s); NA, supercharged and electric engines pull back at once.
- **Speed band:** pull 0.75 to 1.28 of the Evo's; top speeds within 15%. Each car has its own speed floor in a slide, and loses more speed in a slide if weak.
- **Crashes:** the car keeps its own turning as it slides to a stop (it used to be set spinning at a fixed rate).

**Measured**

A bot drove each car for 30 s on a real road at 60 fps. Angle is the slide angle it held: typical / 90th percentile.

| Car | Angle | Average speed | Result |
|---|---|---|---|
| Polo | 13 / 14° | 240 | 30 s |
| Tiida | 14 / 15° | 234 | 30 s |
| Datsun | 28 / 31° | 205 | 30 s |
| Evo | 17 / 26° | 261 | 30 s |
| S14 | 28 / 47° | 258 | 30 s |
| R34 | 24 / 31° | 257 | ran wide at 26 s |
| Mustang | 51 / 57° | 259 | 30 s |
| Polestar | 25 / 32° | 239 | ran wide at 19 s |
| Shelby | 37 / 41° | 247 | ran wide at 16 s |

- **No snapping:** the most any car's heading changed in one frame was 0.069 rad (4°).
- **Spins:** none in normal driving. In the model on slippery surfaces (grip 0.65 and below), the Mustang and Shelby spin on quick switches and the S14 wobbles, while front-drive and all-wheel-drive cars stay safe.
- **Rollover:** sliding sideways off the road at about 15 m/s, the Polo, Tiida and Evo tip onto their side; the Shelby lifts onto two wheels and drops back; the S14, Mustang, R34 and Polestar stay down. Below 8 m/s, nothing tips.

## 9. Round 2 (2026-12-01): understeer and oversteer you can feel, with your own counter-steer

**Built** (choice 1: (b) plus (c), the caster plus road-car stability control). What was built and measured is at the end of this section.

### What Raseel said, checked

The reference is Car Throttle's "The Differences Between Understeer & Oversteer And How To Combat Them" (https://www.youtube.com/watch?v=EwmDdMzzDjY), plus the sources above.

1. **"Low-end cars corner too easily now; they should understeer more on bends."** **Correct.**
   - Understeer is the front tyres losing grip from too much speed, so the car runs straighter than steered.
   - The video says it's most common in front-drive cars, "because the front wheels have to turn and accelerate at the same time".
   - The game gives every car the same easy cornering on grip, so the Polo and Tiida go round bends without trouble. That's the bug.
2. **"They can still drift if you hold one side longer."** **Half right.**
   - Holding longer is like turning the wheel more. The video calls that the classic mistake: more steering lock means more slip angle and *less* grip, so a front-drive car pushes even wider.
   - A front-drive car gets sideways by lifting off: weight is thrown onto the nose, the rear goes light and steps out. Or by a flick (a quick switch of sides).
   - So for these cars: **hold → it pushes wide; let go → the back snaps out; press again → catch it.**
3. **"Once they do slide, it's hard to control: they slide out or rotate quickly."** **Correct.**
   - A lift-off slide is sudden. The video says "anyone who's unwillingly been through it will know how scary that is".
   - A short, light car rotates fast, and an open differential with driven front wheels gives little to catch it with.
4. **"High-end cars start a drift more easily, but a rear-drive one held past a limit oversteers and rotates."** **Correct.**
   - Too much throttle spins the rear tyres up and the tail comes round. The video adds that a limited-slip differential makes this more pronounced, because both rear tyres spin together.
5. **"Counter-steer correctly and it's easy to control."** **Correct, with one detail.**
   - The fix is to counter-steer into the slide and gradually ease the throttle.
   - Keep the throttle on rather than lifting: "suddenly lifting off the gas … causes the car to suddenly regain traction and pendulum the car into the opposite direction".

### Where the game is wrong today

- **The game counter-steers for you.** A held side means "drift this way", and a hidden driver works the steering to hold a set angle. That's why nothing spins in normal play, and why holding never runs away. You never counter-steer yourself.
- **Every car corners on grip equally well.** Nothing reduces a front-drive car's front grip under power, or when it's asked for too much lock.
- **Letting go never lightens the rear.** In the game, letting go just straightens the car. There's no lift-off oversteer, and no pendulum when a drift is let go suddenly.

### The plan

The controls stay the same three things (hold a side, switch, let go), but they mean what they mean in a real car.

1. **Holding a side** steers that way with the throttle on. Holding longer turns the wheel further, up to the car's lock.
2. **The other side, while sliding, is counter-steer.** The front wheels turn against the slide and catch it, up to their lock. Holding the right amount keeps a drift going; too little and it spins; too much and it snaps back.
3. **Letting go is a lift.** The weight goes onto the nose and the rear goes light for a moment:
   - in a front-drive car this is how you start a slide;
   - in a rear-drive car let go mid-drift, grip comes back and it can pendulum the other way.
4. **The front tyres have a grip limit.** Past it, more steering gives less turn: understeer. A front-drive car's front grip is shared with putting the power down, so it pushes wide under throttle. A front-heavy car (Shelby) pushes on entry.
5. **The rear tyres under power.** Rear-drive power breaks them loose, more with a limited-slip differential and more power. Hold the throttle past the point the counter-steer can match and it spins. All-wheel drive pulls the front back into line instead (a stable, shallower slide).
6. **Nothing else changes in the physics:** weight, wheelbase, inertia, grip, the spin and the rollover are all the same model.

**What that gives each kind of car:**

| Kind of car | Entering a corner | Starting a slide | In the slide | The skill |
|---|---|---|---|---|
| Front-drive (Polo, Tiida) | Pushes wide when held | Let go (lift), or flick | Short and snappy; rotates fast, little to catch it with | Timing the lift and catching it |
| Old rear-drive, low power (Datsun) | Soft, slow | Flick (weight transfer works well on soft, low-power cars) | Floaty, dies for lack of power | Momentum |
| All-wheel drive (Evo, R34, Polestar) | Pushes on power | A hard flick | Stable, shallow, pulls itself straight | Commitment; very forgiving |
| Rear-drive, power (S14, Mustang, Shelby) | Turns in sharply | Easy: power does it | Long and deep; runs away and spins if held too long | Counter-steering on time |

**Why every car is still fun, and why the better ones look good:**
- Every car can drift, and the cheap ones teach the basics: lift, flick, catch.
- The better cars rotate the moment you ask and hold long, smoky slides. They're the ones a player watches and wants.
- They also bite back when held too long, so getting good at them feels earned.

### Choices for Raseel

1. **How much the game helps with counter-steer.**
   - **(a) None:** pure manual. The most real, and the hardest on a phone.
   - **(b) The caster's own pull:** a real car's front wheels turn into a slide by themselves when the driver lets the wheel go a little (caster). The car partly catches itself, and your counter-steer does the rest.
   - **(c) Per car:** road cars with stability control (Polo, Tiida, Polestar, maybe the Evo) get a little real electronic help; drift builds get none.

   Recommendation: (b), plus (c) for the road cars, because both are things real cars have.
2. **A short hint for new players** (lift to slide, tap the other side to catch). Later, as a suggestion only.

### How it would be tested

The bot is taught both techniques:
- for front-drive cars: hold, lift, catch;
- for rear-drive cars: power over and counter-steer.

It then measures, per car:
- how wide it runs on entry;
- how often it spins when held too long;
- how long a slide lasts with good counter-steer;
- that nothing turns faster than a real car can.

All test runs are muted.

### Built (2026-12-01)

- **The slide step** (`vehicles.gd slide_step`, with its state in `new_slide`):
  - **Holding a side** turns the wheel (further the longer it's held, 3/s) with the throttle on. The front tyres pull the nose in (`Sin`): weaker when they also drive the car or the nose is heavy, and past the tyres' peak more wheel pulls less.
  - **The other side, while sliding,** is counter-steer at the wheel's strength (gone past the lock), with the throttle eased to half.
  - **Letting go mid-slide** gives the caster's catch (0.6 of the counter-steer), throttle on.
  - **Letting go before sliding** (under 10°) is a lift: 0.35 s off the gas, weight onto the nose. The light rear steps out with the cornering load it had (`Kl`).
  - **A flick** (straight from one side to the other) lightens the rear too.
  - **Stability control** on the Polo, Tiida and Polestar brakes against slips past 17°.
- **Grip cornering** (`drift.gd _steer`) follows the wheel's angle through the tyres' curve. It's reduced by front-drive power (by 30%) and a heavy nose, so understeer comes from the car rather than a rule.
- **A lift really cuts the pull** for that moment; a turbo then spools back up.
- **Removed:** the hidden driver that held a set angle (the target, its spring, the throttle easing near the lock).

**Measured.** The model alone, at 17 m/s, with a bot driving like a player and reacting 0.15 s late:
- **Rear-drive with power, held into a turn:** the S14, Mustang and Shelby reach 45° after about 1.0 s and spin at 1.5–1.7 s.
- **The others held into a turn** never spin: the Polo and Tiida understeer at 2°, the Datsun reaches about 15°, the R34 about 18°, the Evo about 8° and the Polestar about 9°.
- **Front-drive lift:** snaps the back out to 34–36°, gone in 0.3–0.4 s.
- **Datsun and R34 lift:** about 20°. **Evo and Polestar lift:** about 11–12°.

On real roads, 30 s per car, muted, at 60 fps. Survival and distance are both from the same run:

| Car | Naive player (holds towards the road) | Skilled player (counter-steers, lets go, lifts) |
|---|---|---|
| Polo | understeers off at 21 s; 349 | full 30 s, slides 21–33°; 539 |
| Tiida | understeers off at 23 s; 414 | crashed at 4 s in one run (bot); 66 |
| Datsun | full 30 s, 2 spins; 379 | full 30 s; 658 |
| Evo | full 30 s, forgiving; 767 | 10 s (bot); 218 |
| S14 | spun, off at 6 s; 66 | full 30 s; 806 |
| R34 | 1 spin, off at 12 s; 191 | full 30 s; 781 |
| Mustang | 9 spins in 30 s; 85 | no spins, off at 12 s; 290 |
| Polestar | full 30 s, forgiving; 818 | off at 13 s (bot); 293 |
| Shelby | 10 spins in 30 s; 110 | no spins, rolled off at 14 s; 262 |

Most any car's heading changed in one frame: 0.09 rad (5°).

The Polo and Tiida rows were measured after easing the front-drive cornering loss to 30%; the other rows were run with it at 45%, which only affects the two front-drive cars.

### Round 2b (2026-12-01): the control is the player's below the limit

Raseel's feedback: even a light touch made the rear swing out on its own, so the control felt like the car's, not the player's.

**The causes:**
- The lift fired on every let-go, sized by how far the wheel was turned. The wheel turned 3/s, so a 0.3 s tap was already 90% lock.
- The turn-in torque and the power push stepped the rear out at any speed.
- The caster pulled even when the car wasn't sliding.

**The fix: the car only moves by itself near the tyres' limit.**
- **`load`** is the sideways pull as a share of the most the tyres can give. For a front-drive car it's the front tyres' own share, since they also put the power down.
  - The lift needs `load` past about 0.85.
  - The rear only steps out when its load plus its power use passes about 0.55, or the car is already sliding.
  - A flick needs real load.
  - The caster only acts on a real slide (8–25°).
- **The wheel turns at 1.5/s**, so a tap is a small steer.

**Measured.** After a tap then nothing (160 / 280 px/s, a 0.15 / 0.4 s tap):
- At 160, every car does nothing by itself; the S14, Mustang and Shelby move only 2–6° after the 0.4 s tap.
- At 280 with a 0.4 s steer:

| Car | Rear swings out by itself |
|---|---|
| Polo, Tiida | 0° |
| Evo, Polestar, R34, Datsun | 2–3° |
| S14, Mustang | 6–7° |
| Shelby | 9° |

Naive road bot, 30 s:
- Datsun, Evo, R34 and Polestar: the full 30 s.
- Polo and Tiida: understeer off at 7–9 s, still sliding 16–22° at the limit.
- S14, Mustang and Shelby: spin 3–4 times when held.

### Round 2c (2026-12-01): a slide is the player's to catch

Raseel's feedback: after an understeer and a let-go the rear broke loose, but then the car corrected itself and wiggled. The player starts counter-steering expecting a drift, but the car had already taken over.

**Changed:**
- **No caster pull and no stability control** (removed from the Polo, Tiida and Polestar; drifters switch it off).
- **Letting go** holds the wheel straight on a light throttle (0.3), so the driven front wheels no longer drag the car straight by themselves.
- **Once the rear breaks loose** (a lift, or past about 11°), it stays on its lower sliding grip (0.45 of its grip) until the slide has nearly stopped (under 3.4° and barely turning).
- **A counter-steer turns the wheel fast** (4/s; turning in stays at 1.5/s).

**Measured.** The Polo at 280, at its limit, let go (angle every 0.2 s):

| Then | Angle |
|---|---|
| Nothing | 2 → 20 → 46 → 55°, heading for a spin |
| A 0.3 s counter-steer | 43 → 36 → 18 → 2 → −8 → −11 → −4 → 0°: caught, a small overshoot, settles |
| A 1.3 s counter-steer | 43 → 34 → −7 → −35°: swung the other way |

- **Gentle taps** still do nothing by themselves in any car.
- **A player who never counter-steers** (the naive bot) now loses every car within 6–17 s, so the counter-steer is a skill every car needs.

## 10. What the game has now (2026-12-02): every car drifts, the tier decides how easy

Raseel's call: the realism wasn't fun. Every car must drift; dearer cars drift and control more easily; cheaper ones still drift, but take more skill, never to the point of frustration.

**Removed:**
- the tyre physics, understeer limits, lift-offs and the caster;
- counter-steer as a separate mechanic;
- stability control, spins, rollovers, the turbo spool and the weight-based swing.

**The drift (`vehicles.gd DRIFT`, `slide_step`):**
- Holding a side swings the car towards a drift angle, growing over 1.2 s and deepening if held on the same side.
- Letting go swings it back straight: a spring and a damper, nothing else.
- The angle is capped at 72°, so it never spins.

**The tier** is the car's place in `ORDER` (0 for the cheapest, the Polo; 1 for the dearest, the Shelby). It sets:

| | Cheapest (Polo) | Dearest (Shelby) |
|---|---|---|
| Spring | 15 | 26 |
| Damping ratio | 0.48 | 0.92 |
| Angle asked for | 30-46° | 34-52° |
| Line tightness | 0.88 | 1.08 |

- **A car's line also scales with its own speed** (`FLOW_TURN` × its pull / the Evo's), so a faster car holds the same road at its speed.
- **The speed band from before stays**, as do the new cars, the sounds and the classic mode's removal.

**Measured** (the model):
- Every car reaches 30° in 0.36-0.40 s.
- **Overshoot on a switch:** Polo 16°, Tiida 13°, Datsun 9°, Evo 7°, S14 4°, R34 2.5°, Mustang 1°, Polestar 0.4°, Shelby 0°.
- **Swing past straight on release:** Polo 8° down to Shelby 0°.
- **Speed a drift costs:** the same for every car (220, never below 140), as before; Raseel chose no per-car difference (2026-12-02).

**Road bot (holding towards the road, 30 s, muted):**
- Every car drifts at a typical 37-46° with no spins.
- All finish the 30 s. The Mustang only did so with the bot looking a little further ahead; with the shorter look-ahead it ran wide at 4 s, the bot's fault rather than the car's.
- Average speeds run from 144 (Polo) to 267 (Shelby).

## 11. How other games make cheap and top cars feel different (research, 2026-12-02)

1. **The starter car is forgiving, not hard.**
   - CarX's recommended starters (an AE86-style car) are "lightweight and balanced… incredibly forgiving".
   - Forza Horizon 6 makes the Silvia, one of its starting cars, the best beginner drift car.
   - Drift Hunters starts you in a free AE86.

   What a cheap car lacks is power: shorter, slower drifts and fewer points. Its handling isn't harder.
2. **Better is mostly bought as upgrades on the car you have.**
   - Drift Hunters has four tiers each of engine, turbo, gearbox and weight, plus wheel offset (track width, for stability).
   - CarX upgrades power and handling, and handling upgrades take out body roll.
   - Need for Speed Heat and Unbound have parts and a drift-to-grip slider.
   - Forza uses drift suspension for more steering angle.

   Progression is felt as the car you know getting stronger.
3. **Stats and labels say how hard a car is.**
   - Need for Speed: The Run labels each car from "Easy Handling" to "Very Difficult Handling", with tiers as well.
   - Unbound puts cars in five tiers by speed, acceleration, grip and drifting.
4. **Trade-offs rather than a ladder.**
   - Kart racers trade top speed for acceleration, and weight for turning (heavier turns wider but builds drift boost faster).
   - Beach Buggy Racing 2's developers warned that some cars were "too overpowered" and "too many felt similar".
5. **Drive layout shapes the drift, but every car can drift.** Need for Speed Heat says all cars can be "capable drift machines", but the angles reached and how you control them depend on the driven wheels.
6. **The simplest mobile games barely separate cars.** Drift Max Pro has one-click drifting and no upgrades; cars differ mostly in speed and look.
7. **Predictability.** F1 24's designers want players to "know exactly what that car is going to do". Arcade handling makes slides easier to catch than a sim.

**What fits Doodle Drift (ideas only):**
- **Today's tiers** already follow the arcade pattern: every car drifts, and dearer cars are steadier (less overshoot) and deeper.
- **(a) A handling label in the studio** ("easy", "lively", "tricky"), so the difference is told as well as felt (point 3).
- **(b) Give each car an identity**, a strength and a weakness, not just a rung on a ladder (point 4). For example:
  - Polo: nimble but bouncy;
  - Polestar: very steady but a wide line;
  - Shelby: deepest angles but the slowest to settle.
- **(c) Upgrades later** (power, angle kit, weight) on the car you own, as Drift Hunters and CarX do (point 2): progression without buying a new car.
- **(d) Score scales with speed and angle,** so a stronger car earns more for the same drift. The game already does this through speed (point 1).

**Sources:**
- CarX: [Drifted: best beginner cars](https://drifted.com/best-beginner-cars-carx-drift-racing-online), [Racinggames.gg: getting started](https://racinggames.gg/article/getting-started-with-carx-drift-racing-online), [Pocket Gamer: CarX 2 tuning](https://www.pocketgamer.com/carx-drift-racing-2/carx-drift-racing-2-tuning-guide/)
- Drift Hunters: [2024](https://www.drifted.com/drift-hunters-2024/), [2025](https://www.drifted.com/drift-hunters-2025/), [tuning](https://www.drifted.com/drift-hunters-tuning)
- Drift Max Pro: [Drifted](https://www.drifted.com/drift-max-pro/). Hashiriya Drifter: [Steam](https://store.steampowered.com/app/1336560)
- Forza: [Pro Game Guides: FH5](https://progameguides.com/forza-horizon-5/how-to-drift-in-forza-horizon-5-tips-car-choice-and-tuning/), [inkl: FH6 drift cars](https://www.inkl.com/news/best-drift-cars-in-forza-horizon-6), [Noobfeed: FH6 drift build](https://noobfeed.com/articles/forza-horizon-6-build-drift-car)
- Need for Speed: [EA: Heat handling model](https://ea.com/games/need-for-speed/need-for-speed-heat/news/under-the-hood-the-handling-model), [EA: handling tuning](https://www.ea.com/en-gb/news/handling-tuning), [NFS The Run cars](https://nfs.fandom.com/wiki/Need_for_Speed:_The_Run/Cars), [Gamepressure: Unbound](https://www.gamepressure.com/need-for-speed-unbound/handling-tuning-and-drifting/zd10705)
- Design: [Game Design Skills: racing](https://gamedesignskills.com/game-design/racing/), [Kart Krew manual](https://kartkrew.org/rr-manual/manual/charsel), [Vector Unit: BBR2 tuning](https://www.vectorunit.com/blog-posts/2019/10/3/new-car-tuning-in-bbr2-v15), [SI: F1 24 handling](https://www.si.com/fannation/racing/f1briefings/news/f1-24-creative-director-reveals-philosophy-around-handling-model-01hyvhn4kvt1)

## 12. Car identities (built 2026-12-02)

Each car keeps its tier (cheaper cars overshoot more) and adds one strength and one weakness (`Vehicles.IDENTITY`). Its note at the meet and in the studio (`ABOUT`) now says them.

| Car | Strength | Weakness | Measured |
|---|---|---|---|
| Polo | quick to flick | bouncy | 30° in 0.49 s; overshoots 19° on a switch |
| Tiida | calm | lazy, wide line | 0.65 s; 7° overshoot; line 0.99 |
| Datsun | big floaty angles | slow to settle | holds 54°; 16° overshoot |
| Evo | tight precise line | shallow drift | line 1.39; holds 45° |
| S14 | quick and deep | a little lively | 0.44 s; holds 54°; 10° overshoot |
| R34 | very steady, tight line | slow to change sides | 1° overshoot; line 1.45; 0.61 s |
| Mustang | huge angles | slow to switch | holds 58° |
| Polestar | rock steady | widest line | 0° overshoot; line 1.36 (the top cars' lowest) |
| Shelby | deepest, quickest | a touch of overshoot | holds 61°; 0.38 s; 3° overshoot |

- **Speed a drift costs:** the same for every car.
- **Road bot (30 s, muted):** every car finishes, drifting at a typical 39-46°.
