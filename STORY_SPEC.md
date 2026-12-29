# Back to B.A.S.I.C. - Story Expansion Spec (Canon v4)

> Locked implementation contract for branch `feat/story-expansion` (branched from `master` at `706ca0f`).
> Source of truth: Canon v4 (`story_bible_final.md`), synthesized against `master` (`706ca0f`) and The Salehs' original design PDF (`Copy_20of_20THE_20SALEHS_20SKSers.pdf.pdf`).
> **All in-game copy in this document is strictly ASCII-safe.**

---

## 1. Canon v4 Narrative (Part II, Sections 1-7)

### 1.1 Core Premise, Acronym & Tone Rules

- **Canon Acronym:** `B.A.S.I.C.` = **`Big And Serious Important Company`** (The Salehs' PDF, p. 1).
  - Three broke friends wrote a tiny, fast, 140-line local utility (`v0.9`) in a cramped garage and ironically titled `README.txt` `"Big And Serious Important Company."` When VC money poured in, the suits took the joke 100% literally, bolted it onto a 30-story skyscraper, and buried `v0.9` under decks, fake charts, and recurring syncs.
- **Narration Voice (Locked):** **NO chatty Foddian / *Stanley Parable* narrator** (retired from an earlier prototype in PDF p. 1). Preserve the live game's crisp, dry, *Undertale*-style empty-speaker environmental voice (`{"speaker": "", "text": "..."}`).
- **Tone Curve (*Undertale* Blend):**
  - **Acts I & II (`Outside` -> `Fl 15`):** Dry, snappy corporate satire and workplace slapstick.
  - **Act III Pre-Climax (`Fl 22 Legacy Systems` -> `Fl 29 Glass Boardroom`):** One brief, sincere emotional breather with small domestic traces - honoring the lost garage friendship without melodrama.
  - **Act III Climax (`Fl 30 C.E.O.` -> `EndingChoice` -> `Credits`):** Snaps straight back into absurd comedy (cardboard cutout + resort Zoom call), paying off both humor and heart across the endings.
- **The Absurdism Rule:** Resolve real timeline/plot seams cleanly (1-week badge delay, `keycard_2` behind Sara's lanyard, 6-month C.E.O. absence). **Never over-explain pure physical comedy gags** (Lobby BitCoin display case, Janitor's `SAPU JAGAT` mop wave, Intern Sam forfeiting on sight) - dry one-line winks at most.

### 1.2 Locked Chronology & Continuity Ledger

| Day Stamp | Event |
|---|---|
| **Year 0 (The Garage)** | You (Builder), **Devon** (Pitch), and **Maya** (Ops/Systems) ship `v0.9` (140 lines, actually works) with the ironic `"Big And Serious Important Company"` README. |
| **Years 1-2 (The Tower)** | VCs take the joke literally, build a 30-story glass tower, replace shipping with dashboards and syncs, and bury `v0.9`. |
| **Day -182 (~6 Months Ago)** | Real usage stalls. Panicking from shame, Devon flees to a resort, flips on **"Auto-Approve Cost-Cutting / Restructuring"**, and stops coming in. |
| **Day -8 (Last Monday, 11:30 PM)** | Majority investor **The Stakeholder** (`51%`) runs an internal audit: `0` real external paying customers. |
| **Day -7 (Last Tuesday, 9:01 AM)** | Emergency Fl 29 vote: **The Stakeholder** votes `YES (51% majority)`; **Devon's** auto-reply stamps `YES (AUTO-APPROVED - OOO Day 182)`; **Maya** votes `NO` (unfireable because payroll still runs off a cron job under her desk -> exiled to unlisted **Fl 22**). **Finance Guy** forges your severance while you fix servers. Your keycard is snapped in three (`Manager`, `Finance Guy`, and `keycard_2` slipped secretly behind **Intern Sara's** lanyard sleeve by Maya before shift). Maya jams **Fl 8 Mailroom** with 400 bogus badge-wipe tickets for the Lobby plastic fish to stall your badge revocation. |
| **Day 0 (Today - Tuesday, 1 Week Later, 7:45 AM)** | IT finally clears Toby's week-long Fl 8 jam. HR sends `'Code Red: Unapproved Common Sense'` to `Front Desk (General)`. You walk up carrying your cardboard box. |

### 1.3 Verified Canon Reconciliation

| Repo / PDF Source | What It Says | How Canon v4 Fits It |
|---|---|---|
| `scripts/intro_cutscene.gd:9-15` | Three friends, fired Tuesday, `"1 WEEK LATER"` | Locked Day `-7` -> Day `0` (exactly 7 days via Fl 8 jam). |
| `scenes/Rooms/Outside.tscn:995-1002` | Badge scrubbed `"this morning"`; `"didn't even put your name on the memo!"` | `memo_carl_code_red` delivered `7 days late` at `7:45 AM`, addressed `To: Front Desk (General)`. |
| `scenes/Rooms/Lobby.tscn:470` | Plastic fish in lobby aquarium for `"budget synergy"` | Maya clogged Fl 8 with 400 bogus badge-wipe tickets for the **Lobby plastic fish**. |
| `scripts/BitcoinRock.gd:6` | `"A single BitCoin sits in a locked display case... CORPORATE ART."` | `memo_fund_customers` flags `'Lobby Display Case (1x BitCoin, Corporate Art), $400,000.00.'` |
| `scenes/Rooms/Office_Cubicles.tscn:173` & `scripts/BossBattle.gd:612` | Sara: `"not paid enough for this."` Sam: `"I'm going on lunch."` (PDF p. 6 has `"getting paid??"`) | Core scripts untouched; `memo_sara_equity` resolves PDF p. 6's paid-intern gag as an HR onboarding-template typo. |
| `scenes/Rooms/Office_Cubicles.tscn:1252-1254` | `RegularDude3` already says `"Go kick the C.E.O. off his Zoom call."` | Real protected Fl 30 surprise is **the cardboard cutout behind an empty-chair laptop**; Fl 29 stays completely clean of Zoom/laptop/cardboard/beach/resort/sunscreen hints. |
| `scripts/SaraLanyardScene.gd:78` | Snapped piece tucked behind Sara's ID sleeve | Maya slipped `keycard_2` in before Sara's shift without telling her: *"HR never checks an unpaid intern."* |
| `scenes/Rooms/FUND_office.tscn:463-468` & `scenes/Rooms/ManagerRoom.tscn:281` | Forged severance, 0 real customers, C.E.O. absent 6 months, Fl 30 door shut | Day `-182` flight + Day `-8` Stakeholder audit + Day `-7` forged severance + Manager calendar smokescreen. |
| `scenes/Rooms/CEORoom.tscn:599-605` | `"Remember our garage days?"`, `"Tools don't scale, buddy!"`, `"OFF-SITE SANCTUARY"` | Devon's tragicomic sellout arc + Salehs PDF p. 16 beach/cardboard/garage ending comic. |

### 1.4 Cast Bible

#### Founders & New Characters
- **Founder #1 - You (Unnamed / `"founder"`):** Wrote `v0.9`; kept asking what B.A.S.I.C. actually does. Quiet in the overworld, dryly sharp (or brutal) in battle `TALK` prompts and choice menus.
- **Founder #2 - Devon (Remote Zoom C.E.O., Fl 30):** **Tragicomic sellout.** Never set out to betray you - swore he would play the suit game *just long enough* to keep the garage funded forever. One pitch deck became a skyscraper; zero users turned pride into panic. By Month 6 he couldn't face either of you, so he fled to a resort behind Auto-Approve while letting Finance Guy keep his hands "clean."
- **Founder #3 - Maya (Ops/Systems Co-Founder, Fl 22 Legacy Systems):** Voted `NO` on Tuesday in cheap garage red marker. HR couldn't fire her because payroll still runs off a **cron job under her desk**, so they banished her to unlisted Fl 22. Jammed Fl 8 with plastic-fish tickets to buy you a week, hid `keycard_2` behind Sara's lanyard, and still keeps Devon's chipped mug on the shelf.
- **Toby (Mailroom Clerk, Fl 8):** Deadpan, deeply unhurried clerk who noticed the 400 bogus tickets and casually dragged his feet until making tea.
- **The Stakeholder (Shadow Presence - Future Optional Boss #7):** Faceless `51%` majority investor. Zero combat in this expansion; felt via Monday's audit, the embossed cream card on Fl 29, and the post-credits calendar invite.

#### Existing Cast Continuity
- **Carl (Security Guard, Outside):** Good-natured guy enforcing an unnamed `'Code Red'` email delivered 7 days late (`Outside.tscn:1002`).
- **The Janitor (Fl 1 Lobby):** Unexplained custodian-sage wielding `SAPU JAGAT`. Unlocks the building's fast-travel `Lift` post-encounter.
- **Intern Sara & Intern Sam (Fl 15 Cubicles):** Sara keeps her live `"not paid enough"` defeat line (`Office_Cubicles.tscn:173`); Sam keeps his lunch-break forfeit (`BossBattle.gd:612`). Their PDF p. 6 pay gag lands via `memo_sara_equity`.
- **BitCoin Guy (Fl 15 Cubicles):** Still swinging a spare pickaxe at his desk plant (`Office_Cubicles.tscn:1216`). Pure absurdism.
- **Finance Guy (Fl 15 F.U.N.D.):** Fourteen Excel monitors, zero real customers, forged your severance to survive Monday's audit.
- **Manager (Fl 15 M.G.M.T.):** Keeps everyone buried in 4pm syncs so nobody discovers Fl 30's door hasn't opened in six months.

### 1.5 Act-by-Act Room Flow & Exact Playable Copy (ASCII-Safe)

```mermaid
flowchart TD
    OUT["Outside (Street - Carl)"] --> LOB["Fl 1 Lobby (Janitor + Lift Unlocks)"]
    LOB -->|"Stairs 2->8 (FL 8)"| MAIL["Fl 8 Mailroom (Toby + Jammed Shredder)"]
    MAIL -->|"Stairs 9->15"| CUB["Fl 15 Office Cubicles (Sara, Sam, BitCoin Guy, Coffee)"]
    CUB -->|"physical_bitcoin"| FUND["F.U.N.D. Office (Finance Guy + PaperShredder Memo)"]
    CUB -->|"oat latte"| MGMT["M.G.M.T. Office (Manager + Printer Memo)"]
    CUB -->|"fixed_keycard (16->22)"| LEG["Fl 22 Legacy Systems (Maya + USB + French Press)"]
    LEG -->|"Stairs 23->29"| BRD["Fl 29 Glass Boardroom (4 Chairs, Zero Combat)"]
    BRD -->|"29->30"| CEO["Fl 30 C.E.O. Penthouse (Cardboard / Zoom C.E.O.)"]
    CEO -->|"victory_scene"| END["EndingChoice.tscn"]
    END --> CRED["Credits.tscn (+ Stakeholder Stinger)"]
```

#### Act I - The Re-Entry (`Outside` -> `Fl 1 Lobby` -> NEW `Mailroom.tscn` Fl 8)
- **`Outside.tscn:869` (`SecurityBooth`):** Inspectable for `memo_carl_code_red` (zero risk of being swept past by the Janitor's wave).
- **`Lobby.tscn` (`Lift`):** Unlocks `Elevator.gd` post-Janitor (visited floors only; Fl 30 gated on `has_fixed_keycard`; label `"Fl 1 - Lobby (Still Wet)"`).
- **NEW `scenes/Rooms/Mailroom.tscn` (Fl 8 - `<60s` brisk stop, zero fetch quests):**
  - **Toby - First Talk:**
    ```text
    Toby: Cardboard box, empty lanyard, dead eyes. You're the founder.
    Toby: Yeah, HR sent your badge-wipe ticket last Tuesday.
    Toby: Right after the meeting, someone fed 400 fake badge-wipe tickets for the Lobby plastic fish into my shredder.
    Toby: I meant to clear it Wednesday. And Thursday. Then I made tea.
    Toby: IT finally forced the jam at 7:45 this morning. Enjoy your bonus week of hallway privileges.
    ```
  - **Toby - Repeat Talk:**
    ```text
    Toby: If you're looking for the HR rep, she quit by BCC.
    Toby: Try the shredder if you want the receipt. Don't lose a finger - paperwork on that takes two weeks.
    ```
  - **Optional Jammed Shredder (`<=15s`, 3 sticky-note chutes):**
    - Chute 1: `"Confetti. Still smells like somebody's notice period."`
    - Chute 2: `"Half a receipt for 'Team-Building Tacos (Qty: 1).' Expense rejected."`
    - Chute 3: `"You tug a crinkled slip free. Behind it sits a torn yellow post-it: 'F22 - LEGACY. Bring patience. -M'"` (unlocks `memo_tuesday_auto`).
  - **Optional HR Complaint Box (Deadpan Fake Choice - zero `Q5` reuse):**
    - Prompt: `"A brass slot labeled: ANONYMOUS HR COMPLAINTS. The chute goes straight into the shredder."`
    - Choices: `[File Complaint]` / `[File Complaint (Urgent)]` -> `"Your feedback is very important to us. It is now mulch."`
    - Repeat inspect: `"Still listening. Still chewing."`

#### Act II - The Hollow Middle (`Office_Cubicles` -> `FUND_office` -> `ManagerRoom`, Fl 15)
- All existing bosses, puzzles (`physical_bitcoin`, oat latte, 3 keycard pieces + tape gun), and Intern Sam's forfeit remain untouched.
- Exact 3 email node pins: `Office_Cubicles.tscn:322` (`OfficePrinter3` -> `memo_sara_equity`), `FUND_office.tscn:414` (`PaperShredder` -> `memo_fund_customers`), `ManagerRoom.tscn:201` (`OfficePrinter` -> `memo_mgmt_sync`).
- **TRAP WARNING:** Do **NOT** hook any shredder memo to `Office_Cubicles.tscn:357` (`OfficeShredder2`) - it is a misnamed sparkling-water vending machine (`"7 bucks for sparkling water..."`).
- All Coffee Stations heal HP and log a `"Coffee Break"` save (`user://save.json`): `"You logged a Coffee Break. (Progress saved - HR won't pay for it.)"`

#### Act III - The Quiet Before the Zoom (`LegacyServerRoom` Fl 22 -> `AbandonedBoardroom` Fl 29 -> `CEORoom` Fl 30 -> `EndingChoice`)

##### NEW `scenes/Rooms/LegacyServerRoom.tscn` (Fl 22 - Legacy Systems, BGM: `A Lonely Cherry Tree`)
- **Maya - Reputation-Reactive Openers (3 states):**
  - **`Empathetic (Safe)`:**
    ```text
    Maya: Wait. You talked Carl into a break AND kept Finance Guy breathing?
    Maya: Hate to admit it, but I missed having someone up there who remembers people's names.
    ```
  - **`Menace (Spicy)`:**
    ```text
    Maya: Manager just declined her own 1-on-1s and Finance Guy listed his monitors as emotional support assets.
    Maya: ...Good to see you kept your touch.
    ```
  - **`HR-Neutral`:**
    ```text
    Maya: Nobody upstairs can agree if you gave them a pep talk or a threat. Half of HR is still staring at a blank form.
    Maya: Honestly? Impressive.
    ```
- **Maya - Core Beat:**
  ```text
  Maya: Sit down a second. My back hurts from carrying a 30-story building on a beige mini-PC.
  Maya: I voted NO last Tuesday. They tried firing me too - turns out payroll still runs off a cron job under my desk.
  Maya: So they shoved me onto an unlisted floor and hoped I'd get bored.
  Maya: I jammed Floor 8 with fish tickets to buy you a week, and slipped your third keycard piece behind Sara's lanyard before her shift. HR never checks an unpaid intern.
  Maya: ...And before you ask: yes, I'm still furious at Devon. Mostly I'm just sad he stopped calling.
  ```
- **Garage PC:** Unlocks `memo_garage_readme` + optional linear-filtered `res://assets/intro/panel_1_garage.jpg` inspect popup (`"Three kids. One extension cord. Too much instant ramen."`).
- **Devon's Chipped Mug Prop:** `"Devon's old mug. Still on the shelf. Nobody threw it away."`
- **Optional Backup USB (`ask_choice` - zero ending lock-outs):**
  - Prompt: `"Maya slides a chipped flash drive across the desk. 'v0.9. 140 lines. Zero dashboards. Want it?'"`
  - `[Take the Backup USB]` (`srv_maya_usb_taken = true`):
    ```text
    Maya: Keep it away from anything with a slide deck installed.
    Maya: If you plug it in upstairs, maybe it remembers what this place was supposed to be.
    ```
  - `[Leave it safe here]`:
    ```text
    Maya: Fair. Safer taped under my desk with payroll anyway.
    Maya: Go get our stupid little company back.
    ```
- **Maya's French Press (`CoffeeStation` + `has_coffee_thermos = true` + `srv_extra_espresso` -> `coffee_sips_left = 3`):**
  - First use:
    ```text
    You pour a mug from Maya's French press. Actual coffee. No burnt foam. No loyalty points.
    HP restored! (+1 Extra Espresso Shot: Thermos now holds 3 sips per fight!)
    Maya: Don't tell Floor 15. They'll put a subscription on it.
    You logged a Coffee Break. (Progress saved - HR won't pay for it.)
    ```
  - Repeat use:
    ```text
    Still warm. Maya even rinsed the mug.
    HP restored! You logged a Coffee Break. (Progress saved - HR won't pay for it.)
    ```

##### NEW `scenes/Rooms/AbandonedBoardroom.tscn` (Fl 29 - Glass Boardroom, BGM: `Chopsticks`, zero combat)
> **Fl 29 Spoiler Guardrail:** Zero mention of cardboard cutouts, open laptops, Zoom, beaches, resorts, or sunscreen on Floor 29. (`Office_Cubicles.tscn:1254` already hints at a `"Zoom call"`, so keeping Fl 29 spotless protects the emotional silence and saves the cardboard cutout behind an empty-chair laptop for Fl 30.)

- **Chair 1 - Gold-Trimmed (`THE STAKEHOLDER`):**
  ```text
  Ice cold. One heavy cream card rests dead-center on the leather.
  Embossed in gold: "VOTE: YES (51% majority). External users: 0. Next review pending."
  No signature. Not even a smudge.
  ```
- **Chair 2 - Corner Chair (`DEVON`):**
  ```text
  Still angled slightly toward your seat. A stiff printed email lies squared on the blotter.
  "VOTE: YES (AUTO-APPROVED). Out of Office - Day 182. Not reading replies."
  Beside the armrest, an old garage-era mug left a pale ring in the dust.
  ```
- **Chair 3 - Your Chair (`FOUNDER`):**
  ```text
  Still pushed back crooked, right where you stood up to fix a server last Tuesday.
  Your coffee mug is still here, half full. Someone slapped a tidy white label over your nameplate: "HOT DESK - OPEN."
  ```
- **Chair 4 - Side Chair (`MAYA`):**
  ```text
  A single ballot card sits unshredded: "NO." Written in the cheap red marker from the garage.
  Someone stamped the margin: "UNFIREABLE (SEE: PAYROLL). MOVE -> FL 22."
  ```
- **Potted Ficus:** `"Real leaves. Quietly alive. Highest retention rate on the 29th floor."`
- **Fl 30 Door Plaque:** `"FLOOR 30 - EXECUTIVE SUITE. It smells like recycled air and nobody."`

##### `CEORoom.tscn` (Fl 30) -> NEW `EndingChoice.tscn`
- Existing C.E.O. boss fight plays unchanged. Victory transitions directly to `res://scenes/EndingChoice.tscn`.

### 1.6 All 6 Leaked Emails (`INBOX 0/6`, Render in `PixAntiqua.ttf`, ASCII-Safe)

| # | Flag ID | Exact Repo Node | `title` | `meta` | `body` (verbatim ASCII) |
|---|---|---|---|---|---|
| 1 | `memo_carl_code_red` | `scenes/Rooms/Outside.tscn:869` `SecurityBooth` | `Code Red - Unapproved Common Sense` | `Day 0, 7:45 AM \| From: HR Automation \| To: Front Desk (General)` | `From: HR Automation \| Sent: Day -7 (Delivered 7 days late - Mailroom jam) \| To: Front Desk (General). Revoke Co-Founder badge #001 on sight. Facilities note: Lobby Sector A remains under active SAPU JAGAT wet-floor alert. [Margin note in pen: "Didn't even put my name on it." -C]` |
| 2 | `memo_tuesday_auto` | `scenes/Rooms/Mailroom.tscn` Jammed Shredder | `RE: Tuesday Restructuring Vote` | `Day -7, 9:01 AM \| From: Devon (Auto-Reply)` | `From: Devon (Auto-Reply) \| Status: Out of Office (Day 182). Thanks for reaching out! I am pursuing deep asynchronous alignment off-site. All restructuring and offboarding tickets are AUTO-APPROVED. Please do not read this twice.` |
| 3 | `memo_sara_equity` | `scenes/Rooms/Office_Cubicles.tscn:322` `OfficePrinter3` (**avoid `OfficeShredder2` at L357!**) | `Re: Re: Intern Pay Typo` | `Day -7 \| From: HR Ops` | `From: HR Ops \| Template v2 accidentally checked 'PAID' on Intern Sam ($0.01/hr + bus pass + iced coffee). Intern Sara remains on 'Founder Proximity.' Fixing the checkbox requires 3 VP approvals, so please pretend Sam is just 'not paid enough for this.'` |
| 4 | `memo_fund_customers` | `scenes/Rooms/FUND_office.tscn:414` `PaperShredder` | `Monday Audit - Real Revenue Check` | `Day -8, 11:30 PM \| From: The Stakeholder` | `From: The Stakeholder \| Paying external customers: 0. Internal self-purchases do not count. Unexplained line item: 'Asset #004 - Lobby Display Case (1x BitCoin, Corporate Art), $400,000.00.' Resolve before next vote.` |
| 5 | `memo_mgmt_sync` | `scenes/Rooms/ManagerRoom.tscn:201` `OfficePrinter` | `Recurring Hold - DO NOT DECLINE` | `Day -14 \| From: Manager \| To: All-Staff (BCC: Self)` | `From: Manager \| To: All-Staff (BCC: Self). Extend 4pm alignment syncs through 2028. Nobody has opened Floor 30 in six months, and idle staff ask awkward questions.` |
| 6 | `memo_garage_readme` | `scenes/Rooms/LegacyServerRoom.tscn` Garage PC | `README.txt (v0.9 - DO NOT RENAME)` | `Year 0 - 2:14 AM \| Garage Archive` | `B.A.S.I.C. ('Big And Serious Important Company') - 140 lines by You, Devon, and Maya. Runs local, loads fast, breaks rarely. TODO: change the joke name before anyone in a fleece vest reads this.` |

*(In GDScript `MEMO_DATA`, drop markdown escapes so `|` is a plain ASCII pipe character.)*

### 1.7 The 3 Endings, Reputation Matrix, Epilogue Roll Call & Post-Credits Stinger

#### Reputation Rules (Flavor Only - Zero Ending Lock-Outs)
Persisted in `scripts/BossBattle.gd:1636` on **real boss wins only** (skip `""`, `"Janitor"`, `undodgeable`, and `forfeit_immediately` `Intern Sam`):
- **`Empathetic (Safe)`:** `total_safe_talks > total_spicy_talks`
- **`Menace (Spicy)`:** `total_spicy_talks > total_safe_talks`
- **`HR-Neutral`:** `total_safe_talks == total_spicy_talks` (including `0/0` runs)

#### Choice Prompt (`EndingChoice.tscn`)
- Header: `"The call is over. The chair is empty. What now?"`
- Options: `[1] BACK TO B.A.S.I.C.` / `[2] HOSTILE REBRAND` / `[3] THE NEW CARDBOARD`
- Art cards (`TEXTURE_FILTER_LINEAR`):
  - Ending 1 (`"rebuild"`): `res://assets/intro/panel_1_garage.jpg`
  - Ending 2 (`"rebrand"`): `res://assets/intro/panel_2_tower.jpg`
  - Ending 3 (`"cardboard"`): `res://assets/sprites/CEO-cardboard.png`

*(All 3 Credits subtitles avoid `Early GameBoy.ttf`'s 11 missing glyphs: `/ $ % & # + @ _ = { }`.)*

#### Ending 1: `BACK TO B.A.S.I.C.` (`selected_ending = "rebuild"`)
```text
Beat 1: You slam Devon's laptop shut. Somewhere far away, a Zoom chime dies mid-sentence.
Beat 2: On a sunny beach, a sunburned co-founder stares at a frozen window: 'Host removed you from the company.'
Beat 3: You slide the cardboard cutout out the 30th-floor window. It glides majestically into a dumpster.
Beat 4 (USB = Yes / True Rebuild): One click restores v0.9 from Maya's drive. No charts. No pop-ups. Just a fast little tool that works. Weeks later, Devon shows up in a faded hoodie carrying a box of cables and zero excuses.
Beat 4 (USB = No / Scrappy Rebuild): No backup drive - just a whiteboard, two mugs, and your memory. Three ugly nights and one bad typo. Still beats a single slide deck.
Rep [Safe]: Even Carl brings donuts to the garage launch.
Rep [Spicy]: Finance Guy still flinches when anyone says 'audit.'
Rep [HR-Neutral]: Nobody in the lobby cries. Honestly, healthy.
```
- **Credits Subtitle:** **`"YOU BUILT IT. IT RUNS AGAIN."`**

#### Ending 2: `HOSTILE REBRAND` (`selected_ending = "rebrand"`)
```text
Beat 1: Not spite - clean demolition so nobody else gets crushed under slide decks. You list all fourteen neon Excel monitors and the shark-free aquarium online. Proceeds cover intern back-pay in full.
Beat 2: You unplug the hype servers, dump the empty slide decks onto a public link, and cancel every recurring 4pm sync in the building.
Beat 3: On a sunny beach, Devon keeps tapping Refresh. His screen shows one sentence: 'Meeting ended. Building sold.'
USB [Yes]: You open-source v0.9 for free with the license text: 'Don't sell this to suits.'
USB [No]: You just publish the raw Monday audit PDF and let the internet handle the rest.
Rep [Safe]: You leave Carl the good chair on the way out.
Rep [Spicy]: You CC the Manager on the receipt. Twice.
Rep [HR-Neutral]: You turn off the lights on Floor 30 and lock up neatly.
```
- **Credits Subtitle:** **`"SYNERGY LIQUIDATED. NO REFUNDS."`**

#### Ending 3: `THE NEW CARDBOARD` (`selected_ending = "cardboard"`)
```text
Beat 1: You exhale. Sit down in the leather chair. It really is comfortable.
Beat 2: You leave Auto-Approve turned ON and book a flight with the same view Devon had.
Beat 3 (1 WEEK LATER): A second cardboard cutout stands behind the desk. Down on the sidewalk, a newly fired junior dev grips a cardboard box and glares straight up.
USB [Yes]: You drop Maya's backup drive under your iced coffee. It makes an okay coaster. Sticky note beside it: "Kept your mug clean. You kept the chair."
USB [No]: Down on Floor 22, Maya powers off her lamp and leaves one note on the lobby door: "Guess the name really stuck. Don't call when the Wi-Fi drops."
Rep [Safe]: At least you gave Carl Fridays off first.
Rep [Spicy]: You left HR a one-line memo: 'My turn.'
Rep [HR-Neutral]: Nobody even noticed the swap for four days.
```
- **Credits Subtitle:** **`"OUT OF OFFICE. DO NOT REPLY."`**

#### Full 9-Character "Where Are They Now?" Epilogue Roll Call

| Character | Ending 1: `BACK TO B.A.S.I.C.` | Ending 2: `HOSTILE REBRAND` | Ending 3: `THE NEW CARDBOARD` |
|---|---|---|---|
| **Carl** | Finally eats a warm donut on a paid weekend. | Keeps the tactical-grade flashlight. Opens a bakery kiosk. | Still reading Code Red emails one week late. |
| **The Janitor** | Floor stays wet. Gets promoted to Head of Gravity. | Leases the wet Lobby as a splash zone. Still blocks the Lift. | Guards the Lift from the next kid holding a box. |
| **Intern Sara & Sam** | Real paychecks, matching badges, zero oat-latte runs. | Buy a cafe with aquarium money. Oat milk is banned. | Still comparing lanyards. Sara is still waiting on that LinkedIn endorsement. |
| **BitCoin Guy** | Switched to normal gravel. Happiest he's ever been. | Bought his own desk plant at auction. Still swinging. | Found tutorial #4. Now mining the breakroom tile. |
| **Finance Guy** | One normal monitor. One honest tab. Sleeps eight hours. | Runs a livestream yelling at real grocery prices. | Already pre-drafting your successor's severance memo. |
| **Manager** | Sent a two-sentence email and survived. | Hosts a mandatory 3-hour webinar on why meetings are bad. | Scheduled a 4pm sync to welcome the new cutout. |
| **Toby** | Cleared the shredder and took his first nap since Tuesday. | Converted the Complaint Box into a paper-shredding cat bed. | Got your own badge-wipe ticket. He'll clear it next Tuesday. |
| **Maya** | Back upstairs running real boxes - no basement lamp. | Turned v0.9 into a weird free tool nobody can buy. | Left one note on Fl 22 and unplugged the terminal. |
| **Devon** | Back in a sunburned hoodie, answering help-desk tickets. | Still refreshing 'Meeting ended. Building sold.' | One deck chair over. Two sunglasses. Zero words. |

#### Post-Credits Stinger (`The Stakeholder` - Boss #7 Seed)
Shown silently after **The Salehs** credits scroll (strictly ASCII & `Early GameBoy.ttf`-safe):
```text
1 NEW CALENDAR INVITE
"Q5 Board Review (Mandatory - Camera ON)"
Organizer: THE STAKEHOLDER
Decline button: REMOVED
```
Quiet empty-speaker whisper underneath:
```text
Wait... there's a Floor 31 button.
```

---

## 2. Hard Fixed Anchors (ZERO MODIFICATIONS ALLOWED)

The following files and contracts MUST NOT be modified on `feat/story-expansion`:

1. `scripts/intro_cutscene.gd` (especially lines 8-15: 3 friends, fired Tuesday, `"1 WEEK LATER"`).
2. `scripts/BossAttacks.gd` (`arm_count == 40` facade match block).
3. All `scripts/attacks/*.gd` (`attack_helpers.gd`, `ceo_attacks.gd`, `finance_attacks.gd`, `guard_attacks.gd`, `intern_attacks.gd`, `manager_attacks.gd`).
4. All 6 existing boss stats, attack lists, and dialogue lines inside existing room `.tscn` files (`Outside.tscn`, `Lobby.tscn`, `Office_Cubicles.tscn`, `FUND_office.tscn`, `ManagerRoom.tscn`, `CEORoom.tscn`). Only non-boss hooks, door/stair targets, `Lift`, `victory_scene`, and spawn markers change in Wave 2.

---

## 3. Font & Asset Hygiene

1. **Strict ASCII Only:** All in-game strings must use pure ASCII (`-`, `->`, `...`, straight quotes `'` / `"`). **NO** em dashes, en dashes, curly quotes, Unicode ellipses, Unicode arrows, or Unicode bullets.
2. **Font Glyph Boundaries:**
   - `Early GameBoy.ttf` lacks these 11 ASCII glyphs: `/ $ % & # + @ _ = { }`. Keep headers, subtitles, and `Early GameBoy.ttf` labels clear of them.
   - Render `INBOX (0/6)`, all leaked emails (`title`, `meta`, `body`), `RunSummaryLabel`, and any string containing `/ $ % & # + @ _ = { }` strictly in `res://assets/fonts/PixAntiqua.ttf` - **NEVER** `Early GameBoy.ttf`.
3. **Scene & Path Rules:**
   - New `.tscn` files use plain `res://` paths only - **NEVER** fabricated `uid://` strings.
   - Retargeted doors/stairs in existing rooms (`Lobby.tscn:685`, `Office_Cubicles.tscn:1154`) switch from `uid://` to plain `res://` paths.
   - New rooms use the existing non-`TileMapLayer` template (`ColorRect` + `assets/Tiles/*.png`).
   - Reuse linear-filtered art (`CanvasItem.TEXTURE_FILTER_LINEAR`, `TextureRect.STRETCH_KEEP_ASPECT_CENTERED`) for `panel_1_garage.jpg`, `panel_2_tower.jpg`, and `CEO-cardboard.png`.
4. **Audio Budget:** Zero new `.mp3` or `.wav` assets. Reuse existing BGM and SFX constants.
5. **Export Hygiene:** Keep `tests/*` excluded in `export_presets.cfg` (both Windows Desktop preset `0` line 15 and Web preset `1` line 87 already exclude `tests/*`).

---

## 4. Exact Cross-Worker Interface Contracts

### 4.1 `scripts/GameState.gd` & `scenes/Prefabs/GameState.tscn` (owner: `exp-core`)

- **New State Vars** (ALL cleared/reset in `reset()`):
  - `var total_safe_talks: int = 0`
  - `var total_spicy_talks: int = 0`
  - `var boss_talk_style: Dictionary = {}`
  - `var visited_floors: Array[String] = []`
  - `var selected_ending: String = ""` (`"rebuild"` | `"rebrand"` | `"cardboard"`)
  - `var ending_used_usb: bool = false`
- **Memo Constants & Helpers:**
  - `const MEMO_ORDER: Array[String] = ["memo_carl_code_red", "memo_tuesday_auto", "memo_sara_equity", "memo_fund_customers", "memo_mgmt_sync", "memo_garage_readme"]`
  - `const MEMO_DATA: Dictionary` mapping each ID in `MEMO_ORDER` to `{"title": String, "meta": String, "body": String}` (verbatim ASCII from Section 1.6 above).
  - `func unlock_memo(memo_id: String) -> bool` (returns `true` only on first unlock; stores in `story_flags` via `set_flag()` or deduped helper so `reset()` and `save.json` cover it automatically).
  - `func has_memo(memo_id: String) -> bool`
  - `func get_unlocked_memo_count() -> int`
- **Reputation Tracking:**
  - `func record_boss_talks(enemy_id: String, safe_count: int, spicy_count: int) -> void` (ignores `enemy_id == ""` and `enemy_id == "Janitor"`; records into `boss_talk_style` and updates `total_safe_talks` / `total_spicy_talks`).
  - `func get_reputation_tier() -> String` -> `"Empathetic (Safe)"` | `"Menace (Spicy)"` | `"HR-Neutral"`.
- **Floor Tracking & Elevator:**
  - `func floor_key_for_scene(scene_path: String) -> String`:
    - `Lobby` -> `"lobby"`
    - `Mailroom` -> `"mailroom"`
    - `Office_Cubicles` -> `"cubicles"`
    - `LegacyServerRoom` -> `"legacy"`
    - `AbandonedBoardroom` -> `"boardroom"`
    - `CEORoom` -> `"ceo"`
    - else `""`
  - `func mark_floor_visited(scene_path: String) -> void` (called from **BOTH** `change_room()` AND `_sync_scene_bgm()`).
  - `func get_elevator_destinations(current_scene_path: String) -> Array[Dictionary]` returning `{"key", "label", "scene", "spawn"}` for visited floors excluding current (`"ceo"` ONLY when visited AND `has_fixed_keycard`), using `spawn = "from_elevator"` and exact labels:
    - `"lobby"`: `"Fl 1 - Lobby (Still Wet)"` -> `res://scenes/Rooms/Lobby.tscn`
    - `"mailroom"`: `"Fl 8 - Mailroom"` -> `res://scenes/Rooms/Mailroom.tscn`
    - `"cubicles"`: `"Fl 15 - Office Cubicles"` -> `res://scenes/Rooms/Office_Cubicles.tscn`
    - `"legacy"`: `"Fl 22 - Legacy Systems"` -> `res://scenes/Rooms/LegacyServerRoom.tscn`
    - `"boardroom"`: `"Fl 29 - Glass Boardroom"` -> `res://scenes/Rooms/AbandonedBoardroom.tscn`
    - `"ceo"`: `"Fl 30 - Executive Suite"` -> `res://scenes/Rooms/CEORoom.tscn`
- **Save / Load:**
  - `const SAVE_PATH := "user://save.json"`
  - `func has_save(path: String = SAVE_PATH) -> bool`
  - `func save_game(scene_path: String = "", player_pos: Vector2 = Vector2.ZERO, path: String = SAVE_PATH) -> bool` (primitives/arrays/dicts only; **NEVER** serialize `active_enemy`)
  - `func load_game(path: String = SAVE_PATH, transition: bool = true) -> bool`
  - `func delete_save(path: String = SAVE_PATH) -> void`
- **BGM Mapping (`_bgm_path_for_scene()`):**
  - `Mailroom.tscn` -> `BGM_CUBICLES`
  - `LegacyServerRoom.tscn` -> `BGM_LOBBY`
  - `AbandonedBoardroom.tscn` -> `BGM_CEO`
  - `EndingChoice.tscn` -> `BGM_MENU`
- **Objectives (`_compute_current_objective()`):**
  - Explicit branches for `Mailroom.tscn`, `LegacyServerRoom.tscn`, and `AbandonedBoardroom.tscn`.
  - Updated Fl 15 -> Fl 22 wording when `has_fixed_keycard` is `true` (and not `"ceo" in defeated_enemies`).
- **Stairs Transition (`change_room()`):**
  - Descending stair counter (`end_floor < start_floor and end_floor > 0`), ascending (`end_floor > start_floor and start_floor > 0`), static `show_text` when no range counter applies.
- **Pause Input Guard (`_unhandled_input()`):**
  - Block ESC pause toggle when `DialogueBox.is_choosing` or `DialogueBox.is_popup_active`.
- **PauseMenu Inbox (`scenes/Prefabs/GameState.tscn`):**
  - Add `InboxButton` (`"INBOX (0/6)"`) rendered in `res://assets/fonts/PixAntiqua.ttf`.
  - Add `InboxPanel` overlay displaying 6 slots (`"[LOCKED] ???"` or `title` / `meta` / `body` in `PixAntiqua.ttf`), with Back button and ESC returning to `PauseMenu`.

### 4.2 `scripts/dialogue_box.gd` & `scenes/DialogueBox.tscn` (owner: `exp-core`)

- `var is_choosing: bool = false`
- `var is_popup_active: bool = false`
- `func ask_choice(prompt_lines: Array[Dictionary], options: Array[String], player: Node = null) -> int`:
  - Supports up to 6 compact buttons comfortably inside `648px` viewport height (`1152x648`).
  - Wires `GameState.wire_ui_sfx` on choice buttons.
  - Focuses button `0` on open.
  - Returns `-1` on `force_close()`.
- `func show_image_popup(texture_path: String, caption: String, player: Node = null) -> void`:
  - Uses `CanvasItem.TEXTURE_FILTER_LINEAR` and `TextureRect.STRETCH_KEEP_ASPECT_CENTERED`.

### 4.3 `scripts/HintNPC.gd` (owner: `exp-core`)

- `@export var unlocks_memo_id: String = ""`
- `@export var inspect_image_path: String = ""`
- `@export var inspect_image_caption: String = ""`
- After dialogue finishes (and NOT force-closed, and `is_inside_tree()`):
  - If `inspect_image_path != ""`, call `await DialogueBox.show_image_popup(inspect_image_path, inspect_image_caption, player)`.
  - If `unlocks_memo_id != ""` and `GameState.unlock_memo(unlocks_memo_id)` returns `true`, show a 1-line toast: `"[INBOX UPDATED: %s (%d/6)]" % [title, count]`.

### 4.4 `scripts/CoffeeStation.gd` (owner: `exp-core`)

- `@export var grants_extra_espresso: bool = false`
- `@export_multiline var first_use_lines: Array[String] = []`
- `@export_multiline var repeat_use_lines: Array[String] = []`
- Heals HP, unlocks thermos (`GameState.has_coffee_thermos = true`), sets `srv_extra_espresso` flag when `grants_extra_espresso` is `true`, calls `GameState.save_game()`, and appends: `"You logged a Coffee Break. (Progress saved - HR won't pay for it.)"`.

### 4.5 `scripts/Elevator.gd` (owner: `exp-core`, NEW)

- `extends StaticBody2D`
- `@export var locked_message: String = "The elevator is locked down by the Janitor. Better take the stairs."`
- `var display_name: String = "Elevator"`
- Before Janitor defeated: shows `locked_message`.
- Post-Janitor (`"Janitor" in GameState.defeated_enemies`): calls `GameState.get_elevator_destinations(current_scene_path)` and `DialogueBox.ask_choice()`, transitioning via `GameState.change_room(dest.scene, dest.spawn, ...)`.

### 4.6 `scripts/BossBattle.gd` (owner: `exp-combat-ui`, 2-spot surgical edit ONLY)

- **Spot 1 (`L172`):** `coffee_sips_left = (3 if GameState.has_flag("srv_extra_espresso") else 2) if thermos_available else 0`
- **Spot 2 (`L1636`, `_finish_win_cleanup()`):** Call `GameState.record_boss_talks(...)` ONLY when `not bool(enemy_data.get("undodgeable", false))` and `not bool(enemy_data.get("forfeit_immediately", false))` (so Janitor and Intern Sam never log into `boss_talk_style`).

### 4.7 `scripts/main_menu.gd` & `scenes/MainMenu.tscn` (owner: `exp-combat-ui`)

- Add `ContinueButton` above `StartButton`, visible iff `GameState.has_save()`.
- Calls `GameState.load_game()`.

### 4.8 `scenes/EndingChoice.tscn` & `scripts/ending_choice.gd` (owner: `exp-combat-ui`, NEW)

- 3 always-open ending buttons (`BACK TO B.A.S.I.C.`, `HOSTILE REBRAND`, `THE NEW CARDBOARD`).
- Linear-filtered art cards reusing:
  - `res://assets/intro/panel_1_garage.jpg`
  - `res://assets/intro/panel_2_tower.jpg`
  - `res://assets/sprites/CEO-cardboard.png`
- Plays the Canon v4 beats + USB (`srv_maya_usb_taken`) + reputation (`Empathetic (Safe)` / `Menace (Spicy)` / `HR-Neutral`) flavor lines + 9-character Epilogue Roll Call.
- Sets `GameState.selected_ending` and `GameState.ending_used_usb`, then transitions to `res://scenes/Credits.tscn`.

### 4.9 `scenes/Credits.tscn` & `scripts/credits.gd` (owner: `exp-combat-ui`)

- Keep **The Salehs** credits scroll verbatim.
- Dynamic `SubTitle` based on `GameState.selected_ending` (all 3 subtitles verified `Early GameBoy.ttf`-safe).
- `RunSummaryLabel` rendered strictly in `res://assets/fonts/PixAntiqua.ttf` (displays ending, USB state, reputation tier, `INBOX (X/6)`).
- Post-credits `StakeholderStinger` (`1 NEW CALENDAR INVITE` / `"Q5 Board Review (Mandatory - Camera ON)"` / `Organizer: THE STAKEHOLDER` / `Decline button: REMOVED`) + empty-speaker whisper: `"Wait... there's a Floor 31 button."`.

---

## 5. Room Spawn Markers Contract (`exp-new-rooms` + `exp-room-hooks`)

| Room Scene | Required Spawn Marker Names |
|---|---|
| `scenes/Rooms/Lobby.tscn` | `from_outside`, `from_cubicles`, `from_elevator` |
| `scenes/Rooms/Mailroom.tscn` | `default`, `from_lobby`, `from_cubicles`, `from_elevator` |
| `scenes/Rooms/Office_Cubicles.tscn` | `marker_stairs`, `marker_ceo`, `from_elevator` |
| `scenes/Rooms/LegacyServerRoom.tscn` | `default`, `from_cubicles`, `from_boardroom`, `from_elevator` |
| `scenes/Rooms/AbandonedBoardroom.tscn` | `default`, `from_legacy`, `from_ceo`, `from_elevator` |
| `scenes/Rooms/CEORoom.tscn` | `from_stairs`, `from_elevator` |

### Existing-Room Hook Pins (Wave 2 - `exp-room-hooks`)
- `Outside.tscn:869` (`SecurityBooth`): `unlocks_memo_id = "memo_carl_code_red"`.
- `Lobby.tscn:619-624` (`Lift`): attach `Elevator.gd`, place `from_elevator` marker safe south of `y=20` collider; `L685,687,721` retarget stairs to `res://scenes/Rooms/Mailroom.tscn` (`from_lobby`, `start_floor=2`, `end_floor=8`, `"Floor 8 Stairs"`, `"FL 8"`).
- `Office_Cubicles.tscn:322` (`OfficePrinter3`): `unlocks_memo_id = "memo_sara_equity"` (**do NOT touch `OfficeShredder2` at L357**); `L1154` (`Stairs`) -> `res://scenes/Rooms/Mailroom.tscn` (`from_cubicles`, `start_floor=15`, `end_floor=8`, `"Floor 8 Stairs"`, `"FLOOR 8"`); `L1288` (`CEO Stairs`) -> `res://scenes/Rooms/LegacyServerRoom.tscn` (`from_cubicles`, `start_floor=16`, `end_floor=22`, keep `required_item = "fixed_keycard"`); add `Lift` (`Elevator.gd`) + `from_elevator` clear of `InternAmbush` (`L183`) and `Stairs` (`L1150`).
- `FUND_office.tscn:414` (`PaperShredder`): attach `HintNPC.gd` with `unlocks_memo_id = "memo_fund_customers"`.
- `ManagerRoom.tscn:201` (`OfficePrinter`): `unlocks_memo_id = "memo_mgmt_sync"` (`CoffeeByTable` at L216 untouched).
- `CEORoom.tscn:610`: `victory_scene = "res://scenes/EndingChoice.tscn"`; `L662,664,665,692` retarget `StairsDown` to `res://scenes/Rooms/AbandonedBoardroom.tscn` (`from_ceo`, `start_floor=30`, `end_floor=29`, `"Floor 29 Stairs"`, `"Back down to Floor 29"`, `"FLOOR 29"`); add `Lift` (`Elevator.gd`) + `from_elevator`.

---

## 6. Wave 1-3 File Ownership Table

| Wave | Worker | Owned Files (Exclusive) |
|---|---|---|
| Wave 0 | `exp-qa` | `STORY_SPEC.md` |
| Wave 1 | `exp-core` | `scripts/GameState.gd`, `scenes/Prefabs/GameState.tscn`, `scripts/dialogue_box.gd`, `scenes/DialogueBox.tscn`, `scripts/HintNPC.gd`, `scripts/CoffeeStation.gd`, `scripts/Elevator.gd` (NEW) |
| Wave 1 | `exp-combat-ui` | `scripts/BossBattle.gd` (L172 & L1636 only), `scripts/main_menu.gd`, `scenes/MainMenu.tscn`, `scenes/EndingChoice.tscn` (NEW), `scripts/ending_choice.gd` (NEW), `scenes/Credits.tscn`, `scripts/credits.gd` |
| Wave 1 | `exp-new-rooms` | `scenes/Rooms/Mailroom.tscn` (NEW), `scenes/Rooms/LegacyServerRoom.tscn` (NEW), `scenes/Rooms/AbandonedBoardroom.tscn` (NEW), and dedicated room-only helper scripts if needed |
| Wave 2 | `exp-room-hooks` | `scenes/Rooms/Outside.tscn`, `scenes/Rooms/Lobby.tscn`, `scenes/Rooms/Office_Cubicles.tscn`, `scenes/Rooms/FUND_office.tscn`, `scenes/Rooms/ManagerRoom.tscn`, `scenes/Rooms/CEORoom.tscn` |
| Wave 3 | `exp-qa` | `tests/HeadlessSmoke.gd` (new regression checks for memos, save/load, elevator, choices, endings, reputation, ASCII/font hygiene, spawn markers), verification run, PR #2 prep |

---

## 7. Verification Gate Commands

Run headless smoke suite after each wave merge (Godot 4.7.2-stable at `/tmp/godot4`):

```bash
# Full headless smoke suite (baseline on master 706ca0f: PASSED: 78 | FAILED: 0 | WARNINGS: 0)
/tmp/godot4 --headless --audio-driver Dummy --path /home/antigravity/wojtekthebew/back-to-basic res://tests/HeadlessSmoke.tscn

# Confirm zero edits to Hard Fixed Anchors
git diff master -- scripts/intro_cutscene.gd scripts/BossAttacks.gd scripts/attacks/

# Confirm zero new audio files
git diff --stat master -- assets/audio/

# Confirm tests/* remains excluded from exports
rg -n 'exclude_filter' export_presets.cfg
```

Wave 3 QA gates must verify:
1. All new rooms (`Mailroom.tscn`, `LegacyServerRoom.tscn`, `AbandonedBoardroom.tscn`) and `EndingChoice.tscn` load/instantiate cleanly with zero `uid://` references and zero `TileMapLayer` nodes.
2. All 6 `MEMO_ORDER` IDs unlock, dedup, persist across save/load, clear on `reset()`, and render in `PixAntiqua.ttf`.
3. `save_game()` / `load_game()` / `has_save()` / `delete_save()` round-trip cleanly with primitives/arrays/dicts only (never `active_enemy`).
4. `get_elevator_destinations()` respects visited floors, excludes current floor, and gates `"ceo"` on `has_fixed_keycard`.
5. `record_boss_talks()` ignores `""`, `"Janitor"`, `undodgeable`, and `forfeit_immediately`; `get_reputation_tier()` returns exact 3 tiers.
6. All in-game strings added across scripts/scenes are strictly ASCII, and `Early GameBoy.ttf` strings exclude `/ $ % & # + @ _ = { }`.
7. Fl 29 (`AbandonedBoardroom.tscn`) contains zero spoilers (`cardboard`, `laptop`, `zoom`, `beach`, `resort`, `sunscreen`).
8. Every spawn marker in Section 5 resolves across all 6 elevator-connected rooms.
9. Zero edits to fixed anchors and zero new `.mp3`/`.wav` files.
