"use client";

import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { Purchases, LogLevel } from "@revenuecat/purchases-js";
import type { CustomerInfo } from "@revenuecat/purchases-js";
import { createClient } from "../../lib/supabase/browser";

export const LUQOS_ENTITLEMENT = "luqos_pro";

type RevenueCatContextValue = {
  appUserId: string | null;
  customerInfo: CustomerInfo | null;
  isPro: boolean;
  isReady: boolean;
  error: string | null;
  refresh: () => Promise<void>;
};

const RevenueCatContext = createContext<RevenueCatContextValue | null>(null);
const API_KEY = process.env.NEXT_PUBLIC_RC_WEB_BILLING_KEY;

function anonymousId() {
  const key = "luqos_rc_app_user_id";
  const saved = window.localStorage.getItem(key);
  if (saved) return saved;
  const id = Purchases.generateRevenueCatAnonymousAppUserId();
  window.localStorage.setItem(key, id);
  return id;
}

export function RevenueCatProvider({ children }: { children: ReactNode }) {
  const [appUserId, setAppUserId] = useState<string | null>(null);
  const [customerInfo, setCustomerInfo] = useState<CustomerInfo | null>(null);
  const [isReady, setIsReady] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!API_KEY) {
      setError("RevenueCat is not configured. Add NEXT_PUBLIC_RC_WEB_BILLING_KEY.");
      setIsReady(true);
      return;
    }
    let active = true;
    let unsubscribe = () => {};
    async function configure() {
      try {
        let id = anonymousId();
        if (process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY) {
          const supabase = createClient();
          const { data } = await supabase.auth.getUser();
          if (data.user) id = data.user.id;
          const listener = supabase.auth.onAuthStateChange((_event, session) => {
            const nextId = session?.user.id ?? anonymousId();
            if (!Purchases.isConfigured()) return;
            void Purchases.getSharedInstance().changeUser(nextId).then(() => Purchases.getSharedInstance().getCustomerInfo()).then(info => {
              if (active) { setAppUserId(nextId); setCustomerInfo(info); }
            }).catch(() => { if (active) setError("Could not refresh your billing account."); });
          });
          unsubscribe = () => listener.data.subscription.unsubscribe();
        }
        setAppUserId(id);
        Purchases.setLogLevel(LogLevel.Error);
        if (!Purchases.isConfigured()) Purchases.configure({ apiKey: API_KEY!, appUserId: id });
        else await Purchases.getSharedInstance().changeUser(id);
        const info = await Purchases.getSharedInstance().getCustomerInfo();
        if (active) { setCustomerInfo(info); setError(null); }
      } catch {
        if (active) setError("Could not connect to RevenueCat or Supabase. Check the public keys and project configuration.");
      } finally {
        if (active) setIsReady(true);
      }
    }
    void configure();
    return () => { active = false; unsubscribe(); };
  }, []);

  const refresh = async () => {
    if (!API_KEY || !Purchases.isConfigured()) return;
    setCustomerInfo(await Purchases.getSharedInstance().getCustomerInfo());
  };

  const value = useMemo(() => ({
    appUserId,
    customerInfo,
    isPro: !!customerInfo && LUQOS_ENTITLEMENT in customerInfo.entitlements.active,
    isReady,
    error,
    refresh,
  }), [appUserId, customerInfo, isReady, error]);

  return <RevenueCatContext.Provider value={value}>{children}</RevenueCatContext.Provider>;
}

export function useRevenueCat() {
  const context = useContext(RevenueCatContext);
  if (!context) throw new Error("useRevenueCat must be used inside RevenueCatProvider");
  return context;
}