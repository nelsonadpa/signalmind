# Hoja de ruta

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. Cada paso de esta hoja de ruta busca ese resultado: más evidencia verificable, menos suposiciones.

Ninguno de los pasos de abajo está construido. Están en orden de prioridad.

## Resumen

- **Primero la infraestructura.** El worker va a salir de la laptop.
- **Después la calidad de la evidencia.** Texto completo, agrupación por evento y mejores fuentes.
- **Luego el producto.** Cuentas, lentes privados y edición del alcance.
- **Al final el pronóstico.** El motor bayesiano y el laboratorio de escenarios solo van a llegar cuando se puedan justificar las verosimilitudes.

## Pasos

1. **Mover el worker a Supabase.** Edge Functions, Cron y Queues van a reemplazar la laptop. La llamada local a `claude -p` va a pasar a una API de LLM en la nube. Resultado: reintentos y un registro por mensaje de cola.
2. **Búsqueda híbrida.** Los embeddings de OpenAI ya llenan pgvector. Falta combinarlos con el texto completo de Postgres y agrupar las piezas por evento, para que la independencia deje de ser una medida de cercanía entre titulares. También se puede evaluar `gte-small` dentro de Supabase para quitar la dependencia de OpenAI.
3. **Texto completo con Firecrawl scrape.** El worker va a leer las URL más relevantes y clasificar desde el cuerpo del artículo. Esto debería reducir los tonos "undetermined".
4. **Conector de listados inmobiliarios.** El precio de oferta y el precio de cierre van a quedar en series separadas, y nunca se van a mezclar. Cada serie va a declarar su cobertura y su sesgo.
5. **Proveedor Firecrawl Alexandria Trends.** Va a aportar una serie de interés de búsqueda con unidad y método claros. Va a reemplazar a Google News RSS, cuyos términos permiten solo uso personal.
6. **Cuentas y lentes privados.** Supabase Auth, una columna de dueño, RLS por usuario, límite de frecuencia para preguntas y un alcance de worker por usuario en lugar de un token compartido. Incluye el selector de propósito y la edición del alcance en la interfaz.
7. **Marcos analíticos por tipo de fenómeno.** Hoy existe un marco de mercado. Tecnología y temas sociales van a necesitar marcos propios. Las hipótesis también van a guardar su historial entre corridas.
8. **Motor bayesiano cualitativo a cuantitativo.** Solo cuando las verosimilitudes se puedan justificar con datos. Mientras tanto, la matriz apoya y contradice sigue sin porcentajes.
9. **Laboratorio de escenarios.** El usuario podrá cambiar supuestos y ver qué hipótesis sobreviven. Depende del paso 8 y de historial real de indicadores.
