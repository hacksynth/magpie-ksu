# magpie on Render (free)

Wraps the official `ghcr.io/yetone/magpie` image. Render's free tier has no disk,
so `start.sh` rebuilds providers and the gateway key from env vars on each boot.

Env: `MAGPIE_GATEWAY_KEY` (required, must not start with `sk-magpie-`),
`GEMINI_API_KEY`, `OPENROUTER_API_KEY`, `GROQ_API_KEY` (optional), `PORT` (default 3425).

Clients: base URL `https://<service>.onrender.com/v1`, `Authorization: Bearer $MAGPIE_GATEWAY_KEY`.
