const allowedOrigins = new Set(["https://ryadom-podolsk.github.io"]);
const corsHeaders = (origin: string | null) => ({
  "Access-Control-Allow-Origin": origin && allowedOrigins.has(origin) ? origin : "https://ryadom-podolsk.github.io",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const headers = corsHeaders(origin);
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST") return Response.json({ error: "Method not allowed" }, { status: 405, headers });
  if (origin && !allowedOrigins.has(origin)) return Response.json({ error: "Origin not allowed" }, { status: 403, headers });
  try {
    const body = await req.json();
    const action = body?.action;
    const text = typeof body?.text === "string" ? body.text.trim() : "";
    const uri = typeof body?.uri === "string" ? body.uri.trim() : "";
    if (action === "suggest" && (!text || text.length > 300)) return Response.json({ error: "Введите адрес (до 300 символов)." }, { status: 400, headers });
    if (action === "geocode" && ((!uri && !text) || text.length > 300 || uri.length > 2000)) return Response.json({ error: "Не удалось определить выбранный адрес." }, { status: 400, headers });
    const url = new URL(action === "suggest" ? "https://suggest-maps.yandex.ru/v1/suggest" : "https://geocode-maps.yandex.ru/v1/");
    if (action === "suggest") {
      const key = Deno.env.get("YANDEX_SUGGEST_API_KEY");
      if (!key) throw new Error("YANDEX_SUGGEST_API_KEY is not configured");
      url.searchParams.set("apikey", key);
      url.searchParams.set("text", text);
      url.searchParams.set("lang", "ru");
      url.searchParams.set("results", "10");
      url.searchParams.set("types", "geo");
      url.searchParams.set("print_address", "1");
      url.searchParams.set("attrs", "uri");
    } else if (action === "geocode") {
      const key = Deno.env.get("YANDEX_GEOCODER_API_KEY");
      if (!key) throw new Error("YANDEX_GEOCODER_API_KEY is not configured");
      url.searchParams.set("apikey", key);
      if (uri) url.searchParams.set("uri", uri); else url.searchParams.set("geocode", text);
      url.searchParams.set("lang", "ru_RU");
      url.searchParams.set("format", "json");
      url.searchParams.set("results", "1");
    } else return Response.json({ error: "Unknown action." }, { status: 400, headers });
    const upstream = await fetch(url.toString(), { headers: { "Accept": "application/json" } });
    const data = await upstream.json();
    return Response.json(data, { status: upstream.ok ? 200 : upstream.status, headers });
  } catch (error) {
    console.error("yandex-address error:", error);
    return Response.json({ error: "Address service request failed." }, { status: 500, headers });
  }
});