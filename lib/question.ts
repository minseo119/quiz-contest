// qz_questions 행(그 대회의 출제자만 RLS로 읽음). [설계 3.1]
export type Question = {
  id: string;
  body: string;
  choices: string[];
  correct_choice: number;
  approved: boolean;
  criterion: string | null;
  evidence: string | null;
  evidence_source: string | null;
  origin: "manual" | "ai";
  created_at: string;
};

export const QUESTION_COLUMNS =
  "id, body, choices, correct_choice, approved, criterion, evidence, evidence_source, origin, created_at";
