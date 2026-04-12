# E-Commerce Intelligence Agent
https://ragentdeployment-c440x0609.vercel.app/

## i. Overview
**What it does:** This project is a production-grade multi-agent system that allows business analysts to ask natural-language questions about their e-commerce operations. It intelligently translates English into executable data queries, creating synthesized insights by routing requests between internal SQL databases, internal unstructured vector embeddings, and the live web.

**Problem solved:** Modern e-commerce platforms struggle with siloed data. Analysts are typically forced to manually construct complex SQL queries for sales metrics, review dense unstructured customer feedack spreadsheets manually, and then separately scour Google for industry benchmarks. This AI agent unifies internal structured querying, unstructured RAG (Retrieval-Augmented Generation), and external market research into a single, cohesive conversational interface.

**Intended users:** E-Commerce Business Analysts, Revenue Operations Teams, Marketing Managers, and Product Managers.

## ii. Features
- **Conversational Memory (`ConversationSummaryBufferMemory`):** Preserves multi-turn conversation context. Users can ask follow-up questions (e.g. "What about for last week?") or clarify previous ambiguous queries without losing the execution thread.
- **Autonomous Tool Routing (ReAct Framework):** The agent acts as an orchestrator, semantically classifying queries to automatically invoke the correct tools:
  - `ecommerce_sql_query`: Runs generated PostgreSQL queries against internal metrics.
  - `marketing_content_search`: Uses RAG vector search to find unstructured customer feedback.
  - `web_market_search`: Scrapes external web data via Tavily for intelligence scaling.
- **Domain Constraint System:** Web Search requests are strictly restricted by our LLM Sub-Agent; non-business or non-ecommerce queries are automatically rejected, keeping the agent highly focused and preventing enterprise prompt-injection abuse.
- **High-Performance Real-Time Streaming:** Built with a custom FastAPI asynchronous loop utilizing Server-Sent Events (SSE). This allows the frontend to instantly render step-by-step tool invocations and LLM thinking streams natively in real-time, just like enterprise ChatGPT.
- **Dynamic Right-Panel Analysis & Snapshots:** Saves execution snapshots directly onto the message objects. Users can seamlessly swap between historic conversation logs and instantly re-hydrate the UI to see exactly what exact SQL payload or Web Search was run for that specific historical question.

## iii. Install and run instructions

**Prerequisites:** 
- Python 3.11+
- Node.js 18+ (with `npm`)
- Free API Keys for Gemini and Tavily
- A Supabase Project (PostgreSQL database)

### Step 1: Database Setup (Supabase)
For data isolation and security, we do not expose our internal `.env` API keys. To run this project locally, you will spin up a mirror database natively in seconds:
1. Create a free account and project at [Supabase](https://supabase.com/).
2. Navigate to the **SQL Editor** in your new Supabase dashboard, paste the entire contents of the `database_schema.sql` file located at the root of this repository, and click **Run**. This instantly builds your structured and `pgvector` tables.
3. From your Supabase **Project Settings -> API**, copy your **URL** and **Service Role Key**.

### Step 2: Environment Configuration
Copy the `.env.example` file to create your own localized `.env` configuration file at the root of the project:
```bash
cp .env.example .env
```
Open `.env` and fill out the required credentials:
- `SUPABASE_URL` and `SUPABASE_SERVICE_KEY`: Paste the credentials retrieved in Step 1.
- `GOOGLE_API_KEY`: Get a free key from [Google AI Studio](https://aistudio.google.com/app/apikey).
- `TAVILY_API_KEY`: Get a free key from [Tavily](https://app.tavily.com/).

### Step 3: Local Models & Data Auto-Population
Instead of manually uploading CSVs, we have provided an automated seeding pipeline. Now that your `.env` is configured with your Supabase credentials, run these two scripts from your terminal to completely build your mock database:
```bash
python scripts/seed_structured_data.py   # Uploads all 7 relational SQL tables
python scripts/seed_vectors.py           # Embeds and uploads all RAG vector data
```

**What if the model doesn't download automatically?**
The vector script uses `all-MiniLM-L6-v2` locally for document embeddings. It should download silently upon execution. If your environment blocks this, or if you wish to download it manually beforehand, run:
```bash
pip install -U huggingface_hub
huggingface-cli download sentence-transformers/all-MiniLM-L6-v2
```

### Step 4: Start the Backend (FastAPI)
Create a virtual environment, install the python dependencies, and launch the Uvicorn server:
```bash
python -m venv .venv
source .venv/bin/activate  # (On Windows use: .venv\Scripts\activate)
pip install -r requirements.txt
uvicorn api.main:app --reload --port 8000
```
The backend API will run on `http://127.0.0.1:8000`.

### Step 5: Start the Frontend (React/Vite)
In a completely new terminal window, navigate to the `frontend` directory, install the required node modules, and boot the frontend development server:
```bash
cd frontend
npm install
npm run dev
```
The User Interface application will successfully launch at `http://localhost:5173`. Open this URL in your web browser!

## iv. Tech Stack
- **Frontend Framework:** React 18, Vite, TypeScript, Zustand (for state management)
- **Styling:** TailwindCSS, Framer Motion (micro-animations and UI overlays)
- **Backend Framework:** Python 3.11, FastAPI, Uvicorn, asyncio (SSE streaming loops)
- **AI/ML Orchestration:** LangChain (AgentExecutor, PromptTemplates)
- **LLM Models:** Google `gemini-3.1-flash-lite-preview`
- **Retrieval & Reranking:** HuggingFace `all-MiniLM-L6-v2`, `cross-encoder`
- **Database:** Supabase (PostgreSQL with `pgvector` extension)
- **External Web API:** Tavily Search API

## v. Usage Examples

**1. Asking for internal structured metrics:**
> **Prompt:** "What was our highest selling product category last month?"
> **Agent Action:** Automatically writes and executes a PostgreSQL query against your Supabase `orders` and `products` tables.
> **Output:** Renders the exact sales volume and revenue by category, with the raw SQL code visible inside the right "Details" panel.

**2. Asking for internal unstructured feedback:**
> **Prompt:** "What are customers saying about our packaging?"
> **Agent Action:** Bypasses SQL and runs a local semantic similarity embedding search down against the `pgvector` feedback database tables.
> **Output:** Synthesizes the unstructured reviews into actionable bullet points.

**3. Asking for external competitor benchmarks:**
> **Prompt:** "What are the average shipping costs for online retailers in 2025?"
> **Agent Action:** Bypasses internal databases entirely and uses the Tavily Sub-Agent to scrape the live web.
> **Output:** Synthesizes the live search results, citing exactly where the data came from with numbered Internet URLs in the Detailed Thinking panel.

## vi. Architecture Notes & Future Improvements

**System Architecture**
```mermaid
graph TD;
    UI[React Frontend] <-->|SSE Streaming| API[FastAPI Backend];
    API --> Agent[LangChain Orchestrator];
    Agent --> Classifier{Query Classifier};
    
    Classifier -->|Structured Analytics| SQL[SQL Tools];
    Classifier -->|Unstructured| RAG[RAG Semantic Search];
    Classifier -->|External Market| Web[Tavily Search Tool];
    
    SQL --> Supabase[(Supabase PostgreSQL)];
    RAG --> Embed[all-MiniLM-L6-v2];
    Embed --> Supabase;
    Web --> Internet((Live Web Data));
```

**Architecture Logic:**
Our system uses an isolated dual-layer architecture. A React frontend interacts with the FastAPI backend via an asynchronous Server-Sent Event (SSE) stream. Inside FastAPI, questions are pre-processed by a "Classifier Sub-Agent". If the user's intent is clear, it is passed to the Primary LangChain Orchestrator, which uses the ReAct (Reasoning and Acting) framework to choose whether to invoke SQL, RAG, or Web search tools using discrete Python tool decorators.

**Limitations:**
- The SQL tool currently relies on a relatively rigid understanding of the Supabase schema context injected in the prompt (`src/agent/primary_agent.py`), which may struggle with highly complex multi-table joins if your database schema grows significantly.
- The user session history is saved in the browser's persistent `localStorage`. While heavily isolated and secure, switching browsers or machines will reset the conversation thread since the history is not yet mirrored upstream to a database.

**Future Improvements:**
- Integrate Supabase Authentication to allow for cross-device, persistent conversation storage across multiple analyst accounts.
- Expand the existing vector database chunks to support indexing large multi-page PDF strategy reports.
