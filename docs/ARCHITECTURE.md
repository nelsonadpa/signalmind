# Architecture

SignalMind has three parts: a static dashboard, a Supabase project, and one worker script.

```
Browser (web/index.html)  <--Realtime + REST-->  Supabase (Postgres, RLS, Realtime)  <--REST + x-sm-worker-->  Worker (laptop)
                                                                                                               |
                                                                      LLM (claude -p) and public data APIs  <--+
```

## Eight agent roles, one pipeline

The spec names eight roles. `worker/worker.mjs` runs them in one function, `runLens`. The lens `status` column shows the stage.

| # | Role | Stage in `worker.mjs` | Status value | What it does |
|---|---|---|---|---|
| 1 | Discovery | Plan step (LLM) | `planning` | Turns the question into a research plan: scope (object, type, geography, period, unit, intent), premise, queries, indicators (CoinGecko, FRED, Wikimedia, World Bank), 3 competing hypotheses, missing data. |
| 2 | Acquisition | Connectors | `acquiring` | Fetches sources and indicators. Normalizes, dedupes by URL and by title, upserts. |
| 3 | Classification | Classify step | `classifying` | Labels each headline: relevance 0-3 (against the question's place), evidence kind (`fact`, `claim`, `promotion`, `inference`, `rumor`, `prediction`, `unclear`), speaker, entities. |
| 4 | Evidence | Same call as 3 | `classifying` | Marks each headline as supporting or contradicting each hypothesis. Writes `hypothesis_evidence`. |
| 5 | Market Forces | Same call as 3 | `classifying` | Labels force (supply, demand, expectations, external), factor, sentiment and aspect. |
| 6 | Contrarian | Same call as 3 | `classifying` | The prompt asks for contradicting evidence on purpose. It is a prompt rule, not a separate agent. |
| 7 | Forecasting | Not built | none | Only the competing hypotheses and their "would confirm" test exist. No probabilities, no simulations. |
| 8 | Synthesis | Last step | `ready` | Checks the premise first (5 verdicts), then writes what is happening, why (as possibilities), evidence, unknowns, next step and divergences. Uses only stored labels, indicator list and Postgres metrics (`lens_trend`). |

Roles 3 to 6 share one LLM call per batch of up to 45 headlines. The worker classifies at most 5 batches (225 headlines) per run.

### v2 additions

- **Scope and premise.** The plan returns a `scope` object and a `premise` (the fact the question takes for granted). The premise verdict is saved in `lenses.premise`. Divergences and missing-data notes are saved in `lenses.insights`. Both are written by the worker only.
- **Verdicts:** `confirmed` (a stored series or a measured report shows it), `partial`, `reported` (sources say it, nothing measures it), `insufficient`, `contradicted`. Annual national indicators are context and never confirm a local market premise.
- **Expectations are not demand.** `promotion` evidence and `expectations` force capture sellers' claims. `demand` is only observed buyer behaviour.
- **Normalization step.** After classification, a code step (not the LLM) merges factor labels that differ only by accents, case or plural endings.
- **Re-investigate.** The `request_refresh(uuid)` function (security definer) only flips a `ready` or `error` lens back to `queued`, at most once every 2 minutes. The worker then runs in incremental mode. It keeps prior evidence, classifies only items without a relevance label and reports how many are new. The function cannot edit knowledge.
- **Errors in the UI.** Connector failures from `ingestion_runs.errors` are shown on the dashboard.
- **Charts.** The UI draws a normalized overlay (index 100 = first day) of stored series. Divergences are written from stored series only.

### Acquisition detail

- Sources run in parallel: Google News RSS (up to 4 queries), Firecrawl (first 2 queries), Hacker News, GDELT.
- Indicators run in the background and are awaited after classification: CoinGecko price, volume and market cap (only if the plan names a coin), FRED (up to 3 series), Wikimedia (up to 3 articles), World Bank (up to 4 indicators), GDELT volume timeline.
- Each connector runs inside `safe()`. A failure is logged in `ingestion_runs.errors`. The run continues and ends as `partial`.
- Every indicator is saved with its source, unit, frequency, coverage, methodology and limitations.

## Security model

- **The anon key is public** and ships in `web/config.js`. Security comes from Row Level Security, not from hiding the key.
- **Public can read** every table (`read_all` policy).
- **Public can insert only a question.** The `ask` policy requires `status = 'queued'` and all other fields empty (including `premise` and `insights`). The only other public write path is `request_refresh`, which changes status only. Column grants allow `insert (question)` only. `lenses` has no update or delete for the public. The question length is limited to 8-300 characters.
- **The worker writes with a random token.** It sends the token in the `x-sm-worker` HTTP header. The function `is_worker()` reads the header and compares its SHA-256 with a stored hash. The database never stores the token. The `worker_all` policy gives full access to rows only when `is_worker()` is true.
- **No `service_role` key** exists outside Supabase. The worker uses the anon key plus the token.
- **Views and functions use `security_invoker`,** so RLS applies to the caller.
- **Secrets** live in the macOS Keychain (`signalmind-supabase-url`, `signalmind-worker-token`, `firecrawl`).
- **Prompt injection:** questions and headlines are passed inside tags and marked as untrusted data. The LLM only writes labels and text. No tool use, no database access.

Known gaps: the database does not rate-limit question inserts (the worker caps itself at 2 lenses at a time and 12 per hour), and the worker token is one shared secret. Auth and per-user lenses are on the [roadmap](ROADMAP.md).

## Realtime

The worker writes rows as it goes. Supabase Realtime publishes changes on `lenses`, `content_items`, `indicators` and `hypotheses`. The dashboard subscribes to one channel (`sm`) with `postgres_changes`. On a change for the open lens, it reloads that lens's data with a short debounce. New items are highlighted. The status chip follows `lenses.status`.

The dashboard also calls the `lens_trend` function and reads `indicator_observations` and `hypothesis_evidence` directly.

## Worker loop

The worker polls `lenses` for `status = 'queued'` every 3 seconds, runs up to 3 lenses at once, and sets `status = 'error'` with a note if a run throws. `--refresh` re-queues every `ready` lens.
