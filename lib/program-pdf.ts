import "server-only";
import { createHash } from "node:crypto";
import { spawn } from "node:child_process";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";

export type ProgramPdfPayload = Record<
  string,
  { data: string; activitati: { nume: string; ora: string }[] }
>;

const templatesDir = path.join(process.cwd(), "templates");
const typstBin = process.env.TYPST_BIN ?? "typst";

// Known location of the generated PDF. Override with PROGRAM_PDF_DIR to point
// at a persistent volume in production.
export const programPdfDir =
  process.env.PROGRAM_PDF_DIR ?? path.join(process.cwd(), ".cache", "program");
export const programPdfPath = path.join(programPdfDir, "program-liturgic.pdf");
const programHashPath = path.join(programPdfDir, "program-liturgic.sha256");

// Fingerprint of everything that determines the PDF: the schedule (in a fixed
// field order, so key ordering can't cause false differences) and the template.
async function fingerprint(program: ProgramPdfPayload): Promise<string> {
  const canonical = Object.entries(program).map(([key, day]) => [
    key,
    day.data,
    day.activitati.map((act) => [act.ora, act.nume]),
  ]);
  const template = await fs.readFile(path.join(templatesDir, "program.typ"));
  return createHash("sha256")
    .update(JSON.stringify(canonical))
    .update(template)
    .digest("hex");
}

async function cachedFingerprint(): Promise<string | null> {
  try {
    return (await fs.readFile(programHashPath, "utf8")).trim();
  } catch {
    return null;
  }
}

function compileTypst(cwd: string): Promise<void> {
  return new Promise((resolve, reject) => {
    const child = spawn(
      typstBin,
      ["compile", "--root", cwd, "--font-path", "fonts", "program.typ", "program.pdf"],
      { cwd },
    );

    let stderr = "";
    child.stderr.on("data", (chunk) => {
      stderr += chunk.toString();
    });
    child.on("error", reject);
    child.on("close", (code) => {
      if (code === 0) resolve();
      else reject(new Error(`typst exited with code ${code}: ${stderr}`));
    });
  });
}

async function build(program: ProgramPdfPayload): Promise<void> {
  // Nothing changed since the cached PDF was built: skip the compile.
  const hash = await fingerprint(program);
  if (hash === (await cachedFingerprint()) && (await programPdfExists())) return;

  // Isolated working directory: Typst only ever reads from here.
  const workDir = await fs.mkdtemp(path.join(os.tmpdir(), "program-typst-"));
  try {
    await fs.cp(templatesDir, workDir, { recursive: true });
    await fs.writeFile(path.join(workDir, "data.json"), JSON.stringify(program), "utf8");
    await compileTypst(workDir);

    // Publish atomically (temp file + rename) so a concurrent download never
    // sees a half-written PDF.
    await fs.mkdir(programPdfDir, { recursive: true });
    const tmp = `${programPdfPath}.${process.pid}.${Date.now()}.tmp`;
    await fs.copyFile(path.join(workDir, "program.pdf"), tmp);
    await fs.rename(tmp, programPdfPath);
    await fs.writeFile(programHashPath, hash, "utf8");
  } finally {
    await fs.rm(workDir, { recursive: true, force: true }).catch(() => {});
  }
}

// Single-flight with "latest wins": at most one compile runs at a time. If a
// newer program arrives while one is compiling, it is built right after, so
// the cached file always ends up reflecting the most recent save.
let running: Promise<void> | null = null;
let queued: { program: ProgramPdfPayload; promise: Promise<void> } | null = null;

export function regenerateProgramPdf(program: ProgramPdfPayload): Promise<void> {
  if (!running) {
    const p = build(program).finally(() => {
      running = null;
    });
    running = p;
    return p;
  }

  if (queued) {
    queued.program = program; // supersede the pending request
    return queued.promise;
  }

  const entry = {
    program,
    promise: undefined as unknown as Promise<void>,
  };
  entry.promise = running
    .catch(() => {})
    .then(() => {
      queued = null;
      return regenerateProgramPdf(entry.program);
    });
  queued = entry;
  return entry.promise;
}

// Cold start: concurrent requests with no cached file share a single build.
let ensuring: Promise<void> | null = null;

export function ensureProgramPdf(
  load: () => Promise<ProgramPdfPayload>,
): Promise<void> {
  if (!ensuring) {
    ensuring = (async () => {
      if (!(await programPdfExists())) {
        await regenerateProgramPdf(await load());
      }
    })().finally(() => {
      ensuring = null;
    });
  }
  return ensuring;
}

async function programPdfExists(): Promise<boolean> {
  try {
    await fs.access(programPdfPath);
    return true;
  } catch {
    return false;
  }
}

export async function readProgramPdf(): Promise<Buffer> {
  return fs.readFile(programPdfPath);
}
