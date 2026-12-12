---
name: my-site-check
description: Pre-publish and health check for the user's own websites, covering mobile layout, Arabic RTL, visual consistency, sharing previews, search, speed and accessibility. Use before deploying a site, or when they say افحص موقعي, راجع الموقع, جاهز للنشر, ليش الموقع بطيء, or ask what to improve on a site.
---

# Site check

Check the rendered page, not just the code. Report only what you actually observed, and say what you could not test. This skill is for finding problems: do not edit or publish unless the user asked for that.

## Look at it

Open the site at 375px, 768px and 1280px, in light and dark if it has both. At each size check:

- Nothing scrolls sideways (`document.documentElement.scrollWidth > innerWidth`).
- The main content shows within about two seconds and is not hidden behind an intro, tour or permission prompt.
- Text does not overlap, clip or sit on a busy image. Fixed bars do not cover content.
- Buttons are at least 44px tall on a phone.
- Browser console has no errors, and no request fails.

## Read the source

| Area | Check |
|---|---|
| Arabic | `lang="ar" dir="rtl"`; no `letter-spacing` on Arabic; logical properties; consistent digits |
| Consistency | Count distinct `font-size`, `border-radius` and colour values. More than about 10 sizes or 5 radii means the scale has drifted |
| Sharing | `title`, `meta description`, `og:title`, `og:description`, `og:image` (1200x630, absolute https URL), `twitter:card`. WhatsApp uses these for its preview |
| Search | One `h1`, sensible heading order, `canonical`, `robots.txt`, `sitemap.xml` |
| Accessibility | Visible `:focus-visible`, contrast at least 4.5:1 for body text, labels on icon buttons, `alt` on images, `prefers-reduced-motion` |
| Speed | HTML over about 300KB, embedded base64 images or data, uncompressed images, unused font weights, `loading="lazy"` below the fold |
| App install | Manifest, icons at 192 and 512, and a service worker that loads without errors and does not serve stale pages |
| Privacy | No secret keys in the page. Admin pages must be protected by the server, not by a hidden link or a password in JavaScript, and carry `noindex` |

Admin and private pages do not need sharing or search tags.

## Report

Reply in the user's language and dialect, in plain words:

1. One line: ready to publish or not.
2. Up to five problems, most harmful to visitors first. For each: what a visitor experiences, where it is, and the fix.
3. Small improvements in one short list.
4. Anything not tested.

Skip praise and scores. Then offer to fix the first item.
