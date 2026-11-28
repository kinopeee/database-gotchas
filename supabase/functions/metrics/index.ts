import postgres from "npm:postgres@3.4.5";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};

const demoTables = ["customers", "products", "orders", "order_items"];

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function randomInt(max: number) {
  return 1 + Math.floor(Math.random() * max);
}

function errorKind(error: unknown) {
  const err = error as { code?: string; message?: string };
  if (err?.code === "57014" || err?.message?.toLowerCase().includes("statement timeout")) {
    return "timeout";
  }
  return "query failed";
}

let sqlClient: ReturnType<typeof postgres> | undefined;

function getSql(dbUrl: string) {
  if (!sqlClient) {
    sqlClient = postgres(dbUrl, {
      max: 4,
      prepare: false,
      idle_timeout: 20,
      connect_timeout: 10,
      connection: {
        application_name: "devin-dba-lesson1-metrics",
      },
    });
  }
  return sqlClient;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "GET") {
    return jsonResponse({ error: "method not allowed" }, 405);
  }

  const dbUrl = Deno.env.get("SUPABASE_DB_URL");
  if (!dbUrl) {
    return jsonResponse({ error: "SUPABASE_DB_URL is not configured" }, 500);
  }

  const sql = getSql(dbUrl);

  async function measure(name: string, run: (db: postgres.ReservedSql) => Promise<unknown>) {
    const connection = await sql.reserve();
    try {
      await connection`set statement_timeout = 3000`;
      const started = performance.now();
      try {
        const rows = Array.from(await run(connection) as Iterable<unknown>);
        return {
          name,
          ms: Math.round((performance.now() - started) * 100) / 100,
          rowCount: rows.length,
          rows,
          error: null,
        };
      } catch (error) {
        return {
          name,
          ms: Math.round((performance.now() - started) * 100) / 100,
          rowCount: 0,
          rows: [],
          error: errorKind(error),
        };
      }
    } finally {
      connection.release();
    }
  }

  try {
    const customerId = randomInt(100000);
    const orderId = randomInt(1000000);

    const workload = await Promise.all([
      measure("order_history", (db) => db`
        select id, status, total, created_at
        from orders
        where customer_id = ${customerId}
        order by created_at desc
        limit 20
      `),
      measure("order_items", (db) => db`
        select oi.product_id, p.name, oi.quantity, oi.unit_price
        from order_items oi
        join products p on p.id = oi.product_id
        where oi.order_id = ${orderId}
      `),
      measure("email_lookup", (db) => db`
        select id, name
        from customers
        where lower(email) = lower(${`User${customerId}@example.com`})
      `),
      measure("pending_orders", (db) => db`
        select id, customer_id, total, created_at
        from orders
        where status = 'pending'
          and created_at > now() - interval '30 days'
        order by created_at desc
        limit 50
      `),
    ]);

    const [indexes, statements] = await Promise.all([
      sql`
        select p.tablename, p.indexname, p.indexdef
        from pg_indexes p
        join pg_class index_class on index_class.relname = p.indexname
        join pg_namespace index_schema
          on index_schema.oid = index_class.relnamespace
         and index_schema.nspname = p.schemaname
        join pg_index pi on pi.indexrelid = index_class.oid
        where p.schemaname = 'public'
          and p.tablename = any(${demoTables})
          and pi.indisvalid
        order by p.tablename, p.indexname
      `,
      sql`
        select queryid,
               left(query, 220) as query,
               calls,
               round(total_exec_time::numeric, 2) as total_exec_time,
               round(mean_exec_time::numeric, 2) as mean_exec_time
        from pg_stat_statements
        where dbid = (select oid from pg_database where datname = current_database())
          and query ~* '\\m(customers|products|orders|order_items)\\M'
          and query !~* '\\m(pg_catalog|information_schema|pg_stat_statements|pg_indexes)\\M'
          and query !~* 'supabase'
          and query !~* '^create[[:space:]]+index'
          and query !~* '^insert[[:space:]]+into'
        order by total_exec_time desc
        limit 5
      `.catch(() => []),
    ]);

    return jsonResponse({
      generatedAt: new Date().toISOString(),
      parameters: { customerId, orderId },
      queries: workload,
      indexes: Array.from(indexes).filter(Boolean),
      statements: Array.from(statements).filter(Boolean),
    });
  } catch (error) {
    console.error(error);
    return jsonResponse({ error: "metrics unavailable" }, 500);
  }
});
