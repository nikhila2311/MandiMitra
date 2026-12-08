// Push / inbox texts in the user's profile language (te | en). Keep in step with the
// app's inbox texts (app/lib/l10n: notif*). Forecasts always say "may" and "estimate".

export type Lang = "te" | "en";

// deno-lint-ignore no-explicit-any
export type Data = Record<string, any>;

const CROPS: Record<string, Record<Lang, string>> = {
  red_chilli: { en: "Red chilli", te: "ఎండు మిర్చి" },
  cotton: { en: "Cotton", te: "పత్తి" },
  paddy: { en: "Paddy", te: "వరి (ధాన్యం)" },
  groundnut: { en: "Groundnut", te: "వేరుశనగ" },
  tomato: { en: "Tomato", te: "టమాటా" },
  onion: { en: "Onion", te: "ఉల్లిపాయ" },
};

const TE_MONTHS = ["జన", "ఫిబ్ర", "మార్చి", "ఏప్రి", "మే", "జూన్", "జులై", "ఆగ", "సెప్టెం", "అక్టో", "నవం", "డిసెం"];
const EN_MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

export function cropName(crop: unknown, lang: Lang): string {
  const c = CROPS[String(crop)];
  return c ? c[lang] : String(crop ?? "");
}

/** Indian grouping, no decimals: 125000 -> "1,25,000". */
export function inr(n: unknown): string {
  const v = Math.round(Number(n));
  if (!Number.isFinite(v)) return "₹–";
  const neg = v < 0;
  const s = String(Math.abs(v));
  const last3 = s.slice(-3);
  const rest = s.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ",");
  return `${neg ? "-" : ""}₹${rest ? rest + "," : ""}${last3}`;
}

/** "2026-12-09" -> "9 Dec" / "9 డిసెం". Unparseable -> as given. */
export function shortDate(iso: unknown, lang: Lang): string {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(iso ?? ""));
  if (!m) return String(iso ?? "");
  const months = lang === "te" ? TE_MONTHS : EN_MONTHS;
  return `${Number(m[3])} ${months[Number(m[2]) - 1]}`;
}

function qty(q: unknown): string {
  const v = Number(q);
  return Number.isFinite(v) ? (Number.isInteger(v) ? String(v) : v.toFixed(1)) : "";
}

function pct(p: unknown): string {
  const v = Math.abs(Number(p));
  return Number.isFinite(v) ? v.toFixed(1) : "";
}

function withVariety(d: Data, lang: Lang): string {
  const c = cropName(d.crop, lang);
  return d.variety ? `${c} (${d.variety})` : c;
}

/** 135 -> "2 h 15 min" / "2 గం 15 ని"; 45 -> "45 min"; 120 -> "2 h". */
export function waitText(min: unknown, lang: Lang): string {
  const v = Math.max(0, Math.round(Number(min)));
  if (!Number.isFinite(v)) return "";
  const h = Math.floor(v / 60), m = v % 60;
  const [hu, mu] = lang === "te" ? ["గం", "ని"] : ["h", "min"];
  if (h === 0) return `${m} ${mu}`;
  return m === 0 ? `${h} ${hu}` : `${h} ${hu} ${m} ${mu}`;
}

export interface Text {
  title: string;
  body: string;
}

function priceAlert(d: Data, lang: Lang): Text {
  const crop = withVariety(d, lang);
  const mandi = d.mandi_name ?? "";
  const more = Number(d.matches) > 1
    ? (lang === "te" ? ` (+${Number(d.matches) - 1} మండీలు)` : ` (+${Number(d.matches) - 1} more mandis)`)
    : "";
  if (d.rule_type === "price_change_pct") {
    const up = Number(d.change_pct) >= 0;
    return lang === "te"
      ? {
        title: `${cropName(d.crop, lang)} ధర మార్పు`,
        body: `${mandi}: ${crop} ${inr(d.price)}/క్వింటా, గత ధర ${inr(d.prev_price)} కంటే ${pct(d.change_pct)}% ${
          up ? "పెరిగింది" : "తగ్గింది"
        }.${more}`,
      }
      : {
        title: `${cropName(d.crop, lang)} price change`,
        body: `${mandi}: ${crop} ${inr(d.price)}/q, ${up ? "up" : "down"} ${pct(d.change_pct)}% from ${
          inr(d.prev_price)
        }.${more}`,
      };
  }
  const above = d.rule_type === "price_above";
  return lang === "te"
    ? {
      title: `${cropName(d.crop, lang)} ధర హెచ్చరిక`,
      body: `${mandi}: ${crop} ${inr(d.price)}/క్వింటా — మీ ${inr(d.threshold)} ${
        above ? "కంటే ఎక్కువ" : "కంటే తక్కువ"
      }.${more}`,
    }
    : {
      title: `${cropName(d.crop, lang)} price alert`,
      body: `${mandi}: ${crop} ${inr(d.price)}/q — ${above ? "at or above" : "at or below"} your ${
        inr(d.threshold)
      }.${more}`,
    };
}

function digestLine(it: Data, lang: Lang): string {
  const crop = withVariety(it, lang);
  const b = it.best ?? {}, n = it.nearest ?? {};
  const km = (x: Data) => `${Math.round(Number(x.km))} ${lang === "te" ? "కి.మీ" : "km"}`;
  if (!n.mandi_id || b.mandi_id === n.mandi_id) {
    return lang === "te"
      ? `${crop}: దగ్గరి మండీ ${b.name} లోనే మంచి ధర ${inr(b.price)} (${km(b)})`
      : `${crop}: nearest mandi ${b.name} is best, ${inr(b.price)} (${km(b)})`;
  }
  return lang === "te"
    ? `${crop}: ${b.name} ${inr(b.price)} (${km(b)}); దగ్గరిది ${n.name} ${inr(n.price)} (${km(n)})`
    : `${crop}: ${b.name} ${inr(b.price)} (${km(b)}); nearest ${n.name} ${inr(n.price)} (${km(n)})`;
}

export function compose(type: string, d: Data, lang: Lang): Text {
  const date = shortDate(d.travel_date ?? d.due_date, lang);
  switch (type) {
    case "price_alert":
      return priceAlert(d, lang);
    case "price_summary":
      return lang === "te"
        ? { title: "మరిన్ని ధర హెచ్చరికలు", body: `ఈరోజు మరో ${d.count} హెచ్చరికలు సరిపోయాయి. యాప్‌లో చూడండి.` }
        : { title: "More price alerts", body: `${d.count} more alerts matched today. Open the app to see them.` };
    case "digest": {
      const items: Data[] = Array.isArray(d.items) ? d.items : [];
      const lines = items.map((it) => digestLine(it, lang)).join("\n");
      return lang === "te"
        ? { title: "ఈరోజు మంచి మండీలు (100 కి.మీ లోపు)", body: `${lines}\nరవాణా ఖర్చు అంచనాతో.` }
        : { title: "Best mandis today (within 100 km)", body: `${lines}\nAfter a rough transport cost estimate.` };
    }
    case "forecast": {
      const crop = withVariety(d, lang);
      return lang === "te"
        ? {
          title: "వేచి ఉంటే లాభం ఉండొచ్చు (అంచనా)",
          body: `${d.mandi_name}లో ${crop}: ${d.horizon_days} రోజుల్లో ధర ${inr(d.low)}–${inr(d.high)} ఉండొచ్చు (అంచనా; ఈరోజు ${
            inr(d.last_price)
          }). ఇది హామీ కాదు.`,
        }
        : {
          title: "Waiting may help (estimate)",
          body: `${crop} at ${d.mandi_name}: price may be ${inr(d.low)}–${
            inr(d.high)
          } in ${d.horizon_days} days (estimate; today ${inr(d.last_price)}). Not a guarantee.`,
        };
    }
    case "payment_due": {
      const who = d.trader_name ? String(d.trader_name) : "";
      return lang === "te"
        ? {
          title: "రేపు చెల్లింపు గడువు",
          body: `${who ? who + " నుండి " : ""}${cropName(d.crop, lang)}కి ${inr(d.amount_due)} రావాలి (గడువు ${date}).`,
        }
        : {
          title: "Payment due tomorrow",
          body: `${who ? who + " owes you" : "You are owed"} ${inr(d.amount_due)} for ${
            cropName(d.crop, lang).toLowerCase()
          } (due ${date}).`,
        };
    }
    case "payment_overdue": {
      const who = d.trader_name ? `${d.trader_name}: ` : "";
      return lang === "te"
        ? {
          title: "చెల్లింపు ఆలస్యం",
          body: `${who}${cropName(d.crop, lang)}కి ${
            inr(d.amount_due)
          } — ${d.days_overdue} రోజులు ఆలస్యం (గడువు ${date}).`,
        }
        : {
          title: "Payment overdue",
          body: `${who}${inr(d.amount_due)} for ${
            cropName(d.crop, lang).toLowerCase()
          } is ${d.days_overdue} days overdue (due ${date}).`,
        };
    }
    case "trip_request":
      return lang === "te"
        ? {
          title: "కొత్త పూలింగ్ అభ్యర్థన",
          body: `${d.requester_name || "ఒక రైతు"} ${date}న ${d.mandi_name}కి ${
            qty(d.quantity_q)
          } క్వింటాళ్లు పంపాలనుకుంటున్నారు.`,
        }
        : {
          title: "New pooling request",
          body: `${d.requester_name || "A farmer"} wants to send ${qty(d.quantity_q)} q to ${d.mandi_name} on ${date}.`,
        };
    case "request_accepted":
      return lang === "te"
        ? {
          title: "అభ్యర్థన అంగీకరించారు",
          body: `${d.owner_name || "ట్రిప్ యజమాని"} ${date}న ${d.mandi_name}కి మీ ${qty(d.quantity_q)} క్వింటాళ్లు తీసుకెళ్తారు.`,
        }
        : {
          title: "Request accepted",
          body: `${d.owner_name || "The trip owner"} will take your ${
            qty(d.quantity_q)
          } q to ${d.mandi_name} on ${date}.`,
        };
    case "request_rejected":
      return lang === "te"
        ? {
          title: "అభ్యర్థన తిరస్కరించారు",
          body: `${date}న ${d.mandi_name}కి మీ సరుకును ${d.owner_name || "ట్రిప్ యజమాని"} తీసుకెళ్లలేరు.`,
        }
        : {
          title: "Request declined",
          body: `${d.owner_name || "The trip owner"} can't take your load to ${d.mandi_name} on ${date}.`,
        };
    case "trip_cancelled":
      return lang === "te"
        ? { title: "ట్రిప్ రద్దు", body: `${date}న ${d.mandi_name}కి ${d.owner_name || "యజమాని"} ట్రిప్ రద్దు చేశారు.` }
        : {
          title: "Trip cancelled",
          body: `${d.owner_name || "The owner"} cancelled the trip to ${d.mandi_name} on ${date}.`,
        };
    case "mandi_busy": {
      const wait = waitText(d.unload_wait_min, lang);
      const n = Number(d.vehicles_waiting);
      const hasN = d.vehicles_waiting !== null && d.vehicles_waiting !== undefined && Number.isFinite(n);
      return lang === "te"
        ? {
          title: `${d.mandi_name} మండీలో రద్దీ`,
          body: `ఇప్పుడు దించడానికి సుమారు ${wait} వేచి ఉండాలి${hasN ? ` (~${n} వాహనాలు)` : ""}. మీ ట్రిప్ ${date}న. రైతుల నివేదికల ఆధారంగా.`,
        }
        : {
          title: `${d.mandi_name} is busy`,
          body: `About ${wait} unloading wait now${hasN ? ` (~${n} vehicles)` : ""}. Your trip is on ${date}. Based on farmers' reports.`,
        };
    }
    default:
      return lang === "te" ? { title: "మండిమిత్ర", body: "కొత్త సమాచారం" } : { title: "MandiMitra", body: "New update" };
  }
}
