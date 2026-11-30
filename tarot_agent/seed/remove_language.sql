-- Removes one language from all localization tables: its UI texts, its
-- card definitions and its entry in the language picker.
--
-- Set LANG below and run the whole script. English ('en') is the source
-- language and is never removed (every statement excludes it).
-- To hide a language without deleting its translations instead, run:
--   UPDATE TAROT.APP.LANGUAGES SET ENABLED = FALSE WHERE LANGUAGE_CODE = '<code>';

USE WAREHOUSE TAROT_WH;
USE SCHEMA TAROT.APP;

SET LANG = 'ru';

-- Rows that will be deleted.
SELECT 'LANGUAGES' AS T, COUNT(*) AS N FROM TAROT.APP.LANGUAGES WHERE LANGUAGE_CODE = $LANG AND $LANG <> 'en'
UNION ALL
SELECT 'UI_TEXT', COUNT(*) FROM TAROT.APP.UI_TEXT WHERE LANGUAGE_CODE = $LANG AND $LANG <> 'en'
UNION ALL
SELECT 'CARDS', COUNT(*) FROM TAROT.APP.CARDS WHERE LANGUAGE_CODE = $LANG AND $LANG <> 'en';

BEGIN TRANSACTION;

DELETE FROM TAROT.APP.UI_TEXT   WHERE LANGUAGE_CODE = $LANG AND $LANG <> 'en';
DELETE FROM TAROT.APP.CARDS     WHERE LANGUAGE_CODE = $LANG AND $LANG <> 'en';
DELETE FROM TAROT.APP.LANGUAGES WHERE LANGUAGE_CODE = $LANG AND $LANG <> 'en';

COMMIT;

-- Remaining row counts per language.
SELECT 'LANGUAGES' AS T, LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.LANGUAGES GROUP BY 2
UNION ALL
SELECT 'UI_TEXT', LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.UI_TEXT GROUP BY 2
UNION ALL
SELECT 'CARDS', LANGUAGE_CODE, COUNT(*) FROM TAROT.APP.CARDS GROUP BY 2
ORDER BY 1, 2;
