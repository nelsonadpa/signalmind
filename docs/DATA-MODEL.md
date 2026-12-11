# Data model

Source: `supabase/schema.sql`, `supabase/worker_auth.sql` and `supabase/v2_premise_refresh.sql`. All tables have RLS on. Public can `select` everywhere. Only the worker writes, except the one public `insert (question)` on `lenses`.

Extensions: `pgcrypto`, `vector`.

## Tables

### `lenses`
One research question.
| Column | Type | Note |
|---|---|---|
| id | uuid PK | |
| question | text | 8 to 300 characters |
| status | text | `queued`, `planning`, `acquiring`, `classifying`, `ready`, `error` |
| status_note | text | Progress text or error note |
| summary | text | Synthesis, 4 bullets |
| plan | jsonb | The research strategy from the LLM |
| open_questions | jsonb | Data we do not have yet |
| premise | jsonb | v2. `{claim, verdict, reason}`. Verdict: `confirmed`, `partial`, `reported`, `insufficient`, `contradicted`, `none` |
| insights | jsonb | v2. Divergences and missing-data notes |
| created_at, last_run_at | timestamptz | |

### `content_items`
One collected source item (a headline). Unique on `(lens_id, url_hash)`.
| Column | Note |
|---|---|
| lens_id | FK to `lenses`, cascade delete |
| connector | `gdelt`, `hackernews`, `googlenews`, `firecrawl` |
| measure | `media_coverage` or `digital_conversation` |
| url, title, domain, language, country | Provenance |
| url_hash | Generated: `md5(lower(url))` |
| title_key | Generated: md5 of the normalized title. Used to count syndicated copies once. |
| published_at, acquired_at | Source date and collection date |
| relevance | 0-3 (LLM label) |
| evidence_kind | `fact` (reported by the outlet, not verified), `claim`, `promotion`, `inference`, `rumor`, `prediction`, `unclear` |
| speaker | v2. `seller`, `buyer`, `company`, `authority`, `media`, `analyst`, `community`, `unknown` |
| force | `supply`, `demand`, `expectations`, `external`, `none` |
| factor, aspect | Short labels |
| sentiment | `positive`, `negative`, `neutral`, `mixed`, `undetermined` |
| entities | `text[]`, up to 4 |
| embedding | `vector(384)`. OpenAI `text-embedding-3-small` of the headline. Used by `lens_independence` and `similar_items`. |
| fts | Generated `tsvector` (config `simple`) on the title |

Indexes: `(lens_id, published_at desc)`, GIN on `fts`.

### `indicators`
Metadata of a numeric series. Unique on `(lens_id, key)`.
Columns: `key`, `name`, `measure` (`price`, `search_interest_proxy`, `media_coverage`, `economic`, `digital_conversation`), `source`, `source_url`, `unit`, `frequency`, `coverage`, `methodology`, `limitations`. The last four are shown in the UI so every series states its limits.

### `indicator_observations`
The points. Primary key `(indicator_id, observed_at)`. Columns: `observed_at` (date), `value` (numeric). Values come only from source APIs.

### `hypotheses`
Competing explanations for a lens: `statement`, `would_confirm` (the future observation that would separate it from the others), `position`.

### `hypothesis_evidence`
Links a hypothesis to a content item with `stance` = `supports` or `contradicts`. Primary key `(hypothesis_id, content_item_id)`.

### `ingestion_runs`
One row per worker run: `started_at`, `finished_at`, `status` (`running`, `ok`, `partial`), `stats` (collected, unique, labeled), `errors` (step and message per failed connector).

## Views and functions (metrics computed in Postgres)

### `v_mentions_daily` (view, `security_invoker`)
Per lens, measure and UTC day: `mentions` (distinct `title_key`) and `distinct_sources` (distinct domains). Skips items without a date or with relevance 0.

### `lens_trend(p_lens uuid)` (function, `security invoker`)
Per measure: `total`, `last_7d`, `prev_7d`, `growth_pct` (last 7 days vs the 7 days before; null when the base is 0), `distinct_sources`, `newest`. Counts distinct titles. Skips relevance 0.

### `v_forces` (view, `security_invoker`)
Per lens, force and factor: `items`, `distinct_sources`, `positive`, `negative`, `facts`, `soft` (rumor, prediction, inference). Only supply, demand and external, with relevance 1 or more. The view was not changed in v2, so it does not include `expectations`.

### `search_lens(p_lens uuid, q text)` (function)
Full-text search with `websearch_to_tsquery('simple', q)`. Ranks by `ts_rank`, then date. Limit 50. Returns `content_items` rows.

### `request_refresh(p_lens uuid)` (function, security definer)
v2. Sets a `ready` or `error` lens to `queued` if the last run was more than 2 minutes ago. Granted to `anon` and `authenticated`. It changes status only.

### `is_worker()` (function)
Reads the `x-sm-worker` request header, hashes it with SHA-256 and compares it with a stored hash. Returns boolean.

## Policies

| Policy | Table | Rule |
|---|---|---|
| `read_all` | all 7 tables | `select` for `anon`, `authenticated` |
| `ask` | `lenses` | `insert` only if `status = 'queued'` and summary, plan, status_note, last_run_at, premise, insights are empty and open_questions is `[]` |
| `worker_all` | all 7 tables | all commands for `anon` when `is_worker()` is true |

Grants on `lenses` for `anon`: `select`, and `insert (question)`. Table-level grants for the worker path are added by `worker_auth.sql`; RLS still filters every row.

## Realtime publication
`lenses`, `content_items`, `indicators`, `hypotheses`.
