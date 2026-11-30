-- Translates the English UI texts and cards into one target language with
-- AI_COMPLETE. Only rows missing for that language are added, so
-- hand-corrected translations are kept; delete a row to re-translate it.
--
-- Run after seed_en.sql. For a new language, set LANG and LANG_NAME
-- below and run the whole script.

USE WAREHOUSE TAROT_WH;
USE SCHEMA TAROT.APP;

SET LANG        = 'ko';
SET LANG_NAME   = 'Korean';

-- Every text is translated with AI_COMPLETE using this model and instruction
-- (AI_TRANSLATE is not used: it returned some short labels unchanged).
SET TRANSLATE_MODEL  = 'glm-5.3';
SET TRANSLATE_PROMPT = 'You translate user-interface labels and texts of a tarot reading app '
    || 'from English into ' || $LANG_NAME || '. Reply with the translation only, '
    || 'no quotes, no explanation. Keep {placeholders}, markdown and separators such as "·" unchanged. '
    || 'Check grammar of ' || $LANG_NAME || ' language and keep capital letter for translated words if English word starts from capital latter.'
    || '\n\nText: ';

-- Language name in the language itself, first letter capitalized for the picker.
SET LANG_NATIVE = (
    SELECT UPPER(LEFT(t, 1)) || SUBSTR(t, 2)
    FROM (SELECT TRIM(AI_COMPLETE($TRANSLATE_MODEL,
        'Write the name of the ' || $LANG_NAME || ' language in ' || $LANG_NAME
        || ' itself. Reply with that name only, no quotes, no explanation, no language word.')) AS t)
);

MERGE INTO TAROT.APP.LANGUAGES t
USING (SELECT $LANG AS LANGUAGE_CODE, $LANG_NAME AS NAME, $LANG_NATIVE AS NATIVE_NAME) s
ON t.LANGUAGE_CODE = s.LANGUAGE_CODE
WHEN NOT MATCHED THEN INSERT (LANGUAGE_CODE, NAME, NATIVE_NAME, ENABLED)
    VALUES (s.LANGUAGE_CODE, s.NAME, s.NATIVE_NAME, TRUE);

-- ------------------------------------------------------------- UI texts
-- The app name is never translated (other texts use the {app} placeholder);
-- keep this list in sync with UNTRANSLATED_IDS in src/lib/i18n/en.ts.
SET UNTRANSLATED_IDS = '["app.name"]';

DELETE FROM TAROT.APP.UI_TEXT
WHERE LANGUAGE_CODE = $LANG AND ARRAY_CONTAINS(UI_ID::VARIANT, PARSE_JSON($UNTRANSLATED_IDS));

INSERT INTO TAROT.APP.UI_TEXT (UI_ID, LANGUAGE_CODE, CONTENT)
SELECT e.UI_ID, $LANG, TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.CONTENT))
FROM TAROT.APP.UI_TEXT e
WHERE e.LANGUAGE_CODE = 'en'
  AND NOT ARRAY_CONTAINS(e.UI_ID::VARIANT, PARSE_JSON($UNTRANSLATED_IDS))
  AND NOT EXISTS (
      SELECT 1 FROM TAROT.APP.UI_TEXT x WHERE x.UI_ID = e.UI_ID AND x.LANGUAGE_CODE = $LANG
  );

-- Repair rows stored untranslated by earlier runs (identical to English).
UPDATE TAROT.APP.UI_TEXT r
SET CONTENT = TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.CONTENT))
FROM TAROT.APP.UI_TEXT e
WHERE r.LANGUAGE_CODE = $LANG
  AND e.LANGUAGE_CODE = 'en' AND e.UI_ID = r.UI_ID
  AND r.CONTENT = e.CONTENT;

-- ---------------------------------------------------------------- cards
-- Arcana and rank are translated once per distinct value so every card
-- uses the same term; roman numerals / digits are kept as they are.
INSERT INTO TAROT.APP.CARDS
    (CARD_ID, LANGUAGE_CODE, NAME, ARCANA, RANK, KEYWORDS, MEANING, UPRIGHT, REVERSED)
WITH
arcana AS (
    SELECT ARCANA, TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || ARCANA)) AS T
    FROM (SELECT DISTINCT ARCANA FROM TAROT.APP.CARDS WHERE LANGUAGE_CODE = 'en')
),
ranks AS (
    SELECT RANK, IFF(REGEXP_LIKE(RANK, '^[0-9IVXLC]+$'), RANK,
                     TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || RANK))) AS T
    FROM (SELECT DISTINCT RANK FROM TAROT.APP.CARDS WHERE LANGUAGE_CODE = 'en')
)
SELECT
    e.CARD_ID, $LANG,
    TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.NAME)),
    a.T,
    r.T,
    TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.KEYWORDS)),
    TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.MEANING)),
    TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.UPRIGHT)),
    TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.REVERSED))
FROM TAROT.APP.CARDS e
JOIN arcana a ON a.ARCANA = e.ARCANA
JOIN ranks r ON r.RANK = e.RANK
WHERE e.LANGUAGE_CODE = 'en'
  AND NOT EXISTS (
      SELECT 1 FROM TAROT.APP.CARDS x WHERE x.CARD_ID = e.CARD_ID AND x.LANGUAGE_CODE = $LANG
  );

-- Repair card names / arcana / ranks stored untranslated by earlier runs.
UPDATE TAROT.APP.CARDS r
SET NAME   = IFF(r.NAME = e.NAME, TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.NAME)), r.NAME),
    ARCANA = IFF(r.ARCANA = e.ARCANA, TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.ARCANA)), r.ARCANA),
    RANK   = IFF(r.RANK = e.RANK AND NOT REGEXP_LIKE(e.RANK, '^[0-9IVXLC]+$'),
                 TRIM(AI_COMPLETE($TRANSLATE_MODEL, $TRANSLATE_PROMPT || e.RANK)), r.RANK)
FROM TAROT.APP.CARDS e
WHERE r.LANGUAGE_CODE = $LANG
  AND e.LANGUAGE_CODE = 'en' AND e.CARD_ID = r.CARD_ID
  AND (r.NAME = e.NAME OR r.ARCANA = e.ARCANA
       OR (r.RANK = e.RANK AND NOT REGEXP_LIKE(e.RANK, '^[0-9IVXLC]+$')));

-- ---------------------------------------------------------------- checks
-- UI texts whose {placeholders} did not survive translation (fix by hand).
SELECT e.UI_ID, e.CONTENT AS EN, t.CONTENT AS TRANSLATED
FROM TAROT.APP.UI_TEXT e
JOIN TAROT.APP.UI_TEXT t ON t.UI_ID = e.UI_ID AND t.LANGUAGE_CODE = $LANG
WHERE e.LANGUAGE_CODE = 'en'
  AND ARRAY_TO_STRING(ARRAY_SORT(REGEXP_SUBSTR_ALL(e.CONTENT, '\\{[a-z]+\\}')), ',')
   <> ARRAY_TO_STRING(ARRAY_SORT(REGEXP_SUBSTR_ALL(t.CONTENT, '\\{[a-z]+\\}')), ',');

-- Row counts per language (expect 78 cards and the same UI count as 'en').
SELECT 'UI_TEXT' AS T, LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.UI_TEXT GROUP BY 2
UNION ALL
SELECT 'CARDS', LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.CARDS GROUP BY 2
ORDER BY 1, 2;
