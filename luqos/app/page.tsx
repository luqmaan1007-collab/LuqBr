"use client";

import { useMemo, useState } from "react";

type Lead = { id: number; name: string; company: string; service: string; value: number; status: "New" | "Quoted" | "Won" | "Lost"; date: string };
const initialLeads: Lead[] = [
  { id: 1, name: "Emma Wilson", company: "Private home", service: "Weekly home cleaning", value: 240, status: "New", date: "Today" },
  { id: 2, name: "Oliver Smith", company: "Northside Offices", service: "Office deep clean", value: 680, status: "Quoted", date: "Yesterday" },
  { id: 3, name: "Sofia Andersson", company: "Sofia's apartment", service: "Move-out cleaning", value: 390, status: "Won", date: "Mon" },
  { id: 4, name: "Daniel Brown", company: "Brown & Co.", service: "Weekly office cleaning", value: 520, status: "New", date: "Mon" },
  { id: 5, name: "Amira Khan", company: "Private home", service: "One-time cleaning", value: 160, status: "Lost", date: "Sun" },
];

const nav = ["Overview", "Leads", "Customers", "Quotes", "Tasks", "Reports", "Settings"];

export default function Home() {
  const [active, setActive] = useState("Overview");
  const [leads, setLeads] = useState(initialLeads);
  const [query, setQuery] = useState("");
  const [showForm, setShowForm] = useState(false);
  const [name, setName] = useState("");
  const [service, setService] = useState("");
  const [value, setValue] = useState("0");
  const [notice, setNotice] = useState("You're viewing sample workspace data.");
  const filtered = useMemo(() => leads.filter((lead) => [lead.name, lead.company, lead.service, lead.status].join(" ").toLowerCase().includes(query.toLowerCase())), [leads, query]);
  const won = leads.filter((lead) => lead.status === "Won").length;
  const pipeline = leads.filter((lead) => lead.status !== "Lost").reduce((sum, lead) => sum + lead.value, 0);

  function addLead(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!name.trim() || !service.trim()) return;
    setLeads((current) => [{ id: Date.now(), name: name.trim(), company: "New customer", service: service.trim(), value: Number(value) || 0, status: "New", date: "Just now" }, ...current]);
    setName(""); setService(""); setValue("0"); setShowForm(false);
    setNotice("Lead added to this demo session.");
    setActive("Leads");
  }

  function changeStatus(id: number, status: Lead["status"]) {
    setLeads((current) => current.map((lead) => lead.id === id ? { ...lead, status } : lead));
    setNotice("Lead status updated in this demo session.");
  }

  return (
    <main className="shell">
      <aside className="sidebar">
        <a className="brand" href="#"><span className="brand-mark">L</span><span>LuqOS<small>BUSINESS WORKSPACE</small></span></a>
        <div className="workspace"><span className="workspace-icon">NC</span><span><b>Northstar Cleaning</b><small>Free workspace</small></span><span className="chevron">⌄</span></div>
        <div className="nav-label">WORKSPACE</div>
        <nav>{nav.map((item, index) => <button key={item} className={active === item ? "nav-item active" : "nav-item"} onClick={() => setActive(item)}><span className="nav-icon">{["◫", "↗", "♙", "▤", "✓", "▥", "⚙"][index]}</span>{item}{item === "Tasks" && <span className="nav-count">3</span>}</button>)}<a className="nav-item billing-nav" href="/pricing"><span className="nav-icon">€</span>Plans & billing</a></nav>
        <div className="sidebar-bottom"><div className="help-card"><span className="help-icon">✦</span><b>Make work flow.</b><p>Your business, a little more organized every day.</p><button onClick={() => setNotice("Welcome to the LuqOS product preview.")}>Explore LuqOS</button></div><div className="profile"><div className="avatar">JD</div><span><b>Jamie Davis</b><small>Workspace owner</small></span><span className="dots">···</span></div></div>
      </aside>

      <section className="main-panel">
        <header className="topbar"><div className="crumb">Workspace <span>/</span> <b>{active}</b></div><div className="top-actions"><span className="status-dot"/> <span className="saved">All changes saved</span><button className="icon-button" aria-label="Notifications" onClick={() => setNotice("You're all caught up.")}>♧</button><div className="avatar small-avatar">JD</div></div></header>
        <div className="content">
          <div className="welcome-row"><div><div className="eyebrow">MONDAY, 12 OCTOBER</div><h1>{active === "Overview" ? "Good morning, Jamie" : active}</h1><p>{active === "Overview" ? "Here's what's happening with your business today." : "Manage your business from one simple workspace."}</p></div><button className="primary" onClick={() => setShowForm(true)}>＋ Add new lead</button></div>
          {notice && <div className="notice"><span>ⓘ</span>{notice}<button onClick={() => setNotice("")}>×</button></div>}
          {active === "Overview" || active === "Reports" ? <>
            <div className="section-heading"><h2>Business overview</h2><button className="date-filter" onClick={() => setNotice("Showing all sample activity.")}>This month⌄</button></div>
            <div className="stats-grid">
              <article className="stat-card"><div className="stat-top"><span>Total leads</span><span className="stat-icon purple">↗</span></div><strong>{leads.length}</strong><small><em>Live demo</em> · all enquiries</small></article>
              <article className="stat-card"><div className="stat-top"><span>Pipeline value</span><span className="stat-icon blue">€</span></div><strong>€{pipeline.toLocaleString("en-US")}</strong><small><em>Potential</em> · open and won leads</small></article>
              <article className="stat-card"><div className="stat-top"><span>Won customers</span><span className="stat-icon green">✓</span></div><strong>{won}</strong><small><em>Converted</em> · sample workspace</small></article>
              <article className="stat-card"><div className="stat-top"><span>Follow-ups due</span><span className="stat-icon orange">◷</span></div><strong>3</strong><small><em>Needs attention</em> · example tasks</small></article>
            </div>
            <div className="dashboard-grid"><article className="panel activity-panel"><div className="panel-heading"><div><h2>Revenue activity</h2><p>Illustrative monthly performance</p></div><span className="legend"><i/> Revenue</span></div><div className="chart"><div className="chart-y"><span>€4k</span><span>€3k</span><span>€2k</span><span>€1k</span><span>€0</span></div><div className="chart-area"><div className="grid-lines"><i/><i/><i/><i/><i/></div><svg viewBox="0 0 620 190" preserveAspectRatio="none" role="img" aria-label="Illustrative revenue trend"><defs><linearGradient id="area" x1="0" x2="0" y1="0" y2="1"><stop offset="0%" stopColor="#8b7cff" stopOpacity=".25"/><stop offset="100%" stopColor="#8b7cff" stopOpacity="0"/></linearGradient></defs><path d="M0 158 C45 150 55 130 100 140 S170 110 205 119 S270 80 310 100 S380 70 415 85 S485 48 520 60 S580 28 620 35 L620 190 L0 190Z" fill="url(#area)"/><path d="M0 158 C45 150 55 130 100 140 S170 110 205 119 S270 80 310 100 S380 70 415 85 S485 48 520 60 S580 28 620 35" fill="none" stroke="#8877ff" strokeWidth="3" vectorEffect="non-scaling-stroke"/></svg><div className="chart-x"><span>1 Oct</span><span>5 Oct</span><span>10 Oct</span><span>15 Oct</span><span>20 Oct</span><span>25 Oct</span><span>31 Oct</span></div></div></div></article><article className="panel tasks-panel"><div className="panel-heading"><div><h2>Today's focus</h2><p>Keep the momentum going</p></div><span className="more">···</span></div><div className="task"><span className="task-check"/> <span><b>Follow up with Oliver</b><small>Quote sent · 10:30 AM</small></span><span className="priority high">High</span></div><div className="task"><span className="task-check"/> <span><b>Prepare office cleaning quote</b><small>Northside Offices · 1:00 PM</small></span><span className="priority medium">Medium</span></div><div className="task"><span className="task-check"/> <span><b>Review new enquiries</b><small>Inbox · 3:30 PM</small></span><span className="priority low">Low</span></div><button className="text-button" onClick={() => setActive("Tasks")}>View all tasks →</button></article></div>
          </> : active === "Leads" || active === "Customers" ? <>
            <div className="section-heading"><div><h2>{active === "Leads" ? "All enquiries" : "Customer directory"}</h2><p className="muted">Keep every customer conversation moving.</p></div><div className="table-actions"><input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Search..." aria-label="Search leads"/><button className="primary compact" onClick={() => setShowForm(true)}>＋ Add lead</button></div></div>
            <div className="panel table-panel"><div className="table-wrap"><table><thead><tr><th>CONTACT</th><th>SERVICE</th><th>VALUE</th><th>STATUS</th><th>RECEIVED</th><th>UPDATE</th></tr></thead><tbody>{filtered.map((lead) => <tr key={lead.id}><td><b>{lead.name}</b><small>{lead.company}</small></td><td>{lead.service}</td><td>€{lead.value.toLocaleString("en-US")}</td><td><span className={"pill " + lead.status.toLowerCase()}>{lead.status}</span></td><td>{lead.date}</td><td><select value={lead.status} onChange={(event) => changeStatus(lead.id, event.target.value as Lead["status"])} aria-label={"Update status for " + lead.name}><option>New</option><option>Quoted</option><option>Won</option><option>Lost</option></select></td></tr>)}</tbody></table>{filtered.length === 0 && <div className="empty">No matching records.</div>}</div></div>
          </> : <div className="empty-state panel"><div className="empty-symbol">✦</div><h2>{active} is ready for the next build step</h2><p>This area is part of the LuqOS product roadmap. The first working module is lead management.</p><button className="primary" onClick={() => setActive("Leads")}>Open lead management</button></div>}
          <footer>© 2026 LuqOS <span>Built for better business days.</span><span>Preview workspace · sample data only</span></footer>
        </div>
      </section>

      {showForm && <div className="modal-backdrop" onMouseDown={(event) => { if (event.target === event.currentTarget) setShowForm(false); }}><form className="modal" onSubmit={addLead}><div className="modal-head"><div><div className="eyebrow">NEW ENQUIRY</div><h2>Add a lead</h2></div><button type="button" className="close" onClick={() => setShowForm(false)}>×</button></div><label>Contact name<input autoFocus value={name} onChange={(event) => setName(event.target.value)} placeholder="e.g. Alex Morgan" required/></label><label>Requested service<input value={service} onChange={(event) => setService(event.target.value)} placeholder="e.g. Weekly office cleaning" required/></label><label>Estimated value (€)<input type="number" min="0" value={value} onChange={(event) => setValue(event.target.value)}/></label><div className="modal-actions"><button type="button" className="secondary" onClick={() => setShowForm(false)}>Cancel</button><button className="primary" type="submit">Create lead</button></div></form></div>}
    </main>
  );
}