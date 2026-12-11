# Hoja de ruta

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. Cada paso de esta hoja de ruta busca ese resultado: más evidencia verificable, menos suposiciones.

Ninguno de los pasos de abajo está construido. Están en orden de prioridad.

## Resumen

- **Primero la infraestructura.** El worker va a salir de la laptop.
- **Después la calidad de la evidencia.** Texto completo, series guardadas para ETF, liquidaciones y reservas, y mejores fuentes.
- **Luego el producto.** Cuentas, lentes privados y edición del alcance.
- **Al final el pronóstico.** El motor bayesiano y el laboratorio de escenarios solo van a llegar cuando se puedan justificar las verosimilitudes.

## Ya construido en la v4

- **Ciclo de inteligencia.** Cada vacío se puede investigar con un botón, con límites y costo registrado.
- **Versiones y "Qué cambió".** Cada corrida guarda una foto de la conclusión.
- **Línea de tiempo de eventos.** Los titulares de la misma historia se agrupan con embeddings.
- **Explorar.** Portada con tarjetas, filtro, Seguir y Compartir.

## Pasos pendientes

1. **Mover el worker a Supabase.** Edge Functions, Cron y Queues van a reemplazar la laptop. La llamada local a `claude -p` va a pasar a una API de LLM en la nube. Resultado: reintentos y un registro por mensaje de cola.
2. **Búsqueda híbrida.** Los embeddings de OpenAI ya llenan pgvector. Falta combinarlos con el texto completo de Postgres y agrupar las piezas por evento, para que la independencia deje de ser una medida de cercanía entre titulares. También se puede evaluar `gte-small` dentro de Supabase para quitar la dependencia de OpenAI.
3. **Texto completo con Firecrawl scrape.** El worker va a leer las URL más relevantes y clasificar desde el cuerpo del artículo. Esto debería reducir los tonos "undetermined".
4. **Conector de listados inmobiliarios.** El precio de oferta y el precio de cierre van a quedar en series separadas, y nunca se van a mezclar. Cada serie va a declarar su cobertura y su sesgo.
5. **Proveedor Firecrawl Alexandria Trends.** Va a aportar una serie de interés de búsqueda con unidad y método claros. Va a reemplazar a Google News RSS, cuyos términos permiten solo uso personal.
6. **Cuentas y lentes privados.** Supabase Auth, una columna de dueño, RLS por usuario y un alcance de worker por usuario en lugar de un token compartido. Hoy todo es público: no hay nada privado que proteger ni aislamiento por usuario. El límite de 20 preguntas por hora ya existe. Incluye el selector de propósito y la edición del alcance en la interfaz.
7. **Marcos analíticos por tipo de fenómeno.** Hoy existe un marco de mercado. Tecnología y temas sociales van a necesitar marcos propios. Las hipótesis también van a guardar su historial entre corridas.
8. **Motor bayesiano cualitativo a cuantitativo.** Solo cuando las verosimilitudes se puedan justificar con datos. Mientras tanto, la matriz apoya y contradice sigue sin porcentajes.
9. **Series guardadas para flujos de ETF, liquidaciones y reservas en exchanges.** Hoy estos datos llegan solo como hallazgos reportados por una búsqueda, "según la fuente". Cada uno va a necesitar un conector con fuente, unidad y método propios.
10. **Reintento individual de un conector fallido.** Hoy un fallo queda registrado y solo se repite con una corrida completa.
11. **Sentimiento por tipo de hablante en el gráfico.** El dato `speaker` ya existe. Falta mostrarlo.
12. **Historial de cada hipótesis.** Hoy cada versión guarda conteos por hipótesis. Falta el cambio de cada hipótesis a lo largo del tiempo.
13. **Presupuesto en dinero por corrida.** Hoy se cuentan llamadas y búsquedas, no dólares.
14. **Calibrar el umbral de eventos.** La distancia 0,25 es un valor inicial sin calibrar.
15. **Laboratorio de escenarios.** El usuario podrá cambiar supuestos y ver qué hipótesis sobreviven. Depende del paso 8 y de historial real de indicadores.
