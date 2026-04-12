-- 1. Setup Extensions
CREATE EXTENSION IF NOT EXISTS vector;

-- 2. Foundations
CREATE TABLE customers (
    customer_id UUID PRIMARY KEY,
    clv NUMERIC,
    acquisition_date DATE,
    status TEXT,
    status_updated_at TIMESTAMP
);

CREATE TABLE marketing_campaigns (
    campaign_id TEXT PRIMARY KEY,
    campaign_name TEXT,
    channel TEXT,
    daily_spend NUMERIC,
    impressions INTEGER,
    clicks INTEGER,
    cac NUMERIC
);

-- 3. Relationships
CREATE TABLE campaign_products (
    campaign_id TEXT REFERENCES marketing_campaigns(campaign_id),
    product_sku TEXT
);

CREATE TABLE orders (
    order_id UUID PRIMARY KEY,
    customer_id UUID REFERENCES customers(customer_id),
    campaign_id TEXT REFERENCES marketing_campaigns(campaign_id),
    dynamic_price_paid NUMERIC,
    is_split_shipment INTEGER,
    net_profit_margin NUMERIC,
    order_date TIMESTAMP
);

-- 4. Activity Logs
CREATE TABLE shipments (
    shipment_id UUID PRIMARY KEY,
    order_id UUID REFERENCES orders(order_id),
    product_sku TEXT,
    warehouse_shipped_from TEXT,
    freight_cost NUMERIC,
    dispatch_date TIMESTAMP,
    delivery_status TEXT
);

CREATE TABLE events_log (
    event_id UUID PRIMARY KEY,
    customer_id UUID REFERENCES customers(customer_id),
    campaign_id TEXT,
    event_type TEXT,
    event_timestamp TIMESTAMP
);

CREATE TABLE inventory_ledger (
    inventory_id UUID PRIMARY KEY,
    product_sku TEXT,
    warehouse_region TEXT,
    stock_quantity INTEGER,
    reorder_point INTEGER,
    last_updated TIMESTAMP,
    base_cost NUMERIC
);

-- 5. The Vector Tables (For RAG)
CREATE TABLE omnichannel_vectors (
    id BIGSERIAL PRIMARY KEY,
    feedback_id UUID,
    order_id UUID REFERENCES orders(order_id),
    text_content TEXT,
    -- FIXED: Changed from 1024 to 384 to match BAAI/bge-small-en-v1.5
    embedding VECTOR(384) 
);

CREATE TABLE marketing_vectors (
    id BIGSERIAL PRIMARY KEY,
    asset_id TEXT,
    campaign_id TEXT REFERENCES marketing_campaigns(campaign_id),
    asset_type TEXT,
    text_content TEXT,
    -- FIXED: Set to 384 to match your embedding model
    embedding VECTOR(384) 
);

-- 6. Indexes for AI Speed (Crucial for fast RAG retrieval)
CREATE INDEX ON omnichannel_vectors USING hnsw (embedding vector_cosine_ops);
CREATE INDEX ON marketing_vectors USING hnsw (embedding vector_cosine_ops);

-- ====================================================================
-- RPC FUNCTIONS FOR AGENT ACCESS
-- ====================================================================

-- 1. Create the secure read-only SQL executor for the Gemini Analytics tool
CREATE OR REPLACE FUNCTION public.execute_readonly_sql(query text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    result jsonb;
BEGIN
    -- Final safety check in the DB layer
    IF query ~* '\b(insert|update|delete|drop|truncate|alter|create|grant|revoke)\b' THEN
        RAISE EXCEPTION 'DML/DDL statements are strictly forbidden';
    END IF;
    
    EXECUTE 'SELECT jsonb_agg(row_to_json(t)) FROM (' || query || ') t' INTO result;
    RETURN COALESCE(result, '[]'::jsonb);
END;
$$;

-- 2. Create the Vector Search RPC for Marketing Content (Tool 2)
CREATE OR REPLACE FUNCTION public.match_marketing_vectors(
  query_embedding vector(384),
  match_count int DEFAULT 20,
  filter_campaign_id text DEFAULT NULL
)
RETURNS TABLE (
  text_content text
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  SELECT v.text_content
  FROM marketing_vectors v
  WHERE (filter_campaign_id IS NULL OR v.campaign_id = filter_campaign_id)
  ORDER BY v.embedding <=> query_embedding
  LIMIT match_count;
END;
$$;

-- 3. Create the Vector Search RPC for Omnichannel Feedback (Tool 1)
CREATE OR REPLACE FUNCTION public.match_omnichannel_vectors(
  query_embedding vector(384),
  match_count int DEFAULT 20,
  filter_order_id text DEFAULT NULL
)
RETURNS TABLE (
  text_content text
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  SELECT v.text_content
  FROM omnichannel_vectors v
  WHERE (filter_order_id IS NULL OR v.order_id::text = filter_order_id)
  ORDER BY v.embedding <=> query_embedding
  LIMIT match_count;
END;
$$;

-- Reload the schema cache automatically so it takes effect instantly
NOTIFY pgrst, 'reload schema';
