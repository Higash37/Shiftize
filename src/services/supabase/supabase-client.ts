

import { createClient, SupabaseClient } from "@supabase/supabase-js";
import { Platform } from "react-native";
import AsyncStorage from "@react-native-async-storage/async-storage";

const SUPABASE_URL = process.env['EXPO_PUBLIC_SUPABASE_URL'] || "";
const SUPABASE_ANON_KEY = process.env['EXPO_PUBLIC_SUPABASE_ANON_KEY'] || "";

const SUPABASE_ENV_NAMES = {
  url: "EXPO_PUBLIC_SUPABASE_URL",
  anonKey: "EXPO_PUBLIC_SUPABASE_ANON_KEY",
} as const;

export function getMissingSupabaseEnvVariables(): string[] {
  const missingVariables: string[] = [];

  if (!SUPABASE_URL.trim()) {
    missingVariables.push(SUPABASE_ENV_NAMES.url);
  }

  if (!SUPABASE_ANON_KEY.trim()) {
    missingVariables.push(SUPABASE_ENV_NAMES.anonKey);
  }

  return missingVariables;
}

let supabaseInstance: SupabaseClient | null = null;

export function getSupabase(): SupabaseClient {
  if (!supabaseInstance) {
    const missingVariables = getMissingSupabaseEnvVariables();
    if (missingVariables.length > 0) {
      throw new Error(
        `Supabaseの環境変数が設定されていません: ${missingVariables.join(", ")}`
      );
    }
    supabaseInstance = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
      auth: {

        storage: Platform.OS !== "web" ? AsyncStorage : undefined,

        detectSessionInUrl: Platform.OS === "web",
        autoRefreshToken: true,
        persistSession: true,
      },
    });
  }
  return supabaseInstance;
}
