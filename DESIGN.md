# Dayloop design research and decisions

Research done 25 Dec 2026 for the UI/UX redefinition. Identity kept: warm paper
notebook, ink text, one ember accent, serif display type. Glass is chrome,
paper is content.

## Microsoft To Do

- My Day is a daily focus list that resets nightly; unfinished work returns
  as Suggestions instead of a guilt pile.
  https://support.microsoft.com/en-au/todo/my-day-and-suggestions
- Smart lists: My Day, Important, Planned, All, Completed. Planned groups
  Earlier / Today / Tomorrow / later.
  https://officesolutions.pro/guides/to-do-tour/
- Detail pane holds flat steps (checkbox + text only), notes, due date,
  reminder, repeat, category. Parent row shows step progress.
  https://2sync.com/blog/how-to-use-microsoft-to-do
- Star marks importance and feeds the Important list; hashtags create tags.
  https://2sync.com/blog/how-to-use-microsoft-to-do
- Per-list colours/themes and emoji.
  https://support.microsoft.com/en-us/todo/what-s-new-in-microsoft-to-do
- Quick add field in every list, Return to save.
  https://support.microsoft.com/en-au/todo/create-edit-delete-and-restore-tasks

Adopted: My Day ritual with Suggestions tray, Planned grouping, flat steps,
one star, quick date chips, per-plan ink colour. Rejected: photographic list
themes (fight paper identity and contrast), due-date-without-time split,
three competing taxonomies (star + hashtag + category).

## Google Tasks

- Deliberately minimal: lists, subtasks, dates, stars, notifications.
  https://zapier.com/blog/google-tasks-guide/
- Star collects across lists; completed section at list bottom with count,
  expandable, uncomplete from there.
  https://www.popsci.com/diy/how-to-use-google-tasks/
  https://2sync.com/blog/google-tasks-complete-guide
- Sort: My order, Date, Starred. Manual drag reorder is default-worthy.
  https://zapier.com/blog/google-tasks-guide/
- Undo after delete. https://support.google.com/tasks/answer/7675690
- Calendar/Gmail side-panel integration.
  https://zapier.com/blog/google-tasks-guide/

Adopted: restraint in rows (circle, title, one meta line), collapsed
Completed with count, manual order, Undo toast, soft delete. Rejected:
Gmail/Calendar integration (no ecosystem advantage; EventKit/share extension
are the native substitutes, deferred), full subtasks with own dates/stars.

## Apple Reminders, Things 3, Todoist

- Reminders Smart Lists, sections, native swipe expectations.
  https://support.apple.com/en-bw/guide/iphone/iphe882772ed/ios
- Things: Today with This Evening, in-place expansion, headings, Magic Plus,
  restrained haptics, start date vs deadline.
  https://www.macstories.net/reviews/things-3-beauty-and-delight-in-a-task-manager/
  https://360-reader.com/things-3-review/
- Todoist Quick Add natural-language parsing with highlighted fragments and
  tap-to-unparse, rapid consecutive entry, Undo.
  https://www.todoist.com/help/todoist/features/use-task-quick-add-in-todoist-va4Lhpzz

Adopted: This Evening section, small deterministic quick-add parser
(today/tomorrow/weekday/time/every day/weekdays/weekly/#tag/!important) with
parsed chips, swipe + context menu equivalents, tactile completion.
Rejected: four priority levels, filter query language, Karma points,
Areas+Projects+Headings+Tags all at once, drag-to-insert Magic Plus (v1).

## Duolingo streak philosophy

- One lesson keeps the streak; lowering the bar raised 7-day streaks >40%.
  https://www.wireletter.com/growth-playbook/duolingo-made-one-lesson-enough-and-7-day-streaks-rose-over-
- Loss aversion is the engine and the failure mode; missing one opportunity
  does not materially harm habit formation. Never miss twice beats never miss.
  https://mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs
- Streak Freeze: prospective, automatic, bounded, free. Two equipped freezes
  beat one; three trained skipping. Early protection matters most.
  https://productprimitives.com/streak-freeze/
  https://duolingo.deconstructoroffun.com/mechanics/streaks
- Repair/Earn Back reverses a break; monetising it is ethically suspect.
  https://teemo.dev/game-design/concepts/daily-rewards/systems/streak-break-rules-and-recovery/
- Milestones/Streak Society tiers from 7 days; celebration reserved for
  landmarks, identity over currency.
  https://duolingo.deconstructoroffun.com/mechanics/streaks
- Perfect Streak: prestige layer for no-freeze runs, functional rewards stay
  with the forgiving streak.
- Notifications: specific asset, actionable timing, varied copy; reject
  guilt mascots and 11:50pm panic.
- Widgets as opt-in cue; onboarding commitment copy ("Commit to my goal").
- Leagues/Friend Streaks: social witness works, ranking personal plans does not.

Adopted: one box = showing up, 2 free auto-freezes, rest days, repair by
checking today, current + best + total check-ins always visible, milestones
3/7/14/30/60/100, next-milestone goal gradient, commitment button copy,
minimum version on hard days, guilt-free reminder copy suppressed after
completion/rest/freeze. Rejected: paid repair/freezes, leagues, XP/gems/
chests, sad-mascot notifications, reset-to-zero headline.

## Other streak apps

- Streaks: flexible cadence (weekdays, X per week), reminders at usual
  completion time only if not done, interactive widgets, Live Activities for
  timed habits. https://apps.apple.com/jo/app/streaks/id963034692
- Habitica: difficulty and Pause Damage useful; health loss and party damage
  rejected. https://habitica.org/
- Finch: micro-goals, warmth, repair without shame; no pet economy.
  https://techanjan.com/finch-review-boosting-productivity-without-the-shame/
- Forest: growing archive is the reward; tree death rejected.
  https://techweez.com/2026/07/24/forest-productivity-app-review/
- (Not Boring) Habits: finite journey, preserved progress, ritual checkbox.
  https://apps.apple.com/in/app/not-boring-habits/id1593891243
- Gentler Streak: rest/illness/vacation keep you on path; range beats cliff.
  https://www.healthappinsider.com/en/reviews/gentler-streak-review
- Structured: replan missed work instead of overdue debt, calm timeline.
  https://apps.apple.com/in/app/structured-daily-planner-todo/id1499198946

Adopted: cadence choice (daily/weekdays/X-per-week label), rest state,
permanent tree growth, total check-ins, replan via Suggestions.
Deferred: interactive WidgetKit widget and Live Activities. They need an
App Group + extension target + signing entitlements; with an unsigned IPA
that Tarush signs himself, adding an extension now risks breaking his
signing flow. Documented as next step once signing route is settled.
Buddy streaks also deferred.

## Apple Liquid Glass

- Glass is a functional layer for controls/navigation floating above
  content; do not use it in the content layer; use sparingly; no glass on
  glass; tint sparingly for primary action.
  https://developer.apple.com/design/human-interface-guidelines/materials
  https://developer.apple.com/documentation/SwiftUI/Applying-Liquid-Glass-to-custom-views
- APIs: glassEffect, Glass.regular/clear/identity, tint, interactive,
  GlassEffectContainer, glassEffectID morphing (persistent anchor +
  inserted satellites, Landmarks pattern), glassEffectUnion,
  glassEffectTransition, .glass/.glassProminent button styles,
  tabViewBottomAccessory, scrollEdgeEffectStyle.
  https://developer.apple.com/documentation/swiftui/glass
  https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)
  https://developer.apple.com/documentation/swiftui/glasseffectcontainer
  https://developer.apple.com/videos/play/wwdc2025/323/
- Standard bars/sheets/toolbars adopt glass automatically with Xcode 26 SDK;
  remove custom bar backgrounds. Partial sheets are inset glass; do not set
  solid presentationBackground.
- Accessibility: Reduce Transparency/Increase Contrast/Reduce Motion adapt
  native glass automatically; still own custom colour contrast, selection
  not colour-only, Dynamic Type, VoiceOver labels.
- Libraries/skills evaluated: metneo/LiquidGlass and LiquidGlassKit are
  pre-iOS-26 fallbacks delegating to native glass on 26; backports use
  private API / missing licences; community skills restate APIs, sometimes
  with hallucinated signatures. Verdict: native only, no dependency.
  https://github.com/metneo/LiquidGlass
  https://github.com/YordiLorenzo/liquid-glass-skills

Adopted: one GlassEffectContainer for bottom chrome; untinted regular glass
pane with solid ink selection pill animated by matched geometry (not
glassEffectID if/else swap); ember glassProminent add button; glass streak
chip only where it floats; system toolbar/sheet glass left alone; regular
variant only (clear fails contrast on bright paper); roughly four custom
glass surfaces per screen.

## Resulting information architecture

- Todo: My Day (focus, This Evening, Suggestions, Completed), Planned
  (Earlier/Today/Tomorrow/This Week/Later/No Date), Important, All.
- Tracker: streak header (current, best, total, freezes, next milestone),
  plan rows with one-tap today check, detail tree with node states
  done/rest/frozen/today, repair banner, forecast.
- Bottom glass chrome: Todo | Tracker pane plus ember add button.
  Add opens quick-add composer (Todo) or tracker creation (Tracker).
