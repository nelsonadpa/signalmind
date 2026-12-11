# Modelo de datos

Fuente: `supabase/schema.sql`, `supabase/worker_auth.sql`, `supabase/v2_premise_refresh.sql` y `supabase/v3_pgvector_independence.sql`.

El modelo sigue una regla: el LLM etiqueta y Postgres calcula. Todas las tablas tienen RLS activado. El público puede leer todo. Solo el worker escribe, salvo un `insert (question)` público en `lenses` y la función `request_refresh`.

Extensiones: `pgcrypto` y `vector`.

## Tablas

### `lenses`
Una pregunta de investigación.

| Columna | Tipo | Nota |
|---|---|---|
| id | uuid PK | |
| question | text | Entre 8 y 300 caracteres |
| status | text | `queued`, `planning`, `acquiring`, `classifying`, `ready`, `error` |
| status_note | text | Texto de progreso o de error |
| summary | text | La síntesis que se muestra en "La respuesta" |
| plan | jsonb | Estrategia de investigación, con el alcance (`scope`) |
| open_questions | jsonb | Datos que todavía no tenemos |
| premise | jsonb | v2. `{claim, verdict, reason}`. Veredicto: `confirmed`, `partial`, `reported`, `insufficient`, `contradicted`, `none` |
| insights | jsonb | v2. Divergencias y notas de datos faltantes |
| created_at, last_run_at | timestamptz | |

### `content_items`
Una pieza recolectada, normalmente un titular. Única por `(lens_id, url_hash)`.

| Columna | Nota |
|---|---|
| lens_id | FK a `lenses`, borrado en cascada |
| connector | `gdelt`, `hackernews`, `googlenews`, `firecrawl` |
| measure | `media_coverage` o `digital_conversation` |
| url, title, domain, language, country | Procedencia |
| url_hash | Generada: `md5(lower(url))` |
| title_key | Generada: md5 del título normalizado. Sirve para contar una vez las copias sindicadas. |
| published_at, acquired_at | Fecha de la fuente y fecha de recolección |
| relevance | 0 a 3 (etiqueta del LLM). 0 incluye los titulares de otro lugar. |
| evidence_kind | `fact` (lo reporta el medio, no está verificado), `claim`, `promotion`, `inference`, `rumor`, `prediction`, `unclear` |
| speaker | v2. `seller`, `buyer`, `company`, `authority`, `media`, `analyst`, `community`, `unknown` |
| force | `supply`, `demand`, `expectations`, `external`, `none` |
| factor, aspect | Etiquetas cortas |
| sentiment | `positive`, `negative`, `neutral`, `mixed`, `undetermined` |
| entities | `text[]`, hasta 4 |
| embedding | `vector(384)`. Lo llena el worker con OpenAI `text-embedding-3-small` (v3). |
| fts | `tsvector` generada (configuración `simple`) sobre el título |

Índices: `(lens_id, published_at desc)` y GIN sobre `fts`.

### `indicators`
Metadatos de una serie numérica. Única por `(lens_id, key)`.
Columnas: `key`, `name`, `measure` (`price`, `search_interest_proxy`, `media_coverage`, `economic`, `digital_conversation`), `source`, `source_url`, `unit`, `frequency`, `coverage`, `methodology`, `limitations`. Las cuatro últimas se muestran en la interfaz para que cada serie declare sus límites.

### `indicator_observations`
Los puntos de cada serie. Clave primaria `(indicator_id, observed_at)`. Columnas: `observed_at` (fecha) y `value` (numeric). Los valores vienen solo de las APIs de las fuentes.

### `hypotheses`
Explicaciones en competencia para un lente: `statement`, `would_confirm` (la observación futura que separaría esta hipótesis de las otras) y `position`.

### `hypothesis_evidence`
Une una hipótesis con una pieza de contenido. `stance` vale `supports` o `contradicts`. Clave primaria `(hypothesis_id, content_item_id)`.

### `ingestion_runs`
Una fila por corrida del worker: `started_at`, `finished_at`, `status` (`running`, `ok`, `partial`), `stats` (recolectadas, únicas, etiquetadas, con embedding) y `errors` (paso y mensaje de cada conector que falló).

## Vistas y funciones (métricas calculadas en Postgres)

### `v_mentions_daily` (vista, `security_invoker`)
Por lente, medida y día UTC: `mentions` (títulos distintos por `title_key`) y `distinct_sources` (dominios distintos). Omite piezas sin fecha o con relevancia 0.

### `lens_trend(p_lens uuid)` (función, `security invoker`)
Por medida: `total`, `last_7d`, `prev_7d`, `growth_pct` (últimos 7 días contra los 7 anteriores; nulo si la base es 0), `distinct_sources` y `newest`. Cuenta títulos distintos y omite relevancia 0.

### `v_forces` (vista, `security_invoker`)
Por lente, fuerza y factor: `items`, `distinct_sources`, `positive`, `negative`, `facts` y `soft` (rumor, predicción, inferencia). Incluye solo oferta, demanda y externas con relevancia 1 o más. La v2 no cambió esta vista, así que no incluye `expectations`.

### `search_lens(p_lens uuid, q text)` (función)
Búsqueda de texto completo con `websearch_to_tsquery('simple', q)`. Ordena por `ts_rank` y luego por fecha. Límite 50. Devuelve filas de `content_items`.

### `lens_independence(p_lens uuid, p_dist float default 0.25)` (función)
v3. Entre las piezas con embedding y relevancia 1 o más, devuelve `embedded` (cuántas) e `independent` (cuántas no tienen una pieza anterior del lente más cerca que `p_dist`, distancia coseno).

### `similar_items(p_item uuid, p_limit int default 8)` (función)
v3. Devuelve los vecinos semánticos de una pieza: `id`, `title`, `domain`, `url` y `distance`. Muestra la misma noticia contada por otros medios.

### `request_refresh(p_lens uuid)` (función, security definer)
v2. Pone en `queued` un lente `ready` o `error` si la última corrida fue hace más de 2 minutos. Está disponible para `anon` y `authenticated`. Solo cambia el estado.

### `is_worker()` (función)
Lee el encabezado `x-sm-worker` de la petición, calcula su SHA-256 y lo compara con un hash guardado. Devuelve un booleano.

## Políticas

| Política | Tabla | Regla |
|---|---|---|
| `read_all` | las 7 tablas | `select` para `anon` y `authenticated` |
| `ask` | `lenses` | `insert` solo si `status = 'queued'` y `summary`, `plan`, `status_note`, `last_run_at`, `premise` e `insights` están vacíos y `open_questions` es `[]` |
| `worker_all` | las 7 tablas | todos los comandos para `anon` cuando `is_worker()` es verdadera |

Permisos sobre `lenses` para `anon`: `select` e `insert (question)`. `worker_auth.sql` agrega permisos de tabla para la vía del worker. RLS filtra cada fila de todos modos.

## Publicación de Realtime

`lenses`, `content_items`, `indicators` y `hypotheses`.
