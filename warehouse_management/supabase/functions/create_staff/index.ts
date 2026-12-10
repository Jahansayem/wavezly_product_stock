// create_staff: lets a shop OWNER create or remove a staff login.
//
// POST { action: "create", name, phone: "01XXXXXXXXX", staff_role, permissions }
//   -> { success: true, user_id, pin }
// POST { action: "delete", user_id }
//   -> { success: true }
//
// Staff sign in like every user: phone-88<number>@halkhata.app + a 5-digit
// PIN whose sha256 lives in user_security. The auth user is created with
// metadata role STAFF + owner_id, so the create_profile_on_signup trigger
// makes the STAFF profile row.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const STAFF_ROLES = ["MANAGER", "SALESMAN", "CASHIER"];
const PERMISSION_KEYS = [
  "sell",
  "purchase",
  "due_book",
  "expense",
  "stock",
  "reports",
  "cashbox",
  "settings",
];

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function sha256Hex(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function randomDigits(count: number): string {
  const values = crypto.getRandomValues(new Uint32Array(count));
  return Array.from(values, (v) => (v % 10).toString()).join("");
}

function randomPassword(): string {
  const values = crypto.getRandomValues(new Uint8Array(24));
  return Array.from(values, (b) => b.toString(16).padStart(2, "0")).join("");
}

function sanitizePermissions(input: unknown): Record<string, boolean> {
  const result: Record<string, boolean> = {};
  const source = (input && typeof input === "object")
    ? input as Record<string, unknown>
    : {};
  for (const key of PERMISSION_KEYS) {
    result[key] = source[key] === true;
  }
  return result;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // Who is calling?
    const token = (req.headers.get("Authorization") ?? "").replace(
      /^Bearer\s+/i,
      "",
    );
    if (!token) return json({ success: false, error: "Not authenticated" }, 401);

    const { data: callerData, error: callerError } = await admin.auth.getUser(
      token,
    );
    const caller = callerData?.user;
    if (callerError || !caller) {
      return json({ success: false, error: "Not authenticated" }, 401);
    }

    const { data: callerProfile } = await admin
      .from("profiles")
      .select("role")
      .eq("id", caller.id)
      .maybeSingle();
    if (callerProfile?.role !== "OWNER") {
      return json({ success: false, error: "Only the owner can manage staff" }, 403);
    }

    const body = await req.json();
    const action = body?.action;

    if (action === "create") {
      const name = String(body.name ?? "").trim();
      const localPhone = String(body.phone ?? "").replace(/\D/g, "")
        .replace(/^88/, "");
      const staffRole = String(body.staff_role ?? "").toUpperCase();
      const permissions = sanitizePermissions(body.permissions);

      if (!name) return json({ success: false, error: "Name is required" }, 400);
      if (!/^01\d{9}$/.test(localPhone)) {
        return json({ success: false, error: "Invalid phone number" }, 400);
      }
      if (!STAFF_ROLES.includes(staffRole)) {
        return json({ success: false, error: "Invalid staff role" }, 400);
      }

      const phone = `88${localPhone}`;
      const email = `phone-${phone}@halkhata.app`;

      const { data: created, error: createError } = await admin.auth.admin
        .createUser({
          email,
          password: randomPassword(),
          email_confirm: true,
          user_metadata: {
            name,
            phone,
            role: "STAFF",
            owner_id: caller.id,
            staff_role: staffRole,
            permissions,
          },
        });

      if (createError || !created?.user) {
        const message = createError?.message ?? "Could not create user";
        const exists = /already|registered|exists/i.test(message);
        return json(
          { success: false, error: exists ? "PHONE_EXISTS" : message },
          exists ? 409 : 400,
        );
      }

      const userId = created.user.id;
      const pin = randomDigits(5);

      const { error: pinError } = await admin.from("user_security").insert({
        user_id: userId,
        pin_hash: await sha256Hex(pin),
        pin_created_at: new Date().toISOString(),
      });
      if (pinError) {
        await admin.auth.admin.deleteUser(userId);
        return json({ success: false, error: pinError.message }, 500);
      }

      return json({ success: true, user_id: userId, pin });
    }

    if (action === "delete") {
      const userId = String(body.user_id ?? "");
      if (!userId) return json({ success: false, error: "user_id is required" }, 400);

      const { data: target } = await admin
        .from("profiles")
        .select("owner_id, role")
        .eq("id", userId)
        .maybeSingle();
      if (!target || target.role !== "STAFF" || target.owner_id !== caller.id) {
        return json({ success: false, error: "Not your staff member" }, 403);
      }

      const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
      if (deleteError) {
        return json({ success: false, error: deleteError.message }, 500);
      }
      // profiles.id references auth.users with cascade in most setups; make
      // sure the row is gone either way.
      await admin.from("profiles").delete().eq("id", userId);
      await admin.from("user_security").delete().eq("user_id", userId);

      return json({ success: true });
    }

    return json({ success: false, error: "Unknown action" }, 400);
  } catch (error) {
    return json({ success: false, error: String(error) }, 500);
  }
});
