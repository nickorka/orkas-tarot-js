-- Translates the English UI texts and cards into every language in the list
-- below with AI_COMPLETE. Only rows missing for a language are added, so
-- existing (and hand-corrected) translations are kept; delete a row to
-- re-translate it. seed_en.sql deletes the translations of changed texts/cards.
--
-- Run after seed_en.sql. The language list is the one supported by
-- AI_TRANSLATE (docs.snowflake.com/en/sql-reference/functions/ai_translate);
-- add or remove (code, name) pairs in the cursor to change it.

USE WAREHOUSE TAROT_WH;
USE SCHEMA TAROT.APP;

EXECUTE IMMEDIATE $$
DECLARE
    -- Every text is translated with AI_COMPLETE using this model
    -- (AI_TRANSLATE is not used: it returned some short labels unchanged).
    translate_model  VARCHAR DEFAULT 'glm-5.3';
    -- The app name is never translated (other texts use the {app} placeholder);
    -- keep this list in sync with UNTRANSLATED_IDS in src/lib/i18n/en.ts.
    untranslated_ids VARCHAR DEFAULT '["app.name"]';
    lang        VARCHAR;
    lang_name   VARCHAR;
    lang_native VARCHAR;
    prompt      VARCHAR;
    done        VARCHAR DEFAULT '';
    langs CURSOR FOR
        SELECT column1 AS CODE, column2 AS NAME FROM VALUES
            ('ar', 'Arabic'), ('zh', 'Chinese'), ('hr', 'Croatian'), ('cs', 'Czech'),
            ('nl', 'Dutch'), ('fi', 'Finnish'), ('fr', 'French'), ('de', 'German'),
            ('el', 'Greek'), ('he', 'Hebrew'), ('hi', 'Hindi'), ('it', 'Italian'),
            ('ja', 'Japanese'), ('ko', 'Korean'), ('no', 'Norwegian'), ('pl', 'Polish'),
            ('pt', 'Portuguese'), ('ro', 'Romanian'), ('ru', 'Russian'), ('es', 'Spanish'),
            ('sv', 'Swedish'), ('tr', 'Turkish');
BEGIN
    FOR l IN langs DO
        lang := l.CODE;
        lang_name := l.NAME;
        prompt := 'You translate user-interface labels and texts of a tarot reading app '
            || 'from English into ' || lang_name || '. Reply with the translation only, '
            || 'no quotes, no explanation. Keep {placeholders}, markdown and separators such as "·" unchanged. '
            || 'Check grammar of ' || lang_name || ' language and keep capital letter for translated words if English word starts from capital latter.'
            || '\n\nText: ';

        -- ------------------------------------------------------- language
        -- Native name (first letter capitalized for the picker), only for new languages.
        IF (NOT EXISTS (SELECT 1 FROM TAROT.APP.LANGUAGES WHERE LANGUAGE_CODE = :lang)) THEN
            SELECT UPPER(LEFT(t, 1)) || SUBSTR(t, 2) INTO :lang_native
            FROM (SELECT TRIM(AI_COMPLETE(:translate_model,
                'Write the name of the ' || :lang_name || ' language in ' || :lang_name
                || ' itself. Reply with that name only, no quotes, no explanation, no language word.')) AS t);
            INSERT INTO TAROT.APP.LANGUAGES (LANGUAGE_CODE, NAME, NATIVE_NAME, ENABLED)
                VALUES (:lang, :lang_name, :lang_native, TRUE);
        END IF;

        -- ------------------------------------------------------- UI texts
        DELETE FROM TAROT.APP.UI_TEXT
        WHERE LANGUAGE_CODE = :lang AND ARRAY_CONTAINS(UI_ID::VARIANT, PARSE_JSON(:untranslated_ids));

        INSERT INTO TAROT.APP.UI_TEXT (UI_ID, LANGUAGE_CODE, CONTENT)
        SELECT e.UI_ID, :lang, TRIM(AI_COMPLETE(:translate_model, :prompt || e.CONTENT))
        FROM TAROT.APP.UI_TEXT e
        WHERE e.LANGUAGE_CODE = 'en'
          AND NOT ARRAY_CONTAINS(e.UI_ID::VARIANT, PARSE_JSON(:untranslated_ids))
          AND NOT EXISTS (
              SELECT 1 FROM TAROT.APP.UI_TEXT x WHERE x.UI_ID = e.UI_ID AND x.LANGUAGE_CODE = :lang
          );

        -- ---------------------------------------------------------- cards
        -- Arcana and rank are translated once per distinct value so every card
        -- uses the same term; roman numerals / digits are kept as they are.
        INSERT INTO TAROT.APP.CARDS
            (CARD_ID, LANGUAGE_CODE, NAME, ARCANA, RANK, KEYWORDS, MEANING, UPRIGHT, REVERSED)
        WITH
        missing AS (
            SELECT e.* FROM TAROT.APP.CARDS e
            WHERE e.LANGUAGE_CODE = 'en'
              AND NOT EXISTS (
                  SELECT 1 FROM TAROT.APP.CARDS x WHERE x.CARD_ID = e.CARD_ID AND x.LANGUAGE_CODE = :lang
              )
        ),
        arcana AS (
            SELECT ARCANA, TRIM(AI_COMPLETE(:translate_model, :prompt || ARCANA)) AS T
            FROM (SELECT DISTINCT ARCANA FROM missing)
        ),
        ranks AS (
            SELECT RANK, IFF(REGEXP_LIKE(RANK, '^[0-9IVXLC]+$'), RANK,
                             TRIM(AI_COMPLETE(:translate_model, :prompt || RANK))) AS T
            FROM (SELECT DISTINCT RANK FROM missing)
        )
        SELECT
            m.CARD_ID, :lang,
            TRIM(AI_COMPLETE(:translate_model, :prompt || m.NAME)),
            a.T,
            r.T,
            TRIM(AI_COMPLETE(:translate_model, :prompt || m.KEYWORDS)),
            TRIM(AI_COMPLETE(:translate_model, :prompt || m.MEANING)),
            TRIM(AI_COMPLETE(:translate_model, :prompt || m.UPRIGHT)),
            TRIM(AI_COMPLETE(:translate_model, :prompt || m.REVERSED))
        FROM missing m
        JOIN arcana a ON a.ARCANA = m.ARCANA
        JOIN ranks r ON r.RANK = m.RANK;

        done := done || lang || ' ';
    END FOR;
    RETURN 'Translated: ' || done;
END;
$$;

-- ---------------------------------------------------------------- checks
-- UI texts whose {placeholders} did not survive translation (fix by hand).
SELECT t.LANGUAGE_CODE, e.UI_ID, e.CONTENT AS EN, t.CONTENT AS TRANSLATED
FROM TAROT.APP.UI_TEXT e
JOIN TAROT.APP.UI_TEXT t ON t.UI_ID = e.UI_ID AND t.LANGUAGE_CODE <> 'en'
WHERE e.LANGUAGE_CODE = 'en'
  AND ARRAY_TO_STRING(ARRAY_SORT(REGEXP_SUBSTR_ALL(e.CONTENT, '\\{[a-z]+\\}')), ',')
   <> ARRAY_TO_STRING(ARRAY_SORT(REGEXP_SUBSTR_ALL(t.CONTENT, '\\{[a-z]+\\}')), ',')
ORDER BY 1, 2;

-- Row counts per language (expect 78 cards and the same UI count as 'en').
SELECT 'UI_TEXT' AS T, LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.UI_TEXT GROUP BY 2
UNION ALL
SELECT 'CARDS', LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.CARDS GROUP BY 2
ORDER BY 1, 2;
