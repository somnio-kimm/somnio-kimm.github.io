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
--   Explanation: the idea in plain text (shown in definition bubbles).
--
--   ## Statement
--   The same idea in math, with every assumption: a definition or a claim.
--
--   ## Proof
--   The proof of the mathematical claim.
--
-- The title is the cue. The page labels the layers "Verbal Explanation",
-- "Mathematical Statement" and "Mathematical Proof"; the two headed sections
-- are optional, in any order.
local deck = require("./deck")
local project = require("../wiki/project")
local M = {}

local DIRECTORY = "notes/study-notes/_cards"
local PARTS = {"statement", "proof"}
local cards, by_key

-- Plain text of blocks, paragraphs joined by a space.
local function plain(blocks)
  local texts = {}
  for _, block in ipairs(blocks) do texts[#texts + 1] = pandoc.utils.stringify(block) end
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
  local title = doc.meta.title
  if not title or pandoc.utils.stringify(title) == "" then error("No title in the header of " .. where) end
  if pandoc.utils.type(title) ~= "Inlines" then title = pandoc.Inlines(pandoc.utils.stringify(title)) end
  local card = {key = key, title = title, label = pandoc.utils.stringify(title), draft = doc.meta.draft == true,
    tags = deck.tags(tag_names(doc.meta.tags), where), explanation = pandoc.Blocks({})}
  if #card.tags == 0 then error("No subject tags in the header of " .. where) end

  -- Text before the first H2 is the explanation; each H2 opens one of the layers.
  local part = "explanation"
  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level == 2 then
      part = nil
      local heading = pandoc.utils.stringify(block)
      for _, name in ipairs(PARTS) do
        if heading:lower() == name then part = name end
      end
      if not part then error("Unknown section '" .. heading .. "' in " .. where .. ": use Statement or Proof") end
      if card[part] then error("Two " .. heading .. " sections in " .. where) end
      card[part] = pandoc.Blocks({})
    else
      card[part]:insert(block)
    end
  end
  for _, name in ipairs(PARTS) do
    if card[name] and #card[name] == 0 then error("Empty " .. name .. " section in " .. where) end
  end

  -- The explanation is what a bubble shows, so it has to read as plain text.
  card.explanation:walk({
    Math = function() error("Put equations in the Statement section, not in the explanation of " .. where) end,
    Link = function() error("The explanation cannot contain links: " .. where) end,
  })
  card.text = plain(card.explanation)
  if card.text == "" and not card.statement then error("No explanation or Statement section in " .. where) end
  if card.proof and not card.statement then error("A Proof section needs a Statement section to prove in " .. where) end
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
local drafts_shown
function M.drafts_shown()
  if drafts_shown == nil then
    local ok, mode = pcall(function() return _G.param("draft-mode") end)
    drafts_shown = ok and mode == "visible"
  end
  return drafts_shown
end

-- A draft card in a build that does not show drafts: not on the page, no bubble.
function M.hidden(card)
  return card.draft and not M.drafts_shown()
end

local function raw(html) return pandoc.RawBlock("html", html) end

-- The layers of a card, in the order they are shown, with the label the page
-- gives each. The first is open in the list; the `collapsed` ones start closed.
local LAYERS = {
  {part = "explanation", label = "Verbal Explanation"},
  {part = "statement", label = "Mathematical Statement", collapsed = true},
  {part = "proof", label = "Mathematical Proof", collapsed = true},
}

-- One layer of a card. In HTML it is a native disclosure; `collapsed` layers
-- (statements and proofs) start closed in the list when JavaScript is on.
local function layer(blocks, content, class, label, collapsed)
  if not content or #content == 0 then return end
  local inner = pandoc.Blocks({raw('<details open' .. (collapsed and ' data-collapsed' or '') .. '><summary>'
    .. label .. '</summary>')})
  inner:extend(content)
  inner:insert(raw('</details>'))
  blocks:insert(pandoc.Div(inner, pandoc.Attr("", {class})))
end

-- A card shows its own layers only. Which notes annotate it stays in the wiki
-- index (`terms` of each page, from _wiki/build_index.py); the glossary does not list them.
local function card_html(card)
  local title = pandoc.write(pandoc.Pandoc({pandoc.Plain(card.title)}), "html"):gsub("\n$", "")
  local blocks = pandoc.Blocks({
    raw('<h2 class="deck-card-title">' .. title .. '</h2>'),
    -- Where drafts are shown, a draft card says so.
    raw('<p class="deck-card-meta">' .. (card.draft and '<span class="deck-draft">Draft</span>' or '')
      .. deck.tag_links(card.tags) .. '</p>'),
  })
  for _, item in ipairs(LAYERS) do
    layer(blocks, card[item.part], "concept-" .. item.part, item.label, item.collapsed)
  end
  return pandoc.Div(blocks, pandoc.Attr("term-" .. card.key, {"deck-card", "concept-card"}, {
    ["data-tag"] = table.concat(card.tags, " "),
  }))
end

-- Other formats get the same content as plain headings and paragraphs.
local function card_plain(card)
  local blocks = pandoc.Blocks({pandoc.Header(2, card.title), pandoc.Para(table.concat(card.tags, " · "))})
  for _, item in ipairs(LAYERS) do
    local content = card[item.part]
    if content and #content > 0 then
      -- The explanation follows the title directly; the other layers get a heading.
      if item.collapsed then blocks:insert(pandoc.Header(3, item.label)) end
      blocks:extend(content)
    end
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
