import { createClient } from "@supabase/supabase-js";

const supabaseUrl = "https://lesgyzngwjihqtpzlvla.supabase.co/";
const supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imxlc2d5em5nd2ppaHF0cHpsdmxhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzY2NTgzMzYsImV4cCI6MjA5MjIzNDMzNn0.Hw14g3DSIn_R97A5QJWeTXVduMuFiWjzS74pVfxgL2M";

export const supabase = createClient(
    supabaseUrl,
    supabaseAnonKey
);