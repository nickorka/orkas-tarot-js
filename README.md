# orkas-tarot-js

Orka's Tarot — a web tarot reader built with Next.js 16, React 19, Tailwind 4 and shadcn/ui, with readings interpreted by a Snowflake Cortex Agent and the interface available in several languages.

## Features

- **Spreads:** One Card, Three Card, Horseshoe, Celtic Cross, Mirror.
- **Reading flow:** shuffle, pick cards from the strip, reveal them, reshuffle & redeal or clear.
- **Per-spread memory:** each spread keeps its own reading and interpretation while you move between spreads, until you clear or reshuffle it or change the question.
- **Full reading summary** once all cards are revealed.
- **Interpretation:** after a reading is complete, the **Interpretation** button (next to the question and below the summary) asks a Snowflake Cortex Agent to interpret the reading — each card's role in the spread and its description — with a progress indicator while it waits.
- **Languages:** interface texts and card definitions come from Snowflake tables per language; the reading summary and the interpretation are created in English and translated with Snowflake `AI_COMPLETE`, which also checks the grammar of the selected language. English needs no translation.
- **Deck browser** and selectable card artwork decks (default: *Fantasy*).
- **Mobile-friendly:** deep-blue / gold theme, larger reading text and tap targets on phones, wide spreads scroll sideways.

## Getting started

1. Deploy the Snowflake side and seed the tables — see [`tarot_agent/README.md`](tarot_agent/README.md).
2. Create `.env` (see below).
3. Install and run:

   ```powershell
   npm install
   npm run dev
   ```

4. Open http://localhost:3000.

Without a reachable Snowflake account the app still works in English, but the Interpretation button and other languages are unavailable.

### Environment (`.env`)

| Variable | Purpose |
| --- | --- |
| `SNOWFLAKE_ACCOUNT` | Account identifier, e.g. `MYORG-MYACCOUNT` |
| `SNOWFLAKE_USER` | User with a registered RSA public key (key-pair auth) |
| `PRIVATE_KEY` | PKCS#8 PEM private key on one line, newlines written as `\n` |
| `PRIVATE_KEY_PASSPHRASE` | Optional, for an encrypted key |
| `SNOWFLAKE_WAREHOUSE` | Optional, defaults to `TAROT_WH` |
| `TRANSLATE_MODEL` | Optional, Cortex model used to translate readings, defaults to `glm-5.3` |
| `DEV_ALLOWED_ORIGINS` | Optional, extra comma-separated hosts allowed to open the dev server |

The key is used only on the server. Never commit `.env` with a real key.

The user's default role needs usage on `TAROT.APP.TAROT_MCP`, `TAROT.APP.TAROT_AGENT` and `TAROT_WH`, read access to the localization tables, and access to the Cortex AI functions. The interpretation call runs on the user's **default** warehouse.

### Testing on a phone

Start `npm run dev` and open `http://<your-pc-ip>:3000` on a phone in the same network. The PC's own LAN addresses are allowed automatically (`next.config.ts`); add other hosts with `DEV_ALLOWED_ORIGINS`. Restart the dev server after changing the config.

## Artwork decks

Decks live in `public/decks/<DeckName>/`; the folder name is the deck name in the sidebar. Card files are named `[<prefix>_]<NN>_<card_name>.<png|jpg|jpeg|webp>`, where `NN` is the two-digit card id (`01` = The Fool … `78` = King of Pentacles). An optional `back` image provides the card back. Cards without artwork are drawn as parchment plates.

## Languages

- English UI texts are defined in `src/lib/i18n/en.ts`; every text has an id that is also the key in `TAROT.APP.UI_TEXT`.
- To add a language or update texts, follow the seeding steps in [`tarot_agent/README.md`](tarot_agent/README.md).
- The app name "Orka's Tarot" is never translated; texts refer to it as `{app}`.
- Language bundles are cached by the server for 10 minutes — restart the dev server after reseeding.

## Project structure

| Path | Purpose |
| --- | --- |
| `src/components/tarot/` | App UI (spread flow, board, summary, interpretation popup, sidebar) |
| `src/lib/tarot/` | Tarot domain: cards, spreads, store, summary, interpretation prompt |
| `src/lib/i18n/` | English texts (`en.ts`), localization hooks (`use-i18n.ts`) |
| `src/lib/snowflake/` | Server-only Snowflake clients: key-pair JWT (`auth.ts`), MCP (`mcp.ts`), SQL API (`sql.ts`) |
| `src/app/api/interpretation/` | Forwards the prompt to the MCP server |
| `src/app/api/languages/`, `i18n/`, `translate/` | Language list, language bundles, translation of dynamic content |
| `src/app/globals.css` | Theme ("Midnight Gold") and mobile breakpoints |
| `public/decks/` | Card artwork decks |
| `scripts/generate-seed.ts` | Generates `tarot_agent/seed/seed_en.sql` from the English texts and cards |
| `tarot_agent/` | Snowflake DCM project (agent, MCP server, warehouse, localization tables, seed scripts) |

## Scripts

- `npm run dev` — development server
- `npm run build` / `npm start` — production build and serve
- `npm run lint` — lint
- `npx tsc --noEmit -p .` — type-check
- `npx tsx scripts/generate-seed.ts` — regenerate the English seed after changing `en.ts` or the deck data
