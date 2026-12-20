// Plan building blocks shared by generate-plan.
// Plain logic:
//   * A draft step = title, detail, minutes, habit or not, how often.
//   * The fallback plan copies QuibleeCore's LocalPlanGenerator (same 5 templates, same counts),
//     so a plan written offline and a plan written here look alike.
//   * Every step is capped at the minutes a day the person said they have.
//   * Placement copies QuibleeCore's DayPlanner: first free quarter-hour at or after the
//     anchor's start, never on top of another step or an existing habit.
import { ANCHOR_START, type Anchor, type QuizResult } from "./scoring.ts";
import { clip } from "./validate.ts";

export type FrequencyJson =
  | { kind: "daily" }
  | { kind: "weekdays"; days: number[] }
  | { kind: "times_per_week"; count: number };

export interface DraftStep {
  title: string;
  detail: string;
  minutes: number;
  isHabit: boolean;
  frequency: FrequencyJson;
}

export interface DraftPlan {
  title: string;
  summary: string;
  steps: DraftStep[];
}

export interface StepRow {
  sort: number;
  title: string;
  detail: string;
  anchor: Anchor;
  start_minute: number;
  duration_minutes: number;
  is_habit: boolean;
  frequency: FrequencyJson;
}

export interface ReelContext {
  caption: string | null;
  userNote: string | null;
  author: string | null;
  platform: string;
}

/** Same rule as Swift Reel.subject: note first, then caption, first line, max 60 chars. */
export function subjectOf(reel: ReelContext): string {
  const source = [reel.userNote, reel.caption].map((s) => (s ?? "").trim()).find((s) => s.length > 0);
  if (!source) return "this idea";
  const firstLine = source.split(/\r?\n/)[0];
  return firstLine.length > 60 ? firstLine.slice(0, 57) + "..." : firstLine;
}

function summaryFor(areaTitle: string | null, intensity: QuizResult["intensity"]): string {
  const place = areaTitle ? `your ${areaTitle} area` : "your day";
  switch (intensity) {
    case "light":
      return `A small first try for ${place}.`;
    case "steady":
      return `A first try, then a repeat you can keep, for ${place}.`;
    case "full":
      return `A full routine built up over the week for ${place}.`;
  }
}

/** Deterministic plan, no network. Mirrors LocalPlanGenerator.templates. */
export function fallbackPlan(reel: ReelContext, result: QuizResult, areaTitle: string | null): DraftPlan {
  const subject = subjectOf(reel);
  const templates: DraftStep[] = [
    {
      title: "Name the one thing to copy",
      detail: `Watch it once more and write down the single move worth keeping from: ${subject}`,
      minutes: 5,
      isHabit: false,
      frequency: { kind: "daily" },
    },
    {
      title: "Do the smallest version",
      detail: "Ten minutes, no setup beyond what is already in reach. Done counts more than good.",
      minutes: 10,
      isHabit: true,
      frequency: { kind: "daily" },
    },
    {
      title: "Set up what it needs",
      detail: "Lay out, buy or book whatever stopped you from starting straight away.",
      minutes: 15,
      isHabit: false,
      frequency: { kind: "daily" },
    },
    {
      title: "Go one size bigger",
      detail: "Same thing, a little longer or a little harder than last time.",
      minutes: 25,
      isHabit: true,
      frequency: { kind: "times_per_week", count: 3 },
    },
    {
      title: "Look back and adjust",
      detail: "What worked, what did not, and what changes next week.",
      minutes: 10,
      isHabit: true,
      frequency: { kind: "weekdays", days: [7] },
    },
  ];
  const trimmed = subject.replace(/^[. ]+|[. ]+$/g, "");
  return {
    title: trimmed === "this idea" ? "Make this one real" : trimmed,
    summary: summaryFor(areaTitle, result.intensity),
    steps: templates.slice(0, result.stepCount),
  };
}

function normaliseFrequency(kind: string, days: unknown, count: unknown): FrequencyJson {
  if (kind === "weekdays" && Array.isArray(days)) {
    const clean = [...new Set(days.filter((d): d is number => Number.isInteger(d) && d >= 1 && d <= 7))].sort();
    if (clean.length > 0) return { kind: "weekdays", days: clean };
  }
  if (kind === "times_per_week" && typeof count === "number" && Number.isFinite(count)) {
    return { kind: "times_per_week", count: Math.min(7, Math.max(1, Math.round(count))) };
  }
  return { kind: "daily" };
}

/** Model output as produced by the structured-output schema in generate-plan. */
export interface ModelPlan {
  title: string;
  summary: string;
  steps: Array<{
    title: string;
    detail: string;
    is_habit: boolean;
    minutes: number;
    frequency: "daily" | "weekdays" | "times_per_week";
    days: number[];
    times_per_week: number;
  }>;
}

/**
 * Checks and cleans model output. Returns null when it is unusable (then the caller uses the
 * fallback). Never trusts the model for counts, lengths or ranges.
 */
export function validateModelPlan(raw: ModelPlan | null | undefined, result: QuizResult): DraftPlan | null {
  if (!raw || typeof raw !== "object" || !Array.isArray(raw.steps)) return null;
  const title = clip(raw.title, 120);
  if (!title) return null;
  const steps: DraftStep[] = [];
  for (const s of raw.steps.slice(0, result.stepCount)) {
    const stepTitle = clip(s?.title, 120);
    if (!stepTitle) continue;
    const minutes = Number.isFinite(s.minutes) ? Math.round(s.minutes) : 5;
    const isHabit = s.is_habit === true;
    steps.push({
      title: stepTitle,
      detail: clip(s.detail, 600) ?? "",
      minutes: Math.min(Math.max(minutes, 1), 240),
      isHabit,
      frequency: isHabit ? normaliseFrequency(s.frequency, s.days, s.times_per_week) : { kind: "daily" },
    });
  }
  if (steps.length === 0) return null;
  // Every plan carries at least one habit: that is what keeps a plan going.
  if (!steps.some((s) => s.isHabit)) {
    const target = steps.length > 1 ? steps[1] : steps[0];
    target.isHabit = true;
    target.frequency = { kind: "daily" };
  }
  return { title, summary: clip(raw.summary, 600) ?? "", steps };
}

const GRID = 15;
const LAST_START = 23 * 60 + 30;
const roundUp = (m: number) => (m % GRID === 0 ? m : m + (GRID - (m % GRID)));

function firstFreeStart(desired: number, duration: number, occupied: Array<[number, number]>): number {
  let start = roundUp(Math.max(desired, 0));
  for (let guard = 0; guard < 200; guard++) {
    const clash = occupied.find(([a, b]) => a < start + duration && start < b);
    if (!clash) break;
    start = roundUp(clash[1]);
  }
  return start > LAST_START ? roundUp(Math.max(desired, 0)) : start;
}

/**
 * Caps durations, assigns anchors (habits -> the quiz anchor, one-offs -> anytime, as the Swift
 * generator does), then places each step on the day grid around `busy` ranges.
 */
export function placeSteps(draft: DraftPlan, result: QuizResult, busy: Array<[number, number]>): StepRow[] {
  const occupied = [...busy];
  return draft.steps.map((step, index) => {
    const duration = Math.min(step.minutes, Math.max(result.minutesPerDay, 2));
    const anchor: Anchor = step.isHabit ? result.anchor : "anytime";
    const start = firstFreeStart(ANCHOR_START[anchor], Math.max(duration, 5), occupied);
    occupied.push([start, start + Math.max(duration, 5)]);
    return {
      sort: index,
      title: step.title,
      detail: step.detail,
      anchor,
      start_minute: start,
      duration_minutes: duration,
      is_habit: step.isHabit,
      frequency: step.frequency,
    };
  });
}
