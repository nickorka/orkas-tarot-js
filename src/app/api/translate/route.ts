import { NextResponse } from "next/server";
import { z } from "zod";
import { runSql } from "@/lib/snowflake/sql";
import { isLanguageCode } from "@/lib/i18n/types";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/** LLM used for translation (Cortex AI_COMPLETE); override with TRANSLATE_MODEL. */
const TRANSLATE_MODEL = process.env.TRANSLATE_MODEL || "glm-5.3";

const schema = z.object({
  texts: z.array(z.string().max(20000)).min(1).max(100),
  lang: z.string().refine(isLanguageCode),
});

/**
 * POST { texts, lang } -> { texts } — translates English dynamic content
 * (reading summary, agent interpretation) with AI_COMPLETE — translation plus
 * a grammar check in the target language — preserving
 * order. English needs no translation and returns the input unchanged.
 */
export async function POST(req: Request) {
  const parsed = schema.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return NextResponse.json({ error: "Invalid request" }, { status: 400 });
  const { texts, lang } = parsed.data;
  if (lang === "en") return NextResponse.json({ texts });

  // Blank strings are passed through; only the rest is sent to Snowflake.
  const todo = texts.map((t, i) => ({ t, i })).filter(({ t }) => t.trim() !== "");
  const out = [...texts];
  if (todo.length === 0) return NextResponse.json({ texts: out });

  try {
    // The language name (not the code) goes into the prompt; an unknown code returns no rows.
    const rows = await runSql(
      `SELECT f.index, TRIM(AI_COMPLETE(?,
         'You translate texts of a tarot reading app from English into ' || l.NAME || '. '
         || 'After translating, check the result for correct ' || l.NAME || ' grammar, spelling, '
         || 'punctuation and word agreement, and fix any mistakes. '
         || 'Reply with the final translation only, no quotes, no explanation. '
         || 'Keep markdown, line breaks and {placeholders} unchanged.\\n\\nText: ' || f.value::STRING))
       FROM TABLE(FLATTEN(INPUT => PARSE_JSON(?))) f
       JOIN (SELECT NAME FROM TAROT.APP.LANGUAGES WHERE LANGUAGE_CODE = ?) l ON TRUE
       ORDER BY f.index`,
      [TRANSLATE_MODEL, JSON.stringify(todo.map(({ t }) => t)), lang],
      req.signal
    );
    if (rows.length === 0) throw new Error(`Unknown language ${lang}`);
    for (const [index, translated] of rows) {
      const item = todo[Number(index)];
      if (item && translated) out[item.i] = translated;
    }
    return NextResponse.json({ texts: out });
  } catch (err) {
    console.error("Translation failed:", err);
    return NextResponse.json({ error: "Translation is unavailable right now." }, { status: 502 });
  }
}
