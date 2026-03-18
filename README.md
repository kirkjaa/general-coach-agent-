# Coach Agent Template

A configurable AI coaching chatbot template built with Next.js, ChromaDB (RAG), and multi-LLM provider support. Create your own domain-specific AI coach by customizing the configuration and knowledge base.

## Features

- **Configurable Coach Identity**: Define your coach's name, persona, expertise, and behavior via JSON config
- **RAG Knowledge Base**: Add your domain-specific documents to the knowledge base for accurate retrieval
- **Web Search**: Time-sensitive queries are augmented with live web search results
- **Multi-LLM Support**: OpenAI, Azure OpenAI, OpenRouter, and Google Gemini
- **Streaming Responses**: Real-time token streaming via Vercel AI SDK
- **Multilingual**: Detects and responds in the user's language (TH, EN, ZH, JA, KO)
- **Safety Guardrails**: Configurable safety rules for your domain
- **Public REST API**: Non-streaming and streaming (SSE) endpoints for external integrations
- **Embeddable**: Standalone `/embed` page designed for iframe integration
- **Multi-User Ready**: Browser-local chat history — each user gets isolated sessions

## Quick Start

### 1. Clone and Configure

```bash
git clone https://github.com/your-org/coach-agent-template.git
cd coach-agent-template

# Copy environment template
cp .env.example .env
# Edit .env with your API keys
```

### 2. Customize Your Coach

Edit `config/coach.sample.json` to define your coach:

```json
{
  "version": "1.0.0",
  "identity": {
    "name": "FitCoach",
    "persona": "expert fitness and wellness coach",
    "createdBy": "Your Organization",
    "gender": "neutral",
    "defaultLanguage": "en"
  },
  "expertise": {
    "domain": "Fitness & Wellness",
    "areas": [
      {
        "id": "training",
        "name": "Training Programs",
        "description": "Workout routines, exercise techniques, and program design"
      },
      {
        "id": "nutrition",
        "name": "Nutrition",
        "description": "Meal planning, macros, and dietary guidance"
      }
    ],
    "terminology": []
  },
  "webSearch": {
    "enabled": true,
    "queryPrefix": "fitness",
    "timeSensitivePatterns": ["latest", "recent", "current", "news"]
  }
}
```

### 3. Add Your Knowledge Base

Add markdown files to `docs/knowledge/`:

```
docs/knowledge/
├── 01-getting-started.md
├── 02-exercises.md
├── 03-nutrition.md
└── README.md
```

### 4. Deploy

```bash
chmod +x deploy.sh
./deploy.sh deploy
```

The app will be available at `http://localhost:3003`.

## Configuration Guide

### Coach Config (`config/coach.sample.json`)

| Section | Purpose |
|---------|---------|
| `identity` | Coach name, persona, creator, gender (for pronouns), default language |
| `expertise` | Domain name, expertise areas, terminology glossary |
| `safety` | Enable/disable safety rules, define triggers and instructions |
| `webSearch` | Enable/disable, query prefix, time-sensitive patterns |
| `behavior` | Opening greeting, prohibited behaviors |
| `localStorage` | Key prefix for browser storage |

### Environment Variables

| Variable | Description |
|----------|-------------|
| `COACH_CONFIG_PATH` | Path to coach config JSON (default: `./config/coach.sample.json`) |
| `SERVICE_PROVIDER` | LLM provider: `gemini`, `openai`, `azure_openai`, `openrouter` |
| `GOOGLE_API_KEY` | Google Gemini API key |
| `CHROMA_COLLECTION_NAME` | ChromaDB collection name (default: `coach_knowledge`) |
| `DOCUMENTS_FOLDER` | Path to knowledge documents (default: `docs/knowledge`) |

See `.env.example` for all options.

## deploy.sh Commands

| Command | Description |
|---------|-------------|
| `./deploy.sh deploy` | Full deployment: build, start ChromaDB, seed documents, start frontend |
| `./deploy.sh seed` | Re-embed documents into ChromaDB (run after adding/editing docs) |
| `./deploy.sh build` | Build Docker images without starting services |
| `./deploy.sh rebuild` | Stop, rebuild from scratch (no cache), and redeploy |
| `./deploy.sh backup` | Export ChromaDB data, docs, config, and .env to timestamped backup |
| `./deploy.sh restore <file>` | Restore from a backup archive |

## Public REST API

### Authentication

If `V1_API_KEY` is set in `.env`, include the header:
```
X-API-Key: your-api-key-here
```

### POST /api/v1/chat — Non-Streaming

```bash
curl -X POST http://localhost:3003/api/v1/chat \
  -H "Content-Type: application/json" \
  -d '{"message": "How do I get started?"}'
```

### POST /api/v1/chat/stream — Streaming (SSE)

Returns Server-Sent Events stream of text chunks.

## Iframe Embedding

```html
<iframe
  src="http://localhost:3003/embed"
  width="100%"
  height="600"
  style="border: none; border-radius: 15px;"
  allow="clipboard-write"
></iframe>
```

## Project Structure

```
coach-agent-template/
├── config/
│   └── coach.sample.json       # Coach configuration
├── docs/
│   └── knowledge/              # Knowledge base documents
│       ├── 01-getting-started.md
│       ├── 02-core-concepts.md
│       └── README.md
├── src/
│   ├── lib/
│   │   ├── config/
│   │   │   ├── types.ts        # CoachConfig TypeScript interfaces
│   │   │   └── coachConfig.ts  # Config loader
│   │   └── i18n/
│   │       ├── translations.ts # Multilingual translations
│   │       └── LocaleContext.tsx
│   ├── templates/
│   │   └── systemPrompt.ts     # Config-driven system prompt
│   ├── pages/
│   │   ├── index.js            # Landing page
│   │   ├── chat.js             # Chat page
│   │   ├── embed.js            # Embeddable chat widget
│   │   └── api/
│   │       ├── v1/chat/        # Public REST API
│   │       └── search/         # Web search endpoint
│   └── components/
├── docker-compose.yml
├── Dockerfile
├── deploy.sh
└── .env.example
```

## Adding Knowledge

1. Add or edit markdown files in `docs/knowledge/`
2. Run `./deploy.sh seed` to re-embed documents
3. The coach will immediately use the updated knowledge

## Manual Setup (without Docker)

```bash
# Install dependencies
npm install

# Start ChromaDB locally
pip install chromadb
chroma run --path ./chromadb --port 8003

# Seed documents
npm run seed

# Run dev server
npm run dev
```

## Customization Examples

### Fitness Coach

```json
{
  "identity": {
    "name": "FitCoach",
    "persona": "certified personal trainer and nutrition specialist",
    "defaultLanguage": "en"
  },
  "expertise": {
    "domain": "Fitness & Wellness",
    "areas": [
      {"id": "strength", "name": "Strength Training", "description": "..."},
      {"id": "cardio", "name": "Cardio & Endurance", "description": "..."},
      {"id": "nutrition", "name": "Sports Nutrition", "description": "..."}
    ]
  },
  "webSearch": {
    "queryPrefix": "fitness workout"
  }
}
```

### Music Teacher

```json
{
  "identity": {
    "name": "MaestroBot",
    "persona": "experienced music teacher specializing in piano and music theory",
    "defaultLanguage": "en"
  },
  "expertise": {
    "domain": "Music Education",
    "areas": [
      {"id": "piano", "name": "Piano Technique", "description": "..."},
      {"id": "theory", "name": "Music Theory", "description": "..."},
      {"id": "practice", "name": "Practice Methods", "description": "..."}
    ]
  },
  "webSearch": {
    "queryPrefix": "music piano"
  }
}
```

### Language Tutor

```json
{
  "identity": {
    "name": "LingoCoach",
    "persona": "polyglot language tutor with expertise in immersive learning",
    "defaultLanguage": "en"
  },
  "expertise": {
    "domain": "Language Learning",
    "areas": [
      {"id": "grammar", "name": "Grammar", "description": "..."},
      {"id": "vocabulary", "name": "Vocabulary Building", "description": "..."},
      {"id": "conversation", "name": "Conversational Practice", "description": "..."}
    ]
  }
}
```

## Troubleshooting

| Issue | Solution |
|-------|---------|
| ChromaDB not ready | Check logs: `docker compose logs chromadb` |
| LLM not responding | Verify `SERVICE_PROVIDER` and API key in `.env` |
| Web search not working | Check `SEARXNG_URL` is reachable |
| Empty responses | Run `./deploy.sh seed` to embed documents |
| Config not loading | Check `COACH_CONFIG_PATH` points to valid JSON |

## License

MIT License - feel free to use this template for your own AI coaching projects.
