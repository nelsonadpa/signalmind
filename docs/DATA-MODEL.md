# Modelo de datos

Fuente: `supabase/schema.sql`, `supabase/worker_auth.sql`, `supabase/v2_premise_refresh.sql` `supabase/v3_pgvector_independence.sql` y `supabase/v4_continuous_intelligence.sql`.

El modelo sigue una regla: el LLM etiqueta y redacta, y no produce datos. Los números salen de las fuentes y de cálculos en SQL, en el worker y en el tablero. Todas las tablas tienen RLS activado. El público puede leer todo. Solo el worker escribe, salvo un `insert (question)` público en `lenses` (con tope por hora) y las funciones `request_refresh` y `request_gap`.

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
| force | `supply`, `demand`, `structure`, `expectations`, `external`, `none`. `structure` es apalancamiento, liquidaciones y posicionamiento en derivados (v4). |
| factor, aspect | Etiquetas cortas |
| sentiment | `positive`, `negative`, `neutral`, `mixed`, `undetermined` |
| entities | `text[]`, hasta 4 |
| snippet | v4. Fragmento de la página que devuelve Firecrawl. El clasificador lo lee junto al titular. |
| gap_id | v4. Si la pieza llegó por la investigación de un vacío, el id de ese pedido (`gap_requests.id`). |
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

### `lens_versions`
v4. Una fila por corrida: la foto de la conclusión en ese momento. Índice `(lens_id, created_at desc)`.

| Columna | Nota |
|---|---|
| lens_id | FK a `lenses`, borrado en cascada |
| run_id, created_at | Corrida que la produjo y fecha |
| trigger | `first`, `refresh`, `gap` o `seed` |
| premise, summary, insights, open_questions | Copia de lo que tenía el lente |
| hypotheses | jsonb: `[{position, statement, supports, contradicts}]`. Son conteos por versión, no un historial de cada hipótesis. |
| indicators | jsonb: `[{key, name, last, last_date}]`, el último valor de cada indicador |
| items_total, items_relevant | Conteos de piezas |

### `gap_requests`
v4. Un pedido de investigar un vacío. Índice `(lens_id, created_at desc)`.

| Columna | Nota |
|---|---|
| lens_id | FK a `lenses`, borrado en cascada |
| gap | Texto del vacío. Debe estar en `lenses.open_questions`. |
| status | `queued`, `running`, `done`, `error` |
| created_at, finished_at | |
| result | jsonb con el veredicto (`resolved`, `partial`, `unresolved`), el hallazgo y hasta 3 fuentes |
| usage | jsonb con el costo: búsquedas, llamadas al modelo y piezas nuevas |

## Vistas y funciones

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
v2, cambiada en v4. Pone en `queued` un lente `ready` o `error` si la última corrida fue hace más de 2 minutos. Desde la v4 devuelve un booleano: `true` si aceptó el pedido. Está disponible para `anon` y `authenticated`. Solo cambia el estado.

### `request_gap(p_lens uuid, p_gap text)` (función, security definer)
v4. Crea un pedido en `gap_requests`. Devuelve `invalid` si el lente no está `ready` o `error` o si `p_gap` no está en `open_questions`; `busy` si ya hay 3 vacíos en curso en ese lente; `limit` si hubo 15 pedidos en la última hora en total; `recent` si el mismo vacío se pidió en los últimos 20 minutos; `ok` en los demás casos. Está disponible para `anon` y `authenticated`.

### `lens_events(p_lens uuid, p_dist float default 0.25)` (función)
v4. Agrupa titulares con embedding, fecha y relevancia 2 o más que cuentan la misma historia (distancia coseno menor que `p_dist`). Devuelve el titular más antiguo de cada grupo (`id`, `title`, `url`, `domain`, `published_at`, `force`, `factor`, `evidence_kind`) y `outlets`, el número de dominios distintos. Ordena por `outlets` y fecha. Límite 40. El umbral no está calibrado.

### `limit_lens_inserts()` (disparador `lens_insert_limit`, security definer)
v4. Antes de cada `insert` en `lenses`, rechaza la fila si no viene del worker y ya hubo 20 lentes creados en la última hora. Protege las APIs de pago.

### `is_worker()` (función)
Lee el encabezado `x-sm-worker` de la petición, calcula su SHA-256 y lo compara con un hash guardado. Devuelve un booleano.

## Políticas

| Política | Tabla | Regla |
|---|---|---|
| `read_all` | las 9 tablas | `select` para `anon` y `authenticated` |
| `ask` | `lenses` | `insert` solo si `status = 'queued'` y `summary`, `plan`, `status_note`, `last_run_at`, `premise` e `insights` están vacíos y `open_questions` es `[]` |
| `worker_all` | las 9 tablas | todos los comandos para `anon` cuando `is_worker()` es verdadera |

`read_all` y `worker_all` cubren también `lens_versions` y `gap_requests`. El público no puede insertar en ellas directamente. Solo `request_gap` escribe en `gap_requests` en nombre del público.

Permisos sobre `lenses` para `anon`: `select` e `insert (question)`. `worker_auth.sql` agrega permisos de tabla para la vía del worker. RLS filtra cada fila de todos modos.

## Publicación de Realtime

`lenses`, `content_items`, `indicators`, `hypotheses`, `gap_requests` y `lens_versions`.
