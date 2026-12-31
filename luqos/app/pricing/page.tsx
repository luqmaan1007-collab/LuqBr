"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { ErrorCode, Purchases, PurchasesError } from "@revenuecat/purchases-js";
import type { Package } from "@revenuecat/purchases-js";
import { LUQOS_ENTITLEMENT, useRevenueCat } from "../providers/RevenueCatProvider";

export default function PricingPage() {
  const { isPro, isReady, error, refresh } = useRevenueCat();
  const [packages, setPackages] = useState<Package[]>([]);
  const [loading, setLoading] = useState(true);
  const [purchaseId, setPurchaseId] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    if (!isReady || error || !Purchases.isConfigured()) {
      setLoading(false);
      return;
    }
    let active = true;
    Purchases.getSharedInstance().getOfferings()
      .then((offerings) => {
        if (active) setPackages(offerings.current?.availablePackages ?? []);
      })
      .catch(() => {
        if (active) setMessage("We could not load subscription plans. Check your RevenueCat offering.");
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => { active = false; };
  }, [isReady, error]);

  async function subscribe(pkg: Package) {
    setPurchaseId(pkg.identifier);
    setMessage(null);
    try {
      const result = await Purchases.getSharedInstance().purchase({ rcPackage: pkg });
      if (LUQOS_ENTITLEMENT in result.customerInfo.entitlements.active) {
        await refresh();
        setMessage("Subscription active. Your LuqOS Pro access is unlocked.");
      } else {
        setMessage("Purchase completed, but the LuqOS Pro entitlement was not returned. Check the product mapping in RevenueCat.");
      }
    } catch (purchaseError) {
      if (purchaseError instanceof PurchasesError && purchaseError.errorCode === ErrorCode.UserCancelledError) {
        setMessage("Checkout cancelled.");
      } else {
        setMessage("Purchase could not be completed. Please try again.");
      }
    } finally {
      setPurchaseId(null);
    }
  }

  return (
    <main className="pricing-shell">
      <header className="pricing-topbar">
        <Link className="brand" href="/"><span className="brand-mark">L</span><span>LuqOS<small>BUSINESS WORKSPACE</small></span></Link>
        <Link className="back-link" href="/">← Back to workspace</Link>
      </header>
      <section className="pricing-content">
        <div className="eyebrow">SIMPLE, TRANSPARENT SUBSCRIPTIONS</div>
        <h1>Choose the right workspace for your business.</h1>
        <p className="pricing-intro">Start with the tools you need. Upgrade as your business grows. Manage your subscription securely through RevenueCat checkout.</p>
        {isReady && isPro ? (
          <div className="subscription-state">
            <span className="subscription-check">✓</span>
            <h2>Your LuqOS Pro entitlement is active</h2>
            <p>Your subscription is recognized by RevenueCat for this browser identity.</p>
            <Link className="primary pricing-button" href="/">Return to LuqOS</Link>
          </div>
        ) : error ? (
          <div className="billing-message">{error}<p>For local development, add the sandbox Web Billing public key to <code>NEXT_PUBLIC_RC_WEB_BILLING_KEY</code>.</p></div>
        ) : loading ? (
          <div className="billing-message">Loading plans from RevenueCat…</div>
        ) : packages.length === 0 ? (
          <div className="billing-message">No plans are available yet. Configure a RevenueCat offering and attach your web subscription products.</div>
        ) : (
          <div className="pricing-grid">
            {packages.map((pkg) => (
              <article className="pricing-card" key={pkg.identifier}>
                <div className="pricing-card-kicker">LUQOS SUBSCRIPTION</div>
                <h2>{pkg.webBillingProduct.title || pkg.identifier}</h2>
                <div className="price">{pkg.webBillingProduct.price.formattedPrice}<span>/ billing period</span></div>
                <p>{pkg.webBillingProduct.description || "Business tools for a more organized team."}</p>
                <button className="primary pricing-button" disabled={purchaseId !== null} onClick={() => void subscribe(pkg)}>
                  {purchaseId === pkg.identifier ? "Opening secure checkout…" : "Choose this plan"}
                </button>
                <small>Secure checkout powered by RevenueCat.</small>
              </article>
            ))}
          </div>
        )}
        {message && <div className="billing-message" role="status">{message}</div>}
        <div className="pricing-footnote">Prices, billing periods and availability are loaded from your RevenueCat product catalogue. No payment is taken until you complete checkout.</div>
      </section>
    </main>
  );
}