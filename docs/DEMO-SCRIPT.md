# Guion de demo (3 minutos, en español)

Preparación: abrir https://signalmind-swart.vercel.app. Dejar el worker corriendo. Tener listos los lenses de Bitcoin y de terrenos de playa en El Salvador.

## 0:00 a 0:20 — El problema (20 s)
"Para entender hacia dónde va un mercado hay que leer cientos de noticias, mirar gráficas en otras páginas y adivinar qué es hecho y qué es rumor. Cada persona lo hace a mano y nadie guarda la evidencia. SignalMind convierte una pregunta en un tablero de inteligencia que se actualiza solo."

## 0:20 a 1:20 — Una pregunta nueva, en vivo (60 s)
1. Escribir una pregunta nueva en la caja "New intelligence lens". Ejemplo: "¿Qué fuerzas mueven el turismo de surf en El Salvador?"
2. Pulsar el botón. Señalar el estado que cambia solo: planificando, recolectando, clasificando.
3. Decir: "El worker convierte la pregunta en una estrategia de investigación y tres hipótesis que compiten. Busca fuentes reales: Firecrawl, GDELT, Google News y Hacker News. Baja indicadores reales: Banco Mundial, Wikipedia y CoinGecko."
4. Mostrar cómo aparecen titulares y series sin recargar la página: "Esto es Supabase Realtime."

## 1:20 a 2:20 — Fuerzas, hipótesis y evidencia (60 s)
Cambiar a un lens ya listo.
1. **Bitcoin.** Mostrar el precio de CoinGecko y el gráfico de atención. "El precio y la atención son series reales con fuente, unidad y límites. Las puedo ver abajo, en Fuentes y metodología."
2. **Fuerzas del mercado.** Mostrar las tres columnas: oferta, demanda y externas. "Cada barra cuenta piezas independientes por factor, no titulares repetidos."
3. **Terrenos de playa.** Abrir las hipótesis en competencia. "Tres explicaciones. Cada titular apoya o contradice cada una. No hay porcentajes inventados."
4. Pulsar una hipótesis y abrir el explorador de evidencia: "Cada pieza dice si es un hecho, una afirmación, una inferencia o un rumor, y enlaza a la fuente."
5. Mostrar "Lo que todavía no sabemos": "El sistema dice qué datos le faltan."

## 2:20 a 2:40 — Qué es real y qué sigue (20 s)
"Hoy es real: fuentes, indicadores, clasificación, métricas en Postgres y tablero en vivo, todo en Supabase. Aún no está: el worker corre en mi laptop y usa Claude local. Sigue: Edge Functions con Cron, embeddings, texto completo, precios de inmuebles y cuentas privadas. El modelo nunca genera números. Cada cifra viene de una fuente."

## Si algo falla
- Si una fuente no responde, el lens termina como parcial y lo dice. Eso también es parte del diseño.
- Si el worker tarda, volver a un lens ya listo y seguir con el guion.
