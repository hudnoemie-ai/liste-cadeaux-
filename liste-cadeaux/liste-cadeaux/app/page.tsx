"use client";

import { useEffect, useMemo, useState } from "react";

/* ---------- Types ---------- */
type Item = {
  id: string;
  url: string;
  title: string;
  image: string | null;
  price: number | null;
  site: string;
  favorite: boolean;
  reservedBy: string | null;
  createdAt: number;
};
type Wishlist = { id: string; name: string; items: Item[] };
type Draft = { url: string; title: string; image: string | null; price: string; site: string };

const STORAGE_KEY = "liste-cadeaux:v1";
const uid = () => Math.random().toString(36).slice(2, 10);

/* ---------- Tranches de prix ---------- */
const TIERS = [
  { key: "t1", label: "Moins de 20 €", max: 20 },
  { key: "t2", label: "20 – 50 €", max: 50 },
  { key: "t3", label: "50 – 100 €", max: 100 },
  { key: "t4", label: "100 – 200 €", max: 200 },
  { key: "t5", label: "Plus de 200 €", max: Infinity },
];

const fmt = (n: number) =>
  new Intl.NumberFormat("fr-FR", { style: "currency", currency: "EUR", maximumFractionDigits: 2 }).format(n);

function groupByTier(items: Item[], favFirst: boolean) {
  const sorter = (a: Item, b: Item) => {
    if (favFirst && a.favorite !== b.favorite) return a.favorite ? -1 : 1;
    return (a.price ?? 0) - (b.price ?? 0);
  };
  const groups = TIERS.map((t, i) => {
    const min = i === 0 ? 0 : TIERS[i - 1].max;
    return {
      ...t,
      items: items.filter((it) => it.price !== null && it.price >= min && it.price < t.max).sort(sorter),
    };
  });
  const noPrice = items.filter((it) => it.price === null).sort(sorter);
  return { groups: groups.filter((g) => g.items.length), noPrice };
}

/* ---------- App ---------- */
export default function Page() {
  const [lists, setLists] = useState<Wishlist[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [openId, setOpenId] = useState<string | null>(null);
  const [guest, setGuest] = useState(false);
  const [toast, setToast] = useState<string | null>(null);

  useEffect(() => {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) setLists(JSON.parse(raw));
    } catch {
      /* ignore */
    }
    setLoaded(true);
  }, []);

  useEffect(() => {
    if (!loaded) return;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(lists));
    } catch {
      /* ignore */
    }
  }, [lists, loaded]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 2200);
    return () => clearTimeout(t);
  }, [toast]);

  const open = lists.find((l) => l.id === openId) || null;

  const updateList = (id: string, fn: (l: Wishlist) => Wishlist) =>
    setLists((ls) => ls.map((l) => (l.id === id ? fn(l) : l)));

  const createList = () => {
    const name = window.prompt("Nom de la liste (ex. Anniversaire, Noël, Mariage)");
    if (!name?.trim()) return;
    const l: Wishlist = { id: uid(), name: name.trim(), items: [] };
    setLists((ls) => [...ls, l]);
    setOpenId(l.id);
  };

  const deleteList = (id: string) => {
    if (!window.confirm("Supprimer cette liste et tous ses cadeaux ?")) return;
    setLists((ls) => ls.filter((l) => l.id !== id));
    setOpenId(null);
  };

  const share = async (l: Wishlist) => {
    const link = `${window.location.origin}/?liste=${l.id}`;
    try {
      if (navigator.share) {
        await navigator.share({ title: l.name, text: `Ma liste de cadeaux : ${l.name}`, url: link });
        return;
      }
      await navigator.clipboard.writeText(link);
      setToast("Lien copié ✓");
    } catch {
      setToast("Partage annulé");
    }
  };

  return (
    <div className="app">
      <div className="top">
        <div className="brand">
          <span className="brand-dot" /> Nos listes de cadeaux
        </div>
        {open && (
          <div className="mode" role="group" aria-label="Mode d'affichage">
            <button className={!guest ? "on" : ""} onClick={() => setGuest(false)}>
              Ma vue
            </button>
            <button className={guest ? "on" : ""} onClick={() => setGuest(true)}>
              Vue invité
            </button>
          </div>
        )}
      </div>

      {!open ? (
        <Home lists={lists} onOpen={setOpenId} onCreate={createList} loaded={loaded} />
      ) : (
        <ListView
          key={open.id}
          list={open}
          guest={guest}
          onBack={() => setOpenId(null)}
          onShare={() => share(open)}
          onDelete={() => deleteList(open.id)}
          onChange={(fn) => updateList(open.id, fn)}
          notify={setToast}
        />
      )}

      {toast && <div className="toast">{toast}</div>}
    </div>
  );
}

/* ---------- Accueil ---------- */
function Home({
  lists,
  onOpen,
  onCreate,
  loaded,
}: {
  lists: Wishlist[];
  onOpen: (id: string) => void;
  onCreate: () => void;
  loaded: boolean;
}) {
  if (!loaded) return null;
  return (
    <>
      {lists.length === 0 && (
        <div className="empty" style={{ marginBottom: 16 }}>
          Aucune liste pour l&apos;instant. Crée la première, puis colle des liens de produits.
        </div>
      )}
      <div className="grid">
        {lists.map((l) => (
          <button key={l.id} className="list-card" onClick={() => onOpen(l.id)}>
            <h3>{l.name}</h3>
            <p>
              {l.items.length} cadeau{l.items.length > 1 ? "x" : ""}
            </p>
          </button>
        ))}
        <button className="list-card new-card" onClick={onCreate}>
          + Nouvelle liste
        </button>
      </div>
    </>
  );
}

/* ---------- Vue liste ---------- */
function ListView({
  list,
  guest,
  onBack,
  onShare,
  onDelete,
  onChange,
  notify,
}: {
  list: Wishlist;
  guest: boolean;
  onBack: () => void;
  onShare: () => void;
  onDelete: () => void;
  onChange: (fn: (l: Wishlist) => Wishlist) => void;
  notify: (m: string) => void;
}) {
  const [url, setUrl] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [draft, setDraft] = useState<Draft | null>(null);
  const [onlyFav, setOnlyFav] = useState(false);
  const [reserving, setReserving] = useState<Item | null>(null);
  const [name, setName] = useState("");

  const fetchPreview = async () => {
    const value = url.trim();
    if (!value) return;
    setLoading(true);
    setError(null);
    try {
      const res = await fetch(`/api/preview?url=${encodeURIComponent(value)}`);
      const data = await res.json();
      if (!res.ok) {
        setError(data.error || "Lien impossible à lire");
        return;
      }
      setDraft({
        url: /^https?:\/\//i.test(value) ? value : `https://${value}`,
        title: data.title || "",
        image: data.image,
        price: data.price != null ? String(data.price).replace(".", ",") : "",
        site: data.site,
      });
      if (data.partial || (!data.title && !data.image)) {
        setError("Ce site bloque la lecture automatique : complète le titre et le prix à la main.");
      }
      setUrl("");
    } catch {
      setError("Impossible de lire ce lien. Vérifie ta connexion.");
    } finally {
      setLoading(false);
    }
  };

  const saveDraft = () => {
    if (!draft) return;
    const p = parseFloat(draft.price.replace(/\s/g, "").replace(",", "."));
    const item: Item = {
      id: uid(),
      url: draft.url,
      title: draft.title.trim() || draft.site,
      image: draft.image,
      price: Number.isFinite(p) && p > 0 ? p : null,
      site: draft.site,
      favorite: false,
      reservedBy: null,
      createdAt: Date.now(),
    };
    onChange((l) => ({ ...l, items: [...l.items, item] }));
    setDraft(null);
    setError(null);
    notify("Cadeau ajouté ✓");
  };

  const patchItem = (id: string, patch: Partial<Item>) =>
    onChange((l) => ({ ...l, items: l.items.map((it) => (it.id === id ? { ...it, ...patch } : it)) }));

  const removeItem = (id: string) => {
    if (!window.confirm("Retirer ce cadeau de la liste ?")) return;
    onChange((l) => ({ ...l, items: l.items.filter((it) => it.id !== id) }));
  };

  const rename = () => {
    const n = window.prompt("Nouveau nom de la liste", list.name);
    if (n?.trim()) onChange((l) => ({ ...l, name: n.trim() }));
  };

  const visible = useMemo(
    () => (onlyFav ? list.items.filter((i) => i.favorite) : list.items),
    [list.items, onlyFav]
  );
  const { groups, noPrice } = useMemo(() => groupByTier(visible, true), [visible]);

  const confirmReserve = () => {
    if (!reserving || !name.trim()) return;
    patchItem(reserving.id, { reservedBy: name.trim() });
    setReserving(null);
    setName("");
    notify("Réservé, merci ! 🎁");
  };

  return (
    <>
      <div className="list-head">
        <div>
          <button className="back" onClick={onBack}>
            ← Mes listes
          </button>
          <h1 className="list-title">{list.name}</h1>
          <div className="muted">
            {list.items.length} cadeau{list.items.length > 1 ? "x" : ""}
            {guest ? " · vue de tes proches" : ""}
          </div>
        </div>
        {!guest && (
          <div className="actions">
            <button className="btn primary" onClick={onShare}>
              Partager
            </button>
            <button className="btn" onClick={rename}>
              Renommer
            </button>
            <button className="btn danger" onClick={onDelete}>
              Supprimer
            </button>
          </div>
        )}
      </div>

      {!guest && (
        <>
          <div className="add">
            <input
              placeholder="Colle ici le lien d'un produit…"
              value={url}
              onChange={(e) => setUrl(e.target.value)}
              onKeyDown={(e) => e.key === "Enter" && fetchPreview()}
              inputMode="url"
              aria-label="Lien du produit"
            />
            <button className="btn primary" onClick={fetchPreview} disabled={loading || !url.trim()}>
              {loading ? "Lecture…" : "Ajouter"}
            </button>
          </div>
          <p className="hint">L&apos;image, le titre et le prix sont récupérés automatiquement quand le site le permet.</p>
        </>
      )}

      {error && <p className="error">{error}</p>}

      {draft && !guest && (
        <div className="draft">
          <div className="pic">
            <Img src={draft.image} alt={draft.title} />
          </div>
          <div>
            <div className="field">
              <label>Titre</label>
              <input value={draft.title} onChange={(e) => setDraft({ ...draft, title: e.target.value })} />
            </div>
            <div className="row">
              <div className="field" style={{ width: 130 }}>
                <label>Prix (€)</label>
                <input
                  inputMode="decimal"
                  placeholder="ex. 29,90"
                  value={draft.price}
                  onChange={(e) => setDraft({ ...draft, price: e.target.value })}
                />
              </div>
              <button className="btn primary" onClick={saveDraft} style={{ marginBottom: 10 }}>
                Ajouter à la liste
              </button>
              <button className="btn ghost" onClick={() => setDraft(null)} style={{ marginBottom: 10 }}>
                Annuler
              </button>
            </div>
          </div>
        </div>
      )}

      {list.items.length > 0 && (
        <div className="filters">
          <button className={`chip ${!onlyFav ? "on" : ""}`} onClick={() => setOnlyFav(false)}>
            Tout
          </button>
          <button className={`chip ${onlyFav ? "on" : ""}`} onClick={() => setOnlyFav(true)}>
            ★ Priorités
          </button>
        </div>
      )}

      {list.items.length === 0 && (
        <div className="empty" style={{ marginTop: 18 }}>
          {guest ? "Cette liste est vide pour l'instant." : "Colle un premier lien ci-dessus pour commencer."}
        </div>
      )}

      {[...groups, ...(noPrice.length ? [{ key: "np", label: "Prix à préciser", max: 0, items: noPrice }] : [])].map(
        (g) => (
          <section className="tier" key={g.key}>
            <div className="tier-head">
              <h2>{g.label}</h2>
              <span>{g.items.length}</span>
              <div className="tier-line" />
            </div>
            <div className="items">
              {g.items.map((it) => (
                <ItemCard
                  key={it.id}
                  item={it}
                  guest={guest}
                  onFav={() => patchItem(it.id, { favorite: !it.favorite })}
                  onRemove={() => removeItem(it.id)}
                  onReserve={() => setReserving(it)}
                  onRelease={() => patchItem(it.id, { reservedBy: null })}
                />
              ))}
            </div>
          </section>
        )
      )}

      {reserving && (
        <div className="overlay" onClick={() => setReserving(null)}>
          <div className="modal" onClick={(e) => e.stopPropagation()}>
            <h3>Je l&apos;offre 🎁</h3>
            <p className="muted" style={{ marginTop: 0 }}>
              Les autres verront que « {reserving.title} » est pris. La personne concernée ne saura pas que c&apos;est toi.
            </p>
            <div className="field">
              <label>Ton prénom</label>
              <input autoFocus value={name} onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === "Enter" && confirmReserve()} />
            </div>
            <div className="row">
              <button className="btn ghost" onClick={() => setReserving(null)}>
                Annuler
              </button>
              <button className="btn primary" onClick={confirmReserve} disabled={!name.trim()}>
                Réserver
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}

/* ---------- Carte cadeau ---------- */
function ItemCard({
  item,
  guest,
  onFav,
  onRemove,
  onReserve,
  onRelease,
}: {
  item: Item;
  guest: boolean;
  onFav: () => void;
  onRemove: () => void;
  onReserve: () => void;
  onRelease: () => void;
}) {
  const reserved = !!item.reservedBy;
  return (
    <article className={`item ${guest && reserved ? "reserved" : ""}`}>
      {!guest && (
        <button
          className={`star ${item.favorite ? "on" : ""}`}
          onClick={onFav}
          aria-label={item.favorite ? "Retirer des priorités" : "Marquer comme priorité"}
        >
          {item.favorite ? "★" : "☆"}
        </button>
      )}
      {guest && item.favorite && <span className="star on" style={{ display: "flex", alignItems: "center", justifyContent: "center", cursor: "default" }}>★</span>}
      <a href={item.url} target="_blank" rel="noopener noreferrer" className="pic" style={{ borderRadius: 0 }}>
        <Img src={item.image} alt={item.title} />
      </a>
      <div className="body">
        <div className="name">{item.title}</div>
        <div className="price">{item.price !== null ? fmt(item.price) : "Prix à préciser"}</div>
        <a className="site" href={item.url} target="_blank" rel="noopener noreferrer">
          {item.site} ↗
        </a>
        <div className="foot">
          {guest ? (
            reserved ? (
              <>
                <span className="badge res">Déjà réservé</span>
                <button className="btn small ghost" onClick={onRelease}>
                  Annuler
                </button>
              </>
            ) : (
              <button className="btn small primary" onClick={onReserve}>
                Je l&apos;offre
              </button>
            )
          ) : (
            <button className="btn small danger" onClick={onRemove}>
              Retirer
            </button>
          )}
        </div>
      </div>
    </article>
  );
}

/* ---------- Image avec repli ---------- */
function Img({ src, alt }: { src: string | null; alt: string }) {
  const [broken, setBroken] = useState(false);
  if (!src || broken) {
    return (
      <svg width="42" height="42" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
        <rect x="3" y="9" width="18" height="12" rx="2" />
        <path d="M3 9h18V6H3z" />
        <path d="M12 6v15" />
        <path d="M12 6c-2-3-6-2.5-5 0M12 6c2-3 6-2.5 5 0" />
      </svg>
    );
  }
  // eslint-disable-next-line @next/next/no-img-element
  return <img src={src} alt={alt} referrerPolicy="no-referrer" loading="lazy" onError={() => setBroken(true)} />;
}
