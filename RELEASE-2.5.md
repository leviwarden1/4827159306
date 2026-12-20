# Olympus 2.5 — today's aim, steps, food search, meal photos, and "Build muscle, lose fat"

Owner direction: a step-trend feature seen in another app's advert "could be a feature", and "include every
feature Built With Science+ offers". This release builds the parts of both that are code. The parts that are
content, a paid service or a nutrition decision are listed at the end with what each would need. Still **not**
a shipping build: nothing here has run on a physical iPhone or Watch.

## New
- **What to aim for today.** Under each exercise's "Last: …" line the workout now says, in one sentence, what
  today's target is: "Stay at 40 lbs. Aim for 9 or more on each set; the weight goes up once every set reaches
  12", or "Every set reached 12 reps last time, so the weight goes up to 45 lbs". It only describes what the
  existing progression rule decided; it never sets a weight. A test sweeps rep counts, effort and unfinished
  sets and checks the sentence says "goes up" exactly when the rule raises the weight.
- **Steps, quietly.** With Apple Health on, Today shows a "Steps today" tile with the average of the last seven
  full days. When a week is clearly below the person's own previous four weeks (at most three quarters of it,
  with enough days recorded in both), one calm note appears: "You've moved less than usual this week … A
  ten-minute walk after a meal is an easy way back." "Got it" hides it for seven days.
  - No score, no target, no "wellness age", no health claim, no notification.
  - A day with no reading is unknown, not zero; fewer than five recorded days this week means no average and no
    note. Someone whose usual is under 3,000 steps (a phone left on the desk) is never told they moved less.
  - Step counts are read from Apple Health and not stored by Olympus. Only the date the note was dismissed is saved.

- **Find a food by name.** "Find or scan a food" (Nutrition) now starts with a search box. Results come from
  Open Food Facts, the public database the barcode lookup already uses, and show calories and protein per 100 g.
  Choosing one fills the existing form, with the pack's serving as the amount when it states one; the person
  checks the numbers and the amount before logging.
  - Only the search words are sent. The reply is untrusted: size-limited, at most 25 results, and an entry is kept
    only if it has a name and plain numbers in a plausible range. The parser was written against the live
    service's real reply (20 Dec 2026).
  - The entries are added by the public and can be wrong; the screen says so. USDA's database would be the more
    authoritative source for plain foods, but its shared demo key was refusing requests ("too many requests") when
    tried, so it needs the owner's own free key before it can be the default.

- **Photo of a meal.** Beside the search box: "Take a photo" or "Choose a photo". The iPhone's own image
  classifier (Apple's Vision framework) suggests up to four foods it is reasonably sure of; tapping one runs the
  name search, and the person picks the closest match and sets the amount.
  - Nothing is uploaded and the photo is not saved. There is no paid service and no key.
  - It suggests *what* the food is. It cannot judge how much is on the plate, and says so; the amount is always
    entered by the person (CLAUDE.md: photo recognition must ask for the portion and for confirmation).
  - The list of 233 food labels was taken from the classifier's real label list (1,303 labels, revision 2,
    Xcode 26.6), printed by `.github/workflows/vision-labels.yml`. A label that is not on that list is never used.
  - **How good is it?** The same job ran the classifier on six freely licensed photos from Wikimedia Commons
    (run 50635897341): pizza, spaghetti, fried rice and Caesar salad were identified (pizza 0.74, spaghetti 0.75,
    rice 0.49, lettuce 0.21 / salad 0.11); a bowl of oatmeal was called "soup"; scrambled eggs gave no confident
    answer, so nothing would be offered. Six photos is a look, not a measurement. It is a helper for typing less,
    not a calorie scanner; a cloud vision model would do much better and is the paid option described below.
- **"Build muscle, lose fat."** The goal stored as "Body recomposition" is now shown under that name.
  - Its program is unchanged: three strength days and two cardio sessions by default, editable like any other.
  - Coach → Nutrition targets shows, for this goal only, "For building muscle and losing fat". On request it works
    out a starting point for the same screened adults as the existing estimate (age 19–78, body-mass index
    18.5–40): protein about 2 g per kg, and energy at the maintenance estimate, reduced by a tenth only when
    body-mass index is 23 or more, never below the app's 1,800 kcal lower limit. Nothing changes until the person
    taps "Use these targets".
  - A test sweeps over two thousand adult profiles and checks the suggestion is never below the lower limit, never
    more than a tenth under, and never above estimated needs.
  - New reviewed research note (Barakat et al., Strength and Conditioning Journal, 2020). It states that the size
    of the reduction is the app's own cautious choice, not a research finding. The coach answers "can I build
    muscle and lose fat at the same time?" from that note; requests for rapid weight loss are still declined.
  - **Not reviewed by a dietitian.** The numbers follow the app's existing conservative rules, but this is
    nutrition guidance and should be reviewed before release (HANDOFF P0 item 3).

## Tests
- Portable suite: 656 assertions (192 from 2.0 + 464). New: what to aim for today 10, everyday movement 12,
  food search by name 11, photo of a meal 8, build muscle, lose fat 11.
- Simulator: each exercise shows "Today's aim"; a new test uses sample step history (a debug-only launch
  argument, checked to be absent from the release binary) to show the note, dismiss it and confirm it stays
  dismissed after a relaunch.

## Not verified
- **No physical device.** Real step counts exist only on a real iPhone; the simulator test uses sample numbers.
  Apple Health will ask again for permission because step count is a new item.
- Everything listed as unverified in RELEASE-2.3.md and RELEASE-2.4.md still stands.

## Compared with Built With Science+
From that app's own App Store and marketing descriptions as found by web search on 20 Dec 2026; its pages could
not be opened from the build environment, so this is its marketing, not a hands-on comparison.

| It lists | Olympus |
|---|---|
| Personalised workout generator; build your own | Has it: checked planner, optional on-device AI, manual editor, paste-in import |
| Plans to build muscle and lose fat together | Has it: the "Build muscle, lose fat" goal, with an approve-only food starting point (this release) |
| Muscle group prioritiser | Has it, more cautiously: priorities move those exercises earlier; they do not add sets |
| Progressive overload guidance each session | Has it; "what to aim for today" (this release) now says it in words |
| Rest timers, exercise swaps, offline use, weight tracking | Has them |
| Barcode scanner | Has it (Open Food Facts) |
| Ask-anything AI assistant | Partly: "Ask Olympus" changes the plan and answers from a small reviewed library, on the phone |
| 250+ video exercise tutorials | **No.** Written cues and a YouTube search only |
| AI meal scanner (photo of a meal) | **Partly** (this release): the phone suggests what the food is; the person confirms it and sets the amount. No automatic calorie figure from a photo |
| Large food database, 200+ recipes | **Partly.** Search by name and barcode (Open Food Facts, this release), your own recipes; about twenty built-in meals |
| Calorie targets that adjust weekly | **No.** Targets are set by the person |

What each gap needs:
- **Video tutorials:** licensed or commissioned footage. Content, not code.
- **A meal scanner that estimates calories from the photo itself, and an open-ended AI assistant:** a paid cloud AI service and a small server to hold its
  key (a key can never ship inside the app), plus consent wording, because a photo or a question would leave the
  phone. CLAUDE.md requires cost, consent and privacy to be explained first, and portion confirmation for photos.
- **Weekly calorie adjustment:** buildable as a suggestion the person approves, using the body-weight log. It is
  nutrition advice, so the rule (how much, how often, lower limits, who it is never offered to) should be set
  with a dietitian before it ships. Olympus has no fat-loss goal today, by design.
- **More recipes:** content with nutrition figures that need checking.

Olympus must not copy that app's programmes, videos, recipes, wording or name, or present answers as coming from
its presenter.

## Verified
_To be filled in from the run that builds this version._
