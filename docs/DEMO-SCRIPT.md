# Guion de demo (3 minutos)

SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto. Esa frase abre y cierra la demo.

## Resumen

- **0:00 a 0:20.** El problema.
- **0:20 a 1:20.** Demo principal: Bitcoin, 30 días, global.
- **1:20 a 2:30.** Segundo lente: terrenos de playa en El Salvador, con el veredicto de la premisa y la memoria.
- **Opcional.** Cerrar un vacío con "Investigar este vacío" si hay tiempo.
- **2:30 a 3:00.** Qué es real y qué sigue.

## Preparación

- Abrir https://signalmind-swart.vercel.app.
- Dejar el worker corriendo.
- Abrir la portada Explorar. Tener listos dos lentes: Bitcoin a 30 días (global) y terrenos de playa en El Salvador.
- Opcional: abrir antes https://signalmind-swart.vercel.app/#about. Es la diapositiva "Sobre SignalMind". Su botón de reproducción cuenta la historia en español en pocos minutos, con la narración `web/pitch-es.mp3`.

## 0:00 a 0:20 Entender un mercado cuesta horas

"Entender qué está cambiando en un mercado cuesta horas. Hay que leer noticias, mirar gráficas en otras páginas y adivinar qué es un hecho y qué es publicidad. SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto."

## 0:20 a 1:20 Demo principal: Bitcoin, 30 días

1. Abrir el lente de Bitcoin. Señalar que la página abre con **La respuesta**, escrita solo con la evidencia guardada.
2. Mostrar el alcance: objeto, tipo financiero, alcance global, período de 30 días, unidad en USD.
3. Mostrar el indicador principal y pulsar los botones de 7, 30 y 90 días. Señalar las series reales: precio, volumen y capitalización (CoinGecko), tasas de la Fed (FRED) y vistas de Wikipedia. "Cada serie dice su fuente, su unidad y sus límites. El modelo no inventa ningún número."
3b. Señalar los círculos sobre el gráfico: son eventos, titulares que cuentan la misma historia. Hacer clic en uno: se ve el titular, la fuente y el valor 3 días antes, ese día y 3 días después. "Coincidir en fecha no prueba causa."
4. Mostrar el gráfico de comparación con índice 100: "Series con unidades distintas, en una sola escala."
5. Bajar a **Divergencias**: "Aquí el sistema señala dónde dos series se mueven en direcciones distintas, o donde la narrativa de los titulares no coincide con los datos. Son señales para investigar, no predicciones."
6. Mostrar las fuerzas: oferta, demanda observada, estructura de mercado, expectativas y externas. "Una promesa de un vendedor es expectativa, no demanda."
7. En "Lo que no sabemos", pulsar **Investigar este vacío** en "Flujos netos diarios por ETF de Bitcoin al contado". "El sistema planea búsquedas dirigidas, juzga si el vacío se cerró y actualiza la conclusión. Quedó resuelto con Farside y Coinglass como fuentes. Las cifras son 'según la fuente': no están verificadas y no son una serie guardada."
8. Abrir la tarjeta **Qué cambió** y comparar con la versión anterior.

## 1:20 a 2:30 Segundo lente: terrenos de playa en El Salvador

1. Abrir el lente y leer la pregunta: por qué suben los precios.
2. Momento clave, la **premisa**: "Preguntamos por qué suben los precios. El motor primero revisa si eso es cierto. Y responde: la subida no está confirmada por las fuentes recolectadas." Señalar el veredicto y su razón.
3. Explicar: "Lo que encontró son anuncios de proyectos y de inversión. Eso es promoción y expectativas, no un precio medido. Los indicadores del Banco Mundial son contexto nacional, no el mercado de la playa."
4. Abrir las hipótesis en competencia y el explorador de evidencia. Señalar el tipo de evidencia (hecho, promoción, rumor) y quién habla (vendedor, medio, autoridad).
5. Mostrar "lo que todavía no sabemos": los precios de cierre reales, no solo los de oferta.
6. Pulsar **Volver a investigar**: "El sistema tiene memoria. Conserva la evidencia anterior, clasifica solo lo nuevo y dice cuántas piezas nuevas encontró."

## 2:30 a 3:00 Qué es real y qué sigue

"Hoy es real: fuentes, series, premisa, clasificación y métricas en Postgres, con Realtime, RLS, funciones y pgvector de Supabase. Todavía no está: el worker corre en mi laptop con Claude local, y los flujos de ETF, las liquidaciones y las reservas en exchanges todavía no son series guardadas. Sigue: Edge Functions con Cron y Queues, texto completo, precios de inmuebles y cuentas privadas. Un límite honesto: 'hecho' significa que lo reporta el medio, no que lo verificamos. SignalMind no está hecho para darte la razón. Está hecho para ayudarte a descubrir qué es cierto."

## Si algo falla

- **"Investigar este vacío" responde `busy`, `limit` o `recent`.** Es un límite de costo: 3 en curso por investigación, 15 por hora, 20 minutos entre repeticiones. Elegir otro vacío o seguir el guion.
- **Una fuente no responde.** El lente termina como parcial y la interfaz muestra el fallo. Es parte del diseño.
- **"Volver a investigar" no responde.** Esperar 2 minutos. La función permite una corrida cada 2 minutos.
- **El worker tarda.** Quedarse en un lente ya listo y seguir el guion.
