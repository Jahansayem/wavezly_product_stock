// Push "নতুন অর্ডার" to the store owner and the owner's staff when a
// storefront order is placed. Called by a Database Webhook on
// public.online_orders (INSERT); the payload is { type, table, record, ... }.
//
// Secrets: ONESIGNAL_APP_ID (optional, defaults to the app's id) and
// ONESIGNAL_REST_API_KEY.
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ONESIGNAL_APP_ID = Deno.env.get("ONESIGNAL_APP_ID") ??
  "38885689-4f43-4d42-8c17-cbcd852fba07";
const ONESIGNAL_API_KEY = Deno.env.get("ONESIGNAL_REST_API_KEY") ?? "";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const bnDigits = (s: string) =>
  s.replace(/[0-9]/g, (d) => "০১২৩৪৫৬৭৮৯"[Number(d)]);

serve(async (req) => {
  try {
    if (!ONESIGNAL_API_KEY) throw new Error("ONESIGNAL_REST_API_KEY not set");

    const payload = await req.json();
    const order = payload?.record;
    if (payload?.type !== "INSERT" || !order?.id || !order?.user_id) {
      return json({ skipped: true });
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
    );

    // Owner plus active staff of that owner.
    const { data: users, error } = await supabase
      .from("profiles")
      .select("id")
      .or(`id.eq.${order.user_id},owner_id.eq.${order.user_id}`);
    if (error) throw error;
    const externalIds = Array.from(
      new Set([order.user_id, ...(users ?? []).map((u) => u.id)]),
    );

    const total = bnDigits(Number(order.total ?? 0).toLocaleString("en-US"));
    const title = `🛒 নতুন অর্ডার ${order.order_number}`;
    const body = `${order.customer_name} · ৳${total}`;

    const res = await fetch("https://onesignal.com/api/v1/notifications", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Basic ${ONESIGNAL_API_KEY}`,
      },
      body: JSON.stringify({
        app_id: ONESIGNAL_APP_ID,
        include_external_user_ids: externalIds,
        headings: { en: title },
        contents: { en: body },
        priority: 10,
        data: {
          type: "online_order",
          order_id: order.id,
          order_number: order.order_number,
        },
      }),
    });
    const result = await res.json();
    return json({ success: res.ok, notification_id: result.id });
  } catch (error) {
    console.error("notify_new_online_order failed:", error);
    return json({ error: (error as Error).message }, 500);
  }
});
