# Inkmory learning journal

Visual reference: [PawMate UI Engineering Guidelines](https://github.com/pawmate-dev/pawmate/blob/main/AGENTS.md).

Inkmory interprets the warm hand-drawn journal as a quiet study notebook:
cream paper, brown ink, restrained mint/yellow accents, asymmetric rounded
cards, 2px outlines and short paper shadows. Existing theme preferences remain
available; dark mode uses warm dark surfaces and readable light strokes.

- `theme/journal_theme.dart`: centralized palette, geometry and Material control styling
- `components/paper_card.dart`: shared paper surfaces
- `components/crayon_border.dart`: shared stable pigment borders for cards,
  dialogs, buttons and text fields, including floating-label gaps
- `icons/journal_icon.dart`: book/calendar/profile icons and book-with-pen brand

Crayon grain uses explicit fixed seeds, never per-frame random geometry. Body
copy retains system Chinese-capable sans-serif fonts; the short Latin wordmark
uses the platform cursive face with system fallback. No third-party font binaries
are distributed. Native controls, semantics and labels remain available.

The brand painter exports `assets/branding/inkmory-1024.png`; the editable vector
is `assets/branding/inkmory.svg`. Android's adaptive icon uses the PNG artwork
so its grain matches the in-app mark. Regenerate previews/icon with
`flutter test test/design_preview_test.dart`, then copy the exported PNG to
`android/app/src/main/res/drawable-nodpi/ic_inkmory_art.png`. Preview-only Windows fonts are
read locally and are not packaged in the application.

Preview images: `build/journal-page-0.png`, `build/journal-page-1.png`,
`build/journal-page-2.png`, `build/journal-landscape.png`. These are fixture-based
renders on the computer; the preview test never operates on tablet data.
