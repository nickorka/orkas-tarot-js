/**
 * Clean-up for text produced by the agent / translation model before display.
 *
 * Both sometimes emit HTML line breaks (`<br>`, `<BR/>`, `&lt;br&gt;`).
 * Raw HTML is not rendered (that would let model output inject markup),
 * so the breaks are turned into real line breaks instead.
 */
const BR_RE = /(?:<|&lt;)\s*br\s*\/?\s*(?:>|&gt;)/gi;

/** Plain text: `<br>` -> newline (render with `white-space: pre-line`). */
export function brToNewline(text: string): string {
  return text.replace(BR_RE, "\n");
}

/** Markdown: `<br>` -> hard line break (two spaces + newline). */
export function brToMarkdown(text: string): string {
  return text.replace(BR_RE, "  \n");
}
