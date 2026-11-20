# Lunchly — Market Analysis

_Date: 2026-11-20_

## 1. Problem recap

A small, **recurring** group of office colleagues decides **every workday** between:

- **Option A: the office cafeteria.** The menu changes daily. Sometimes it's good enough to settle the question.
- **Option B: going out in Ankara.** There are many options, and the group usually has no strong preference.

The decision depends on things outside the food itself: **weather**, **the cafeteria menu**, **time and distance**, and sometimes **one person's craving**.

## 2. Competitor landscape

### 2.1 Swipe-to-match group dining apps (the biggest category)
The flow is always the same: someone starts a session, shares a code or link, everyone swipes on nearby restaurants, and the app announces a match when everyone agrees.

| App | Platform | Notable features | Takeaway for Lunchly |
|---|---|---|---|
| **Tine** | iOS | Create a dining event, invite friends, swipe to a unanimous decision | Unanimity can stall. We need a fallback |
| **KtchUp** (London) | iOS/Android | Group chat, suggestions, swipe voting, propose a specific place, table booking | Most feature-rich. "Propose a place" fits the "someone has a craving" case |
| **Unforkd** | iOS/Android | Yes/no on nearby places, notifies everyone when all agree | Free, simple. Shows the core loop is easy to copy |
| **Tonight's Bite** | iOS | Invite code; yes / no / **maybe**; filters | A three-state vote beats binary for lukewarm options |
| **Winner Dinner** | iOS | **Super Like** | Lets one person signal a strong craving |
| **Dinelist** | iOS | "Tinder for group dining"; AI learns from swipes | Personalization from history |
| **Tenderly Eats / Sawa / Where2Eat / DinnerWhere** | iOS | Code or link join, nearby swipe, match | A crowded, interchangeable field |
| **GetTogether** | iOS + web | **Vote without installing the app**; rankings update live | Low friction for guests. Important for adoption |
| **GroupTable** (indie) | Web | **Host can force a decision** when options run out | A deadlock breaker |

### 2.2 Simple decision / poll apps
| App | Model | Takeaway |
|---|---|---|
| **JustPick** | Create a decision, share it, everyone votes once, auto-finalized | Fast, with no browsing fatigue |
| **Yumble** | Yes/no per option in a poll, shows the best pick | A poll with a computed winner |

### 2.3 Workplace chat integrations
| Tool | Model | Takeaway |
|---|---|---|
| **Simple Poll / Polly / PollChamp** (Slack) | `/poll "Where for lunch?" ...` | Generic. No restaurant data, no context |
| **Yelp on Slack** | Distance + price give a restaurant list as a poll. Roadmap: **automatic weekly polls** | **Recurring scheduled polls** fit office lunch well |
| **Slack Workflow Builder lunch workshop** / `/remind` | Scheduled daily vote | Shows that office lunch is a **daily ritual** |
| **LunchPlanner** (MS Teams) | Office lunch coordination | Same need on the Teams side |

## 3. Gaps none of them fill (our differentiators)

All the consumer apps treat each meal as a **one-off event between friends** in a **US/UK city**. None of them model **the daily office lunch**:

1. **The cafeteria as a first-class option.** Show today's cafeteria menu (entered by an admin or a member, or scraped or photographed) next to the outside options. No competitor does this.
2. **Weather-aware suggestions.** Rain, snow, or cold in Ankara biases toward the cafeteria or nearby places ("It's -3°C, the cafeteria wins by default unless 3 people object").
3. **A persistent team, not ad-hoc sessions.** Same group every day, a daily auto-poll at a set time (e.g. 11:30), and a push notification.
4. **A hard deadline.** Lunch has a fixed window. The poll **auto-closes** and resolves (with a tie-breaker), so it never stalls the way unanimity-based swipe apps do.
5. **Memory and fairness.** "We went to X twice this week": penalize repeats, rotate whose preference wins, show history and stats.
6. **Craving / veto mechanics.** A limited super-like ("I really want lavash") and a limited veto per week.
7. **Local data.** Ankara places near the office, with walking time, price level, and a crowding or "fast service" tag. Google Places for discovery, plus a curated team list ("our places").
8. **Two-stage decision.** Step 1: cafeteria or outside? Step 2 (only if outside): which place? This mirrors how the group actually decides.

## 4. Mechanics worth borrowing

| Mechanic | Source | Use in Lunchly |
|---|---|---|
| Swipe yes/no/maybe | Tine, Tonight's Bite | Optional "browse mode" for step 2 |
| Super Like | Winner Dinner | Craving signal, limited per week |
| Propose a place | KtchUp | Anyone can add a candidate |
| Host force-decide | GroupTable | Poll owner or deadline resolves deadlocks |
| Vote without install | GetTogether | Web link for colleagues without the app (later phase) |
| Single vote, auto-finalize | JustPick | Default fast mode |
| Scheduled recurring polls | Yelp on Slack, `/remind` | Core feature: the daily poll |
| Learn from swipes | Dinelist | Later: personalized ranking |

## 5. Initial positioning

> **Lunchly: the daily lunch decision for office teams.** Cafeteria or outside, decided before 12:00. It knows the weather, today's menu, and where you went yesterday.

## 6. Decisions (2026-11-20)
- **Audience:** just our group. Single team, no multi-tenancy.
- **Stack:** Flutter (iOS + Android) with Supabase.
- **Languages:** Turkish and English.
- **Cafeteria menu:** published as an Instagram story.
- **Restaurant data:** Google Places plus a curated team list.
- **Voting model:** open. See the options discussed in the conversation.

## 7. Original open questions

- Team size and scope: just your group, or multiple teams or companies (multi-tenant)?
- Where does the cafeteria menu come from: a website, a PDF, a photo, or manual entry?
- Restaurant data: Google Places (costly at scale), a curated manual list, or both?
- Voting model for v1: simple ranked/approval poll, swipe, or both?
- Tech stack preference: Flutter, React Native/Expo, or native? Backend: Supabase or Firebase?
- Language: Turkish, English, or both?

## Sources
- [GetTogether](https://apps.apple.com/us/app/-/id6752873456) · [Tine](https://apps.apple.com/us/app/-/id1464574308) · [KtchUp](https://www.trendhunter.com/trends/ktchup) · [KtchUp press](https://pressroom.journolink.com/ktchup-13321)
- [Unforkd](https://www.producthunt.com/products/unforkd) · [Dinelist](https://www.producthunt.com/products/dinelist) · [Winner Dinner](https://mwm.ai/apps/winner-dinner/6786539917) · [Tenderly Eats](https://apps.apple.com/us/app/tenderly-eats/id6758745741)
- [Where2Eat](https://www.producthunt.com/p/where2eat-swipe-match/where2eat-swipe-match) · [DinnerWhere](https://apps.apple.com/us/app/dinnerwhere/id6760210873) · [JustPick](https://apps.apple.com/app/justpick/id6757571879) · [Yumble](https://apps.apple.com/gh/app/yumble/id6446823445)
- [GroupTable](https://peerlist.io/imvenkatesh/project/grouptable) · [Sawa](https://www.producthunt.com/products/sawa) · [ForkYes](https://mirrorindy.org/?p=84608)
- [Yelp on Slack](https://github.com/travishn/yelp_on_slack) · [PollChamp](https://slack.com/apps/A18HVB7LP-pollchamp) · [Slack lunch voting workshop](https://slack.dev/workshop/build-a-lunch-voting-workflow-with-workflow-builder) · [LunchPlanner (Teams)](https://marketplace.microsoft.com/en-us/product/office/WA200008917)
- [UX case study: group food decisions](https://uxdesign.cc/where-to-eat-how-to-make-smart-group-decision-on-food-ecf04bebad44)
