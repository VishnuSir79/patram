# Design System — Patram (पत्रम्)

**Design System Version:** 1.0  
**Date:** 17 July 2026  
**Status:** Production design standard for the Android MVP  
**Platform:** Android phones  
**Authority:** [Product Constitution v1.1](./PRODUCT_CONSTITUTION.md), [Product Principles v1.0](./PRODUCT_PRINCIPLES.md), [PRD v1.1](./PRODUCT_REQUIREMENTS_DOCUMENT.md), [System Architecture v1.0](./SYSTEM_ARCHITECTURE.md), and [Flutter Architecture v1.0](./FLUTTER_ARCHITECTURE.md), all frozen for this design system

## Document Purpose

This document defines the visual and interaction design system for Patram's Android application. It turns Patram's constitutional character—composed, capable, respected; warm, exact, and restrained—into repeatable design decisions.

It defines design behavior, components, and tokens. It does not define new product features, application code, marketing identity outside the product, or implementation classes. Material 3 supplies familiar Android behavior; Patram supplies the visual character, hierarchy, language quality, and trust standard.

## Binding Visual Decisions

1. Patram's visual idea is **a quiet page with a strong spine**.
2. Content is visually primary. Interface chrome frames the document; it does not compete with it.
3. Warm paper neutrals, deep fig, and restrained copper replace the category-default blue, red, and neon-green scanner palettes.
4. Precision comes from alignment, typography, boundary lines, and state clarity—not dense controls or technical decoration.
5. Premium quality means excellent proportion, language, feedback, and finish. It does not mean gloss, gradients, glass effects, or excessive animation.
6. Indian roots appear through equal Latin–Devanagari typography, linguistic care, warm material sensibility, and pluralism—not ornamental motifs or national-color shorthand.
7. Privacy is communicated through conservative disclosure, quiet system states, protected previews, and clear boundaries—not locks and shields placed on every surface.
8. Material patterns remain familiar where familiarity reduces effort. Patram does not imitate another document product's composition, palette, icon treatment, scan modes, or cloud metaphors.
9. Every component has explicit light/dark, pressed, focused, disabled, error, loading, text-scale, and screen-reader behavior where applicable.
10. Accessibility is a release condition for the primary design, never a visual variant added afterward.

---

## 1. Design Philosophy

### Decision: Quiet page, strong spine

Patram's interface behaves like a carefully prepared page:

- **The page is quiet:** generous breathing room, warm neutral surfaces, low visual noise, and only one dominant action at a time.
- **The spine is strong:** decisive alignment, a visible path through the task, clear boundaries, honest states, and firm handling of consequential actions.
- **The content is the subject:** scans, reviewed text, titles, and user decisions receive visual priority over brand decoration.

### Why

People use Patram with material they may need, value, or worry about losing. A loud scanner aesthetic increases pressure; a generic file-manager aesthetic makes personal documents feel like anonymous inventory. The page metaphor makes the product calm and human, while the spine prevents calm from becoming vague or fragile.

### Design principles

| Principle | Design decision | Reasoning |
|---|---|---|
| Calm through hierarchy | One obvious next action, few simultaneous accents, stable layout | Reduces cognitive pressure without hiding consequences |
| Trust through evidence | State, storage boundary, progress, risk, and recovery are shown where relevant | Trust should come from understandable behavior, not claims |
| Precision through structure | Strong baseline alignment, controlled type scale, exact page framing | Precision feels dependable without looking clinical |
| Simplicity through restraint | Remove controls and decoration that do not serve the current task | Each additional element creates cognitive and maintenance cost |
| Privacy through conservative visibility | Content is absent from locked and recent-app states; notices are specific | Privacy is a boundary, not a decorative theme |
| Premium through finish | Refined typography, spacing, motion, and bilingual quality | Quality is felt in repeated details rather than visual theatre |
| Roots through language | Latin and Devanagari share equal hierarchy, care, and layout authority | Indian origin becomes product depth instead of costume |

### Distinctiveness guardrails

Patram must not borrow the recognizable visual shorthand of Google Drive, Adobe Scan, Microsoft Lens, or CamScanner.

- No cloud-blue primary system, multicolor file grid, or cloud-storage metaphor.
- No saturated red capture identity or urgency-led scanner chrome.
- No segmented camera mode carousel associated with office-tool scanning suites.
- No neon-green page detection, “magic” enhancement language, watermark cues, or promotional utility surfaces.
- No grid of bright file-type tiles, oversized floating camera button, AI sparkle iconography, or conversion upsell inside the core flow.

The reason is not difference for its own sake. Patram's differentiation is the visible expression of local control, calm review, and authorship. Familiar Android behaviors remain familiar; brand imitation does not.

## 2. Brand Personality

Patram is:

| Trait | Expressed as | Never expressed as | Reasoning |
|---|---|---|---|
| Calm | Low-noise surfaces, clear pacing, stable feedback | Empty screens, slow animation, muted contrast | Calm must reduce pressure without weakening usability |
| Trustworthy | Plain language, explicit boundaries, consistent recovery | Security badges, absolute claims, institutional stiffness | Trust is earned through conduct and comprehension |
| Precise | Strong alignment, careful typography, exact states | Dense grids, tiny type, technical jargon | Precision should increase confidence, not intimidation |
| Simple | Few choices at the moment they matter | Hidden consequences or unavailable control | Simplicity cannot become concealment |
| Private | Conservative disclosure and subdued sensitive states | Fear-led lock imagery or secrecy theatre | Privacy should feel ordinary and dependable |
| Premium | Material restraint, excellent typography, smooth performance | Metallic gradients, glass, luxury clichés | Premium quality is experienced, not announced |
| Rooted | Bilingual craft, warm material palette, cultural openness | Paisley, mandala, rangoli, temple forms, peacock motifs, saffron–green shorthand | Indian origin should deepen language and proportion, not become decoration |

### Voice in the interface

- Direct, specific, kind, and concise.
- Sentence case, never all caps for ordinary controls.
- No exclamation marks in routine success or promotional language in utility flows.
- No “magic,” “smart scan,” “perfect,” “military-grade,” “unbreakable,” or “AI-powered” claims.
- Actions use verbs: “Review text,” “Save document,” “Back up now,” “Move to Trash.”

**Why:** Language is part of the visual system. Calm typography cannot compensate for alarming, vague, or self-congratulatory copy.

## 3. Emotional Goals

The intended emotional sequence is:

| Moment | User should feel | Design response | Reasoning |
|---|---|---|---|
| First launch | “I understand where my documents will live.” | One composed explanation, balanced choices, Local Only visibly preselected | Clarity must precede trust |
| Before capture | “I know what to do.” | One visible Scan document action, no mode chooser | Reduces hesitation and avoids false complexity |
| During capture | “I am in control of the page.” | Clear boundary guidance, immediate shutter feedback, optional warnings | The scanner assists without taking authorship |
| During OCR | “Work is happening; I can stop safely.” | Honest page progress, current phase, visible cancel | Waiting becomes predictable and reversible |
| During text review | “I can see what Patram saw and correct it.” | Image and editable text together, visible uncertainty, no automation theatre | Makes machine output subordinate to judgment |
| After save | “My document is safe here and easy to find.” | Direct transition to the valid document, quiet confirmation | Completion should feel settled, not celebrated theatrically |
| During failure | “My work is still here; I know the next step.” | Consequence-first message, preserved state, one recovery action | Patram's character is most visible when something goes wrong |
| During backup/restore | “I understand what Patram can and cannot guarantee.” | Manual/current/stale state, specific external-boundary copy | Prevents false confidence about recovery |

The emotional signature remains:

> **I can breathe. I know where I stand. My document remains mine.**

## 4. Color System

### Color character

Patram uses four visual materials:

- **Paper:** warm off-whites and charcoal surfaces that reduce sterile software brightness.
- **Ink:** near-black and warm-white text with strong contrast.
- **Fig:** a deep, low-chroma purple-brown primary that feels composed, private, and distinctive.
- **Copper:** a restrained warm accent used for authorship, attention, and craft—not for every action.

**Why:** This palette separates Patram from blue cloud storage, red capture utilities, and green scanner detection while remaining calm and culturally open. Warmth suggests material pages without imitating handmade-paper or heritage themes.

### Light theme roles

| Token | Name | Value | Use | Reasoning |
|---|---|---:|---|---|
| `color.canvas` | Paper | `#F8F6F1` | App background | Warm enough to feel human; neutral enough for accurate document viewing |
| `color.surface` | Clear Paper | `#FFFFFF` | Cards, fields, elevated surfaces | Creates controlled separation without gray heaviness |
| `color.surface.subtle` | Fold | `#F1EEE7` | Quiet grouped regions | Adds hierarchy without shadow |
| `color.surface.strong` | Pressed Paper | `#E6E0D8` | Selected/pressed neutral surfaces | Visible state change that remains calm |
| `color.ink` | Ink | `#211E20` | Primary text and icons | 15.30:1 against Paper; exact and comfortable |
| `color.ink.muted` | Soft Ink | `#615B60` | Secondary text | 6.13:1 against Paper; subdued without becoming inaccessible |
| `color.primary` | Fig | `#583B52` | Primary action, focus emphasis, active state | Distinctive, sober, and 9.71:1 with white content |
| `color.primary.pressed` | Deep Fig | `#432C3E` | Pressed primary surface | Clear physical response without brightness flash |
| `color.on.primary` | White Ink | `#FFFFFF` | Content on Fig | High-contrast pairing |
| `color.primary.container` | Fig Wash | `#EADCE5` | Selected/status container | Carries brand tone without dominating large areas |
| `color.on.primary.container` | Dark Fig | `#3C2437` | Content on Fig Wash | 10.58:1 pairing |
| `color.accent` | Copper | `#9A5A38` | Rare accent, review attention, authorship detail | Warm distinction; 4.99:1 on Paper and 5.39:1 with white |
| `color.on.accent` | White | `#FFFFFF` | Content on Copper | Accessible pairing |
| `color.outline` | Graphite Edge | `#7D747A` | Meaningful boundaries and focus-independent outlines | 4.18:1 on Paper; visible for non-text elements |
| `color.outline.subtle` | Hairline | `#C9C2BD` | Dividers and low-emphasis card borders | Separates structure without visual clutter |
| `color.focus` | Focus Fig | `#7A4C70` | 2 dp keyboard/accessibility focus ring | 6.28:1 on Paper and distinct from ordinary border |
| `color.scrim` | Privacy Scrim | `#000000` at 60% | Dialogs, sheets, content shielding | Ensures foreground focus and obscures sensitive background detail |

### Semantic light roles

| Meaning | Strong / on-strong | Container / on-container | Use | Reasoning |
|---|---|---|---|---|
| Success | `#2D6A55` / `#FFFFFF` | `#DDEDE6` / `#174A39` | Completed verified operation | Green remains semantic, never the brand identity |
| Warning | `#7A5A13` / `#FFFFFF` | `#F2E7C5` / `#573E05` | Review needed, low confidence, stale backup | Ochre signals attention without alarm or neon |
| Error | `#A33B3E` / `#FFFFFF` | `#F5DDDE` / `#6D2028` | Failure or destructive consequence | Red is reserved, making it meaningful when used |
| Information | Fig roles | Fig Wash roles | Neutral explanation and product boundary | Avoids introducing a generic blue information system |

All listed text pairings exceed 4.5:1; strong semantic pairings exceed 5.3:1 and container pairings exceed 8:1.

### Usage rules

- Primary color occupies no more than roughly 15% of a typical content screen; Copper no more than roughly 5%.
- Large page imagery remains color-accurate and is never tinted by the theme.
- Color never carries state alone. Icon, label, shape, or position provides a second cue.
- Dynamic system color does not replace Patram's palette in v1. It would weaken brand recognition and make contrast/security review non-deterministic. Native Android behavior is preserved through interaction patterns, not palette surrender.
- Gradients are prohibited in product UI except unavoidable camera/image content.
- Disabled components use dedicated neutral tokens, not blanket opacity that can destroy legibility.

## 5. Typography System

### Typeface decision

Patram uses **IBM Plex Sans** for Latin and **IBM Plex Sans Devanagari** for Devanagari, with regular, medium, and semibold weights only. IBM publishes the family under the SIL Open Font License and explicitly supports UI use and Devanagari ([official IBM Plex source](https://github.com/IBM/plex)).

**Why:** The family is contemporary, precise, and human without resembling default Google product typography. Its coordinated Latin and Devanagari designs allow Indian roots to appear through equal typographic quality rather than decorative motifs. Three weights preserve hierarchy while controlling app size.

If device testing reveals a shaping, glyph, rendering, or size defect, replacement must preserve the same bilingual metrics and pass a typeface ADR; feature code cannot choose a fallback independently.

### Type scale

| Token | Size / line height | Weight | Use | Reasoning |
|---|---:|---:|---|---|
| `type.display` | 32 / 42 sp | 600 | Rare first-run or empty-state statement | Expressive enough for warmth without poster-like branding |
| `type.headline.large` | 28 / 38 sp | 600 | Primary screen heading | Clear entry point with Devanagari-safe leading |
| `type.headline.medium` | 24 / 34 sp | 600 | Major section or blocking state | Maintains hierarchy on compact phones |
| `type.title.large` | 20 / 30 sp | 600 | Document title, dialog title | Strong but not oversized against document content |
| `type.title.medium` | 18 / 27 sp | 500 | Card title, sheet title | Distinct from body without heavy weight |
| `type.body.large` | 16 / 25 sp | 400 | Primary reading and text editing | Comfortable for mixed scripts and long OCR review |
| `type.body.medium` | 14 / 22 sp | 400 | Secondary content, settings explanations | Compact but above Android's minimum guidance |
| `type.label.large` | 14 / 20 sp | 500 | Buttons, fields, prominent status | Legible control labeling without uppercase |
| `type.label.medium` | 12 / 18 sp | 500 | Metadata, chips, page count | Minimum interface scale; generous line height protects Devanagari marks |
| `type.support` | 12 / 18 sp | 400 | Helper text, timestamps, stable error code | Lowest-emphasis readable text; never used for essential consequences alone |

### Typography rules

- User text and interface text honor Android font scaling through at least 200%.
- No essential interface text is smaller than 12 sp.
- Devanagari letter spacing remains zero. Latin tracking is also zero by default; labels may use at most +0.1 sp when optically required.
- All caps are prohibited for ordinary actions and headings; it breaks bilingual parity and reads as pressure.
- Semibold is the maximum common weight. Bold is reserved for rare emphasis inside user content, not hierarchy.
- Italics are not used for Hindi interface text and are avoided for important English state because script parity and legibility matter more than stylistic emphasis.
- Tabular numerals are used only where changing numeric alignment matters, such as page progress or storage measurement.
- Text is left-aligned in both English and Hindi. Centered text is limited to short empty-state messages.
- Line length for explanatory copy targets 45–75 Latin characters or the natural Devanagari equivalent; large-screen content remains width-bounded.
- Truncation is allowed only for user titles in bounded list contexts, never for privacy, deletion, backup, error, or permission consequences.

## 6. Iconography

### Visual grammar

Patram uses a custom coherent outline icon family built on a 24 dp grid:

- 1.75 dp optical stroke;
- rounded joins with mostly square/open terminals;
- simple geometry and generous internal negative space;
- no more detail than remains clear at 20–24 dp;
- filled forms only for a selected state or semantic status where outline alone is ambiguous.

**Why:** Familiar silhouettes preserve Android learnability, while Patram's consistent stroke and open terminals prevent the interface from looking like an assembled Material icon demo or a competitor clone.

### Rules

- Back, search, close, overflow, settings, delete, rotate, crop, flash, zoom, and system handoff retain familiar Android meaning.
- Patram-specific icons—document spine, text review, encrypted archive—use the same geometry and must pass comprehension tests without labels before being accepted. Labels remain present where consequence matters.
- The camera/scanner icon depicts a page boundary, not a sparkle, magic wand, robot, cloud, or file conversion.
- The privacy icon is used only at an actual privacy boundary; repeated shields dilute meaning.
- The success, warning, and error glyphs pair with words and color.
- Icons are not placed inside colored circles by default. Containers appear only when they clarify hierarchy or touch target.
- Visual icon size is normally 24 dp inside a minimum 48 dp target; dense metadata icons may be 18–20 dp but are not independently interactive.
- Mirroring follows Android conventions. Directional icons mirror where meaning is directional; document, camera, lock, and script icons do not.
- Custom cultural symbols, calligraphic ligatures, or ornamental glyphs are prohibited.

## 7. Grid & Spacing System

### Base grid

Patram uses a 4 dp base grid and an 8 dp dominant rhythm.

| Token | Value | Use | Reasoning |
|---|---:|---|---|
| `space.0` | 0 dp | Intentional edge contact | Makes zero spacing explicit |
| `space.0_5` | 2 dp | Optical correction only | Supports stroke/icon alignment without fragmenting layout rhythm |
| `space.1` | 4 dp | Tight internal relation | Smallest normal layout unit |
| `space.2` | 8 dp | Icon-label gap, compact grouping | Establishes the primary rhythm |
| `space.3` | 12 dp | Related control spacing | Allows density without crowding |
| `space.4` | 16 dp | Standard internal padding | Familiar Android comfort |
| `space.5` | 20 dp | Default phone screen margin | Gives Patram a calmer editorial frame than category-standard dense utilities |
| `space.6` | 24 dp | Section separation, spacious card padding | Makes hierarchy visible without dividers |
| `space.8` | 32 dp | Major section break | Separates task phases |
| `space.10` | 40 dp | Empty-state/hero composition | Creates calm without wasting the viewport |
| `space.12` | 48 dp | Large separation and minimum target reference | Aligns layout and accessibility rhythm |
| `space.16` | 64 dp | Rare hero or bottom-safe separation | Prevents arbitrary large gaps |

### Layout rules

- Default horizontal phone margin is 20 dp. It may reduce to 16 dp below 360 dp usable width and increase to 24–32 dp on larger phone widths.
- Readable content is capped at 640 dp and centered if the app runs on a larger surface; v1 does not create a tablet-specific layout.
- Components align to one of two vertical axes: the **content edge** and the optional **spine edge**. The spine is a 2 dp semantic rail used sparingly for selected/review states.
- A-series document thumbnails preserve the approximate 1:1.414 page proportion where source ratio is unknown. Actual page imagery is never cropped merely to fit the token ratio.
- Baselines, not bounding boxes, align mixed text and icons.
- Spacing communicates grouping before dividers or color blocks are added.
- At 200% font scale, vertical spacing may grow and layouts may reflow; tokens are minimum relationships, not fixed container heights.

## 8. Elevation & Shadows

Patram is primarily tonal and outlined, not shadow-led.

| Token | Light treatment | Dark treatment | Use | Reasoning |
|---|---|---|---|---|
| `elevation.0` | No shadow | No shadow | Canvas, standard content | Flatness keeps document content primary |
| `elevation.1` | 0 1 dp 2 dp black at 8% plus subtle outline | One tonal surface step plus outline | Interactive card or sticky control | Small separation without floating-card clutter |
| `elevation.2` | 0 2 dp 8 dp black at 10% | Two tonal surface steps plus outline | App bar after scroll, contextual menu | Communicates overlap and scroll relation |
| `elevation.3` | 0 8 dp 24 dp black at 14% | Strong surface step plus outline and scrim | Modal sheet and dialog | Reserves strongest depth for focus and consequence |

### Rules

- Static document cards normally use `elevation.0` with an outline. Elevation appears on interaction or real overlap.
- No component exceeds `elevation.3` in v1.
- Colored shadows, inner shadows, glow, glass blur, and neumorphism are prohibited.
- Dark theme uses tonal separation and outlines because black shadows disappear and white glows feel artificial.
- Scrolling changes elevation only when one surface actually passes under another.

**Why:** Restrained depth feels precise and premium, improves dark-theme predictability, and prevents Patram from resembling card-heavy cloud file products.

## 9. Border Radius System

| Token | Value | Use | Reasoning |
|---|---:|---|---|
| `radius.none` | 0 dp | Full-bleed page imagery, precise crop edges | A document page should remain geometrically truthful |
| `radius.small` | 4 dp | Small status container, focus detail | Adds finish without softening precise elements |
| `radius.field` | 10 dp | Text fields and editing regions | Comfortable for touch, still document-like |
| `radius.control` | 12 dp | Buttons, search bar, cards | Patram's standard shape; distinctive without becoming pill-shaped |
| `radius.panel` | 16 dp | Dialogs, large panels | Gives consequential surfaces calm separation |
| `radius.sheet` | 20 dp top corners | Modal bottom sheets | Signals a temporary layer while respecting Android convention |
| `radius.full` | 999 dp | Circular icon/shutter controls only | Prevents pill shapes from becoming a generic default |

### Rules

- A component uses one radius token; arbitrary radii are prohibited.
- Nested radii reduce by at least 4 dp so inner and outer curves remain visually related.
- Buttons and search are rounded rectangles, not pills.
- Page thumbnails use 4 dp only at the card-preview boundary; the visible scanned page itself remains square-cornered.
- Destructive state does not change radius. Consequence is communicated through wording, icon, and semantic color.

**Why:** Moderate radii add warmth while the page and crop remain exact. Excessive pills would make Patram feel like a generic consumer dashboard rather than a composed document tool.

## 10. Buttons

### Button hierarchy

| Variant | Treatment | Use | Reasoning |
|---|---|---|---|
| Primary | Fig fill, white label/icon, 52 dp minimum height, 12 dp radius | One main safe action per screen | Creates an obvious path without multiple competing accents |
| Secondary tonal | Fig Wash fill, Dark Fig content | Important alternative that is not equal to primary | Maintains hierarchy with softer brand presence |
| Secondary outline | Clear/Paper surface, 1 dp Graphite Edge, Ink content | Neutral secondary action | Precise boundary works well near document content |
| Tertiary text | No container, Fig content, 48 dp target | Low-emphasis contextual action | Avoids unnecessary boxes while retaining touch/accessibility |
| Destructive | Error outline/text by default; Error fill only in final destructive confirmation | Permanent delete and Erase All | Red remains rare and proportional to consequence |
| Icon | 24 dp glyph in 48 dp minimum target | Familiar compact actions | Preserves layout while meeting Android target requirements |

### Rules

- Labels are explicit verbs in sentence case. “Yes,” “OK,” and unlabeled icons are not used for consequential actions.
- The Library's Scan document action is an extended labeled button aligned to the content spine, not an oversized circular camera FAB. This preserves one-tap access while distinguishing Patram from scanner utilities.
- Horizontal padding is 20 dp for labeled buttons; icon-label gap is 8 dp.
- Primary and secondary labeled buttons normally have a 52 dp minimum height; compact contextual buttons may be 48 dp.
- A screen has one visually dominant primary button. A modal has one final action.
- Pressed state uses Deep Fig or a 10% content-color state layer and immediate haptic feedback only where Android convention supports it.
- Focus state uses a 2 dp external Focus Fig ring with 2 dp separation.
- Disabled state uses dedicated neutral surface/text roles and remains legible; it never relies on low opacity alone.
- Loading state keeps button width and label context stable, adds a small progress indicator, disables duplicate activation, and changes copy only when clarity improves.
- Destructive and cancel actions maintain balanced visual weight; cancel is never hidden or made difficult to find.

**Why:** Labeled, moderately rounded controls feel more precise and trustworthy than floating icon-first scanning controls. Stable button geometry prevents progress and error states from causing visual jumps.

## 11. Text Fields

### Base field

- Minimum 56 dp single-line height; multiline fields size to content/task.
- Clear Paper surface with 1 dp Graphite Edge; 2 dp Fig border on focus; 2 dp Error border on invalid committed input.
- 10 dp radius and 16 dp horizontal padding.
- Persistent visible label for consequential or ambiguous input; helper/error text below the field.
- Body Large input style; Label Medium supporting text.

**Why:** A fully bounded field is easier to recognize at low contrast, high text scale, and in dense review screens than an underline-only field. Persistent labels prevent context loss after entry.

### State rules

- Placeholder is an example or hint, never the only label.
- Error appears after meaningful validation timing, not while the user is still composing an incomplete value.
- Error message states what needs correction, not simply “Invalid.”
- Success borders are not shown for routine valid input; constant green validation adds noise.
- Clear buttons and password-reveal controls have 48 dp targets and spoken labels.
- Read-only fields look distinct from disabled fields and explain why editing is unavailable when relevant.
- Autofill, keyboard type, capitalization, and input action match the field's purpose without altering user-authored document text.
- Recovery-passphrase fields use masked text by default, an explicit reveal control, no decorative strength meter, and plain irreversible-loss guidance outside the field.
- The OCR editor uses the same bilingual Body Large typography, preserves line breaks, and does not use monospace because scanned language is human content, not code.
- User-entered mixed Latin–Devanagari text is never visually normalized or auto-corrected by the design layer.

## 12. Search Bar

### Specification

- Always visible within the Library's primary content flow.
- 52 dp minimum height, 12 dp radius, Clear Paper or Fold surface, 1 dp subtle outline.
- Search icon at the leading edge; plain-language placeholder such as “Search documents.”
- Clear action appears only after input; its target is 48 dp.
- Focus uses a 2 dp Fig outline and no layout shift.
- Search results remain in the Library; the bar does not become a separate screen or modal route.

### Rules

- No microphone, camera, filter, AI sparkle, semantic-search prompt, or promotional suggestion in v1.
- Search terms are not displayed as history or recent chips.
- The query is never echoed into logs or analytics.
- Result count is secondary text and announced accessibly after results settle; it must not interrupt on every keystroke.
- A match snippet emphasizes the term with weight and a subtle Fig Wash background, not color alone.
- “No match” retains the query and explains that Patram searches approved titles and reviewed text.

**Why:** The search bar is Patram's retrieval promise made visible. A stable rectangular field feels like a precise tool, while removing microphone/filter/AI affordances prevents feature theatre and competitor resemblance.

## 13. Cards

### Document card

Patram uses a vertical list of horizontal document cards, not a colorful file grid.

- Clear Paper surface, 1 dp Hairline outline, 12 dp radius, no default shadow.
- 20 dp internal padding; 12–16 dp between thumbnail and text.
- Small page-proportion thumbnail at the leading edge.
- Title uses Title Medium; scan date and page count use Label Medium / Soft Ink.
- The whole card has one clear open action; overflow remains a separate 48 dp target.
- Search-result cards add page number and a short reviewed-text snippet.
- Trash cards add a warning icon and explicit retention countdown without changing the entire card to red.

### State treatment

- Pressed: Pressed Paper surface and subtle `elevation.1`.
- Focused: 2 dp Focus Fig outer ring.
- Selected/relevant page state: 2 dp Fig spine rail plus text label where needed.
- Unavailable/recovery state: preserve title only if authorized, show an explicit status and next action.

### Prohibitions

- No file-type color tiles, cloud badges, decorative gradients, category colors, favorite stars, checkboxes, or swipe-only actions in v1.
- Thumbnails are not rounded/cropped into decorative squares; they show the page faithfully.
- Cards do not expose content in locked or recent-app states.

**Why:** A quiet list improves title and metadata scanning at the 100-document MVP scale, avoids Drive-like file grids, and gives personal documents the dignity of records rather than colorful assets.

## 14. Bottom Sheets

### Use

Modal bottom sheets are reserved for short, contextual, low- to medium-risk choices that benefit from remaining connected to the current document—for example, choosing among existing non-destructive document actions. They are not the default container for every menu.

### Specification

- Clear Paper/surface background, 20 dp top radii, `elevation.3`, Privacy Scrim.
- 32 × 4 dp drag handle using Outline Subtle.
- 20 dp horizontal padding, 16 dp top content padding after the handle, and safe-area-aware bottom padding.
- Clear title when context is not obvious; each row has at least a 52 dp height and 48 dp target.
- Content height wraps the choices up to a safe maximum, then scrolls; no nearly full-screen sheet pretending not to be a screen.

### Rules

- Destructive irreversible confirmation uses a dialog, not a casual sheet row alone.
- No nested sheets, carousel sheets, promotional sheets, or automatic sheet on app launch.
- Back and scrim dismissal are allowed only when dismissal is safe and equivalent to cancel.
- The background is obscured enough that sensitive text is not readable through the scrim.
- TalkBack focus moves into the sheet and returns to the invoking control on dismissal.

**Why:** Bottom sheets preserve context and native Android familiarity, but restraint prevents them from becoming hidden navigation or a source of accidental destructive action.

## 15. Dialogs

### Use

Dialogs are for consequence-specific decisions that need focused attention: discard unsaved work, permanent deletion, Empty Trash, Erase All, or replace the current collection after a validated restore.

### Specification

- 16 dp radius, `elevation.3`, Privacy Scrim, 24 dp padding.
- Width fits content between 280 and 560 dp; phone dialogs maintain 24 dp screen clearance.
- Title uses Title Large; explanation uses Body Medium with comfortable line length.
- Actions appear in Android reading order: safe/cancel first, final action last. At 200% text scale they stack vertically without truncation.

### Copy and action rules

- Title names the consequence: “Delete permanently?” rather than “Are you sure?”
- Body states what will be removed, what remains, and whether recovery is possible.
- Buttons use explicit verbs: “Keep editing,” “Discard pages,” “Delete permanently.”
- Destructive fill appears only for the final irreversible action.
- No illustration, warning triangle larger than the title, countdown timer, forced delay, or repeated confirmation beyond proportional risk.
- Dialog dismissal cannot imply success; cancelling returns to the unchanged state.

**Why:** Consequence-specific dialogs protect reversibility without training users to approve generic warnings. The design is serious without becoming alarming.

## 16. Navigation

### Structure

Patram uses one shallow stack with the Library as home.

- No bottom navigation, navigation rail, hamburger drawer, tabs, or nested shell in v1.
- Standard Android top app bars and system Back behavior are preserved.
- Library exposes Settings and Trash as secondary icon actions and Scan document as the single primary action.
- Capture, Page Review, OCR, Text Review, and title approval form one visually continuous workflow with clear phase/progress labeling.
- System authentication, document destinations, Sharesheet, and browser remain recognizable Android system surfaces.

### Top app bars

- 64 dp nominal content height with safe-area handling; may collapse only where it improves reading.
- Clear/Paper surface; no default brand-color slab.
- Screen title uses Title Large or Headline Medium according to hierarchy.
- Leading Back appears only when the system stack has a parent.
- Maximum two visible trailing actions; additional low-frequency actions use overflow.
- On scroll overlap, add `elevation.2` or tonal separation—never a heavy shadow.

### Transitions

- Forward navigation uses a short shared-axis horizontal/opacity transition; reverse mirrors direction.
- Lock appears as an immediate privacy boundary, not a playful route animation.
- System-surface transitions use platform behavior.

**Why:** A shallow native structure makes Patram feel like a focused Android tool rather than a document suite. Neutral app bars keep user content visually dominant.

## 17. Progress Indicators

### Progress hierarchy

| Type | Use | Treatment | Reasoning |
|---|---|---|---|
| Immediate acknowledgement | Input accepted; work begins | State layer/haptic within 100 ms | Prevents repeated activation |
| Linear determinate | OCR pages, export, backup, restore when measurable | 4 dp track with page/phase text | Communicates honest completion and supports cancellation |
| Linear indeterminate | Work exceeds one second but total is temporarily unknowable | Restrained Fig bar with explanatory phase | Shows activity without invented percentage |
| Circular compact | Bounded local wait inside a control | 20–24 dp, short duration | Fits controls without becoming the main message |
| Full blocking state | Migration/recovery that prevents safe access | Centered status, explanation, no document preview | Protects content and explains why access waits |

### Rules

- Work expected to exceed one second has visible progress and a plain-language phase.
- OCR shows “Recognizing page 3 of 12,” not a false generic percent.
- Cancellation remains visible when the operation is cancellable and states what is preserved.
- Progress indicators do not use rainbow color, shimmer, orbiting illustrations, or celebratory completion animation.
- A spinner never replaces a button label without retaining context.
- Screen readers receive throttled meaningful updates, not every frame or percentage point.
- Completion transitions directly to the useful result or stable status.

**Why:** Honest progress makes performance feel dependable. Decorative motion would hide uncertainty rather than reduce it.

## 18. Empty States

### Composition

An empty state contains:

1. a small Patram page-and-spine line illustration or icon;
2. a clear title;
3. one sentence explaining the state without blame; and
4. one relevant action when action is possible.

It uses no more than 240 dp of vertical illustration/content before the action on an ordinary phone.

### Required MVP states

| State | Message intent | Action | Reasoning |
|---|---|---|---|
| No documents | Explain that scans will appear and be searchable here | Scan document | Leads directly to value without tutorial content |
| No search match | Explain title/reviewed-text scope | Clear or edit search | Does not imply the document is absent or blame OCR |
| Recoverable draft | Explain preserved unfinished work | Continue review | Makes interruption survivable |
| Empty Trash | Confirm there is nothing awaiting deletion | Return to Library | Avoids filling the surface with management options |
| Backup not created | Explain manual recovery boundary only inside relevant settings | Back up now | Keeps Local Only users free from repeated pressure |

### Rules

- No sad faces, mascots, confetti, guilt, “lonely here,” or conversion copy.
- No culturally ornamental empty-state art.
- Illustration uses Ink/Soft Ink and one Fig or Copper detail only.
- Empty states are left-aligned to the content spine except very short no-result states that test better centered.

**Why:** Empty states should orient and release the user, not manufacture emotion or add a second brand performance.

## 19. Error States

### Hierarchy

| Scope | Placement | Treatment | Reasoning |
|---|---|---|---|
| Field/input | Directly below the field | Error text, icon, 2 dp error border | Keeps correction at the source |
| Page-specific OCR/capture | On the page review panel | Error container plus image/text context and Retry/manual action | Preserves page association and authorship |
| Operation | Near progress/action region | Error container, preserved-work statement, one recovery action | Shows consequence without replacing the whole task |
| Screen-blocking | Dedicated bounded state | Title, what is safe, next step, stable code | Used only when normal content cannot be trusted or accessed |
| Integrity/security | Focused fail-closed state | No partial content preview; exact safe consequence | Prevents ambiguity from exposing or corrupting work |

### Rules

- Error color is always paired with an icon and explicit wording.
- First sentence states what did not complete; second states what remains safe; action states the next step.
- Raw exception, path, provider name, archive detail, OCR content, or stack trace never appears.
- Stable support code uses Support typography and Soft Ink, visually secondary to the recovery message.
- Errors do not automatically disappear if the consequence still exists.
- Retry is offered only when safe. Wrong passphrase does not trigger automatic repeated attempts; restore failures never imply partial success.
- Low storage messaging states the practical recovery action without requiring users to understand bytes when a clearer estimate is available.

**Why:** A calm error is not a vague error. Precise consequence and preserved-work language reduce fear while maintaining truth.

## 20. Success States

Success is usually shown by the new stable state, not a separate celebration.

| Outcome | Success treatment | Reasoning |
|---|---|---|
| Document saved | Open the valid Document Viewer; title/page count confirm result | The document itself is the useful proof |
| Title updated | New title appears; optional brief neutral confirmation | Avoids interrupting reading |
| Moved to Trash | Return to Library/appropriate destination with concise status | Trash already provides recovery; no extra ceremony |
| Restored from Trash | Document returns to Library and search | State change proves success |
| Export generated/handed off | State only what Patram completed | Avoids claiming remote destination success |
| Backup created | Settings shows Current and last successful time | Persistent status is more trustworthy than a toast |
| Restore completed | Restored Library opens with clear completion message | Confirms replacement without exposing details early |

### Rules

- Use success green only for a verified terminal outcome.
- No confetti, fireworks, applause, rating prompt, streak, badge, or exaggerated check animation.
- Brief confirmations last long enough for comprehension and are announced once; important status remains visible in context.
- Success cannot conceal a remaining limitation. A system handoff is not described as remote upload completion.

**Why:** Quiet completion leaves the user composed and capable. Celebration would compete with the document and encourage activity as a goal.

## 21. Scanner Overlays

### Visual concept: open page frame

The scanner overlay uses four open corner brackets and a slightly stronger 2 dp left **spine** guide. It does not draw a neon closed rectangle around the page.

**Why:** Open corners preserve visibility of the physical document and create Patram's page/spine signature without copying green scanner detection frames.

### Overlay specification

- Camera outside-region scrim: near-black at 48–60%, adjusted to keep controls legible.
- Boundary guides: white at high contrast with a subtle dark keyline; Fig/Copper may mark a stable boundary only when paired with a check/status label.
- Default guide stroke: 2 dp; active corner: 3 dp maximum.
- Top controls: Cancel/back, flash when supported, and concise page count; all 48 dp targets.
- Bottom area: one-line guidance or quality warning, familiar circular shutter with a Fig center and white ring, and access to captured-page review.
- The shutter remains familiar because capture is a high-frequency physical action; distinctiveness comes from the page frame, palette, and workflow—not by making the shutter difficult to recognize.

### State rules

- Boundary detection is a proposal. It never visually claims certainty or auto-captures in v1.
- Stable detection adds a check icon and short label; color alone does not communicate readiness.
- Blur, darkness, brightness, and incomplete-page warnings use warning container plus text. They do not block Keep.
- Guidance does not pulse continuously. One short transition may acknowledge a changed state.
- No mode carousel, document type selector, filter strip, beauty effect, AR decoration, or AI/magic label.
- Camera imagery remains full-color and unfiltered during capture. Enhancement is previewed later in Page Review.
- TalkBack announces control purpose and guidance state without reading camera contents. Haptic cues supplement but never replace visible/semantic feedback.

## 22. OCR Review Screen Principles

### Primary rule

The page image and its recognized text must remain visible in the same review context before save. Machine output is visually labeled and fully editable; the page remains the visual authority.

### Portrait composition

- Top app bar: “Review text” and `Page n of total`.
- Upper image panel: approximately 35–42% of available content height at normal text scale, showing the full page at the available scale.
- Lower editing panel: the remaining space, Clear Paper surface, 10 dp field radius, bilingual Body Large text.
- A 2 dp Fig spine relates image and text panels without implying the text replaced the image.
- Previous/Next page actions have 48 dp targets and remain reachable near the page indicator.
- At large text scale, the image becomes a smaller persistent preview while the editor receives space; both remain in the same semantic screen without clipping required controls.

**Why:** Side-by-side is too narrow on most phones; an ordered vertical split supports direct comparison, keyboard use, and mixed-script editing without hiding either source.

### Recognition states

| State | Visual treatment | Required wording/action | Reasoning |
|---|---|---|---|
| Recognized | Neutral “Recognized text” label | Editable content | Avoids implying verified truth |
| Low confidence | Warning icon/container at page level | “Review this page carefully” | Makes uncertainty visible without guessing which glyph is wrong |
| Failed | Error/status container and empty editor | “Text not recognized,” Retry, manual entry | Never invents text or hides failure |
| Reviewed unchanged | Small reviewed status with icon and text | Continue | User acceptance is explicit even without edits |
| Edited | “Edited” status in Soft Ink | Continue | Distinguishes user authorship without over-celebrating |

### Interaction rules

- Do not highlight uncertain characters unless the OCR engine provides calibrated character-level evidence; page-level uncertainty must not be visually fabricated.
- Accept All is placed after the user sees the review model. Flagged/failed pages remain listed with warning/error icon and label at the confirmation point.
- Text editing preserves line breaks, punctuation, digits, Latin, and Devanagari. No automatic rewriting or spelling correction is visually implied.
- Saving is unavailable until Text Review has been presented/accepted and the title phase has been shown.
- The title phase remains in the same workflow surface. The field label is “Suggested title,” with helper text “Suggested from your reviewed text.” No sparkle, robot, or AI icon is used.
- The title field is immediately editable and visually equivalent to user-authored input after editing.
- Unsaved edits use a quiet persistent draft indicator only when necessary. Leaving invokes a consequence-specific decision; no silent discard.
- Keyboard appearance must not cover page navigation, save, error, or review status; the layout resizes rather than placing essential actions behind overlays.

### Accessibility

- Focus order is page identity → image description/action → recognition status → text editor → page navigation → continue.
- Recognized text is not automatically read in full when the screen opens; the user chooses to enter the editor.
- Status is announced once when it changes.
- At 200% text scale, page comparison remains possible without clipped controls or fixed-height editor text.

## 23. Motion & Animation Rules

Motion explains state and relationship. It does not entertain, delay, or conceal work.

### Duration tokens

| Token | Duration | Use | Reasoning |
|---|---:|---|---|
| `motion.none` | 0 ms | Privacy lock, reduced-motion substitution, immediate state | Some boundaries should not animate |
| `motion.quick` | 100 ms | Press, focus, small state layer | Feels immediate and meets fast-over-flashy principle |
| `motion.standard` | 180 ms | Component state and short content transition | Long enough to perceive, short enough not to obstruct |
| `motion.deliberate` | 260 ms | Screen transition, sheet/dialog entrance | Explains spatial relationship without sluggishness |
| `motion.emphasis` | 360 ms maximum | Rare major recovery/completion reorientation | Caps expressive motion before it becomes performance |

### Easing tokens

- `motion.ease.standard`: fast start, gentle finish for state changes.
- `motion.ease.enter`: decelerating entrance for new surfaces.
- `motion.ease.exit`: accelerating exit for dismissed surfaces.
- `motion.ease.linear`: progress only, never navigation.

Exact easing curves live in the token source and are shared across design/implementation; features cannot invent curves.

### Rules

- Interaction acknowledgment appears within 100 ms.
- Common navigation completes within 260 ms.
- Animations are interruptible and never delay an available action.
- No bounce, elastic overshoot, parallax, looping ambient motion, particle effect, confetti, shimmer skeleton, page-flip imitation, or ornamental loading illustration.
- OCR, export, backup, and restore progress is driven by real state rather than a decorative animation timeline.
- Scanner guide changes use a single quick transition, not continuous pulsing.
- Reduced-motion mode removes translation/scale where practical, uses immediate state or a ≤100 ms crossfade, and preserves all meaning.
- Image zoom and keyboard movement follow platform physics because replacing learned motion would reduce native feel.

**Why:** Patram should feel responsive and settled. Restraint protects battery, comprehension, and users sensitive to motion.

## 24. Dark Theme

Dark theme follows the Android system setting. There is no manual theme chooser in v1.

### Dark color roles

| Token | Value | Use / pairing | Reasoning |
|---|---:|---|---|
| `color.canvas` | `#171416` | App background | Warm near-black reduces glare without OLED-black harshness |
| `color.surface` | `#201C1F` | Standard surface | First tonal step |
| `color.surface.subtle` | `#292327` | Grouped region | Replaces weak dark shadows |
| `color.surface.strong` | `#352D32` | Selected/raised surface | Clear hierarchy without glow |
| `color.ink` | `#F4EEF2` | Primary text; 15.99:1 on canvas | Warm white avoids blue cast |
| `color.ink.muted` | `#C9BEC5` | Secondary text; 10.15:1 on canvas | Remains highly readable |
| `color.primary` | `#D7B8CC` | Primary emphasis | Softer light fig prevents saturated glare |
| `color.on.primary` | `#35222F` | Content on primary; 8.17:1 | Accessible paired role |
| `color.primary.container` | `#503747` | Selected/status container | Brand depth without large bright area |
| `color.on.primary.container` | `#F3DFEC` | Content on container; 8.38:1 | Accessible paired role |
| `color.accent` | `#E0A27C` | Rare copper accent | Warm visibility; 7.73:1 with dark content |
| `color.on.accent` | `#321508` | Content on accent | Accessible pairing |
| `color.outline` | `#988B93` | Meaningful boundaries; 5.62:1 on canvas | Prevents surfaces blending together |
| `color.outline.subtle` | `#554B50` | Dividers | Low-emphasis structure |
| `color.focus` | `#E1B5D3` | Focus ring | Clearly visible on all dark surfaces |

### Dark semantic roles

| Meaning | Strong / on-strong | Container / on-container |
|---|---|---|
| Success | `#7FC7A8` / `#10291F` | `#1D4938` / `#BFEBD7` |
| Warning | `#E8C576` / `#2A1E00` | `#4C3B10` / `#FFE5A0` |
| Error | `#FFB3B5` / `#4C0007` | `#5E252B` / `#FFDADB` |

Strong and container pairings exceed 7.7:1.

### Dark-theme rules

- Dark theme is designed role by role, not produced by inverting light colors.
- Large bright Fig surfaces are avoided; primary color is concentrated on actions and small active states.
- Document page images remain unaltered. Their surrounding viewer canvas becomes dark, but Patram never dims, warms, or inverts the document itself.
- OCR editor uses a dark surface with warm-light text; the page preview remains visually authoritative and color-accurate.
- Dark elevation uses tonal steps and outlines, not white shadows or glow.
- Camera preview and scanner overlay retain camera-optimized contrast independent of app theme.
- No pure-black/OLED option or user theme control is added in v1.

**Why:** A purpose-built dark theme protects legibility and document fidelity. Automatic inversion would distort semantic colors and scanned pages.

## 25. Accessibility Design Rules

Android's current quality guidance requires at least 48 dp touch targets, 4.5:1 contrast for small text, and 3:1 for large text and meaningful graphics ([Android core quality](https://developer.android.com/develop/adaptive-apps/quality-guidelines/core-app-quality), [Android accessibility guidance](https://developer.android.com/design/ui/mobile/guides/foundations/accessibility?hl=en)). Patram treats these as minimums.

### Non-negotiable rules

1. Every interactive target is at least 48 × 48 dp; primary actions are normally 52–56 dp high.
2. Small/normal text meets at least 4.5:1; large text and meaningful non-text graphics meet at least 3:1. Patram's primary palette targets higher ratios.
3. Meaning never depends on color, sound, haptic, motion, position, or gesture alone.
4. All core flows remain complete with TalkBack and at 200% font scale.
5. Focus order matches visual/task order and remains visible with a 2 dp focus ring.
6. Every icon-only action has a concise accessible label; decorative icons are hidden from semantics.
7. Dynamic status and progress announcements are meaningful and throttled.
8. Swipe, pinch, drag, and camera gestures have visible alternatives where the outcome is required.
9. Reduced motion preserves state, order, and feedback without spatial animation.
10. Time is not used to pressure decisions. Transient messages remain long enough to understand; essential information persists.
11. Error text identifies consequence and recovery in words; fields do not rely on red borders alone.
12. Document content is not automatically announced or exposed before the user chooses to access it.

### Text and layout

- Body text starts at 14–16 sp; support text never carries the sole critical message.
- Controls grow or wrap with text; fixed heights become minimums.
- Buttons may stack vertically; titles may wrap; dialogs and sheets may scroll.
- Mixed-script strings are tested for shaping, clipping, line breaking, numerals, and punctuation.
- User titles may ellipsize in Library cards but expose the full title on the document screen and to TalkBack.

### Touch and motor access

- Adjacent targets have at least 8 dp visual separation or non-overlapping 48 dp hit areas.
- Destructive actions are not adjacent to the dominant safe action without clear spacing and hierarchy.
- Drag handles are never the only means to reorder pages; visible move controls/accessibility actions remain available.
- Pinch zoom has visible zoom alternatives where necessary for reading.

### Vision and cognition

- Avoid dense icon rows, hidden gestures, ambiguous abbreviations, justified text, flashing, and rapidly changing regions.
- One screen communicates one dominant task.
- Instructions remain in context until no longer needed.
- Privacy and loss warnings use direct short paragraphs with bullets only when scanning materially improves comprehension.

### Testing gate

Every component spec includes normal, dark, focused, disabled, error, 200% text, and TalkBack states. Automated contrast/target/semantics checks and manual tests on representative physical devices are release-blocking for core flows.

## 26. Component Naming Conventions

Design names must reveal purpose, hierarchy, and variant without exposing Flutter implementation.

### Pattern

`Category / Component / Variant / State`

Examples:

- `Action / Button / Primary / Default`
- `Input / Text Field / Passphrase / Error`
- `Document / Card / Search Result / Focused`
- `Review / OCR Text Editor / Low Confidence / Editing`
- `Scanner / Boundary Guide / Stable / Dark Camera`

### Naming rules

- Use product meaning, not shape alone: `Document Card`, not `Rounded Rectangle 12`.
- Use `Primary`, `Secondary`, `Tertiary`, and `Destructive` only for action hierarchy.
- Use standard state names in this order: Default, Hover where relevant, Focused, Pressed, Selected, Loading, Disabled, Error.
- Use `Compact` and `Comfortable` only when both are intentionally supported; do not name arbitrary size variants.
- Patram-specific compound components use clear names: `Privacy Notice`, `Document Card`, `Backup Status`, `Page Review Canvas`, `OCR Text Editor`, `Recognition Status`, `Document Spine Indicator`.
- Avoid brand prefixes on every primitive. `Patram` is reserved for exported system-level patterns where collision would otherwise occur.
- Avoid `Smart`, `Magic`, `AI`, `Pro`, `Premium`, `New`, `Modern`, `V2`, `Misc`, or implementation-library names.
- Figma/component names, documentation names, analytics-free test identifiers, and engineering semantic names map one-to-one.

**Why:** Stable semantic names survive visual refinement and platform implementation changes. Shape- or framework-based names create duplicates and weaken ownership.

## 27. Design Tokens

### Token architecture

Tokens are the single source of design truth across design files, documentation, and implementation. The canonical token source uses platform-neutral values; Flutter consumes generated mappings but does not define alternate values.

Token layers:

1. **Reference tokens:** raw palette and measured values.
2. **Semantic tokens:** meaning such as canvas, ink, primary, warning, control radius.
3. **Component tokens:** rare component-specific aliases when a semantic token is insufficient.

**Why:** Semantic indirection allows dark theme, accessibility change, and brand refinement without editing every component. Component tokens remain rare so the system does not become ungovernable.

### Naming syntax

`category.role.variant.state`

Rules:

- lowercase dot notation;
- names express meaning, not current color or widget implementation;
- state is last;
- light/dark values are modes of the same semantic token, not different token names;
- no hexadecimal values or dp sizes appear directly in feature design specs after a matching token exists.

### Core token registry

#### Color

| Token family | Required tokens |
|---|---|
| Surface | `color.canvas`, `color.surface`, `color.surface.subtle`, `color.surface.strong` |
| Content | `color.ink`, `color.ink.muted`, `color.on.primary`, `color.on.primary.container`, `color.on.accent` |
| Brand | `color.primary`, `color.primary.pressed`, `color.primary.container`, `color.accent` |
| Boundary | `color.outline`, `color.outline.subtle`, `color.focus`, `color.scrim` |
| Semantic | `color.success`, `color.success.container`, `color.warning`, `color.warning.container`, `color.error`, `color.error.container` plus paired on-colors |
| State | `color.state.hover`, `color.state.pressed`, `color.state.focus`, `color.state.disabled` as role-aware state layers |

#### Typography

`type.display`, `type.headline.large`, `type.headline.medium`, `type.title.large`, `type.title.medium`, `type.body.large`, `type.body.medium`, `type.label.large`, `type.label.medium`, `type.support`.

Each typography token contains family, script fallback, size, line height, weight, and tracking. Script fallback is not allowed to change semantic hierarchy.

#### Spacing and size

`space.0`, `space.0_5`, `space.1`, `space.2`, `space.3`, `space.4`, `space.5`, `space.6`, `space.8`, `space.10`, `space.12`, `space.16`.

Additional semantic size tokens:

| Token | Value | Reasoning |
|---|---:|---|
| `size.target.minimum` | 48 dp | Android accessibility floor |
| `size.control.standard` | 52 dp | Comfortable Patram labeled control |
| `size.field.single_line` | 56 dp minimum | Label/input clarity at text scale |
| `size.icon.standard` | 24 dp | Familiar Android optical size |
| `size.icon.compact` | 20 dp | Non-interactive metadata only |
| `size.scanner.shutter` | 64 dp visual / ≥72 dp target | Easy one-handed capture with familiar affordance |
| `size.content.maximum` | 640 dp | Maintains readable line length on larger surfaces |

#### Shape, elevation, and motion

- Shape: `radius.none`, `radius.small`, `radius.field`, `radius.control`, `radius.panel`, `radius.sheet`, `radius.full`.
- Elevation: `elevation.0`, `elevation.1`, `elevation.2`, `elevation.3`.
- Duration: `motion.none`, `motion.quick`, `motion.standard`, `motion.deliberate`, `motion.emphasis`.
- Easing: `motion.ease.standard`, `motion.ease.enter`, `motion.ease.exit`, `motion.ease.linear`.

#### Stroke and opacity

| Token | Value | Use | Reasoning |
|---|---:|---|---|
| `stroke.hairline` | 1 dp | Dividers and default outlines | Quiet structure |
| `stroke.emphasis` | 2 dp | Focus, selected spine, scanner guide | Clear non-color state |
| `stroke.scanner.active` | 3 dp maximum | Momentary active corner | Legible over camera imagery without heavy frame |
| `opacity.scrim.modal` | 60% black | Modal/privacy focus | Obscures sensitive background and establishes hierarchy |
| `opacity.scrim.scanner` | 48–60% black | Outside capture boundary | Adapts to camera contrast while retaining page visibility |

### State token rules

- Pressed, hover, focus, selected, and disabled are semantic overlays or role pairs, not one global opacity applied to every component.
- Focus always has a visible outline in addition to any color/state layer.
- Disabled text remains legible and the action remains identifiable, but it is visually distinct and noninteractive.
- Destructive is a semantic role, not a state applied to arbitrary components.

### Governance

- Every new token states the unresolved design problem, affected components, light/dark values, contrast result, and owner.
- A new component cannot introduce a raw value when an existing token is within 2 dp, one type step, or a semantically equivalent color role without documented reason.
- Tokens are versioned with the design system. Removing or changing semantic meaning is a breaking design-system change.
- Design and implementation parity is checked in CI or release review; generated mappings are never hand-edited.
- Token changes require English/Hindi, 200% text-scale, light/dark, scanner-camera, and physical-device review when relevant.
- Brand novelty, one screenshot, or a single feature request is not sufficient reason to create a token.

## Design System Fitness Gates

The design system remains valid only while these statements are true:

1. Patram is recognizable without using a cloud-blue, scanner-red, or neon-green category palette.
2. Documents remain visually primary; interface decoration never alters the page image or overwhelms reviewed text.
3. The UI communicates state and consequence without relying on color, motion, iconography, or security theatre alone.
4. English and Hindi share the same hierarchy, care, and completion at normal and 200% text scale.
5. Every core interactive target is at least 48 dp and every required contrast pair meets or exceeds its threshold.
6. Locked and recent-app states reveal no title, thumbnail, snippet, or page image.
7. OCR uncertainty and failure are visible before save; machine-produced text and title remain editable and clearly labeled.
8. Scanner guidance stays familiar without copying competitor mode systems, neon detection frames, or magic-language cues.
9. Motion never delays action, hides processing, or continues without purpose; reduced-motion behavior preserves meaning.
10. Light and dark themes maintain document fidelity, semantic hierarchy, and measured contrast.
11. Components use semantic tokens and stable names rather than feature-local raw values.
12. A design review can explain the user benefit and reasoning for every exception.

## Closing Design Standard

Patram should not look impressive before it feels trustworthy. Its quality lives in the quiet confidence of a page framed correctly, text set with care, a state explained honestly, and a consequential choice made unmistakable.

**The interface is the quiet page. Clarity, control, and recovery are its strong spine.**
