import pandas as pd
import time
from supabase import create_client
import os
from dotenv import load_dotenv
from sentence_transformers import SentenceTransformer

# Load environment variables
load_dotenv()

# --- 1. CONFIGURATION ---
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_SERVICE_KEY")

if not SUPABASE_URL or not SUPABASE_KEY:
    print("Error: Missing Supabase credentials in .env file.")
    exit(1)

supabase = create_client(SUPABASE_URL, SUPABASE_KEY)

# THE FIX: We load the model locally. No API, No 404s.
print("Downloading AI model to your machine (takes ~15 seconds)...")
# This model perfectly matches your VECTOR(384) schema
model = SentenceTransformer("all-MiniLM-L6-v2")
print("Local Model loaded successfully! No API needed.")

def get_embedding(text):
    if not isinstance(text, str) or not text.strip(): 
        return None
    # Calculate the vector instantly on your CPU
    vector = model.encode(text)
    return vector.tolist()

def seed_table(file, table, map_fn):
    print(f"\n SEEDING START: {table}")
    try:
        df = pd.read_csv(file)
        for i, row in df.iterrows():
            vector = get_embedding(row['text_content'])
            if vector:
                try:
                    supabase.table(table).insert(map_fn(row, vector)).execute()
                    if i % 10 == 0: 
                        print(f" {table}: {i}/{len(df)} rows uploaded")
                except Exception as e:
                    print(f"Supabase Error (Row {i}): {e}")
            # No sleep needed! Your CPU won't rate-limit you.
    except Exception as e:
        print(f"CSV Error reading {file}: {e}")

# --- MAPPING FUNCTIONS ---
def map_f(r, v): 
    return {"feedback_id": r['feedback_id'], "order_id": r['order_id'], "text_content": r['text_content'], "embedding": v}

def map_m(r, v): 
    return {"asset_id": r['asset_id'], "campaign_id": r['campaign_id'], "asset_type": r['asset_type'], "text_content": r['text_content'], "embedding": v}

if __name__ == "__main__":
    base_path = os.path.join("assets", "sample_data")
    seed_table(os.path.join(base_path, 'omnichannel_feedback.csv'), 'omnichannel_vectors', map_f)
    seed_table(os.path.join(base_path, 'marketing_assets_and_briefs.csv'), 'marketing_vectors', map_m)
    print("\n VECTOR SEEDING COMPLETE!")
