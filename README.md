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
- **Qué ves.** Una portada "Explorar" con todas las investigaciones y, dentro de cada una, un tablero que abre con "La respuesta" y se actualiza en vivo con Supabase Realtime.
- **Cómo aprende.** Cada vacío de "Lo que no sabemos" tiene un botón "Investigar este vacío". SignalMind busca, juzga si el vacío se cerró y actualiza la conclusión. Cada corrida guarda una versión para comparar qué cambió.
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
  Y --> V[(lens_versions)]
  G[Investigar este vacío] -->|request_gap| R[(gap_requests)]
  R --> W
  L & C & I & H -->|Supabase Realtime| UI[Tablero]
```

El modelo etiqueta y redacta; no produce datos. Los números salen de las fuentes, de SQL (`lens_trend`, `lens_independence`) y de cálculos simples en el worker y en el tablero. Esa división gobierna todo el diseño.

## Explorar: la portada

La portada (`#explorar`) muestra una tarjeta por investigación. Cada tarjeta trae categoría, geografía, conclusión, veredicto de la premisa, un minigráfico del indicador de precio (si existe) y la fecha. Un filtro permite elegir por categoría.

- **Seguir.** Marca una investigación como seguida. La marca se guarda en el navegador, no en una cuenta.
- **Compartir.** Copia el enlace de la investigación.

## Qué ves en el tablero

- **La respuesta.** La síntesis abre la página. Usa solo la evidencia guardada. Las fuerzas son candidatas, no causas probadas.
- **Qué cambió.** Una tarjeta compara la versión actual de la conclusión con cualquier versión anterior: premisa, síntesis, señales, vacíos, conteos por hipótesis y último valor de cada indicador.
- **Mesa de tres expertos.** Antes de escribir la respuesta, el modelo simula un debate entre tres expertos con posturas distintas; uno siempre es un escéptico que audita la evidencia. El tablero muestra sus posturas, dónde no están de acuerdo y en qué coinciden. Es un debate simulado por un solo modelo, no una verificación independiente.
- **Alcance.** Objeto, tipo de fenómeno, geografía, período, unidad y propósito, derivados de tu pregunta.
- **Premisa.** Un veredicto sobre el hecho que la pregunta da por cierto.
- **Indicador principal.** Un gráfico con botones de 7, 30 y 90 días. Los círculos sobre el gráfico son eventos: titulares que cuentan la misma historia. Al hacer clic se ve el titular, la fuente y el valor del indicador 3 días antes, ese día y 3 días después. Coincidir en fecha no prueba causa.
- **Comparación.** Un gráfico con índice 100 que pone series de unidades distintas en una sola escala.
- **Divergencias.** Señales donde dos series se mueven distinto o donde la narrativa no coincide con los datos.
- **Fuerzas.** Oferta, demanda observada, estructura de mercado, expectativas y externas, con conteo de titulares y de dominios por factor. El conteo se hace en el tablero. Mide cuánto se habla de cada fuerza, no cuánto pesa.
- **Hipótesis en competencia.** Cada titular apoya o contradice cada hipótesis, sin porcentajes inventados.
- **Explorador de evidencia.** Tipo de evidencia, quién habla, fuerza, tono y fuente de cada pieza.
- **Fuentes y metodología.** Cada serie declara fuente, unidad, cobertura, método y límites.
- **Lo que no sabemos.** Cada vacío lleva un botón "Investigar este vacío" y, si ya se investigó, su estado y su hallazgo.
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

## Novedades de la v4: inteligencia continua

- **Ciclo de inteligencia.** La función SQL `request_gap` acepta solo un texto que la propia investigación listó como vacío. Aplica tres límites: 3 vacíos en curso por investigación, 15 por hora en total y 20 minutos entre repeticiones del mismo vacío. Devuelve `ok`, `invalid`, `busy`, `limit` o `recent`.
- **Búsqueda dirigida.** El worker planea 2 o 3 búsquedas (Firecrawl, Google News y, si aplica, FRED), guarda las piezas con `gap_id` y el fragmento de página (`snippet`), y juzga si el vacío quedó `resolved`, `partial` o `unresolved`, con un hallazgo y hasta 3 fuentes.
- **Costo registrado.** Cada vacío guarda cuántas búsquedas, llamadas al modelo y piezas nuevas gastó. Se cuentan llamadas, no dólares.
- **Corrida incremental.** Al terminar un vacío, el worker dispara una corrida incremental que actualiza la conclusión.
- **Ejemplo verificado.** El vacío "Flujos netos diarios por ETF de Bitcoin al contado" quedó resuelto con Farside y Coinglass como fuentes. Las cifras son "según la fuente", no están verificadas y no se convierten en una serie guardada.
- **Versiones.** La tabla `lens_versions` guarda, en cada corrida, la premisa, la síntesis, las señales, los vacíos, los conteos por hipótesis y el último valor de cada indicador.
- **Línea de tiempo de eventos.** La función `lens_events` agrupa titulares que cuentan la misma historia: distancia de embeddings menor que 0,25. Ese umbral no está calibrado.
- **Explorar.** Nueva portada con tarjetas, filtro por categoría, Seguir y Compartir.
- **Fuerza `structure`.** Apalancamiento, liquidaciones y posicionamiento en derivados quedan separados de oferta y demanda.
- **Tasas en puntos básicos.** Las divergencias expresan los cambios de tasas en puntos básicos.
- **Mesa de expertos rotulada.** El tablero la marca como análisis generado por IA.
- **Fragmento de página.** El clasificador lee el `snippet` de Firecrawl además del titular.
- **Respaldo de estados.** Un temporizador refresca los estados si Realtime pierde un evento.
- **`request_refresh` informa.** Ahora devuelve si aceptó el pedido.
- **Fuentes nuevas para Bitcoin, sin llave.** Tasa de financiamiento (OKX, una sola bolsa, unos 33 días), interés abierto (Bybit, una sola bolsa), volumen en cadena estimado (Blockchain.com) y tasa objetivo de la Fed (FRED `DFEDTARU`). Binance no respondió desde la red del evento.
- **Límites de costo y abuso.** El disparador `limit_lens_inserts` permite como máximo 20 preguntas públicas nuevas por hora. El worker corre como máximo 2 investigaciones y 2 vacíos a la vez, y 30 corridas por hora. Las tablas nuevas tienen RLS.
- **Pruebas hechas con la llave pública.** Un vacío inventado devuelve `invalid`. Insertar directo en `gap_requests` falla por RLS. Editar una conclusión no cambia nada.

## Funciones de Supabase: usadas hoy y pendientes

| Función | Estado | Uso |
|---|---|---|
| Postgres | **Usada** | Tablas, columnas generadas (`url_hash`, `title_key`, `fts`) y restricciones únicas para deduplicar |
| Row Level Security | **Usada** | El público lee y pregunta. El worker escribe con un token cuyo hash está en la base. Las tablas nuevas de la v4 también la tienen. |
| Realtime | **Usada** | `postgres_changes` en `lenses`, `content_items`, `indicators`, `hypotheses`, `gap_requests` y `lens_versions` |
| Funciones SQL | **Usada** | La app llama `lens_trend`, `lens_independence`, `lens_events`, `request_refresh` y `request_gap`. El worker y las políticas usan `is_worker`. El disparador `limit_lens_inserts` limita las preguntas nuevas. |
| Funciones y vistas creadas, sin uso en la app | Creadas | `search_lens` (texto completo), `similar_items` y las vistas `v_mentions_daily` y `v_forces`. Existen en la base; el tablero todavía no las llama. |
| Data API | **Usada** | PostgREST para tablas y RPC para funciones |
| pgvector | **Usada** | Columna `embedding vector(384)` llena por el worker. Sirve para estimar cuántas historias son independientes y para agrupar eventos. El umbral de similitud (0,25) no está calibrado. |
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
| Ciclo de inteligencia: investigar un vacío, juzgar si se cerró y actualizar la conclusión | Real. Verificado en producción. |
| Versiones de la conclusión y tarjeta "Qué cambió" | Real |
| Línea de tiempo de eventos con embeddings | Real. Umbral sin calibrar. |
| Página Explorar, con Seguir y Compartir | Real. "Seguir" vive en el navegador. |
| Fuentes: Firecrawl Search v2, Google News RSS, Hacker News | Real |
| GDELT (artículos y volumen diario) | Conector construido. **Sin datos hoy:** GDELT rechazó las consultas durante el evento. |
| Indicadores: CoinGecko (precio, volumen, capitalización), FRED, Banco Mundial, Wikimedia | Real |
| Series de Bitcoin: financiamiento (OKX), interés abierto (Bybit), volumen en cadena (Blockchain.com) | Real. Una sola bolsa por serie. |
| ETF, liquidaciones y reservas en exchanges | Solo hallazgos reportados por búsqueda. **No son series guardadas.** |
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

1. En el editor SQL de Supabase, corré en orden `supabase/schema.sql`, `supabase/worker_auth.sql`, `supabase/v2_premise_refresh.sql`, `supabase/v3_pgvector_independence.sql` y `supabase/v4_continuous_intelligence.sql`.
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
| OKX, Bybit | Tasa de financiamiento (OKX) e interés abierto (Bybit) de Bitcoin | Cada serie viene de una sola bolsa. No representa todo el mercado. La tasa cubre unos 33 días. |
| Blockchain.com | Volumen en cadena estimado de Bitcoin | Es una estimación. |
| CoinGecko | Precio, volumen y capitalización cripto | Cotización agregada. El volumen que reportan los exchanges puede incluir operaciones simuladas. |
| FRED (Fed de St. Louis) | Series macro y de tasas, incluida la tasa objetivo (`DFEDTARU`) | Centrada en EE. UU. Es contexto, no el mercado específico. |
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
- **Historial de hipótesis incompleto.** Cada versión guarda los conteos por hipótesis. No existe todavía un historial de cómo cambió cada hipótesis en el tiempo.
- **Hallazgos de vacíos no verificados.** Las cifras de una investigación de vacío son "según la fuente". No se convierten en series guardadas, así que ETF, liquidaciones y reservas en exchanges no tienen serie.
- **Un conector fallido no se reintenta solo.** No hay reintento individual.
- **El sentimiento no se separa por tipo de hablante en el gráfico.** El dato existe; el gráfico no lo usa.
- **Los eventos usan un umbral sin calibrar.** Agrupar con distancia 0,25 puede unir historias distintas o separar la misma.
- **Costo en llamadas, no en dólares.** No hay presupuesto en dinero por corrida.
- **Sin cuentas ni aislamiento por usuario.** Todo es público, así que no hay nada privado que proteger. Tampoco hay lentes privados. "Seguir" se guarda en el navegador.
- **Sin motor bayesiano, sin simulaciones, sin MiroFish.**

## Estructura del repositorio

```
supabase/schema.sql                    tablas, vistas, funciones, RLS, Realtime
supabase/worker_auth.sql               verificación del token y políticas del worker
supabase/v2_premise_refresh.sql        premisa, insights, speaker, request_refresh
supabase/v3_pgvector_independence.sql  lens_independence y similar_items
supabase/v4_continuous_intelligence.sql lens_versions, gap_requests, request_gap, lens_events, limit_lens_inserts
worker/worker.mjs                      el pipeline
web/                                   tablero estático (index.html, config.js, pitch-es.mp3)
docs/                                  arquitectura, modelo de datos, hoja de ruta, demo
```

## Cierre

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. Por eso revisa la premisa antes de explicar causas, separa la promoción de la demanda y declara los límites de cada serie.

## Preguntas tipo mercado de predicción (v5)

SignalMind toma el formato de un mercado de predicción y cambia la apuesta por evidencia.

- **Respuesta más probable.** El sistema reescribe la pregunta como una pregunta cerrada de sí o no y muestra una probabilidad. El cálculo parte de 50 %, promedia la estimación de tres perspectivas simuladas por IA y se acerca a 50 % cuando la evidencia es débil. Es una estimación sin calibrar. No es una medición ni un pronóstico.
- **Preguntas abiertas.** Cuando la pregunta no se reduce a sí o no, el sistema muestra de dos a cuatro respuestas posibles, cada una con su probabilidad.
- **Voto del público.** Cada navegador vota sí o no una vez por pregunta. El voto es una referencia y no cambia la respuesta basada en fuentes.
- **Seguidores.** Cada pregunta muestra cuántos navegadores la siguen. Explorar muestra "Lo más seguido".
- **Sin preguntas repetidas.** Al escribir, la página muestra las preguntas parecidas que ya existen. La comparación es por palabras y solo ocurre en la página; el servidor todavía no la impone.
- **Fuentes propuestas.** Cualquier persona propone un enlace para una pregunta. Firecrawl lee la página, el sistema la guarda como contenido no confiable y la clasifica en la siguiente corrida.

Límites: los votos y los seguidores son anónimos, sin cuentas, y una persona con varios navegadores puede votar varias veces. SQL: `supabase/v5_followers.sql`.
