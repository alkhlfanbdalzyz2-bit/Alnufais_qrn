---
name: my-site-identity
description: Visual identity, layout and Arabic RTL rules for the user's own websites (Quran reciter sites, صحبة أجيال, study sites, games). Use whenever building, redesigning, styling or extending any of their sites or pages, or when they mention هوية بصرية, تصميم, ترتيب, ألوان, خطوط, موقع, صفحة, or ask to make a site look better.
---

# Site identity

The values below were read from the live sites in December 2026. The site's current source always wins: read its `:root` first, and reuse its variables instead of adding new colours.

**Priority when skills disagree:** the repo's `CLAUDE.md` first, then this skill, then the general design skills (frontend-design, design-systems, design-critique and the rest). They advise; they never replace this palette, these fonts or the RTL rules.

## 1. Pick the family

| Family | Sites | Character |
|---|---|---|
| Quran reciter | alnufaisqrn.com, baderalbisher.com | Calm, manuscript-like: near-black, gold, emerald, ivory |
| صحبة أجيال | ajyalcl, ajyal10to10 | Warm and youthful: navy with an orange-to-sky arc |
| Personal growth | altawazun | Quiet navy with one orange accent |
| Study | ge480, bm227 | Friendly cards, progress, quizzes, a pastel per lecture |
| Games | legendxi, neon-strikee, chic-cuchufli (DEAD PROTOCOL) | Each game has its own world; do not apply the other families |

For a new site, ask which family it belongs to only if the topic does not make it obvious. A new brand gets its own palette rather than a copy of one of these.

## 2. Tokens

**Quran reciter** (baderalbisher.com is the cleaner reference)
- Dark: bg `#0A0E0C`, surfaces `#111714` `#18201C`, text `#F3E9CF`, muted `#B9AE93`
- Light: bg `#F4EEDF`, card `#FFFDF7`, text `#14110B`, muted `#5E5644`
- Gold `#D9B45F`, light gold `#F2D893`, gold text on light `#9A7424`, emerald `#1E7A5C`
- Motif: eight-pointed star, used sparingly

**صحبة أجيال**
- Orange `#F7941D`, deep orange `#F26B1D`, amber `#FBB03B`, gold `#D6A54A`
- Navy `#002D72`, sky `#27AAE1`, indigo `#2B3990`
- Dark: bg `#031635`, card `#072456`, text `#F7F3EA`
- Arc: `linear-gradient(90deg,#f7941d,#c46b6b 45%,#5a4a9a 70%,#1c75bc 88%,#27aae1)`. It is the brand signature: one use per screen.

**Personal growth**: bg `#07122A`, surfaces `#0A1631` `#0F2049`, text `#EEF2FA`, muted `#94A3C3`, accent `#F2924A`

**Study**: dark bg `#0C1416`, panel `#132024`, text `#E8F0EF`, accent `#F2B45A`, correct `#34D399`, wrong `#F87171`

## 3. Type

- Headings: Alexandria. Body and UI: IBM Plex Sans Arabic. Study sites and altawazun: Readex Pro.
- Quran text: Amiri Quran only, larger than body, line-height about 2. Never set verses in a UI font.
- Two UI families plus the Quran font is the maximum. Load only the weights used, with `display=swap`.
- Use one scale as variables and nothing outside it: 12, 14, 16, 18, 22, 28, 36, 48. The existing sites have drifted to 40 to 100 separate sizes, which is the main reason pages feel untidy.
- Arabic body is at least 16px with line-height 1.7 or more.

## 4. Arabic and RTL

- `<html lang="ar" dir="rtl">`. Use logical properties (`margin-inline-start`, `inset-inline-end`, `text-align:start`), not left/right.
- Never apply `letter-spacing` to Arabic: it breaks the joined letters. Latin-only labels may have it.
- No `text-transform`, no italics on Arabic. Emphasise with weight or colour.
- Mirror arrows and chevrons that mean direction. Do not mirror play icons, logos, clocks or numbers.
- Wrap Latin names, codes and phone numbers in `<bdi>` or `dir="ltr"`.
- Keep one digit style (٠١٢ or 012) across a whole site.
- Write interface text in the voice the site already uses, short and natural.

## 5. Layout

- Spacing comes from 4, 8, 12, 16, 24, 32, 48, 64, 96. Radii: 10 for controls, 16 for cards, 24 for large panels, 999 for pills.
- Design at 375px wide first, then 768 and 1280. Respect `env(safe-area-inset-*)` for bottom bars.
- One primary action per screen. Gold or orange fill is reserved for it; everything else is quieter.
- Do not greet a first-time visitor with more than one interruption. Intro animation, welcome tour, install prompt and notification prompt must not stack. Ask for notifications only after the visitor has used the site.
- Content must be visible without waiting for an animation, and an intro should run once, not on every visit.
- Avoid wrapping everything in a card. Use space and headings to group.

## 6. Religious content

- Never type a verse, hadith or tafsir from memory. Copy it from the site's existing data or a source the user gives, and keep the surah and ayah reference.
- Do not place verses behind controls, crop them, animate single words, or use them as decoration.
- Do not invent facts, counts, ijazat or quotes about a sheikh.

## 7. Working method

1. Read the existing source and find its family.
2. Say in two or three lines what will change, then build.
3. Keep existing features, data keys and stored user progress working.
4. Look at the rendered page at 375px and 1280px, in light and dark, before saying it is done.
5. Run the `my-site-check` skill before publishing.
