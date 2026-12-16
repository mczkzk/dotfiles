---
paths:
  - "**/*.{tsx,jsx,vue,svelte,astro,html,css,scss}"
---

# UI and UX

For any change that alters what a person sees or does on screen.

You know what you meant. The person using it sees only the screen. Before reporting such a change, look at the result on screen as that person.

## What to check

Nielsen's ten usability heuristics and WCAG (contrast, keyboard, focus). Where the employer or project has its own accessibility standard, that one comes first. Three more, which those lists do not name and which have gone wrong before:

- **Eyes**: the control sits where the person is looking while using it, not at the far end of the window.
- **Movement**: when something starts, stops or changes state, nothing unrelated moves, resizes or wraps.
- **Shown values**: a shown number or time answers what the person wants to know ("is my work safe now"), not what was easy to show ("last written at").

## How to look

- Content like the real thing: real lengths of text, real amounts of data.
- Every state the change has: before, during, after, empty, error.
- The usual window width and a narrow one.
- The whole screen, not a crop around the changed part.

## How far to go

- Only what this change touched and what it moved, unless asked for more.
- Where the design is decided by someone else (a design file, a design system, a spec, a mock), that design is the answer: check that the change matches it. A doubt about the design is a note for its owner, never a change.
- Fix only what this change got wrong. Anything else found is reported in one line, and the user decides.
- A check costs minutes. If it grows past that, stop and report.
- `/mczkzk:ux-check` (screenshots shown to a reviewer who does not know the intent) only where the design is yours to decide, or when asked.

## Reporting

Say which states were looked at and which were not. What shows only in real use over time (following a long text, repeating an action) is named as not checked.
