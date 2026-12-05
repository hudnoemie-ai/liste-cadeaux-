import { NextRequest, NextResponse } from "next/server";

export const runtime = "nodejs";

type Preview = { title: string | null; image: string | null; price: number | null; site: string };

function isPrivateHost(host: string) {
  const h = host.toLowerCase();
  if (h === "localhost" || h.endsWith(".local") || h.endsWith(".internal")) return true;
  if (/^(127\.|10\.|192\.168\.|169\.254\.|0\.)/.test(h)) return true;
  if (/^172\.(1[6-9]|2\d|3[01])\./.test(h)) return true;
  if (h === "::1" || h.startsWith("[")) return true;
  return false;
}

function decode(s: string) {
  return s
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&#x27;/g, "'")
    .trim();
}

function meta(html: string, keys: string[]): string | null {
  for (const key of keys) {
    const re1 = new RegExp(
      `<meta[^>]+(?:property|name|itemprop)=["']${key}["'][^>]*content=["']([^"']*)["']`,
      "i"
    );
    const re2 = new RegExp(
      `<meta[^>]+content=["']([^"']*)["'][^>]*(?:property|name|itemprop)=["']${key}["']`,
      "i"
    );
    const m = html.match(re1) || html.match(re2);
    if (m && m[1]) return decode(m[1]);
  }
  return null;
}

function parsePrice(raw: unknown): number | null {
  if (raw === null || raw === undefined) return null;
  const s = String(raw).replace(/\s/g, "").replace(",", ".");
  const n = parseFloat(s.replace(/[^0-9.]/g, ""));
  return Number.isFinite(n) && n > 0 ? Math.round(n * 100) / 100 : null;
}

function jsonLdProduct(html: string): { name?: string; image?: string; price?: number | null } {
  const out: { name?: string; image?: string; price?: number | null } = {};
  const blocks = html.match(/<script[^>]+application\/ld\+json[^>]*>([\s\S]*?)<\/script>/gi) || [];
  const visit = (node: unknown) => {
    if (!node || typeof node !== "object") return;
    if (Array.isArray(node)) return node.forEach(visit);
    const o = node as Record<string, unknown>;
    const type = o["@type"];
    const isProduct = type === "Product" || (Array.isArray(type) && type.includes("Product"));
    if (isProduct) {
      if (typeof o.name === "string" && !out.name) out.name = o.name;
      const img = o.image;
      if (!out.image) {
        if (typeof img === "string") out.image = img;
        else if (Array.isArray(img) && typeof img[0] === "string") out.image = img[0];
        else if (img && typeof img === "object" && typeof (img as { url?: string }).url === "string")
          out.image = (img as { url: string }).url;
      }
      const offers = o.offers;
      const list = Array.isArray(offers) ? offers : offers ? [offers] : [];
      for (const of of list) {
        const oo = of as Record<string, unknown>;
        const p = parsePrice(oo.price ?? oo.lowPrice);
        if (p && out.price == null) out.price = p;
        if (oo.priceSpecification) visit(oo.priceSpecification);
      }
    }
    for (const v of Object.values(o)) if (v && typeof v === "object") visit(v);
  };
  for (const b of blocks) {
    const inner = b.replace(/^<script[^>]*>/i, "").replace(/<\/script>$/i, "");
    try {
      visit(JSON.parse(inner));
    } catch {
      /* ignore malformed JSON-LD */
    }
  }
  return out;
}

export async function GET(req: NextRequest) {
  const raw = req.nextUrl.searchParams.get("url") || "";
  let url: URL;
  try {
    url = new URL(/^https?:\/\//i.test(raw) ? raw : `https://${raw}`);
  } catch {
    return NextResponse.json({ error: "Lien invalide" }, { status: 400 });
  }
  if (!["http:", "https:"].includes(url.protocol) || isPrivateHost(url.hostname)) {
    return NextResponse.json({ error: "Lien non autorisé" }, { status: 400 });
  }

  const site = url.hostname.replace(/^www\./, "");
  try {
    const res = await fetch(url.toString(), {
      headers: {
        "user-agent":
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36",
        accept: "text/html,application/xhtml+xml",
        "accept-language": "fr-FR,fr;q=0.9,en;q=0.5",
      },
      redirect: "follow",
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) {
      return NextResponse.json({ title: null, image: null, price: null, site, partial: true } satisfies Preview & { partial: boolean });
    }
    const html = (await res.text()).slice(0, 1_500_000);
    const ld = jsonLdProduct(html);

    const title =
      meta(html, ["og:title", "twitter:title"]) ||
      ld.name ||
      decode((html.match(/<title[^>]*>([\s\S]*?)<\/title>/i)?.[1] || "").replace(/\s+/g, " ")) ||
      null;

    let image = meta(html, ["og:image", "og:image:secure_url", "twitter:image", "image"]) || ld.image || null;
    if (image) {
      try {
        image = new URL(image, url).toString();
      } catch {
        image = null;
      }
    }

    const price =
      parsePrice(
        meta(html, ["product:price:amount", "og:price:amount", "price", "twitter:data1"])
      ) ?? ld.price ?? null;

    return NextResponse.json({ title, image, price, site } satisfies Preview);
  } catch {
    return NextResponse.json({ title: null, image: null, price: null, site, partial: true });
  }
}
