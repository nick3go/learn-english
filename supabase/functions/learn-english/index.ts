// Retired in favor of the public, narrowly scoped Postgres RPCs.
Deno.serve((_req: Request) => new Response(
  JSON.stringify({ error: "This endpoint has been retired. Use the public database RPC API." }),
  { status: 410, headers: { "Content-Type": "application/json; charset=utf-8" } },
));