"use client";

import { useEffect, useMemo, useState } from "react";
import { createClient } from "../lib/supabase/browser";

type Lead = { id: string; name: string; company: string; service: string; value: number; status: "New" | "Quoted" | "Won" | "Lost"; date: string };
const nav = ["Overview", "Leads", "Customers", "Quotes", "Tasks", "Reports", "Settings"];

export default function Home() {
  const [active, setActive] = useState("Overview");
  const [leads, setLeads] = useState<Lead[]>([]);
  const [query, setQuery] = useState("");
  const [showForm, setShowForm] = useState(false);
  const [name, setName] = useState("");
  const [service, setService] = useState("");
  const [value, setValue] = useState("0");
  const [notice, setNotice] = useState("Loading your workspace…");
  const [loading, setLoading] = useState(true);
  const [userEmail, setUserEmail] = useState("");
  const supabase = useMemo(() => process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ? createClient() : null, []);
  const filtered = useMemo(() => leads.filter(lead => [lead.name, lead.company, lead.service, lead.status].join(" ").toLowerCase().includes(query.toLowerCase())), [leads, query]);
  const won = leads.filter(lead => lead.status === "Won").length;
  const pipeline = leads.filter(lead => lead.status !== "Lost").reduce((sum, lead) => sum + lead.value, 0);

  async function loadLeads() {
    const response = await fetch("/api/leads", { cache: "no-store" });
    if (!response.ok) throw new Error("Could not load workspace leads.");
    const result = await response.json();
    setLeads((result.leads ?? []).map((item: any) => ({ id: item.id, name: item.contact_name, company: item.company_name || "New customer", service: item.service, value: Number(item.estimated_value), status: ({new:"New",quoted:"Quoted",won:"Won",lost:"Lost"} as const)[item.status as "new"|"quoted"|"won"|"lost"], date: new Date(item.created_at).toLocaleDateString() })));
  }

  useEffect(() => {
    let activePage = true;
    if (!supabase) {
      setNotice("Connect Supabase to enable accounts and saved leads.");
      setLoading(false);
      return () => { activePage = false; };
    }
    async function start() {
      const { data } = await supabase.auth.getUser();
      if (!data.user) { window.location.href = "/auth"; return; }
      if (!activePage) return;
      setUserEmail(data.user.email ?? "Workspace member");
      try { await loadLeads(); setNotice("Your workspace data is saved securely."); }
      catch { setNotice("Could not load leads. Check your Supabase setup and database schema."); }
      finally { setLoading(false); }
    }
    void start();
    return () => { activePage = false; };
  }, [supabase]);

  async function addLead(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!name.trim() || !service.trim()) return;
    const response = await fetch("/api/leads", { method: "POST", headers: {"Content-Type":"application/json"}, body: JSON.stringify({ contact_name: name.trim(), service: service.trim(), estimated_value: Number(value) || 0 }) });
    if (!response.ok) { setNotice("Could not save lead. Check your workspace setup."); return; }
    await loadLeads();
    setName(""); setService(""); setValue("0"); setShowForm(false); setNotice("Lead saved to your workspace."); setActive("Leads");
  }

  async function changeStatus(id: string, status: Lead["status"]) {
    const response = await fetch("/api/leads", { method: "PATCH", headers: {"Content-Type":"application/json"}, body: JSON.stringify({ id, status: status.toLowerCase() }) });
    if (!response.ok) { setNotice("Could not update lead."); return; }
    await loadLeads();
    setNotice("Lead status saved.");
  }

  async function signOut() {
    await fetch("/auth/signout", { method: "POST" });
    window.location.href = "/auth";
  }

  return <main className="shell">
    <aside className="sidebar">
      <a className="brand" href="/"><span className="brand-mark">L</span><span>LuqOS<small>BUSINESS WORKSPACE</small></span></a>
      <div className="workspace"><span className="workspace-icon">L</span><span><b>My workspace</b><small>Account workspace</small></span><span className="chevron">⌄</span></div>
      <div className="nav-label">WORKSPACE</div>
      <nav>{nav.map((item, index) => <button key={item} className={active === item ? "nav-item active" : "nav-item"} onClick={() => setActive(item)}><span className="nav-icon">{["◫", "↗", "♙", "▤", "✓", "▥", "⚙"][index]}</span>{item}</button>)}<a className="nav-item billing-nav" href="/pricing"><span className="nav-icon">€</span>Plans & billing</a></nav>
      <div className="sidebar-bottom"><div className="help-card"><span className="help-icon">✦</span><b>Make work flow.</b><p>Your business, a little more organized every day.</p><a href="/pricing">Explore plans</a></div><div className="profile"><div className="avatar">{(userEmail[0] || "U").toUpperCase()}</div><span><b>{userEmail}</b><small>Signed-in account</small></span><button className="dots" onClick={signOut}>Sign out</button></div></div>
    </aside>
    <section className="main-panel">
      <header className="topbar"><div className="crumb">Workspace <span>/</span> <b>{active}</b></div><div className="top-actions"><span className="status-dot"/> <span className="saved">Saved to workspace</span><div className="avatar small-avatar">{(userEmail[0] || "U").toUpperCase()}</div></div></header>
      <div className="content">
        <div className="welcome-row"><div><div className="eyebrow">YOUR BUSINESS WORKSPACE</div><h1>{active === "Overview" ? "Welcome to LuqOS" : active}</h1><p>{active === "Overview" ? "Your business activity, in one place." : "Manage your business from one simple workspace."}</p></div><button className="primary" onClick={() => setShowForm(true)}>＋ Add new lead</button></div>
        {notice && <div className="notice"><span>ⓘ</span>{notice}<button onClick={() => setNotice("")}>×</button></div>}
        {active === "Overview" || active === "Reports" ? <>
          <div className="section-heading"><h2>Business overview</h2><span className="date-filter">Live workspace</span></div>
          <div className="stats-grid"><article className="stat-card"><div className="stat-top"><span>Total leads</span><span className="stat-icon purple">↗</span></div><strong>{leads.length}</strong><small>Saved enquiries</small></article><article className="stat-card"><div className="stat-top"><span>Pipeline value</span><span className="stat-icon blue">€</span></div><strong>€{pipeline.toLocaleString("en-US")}</strong><small>Open and won leads</small></article><article className="stat-card"><div className="stat-top"><span>Won customers</span><span className="stat-icon green">✓</span></div><strong>{won}</strong><small>Converted leads</small></article><article className="stat-card"><div className="stat-top"><span>Workspace status</span><span className="stat-icon orange">●</span></div><strong>{loading ? "…" : "Live"}</strong><small>Supabase connected</small></article></div>
          <div className="panel table-panel"><div className="panel-heading"><div><h2>Recent leads</h2><p>Latest saved enquiries</p></div><button className="text-button" onClick={() => setActive("Leads")}>View all →</button></div><div className="table-wrap"><table><thead><tr><th>CONTACT</th><th>SERVICE</th><th>VALUE</th><th>STATUS</th></tr></thead><tbody>{leads.slice(0,5).map(lead => <tr key={lead.id}><td><b>{lead.name}</b><small>{lead.company}</small></td><td>{lead.service}</td><td>€{lead.value.toLocaleString("en-US")}</td><td><span className={"pill "+lead.status.toLowerCase()}>{lead.status}</span></td></tr>)}</tbody></table>{!loading && leads.length === 0 && <div className="empty">No leads yet. Add your first enquiry.</div>}</div></div>
        </> : active === "Leads" || active === "Customers" ? <>
          <div className="section-heading"><div><h2>{active === "Leads" ? "All enquiries" : "Customer directory"}</h2><p className="muted">Keep every customer conversation moving.</p></div><div className="table-actions"><input value={query} onChange={event => setQuery(event.target.value)} placeholder="Search..." aria-label="Search leads"/><button className="primary compact" onClick={() => setShowForm(true)}>＋ Add lead</button></div></div>
          <div className="panel table-panel"><div className="table-wrap"><table><thead><tr><th>CONTACT</th><th>SERVICE</th><th>VALUE</th><th>STATUS</th><th>RECEIVED</th><th>UPDATE</th></tr></thead><tbody>{filtered.map(lead => <tr key={lead.id}><td><b>{lead.name}</b><small>{lead.company}</small></td><td>{lead.service}</td><td>€{lead.value.toLocaleString("en-US")}</td><td><span className={"pill "+lead.status.toLowerCase()}>{lead.status}</span></td><td>{lead.date}</td><td><select value={lead.status} onChange={event => void changeStatus(lead.id, event.target.value as Lead["status"])} aria-label={"Update status for "+lead.name}><option>New</option><option>Quoted</option><option>Won</option><option>Lost</option></select></td></tr>)}</tbody></table>{filtered.length === 0 && <div className="empty">No matching records.</div>}</div></div>
        </> : <div className="empty-state panel"><div className="empty-symbol">✦</div><h2>{active} is ready for the next build step</h2><p>This area is part of the LuqOS product roadmap. Lead management is connected to your workspace database.</p><button className="primary" onClick={() => setActive("Leads")}>Open lead management</button></div>}
        <footer>© 2026 LuqOS <span>Built for better business days.</span><span>Private workspace</span></footer>
      </div>
    </section>
    {showForm && <div className="modal-backdrop" onMouseDown={event => { if (event.target === event.currentTarget) setShowForm(false); }}><form className="modal" onSubmit={addLead}><div className="modal-head"><div><div className="eyebrow">NEW ENQUIRY</div><h2>Add a lead</h2></div><button type="button" className="close" onClick={() => setShowForm(false)}>×</button></div><label>Contact name<input autoFocus value={name} onChange={event => setName(event.target.value)} placeholder="e.g. Alex Morgan" required/></label><label>Requested service<input value={service} onChange={event => setService(event.target.value)} placeholder="e.g. Weekly office cleaning" required/></label><label>Estimated value (€)<input type="number" min="0" value={value} onChange={event => setValue(event.target.value)}/></label><div className="modal-actions"><button type="button" className="secondary" onClick={() => setShowForm(false)}>Cancel</button><button className="primary" type="submit">Create lead</button></div></form></div>}
  </main>;
}