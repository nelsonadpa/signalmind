# Roadmap

Priority order. Nothing below is built yet.

1. **Move the worker into Supabase.** Use Edge Functions, Cron and Queues. Replace the local `claude -p` call with an LLM API call. This removes the laptop and gives retries and a run log per queue message.
2. **Hybrid search (embeddings are done).** Embeddings now come from OpenAI in the worker; next step: Generate `gte-small` embeddings (384 dimensions) in an Edge Function. Fill the existing `embedding` column. Combine with full-text search. Use it to merge near-duplicate stories and to find evidence for a hypothesis.
3. **Full text with Firecrawl scrape.** Scrape the top relevant URLs. Classify from the article body, not only the headline. This should reduce the "undetermined" sentiment.
4. **Listings connector for real-estate asking prices.** Keep asking price and closed transaction price in separate series. Never mix them. Each series states its coverage and bias.
5. **Firecrawl Alexandria Trends provider.** Add a search-interest series with a clear unit and method. Replace Google News RSS, whose terms allow personal use only.
6. **Auth and private lenses.** Add Supabase Auth, an owner column, per-user RLS, rate limits on new lenses, and a per-user worker scope instead of one shared token.
7. **Qualitative-to-Bayesian hypothesis engine.** Build it only when likelihoods can be justified from data. Until then, keep the supports/contradicts matrix and show no probabilities.
8. **Scenario lab.** Let users change assumptions and see which hypotheses survive. It needs step 7 and real indicator history.
