// The importance quiz: answers -> importance (0-100), life area, intensity, time anchor, step cap.
// This is the single source of truth for the formula written in docs/PRODUCT.md §3.
// Plain logic:
//   1. Turn each scaled answer into a number between 0 and 1.
//   2. Importance = 100 x (0.35 fit + 0.25 pull + 0.25 when + 0.15 time), rounded.
//   3. Intensity: little time OR low importance -> light. High importance AND real time -> full.
//      Everything else -> steady.
import { HttpError } from "./http.ts";

export const AREA_KEYS = ["body", "mind", "craft", "home", "people", "play"] as const;
export type AreaKey = typeof AREA_KEYS[number];

export const ANCHORS = ["morning", "midday", "afternoon", "evening", "night", "anytime"] as const;
export type Anchor = typeof ANCHORS[number];

export type Intensity = "light" | "steady" | "full";

/** Question id -> allowed integer range. Must match PRODUCT.md and the Swift quiz. */
export const QUIZ_QUESTIONS = {
  q_pull: { min: 1, max: 5 }, // drag: how strongly did it pull at you
  q_fit: { min: 1, max: 5 }, // drag: how close is it to the life you want
  q_area: { min: 0, max: 5 }, // tap: area index into AREA_KEYS
  q_when: { min: 1, max: 4 }, // tap: 1 someday, 2 this month, 3 this week, 4 today
  q_time: { min: 1, max: 4 }, // tap: 1 = 2 min, 2 = 10 min, 3 = 20 min, 4 = 45 min a day
  q_slot: { min: 0, max: 5 }, // tap: index into ANCHORS (5 = anytime)
} as const;
export type QuizId = keyof typeof QUIZ_QUESTIONS;
export type Quiz = Record<QuizId, number>;

/** Minutes a day the person said they can give, by q_time answer. */
export const MINUTES_BY_TIME: Record<number, number> = { 1: 2, 2: 10, 3: 20, 4: 45 };

/** Steps per plan, matching QuibleeCore LocalPlanGenerator.stepCount. */
export const STEP_COUNT: Record<Intensity, number> = { light: 2, steady: 3, full: 5 };

/** Default time anchor per area, matching QuibleeCore LocalPlanGenerator.anchor(forAreaKey:). */
export const AREA_ANCHOR: Record<AreaKey, Anchor> = {
  body: "morning",
  mind: "evening",
  craft: "midday",
  home: "evening",
  people: "afternoon",
  play: "afternoon",
};

/** First minute of each anchor window, matching QuibleeCore DayAnchor.window.lowerBound. */
export const ANCHOR_START: Record<Anchor, number> = {
  morning: 420,
  midday: 690,
  afternoon: 840,
  evening: 1080,
  night: 1260,
  anytime: 540,
};

export function parseQuiz(raw: unknown): Quiz {
  if (raw === null || typeof raw !== "object" || Array.isArray(raw)) {
    throw new HttpError(400, "bad_request", "quiz must be an object of question id to integer.");
  }
  const input = raw as Record<string, unknown>;
  for (const key of Object.keys(input)) {
    if (!(key in QUIZ_QUESTIONS)) throw new HttpError(400, "bad_request", `Unknown quiz question: ${key.slice(0, 32)}`);
  }
  const out = {} as Quiz;
  for (const [id, range] of Object.entries(QUIZ_QUESTIONS) as [QuizId, { min: number; max: number }][]) {
    const value = input[id];
    if (typeof value !== "number" || !Number.isInteger(value) || value < range.min || value > range.max) {
      throw new HttpError(400, "bad_request", `quiz.${id} must be an integer from ${range.min} to ${range.max}.`);
    }
    out[id] = value;
  }
  return out;
}

export interface QuizResult {
  importance: number; // 0-100
  intensity: Intensity;
  areaKey: AreaKey;
  anchor: Anchor;
  minutesPerDay: number; // cap for any single step
  stepCount: number;
}

export function scoreQuiz(q: Quiz): QuizResult {
  const pull = (q.q_pull - 1) / 4;
  const fit = (q.q_fit - 1) / 4;
  const when = (q.q_when - 1) / 3;
  const time = (q.q_time - 1) / 3;
  const importance = Math.round(100 * (0.35 * fit + 0.25 * pull + 0.25 * when + 0.15 * time));

  let intensity: Intensity;
  if (importance < 40 || q.q_time === 1) intensity = "light";
  else if (importance >= 70 && q.q_time >= 3) intensity = "full";
  else intensity = "steady";

  const areaKey = AREA_KEYS[q.q_area];
  const slot = ANCHORS[q.q_slot];
  const anchor: Anchor = slot === "anytime" ? AREA_ANCHOR[areaKey] : slot;

  return {
    importance,
    intensity,
    areaKey,
    anchor,
    minutesPerDay: MINUTES_BY_TIME[q.q_time],
    stepCount: STEP_COUNT[intensity],
  };
}
