# SignalMind

**Entendé las fuerzas que dan forma al mañana.**

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto.

Entendé qué está cambiando, descubrí las fuerzas detrás del cambio y decidí con mejor información.

- App en vivo: https://signalmind-swart.vercel.app
- Presentación en pantalla completa: https://signalmind-swart.vercel.app/#about
- Documentación: [Arquitectura](docs/ARCHITECTURE.md) · [Modelo de datos](docs/DATA-MODEL.md) · [Hoja de ruta](docs/ROADMAP.md) · [Guion de demo](docs/DEMO-SCRIPT.md)

Construido por una persona, con Claude Code como agente de programación, en el **Supabase Builder Day San Salvador, 10 de diciembre de 2026**, dentro de la ventana de 90 minutos.

## Resumen

- **El problema.** Entender un mercado cuesta horas de lectura. Casi nadie separa un hecho de una promoción ni guarda la evidencia.
- **Qué hace.** Escribís una pregunta, que llamamos un Lente de inteligencia (Intelligence Lens). SignalMind la convierte en un plan, recolecta fuentes e indicadores reales y los guarda en Supabase.
- **Cómo lo hace.** Un worker planifica, recolecta, etiqueta con un modelo de lenguaje (LLM) y sintetiza. Los números salen de las fuentes y de cálculos en código y en SQL, nunca del modelo.
- **Qué ves.** Un tablero que abre con "La respuesta" y se actualiza en vivo con Supabase Realtime.
- **Qué lo distingue.** Antes de explicar causas, SignalMind revisa si la premisa de tu pregunta es cierta.
- **Qué falta.** El worker corre en una laptop y no hay cuentas de usuario. La sección "Límites" lo detalla.

## Cómo funciona

```mermaid
flowchart LR
  U[Usuario escribe un Lente] -->|insert question, anon + RLS| L[(lenses)]
  L -->|el worker lee los queued| W[Worker]
  W --> D[1 Descubrimiento: alcance, premisa, plan, hipótesis]
  D --> A[2 Adquisición]
  A --> S1[Fuentes: Firecrawl, GDELT, Google News RSS, Hacker News]
  A --> S2[Indicadores: CoinGecko, FRED, Banco Mundial, Wikimedia]
  S1 --> C[(content_items)]
  S2 --> I[(indicators + observations)]
  C --> E[Embeddings OpenAI 384 dim en pgvector]
  C --> K[3-6 Clasificación: el LLM etiqueta, nunca produce números]
  K --> H[(hypothesis_evidence)]
  C --> M[Postgres calcula las métricas]
  I --> M
  E --> M
  M --> Y[8 Síntesis: premisa, respuesta, divergencias]
  D -.alcance y premisa.-> Y
  Y --> L
  L & C & I & H -->|Supabase Realtime| UI[Tablero]
```

El modelo etiqueta y redacta; no produce datos. Los números salen de las fuentes, de SQL (`lens_trend`, `lens_independence`) y de cálculos simples en el worker y en el tablero. Esa división gobierna todo el diseño.

## Qué ves en el tablero

- **La respuesta.** La síntesis abre la página. Usa solo la evidencia guardada. Las fuerzas son candidatas, no causas probadas.
- **Mesa de tres expertos.** Antes de escribir la respuesta, el modelo simula un debate entre tres expertos con posturas distintas; uno siempre es un escéptico que audita la evidencia. El tablero muestra sus posturas, dónde no están de acuerdo y en qué coinciden. Es un debate simulado por un solo modelo, no una verificación independiente.
- **Alcance.** Objeto, tipo de fenómeno, geografía, período, unidad y propósito, derivados de tu pregunta.
- **Premisa.** Un veredicto sobre el hecho que la pregunta da por cierto.
- **Indicador principal.** Un gráfico con botones de 7, 30 y 90 días.
- **Comparación.** Un gráfico con índice 100 que pone series de unidades distintas en una sola escala.
- **Divergencias.** Señales donde dos series se mueven distinto o donde la narrativa no coincide con los datos.
- **Fuerzas.** Oferta, demanda, expectativas y externas, con conteo de titulares y de dominios por factor. El conteo se hace en el tablero. Mide cuánto se habla de cada fuerza, no cuánto pesa.
- **Hipótesis en competencia.** Cada titular apoya o contradice cada hipótesis, sin porcentajes inventados.
- **Explorador de evidencia.** Tipo de evidencia, quién habla, fuerza, tono y fuente de cada pieza.
- **Fuentes y metodología.** Cada serie declara fuente, unidad, cobertura, método y límites.
- **Fallos de conectores.** Si una fuente falla, el tablero lo muestra.
- **Volver a investigar.** Un botón que pide una nueva corrida y conserva la evidencia anterior.
- **Sobre SignalMind.** Una diapositiva a pantalla completa (`#about`) con un botón de reproducción para una narración en español (`web/pitch-es.mp3`, generada con ElevenLabs).

## Novedades de la v2 y la v3

- **Alcance de investigación.** El plan deriva el alcance de la pregunta. Todavía no se puede editar en la interfaz.
- **Revisión de la premisa.** Hay cinco veredictos: `confirmed`, `partial`, `reported`, `insufficient` y `contradicted` (más `none` cuando la pregunta no asume nada). Las noticias de proyectos o de promoción no confirman un cambio de precio.
- **Promoción y expectativas.** El tipo de evidencia `promotion` y la fuerza `expectations` separan la promesa de un vendedor de la demanda observada.
- **Filtro de geografía.** El clasificador descarta (relevancia 0) los titulares sobre otro lugar que el de la pregunta.
- **Quién habla.** Cada pieza registra si habla un vendedor, un comprador, una empresa, una autoridad, un medio, un analista o la comunidad.
- **Normalización de factores en código.** Etiquetas que difieren solo en tildes, mayúsculas o plural se unifican.
- **Volver a investigar.** La función `request_refresh` pide la corrida. El worker conserva la evidencia, clasifica solo lo nuevo e informa cuántas piezas son nuevas.
- **Indicadores nuevos.** FRED (CSV sin llave) y capitalización de mercado de CoinGecko.
- **pgvector en uso (v3).** El worker genera embeddings con OpenAI `text-embedding-3-small` (384 dimensiones). La función `lens_independence` cuenta cuántas piezas son independientes entre sí. La función `similar_items` encuentra la misma noticia contada por otros medios.

## Funciones de Supabase: usadas hoy y pendientes

| Función | Estado | Uso |
|---|---|---|
| Postgres | **Usada** | Tablas, columnas generadas (`url_hash`, `title_key`, `fts`) y restricciones únicas para deduplicar |
| Row Level Security | **Usada** | El público lee y pregunta. El worker escribe con un token cuyo hash está en la base. |
| Realtime | **Usada** | `postgres_changes` en `lenses`, `content_items`, `indicators` y `hypotheses` |
| Funciones SQL | **Usada** | La app llama `lens_trend`, `lens_independence`, `request_refresh` e `is_worker`. |
| Funciones y vistas creadas, sin uso en la app | Creadas | `search_lens` (texto completo), `similar_items`, y las vistas `v_mentions_daily` y `v_forces`. Existen en la base; el tablero todavía no las llama. |
| Data API | **Usada** | PostgREST para tablas y RPC para funciones |
| pgvector | **Usada** | Columna `embedding vector(384)` llena por el worker. El tablero la usa para estimar cuántas historias son independientes. El umbral de similitud (0.25) no está calibrado. |
| Búsqueda híbrida | Pendiente | Falta combinar embeddings con texto completo |
| Edge Functions | Pendiente | El worker corre en una laptop |
| Cron | Pendiente | |
| Queues | Pendiente | |
| Storage | Pendiente | |
| Auth | Pendiente | |
| PostGIS | Pendiente | |
| Vault | Pendiente | |

## Qué es real hoy y qué no

| Área | Estado |
|---|---|
| Pregunta a alcance, premisa, plan y tres hipótesis (LLM) | Real |
| Fuentes: Firecrawl Search v2, Google News RSS, Hacker News | Real |
| GDELT (artículos y volumen diario) | Conector construido. **Sin datos hoy:** GDELT rechazó las consultas durante el evento. |
| Indicadores: CoinGecko (precio, volumen, capitalización), FRED, Banco Mundial, Wikimedia | Real |
| Almacenamiento en Supabase Postgres con RLS y token de worker | Real |
| Etiquetas del LLM: tipo de evidencia, fuerza, factor, tono, entidades, quién habla, apoya o contradice | Real |
| Métricas en Postgres: conteos y crecimiento a 7 días (`lens_trend`), independencia (`lens_independence`) | Real |
| Métricas fuera de Postgres: gráfico de menciones por día, conteo de fuerzas e índice 100 (en el tablero); cambios porcentuales para las divergencias (en el worker) | Real, pero no en SQL |
| Embeddings en pgvector (OpenAI) | Real |
| Tablero en vivo con Realtime | Real |
| Worker en la nube (Edge Function, Cron, Queues) | **No construido.** Corre en una laptop. |
| Proveedor del LLM | CLI local `claude -p` para etiquetas y síntesis. Los embeddings usan la API de OpenAI. |
| Texto completo de los artículos | **No construido.** La clasificación lee solo titulares. |
| Cuentas, multiusuario y lentes privados | **No construido.** Todos pueden leer todos los lentes. |
| Motor bayesiano, simulaciones, MiroFish | **No construido.** Las hipótesis son una matriz cualitativa. |

## Cómo correrlo

Necesitás Node.js 18 o superior, un proyecto de Supabase y el CLI `claude` en la máquina del worker.

1. En el editor SQL de Supabase, corré en orden `supabase/schema.sql`, `supabase/worker_auth.sql`, `supabase/v2_premise_refresh.sql` y `supabase/v3_pgvector_independence.sql`.
2. Guardá los secretos en el Keychain de macOS. No los escribas en archivos.
   - `signalmind-supabase-url`: la URL del proyecto
   - `signalmind-worker-token`: el token aleatorio cuyo SHA-256 está en `is_worker()`
   - `firecrawl` (opcional): sin esta llave se omite la búsqueda de Firecrawl
   - `openai` (opcional): sin esta llave no se generan embeddings
   ```bash
   security add-generic-password -a "$USER" -s signalmind-worker-token -w "<token>" -U
   ```
3. Instalá y arrancá el worker:
   ```bash
   npm install
   npm run worker     # vigila los lentes en cola
   npm run refresh    # igual, y vuelve a poner en cola los lentes listos
   ```
4. `web/` es estático. Desplegalo en Vercel o abrí `web/index.html`. `web/config.js` trae la URL de Supabase y la llave anon. La llave anon es pública por diseño. RLS protege los datos.

## Reglas de calidad

Estas reglas están en los prompts, en el esquema y en la interfaz.

- **El LLM no produce datos.** Escribe etiquetas y texto. Los números que cita vienen de series guardadas y de cálculos en SQL o en código. La síntesis puede repetir esas cifras; una cifra mal copiada por el modelo es posible y no hay una verificación automática.
- **Toda serie declara su contexto.** Fuente, unidad, frecuencia, cobertura, método y límites.
- **Correlación no es causalidad.** Los prompts prohíben afirmar causas por coincidencia.
- **Contar titulares no es calcular probabilidades.** Las hipótesis muestran apoya y contradice, sin porcentajes.
- **Las publicaciones recolectadas no son una encuesta.** Hacker News y el tono de las noticias no describen a toda la población.
- **El texto externo es dato.** Preguntas y titulares entran a los prompts dentro de etiquetas, con la orden de ignorar instrucciones.
- **Una copia cuenta una vez.** Los titulares sindicados se unen por título normalizado.

## Fuentes y límites

| Fuente | Aporta | Límites |
|---|---|---|
| Firecrawl Search v2 | Resultados web (requiere llave) | Sin fecha de publicación. Solo títulos. |
| GDELT DOC 2.0 | Artículos y volumen diario | Cobertura no es opinión ni demanda. Limita las consultas. Durante el evento la red del lugar lo bloqueó por exceso de consultas. |
| Google News RSS | Titulares recientes | **Sus términos permiten solo uso personal. Hay que reemplazarlo por Firecrawl antes de cualquier uso comercial.** |
| Hacker News (Algolia) | Conversación técnica | Solo audiencia técnica. No es una encuesta. |
| CoinGecko | Precio, volumen y capitalización cripto | Cotización agregada. El volumen que reportan los exchanges puede incluir operaciones simuladas. |
| FRED (Fed de St. Louis) | Series macro y de tasas | Centrada en EE. UU. Es contexto, no el mercado específico. |
| Banco Mundial | Indicadores económicos anuales | Anuales y con retraso. No muestran el año en curso. |
| Wikimedia Pageviews | Vistas diarias de un artículo | Es un proxy de atención. No es volumen de búsqueda ni demanda. |

Durante la construcción GDELT estuvo limitado. Los datos actuales vienen de Google News RSS, Firecrawl, Hacker News, CoinGecko, Banco Mundial, Wikimedia y FRED.

## Límites

- **El worker corre en una laptop.** Todavía no es una Edge Function ni un Cron.
- **El LLM es local.** Las etiquetas y la síntesis usan el CLI `claude -p`. Los embeddings usan OpenAI.
- **Solo titulares.** La clasificación lee titulares, no el texto completo. Un titular solo suele quedar "undetermined".
- **La mesa de expertos es un solo modelo.** Tres voces simuladas no equivalen a tres revisores independientes.
- **"Hecho" no es verificado.** `fact` significa que lo reporta el medio. SignalMind no lo verificó.
- **Dominios distintos no son evidencia independiente.** Los embeddings miden la independencia entre piezas, pero todavía no agrupan por evento.
- **Alcance y propósito no se editan.** El selector de propósito y la edición del alcance no están construidos.
- **Un solo marco analítico.** Para tecnología y temas sociales no hay marcos propios. Existe un marco de mercado: oferta, demanda, expectativas y externas.
- **Sin historial de hipótesis.** Las hipótesis no se versionan entre corridas.
- **Sin cuentas.** Cualquiera puede leer los lentes y enviar una pregunta.
- **Sin motor bayesiano, sin simulaciones, sin MiroFish.**

## Estructura del repositorio

```
supabase/schema.sql                    tablas, vistas, funciones, RLS, Realtime
supabase/worker_auth.sql               verificación del token y políticas del worker
supabase/v2_premise_refresh.sql        premisa, insights, speaker, request_refresh
supabase/v3_pgvector_independence.sql  lens_independence y similar_items
worker/worker.mjs                      el pipeline
web/                                   tablero estático (index.html, config.js, pitch-es.mp3)
docs/                                  arquitectura, modelo de datos, hoja de ruta, demo
```

## Cierre

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. Por eso revisa la premisa antes de explicar causas, separa la promoción de la demanda y declara los límites de cada serie.
