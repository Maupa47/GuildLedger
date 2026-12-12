# Amazing Hub UI redesign: Forever style guide and build instructions for Claude Code

Revision 4, 2026-11-26 (settled with the admin on the mockup: thin stock metal frame, leather titles, dark parchment content, no stone; section 5.0). Written in the claude.ai project chat from ten screenshots the admin uploaded
(six stock WoW: Forever windows, four Amazing Hub tabs at 0.7.0) and from two sources read the same day:

- Blizzard UI source, branch `forever`, build **1.60.1.71139** (`Gethe/wow-ui-source`, commit `d9c22e3`).
- This repo at `848fefb` (hub generated from GuildOS 1.40.0, pin `1f9fa9d`).

Read this whole file before writing code. Section 8 lists the hard rules. Section 9 lists what is not
verified yet. Where `docs/dev/DECISIONS.md` has a newer decision, the decision wins.

---

## 1. Goal

The admin's brief, in short:

1. The hub feels **cluttered and temporary**. It should look like it belongs to the Forever client.
2. **Not only 90-degree corners**: 45-degree chamfers or notches, as the stock Looking For Group window has.
3. **Dividers and borders with texture**, not 1px flat lines everywhere.
4. **Background not one flat colour**: a texture, and perhaps the guild tabard as a faint watermark.
5. **Consistency**: the Bank sub-tabs, the selection highlights and the buttons each look different from
   tab to tab. Align them.
6. **More texture** (said after seeing the mockups, whose shapes and style the admin approved): old
   books, stone, leather bindings, as the stock Forever windows have. "It's all about the texture",
   and it stays **dark mode**. Section 5.0.
7. The **layout stays** for now ("not bad atm, more use will show"). This is a reskin plus consistency
   pass, not a re-layout. Layout ideas are parked in section 10.

Non-goals: changing what any tab does, changing the "Modern" style, new features.

## 2. What already exists (do not rebuild it)

The hub already has a style system, from upstream GuildOS:

- `Core/Style.lua`: two styles. `amazinghub` ("Modern", flat) and `forever` ("Classic", the pack's
  default by our patch). `Style:Paint(frame, role)` paints the roles `window`, `titlebar`, `panel`,
  `well`, `popup`, `input`; `Style:SkinButton/SkinTab/SkinCheckbox/SkinClose/SkinScrollBar` paint controls.
  Art is named by atlas in `Style.FOREVER`; `Style:_HasArt` falls back to flat paint when the client
  lacks an atlas, and records the missing name once.
- `UI/Helpers.lua`: the factories every screen is meant to use (`CreatePanel`, `CreateDarkPanel`,
  `CreateSeparator`, `CreateSectionTitle`, `CreateTableHeader`, `CreateButton` + `SetButtonVariant` +
  `SetSelected`, `CreateCheckbox`, `CreateDropdown`, `CreateInput`, `CreateTab(…, sub)`,
  `StyleSubTabBar`, `CreateMetricChip`, `CreateProgressBar`, `CreateScrollFrame`, `CreateCloseButton`).
- `UI/StylePreview.lua`: `/amazing style preview` shows each role's atlases and marks missing ones.
- `Core/Compat.lua` `Compat.GuildTabard()`: reads the guild's tabard.

Why the hub still looks flat in the Classic style: upstream decided in its issue #148 that **panels and
wells paint flat** ("the Settings frame's art around every card was heavier than the window it sat in").
Only the window frame, the top tabs, the one primary button, the checkbox, the close button, the input
and the scroll bar wear game art. Everything else is a 1px line on a flat fill. That decision removed
too much; this redesign puts structure back, with a strict budget (section 4, rule 2) so the #148
problem does not return.

Also: about 200 places in `UI/*.lua` paint by hand (`SetColorTexture`, `SetBackdrop`, `WHITE8x8`)
instead of going through the Helpers. Counted per file: FeaturePanels 40, MemberDetail 26,
AlliancePanel 16, RosterFrame 14, GuildFinder 10, GuildBankPanel 10, RaidHUD 7, CraftOrdersPanel 7,
ManagementPanel 6, GroupsPanel 6, the rest 4 or fewer. These are where the inconsistencies come from.

## 3. The stock design language (from the six screenshots, matched to source)

Forever uses the **same atlas names as retail**; the client resolves them to Forever's own art.
`Blizzard_SharedXML/Camelot/NineSliceLayoutOverrides.lua` only nudges offsets ("Camelot" is Blizzard's
code name for Forever). So a retail atlas name or nine-slice layout gives the Forever look.

Names below were read from the source files given. **What each atlas looks like was not seen**: the
art files are not in the UI source. The match to the screenshots is by which window's code uses the
name. Phase R0 confirms every one in game before anything is built on it.

| Element in the screenshots | What it looks like | Source (path under `Interface/AddOns/`) |
|---|---|---|
| Window frame | Bronze metal border, centred gold title in the top edge, round portrait top-left, 28px red close button | Layouts `PortraitFrameTemplate`, `ButtonFrameTemplateNoPortrait` in `Blizzard_SharedXML/Mainline/NineSliceLayouts.lua`: `UI-Frame-Metal-*`, `UI-Frame-PortraitMetal-CornerTopLeft`. Close: `RedButton-Exit` (`UIPanelCloseButtonNoScripts`); 28x28 on Forever (`Blizzard_SharedXML/Camelot/SharedUIPanelTemplates.lua`) |
| Window background | Dark stone, not a flat fill | `Interface\FrameGeneral\UI-Background-Rock` (`ButtonFrameBaseTemplate`), `UI-Background-Marble` (`InsetFrameTemplate`); `groupfinder-background`, `QuestLog-main-background` |
| Inset (the dark box around the character's stats, the LFG list) | Thin bronze line with notched corners on a darker fill | `common-insideframe` (`Blizzard_UIPanels_Game/Camelot/CharacterFrame.xml`, `PaperDollFrame.xml`; `Blizzard_GroupFinder_VanillaStyle/Mainline/Blizzard_LFGVanilla_Listing.xml`, `WhoList.xml`). Older: layout `InsetFrameTemplate` (`UI-Frame-Inner*`) |
| Stat pane background | Stone texture behind the stats | `UI-Character-Info-Stat-BG`, `UI-Character-Info-Stat-StoneBG3` (`Camelot/CharacterFrame.xml`); `groupfinder-Stat-StoneBG` |
| Section header ("General", "Weapons") | Dark bar with ornate bronze end caps, centred white text | `UI-Character-Info-Title`, template `CharacterStatFrameCategoryTemplate`, 197x40, text `GameFontHighlight` |
| Options category header ("Gameplay") | Dark ornate bar, white text left | `Options_CategoryHeader_%d` (`Blizzard_Settings_Shared/Blizzard_CategoryList.lua`), 175x30, `GameFontHighlightMedium` |
| Stat rows | Gold label left, white value right, alternating faint bands, no lines | `CharacterStatFrameTemplate`: band `UI-Character-Info-Line-Bounce` at alpha 0.3, label `GameFontNormalSmall`, value `GameFontHighlightSmall` |
| List selection (Options "Controls") | Soft gold band that fades out to the right, text turns white | `Options_List_Active`, hover `Options_List_Hover` (`Blizzard_CategoryList.lua`); also `groupfinder-highlightbar-yellow` |
| Collapsible list header (Quest Log zones) | Dark rounded bar, tan text, gold plus at the right | `ListHeaderVisualTemplate` / `ListHeaderThreeSliceTemplate` (`Blizzard_SharedXML/ListTemplates.xml`): `Options_ListExpand_Left`, `_Options_ListExpand_Middle`, `Options_ListExpand_Right`, `common-button-list-collapseExpand`, `common-button-list-plus/-minus`. LFG browse rows: `common-button-list-large(-hover/-selected)`, `common-button-list-mid2(-hover/-selected)` |
| Big category button (LFG "Dungeons") | **Chamfered 45-degree corners**, double bronze line, art fading in from the right, gold label left | `groupfinder-button-cover`, `-hover`, `-down` (`Blizzard_LFGVanilla_Listing.xml`), label `GameFontNormalLarge` |
| Card (Professions) | Dark card, thin bronze line, soft corners, faint illustration bottom-right, gold title top-left | `Profession-overview-Card`, `Profession-overview-Card-<name>` (`Blizzard_ProfessionsBook/Camelot/Blizzard_ProfessionsBook.lua`). Selectable card with states: `UI-Character-Info-OutfitCard(-Hover/-Selected)` |
| Dividers | Bronze line that fades at the ends, some with a small ornament | `UI-Character-Info-ScrollLine`, `-ScrollLine-Long`, `common-framedivider`, `Options_HorizontalDivider`, `groupfinder-ScrollLine`, `bank-divider`, `QuestLog-frame-devider` |
| Window tabs | Bronze tabs along the top or bottom | Hub today: `Options_Tab_*`, `Options_Tab_Active_*`. Stock bottom tabs: `uiframe-tab-*`, `uiframe-activetab-*` (`PanelTabButtonTemplate`) |
| Side tabs (right edge of Character, Professions, LFG) | Square icon tabs hanging off the frame, gold when selected | `LargeSideTabButtonTemplate`: `common-sidetab`, `-selected`, `-hover`, `-mask` (`Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml`) |
| Small icon tabs (top of the stats pane) | Square icon buttons, gold border when selected | `UI-Character-Info-StatTab`, `-Selected` (`Camelot/PaperDollFrame.xml`) |
| Primary button (Options "Defaults", "Close") | Red with gold border, gold text | Hub today: `128-RedButton-*`. Stock template `UIPanelButtonTemplate` |
| Secondary button (grey) | Dark grey, thin border, rounded | `common-button-tertiary-normal/-hover/-pressed/-disabled`; square: `common-button-tertiary-square-*`, `common-button-square-gray-up/-down` |
| Checkbox | Dark square, bronze border, gold tick | `checkbox-minimal`, `checkmark-minimal(-disabled)` |
| Search box | Rounded dark field, magnifier icon, **grey** placeholder, clear button | `SearchBoxTemplate`: `common-search-border-left/-middle/-right`, `common-search-magnifyingglass`, `common-search-clearbutton` |
| Scroll bar | Thin track, slim thumb, arrow caps | `MinimalScrollBar`; hub today: `!minimal-scrollbar-track-middle`, `minimal-scrollbar-thumb-middle` |
| Status bar (profession skill) | Textured fill, black track, centred white text | `common-stat-bar-BG`, `-white`, `-red`, `-green`, `-blue`, `-Mask` |
| Item slot | Bronze slot frame | `Professions-Slot-Frame`, `bank-frame-item-slotframe` |
| Guild emblem watermark | The guild's emblem, faint, bottom-right of the member list | Blizzard does exactly this in `Blizzard_Communities/CommunitiesMemberList.lua` (`UpdateWatermark`): `SetLargeGuildTabardTextures("player", tex, nil, nil)`, blend ADD, alpha 0.10 to 0.15, 160x160, circle mask, clipped by its parent |

Text colours in the stock windows: **gold** for titles, labels and names of things; **white** for
values and body text; **grey/tan** for secondary lines ("Artisan", "Passive"); green and red only for
state. The hub's `Style.FOREVER_PALETTE` already has these (`gold` = 1, 0.82, 0).

## 4. Rules

1. **Three weights of surface, never nested ornate in ornate.**
   Window (thin stock metal frame) > Page (dark parchment) > Well (inset frame, darker paper) > Card (thin
   bronze line, chamfered, lighter paper).
   A card may sit in a well; a well never sits in a well; a card never sits in a card.
2. **Art budget.** Game art goes on: the window frame, the window background, wells, section header
   bars, dividers between sections, the primary button, tabs, checkboxes, the search field, the scroll
   bar. Table rows, cards, chips and secondary buttons stay quiet: a thin line or a band, no ornament.
   If a screen looks heavier than the stock Character window, remove art.
3. **Colour has jobs.** Gold: titles, labels, the open tab, links. White: values and body text.
   Tan/grey: secondary text. Green/red: state only. Class colours: character names only.
   Selected, hovered and primary must never look the same.
4. **One of each.** One look per tab level, one row-selection mark, one toggle look, three button
   variants (primary, secondary, link). Section 5 names them. A screen that needs something else asks first.
5. **Corners.** Square corners only for table rows and hairlines. Every container (well, card, tile,
   button, field) has a notched, chamfered or rounded corner from its art.
6. **Stock art first, own art second, flat last.** Use a client atlas when one fits; ship a generated
   texture only for a role no atlas fits (section 6.3); the flat paint stays as the fallback when art
   is missing.
7. **Everything through `Helpers` and `Style`.** No screen paints its own surface, line or highlight.
8. **The Modern style does not change.** Every new role is a no-op there, as the existing ones are.
9. **Sizes come from the art and the font objects**, read at run time (`C_Texture.GetAtlasInfo`,
   `GameFontNormal:GetFont()`), not from numbers guessed off a screenshot.

## 5. Components

"Today" is what the four hub screenshots show. "Target" is the rule. Art names are candidates until
R0 confirms them.

### 5.0 Materials

A frame and two materials, each with one job (admin's decisions, 2026-11-26, over four mockups; a
stone frame was tried and dropped: beside the inner line it read as two borders). A mockup with
stand-in textures is on the design canvas "Amazing Hub redesign: Roster and component kit" (claude.ai);
its textures were generated for the mockup and are **not** the game's.

| Material | Where, and only there | Candidate art (to confirm in R0) |
|---|---|---|
| **Metal frame** | The **one border around the whole window**, the client's own art, in stock proportion. Measured on the admin's Options screenshot (window about 1105 px wide at their UI scale): a worn bronze line about 3 px thick with a dark line inside it; outer corners **cut at 45 degrees** (about 4 px); a dark brown title band about 22 px high, closed underneath by a second bronze line; the octagonal red close button, about 28 px, overlapping the top-right corner. The hub's leather title bar **is** that title band. Nothing inside the window repeats the frame | `UI-Frame-Metal-*` through a stock layout (`ButtonFrameTemplateNoPortrait`, or `PortraitFrameTemplate` with the emblem), applied with `NineSliceUtil.ApplyLayoutByName` so the Forever offsets apply. The hub draws the same art at scale 0.25 today: put both beside a stock window in R1 and keep the one that matches it |
| **Leather** | Everything that **names** something: the title bar, window tabs and sub-tabs, section header bars, the footer strip. A dashed "stitched seam" along the title bar and footer | No art with leather in its name was found in the source folders read. Find it in game: `/fstack` + SHIFT on the Spellbook's frame edge and tabs and on the Character window's header bars (`UI-Character-Info-Title` may already be it). If nothing fits: generated (6.3) |
| **Dark parchment** | Everything that **holds content**: the page under the tabs, wells (the same paper, darker), cards (the same paper, a little lighter) | The client's parchment is light (`QuestBG-Parchment`, `spellbook-Page-Left-C60` / `-Right-C60`, `Interface\LFGFrame\UI-LFG-BACKGROUND-QUESTPAPER`). Try it desaturated and darkened by vertex colour to about a quarter of its brightness; if the fibres do not survive that, generated (6.3) |

Rules for materials:

- **Dark mode throughout.** Text on parchment keeps the normal colours: gold labels, white values, tan
  secondary, class colours. No light parchment and no dark ink anywhere (tried on the second mockup;
  the admin found it too bright against the rest).
- **The paper texture is quiet** (admin, 2026-11-26: the first dark parchment was too strong; the
  approved mockup shows it at half that contrast). Fibres and stains should be noticed on a second
  look, not the first: light-to-dark swing within the paper of about 5 percent of full brightness.
  Leather may be stronger than paper.
- **Three depths of one paper**, by tint only: page (base), well (about 40 percent darker), card
  (about 8 percent lighter, soft inner shadow). The texture is the same sheet.
- **No visible repeats** (the admin called the first leather "too repetitive"):
  - a tileable texture has **no tile-wide light/dark drift**: only detail smaller than about a
    quarter of the tile, plus random creases, scuffs and specks;
  - tiles are large (1024 px for a surface that spans the window);
  - **every element shows a different patch**: each tab, header bar, card and well takes its own
    random offset into the texture (`SetTexCoord` with a random origin kept per frame, or
    `SetHorizTile/SetVertTile` on a texture anchored with a random negative offset inside a
    clipping frame). Two tabs side by side must never show the same grain.
- **Texture never carries meaning** and never fights small text: under text a material is tinted until
  the text passes at its size.
- Atlas textures do not tile unless the atlas says so (`tilesHorizontally/-Vertically` in
  `C_Texture.GetAtlasInfo`). A file texture tiles with `SetHorizTile/SetVertTile`.
- Note the conflict to settle in R0: `Core/Style.lua` says the "-c60" atlas members are not
  addressable by name, yet Blizzard's own Forever spellbook code names `spellbook-Page-Left-C60`.

### 5.1 Window

| Part | Today | Target |
|---|---|---|
| Frame | Metal nine-slice, `UI-Frame-Metal-` at scale 0.25 | The stock metal frame in the **same proportion to the window as stock windows have** (5.0). One frame only: no second line inside it |
| Title | "AmazingHub" large gold, left | Centred in the top edge like every stock window, `GameFontNormal` size. Guild name and "N online" move to the right of the emblem or into the Now tab (decision D1) |
| Emblem | None | Round medallion top-left with the guild tabard emblem, as stock windows carry a portrait (D1) |
| Close / minimise | `128-RedButton-Exit` and `128-RedButton-Minus`, about 23px | **Keep this art** (the admin wants the game's buttons, not redrawn ones). Size as stock on Forever (28x28) if the title band allows; they may overlap the frame's top-right corner as stock close buttons do |
| Search, Sync | Field plus underlined "Sync" link | Search field per 5.7; Sync becomes a small icon button with a tooltip, sync age in the tooltip |
| Background | Flat `bg` | Dark parchment page (5.0) under the tabs, with a soft vignette toward the frame |
| Watermark | None | Guild emblem, bottom-right of the content area, built as Blizzard's member list builds it (section 3, last row): ADD, alpha about 0.10, clipped, under all content. One per window, not per card. Setting to switch it off |
| Footer | Rule, three underlined links, version | A leather strip with a stitched seam, like the title bar (5.0). Links keep the link look (5.6) |

### 5.2 Surfaces

| Role | Use | Target |
|---|---|---|
| `well` | A list or table body, a chat log, the bank grid, a sidebar | Inset frame `common-insideframe` over the page's paper, darker (5.0) |
| `card` (new) | A dashboard block (Now), a stat tile, an order in Crafts | The page's paper a little lighter (5.0), thin `line` border, **chamfered corners**. Candidates: `Profession-overview-Card` sliced; else own art (6.3). Hover/selected states only for clickable cards: `UI-Character-Info-OutfitCard(-Hover/-Selected)` or a `lineHi` border |
| `tile` (new) | A large choice button, if a screen needs one | `groupfinder-button-cover(-hover/-down)`, label gold left |
| `popup` | Dialogs, menus, tooltips | Keep `Tooltip-NineSlice-` |

### 5.3 Headings

Today five looks: "Next raid" large white, "NEXT EVENT" small caps tan, "Mining" large white,
"VIEW / RANKS / CLASSES" small caps, table headers small caps.

| Role | Use | Target |
|---|---|---|
| Screen title | At most one a screen ("Mining" in Crafts) | White, the size of Options' "Controls" (`GameFontHighlightHuge`), a divider under it |
| Section header bar (new) | Starts a section inside a well or column ("Activity", "Ranks", "Orders") | Bar `UI-Character-Info-Title` sliced to the column width, text centred white (`GameFontHighlight`). In a narrow sidebar, the Options header `Options_CategoryHeader_1` with text left |
| Card title | Top-left of a card ("Guild pulse") | Gold, `GameFontNormal`, sentence case. No small caps |
| Column header | Table header row | Gold small (`GameFontNormalSmall`), a divider under the row. Sort arrow as today |

`CreateSectionTitle` paints the section header bar in the Forever style. Small caps mono labels go:
they are the Modern style's voice.

### 5.4 Lists and tables

| Part | Today | Target |
|---|---|---|
| Row separation | 1px line under every row (Now activity, Roster), zebra in Crafts | Zebra bands everywhere: band `UI-Character-Info-Line-Bounce` at about alpha 0.3 on every second row, no lines |
| Row hover | Varies | `Options_List_Hover` across the row |
| Row selected | Yellow filled band (Roster "All"), faint lighter band (Crafts "Mining"), gold bar at the left (opened recipe) | One mark: `Options_List_Active` across the row, text white. An opened row keeps the band on its header line; its detail area is a `card` |
| Label / value | Mostly white | Names of things gold or class-coloured, values white, secondary tan |
| Counts in a sidebar | Right-aligned white | Right-aligned tan; white when the row is selected |
| Empty state | A full-size card with one line | One tan line, centred; the card shrinks to its content where the layout allows |

### 5.5 Dividers

Today: 1px `line` everywhere. Target, two kinds only:

- **Section divider**: `UI-Character-Info-ScrollLine-Long` (or `Options_HorizontalDivider`), between
  sections and under a screen title. `CreateSeparator` paints it in the Forever style.
- **Hairline**: the 1px `line`, only inside tables (under the column header) and inside cards.

Vertical split between two panes: `common-framedivider` (Blizzard uses it rotated 90 degrees in LFG).

### 5.6 Buttons

Today four looks: flat rectangle (Analytics, Reset, Columns), gold-outlined rectangle (Find a Crafter),
red game art (Send order), grey game art disabled (Organize at the bank), plus underlined links.

| Variant | Use | Target |
|---|---|---|
| `primary` | The one main action of a screen (Send order) | Red `128-RedButton-*`, gold text. As today |
| `secondary` | Everything else that acts (Analytics, Reset, Columns, Find a Crafter, Organize) | Grey `common-button-tertiary-normal/-hover/-pressed/-disabled`, sliced; text gold, white on hover, grey when disabled |
| `ghost` (link) | Navigation and low-weight actions (Open calendar, Ask them, footer) | Gold text, underline on hover only |
| `danger` | Destructive | Secondary art, red text |
| Icon button | Sync, clear, plus/minus, close | `common-button-tertiary-square-*` or the specific icon atlas; 20 to 28px |

Minimum height 22, the stock button height.

### 5.7 Inputs

- **Search field**: `common-search-border-*` (as today) plus the magnifier `common-search-magnifyingglass`
  at the left, placeholder in **grey** (today it is white and reads as typed text), clear button
  `common-search-clearbutton` while it holds text (replaces our `ClearBox.lua` art).
- **Text field**: same border without the magnifier.
- **Checkbox**: `checkbox-minimal` + `checkmark-minimal`. Label gold, as Options.
- **Dropdown**: the `common-dropdown-*` family (`WowStyle1DropdownTemplate` shows how the pieces go together).
- **Stepper** (Quantity - 1 +): square icon buttons `common-button-list-minus/-plus` around a text field.

### 5.8 Tabs and toggles (the worst inconsistency today)

| Level | Use | Today | Target |
|---|---|---|---|
| L1 window tabs | Now, Roster, … Settings | `Options_Tab_*` | Keep |
| L2 sub-tabs | Bank: Inventory, Tabs, Ledger …; Crafts: Recipes, Crafters; Now chat: Guild, Officers | Three different looks (large rounded on a grey band; smaller rounded; small rounded) | One look for all: the same `Options_Tab_*` art one size smaller, directly on the window background, no band behind. A divider under the row |
| L3 filters and modes | Crafts: All / In the guild / Nobody crafts …; Orders: For me / Mine / Open; Bank: As it is / Organized; Roster: Online only | Tabs in Crafts, gold-outlined rectangles elsewhere, green fill for Online only | One **segmented toggle**: secondary button art joined in a row, the chosen one marked by `Helpers:SetSelected` as gold text plus a `lineHi`/gold border (or the pressed art). Never a fill colour of its own, never tab art |

A filter is never drawn as a tab; a tab is never drawn as a toggle.

### 5.9 Numbers

Today two looks: boxed tiles (Roster's six) and rule-topped chips (Guild pulse, Bank).
Target: one. `CreateMetricChip` paints a `card` (5.0) with the value white and bold and the caption
gold small beside or under it. The gold rule on top goes in the Forever style.

### 5.10 Others

- **Progress / status bar**: `common-stat-bar-BG` track, fill `common-stat-bar-white` tinted by state.
- **Item slots** (Bank grid): slot frame `bank-frame-item-slotframe` under the quality border.
- **Scroll bar**: add the arrow caps of `MinimalScrollBar`; keep the thumb.
- **Tooltips**: the game's own.

## 6. How to build it

### 6.1 Where the code goes

- New file `addon/hub-extra/StyleForever.lua`, added to `EXTRAS` in `tools/rebrand-hub.py` (our files
  load last and may replace hub functions; `PackTweaks.lua` already wraps `UI.CreateButton` and `UI.CreateCheckbox` this way).
  It adds roles to `Style.FOREVER`, wraps the Helpers factories named in section 5, and adds the
  window background, emblem and watermark. **Check first** that no frame is built before our file
  loads (the windows are built on first open; confirm in `Core/Core.lua` and with the lupa tests).
- Never edit `addon/AmazingHub` by hand. A change inside an upstream file is an entry in `PATCHES`,
  matching exactly once. Keep patches few: prefer wrapping a Helpers function over patching a panel.
- Hand-painted spots (section 2): replace only those on the screen being worked on, each as a patch
  that swaps the raw paint for a Helpers call. Do not sweep all 200 at once.
- New art files, if any: `addon/hub-extra/Media/`, copied by the rebrand script next to upstream's
  `Media/` (which already ships `.tga` pieces).

### 6.2 Techniques (all present in 1.60.1.71139; see `Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua`)

- **Stretch a fixed-size atlas without deforming its corners**:
  `tex:SetAtlas(name)`, `tex:SetTextureSliceMargins(left, top, right, bottom)`,
  `tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)` (or `Tiled`). This is how one atlas
  such as `groupfinder-button-cover` or `Profession-overview-Card` becomes a card of any size. Margins
  come from the atlas size (`C_Texture.GetAtlasInfo`); start at a third of the shorter side and adjust
  on the kit page. Add `Style:_PaintSliced(frame, atlas, margins, layer)` beside `_PaintNine` and
  `_PaintThree`, with the same too-small-to-fit fallback `_PaintNine` has.
- **Blizzard's own nine-slice layouts** on our frames: `NineSliceUtil.ApplyLayout(frame, layout)` /
  `ApplyLayoutByName(frame, "InsetFrameTemplate")`, `NineSliceUtil.AddLayout(name, layout)` for our own.
  They carry the Forever offset corrections. Art only: do not instantiate Blizzard's shared frames
  (the hub avoids `StaticPopup` for taint reasons, #315; keep to that).
- **Tinting and blending**: `SetVertexColor`, `SetDesaturated(true)`, `SetBlendMode("ADD")`,
  `SetGradient`, `CreateMaskTexture` + `AddMaskTexture`.
- **Watermark**: copy Blizzard's recipe (section 3). A true colour negative is not available to
  addons; desaturated emblem + ADD at low alpha gives the embossed look the admin described.
  No guild or no tabard: no watermark.

### 6.3 Own art, only where no atlas fits

No third-party texture or UI packs: their licences rarely allow redistribution inside a public
CurseForge addon, and their look is not Forever's. Art comes from the client (named, not shipped) or
is generated by our own script.

Materials (5.0) with no fitting client art are generated too: tileable 1024 px textures from
band-limited noise with the large scales cut off (so there is no drift to repeat), plus randomly
placed strokes drawn with wrap-around: leather gets pebbled grain, wrinkles and scuffs, dark parchment
gets fibres in three directions, stain rims, creases and specks. Each is lit from the top left. The
mockup's stand-ins were made this way; the script is small and belongs in `tools/make-hub-art.py`.
The frame and the window buttons are never generated: they are the client's own art.

If R0 shows no stock atlas gives a clean chamfered `card` or segmented toggle: generate them.
`tools/make-hub-art.py` (Pillow) writes 32-bit uncompressed `.tga`, power-of-two sizes, into
`addon/hub-extra/Media/`: a 64x64 chamfered frame (6px chamfer, 1px bronze line, 1px inner shadow),
drawn at 2x and sliced with `SetTextureSliceMargins`. Colours from `FOREVER_PALETTE` (`line`,
`lineHi`). The script is the source; the `.tga` files are build output that is committed. Chamfer:
6px on cards and tiles, 4px on buttons and chips.

### 6.4 The kit page (how a human checks work Claude Code cannot see)

Extend `/amazing style preview`:

1. **Atlas page** (exists): add a row for every candidate in section 3, at natural size, with name and
   pixel size, missing ones marked.
2. **Kit page** (new, `/amazing style kit`, in `addon/AmazingHubDev` so it is never packed): every
   component of section 5 once, in every state (rest, hover, pressed, selected, disabled), at real
   size, on the window background, labelled. One screenshot checks the whole kit.

### 6.5 Phases. Stop after each and ask for screenshots

Claude Code cannot run the game. After each phase: update `docs/dev/INGAME_TESTS.md` with what to
open and what to screenshot, then stop.

- **R0 Probe.** Atlas page with all candidates. Admin sends a screenshot. Strike what is missing or
  wrong, fix section 3 of this file, decide 6.3.
- **R1 Chrome.** Window background, title, emblem, close/minimise size, watermark, footer divider.
  Screenshot: the hub beside the stock Character window.
- **R2 Kit.** All roles of section 5 in `StyleForever.lua`, shown on the kit page. Iterate on the kit
  page until it holds up next to the stock screenshots. No screen is touched yet beyond what the
  wrapped Helpers change by themselves.
- **R3 Pilot: Roster.** Sidebar as a well with section header bars, stat tiles as cards, toolbar
  buttons as secondary, Online only as a toggle, zebra rows, one selection mark.
- **R4 Now, Crafts, Bank.** In that order. Bank fixes the L2 tabs; Crafts fixes L3 filters and Orders.
- **R5 The rest**, one tab per commit, then delete what nothing uses.

Tests (`addon/tests`, lupa): every new role returns flat paint when its atlas is missing; the Modern
style paints exactly as before (compare paint calls before and after on a stub frame); the preview
lists every role; no Lua error building any window in either style.

## 7. What the admin does in game

- `/amazing style preview` and `/amazing style kit` when asked, one screenshot each, PNG, at the
  normal UI scale, with the stock window being imitated open beside it when a phase says so.
- `/fstack` to name anything that looks wrong: hover the stock element, **SHIFT** switches texture
  names on, **left ALT / right ALT** step through the frames under the cursor, **CTRL** opens the
  inspector for the highlighted frame. Green "Atlas:" lines are the names this guide needs.
- `vendor-ref/` is a folder in the repo (git-ignored), not a game command. Claude Code clones the
  Blizzard source into it: `git clone --depth 1 --branch forever --filter=blob:none --sparse
  https://github.com/Gethe/wow-ui-source.git` and sparse-checks the folders named in section 3.

## 8. Hard rules

1. Do not invent atlas names, templates or API. Use only what section 3 names, what `vendor-ref`
   (branch `forever`) contains, or what a probe screenshot shows.
2. Every atlas goes through `Style:_HasArt` with a flat fallback. A missing atlas never errors.
3. `addon/AmazingHub` is generated. Changes are hub-extra files or `PATCHES` that match exactly once.
4. The Modern style and all behaviour stay as they are. This work changes paint, not function.
5. No Blizzard shared frame pools, no `StaticPopup`, nothing that can taint.
6. Secret Values rules from `CLAUDE.md` still apply to any text the UI shows.
7. One phase, then stop for screenshots. Do not build R3 on an unconfirmed R0.

## 9. Not verified yet

**R0 result (2026-11-26, the admin's probe screenshots).** Everything in section 3 exists on the client
except `Spellbook-Page-1` / `-2`. Settled by it:

- **Frame proportion.** The corners are 95 px at their own size and hold the title band and both bronze
  lines: stock proportion is the atlas size (scale 1) placed with Blizzard's layout offsets, not the
  hub's 0.25. R1 applies `NineSliceUtil.ApplyLayout` with `PortraitFrameTemplate` (guild with a tabard)
  or `ButtonFrameTemplateNoPortrait`.
- **Leather.** No leather atlas was found with `/fstack`; `UI-Character-Info-Title` is a leather bar
  with ornate caps and is the section header bar. Strips (footer, later tabs) use the generated
  `leather.tga`. Admin: the mockup's leather is fine.
- **Parchment.** The client's is light. The dark parchment is generated (`parchment.tga`), tinted to
  three depths.
- **Slicing.** `common-insideframe`, `common-button-list-*`, `UI-Character-Info-OutfitCard*`,
  `common-button-tertiary-*`, `common-stat-bar-BG`, `common-framedivider`, `QuestLog-frame-devider`
  carry their own slices (set the atlas and size the texture). `groupfinder-button-cover`,
  `UI-Character-Info-Title` and `Profession-overview-Card` stretch cleanly with margins of a third.
- **Card.** `UI-Character-Info-OutfitCard(-Hover/-Selected)` is a dark card with a thin line and soft
  corners and its own slices: the `card` role's first candidate. `common-button-list-large(-hover/
  -selected)` is the same family.
- Own art is made by `tools/make-hub-art.py` (standard library, no Pillow) into `addon/hub-extra/Media/`.

**R1 result (2026-11-26).** The chrome passed in game: stock frame through `NineSliceUtil`, title in
the band, the tabard in the ring placed as `Blizzard_Communities/CommunitiesFrame.xml` places it,
parchment page, leather footer (no stitched seam: dropped), a larger gold resize grip, watermark.

**R2 (built 2026-11-26).** `addon/hub-extra/StyleKit.lua` holds the components as `SF.Well`, `SF.Card`,
`SF.HeaderBar`, `SF.Divider`, `SF.SkinSecondary` / `SF.Button`, `SF.Toggle`, `SF.Row`, `SF.Chip`,
`SF.Bar`, `SF.Slot`, `SF.Search`; art names in `SF.ART`. They are not wired into `UI/Helpers.lua` yet:
that is R3, screen by screen. Sub-tabs (5.8, L2) still use today's tab art.

**R3 to R5 (built 2026-11-26, in one go at the admin's wish; not yet seen in game).**
`addon/hub-extra/StyleWire.lua` wraps `Style:Paint` (panel becomes the card, well the paper in the
inset frame), `UI:_ButtonState` / `UI:CreateButton` (secondary and danger buttons wear the grey art; a
button with the selection mark or a tinted fill is the chosen one of a toggle), `UI:CreateSectionTitle`
(the leather bar), `UI:CreateMetricChip`, `UI:StyleSubTabBar` and `UI:CreateInput`. A surface given a
fill other than its resting one shows that fill instead of the art, so what a screen says with a colour
is kept. The Roster's rows go through a patch on its `PaintRow`. Not done: the rows of the other tables
(hand-painted per screen), smaller L2 sub-tabs, the search field's magnifier and clear art in the hub's
own fields, dropdown and scroll-bar art, deleting unused paint.

**Correction after the first look (2026-11-26).** The game's container art did not hold up in the hub:
`common-button-tertiary-*` and `UI-Character-Info-Title` smeared at the hub's sizes, the ornate ends read as
"low poly", and square backdrops showed behind cut corners. The admin's rule now: containers are a plain
canvas with corners cut at 45 degrees, no ornament. So `card`, `well`, `button` and the header bar are our
own pieces (`SF.PIECES`, `piece-*.tga`: cut 6 px on cards and wells, 4 px on buttons and bars, a 1 px bronze
line, clear outside the cut), drawn by `SF.Piece` with `SetTextureSliceMargins` and
`Enum.UITextureSliceMode.Tiled`, and a surface's backdrop is cleared while it wears one. Rules 4.6 and the
art named for these roles in sections 3 and 5 are superseded by this. The game's art stays for the window
frame, the top tabs, the red primary button, checkboxes, row bands on the Roster, dividers, status bars and
slots. Every table's rows share two tones and one hover tone through the palette (`row1`, `row2`,
`rowHover`).

**Everything else (built 2026-11-26, for one test session; not yet seen in game).** Pieces redrawn after the
second look: cuts of 5 px (buttons, bars) and 8 px (cards, wells) with margins 8 and 12; the bevel is lit only
on the top and left; clear pixels carry the line's colour, so nothing dark shows behind a cut. `StyleWire.lua`
also gives: sub-tabs 24 px high, the scroll bar's arrow caps (`minimal-scrollbar-arrow-*` on the template's own
buttons), `common-stat-bar-white` as the progress bar's fill, `bank-frame-item-slotframe` on the bank grid's
cells, one selection wash (`accentSoft`), and the order of the window's tabs. `StyleForever.lua` shades the page
toward the frame. Section 10: ideas 1 (a run of three or more rank changes within ten minutes is one Activity
line), 2 (the Roster's tiles as one 52 px strip), 3 (one status word under an order's step bar) and 4 (officers'
tabs last, after a gap) are built, all in the Classic look only; idea 5 waits for decision D2.

Still open:

- What each atlas in section 3 looks like, and whether each resolves on the Forever client. (Names
  and usage are from source; R0 settles it.) Checked 2026-11-26 against `vendor-ref/wow-ui-source` at
  `d9c22e3`: every name in section 3 is in the source, spelled as written there. Exact members of the
  families: `common-button-tertiary-square-` has only `-normal` and `-pressed`; `Options_ListExpand_Right`
  also has `_Expanded`; the tab and frame edges carry their tiling prefix (`_uiframe-tab-center`,
  `_UI-Frame-Metal-EdgeTop`, `!UI-Frame-Metal-EdgeLeft`). Not in the folders checked out:
  `spellbook-Page-Left-C60` / `-Right-C60` (the probe tries them, and `Spellbook-Page-1` / `-2`, which
  the source does name). `C_Texture.GetAtlasInfo` also returns `sliceData`: the probe shows which
  pieces carry their own slices. Probe: `/amazing style probe` (`addon/hub-extra/StyleProbe.lua`).
- Whether `common-insideframe`, `UI-Character-Info-Title`, `groupfinder-button-cover` and
  `Profession-overview-Card` slice cleanly with `SetTextureSliceMargins`, or carry their own slice data.
- Whether our hub-extra file loads before any hub frame is built.
- The sizes of the game's font objects on Forever (read them at run time).
- How heavy the parchment texture reads behind dense tables in game (tint wells darker if needed).

## 10. Layout ideas for later (not part of this work)

Seen in the four hub screenshots; park until the reskin is in use:

1. **Now**: "Next raid" (left column) and "Next event" (card) say nearly the same thing. Empty cards
   keep their full size for one line of text. Nine "was promoted" lines in three minutes could fold
   into one expandable line.
2. **Roster**: the member and online counts appear three times (title bar, tiles, sidebar). The six
   tiles could become one thin strip.
3. **Crafts, Orders**: each order shows five status words (Open, Accepted, Materials, Ready,
   Cancelled). One status chip, or a four-step bar with the current step lit, says the same.
4. **Tabs**: eleven top tabs. Officer-only ones (Leadership, Ledger) could sit at the right end behind
   a small gap.
5. **Side tabs** like the stock Character window would free a row of height, but change navigation
   for every member; decide only after people have used the reskin (D2).

## 11. Decisions for the admin

- **D1** Decided 2026-11-26: yes. Centred title plus guild emblem medallion top-left, as stock windows.
- **D2** Keep the top tab row (recommended for now) or move to stock side tabs later.
- **D3** Decided 2026-11-26: yes. The pack ships generated textures (6.3) where no stock atlas fits, for
  the chamfered card, the segmented toggle, and any material of 5.0 the client's art does not cover
  (most likely leather).
- **D4** Decided 2026-11-26: one emblem bottom-right of the window, with a setting to turn it off.
- **D5** Decided 2026-11-26: content is dark parchment; titles and tabs are leather; no stone anywhere.
- **D6** Decided 2026-11-26: no light parchment, no ink text. Dark mode throughout.
- **D7** Decided 2026-11-26: the frame is the stock metal frame in stock proportion, one border only;
  minimise and close keep the game's red button art the hub already uses.
