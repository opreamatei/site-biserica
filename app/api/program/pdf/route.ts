import { NextResponse } from "next/server";
import { readClient } from "@/lib/sanity";
import { ensureProgramPdf, readProgramPdf } from "@/lib/program-pdf";
import fs from "node:fs/promises";
import path from "node:path";

export const runtime = "nodejs";

type ProgramActivity = {
  nume: string;
  ora: string;
};

type ProgramDay = {
  data: string;
  activitati: ProgramActivity[];
};

type ProgramPayload = Record<string, ProgramDay>;

type ProgramActivityDoc = {
  nume?: string;
  ora?: string;
};

type ProgramDayDoc = {
  dayKey?: string;
  data?: string;
  activitati?: ProgramActivityDoc[];
};

type ProgramDoc = {
  days?: ProgramDayDoc[];
};

const PROGRAM_DOC_ID = "program-liturgic";
const programJsonPath = path.join(process.cwd(), "public", "data", "program.json");

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const normalizeActivity = (value: unknown): ProgramActivity | null => {
  if (!isRecord(value)) return null;
  if (typeof value.nume !== "string") return null;
  return {
    nume: value.nume,
    ora: typeof value.ora === "string" ? value.ora : "",
  };
};

const toPayload = (days: ProgramDayDoc[] | undefined): ProgramPayload => {
  const payload: ProgramPayload = {};
  if (!Array.isArray(days)) return payload;
  for (const day of days) {
    if (!day || typeof day.dayKey !== "string") continue;
    const activitati = Array.isArray(day.activitati)
      ? day.activitati
          .map(normalizeActivity)
          .filter((act): act is ProgramActivity => act !== null)
      : [];
    payload[day.dayKey] = {
      data: typeof day.data === "string" ? day.data : "",
      activitati,
    };
  }
  return payload;
};

async function readProgramFromSanity(): Promise<ProgramPayload | null> {
  const doc = await readClient.fetch<ProgramDoc | null>(
    `*[_type == "program" && _id == $id][0]{days}`,
    { id: PROGRAM_DOC_ID },
  );
  if (!doc) return null;
  const payload = toPayload(doc.days);
  return Object.keys(payload).length > 0 ? payload : null;
}

async function readProgram(): Promise<ProgramPayload> {
  try {
    const sanityPayload = await readProgramFromSanity();
    if (sanityPayload) return sanityPayload;
  } catch (error) {
    console.error("[program-pdf] Failed to read from Sanity", error);
  }
  const raw = await fs.readFile(programJsonPath, "utf8");
  return JSON.parse(raw) as ProgramPayload;
}

export async function GET() {
  try {
    // The PDF is regenerated when the schedule is saved. Build it here only
    // if it is missing (first run, wiped cache, schedule edited elsewhere).
    await ensureProgramPdf(readProgram);

    const pdf = await readProgramPdf();
    return new NextResponse(new Uint8Array(pdf), {
      status: 200,
      headers: {
        "Content-Type": "application/pdf",
        "Content-Disposition": 'inline; filename="program-liturgic.pdf"',
        "Cache-Control": "no-cache",
      },
    });
  } catch (error) {
    console.error("[program-pdf] Failed to serve PDF", error);
    return NextResponse.json(
      { error: "Nu s-a putut genera programul PDF." },
      { status: 500 },
    );
  }
}
