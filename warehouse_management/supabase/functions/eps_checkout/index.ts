// eps_checkout: pays for a subscription plan through the EPS payment
// gateway (Easy Payment System, pgapi.eps.com.bd).
//
// Deployed with JWT verification OFF (EPS redirects the browser back here
// without a JWT; the app's POST calls are checked below with the caller's
// token).
//
// Secrets (Edge Functions -> Secrets, never in the repo or the app):
//   EPS_USERNAME, EPS_PASSWORD, EPS_HASH_KEY, EPS_MERCHANT_ID, EPS_STORE_ID
//   EPS_BASE_URL   default https://sandboxpgapi.eps.com.bd
//                  (live: https://pgapi.eps.com.bd)
//   EPS_RETURN_BASE  optional; base of the success/fail/cancel URLs sent to EPS
//                    (default: SUPABASE_URL/functions/v1/eps_checkout)
//
// POST { action: "init", plan_id, platform?: "android" | "ios" | "web" }
//   -> 200 { success, redirect_url, merchant_transaction_id }
//   Price comes from subscription_plans, never from the app.
// POST { action: "status", merchant_transaction_id }
//   -> 200 { success, status: "pending" | "approved" | "rejected" }
//   Asks EPS for the real status of a pending payment first.
// GET  ?mtid=...&result=success|fail|cancel   (EPS success/fail/cancel URL)
//   -> a small Bangla HTML page. The query data from EPS is not trusted:
//      the payment is re-checked with CheckMerchantTransactionStatus.
//
// A verified "Success" whose amount covers the plan price marks the
// request approved and makes the shop's entitlement active (lifetime: no
// end date; otherwise the end date moves on by the plan's months).

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import {
  createClient,
  SupabaseClient,
} from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const TRANSACTION_TYPE: Record<string, number> = { web: 1, android: 2, ios: 3 };

interface EpsConfig {
  base: string;
  userName: string;
  password: string;
  hashKey: string;
  merchantId: string;
  storeId: string;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function config(): EpsConfig | null {
  const c = {
    base: (Deno.env.get("EPS_BASE_URL") ?? "https://sandboxpgapi.eps.com.bd")
      .trim().replace(/\/+$/, ""),
    userName: (Deno.env.get("EPS_USERNAME") ?? "").trim(),
    password: (Deno.env.get("EPS_PASSWORD") ?? "").trim(),
    hashKey: (Deno.env.get("EPS_HASH_KEY") ?? "").trim(),
    merchantId: (Deno.env.get("EPS_MERCHANT_ID") ?? "").trim(),
    storeId: (Deno.env.get("EPS_STORE_ID") ?? "").trim(),
  };
  return c.userName && c.password && c.hashKey && c.merchantId && c.storeId
    ? c
    : null;
}

/// x-hash: HMAC-SHA512 of [data] with the UTF-8 hash key, as Base64.
export async function xHash(hashKey: string, data: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(hashKey),
    { name: "HMAC", hash: "SHA-512" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign("HMAC", key, enc.encode(data)),
  );
  let bin = "";
  for (const b of sig) bin += String.fromCharCode(b);
  return btoa(bin);
}

async function getToken(c: EpsConfig): Promise<string> {
  const res = await fetch(`${c.base}/v1/Auth/GetToken`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-hash": await xHash(c.hashKey, c.userName),
    },
    body: JSON.stringify({ userName: c.userName, password: c.password }),
  });
  const text = await res.text();
  let body: Record<string, unknown> | null = null;
  try {
    body = JSON.parse(text);
  } catch (_) {
    body = null;
  }
  if (!res.ok || !body?.token) {
    // Never log the credentials; EPS's reply carries no secrets.
    console.error(
      `EPS GetToken ${res.status} at ${c.base}: ${text.slice(0, 300)}`,
    );
    throw new Error(
      `EPS token failed: ${body?.errorMessage ?? body?.ErrorMessage ?? res.status}`,
    );
  }
  return body.token as string;
}

/// The payer's IP as nginx/Cloudflare pass it on (EPS asks for one).
function clientIp(req: Request): string {
  const fwd = req.headers.get("cf-connecting-ip") ??
    req.headers.get("x-forwarded-for")?.split(",")[0] ??
    req.headers.get("x-real-ip") ?? "";
  return fwd.trim() || "127.0.0.1";
}

/// Unique, numeric, at least 10 digits (EPS rule).
function newMerchantTransactionId(): string {
  const rand = crypto.getRandomValues(new Uint32Array(1))[0] % 100000;
  return `${Date.now()}${String(rand).padStart(5, "0")}`;
}

async function checkStatus(
  c: EpsConfig,
  mtid: string,
): Promise<Record<string, unknown>> {
  const token = await getToken(c);
  const res = await fetch(
    `${c.base}/v1/EPSEngine/CheckMerchantTransactionStatus?merchantTransactionId=${
      encodeURIComponent(mtid)
    }`,
    {
      headers: {
        "x-hash": await xHash(c.hashKey, mtid),
        Authorization: `Bearer ${token}`,
      },
    },
  );
  const body = await res.json().catch(() => null);
  if (!res.ok || !body) throw new Error(`EPS status failed: ${res.status}`);
  return body as Record<string, unknown>;
}

/// Re-checks a pending EPS request with EPS and applies the result.
/// [hint] is what the browser redirect said ("fail" / "cancel" end a
/// payment that EPS does not report as successful).
async function settle(
  admin: SupabaseClient,
  c: EpsConfig,
  mtid: string,
  hint?: string,
): Promise<"pending" | "approved" | "rejected"> {
  const { data: request } = await admin
    .from("subscription_payment_requests")
    .select("id, status, amount_bdt, plan_id, effective_owner_id")
    .eq("merchant_transaction_id", mtid)
    .eq("provider", "eps")
    .maybeSingle();
  if (!request) throw new Error("Unknown transaction");
  if (request.status !== "pending") return request.status;

  const eps = await checkStatus(c, mtid);
  const status = String(eps.Status ?? "");
  const paid = Number(eps.TotalAmount ?? 0);

  if (status.toLowerCase() === "success" && paid + 0.001 >= Number(request.amount_bdt)) {
    const { data: updated } = await admin
      .from("subscription_payment_requests")
      .update({
        status: "approved",
        reviewed_at: new Date().toISOString(),
        eps_transaction_id: String(eps.EpsTransactionId ?? ""),
        gateway_status: status,
        gateway_payload: eps,
        paid_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      })
      .eq("id", request.id)
      .eq("status", "pending") // only the first caller activates
      .select("id");
    if (updated && updated.length > 0) {
      await activate(admin, request.effective_owner_id, request.plan_id);
    }
    return "approved";
  }

  const finished = hint === "fail" || hint === "cancel" ||
    ["failed", "cancelled", "canceled", "declined"].includes(status.toLowerCase());
  if (finished) {
    await admin
      .from("subscription_payment_requests")
      .update({
        status: "rejected",
        reviewed_at: new Date().toISOString(),
        rejection_reason: `EPS: ${status || hint}`,
        gateway_status: status || hint,
        gateway_payload: eps,
        updated_at: new Date().toISOString(),
      })
      .eq("id", request.id)
      .eq("status", "pending");
    return "rejected";
  }
  return "pending";
}

async function activate(
  admin: SupabaseClient,
  ownerId: string,
  planId: string,
): Promise<void> {
  const { data: plan } = await admin
    .from("subscription_plans")
    .select("code, title_bn, is_lifetime, duration_months")
    .eq("id", planId)
    .single();
  if (!plan) throw new Error("Plan not found");
  const { data: current } = await admin
    .from("subscription_entitlements")
    .select("subscription_ends_at, status")
    .eq("effective_owner_id", ownerId)
    .maybeSingle();

  let endsAt: string | null = null;
  if (!plan.is_lifetime) {
    const now = new Date();
    const currentEnd = current?.subscription_ends_at
      ? new Date(current.subscription_ends_at)
      : null;
    const base = currentEnd && currentEnd > now ? currentEnd : now;
    base.setMonth(base.getMonth() + (plan.duration_months ?? 12));
    endsAt = base.toISOString();
  }

  await admin.from("subscription_entitlements").upsert({
    effective_owner_id: ownerId,
    status: "active",
    plan_code: plan.code,
    plan_name: plan.title_bn,
    subscription_ends_at: endsAt,
    grace_ends_at: null,
    read_only: false,
    updated_at: new Date().toISOString(),
  });
}

function page(title: string, body: string, ok: boolean): Response {
  const color = ok ? "#22C55E" : "#EF4444";
  const html = `<!doctype html><html lang="bn"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${title}</title></head>
<body style="font-family:sans-serif;text-align:center;padding:48px 16px;color:#1F2937">
<div style="font-size:56px;color:${color}">${ok ? "✓" : "!"}</div>
<h2>${title}</h2><p style="font-size:16px">${body}</p>
<p style="font-size:14px;color:#6B7280">এখন হালখাতা অ্যাপে ফিরে যান।</p>
</body></html>`;
  return new Response(html, {
    headers: { "Content-Type": "text/html; charset=utf-8" },
  });
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const c = config();

  // ---- Browser comes back from EPS ----------------------------------------
  if (req.method === "GET") {
    const url = new URL(req.url);
    const mtid = url.searchParams.get("mtid") ?? "";
    const result = url.searchParams.get("result") ?? "";
    if (!c || !/^\d{10,}$/.test(mtid)) {
      return page("পেমেন্ট পাওয়া যায়নি", "লেনদেনের তথ্য ঠিক নেই।", false);
    }
    try {
      const status = await settle(admin, c, mtid, result);
      if (status === "approved") {
        return page("পেমেন্ট সফল হয়েছে", "আপনার সাবস্ক্রিপশন চালু হয়েছে।", true);
      }
      if (status === "rejected") {
        return page("পেমেন্ট হয়নি", "কোনো টাকা কাটা হলে সাপোর্টে যোগাযোগ করুন।", false);
      }
      return page("পেমেন্ট যাচাই চলছে", "কিছুক্ষণ পর অ্যাপে আবার দেখুন।", true);
    } catch (_) {
      return page("পেমেন্ট যাচাই করা যায়নি", "কিছুক্ষণ পর অ্যাপে আবার দেখুন।", false);
    }
  }

  // ---- App calls ------------------------------------------------------------
  try {
    if (!c) return json({ success: false, error: "EPS is not configured" }, 503);

    const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data: callerData } = await admin.auth.getUser(token);
    const caller = callerData?.user;
    if (!token || !caller) {
      return json({ success: false, error: "Not authenticated" }, 401);
    }
    const { data: profile } = await admin
      .from("profiles")
      .select("owner_id, is_active, name, phone")
      .eq("id", caller.id)
      .maybeSingle();
    if (profile?.is_active === false) {
      return json({ success: false, error: "Account inactive" }, 403);
    }
    const ownerId: string = profile?.owner_id || caller.id;

    const body = await req.json().catch(() => null);
    const action = String(body?.action ?? "");

    if (action === "status") {
      const mtid = String(body?.merchant_transaction_id ?? "");
      const { data: own } = await admin
        .from("subscription_payment_requests")
        .select("id")
        .eq("merchant_transaction_id", mtid)
        .eq("effective_owner_id", ownerId)
        .maybeSingle();
      if (!own) return json({ success: false, error: "Unknown transaction" }, 404);
      return json({ success: true, status: await settle(admin, c, mtid) });
    }

    if (action !== "init") {
      return json({ success: false, error: "Invalid action" }, 400);
    }

    const { data: plan } = await admin
      .from("subscription_plans")
      .select("id, code, title_bn, price_bdt, is_active")
      .eq("id", String(body?.plan_id ?? ""))
      .maybeSingle();
    if (!plan || !plan.is_active) {
      return json({ success: false, error: "Plan not found" }, 404);
    }
    const { data: channel } = await admin
      .from("subscription_payment_channels")
      .select("id")
      .eq("method", "eps")
      .eq("is_active", true)
      .limit(1)
      .maybeSingle();
    if (!channel) return json({ success: false, error: "EPS is not enabled" }, 503);

    const mtid = newMerchantTransactionId();
    const { data: request, error: insertError } = await admin
      .from("subscription_payment_requests")
      .insert({
        effective_owner_id: ownerId,
        submitted_by: caller.id,
        plan_id: plan.id,
        channel_id: channel.id,
        plan_code: plan.code,
        plan_title_bn: plan.title_bn,
        amount_bdt: plan.price_bdt,
        transaction_id: mtid,
        merchant_transaction_id: mtid,
        provider: "eps",
        status: "pending",
      })
      .select("id")
      .single();
    if (insertError || !request) {
      return json({ success: false, error: "Could not create the order" }, 500);
    }

    // EPS only accepts return URLs on the merchant's registered domain; EPS_RETURN_BASE
    // points at a redirect there (newtolet.com/halkhata-eps/ -> this function).
    const returnBase = (Deno.env.get("EPS_RETURN_BASE") ?? "").trim() ||
      `${supabaseUrl}/functions/v1/eps_checkout`;
    const back = `${returnBase}?mtid=${mtid}&result=`;
    const phone = String(profile?.phone ?? caller.phone ?? "").replace(/^\+?88/, "");
    let epsToken: string;
    try {
      epsToken = await getToken(c);
    } catch (error) {
      await admin
        .from("subscription_payment_requests")
        .update({
          status: "rejected",
          reviewed_at: new Date().toISOString(),
          rejection_reason: String((error as Error)?.message ?? error),
        })
        .eq("id", request.id);
      throw error;
    }
    const res = await fetch(`${c.base}/v1/EPSEngine/InitializeEPS`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-hash": await xHash(c.hashKey, mtid),
        Authorization: `Bearer ${epsToken}`,
      },
      body: JSON.stringify({
        merchantId: c.merchantId,
        storeId: c.storeId,
        CustomerOrderId: request.id,
        merchantTransactionId: mtid,
        transactionTypeId: TRANSACTION_TYPE[String(body?.platform ?? "android")] ?? 2,
        financialEntityId: 0,
        transitionStatusId: 0,
        totalAmount: Number(plan.price_bdt),
        ipAddress: clientIp(req),
        version: "1",
        successUrl: `${back}success`,
        failUrl: `${back}fail`,
        cancelUrl: `${back}cancel`,
        customerName: String(profile?.name || "Halkhata customer"),
        customerEmail: caller.email || "customer@halkhata.app",
        CustomerAddress: "Bangladesh",
        CustomerCity: "Dhaka",
        CustomerState: "Dhaka",
        CustomerPostcode: "1000",
        CustomerCountry: "BD",
        CustomerPhone: phone || "01000000000",
        ShippingMethod: "NO",
        NoOfItem: "1",
        ProductName: `Halkhata ${plan.code}`,
        ProductProfile: "subscription",
        ProductCategory: "Software",
        ProductList: [
          {
            ProductName: `Halkhata ${plan.code}`,
            NoOfItem: "1",
            ProductProfile: "subscription",
            ProductCategory: "Software",
            ProductPrice: String(Number(plan.price_bdt)),
          },
        ],
        ValueA: ownerId,
      }),
    });
    const initText = await res.text();
    let init: Record<string, unknown> | null = null;
    try {
      init = JSON.parse(initText);
    } catch (_) {
      init = null;
    }
    const redirect = init?.RedirectURL ?? init?.redirectURL;
    if (!res.ok || !redirect) {
      console.error(`EPS InitializeEPS ${res.status}: ${initText.slice(0, 300)}`);
      await admin
        .from("subscription_payment_requests")
        .update({
          status: "rejected",
          reviewed_at: new Date().toISOString(),
          rejection_reason: `EPS init: ${init?.ErrorMessage ?? res.status}`,
          gateway_payload: init,
        })
        .eq("id", request.id);
      return json({ success: false, error: "EPS could not start the payment" }, 502);
    }
    await admin
      .from("subscription_payment_requests")
      .update({ gateway_payload: init, gateway_status: "initiated" })
      .eq("id", request.id);

    return json({ success: true, redirect_url: redirect, merchant_transaction_id: mtid });
  } catch (error) {
    console.error(`eps_checkout: ${String((error as Error)?.message ?? error)}`);
    return json({ success: false, error: String((error as Error)?.message ?? error) }, 500);
  }
});
