"use client";

import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { Purchases, LogLevel } from "@revenuecat/purchases-js";
import type { CustomerInfo } from "@revenuecat/purchases-js";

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

function getOrCreateAppUserId() {
  const existing = window.localStorage.getItem("luqos_rc_app_user_id");
  if (existing) return existing;
  const created = Purchases.generateRevenueCatAnonymousAppUserId();
  window.localStorage.setItem("luqos_rc_app_user_id", created);
  return created;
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
    const id = getOrCreateAppUserId();
    setAppUserId(id);

    async function configure() {
      try {
        Purchases.setLogLevel(LogLevel.Error);
        if (!Purchases.isConfigured()) {
          Purchases.configure({ apiKey: API_KEY, appUserId: id });
        } else {
          await Purchases.getSharedInstance().changeUser(id);
        }
        const info = await Purchases.getSharedInstance().getCustomerInfo();
        if (active) {
          setCustomerInfo(info);
          setError(null);
        }
      } catch {
        if (active) setError("Could not connect to RevenueCat. Check the Web Billing key and offering configuration.");
      } finally {
        if (active) setIsReady(true);
      }
    }

    void configure();
    return () => { active = false; };
  }, []);

  const refresh = async () => {
    if (!API_KEY || !Purchases.isConfigured()) return;
    const info = await Purchases.getSharedInstance().getCustomerInfo();
    setCustomerInfo(info);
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