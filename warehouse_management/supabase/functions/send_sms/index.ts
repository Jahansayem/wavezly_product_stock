// send_sms: sends marketing, receipt and due SMS for a shop through
// bulksmsbd.net, charging the shop's SMS credits per segment.
//
// The bulksmsbd API key lives only here, as the function secrets
// BULKSMSBD_API_KEY and BULKSMSBD_SENDER_ID. The app never sees it.
//
// POST {
//   kind: "marketing" | "receipt" | "due",
//   messages: [{ phone: "01XXXXXXXXX", name?: string, text: string }],
//   sale_id?: string
// }
// -> 200 { success, sent, failed, segments_used, balance,
//          results: [{ phone, status: "sent"|"failed", error? }] }
// -> 402 { success: false, error: "insufficient_credits", balance, needed }
//
// Segments are counted here; a count sent by the client is ignored.
// GSM-7 text: 160 chars for one SMS, 153 per part when longer.
// Any other character (Bangla): Unicode, 70 for one SMS, 67 per part.
// Credits for messages the provider rejects are refunded.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const PROVIDER_URL = "https://bulksmsbd.net/api/smsapi";
const KINDS = ["marketing", "receipt", "due"];
const MAX_RECIPIENTS = 500;
const MAX_TEXT_LENGTH = 1000;
const NUMBERS_PER_CALL = 50;
const PARALLEL_CALLS = 4;

const PROVIDER_ERRORS: Record<string, string> = {
  "1001": "ভুল নম্বর",
  "1002": "Sender ID সমস্যা",
  "1005": "সার্ভার সমস্যা",
  "1006": "Provider balance নেই",
  "1007": "Provider balance কম",
  "1011": "User খুঁজে পাওয়া যায়নি",
  "1013": "নম্বর ফরম্যাট ভুল",
  "1014": "বার্তা খালি",
  "1015": "বার্তা অনেক বড়",
  "1017": "SMS পাঠানো যায়নি",
  "1021": "নম্বর inactive",
  "1032": "API limit exceeded",
};

// GSM 03.38 basic set, and the extension set (each counts as 2).
const GSM_BASIC =
  "@£$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !\"#¤%&'()*+,-./0123456789:;<=>?" +
  "¡ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÑÜ§¿abcdefghijklmnopqrstuvwxyzäöñüà";
const GSM_EXTENDED = "^{}\\[~]|€\f";

export function countSegments(text: string) {
  let gsmUnits = 0;
  let isGsm = true;
  for (const ch of text) {
    if (GSM_BASIC.includes(ch)) gsmUnits += 1;
    else if (GSM_EXTENDED.includes(ch)) gsmUnits += 2;
    else {
      isGsm = false;
      break;
    }
  }
  if (isGsm) {
    const segments = gsmUnits <= 160 ? 1 : Math.ceil(gsmUnits / 153);
    return { encoding: "gsm" as const, units: gsmUnits, segments };
  }
  // UCS-2: characters outside the BMP (emoji) take two units.
  let units = 0;
  for (const ch of text) units += ch.codePointAt(0)! > 0xffff ? 2 : 1;
  const segments = units <= 70 ? 1 : Math.ceil(units / 67);
  return { encoding: "unicode" as const, units, segments };
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

// "+880 1711-123456", "8801711123456", "01711123456" -> "01711123456"
function normalizePhone(raw: unknown): string | null {
  let digits = String(raw ?? "").replace(/\D/g, "");
  if (digits.startsWith("880")) digits = digits.slice(2);
  return /^01[3-9]\d{8}$/.test(digits) ? digits : null;
}

type Item = {
  phone: string;
  name: string | null;
  text: string;
  encoding: "gsm" | "unicode";
  segments: number;
  status?: "sent" | "failed";
  code?: string;
  error?: string;
};

async function sendChunk(
  apiKey: string,
  senderId: string,
  text: string,
  phones: string[],
): Promise<{ ok: boolean; code: string; error?: string }> {
  try {
    const form = new URLSearchParams({
      api_key: apiKey,
      type: "text",
      senderid: senderId,
      number: phones.map((p) => `88${p}`).join(","),
      message: text,
    });
    const res = await fetch(PROVIDER_URL, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: form,
      signal: AbortSignal.timeout(20000),
    });
    const raw = await res.text();
    if (!res.ok) return { ok: false, code: `HTTP_${res.status}`, error: "Provider error" };
    let code = "";
    try {
      code = String(JSON.parse(raw)?.response_code ?? "");
    } catch {
      return { ok: false, code: "PARSE_ERROR", error: "Provider response unreadable" };
    }
    if (code === "202") return { ok: true, code };
    return { ok: false, code, error: PROVIDER_ERRORS[code] ?? `SMS পাঠানো যায়নি (${code})` };
  } catch (e) {
    return { ok: false, code: "NETWORK_ERROR", error: String(e) };
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const apiKey = Deno.env.get("BULKSMSBD_API_KEY") ?? "";
    const senderId = Deno.env.get("BULKSMSBD_SENDER_ID") ?? "";
    if (!apiKey || !senderId) {
      return json({ success: false, error: "SMS is not configured" }, 500);
    }

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // Who is calling, and whose credits pay?
    const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!token) return json({ success: false, error: "Not authenticated" }, 401);
    const { data: callerData, error: callerError } = await admin.auth.getUser(token);
    const caller = callerData?.user;
    if (callerError || !caller) {
      return json({ success: false, error: "Not authenticated" }, 401);
    }
    const { data: profile } = await admin
      .from("profiles")
      .select("owner_id, is_active")
      .eq("id", caller.id)
      .maybeSingle();
    if (profile?.is_active === false) {
      return json({ success: false, error: "Account inactive" }, 403);
    }
    const ownerId: string = profile?.owner_id || caller.id;

    // Validate the request.
    const body = await req.json().catch(() => null);
    const kind = String(body?.kind ?? "");
    if (!KINDS.includes(kind)) {
      return json({ success: false, error: "Invalid kind" }, 400);
    }
    const saleId = body?.sale_id == null ? null : String(body.sale_id).slice(0, 64);
    const input = Array.isArray(body?.messages) ? body.messages : [];
    if (input.length === 0) {
      return json({ success: false, error: "No recipients" }, 400);
    }
    if (input.length > MAX_RECIPIENTS) {
      return json({ success: false, error: `At most ${MAX_RECIPIENTS} recipients` }, 400);
    }

    const items: Item[] = [];
    const rejected: { phone: string; status: "failed"; error: string }[] = [];
    const seen = new Set<string>();
    for (const m of input) {
      const phone = normalizePhone(m?.phone);
      const text = String(m?.text ?? "").trim();
      if (!phone) {
        rejected.push({ phone: String(m?.phone ?? ""), status: "failed", error: "ভুল নম্বর" });
        continue;
      }
      if (!text || text.length > MAX_TEXT_LENGTH) {
        rejected.push({ phone, status: "failed", error: "বার্তা খালি বা অনেক বড়" });
        continue;
      }
      if (seen.has(phone)) continue;
      seen.add(phone);
      const info = countSegments(text);
      items.push({
        phone,
        name: m?.name ? String(m.name).slice(0, 120) : null,
        text,
        encoding: info.encoding,
        segments: info.segments,
      });
    }
    if (items.length === 0) {
      return json({ success: false, error: "No valid recipients", results: rejected }, 400);
    }

    // Take the credits up front; refund what fails.
    const needed = items.reduce((sum, i) => sum + i.segments, 0);
    const { data: afterTake, error: takeError } = await admin.rpc(
      "consume_sms_credits",
      { p_owner: ownerId, p_count: needed },
    );
    if (takeError) return json({ success: false, error: takeError.message }, 500);
    if (afterTake === -1) {
      const { data: row } = await admin
        .from("sms_credits")
        .select("balance")
        .eq("owner_id", ownerId)
        .maybeSingle();
      return json(
        { success: false, error: "insufficient_credits", balance: row?.balance ?? 0, needed },
        402,
      );
    }

    // Same text -> one provider call for up to NUMBERS_PER_CALL numbers.
    const groups = new Map<string, Item[]>();
    for (const item of items) {
      const list = groups.get(item.text) ?? [];
      list.push(item);
      groups.set(item.text, list);
    }
    const jobs: { text: string; batch: Item[] }[] = [];
    for (const [text, list] of groups) {
      for (let i = 0; i < list.length; i += NUMBERS_PER_CALL) {
        jobs.push({ text, batch: list.slice(i, i + NUMBERS_PER_CALL) });
      }
    }
    let next = 0;
    async function worker() {
      while (next < jobs.length) {
        const job = jobs[next++];
        const result = await sendChunk(apiKey, senderId, job.text, job.batch.map((i) => i.phone));
        for (const item of job.batch) {
          item.status = result.ok ? "sent" : "failed";
          item.code = result.code;
          item.error = result.error;
        }
      }
    }
    await Promise.all(Array.from({ length: Math.min(PARALLEL_CALLS, jobs.length) }, worker));

    const failedSegments = items
      .filter((i) => i.status !== "sent")
      .reduce((sum, i) => sum + i.segments, 0);
    let balance = afterTake as number;
    if (failedSegments > 0) {
      const { data: refunded } = await admin.rpc("refund_sms_credits", {
        p_owner: ownerId,
        p_count: failedSegments,
      });
      if (typeof refunded === "number") balance = refunded;
    }

    const batchId = crypto.randomUUID();
    const { error: logError } = await admin.from("sms_logs").insert(
      items.map((i) => ({
        owner_id: ownerId,
        sent_by: caller.id,
        kind,
        recipient_phone: i.phone,
        recipient_name: i.name,
        message: i.text,
        segments: i.segments,
        encoding: i.encoding,
        status: i.status ?? "failed",
        provider_code: i.code ?? null,
        error: i.status === "sent" ? null : (i.error ?? null),
        batch_id: batchId,
        sale_id: saleId,
      })),
    );
    if (logError) console.error("sms_logs insert failed", logError.message);

    const sent = items.filter((i) => i.status === "sent").length;
    return json({
      success: sent > 0,
      sent,
      failed: items.length - sent + rejected.length,
      segments_used: needed - failedSegments,
      balance,
      batch_id: batchId,
      results: [
        ...items.map((i) => ({
          phone: i.phone,
          status: i.status ?? "failed",
          ...(i.status === "sent" ? {} : { error: i.error ?? null }),
        })),
        ...rejected,
      ],
    });
  } catch (error) {
    return json({ success: false, error: String(error) }, 500);
  }
});
