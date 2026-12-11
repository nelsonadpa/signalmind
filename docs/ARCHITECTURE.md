# Arquitectura

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. La arquitectura sigue esa idea: el modelo etiqueta, Postgres calcula y la base de datos decide quién puede escribir.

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
| 5 | Fuerzas de mercado | Misma llamada que el 3 | `classifying` | Etiqueta fuerza (oferta, demanda, expectativas, externa), factor, tono y aspecto. |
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

Un titular es independiente cuando ningún titular anterior del mismo lente está más cerca que una distancia coseno de 0,25. La función `lens_independence` cuenta cuántas piezas con embedding son independientes. La función `similar_items` devuelve los vecinos de una pieza, es decir, la misma noticia contada por otros medios. Este conteo mejora la lectura de las fuerzas. No agrupa todavía por evento.

## Volver a investigar

La función `request_refresh(uuid)` (security definer) solo cambia un lente `ready` o `error` a `queued`, como máximo una vez cada 2 minutos. No puede editar conocimiento. El worker entonces corre en modo incremental: conserva la evidencia previa, clasifica solo las piezas sin relevancia etiquetada e informa cuántas son nuevas.

## Modelo de seguridad

- **La llave anon es pública** y viaja en `web/config.js`. La seguridad viene de Row Level Security, no de ocultar la llave.
- **El público lee** todas las tablas (política `read_all`).
- **El público solo inserta una pregunta.** La política `ask` exige `status = 'queued'` y todos los demás campos vacíos, incluidos `premise` e `insights`. El permiso de columna es `insert (question)`. La pregunta tiene entre 8 y 300 caracteres. El público no puede actualizar ni borrar `lenses`. La otra vía de escritura pública es `request_refresh`, que solo cambia el estado.
- **El worker escribe con un token aleatorio.** Lo envía en el encabezado HTTP `x-sm-worker`. La función `is_worker()` compara su SHA-256 con un hash guardado. La base nunca guarda el token. La política `worker_all` da acceso total a las filas solo si `is_worker()` es verdadera.
- **No hay llave `service_role`** fuera de Supabase. El worker usa la llave anon más el token.
- **Las vistas y funciones de lectura usan `security_invoker`,** así RLS se aplica al que consulta.
- **Los secretos viven en el Keychain de macOS:** `signalmind-supabase-url`, `signalmind-worker-token`, `firecrawl` y `openai`.
- **Inyección de prompts.** Preguntas y titulares entran a los prompts dentro de etiquetas y se marcan como datos no confiables. El LLM solo escribe etiquetas y texto. No usa herramientas ni accede a la base.

Brechas conocidas: no hay límite de frecuencia para insertar preguntas, y el token del worker es un solo secreto compartido. Las cuentas y los lentes privados están en la [hoja de ruta](ROADMAP.md).

## Tiempo real

El worker escribe filas mientras avanza. Supabase Realtime publica los cambios de `lenses`, `content_items`, `indicators` y `hypotheses`. El tablero se suscribe a un canal (`sm`) con `postgres_changes`. Ante un cambio del lente abierto, recarga sus datos con una pausa corta. Las piezas nuevas se resaltan y el estado sigue a `lenses.status`.

## Bucle del worker

El worker consulta cada 3 segundos los lentes con `status = 'queued'` y corre hasta 3 a la vez. Si una corrida falla, deja `status = 'error'` con una nota. `--refresh` vuelve a poner en cola todos los lentes `ready`. `--embed` llena los embeddings de los lentes existentes.

## Qué no existe todavía

- **Worker en la nube.** Corre en una laptop.
- **Pronóstico.** No hay motor bayesiano ni simulaciones.
- **Texto completo.** La clasificación lee titulares.
- **Agrupación por evento.** La independencia mide cercanía entre titulares, no eventos.
