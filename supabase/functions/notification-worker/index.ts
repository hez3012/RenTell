import nodemailer from "npm:nodemailer@6.9.16";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const GMAIL_USERNAME = Deno.env.get("GMAIL_USERNAME") ?? "";
const GMAIL_APP_PASSWORD = (Deno.env.get("GMAIL_APP_PASSWORD") ?? "").replace(/\s+/g, "");

const restHeaders: Record<string, string> = {
  apikey: SERVICE_ROLE_KEY,
  Authorization: `Bearer ${SERVICE_ROLE_KEY}`,
  "Content-Type": "application/json",
  Prefer: "return=representation",
};

async function rest(path: string, init: RequestInit = {}): Promise<any> {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: { ...restHeaders, ...(init.headers ?? {}) },
  });
  if (!response.ok) {
    throw new Error(`REST ${response.status}: ${await response.text()}`);
  }
  const text = await response.text();
  return text.length === 0 ? null : JSON.parse(text);
}

Deno.serve(async (req) => {
  if (req.method !== "POST" && req.method !== "GET") {
    return new Response("Method not allowed", { status: 405 });
  }
  if (!GMAIL_USERNAME || !GMAIL_APP_PASSWORD) {
    return new Response(
      JSON.stringify({ ok: false, error: "Gmail SMTP secrets are missing." }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }
  const transporter = nodemailer.createTransport({
    host: "smtp.gmail.com",
    port: 587,
    secure: false,
    requireTLS: true,
    auth: { user: GMAIL_USERNAME, pass: GMAIL_APP_PASSWORD },
  });

  let processed = 0;
  let sent = 0;
  let failed = 0;

  try {
    const pending = await rest(
      "notification_logs?channel=eq.email&status=eq.pending&order=created_at.asc&limit=20",
    );
    for (const log of pending ?? []) {
      processed += 1;
      try {
        const profiles = await rest(
          `profiles?id=eq.${log.recipient_id}&select=email,display_name`,
        );
        const profile = profiles?.[0];
        if (!profile?.email) {
          throw new Error("Recipient has no email address.");
        }
        const subject = log.subject || "RenTell notification";
        const text = log.body || "You have a new update in RenTell.";
        await transporter.sendMail({
          from: `"RenTell" <${GMAIL_USERNAME}>`,
          to: profile.email,
          subject,
          text: `${text}\n\n— RenTell\nPlease do not reply to this automated email.`,
        });
        await rest(`notification_logs?id=eq.${log.id}`, {
          method: "PATCH",
          body: JSON.stringify({
            status: "sent",
            attempts: (log.attempts ?? 0) + 1,
            sent_at: new Date().toISOString(),
            last_error: null,
          }),
        });
        sent += 1;
      } catch (error) {
        failed += 1;
        try {
          await rest(`notification_logs?id=eq.${log.id}`, {
            method: "PATCH",
            body: JSON.stringify({
              status: "failed",
              attempts: (log.attempts ?? 0) + 1,
              last_error: String(error).slice(0, 500),
            }),
          });
        } catch (_) {
          // Best-effort failure logging.
        }
      }
    }
    return new Response(
      JSON.stringify({ ok: true, processed, sent, failed }),
      { headers: { "Content-Type": "application/json" } },
    );
  } catch (error) {
    return new Response(
      JSON.stringify({ ok: false, error: String(error) }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }
});
