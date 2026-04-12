import pandas as pd
from supabase import create_client
import os
from dotenv import load_dotenv

load_dotenv()

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_SERVICE_KEY")

if not SUPABASE_URL or not SUPABASE_KEY:
    print("Error: Missing Supabase credentials in .env file.")
    exit(1)

supabase = create_client(SUPABASE_URL, SUPABASE_KEY)

def seed_structured_table(file_path, table_name, fill_nan=None):
    print(f"\n SEEDING STRUCTURED TABLE: {table_name}")
    try:
        df = pd.read_csv(file_path)
        if fill_nan is not None:
             df = df.fillna(fill_nan)

        records = df.to_dict(orient='records')
        try:
             # Push in batches of 100 for safety
            for i in range(0, len(records), 100):
                 batch = records[i:i+100]
                 supabase.table(table_name).insert(batch).execute()
                 print(f" {table_name}: Inserted {i+len(batch)}/{len(records)} rows")
        except Exception as e:
                print(f"Supabase Error: {e}")
    except Exception as e:
        print(f"CSV Error reading {file_path}: {e}")

if __name__ == "__main__":
    base_path = os.path.join("assets", "sample_data")
    seed_structured_table(os.path.join(base_path, 'customers.csv'), 'customers', fill_nan="")
    seed_structured_table(os.path.join(base_path, 'marketing_campaigns.csv'), 'marketing_campaigns', fill_nan="")
    seed_structured_table(os.path.join(base_path, 'campaign_products.csv'), 'campaign_products', fill_nan="")
    seed_structured_table(os.path.join(base_path, 'orders.csv'), 'orders', fill_nan="")
    seed_structured_table(os.path.join(base_path, 'shipments.csv'), 'shipments', fill_nan="")
    seed_structured_table(os.path.join(base_path, 'events_log.csv'), 'events_log', fill_nan="")
    seed_structured_table(os.path.join(base_path, 'inventory_ledger.csv'), 'inventory_ledger', fill_nan="")
    
    print("\n STRUCTURED SEEDING COMPLETE!")
