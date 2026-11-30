"use client";
/**
 * "Interpretation" button + popup: asks the Snowflake tarot agent
 * (via /api/interpretation -> TAROT.APP.TAROT_MCP) to interpret the
 * current question and the face-up cards of the spread.
 */
import { useRef, useState } from "react";
import ReactMarkdown from "react-markdown";
import { Spread } from "@/lib/tarot/spreads";
import { Reading } from "@/lib/tarot/types";
import { buildInterpretationPrompt } from "@/lib/tarot/interpretation-prompt";
import { brToMarkdown } from "@/lib/tarot/text";
import { useTarotStore } from "@/lib/tarot/store";
import { useLocalSpread, useT } from "@/lib/i18n/use-i18n";
import { SOURCE_LANGUAGE } from "@/lib/i18n/en";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";

type State =
  | { status: "idle" }
  | { status: "loading"; message: string }
  | { status: "done"; text: string; note?: string }
  | { status: "error"; message: string };

export function InterpretationButton({
  question,
  spread,
  reading,
}: {
  question: string;
  spread: Spread;
  reading: Reading | null;
}) {
  const t = useT();
  const local = useLocalSpread(spread);
  const [open, setOpen] = useState(false);
  const [state, setState] = useState<State>({ status: "idle" });
  const abortRef = useRef<AbortController | null>(null);

  // A reading exists only once every card of the spread is dealt and face up.
  const hasReading =
    !!reading &&
    reading.spreadCards.length >= spread.cardCount &&
    reading.spreadCards.every((sc) => sc.flipped);

  // The agent answers directly in the selected language; each language is
  // cached separately (English in `en`, others in `tr[lang]`).
  const run = async () => {
    if (!hasReading || !reading) return;
    const store = useTarotStore.getState();
    const lang = store.language;
    abortRef.current?.abort();
    const controller = new AbortController();
    abortRef.current = controller;

    try {
      const entry = store.interpretations[spread.readingType];
      const cached = lang === SOURCE_LANGUAGE ? entry?.en : entry?.tr[lang];
      if (cached) {
        setState({ status: "done", text: cached });
        return;
      }
      setState({ status: "loading", message: t("interp.loading") });
      const res = await fetch("/api/interpretation", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          prompt: buildInterpretationPrompt(
            question,
            spread,
            reading,
            store.languages.find((l) => l.code === lang)?.name ?? lang
          ),
        }),
        signal: controller.signal,
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error ?? `Request failed (${res.status})`);
      if (!data.interpretation) {
        setState({ status: "done", text: t("interp.empty") });
        return;
      }
      const text = data.interpretation as string;
      if (lang === SOURCE_LANGUAGE) useTarotStore.getState().setInterpretation(spread.readingType, text);
      else useTarotStore.getState().setInterpretationTranslation(spread.readingType, lang, text);
      setState({ status: "done", text });
    } catch (err) {
      if (controller.signal.aborted) return;
      setState({ status: "error", message: err instanceof Error ? err.message : String(err) });
    }
  };

  const onOpenChange = (next: boolean) => {
    setOpen(next);
    if (!next) {
      abortRef.current?.abort();
      setState({ status: "idle" });
    }
  };

  return (
    <>
      <button
        type="button"
        className="t-btn disabled:opacity-50 disabled:cursor-not-allowed"
        disabled={!hasReading}
        title={hasReading ? undefined : t("interp.disabled")}
        onClick={() => {
          setOpen(true);
          void run();
        }}
      >
        {t("interp.button")}
      </button>
      <Dialog open={open} onOpenChange={onOpenChange}>
        <DialogContent className="t-dialog sm:max-w-2xl w-[calc(100vw-1.5rem)] max-h-[85vh] overflow-y-auto p-4 sm:p-6">
          <DialogHeader>
            <DialogTitle style={{ fontFamily: "'Cinzel', Georgia, serif", color: "var(--burgundy-deep)" }}>
              {t("interp.title", { spread: local.title })}
            </DialogTitle>
            {question ? <DialogDescription className="italic">&ldquo;{question}&rdquo;</DialogDescription> : null}
          </DialogHeader>

          {state.status === "loading" ? (
            <div className="flex flex-col items-center gap-4 py-8" role="status" aria-live="polite">
              <div className="h-12 w-12 rounded-full border-4 border-[color:var(--navy-light)] border-t-[color:var(--gold)] animate-spin" />
              <p className="italic text-[color:var(--ink-soft)]">{state.message}</p>
              <div className="w-full max-w-sm h-1.5 overflow-hidden rounded-full bg-[color:var(--navy-light)]">
                <div className="h-full w-1/3 rounded-full bg-[color:var(--bronze)] animate-[t-indeterminate_1.4s_ease-in-out_infinite]" />
              </div>
            </div>
          ) : null}

          {state.status === "error" ? (
            <div className="flex flex-col items-center gap-3 py-6 text-center">
              <p className="text-[color:var(--burgundy-deep)]">{state.message}</p>
              <button type="button" className="t-btn" onClick={() => void run()}>
                {t("interp.retry")}
              </button>
            </div>
          ) : null}

          {state.status === "done" ? (
            <div className="t-summary">
              {state.note ? <p className="italic text-[color:var(--ink-faint)] text-[0.85rem]">{state.note}</p> : null}
              <ReactMarkdown>{brToMarkdown(state.text)}</ReactMarkdown>
            </div>
          ) : null}
        </DialogContent>
      </Dialog>
    </>
  );
}
