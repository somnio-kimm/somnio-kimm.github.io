-- Study cards: the one source for definition bubbles and the glossary page.
-- Every card is its own file, notes/study-notes/_cards/KEY.qmd. The file name
-- is the card's key, which a note's `.term` annotation names:
--
--   ---
--   title: convex function
--   tags: [mathematics]
--   draft: true        (optional: keeps the card off the public site)
--   ---
--
--   Explanation: the idea in words; tables and $$ math may follow. Bubbles
--   show the words up to the first of those.
--
--   ## Statement
--   The same idea in math, with every assumption: a definition or a claim.
--
--   ## Proof
--   The proof of the mathematical claim.
--
-- The title is the cue. Every part is optional. Each `##` heading starts a
-- layer of its own, labelled with the heading as written and shown in the
-- order of the file. The text before the first heading is the explanation,
-- shown under the title with no label.
local deck = require("./deck")
local project = require("../wiki/project")
local M = {}

local DIRECTORY = "notes/study-notes/_cards"
local cards, by_key

-- What a bubble shows: the words at the start of the explanation, up to the
-- first thing that is not words (a table, $$ display math, a list, code, a
-- picture). Paragraphs are joined by a space; a link keeps its text.
local function bubble_text(blocks)
  local texts = {}
  for _, block in ipairs(blocks) do
    if block.t ~= "Para" and block.t ~= "Plain" then break end
    local words, stop = pandoc.Inlines({}), false
    for _, inline in ipairs(block.content) do
      if inline.t == "Image" or (inline.t == "Math" and inline.mathtype == "DisplayMath") then
        stop = true
        break
      end
      words:insert(inline)
    end
    local text = pandoc.utils.stringify(words):gsub("^%s+", ""):gsub("%s+$", "")
    if text ~= "" then texts[#texts + 1] = text end
    if stop then break end
  end
  return table.concat(texts, " ")
end

-- The subject tags of a card file: a YAML list, or one line of names.
local function tag_names(value)
  local names = {}
  if pandoc.utils.type(value) == "List" then
    for _, item in ipairs(value) do names[#names + 1] = pandoc.utils.stringify(item) end
  elseif value then
    for name in pandoc.utils.stringify(value):gmatch("[^%s,]+") do names[#names + 1] = name end
  end
  return names
end

-- Turns one card file (already parsed by pandoc) into a checked card record.
local function read_card(doc, file)
  local key = file:gsub("%.qmd$", "")
  local where = "card " .. file
  if not key:match("^[a-z0-9][a-z0-9%-]*$") then
    error("A card's file name is its key: lowercase letters, digits and hyphens only (" .. file .. ")")
  end
  -- Without a title, the key is the cue: classical-mechanics -> "classical mechanics".
  local title = doc.meta.title
  if not title or pandoc.utils.stringify(title) == "" then title = (key:gsub("%-", " ")) end
  if pandoc.utils.type(title) ~= "Inlines" then title = pandoc.Inlines(pandoc.utils.stringify(title)) end
  local card = {key = key, title = title, label = pandoc.utils.stringify(title), draft = doc.meta.draft == true,
    tags = deck.tags(tag_names(doc.meta.tags), where), explanation = pandoc.Blocks({}), sections = {}}

  -- Text before the first H2 is the explanation; each H2 opens a layer of its own.
  local content = card.explanation
  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level == 2 then
      content = pandoc.Blocks({})
      card.sections[#card.sections + 1] = {heading = block.content, name = pandoc.utils.stringify(block), content = content}
    else
      content:insert(block)
    end
  end

  card.text = bubble_text(card.explanation)
  return card
end

-- All cards sorted by label. Read once, on the first page that needs them.
function M.all()
  if cards then return cards end
  cards, by_key = {}, {}
  local directory = project.path(DIRECTORY)
  local files = pandoc.system.list_directory(directory)
  table.sort(files)
  for _, name in ipairs(files) do
    if name:match("%.qmd$") then
      local file = assert(io.open(pandoc.path.join({directory, name}), "r"))
      local card = read_card(pandoc.read(file:read("a"), "markdown"), name)
      file:close()
      by_key[card.key] = card
      cards[#cards + 1] = card
    end
  end
  table.sort(cards, function(a, b) return a.label:lower() < b.label:lower() end)
  return cards
end

-- The card for a glossary key, or nil.
function M.get(key)
  M.all()
  return by_key[key]
end

-- Whether this build shows draft cards. It follows the site's drafts: yes in
-- `quarto preview` and in a render with `website: draft-mode: visible`, no in
-- the plain `quarto render` that is published. Quarto passes the mode to its
-- own draft filter through `param`; if it cannot be read, drafts stay hidden.
-- preview-card.sh sets STUDY_CARD_PREVIEW, so a previewed draft card shows.
local drafts_shown
function M.drafts_shown()
  if drafts_shown == nil then
    local ok, mode = pcall(function() return _G.param("draft-mode") end)
    drafts_shown = (ok and mode == "visible") or os.getenv("STUDY_CARD_PREVIEW") ~= nil
  end
  return drafts_shown
end

-- A draft card in a build that does not show drafts: not on the page, no bubble.
function M.hidden(card)
  return card.draft and not M.drafts_shown()
end

local function raw(html) return pandoc.RawBlock("html", html) end

local function inline_html(inlines)
  return (pandoc.write(pandoc.Pandoc({pandoc.Plain(inlines)}), "html"):gsub("\n$", ""))
end

-- A heading as a class name: "Worked Example" -> "worked-example".
local function slug(name)
  local text = name:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
  return text ~= "" and text or "section"
end

-- The layers of a card, in the order they are shown: the explanation, then
-- every headed section in the order of the file. Each has the class
-- concept-NAME (concept-statement, concept-proof, concept-example, ...).
-- The explanation has no label and no toggle; the `collapsed` ones (every
-- headed section) start closed. Empty layers are left out.
local function layers(card)
  local list = {{class = "concept-explanation", content = card.explanation}}
  for _, section in ipairs(card.sections) do
    list[#list + 1] = {class = "concept-" .. slug(section.name), content = section.content, collapsed = true,
      label = section.heading}
  end
  local shown = {}
  for _, item in ipairs(list) do
    if #item.content > 0 then shown[#shown + 1] = item end
  end
  return shown
end

-- One layer of a card. The explanation is shown as it is, right under the
-- title. A headed section is a native disclosure that starts closed in the
-- list when JavaScript is on (deck.js), and open without it.
local function layer(blocks, item)
  local inner = pandoc.Blocks({})
  if item.collapsed then
    inner:insert(raw('<details open data-collapsed><summary>' .. inline_html(item.label) .. '</summary>'))
  end
  inner:extend(item.content)
  if item.collapsed then inner:insert(raw('</details>')) end
  blocks:insert(pandoc.Div(inner, pandoc.Attr("", {item.class})))
end

-- A card shows its own layers only. Which notes annotate it stays in the wiki
-- index (`terms` of each page, from _wiki/build_index.py); the glossary does not list them.
local function card_html(card)
  local blocks = pandoc.Blocks({
    raw('<h2 class="deck-card-title">' .. inline_html(card.title) .. '</h2>'),
    -- Where drafts are shown, a draft card says so.
    raw('<p class="deck-card-meta">' .. (card.draft and '<span class="deck-draft">Draft</span>' or '')
      .. deck.tag_links(card.tags) .. '</p>'),
  })
  for _, item in ipairs(layers(card)) do layer(blocks, item) end
  return pandoc.Div(blocks, pandoc.Attr("term-" .. card.key, {"deck-card", "concept-card"}, {
    ["data-tag"] = table.concat(card.tags, " "),
  }))
end

-- Other formats get the same content as plain headings and paragraphs.
local function card_plain(card)
  local blocks = pandoc.Blocks({pandoc.Header(2, card.title), pandoc.Para(table.concat(card.tags, " · "))})
  for _, item in ipairs(layers(card)) do
    -- The explanation follows the title directly; the other layers get a heading.
    if item.collapsed then blocks:insert(pandoc.Header(3, item.label)) end
    blocks:extend(item.content)
  end
  return pandoc.Div(blocks)
end

-- Replaces `::: {.glossary-cards}` with the cards, A–Z, and the deck controls.
-- Draft cards are left out unless this build shows drafts.
function M.page()
  local html = quarto.doc.is_format("html:js")
  local list, all_tags, per_tag = pandoc.Blocks({}), {}, {}
  for _, card in ipairs(M.all()) do
    if not M.hidden(card) then
      for _, tag in ipairs(card.tags) do
        all_tags[#all_tags + 1] = tag
        per_tag[tag] = (per_tag[tag] or 0) + 1
      end
      list:insert(html and card_html(card) or card_plain(card))
    end
  end
  if #list == 0 then return pandoc.Div({pandoc.Para("No cards yet.")}, pandoc.Attr("", {"deck-none"})) end
  if not html then return pandoc.Div(list) end

  local tag_values = {}
  for _, tag in ipairs(deck.tags(all_tags, "the cards")) do
    tag_values[#tag_values + 1] = {value = tag, text = deck.tag_label(tag), count = per_tag[tag]}
  end
  deck.add_dependency()
  return pandoc.Div({
    raw(deck.controls({
      name = "glossary",
      search_label = "Search cards",
      placeholder = "Search " .. #list .. (#list == 1 and " card" or " cards"),
      facets = {
        {key = "tag", label = "Subject", all = "All", total = #list, values = tag_values},
      },
    })),
    pandoc.Div(list, pandoc.Attr("", {"deck-list", "deck-grid"})),
    raw(deck.footer()),
  }, pandoc.Attr("", {"deck"}, {["data-deck"] = "glossary"}))
end

return M
