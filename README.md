# SignalMind

**Understand the forces shaping tomorrow.**

Understand what is changing, discover the forces behind it, and make better-informed decisions. SignalMind is not built to agree with you. It is built to help you find what is true.

SignalMind turns a question into a live research dashboard. You write a question, called an *Intelligence Lens*. A worker plans the research, collects real sources and real indicators, labels each item with an LLM, and stores everything in Supabase. The dashboard updates live while the worker runs.

Built solo at **Supabase Builder Day San Salvador, 10 Dec 2026**, in 90 minutes.

- Live app: https://signalmind-swart.vercel.app
- Docs: [Architecture](docs/ARCHITECTURE.md) · [Data model](docs/DATA-MODEL.md) · [Roadmap](docs/ROADMAP.md) · [Demo script (ES)](docs/DEMO-SCRIPT.md)

## How it works

```mermaid
flowchart LR
  U[User writes a Lens] -->|insert question, anon + RLS| L[(lenses)]
  L -->|worker polls queued| W[Worker]
  W --> D[1 Discovery: LLM makes plan + hypotheses]
  D --> A[2 Acquisition]
  A --> S1[Sources: Firecrawl, GDELT, Google News RSS, Hacker News]
  A --> S2[Indicators: CoinGecko, FRED, World Bank, Wikimedia]
  S1 --> C[(content_items)]
  S2 --> I[(indicators + observations)]
  C --> K[3-6 Classification: LLM labels, never numbers]
  K --> H[(hypothesis_evidence)]
  C --> M[Postgres views and functions compute metrics]
  D -.scope + premise.-> Y
  I --> M
  M --> Y[8 Synthesis: 4 bullets from stored evidence]
  Y --> L
  L & C & I & H -->|Supabase Realtime| UI[Dashboard]
```

## New in v2

- **Research scope.** The plan derives a scope from the question: object, type, geography, period, unit and intent. It is shown in the UI. It is **not editable in the UI yet**.
- **Premise check before causes.** The question often assumes a fact ("why are prices rising?"). The engine checks that premise first against stored series and headlines. Five verdicts: `confirmed`, `partial`, `reported`, `insufficient`, `contradicted` (or `none` when there is no premise). News about projects or promotion does not confirm a price change.
- **Promotion and expectations.** Evidence kinds now include `promotion`. Forces now include `expectations`. A seller's promise of appreciation is not demand. `demand` is only for observed buyer behaviour.
- **Geography.** The classifier receives the place of the question and scores relevance against it.
- **Speaker.** Each item records who speaks: seller, buyer, company, authority, media, analyst, community.
- **Factor labels are normalized in code** (accents, case, plural), so the same driver is not split in the force board.
- **"Volver a investigar" button.** It calls the `request_refresh` RPC. The worker keeps earlier evidence, classifies only new items and reports how many are new.
- **Connector failures are shown in the UI.**
- **Normalized overlay chart** (index 100 = first day of the period) to compare series with different units.
- **Signal divergences** between stored series, and between the headline narrative and a series. They are signals to investigate, not predictions.
- **New indicators:** FRED and CoinGecko market cap.

## Supabase features: used today vs. planned

| Feature | Status | How it is used |
|---|---|---|
| Postgres | **Used** | Tables, generated columns (`url_hash`, `title_key`, `fts`), unique constraints for dedupe |
| Row Level Security | **Used** | Public reads and asks a question. The worker writes with a hashed token. |
| Realtime | **Used** | `postgres_changes` on `lenses`, `content_items`, `indicators`, `hypotheses` |
| Database Functions and views | **Used** | `lens_trend`, `search_lens` (full-text only), `request_refresh`, `is_worker`; views `v_mentions_daily`, `v_forces` |
| Data API | **Used** | PostgREST for tables and RPC for functions |
| pgvector | Used | Each headline gets an OpenAI `text-embedding-3-small` embedding (384 dims). SQL functions `lens_independence` (estimate of independent stories by cosine distance) and `similar_items` use it. See `supabase/v3_pgvector_independence.sql`. |
| Hybrid Search | Not yet | Embeddings and full-text exist separately; they are not combined in one query yet |
| Edge Functions | Not yet | The worker runs on a laptop |
| Cron | Not yet | |
| Queues | Not yet | |
| Storage | Not yet | |
| Auth | Not yet | |
| PostGIS | Not yet | |
| Vault | Not yet | |

## What is real today and what is not

| Area | Status |
|---|---|
| Question to research plan and 3 competing hypotheses (LLM) | Real |
| Sources: Firecrawl Search v2, GDELT, Google News RSS, Hacker News | Real |
| Indicators: CoinGecko (price, volume, market cap), FRED (keyless CSV), World Bank, Wikimedia pageviews, GDELT volume | Real |
| Storage in Supabase Postgres, with RLS and a worker token | Real |
| LLM labels: evidence kind, supply/demand/external, factor, sentiment, entities, supports/contradicts | Real |
| Metrics (daily mentions, 7-day growth, force board) computed in Postgres | Real |
| Live dashboard through Supabase Realtime | Real |
| Full-text search in Postgres | Real |
| Worker runs in the cloud (Edge Function, Cron, Queues) | **Not built.** It runs on a laptop. |
| LLM provider | Labels and synthesis: local `claude -p` CLI. Embeddings: OpenAI API. |
| Embeddings and semantic search | Embeddings are generated and used to estimate independent stories. Semantic search in the UI is **not built**. The 0.25 cosine threshold is a first guess, not calibrated. |
| Full article text | **Not built.** Classification reads headlines only. |
| Auth, multi-user, private lenses | **Not built.** Everyone can read every lens. |
| Bayesian engine, simulations, MiroFish | **Not built.** Hypotheses are a qualitative matrix. |

## Run it

Needs Node.js 18+, a Supabase project, and the `claude` CLI on the machine that runs the worker.

1. Open the Supabase SQL editor. Run `supabase/schema.sql`, then `supabase/worker_auth.sql`, then `supabase/v2_premise_refresh.sql`.
2. Put the secrets in the macOS Keychain. Do not write them in files.
   - `signalmind-supabase-url`: your project URL
   - `signalmind-worker-token`: the random token whose SHA-256 is stored in `is_worker()`
   - `firecrawl` (optional): Firecrawl API key. Without it, Firecrawl search is skipped.
   ```bash
   security add-generic-password -a "$USER" -s signalmind-worker-token -w "<token>" -U
   ```
3. Install and start the worker:
   ```bash
   npm install
   npm run worker          # watches for queued lenses
   npm run refresh         # same, and re-queues all ready lenses once
   ```
4. `web/` is static. Deploy it to Vercel, or open `web/index.html`. `web/config.js` holds the Supabase URL and the anon key. The anon key is public by design. RLS protects the data.

To change the token, hash the new one with SHA-256 and update the hash in `is_worker()`.

## Quality rules

These rules are in the prompts, the schema and the UI.

1. **The LLM never produces numbers.** It writes labels and text. Postgres computes every metric.
2. **Every series carries its context:** source, unit, frequency, coverage, method and limits. The UI shows them.
3. **Correlation is not causation.** The prompts forbid causal claims from co-occurrence.
4. **Headline counts are not probabilities.** Hypotheses are shown as supports and contradicts, with no invented percentages.
5. **Collected posts are not a survey.** Hacker News and news tone say nothing about the whole population.
6. **Untrusted text stays data.** Headlines and questions go into the prompts inside tags, with an instruction to ignore commands in them.
7. **Duplicates count once.** Syndicated copies are merged by normalized title.

## Sources and limits

| Source | Gives | Limits |
|---|---|---|
| FRED (St. Louis Fed) | Macro and rates series, keyless CSV | US-centric. Daily or monthly. Context, not the specific market. |
| Firecrawl Search v2 | Web results (needs API key) | No publish date. Titles only. |
| GDELT DOC 2.0 | Articles and daily volume, 65+ languages | Coverage is not opinion or demand. Small local outlets are under-represented. Rate limited. |
| Google News RSS | Headlines (last 90 days) | **Terms allow personal use only. Replace it with Firecrawl before any commercial use.** |
| Hacker News (Algolia) | Tech conversation, last 90 days | Tech audience only. Not a survey. |
| CoinGecko | Crypto price, volume and market cap | Aggregated quote. Exchange-reported volume can include wash trading. |
| World Bank Open Data | Annual economic indicators | Annual, published with delay. Does not show the current year. |
| Wikimedia Pageviews | Daily article views | Proxy for attention. Not search volume, not demand. |

## Honest limits

- The worker runs on a laptop. It is not an Edge Function or a cron job yet.
- The LLM step uses the local `claude -p` CLI.
- Classification still reads headlines only. A headline alone is often "undetermined".
- pgvector is in use for story independence only. The similarity threshold is not calibrated, and there is no semantic search in the UI.
- No auth. Anyone can read lenses and submit a question.
- GDELT was rate-limited from the venue network during the build. Current data comes from Google News RSS, Firecrawl, Hacker News, CoinGecko, World Bank and Wikimedia.
- `fact` means reported by the outlet. It is not verified by SignalMind.
- Distinct domains are not independent evidence. Same-event clustering is not built.
- The purpose selector and scope editing are not built. Scope and intent are derived from the question.
- Analytic frameworks for technology and social questions are not built. There is one market framework: supply, demand, expectations, external.
- Hypothesis history across runs is not versioned yet.
- No Bayesian engine, no simulations, no MiroFish.

## Repo layout

```
supabase/schema.sql        tables, views, functions, RLS, Realtime
supabase/worker_auth.sql   worker token check and write policies
supabase/v2_premise_refresh.sql  premise, insights, speaker, request_refresh
worker/worker.mjs          the pipeline
web/                       static dashboard (index.html, config.js)
docs/                      architecture, data model, roadmap, demo script
```
