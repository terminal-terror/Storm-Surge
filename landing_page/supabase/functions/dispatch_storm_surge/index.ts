// supabase/functions/dispatch_storm_surge/index.ts
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

// Keep these aligned with your Flutter constants
const START_RADIUS_MILES = 25;
const STEP_RADIUS_MILES = 10;
const MAX_RADIUS_MILES = 100;
const TIMEOUT_SECONDS = 300; // 5 minutes

const METERS_PER_MILE = 1609.34;

function nowIso() {
  return new Date().toISOString();
}

Deno.serve(async (_req) => {
  const supabase = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
    auth: { persistSession: false },
  });

  // 1) Fetch eligible storm-surge jobs that are not assigned and not terminal
  // NOTE: adjust status field name if you use one.
  const { data: jobs, error: jobsErr } = await supabase
    .from("repair_requests")
    .select("id, title, location, is_storm_surge, contractor_id, current_search_radius, last_blast_at, blast_count, max_radius_reached")
    .eq("is_storm_surge", true)
    .is("contractor_id", null)
    .eq("max_radius_reached", false);

  if (jobsErr) {
    return new Response(JSON.stringify({ ok: false, error: jobsErr.message }), { status: 500 });
  }

  let processed = 0;
  let blasted = 0;

  for (const job of jobs ?? []) {
    processed++;

    // If location is missing, can't dispatch
    if (!job.location) continue;

    const lastBlastAt = job.last_blast_at ? new Date(job.last_blast_at) : null;
    const secondsSinceLast = lastBlastAt
      ? Math.floor((Date.now() - lastBlastAt.getTime()) / 1000)
      : null;

    // Determine whether to blast now
    const shouldBlast =
      lastBlastAt === null || (secondsSinceLast !== null && secondsSinceLast >= TIMEOUT_SECONDS);

    if (!shouldBlast) continue;

    // Compute next radius
    const currentRadius = Number(job.current_search_radius ?? START_RADIUS_MILES);
    const nextRadius = Math.min(
      Math.max(currentRadius, START_RADIUS_MILES) + (lastBlastAt ? STEP_RADIUS_MILES : 0),
      MAX_RADIUS_MILES,
    );

    // If already at max and we've already blasted at max, mark terminal
    // (Simple rule: once we reach max, blast one last time at max, then mark max_radius_reached on next tick)
    // You can tweak this to your preference.
    const reachedMax = nextRadius >= MAX_RADIUS_MILES;

    // 2) Find contractors in range, storm_surge_opt_in true, NOT already notified for this job
    //
    // We’ll do it with an RPC to keep it fast + correct spatially.
    // Create the RPC below in section 4.
    const { data: newRecipients, error: rpcErr } = await supabase.rpc("storm_surge_find_contractors_to_notify", {
      p_job_id: job.id,
      p_radius_miles: nextRadius,
    });

    if (rpcErr) {
      // Don’t fail the whole run — just skip this job
      continue;
    }

    // 3) Insert notifications (deduped by unique index)
    if (Array.isArray(newRecipients) && newRecipients.length > 0) {
      const wave = Number(job.blast_count ?? 0) + 1;

      const inserts = newRecipients.map((r: any) => ({
        user_id: r.contractor_id,
        job_id: job.id,
        type: "job_request",
        title: "Storm Surge job near you",
        body: job.title ?? "A new urgent repair request is available.",
        data: {
          job_id: job.id,
          storm_surge: true,
          wave,
          radius_miles: nextRadius,
        },
      }));

      const { error: insErr } = await supabase
        .from("notifications")
        .insert(inserts);

      // If insert fails, skip updating job to avoid advancing state without notifying
      if (insErr) continue;
    }

    // 4) Update job dispatch state
    const nextBlastCount = Number(job.blast_count ?? 0) + 1;

    // Mark terminal if we’re blasting at max AND there are no additional recipients left AND we’ve hit max.
    // (You can make this stricter/looser.)
    const terminalNow = reachedMax && (Array.isArray(newRecipients) ? newRecipients.length === 0 : true);

    const { error: updErr } = await supabase
      .from("repair_requests")
      .update({
        current_search_radius: nextRadius,
        last_blast_at: nowIso(),
        blast_count: nextBlastCount,
        max_radius_reached: terminalNow ? true : false,
      })
      .eq("id", job.id);

    if (!updErr) blasted++;
  }

  return new Response(JSON.stringify({ ok: true, processed, blasted }), {
    headers: { "content-type": "application/json" },
  });
});
