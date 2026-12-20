import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
if (!supabaseUrl || !serviceKey) throw new Error("Supabase function environment is incomplete");

const db = createClient(supabaseUrl, serviceKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const allowedOrigins = new Set([
  "https://nick3go.github.io",
  "http://localhost:5173",
  "http://127.0.0.1:5500",
]);

function response(body: unknown, status = 200, origin = "") {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": origin || "https://nick3go.github.io",
      "Access-Control-Allow-Headers": "content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    },
  });
}

async function rpc(name: string, args: Record<string, unknown> = {}) {
  const { data, error } = await db.rpc(name, args);
  if (error) throw new Error(error.message);
  return data;
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") ?? "";
  if (origin && !allowedOrigins.has(origin)) return response({ error: "Origin not allowed" }, 403);
  if (req.method === "OPTIONS") return response({}, 200, origin);
  if (req.method !== "POST") return response({ error: "Use POST" }, 405, origin);

  try {
    const body = await req.json();
    if (!body || typeof body !== "object" || typeof body.action !== "string") {
      return response({ error: "Invalid request" }, 400, origin);
    }

    switch (body.action) {
      case "learner-data": {
        const data = await rpc("learn_english_get_data", { p_username: String(body.username ?? "") });
        return response(data, 200, origin);
      }
      case "answer": {
        const wordId = String(body.wordId ?? "");
        if (!/^[0-9a-f-]{36}$/i.test(wordId) || typeof body.correct !== "boolean") {
          return response({ error: "Invalid answer" }, 400, origin);
        }
        await rpc("learn_english_record_answer", {
          p_username: String(body.username ?? ""),
          p_word_id: wordId,
          p_is_correct: body.correct,
        });
        return response({ ok: true }, 200, origin);
      }
      case "admin-setup": {
        const ok = await rpc("learn_english_admin_setup", {
          p_setup_token: String(body.setupToken ?? ""),
          p_new_password: String(body.password ?? ""),
        });
        return ok
          ? response({ ok: true }, 200, origin)
          : response({ error: "Setup code is invalid or has already been used" }, 403, origin);
      }
      case "admin-data":
      case "admin-save":
      case "admin-delete": {
        const ok = await rpc("learn_english_admin_login", { p_password: String(body.password ?? "") });
        if (!ok) return response({ error: "Incorrect admin password" }, 401, origin);
        if (body.action === "admin-data") {
          return response({ lessons: await rpc("learn_english_admin_data") }, 200, origin);
        }
        if (body.action === "admin-save") {
          if (!body.lesson || typeof body.lesson !== "object") {
            return response({ error: "Lesson data is required" }, 400, origin);
          }
          return response({ lesson: await rpc("learn_english_save_lesson", { p_lesson: body.lesson }) }, 200, origin);
        }
        const lessonId = String(body.lessonId ?? "");
        if (!/^[0-9a-f-]{36}$/i.test(lessonId)) return response({ error: "Invalid lesson ID" }, 400, origin);
        await rpc("learn_english_delete_lesson", { p_lesson_id: lessonId });
        return response({ ok: true }, 200, origin);
      }
      default:
        return response({ error: "Unknown action" }, 400, origin);
    }
  } catch (error) {
    console.error("learn-english request failed", error);
    return response({ error: "The request could not be completed" }, 500, origin);
  }
});