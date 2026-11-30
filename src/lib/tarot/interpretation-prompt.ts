/**
 * Builds the prompt sent to the Snowflake tarot agent for the
 * "Interpretation" popup: the question plus, for every face-up card,
 * its role in the spread and its description from the reading.
 */
import { Spread } from "./spreads";
import { orientationReading, Reading } from "./types";

/** `questionLanguage` is the English name of the selected UI language (the question's language). */
export function buildInterpretationPrompt(
  question: string,
  spread: Spread,
  reading: Reading,
  questionLanguage = "English"
): string {
  const cards = reading.spreadCards.filter((sc) => sc.flipped);
  if (cards.length === 0) throw new Error("Cannot build an interpretation prompt without a reading");

  const lines: string[] = [
    "You are interpreting a tarot reading. Answer the question strictly in the context of the reading below:",
    "use each card's role in the spread and its description to arrive at one coherent answer.",
    "",
    `Question: ${question || "(no question asked — give a general reading)"}`,
    `Question language: ${questionLanguage}`,
    `Spread: ${spread.title} — ${spread.description}`,
    "",
  ];

  lines.push("Reading:");
  cards.forEach((sc, i) => {
    const pos = spread.positions[sc.positionIndex];
    lines.push(
      `${i + 1}. Position "${pos?.name ?? `Position ${sc.positionIndex + 1}`}"`,
      `   Role in the reading: ${pos?.description ?? "—"}`,
      `   Card: ${sc.card.name} (${sc.isReversed ? "reversed" : "upright"}), ${sc.card.arcana}`,
      `   Keywords: ${sc.card.keywords}`,
      `   Card description: ${sc.card.meaning}`,
      `   Meaning in this orientation: ${orientationReading(sc.card, sc.isReversed)}`
    );
  });

  lines.push(
    "",
    "Reply with the answer to the question only.",
    "Do not interpret or list the cards one by one and do not repeat their positions or meanings:",
    "weigh the whole reading internally and give a single, direct answer in a few short paragraphs.",
    `Always write the answer in ${questionLanguage}, with correct grammar and natural phrasing in that language.`
  );
  return lines.join("\n");
}
