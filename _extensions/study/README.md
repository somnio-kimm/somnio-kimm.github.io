# Study-note filter

Enabled for everything under `notes/study-notes/` by `_metadata.yml` (`filters: [study]`).
Everything it shows comes from one place: the cards in `notes/study-notes/_cards/`, one file per card.

| Feature | Markup | What it shows |
|---|---|---|
| Definition bubbles | `[text]{.term key="..."}` in a note | the card's explanation |
| Glossary page | `::: {.glossary-cards}` in `glossary.qmd` | every card, A–Z, with search, filters, and flashcard study |

## Files

| File | Role |
|---|---|
| `study.lua` | Filter entry point, and the definition bubbles |
| `cards.lua` | Reads and checks the card files; builds the glossary page |
| `deck.lua` | The row of controls above the cards, the popup, subject links, text helpers |
| `deck.js`, `deck.css` | Search, filters, and the flashcard popup on the page |
| `study-terms.js`, `study-terms.css` | Behaviour and style of the definition bubbles |
| `../wiki/project.lua` | Project paths and the wiki index (shared with the wiki filter) |

## Writing a card

Each card is its own file in `_cards/`, named after its key: `_cards/latent-variable.qmd` is the card `latent-variable`.
To add a card, copy `_cards/_template.md` to `_cards/KEY.qmd` and fill it in; the page sorts all cards by title.
The template ends in `.md`, so it is not read as a card.

The title is the cue: a noun phrase naming the term or result. Below it, a card says the same thing at up to three levels of detail. There are no card types.

- **Verbal Explanation** (no heading): what the thing is or says, in plain sentences. This is the text before the first heading; definition bubbles show it. Every card used as a bubble needs one.
- **Mathematical Statement** (`## Statement`): the same idea in math, with every assumption. This is where a mathematical definition, or a claim such as a lemma or theorem, goes.
- **Mathematical Proof** (`## Proof`): the proof of the claim.

The smallest card is a title, its subjects, and an explanation:

```markdown
---
title: your term
tags: [mathematics, machine-learning]
---

What the thing is, in one or two plain sentences.
```

A fuller card adds a mathematical statement and a proof, each under its own heading:

```markdown
---
title: name of the result
tags: [mathematics]
---

What it is or says, in plain words.

## Statement

The same idea in math, with $inline$ or $$display$$ math.

## Proof

The proof in paragraphs, equations, or lists.
```

Rules, all checked at render time with a message naming the card's file:

- The file name is the key: lowercase letters, digits, and hyphens, then `.qmd`. It is what notes refer to, and the card's link is `glossary.html#term-KEY`. Two cards cannot share a key, because two files cannot share a name.
- Put a title that contains a colon in quotes: `title: "Jensen's inequality: differentiable case"`.
- `draft: true` in the header keeps a card off the public site. `quarto preview`, and a render with `website: draft-mode: visible`, still show it, marked "Draft". Delete the line to publish the card. On the public site a note's bubble for a draft card is plain text, and with no published card the page says "No cards yet."
- A card needs an explanation or a Statement section. A Proof section needs a Statement section to prove. No other `##` headings are allowed.
- A lemma, proposition, or theorem is written like any other card; put its usual name in the title.
- `tags` name study-note subject folders: `mathematics`, `machine-learning`, `robotics`, `physics`, `computer-hardware`, `computer-software`. At least one is required.
- Start titles with a lowercase letter unless they begin with a name.
- The explanation appears in bubbles, so it has no equations and no links.
- Put every assumption and quantifier in the Statement section so it stands alone, and keep the proof readable whether or not the statement is open.
- Cards are plain Markdown and math. Shortcodes and `[[wikilinks]]` are not processed inside them.
- When a concept has both a plain definition and a formal one, write one card: the plain one as the explanation, the formal one in the Statement section.

A card file is not a page, so `quarto preview` on it fails with "No output created" (Quarto skips folders whose names start with `_`). To see a card, preview `notes/study-notes/glossary.qmd`. `_cards/_metadata.yml` turns off the editor's render-on-save for card files, so saving a card does not start that preview.

## Using a card in a note

```markdown
[random variable]{.term key="random-variable"}
[parameter]{.term key="parameter" definition="Here, a learned weight held fixed during prediction."}
```

The optional `definition` replaces the card's explanation for that one place.
A card without an explanation cannot be used as a bubble; the render stops and says so.
Annotate supporting terms in prose only: never inside a link, a heading, code, or an equation.
Bubbles hold a definition and nothing else; links to full explanations go in the note's prose.
See the study-note template for the content structure.

The definition text is in the HTML before any script runs.
JavaScript turns each label into a button with a small panel: hover, focus, or tap opens it; Escape, a click outside, or its close button dismisses it.
Without JavaScript and in print the definition is shown inline; other formats get a footnote.

## The glossary page

- **Layers.** A card shows its explanation; the statement and the proof start closed and open one by one. While one of those is open, the card takes the full width.
- **One card, large.** Clicking a card (anywhere but a subject or a layer's toggle), or its title from the keyboard, opens that card alone in a popup with every layer open. Its subjects stay on one line and scroll sideways if there are many.
- **Controls.** The page has no sidebar. One row above the cards holds the search box, the **Subject** menu, and the **Study** button. The menu closes on Escape or a click outside it.
- **Search and filters.** Search covers all text on a card, including closed layers. The Subject menu lists every subject with its number of cards, and its button shows how many are chosen. The button never changes width, so the search box keeps its length. Several subjects can be on at once (a card needs any of them), and the menu stays open while you pick. A subject that would add no cards is disabled. While a subject is chosen, a line under the row shows each one as a small chip with an × that takes it off; the line stays one line and scrolls sideways. *All* in the menu takes every subject off. There is no count of cards and no clear button. A subject on a card filters by it.
- **Links.** The state is in the URL: `glossary.html?tag=mathematics,physics&search=latent`. `#term-latent-variable` opens that card in the popup with every layer, also when the filter hides it in the list. The search parameter is `search`, not `q`: Quarto's site search owns `q` and removes it on load.
- **Flashcard study.** The Study button (an icon of two cards) opens a popup over the page (the whole screen on a phone) that shows the filtered cards one at a time in random order, answers hidden. The page behind keeps its place; ×, Esc, or a click beside the popup closes it. At the end, *Study again* repeats the same cards. A click on the card (or Space) turns over its next layer: explanation, then statement, then proof. Each card has two answers, **Learning** and **Mastered**; a card marked Learning returns at the end of the round. Keys: Space next layer, `1` Learning, `2` Mastered, Esc close. Nothing is stored: every round asks all the shown cards.
- **Related notes.** The glossary does not list the notes that annotate a card. The link is still recorded: `_wiki/build_index.py` keeps each note's `.term` annotations as `terms` in the wiki index.
- **Without JavaScript and in print**, every card is listed with all layers open.

## Tests

Render the site, serve `_site` over HTTP, and with `playwright-core` available to Node run:

```sh
node tests/glossary.cjs http://127.0.0.1:8765          # the public render: no draft card on the page; the full checks run only once the cards they name are published
node tests/glossary.cjs http://127.0.0.1:8765 --drafts # the full checks, on a site rendered with draft-mode: visible
node tests/study-terms.cjs http://127.0.0.1:8765       # definition bubbles; needs draft-mode: visible while the notes are drafts
```

Set `NODE_PATH` if the package is installed outside this repository and `PLAYWRIGHT_CHROMIUM_EXECUTABLE` if Chromium is outside Playwright's default cache.
`tests/helpers.cjs` holds the shared setup: desktop and touch-phone widths, light and dark themes, page-error checks, and a run without JavaScript.
