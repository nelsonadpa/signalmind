# Guion de demo (3 minutos, en español)

Preparación: abrir https://signalmind-swart.vercel.app. Dejar el worker corriendo. Tener listos dos lenses: **Bitcoin, últimos 30 días (global)** y **terrenos de playa en El Salvador**.

## 0:00 a 0:20 — El problema (20 s)
"Entender qué está cambiando en un mercado cuesta horas: leer noticias, mirar gráficas en otras páginas y adivinar qué es un hecho y qué es publicidad. SignalMind no está hecho para darte la razón. Está hecho para ayudarte a encontrar qué es verdad."

## 0:20 a 1:20 — Demo principal: Bitcoin, 30 días (60 s)
1. Abrir el lens de Bitcoin. Mostrar el alcance arriba: objeto, tipo financiero, alcance global, período de 30 días, unidad en USD.
2. Mostrar las series reales: precio, volumen y capitalización de mercado (CoinGecko), tasas de la Fed (FRED) y vistas de Wikipedia. "Cada serie dice su fuente, su unidad y sus límites. El modelo no inventa ningún número."
3. Mostrar el gráfico de comparación con índice 100: "Series con unidades distintas, en una sola escala, desde el primer día del período."
4. Bajar a **Divergencias**: "Aquí el sistema señala dónde dos series se mueven en direcciones distintas, o donde la narrativa de los titulares no coincide con los datos. Son señales para investigar, no predicciones."
5. Mostrar las fuerzas: oferta, demanda, expectativas y externas. "Una promesa de un vendedor es expectativa, no demanda."

## 1:20 a 2:30 — Segundo lens: terrenos de playa en El Salvador (70 s)
1. Abrir el lens. Leer la pregunta: por qué suben los precios.
2. Momento clave, la **premisa**: "Preguntamos por qué suben los precios. El motor primero revisa si es cierto. Y dice: la subida no está confirmada por las fuentes recolectadas." Señalar el veredicto y la razón.
3. Explicar: "Lo que encontró son anuncios de proyectos e inversión. Eso es promoción y expectativas, no un precio medido. Los indicadores del Banco Mundial son contexto nacional, no el mercado de la playa."
4. Mostrar las hipótesis en competencia y el explorador de evidencia: tipo de evidencia (hecho, promoción, rumor) y quién habla (vendedor, medio, autoridad).
5. Mostrar "Lo que todavía no sabemos": precios de cierre reales, no solo precios de oferta.
6. Pulsar **Volver a investigar**: "El sistema tiene memoria. Conserva la evidencia anterior, clasifica solo lo nuevo y dice cuántas piezas nuevas encontró."

## 2:30 a 3:00 — Qué es real y qué sigue (30 s)
"Hoy es real: fuentes, series, premisa, clasificación y métricas en Postgres, con Realtime, RLS, pgvector y funciones de Supabase. Aún no está: el worker corre en mi laptop con Claude local. Sigue: Edge Functions con Cron y Queues, embeddings con pgvector, texto completo, precios de inmuebles y cuentas privadas. Y un límite honesto: 'hecho' significa que lo reporta el medio, no que lo verificamos."

## Si algo falla
- Si una fuente no responde, el lens termina como parcial y la interfaz muestra el fallo. Eso es parte del diseño.
- Si "Volver a investigar" no responde, esperar dos minutos: la función limita una corrida cada dos minutos.
- Si el worker tarda, quedarse en un lens ya listo y seguir con el guion.
