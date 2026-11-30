# tarot_agent (DCM project)

Snowflake DCM project for Orka's Tarot. It deploys:

- a Cortex Agent (`TAROT.APP.TAROT_AGENT`) and an MCP server (`TAROT.APP.TAROT_MCP`) whose single `CORTEX_AGENT_RUN` tool forwards a prompt to the agent and returns its output;
- warehouse `TAROT_WH` for the app's SQL API queries and the seed scripts;
- the localization tables `TAROT.APP.LANGUAGES`, `TAROT.APP.UI_TEXT` and `TAROT.APP.CARDS`.

## Target

- DCM project: `TAROT.APP.TAROT_AGENT` (target `ORKAS_DBA`, owner role `DBA`, account `EVOHOMA-LAB15936`)
- Connection: `ORKAS_DBA`
- The `TAROT` database and `TAROT.APP` schema already exist; the project cannot define them.
- The deploying role (`DBA`) needs CREATE WAREHOUSE on the account for `TAROT_WH`.

## Layout

- `manifest.yml` — targets; `run_post_hooks: true` enables the post-hook.
- `sources/definitions/definitions.sql` — DCM `DEFINE` statements:
  - `DEFINE WAREHOUSE TAROT_WH` — XSMALL, `auto_suspend = 60`, `auto_resume`, `initially_suspended`.
  - `DEFINE TABLE TAROT.APP.LANGUAGES` — `LANGUAGE_CODE` (PK), `NAME`, `NATIVE_NAME`, `ENABLED`; feeds the app's language picker.
  - `DEFINE TABLE TAROT.APP.UI_TEXT` — PK `(UI_ID, LANGUAGE_CODE)`, `CONTENT`; ids match `src/lib/i18n/en.ts`.
  - `DEFINE TABLE TAROT.APP.CARDS` — PK `(CARD_ID, LANGUAGE_CODE)` plus the card structure (`NAME`, `ARCANA`, `RANK`, `KEYWORDS`, `MEANING`, `UPRIGHT`, `REVERSED`); 78 cards per language.
- `sources/posthooks/posthook.sql` — runs after a successful `snow dcm deploy`; creates the agent, then the MCP server (order matters: the server references the agent).
- `seed/` — data scripts, **not** part of the DCM deploy; run manually after deploying (see below).

## Why the agent is in the post-hook

`DEFINE AGENT` (DCM early access) fails on this account with `syntax error ... unexpected 'AGENT'`, so the feature is not enabled yet. Until it is, the agent is created with `CREATE OR REPLACE AGENT` in the post-hook. Consequences:

- Neither object appears in `snow dcm plan` output.
- Every deploy recreates both objects, wiping agent named versions and any grants on them — put grants in `posthook.sql` after the `CREATE` statements.
- Removing them from the post-hook does not drop them.

When `DEFINE AGENT` is enabled, move the agent back to `sources/definitions/` using the inline syntax from the early-access docs (`SPECIFICATION = $$ ... $$`, optional `PROFILE = $$ ... $$`), not `FROM SPECIFICATION`. MCP servers have no `DEFINE` support; keep `TAROT_MCP` in the post-hook.

Reference: https://docs.snowflake.com/en/LIMITEDACCESS/dcm-projects/dcm-projects-early-access

## Seed scripts (`seed/`)

English is the source language; other languages are translated from the English rows.

- `seed_en.sql` — **generated** by `npx tsx scripts/generate-seed.ts` (from `src/lib/i18n/en.ts` and `src/data/tarot-deck.json`); do not edit by hand. Regenerate after changing English texts. It:
  - merges the `LANGUAGES` rows and the English `UI_TEXT` / `CARDS` rows (via a temporary table `UI_TEXT_EN_SEED`);
  - deletes `UI_TEXT` rows whose id no longer exists (all languages) and the translations of texts whose English changed, so they are re-translated.
- `translate_language.sql` — fills one language. Set `LANG` and `LANG_NAME` at the top; `LANG_NATIVE` (picker name) is generated with `AI_COMPLETE`. The file is kept ASCII-only. It:
  - only inserts rows missing for that language, so hand-corrected translations are kept (delete a row to re-translate it);
  - skips `$UNTRANSLATED_IDS` (`app.name` — keep in sync with `UNTRANSLATED_IDS` in `src/lib/i18n/en.ts`) and deletes any translated copy;
  - translates arcana and ranks once per distinct value; roman numerals / digits are kept;
  - translates every text with `AI_COMPLETE` (`TRANSLATE_MODEL`, default `glm-5.3`; `TRANSLATE_PROMPT` names the target language by `LANG_NAME`, not by code). `AI_TRANSLATE` is not used: it returned some short labels unchanged (e.g. "One Card"). Rows stored identical to English by earlier runs are repaired — UI texts and card name / arcana / rank;
  - ends with two checks: texts whose `{placeholders}` did not survive translation, and row counts per language.
- `remove_language.sql` — set `LANG` and run: previews counts, deletes that language from `UI_TEXT`, `CARDS` and `LANGUAGES` in one transaction, then shows remaining counts. Every statement excludes `'en'`. Hiding without deleting = `ENABLED = FALSE`. `seed_en.sql` hard-codes a `ru` row in `LANGUAGES`, so it re-adds Russian if run after removing it.
- Both scripts start with `USE WAREHOUSE TAROT_WH; USE SCHEMA TAROT.APP;` (the temporary table needs a current database).
- Run with UTF-8 mode, otherwise the Snowflake CLI reads the files as cp1252 and fails with a `'charmap' codec` error:

  ```powershell
  $env:PYTHONUTF8 = 1
  snow sql -c ORKAS_DBA -f .\tarot_agent\seed\seed_en.sql
  snow sql -c ORKAS_DBA -f .\tarot_agent\seed\translate_language.sql
  ```

- The app caches each language for 10 minutes (`/api/i18n`); restart the dev server after reseeding.

## Working conventions

- The user runs all `snow dcm` commands (analyze/compile/plan/deploy), the seed scripts and SQL tests themselves. Do not execute them; edit files and hand over the commands.
- Snowflake CLI is the `dcm-early-access` build (3.34.0+dcm-early-access).
- Deploy flow: `snow dcm plan -c ORKAS_DBA` → review `out/plan/plan_result.json` → `snow dcm deploy -c ORKAS_DBA --alias <name>` → run the seed scripts if texts or languages changed.
