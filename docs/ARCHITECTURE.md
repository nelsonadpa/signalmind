# Arquitectura

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. La arquitectura sigue esa idea: el modelo etiqueta y redacta, los números salen de las fuentes y de cálculos en SQL, en el worker y en el tablero, y la base de datos decide quién puede escribir.

## Resumen

- **Tres piezas.** Un tablero estático, un proyecto de Supabase y un script worker.
- **Ocho roles, un pipeline.** Los ocho roles de la especificación corren en una función, `runLens`, en `worker/worker.mjs`.
- **Seguridad en la base.** La llave anon es pública. RLS y un token con hash deciden quién escribe.
- **Tiempo real.** Supabase Realtime lleva cada cambio al tablero sin recargar.
- **Honestidad.** El worker corre en una laptop y el rol de Pronóstico no está construido.

```
Navegador (web/index.html) <--Realtime + REST--> Supabase (Postgres, RLS, Realtime) <--REST + x-sm-worker--> Worker (laptop)
                                                                                                                |
                                      LLM local (claude -p), OpenAI (embeddings) y APIs públicas de datos <-----+
```

## Los ocho roles en un pipeline

El campo `status` del lente muestra la etapa.

| # | Rol | Etapa en `worker.mjs` | Valor de `status` | Qué hace |
|---|---|---|---|---|
| 1 | Descubrimiento | Paso del plan (LLM) | `planning` | Convierte la pregunta en alcance (objeto, tipo, geografía, período, unidad, propósito), premisa, consultas, indicadores, tres hipótesis y datos faltantes. |
| 2 | Adquisición | Conectores | `acquiring` | Trae fuentes e indicadores. Normaliza, deduplica por URL y por título y guarda. |
| 3 | Clasificación | Paso de clasificación | `classifying` | Etiqueta cada titular: geografía, relevancia 0 a 3, tipo de evidencia, quién habla y entidades. |
| 4 | Evidencia | Misma llamada que el 3 | `classifying` | Marca si cada titular apoya o contradice cada hipótesis y escribe `hypothesis_evidence`. |
| 5 | Fuerzas de mercado | Misma llamada que el 3 | `classifying` | Etiqueta fuerza (oferta, demanda, estructura, expectativas, externa), factor, tono y aspecto. |
| 6 | Contrario | Misma llamada que el 3 | `classifying` | El prompt pide buscar evidencia en contra. Es una regla del prompt, no un agente aparte. |
| 7 | Pronóstico | No construido | ninguno | Solo existen las hipótesis en competencia y su prueba "qué lo confirmaría". No hay probabilidades ni simulaciones. |
| 8 | Síntesis | Último paso | `ready` | Revisa la premisa y escribe qué pasa, por qué podría pasar, qué dice la evidencia, qué no sabemos, qué investigar y las divergencias. |

Los roles 3 a 6 comparten una llamada al LLM por lote de hasta 45 titulares. El worker clasifica hasta 5 lotes por corrida.

## Del plan a la respuesta

Cada paso toma lo que dejó el anterior y entrega lo que necesita el siguiente.

1. **Alcance y premisa.** El plan devuelve un objeto `scope` y una `premise`, el hecho que la pregunta da por cierto. Si el fenómeno es global, las consultas van en inglés y buscan en todo el mundo. Si es local, se limitan a ese mercado.
2. **Adquisición.** Las fuentes corren en paralelo: Google News RSS (hasta 4 consultas), Firecrawl (las 2 primeras), Hacker News y GDELT. Los indicadores corren en segundo plano: CoinGecko (precio, volumen y capitalización, solo si el plan nombra una moneda), FRED (hasta 3 series), Wikimedia (hasta 3 artículos), Banco Mundial (hasta 4 indicadores) y la línea de tiempo de GDELT.
3. **Resiliencia.** Cada conector corre dentro de `safe()`. Un fallo se registra en `ingestion_runs.errors`, la corrida sigue y termina como `partial`. El tablero muestra esos fallos.
4. **Embeddings.** Después de guardar, el worker pide a OpenAI `text-embedding-3-small` con 384 dimensiones y llena `content_items.embedding`. Sin llave de OpenAI, este paso se omite.
5. **Clasificación.** El clasificador recibe el lugar de la pregunta. Si un titular trata de otro lugar (`geo: false`), la relevancia queda en 0 y el titular no cuenta.
6. **Normalización.** Un paso de código, no del LLM, une factores que difieren solo en tildes, mayúsculas o plural.
7. **Síntesis.** El LLM revisa primero la premisa con cinco veredictos y luego escribe la respuesta. Usa solo las etiquetas guardadas, la lista de indicadores y las métricas de Postgres. Guarda `premise` e `insights` en el lente.

### Veredictos de la premisa

- **`confirmed`.** Una serie guardada o un titular que reporta una medición lo muestra de forma directa.
- **`partial`.** Hay evidencia medida, con vacíos.
- **`reported`.** Las fuentes lo dicen, pero nada lo mide. Las noticias de proyectos o de promoción no confirman un cambio de precio.
- **`insufficient`.** Las fuentes recolectadas no permiten saberlo.
- **`contradicted`.** La evidencia medida muestra lo contrario.
- **`none`.** La pregunta no asume nada.

Los indicadores nacionales anuales son contexto. Nunca confirman la premisa de un mercado local.

### Expectativas no son demanda

El tipo de evidencia `promotion` y la fuerza `expectations` recogen la promesa de un vendedor. La fuerza `demand` queda solo para conducta observada de compradores: compras, ventas, visitas, reservas o entradas medidas.

### Independencia

Un titular es independiente cuando ningún titular anterior del mismo lente está más cerca que una distancia coseno de 0,25. La función `lens_independence` cuenta cuántas piezas con embedding son independientes. La función `similar_items` existe en la base, pero el tablero no la usa. Devuelve los vecinos de una pieza, es decir, la misma noticia contada por otros medios. Este conteo mejora la lectura de las fuerzas. No agrupa todavía por evento.

## Ciclo de inteligencia: investigar un vacío

El ciclo convierte un "no sabemos" en una búsqueda dirigida. Cada paso toma lo que dejó el anterior.

1. **Pedido.** El botón "Investigar este vacío" llama a `request_gap(p_lens, p_gap)`. La función valida que el texto esté en `open_questions` del lente y que el lente esté `ready` o `error`. Aplica tres límites: 3 vacíos en curso por lente, 15 por hora en total y 20 minutos entre repeticiones del mismo vacío. Si todo pasa, inserta una fila en `gap_requests`. Responde `ok`, `invalid`, `busy`, `limit` o `recent`.
2. **Plan.** El worker toma hasta 2 vacíos a la vez. El LLM planea 2 o 3 consultas que busquen datos primarios o la fuente oficial.
3. **Búsqueda.** Firecrawl y Google News (y FRED si aplica) traen resultados. El worker guarda las piezas en `content_items` con `gap_id` y `snippet`.
4. **Juicio.** El LLM decide si el vacío quedó `resolved`, `partial` o `unresolved`, con un hallazgo y hasta 3 fuentes. Las cifras se citan "según la fuente".
5. **Costo.** El worker guarda en `gap_requests.usage` las búsquedas, las llamadas al modelo y las piezas nuevas.
6. **Actualización.** El worker dispara una corrida incremental. La síntesis recibe los hallazgos de los vacíos investigados y dice qué cambiaron.

Los hallazgos son datos reportados y no verificados. No se guardan como serie en `indicators`.

## Versiones y qué cambió

Al final de cada corrida, la función `snapshot` inserta una fila en `lens_versions` con la premisa, la síntesis, las señales, los vacíos, los conteos por hipótesis y el último valor de cada indicador. El campo `trigger` dice por qué se hizo: `first`, `refresh`, `gap` o `seed`. La tarjeta "Qué cambió" compara la versión actual con cualquier versión anterior. Las versiones guardan conteos por hipótesis. No guardan todavía el historial de cada hipótesis.

## Eventos

La función `lens_events` agrupa titulares de relevancia 2 o más que cuentan la misma historia. Dos titulares son la misma historia si la distancia coseno entre sus embeddings es menor que 0,25. El titular más antiguo del grupo lo encabeza, y `outlets` cuenta los dominios distintos. El umbral no está calibrado. El gráfico del indicador principal muestra los eventos como círculos. Al hacer clic, el tablero muestra el titular, la fuente y el valor del indicador 3 días antes, ese día y 3 días después. Coincidir en fecha no prueba causa.

## Explorar

La portada (`#explorar`) lee `lenses` y arma una tarjeta por investigación. "Seguir" se guarda en el navegador (no hay cuentas) y "Compartir" copia el enlace.

## Volver a investigar

La función `request_refresh(uuid)` (security definer) ahora devuelve un booleano que dice si aceptó el pedido. Solo cambia un lente `ready` o `error` a `queued`, como máximo una vez cada 2 minutos. No puede editar conocimiento. El worker entonces corre en modo incremental: conserva la evidencia previa, clasifica solo las piezas sin relevancia etiquetada e informa cuántas son nuevas.

## Modelo de seguridad

- **La llave anon es pública** y viaja en `web/config.js`. La seguridad viene de Row Level Security, no de ocultar la llave.
- **El público lee** todas las tablas (política `read_all`).
- **El público solo inserta una pregunta, y con tope.** El disparador `limit_lens_inserts` rechaza la pregunta número 21 de una hora, porque cada pregunta gasta búsquedas y llamadas al modelo. La política `ask` exige `status = 'queued'` y todos los demás campos vacíos, incluidos `premise` e `insights`. El permiso de columna es `insert (question)`. La pregunta tiene entre 8 y 300 caracteres. El público no puede actualizar ni borrar `lenses`. La otra vía de escritura pública es `request_refresh`, que solo cambia el estado.
- **El worker escribe con un token aleatorio.** Lo envía en el encabezado HTTP `x-sm-worker`. La función `is_worker()` compara su SHA-256 con un hash guardado. La base nunca guarda el token. La política `worker_all` da acceso total a las filas solo si `is_worker()` es verdadera.
- **No hay llave `service_role`** fuera de Supabase. El worker usa la llave anon más el token.
- **Las vistas y funciones de lectura usan `security_invoker`,** así RLS se aplica al que consulta.
- **Los secretos viven en el Keychain de macOS:** `signalmind-supabase-url`, `signalmind-worker-token`, `firecrawl` y `openai`.
- **Inyección de prompts.** Preguntas y titulares entran a los prompts dentro de etiquetas y se marcan como datos no confiables. El LLM solo escribe etiquetas y texto. No usa herramientas ni accede a la base.

Brechas conocidas: el token del worker es un solo secreto compartido, no hay cuentas y no hay aislamiento por usuario. Todo es público, así que hoy no existe nada privado que proteger. Las cuentas y los lentes privados están en la [hoja de ruta](ROADMAP.md).

## Tiempo real

El worker escribe filas mientras avanza. Supabase Realtime publica los cambios de `lenses`, `content_items`, `indicators`, `hypotheses`, `gap_requests` y `lens_versions`. El tablero se suscribe a un canal (`sm`) con `postgres_changes`. Un temporizador refresca los estados si Realtime pierde un evento. Ante un cambio del lente abierto, recarga sus datos con una pausa corta. Las piezas nuevas se resaltan y el estado sigue a `lenses.status`.

## Bucle del worker

El worker consulta cada 3 segundos los lentes con `status = 'queued'` y corre como máximo 2 investigaciones y 2 vacíos a la vez, con un tope de 30 corridas por hora. Si se llena la cola, deja el lente en `queued` con una nota. Si una corrida falla, deja `status = 'error'` con una nota. `--refresh` vuelve a poner en cola todos los lentes `ready`. `--embed` llena los embeddings de los lentes existentes.

## Qué no existe todavía

- **Worker en la nube.** Corre en una laptop.
- **Pronóstico.** No hay motor bayesiano ni simulaciones.
- **Texto completo.** La clasificación lee titulares.
- **Agrupación por evento.** La independencia mide cercanía entre titulares, no eventos.
