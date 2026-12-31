"use client";

import { useState } from "react";
import Link from "next/link";
import { createClient } from "../../lib/supabase/browser";

export default function AuthPage() {
  const [mode, setMode] = useState<"signin" | "signup">("signup");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [workspace, setWorkspace] = useState("");
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setMessage("");
    try {
      const supabase = createClient();
      if (mode === "signup") {
        const { error } = await supabase.auth.signUp({ email, password, options: { data: { workspace_name: workspace } } });
        if (error) throw error;
        setMessage("Account created. If email confirmation is enabled, confirm your email and then sign in.");
      } else {
        const { error } = await supabase.auth.signInWithPassword({ email, password });
        if (error) throw error;
        window.location.href = "/";
      }
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Authentication failed.");
    } finally {
      setBusy(false);
    }
  }

  return <main className="pricing-shell"><header className="pricing-topbar"><Link className="brand" href="/"><span className="brand-mark">L</span><span>LuqOS<small>BUSINESS WORKSPACE</small></span></Link><Link className="back-link" href="/">Back to workspace</Link></header><section className="pricing-content auth-content"><div className="eyebrow">YOUR BUSINESS WORKSPACE</div><h1>{mode === "signup" ? "Create your LuqOS account." : "Welcome back."}</h1><p className="pricing-intro">Sign in to access your private workspace and customer data.</p><form className="auth-form" onSubmit={submit}>{mode === "signup" && <label>Workspace name<input value={workspace} onChange={event => setWorkspace(event.target.value)} placeholder="Your business" required /></label>}<label>Email<input type="email" autoComplete="email" value={email} onChange={event => setEmail(event.target.value)} required /></label><label>Password<input type="password" autoComplete={mode === "signup" ? "new-password" : "current-password"} minLength={8} value={password} onChange={event => setPassword(event.target.value)} required /></label><button className="primary pricing-button" disabled={busy}>{busy ? "Please wait…" : mode === "signup" ? "Create account" : "Sign in"}</button></form>{message && <div className="billing-message" role="status">{message}</div>}<p>{mode === "signup" ? "Already registered?" : "New to LuqOS?"} <button className="text-button" onClick={() => setMode(mode === "signup" ? "signin" : "signup")}>{mode === "signup" ? "Sign in" : "Create an account"}</button></p></section></main>;
}
