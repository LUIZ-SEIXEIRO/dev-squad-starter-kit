-- Banco de Contexto Estruturado - Dev Squad Starter Kit v3 (SQLite)
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS demands (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    project_code TEXT NOT NULL,
    title TEXT NOT NULL,
    track TEXT NOT NULL CHECK (track IN ('hotfix', 'feature', 'new_product')),
    phase TEXT NOT NULL DEFAULT 'discovery',
    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'paused', 'done', 'cancelled')),
    owner TEXT DEFAULT '',
    updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
);

CREATE TABLE IF NOT EXISTS micro_tasks (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    demand_id INTEGER NOT NULL,
    agent TEXT NOT NULL,
    objective TEXT NOT NULL,
    target_files TEXT DEFAULT '[]',
    dependencies TEXT DEFAULT '[]',
    acceptance_criteria TEXT NOT NULL,
    first_pass_qa INTEGER DEFAULT NULL CHECK (first_pass_qa IN (0, 1)),
    rework_count INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'todo' CHECK (status IN ('todo', 'in_progress', 'review', 'done', 'blocked')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
    FOREIGN KEY (demand_id) REFERENCES demands(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS decisions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    demand_id INTEGER,
    topic TEXT NOT NULL,
    decision_summary TEXT NOT NULL,
    rationale TEXT DEFAULT '',
    approved_by_user INTEGER NOT NULL DEFAULT 0 CHECK (approved_by_user IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
    FOREIGN KEY (demand_id) REFERENCES demands(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS bugs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    demand_id INTEGER NOT NULL,
    micro_task_id INTEGER,
    severity TEXT NOT NULL CHECK (severity IN ('critical', 'high', 'medium', 'low')),
    repro_steps TEXT NOT NULL,
    suspected_files TEXT DEFAULT '[]',
    found_by TEXT NOT NULL DEFAULT 'bug-hunter-qa',
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'fixed', 'verified')),
    created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
    FOREIGN KEY (demand_id) REFERENCES demands(id) ON DELETE CASCADE,
    FOREIGN KEY (micro_task_id) REFERENCES micro_tasks(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS file_map (
    path TEXT PRIMARY KEY,
    role TEXT NOT NULL,
    last_modified_by TEXT DEFAULT '',
    summary_one_line TEXT NOT NULL,
    updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
);

CREATE TABLE IF NOT EXISTS handoffs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    demand_id INTEGER NOT NULL,
    from_agent TEXT NOT NULL,
    to_agent TEXT NOT NULL,
    summary_short TEXT NOT NULL,
    artifacts_changed TEXT DEFAULT '[]',
    created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
    FOREIGN KEY (demand_id) REFERENCES demands(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS lessons (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    category TEXT NOT NULL DEFAULT 'general',
    rule_text TEXT NOT NULL,
    source_bug_or_event TEXT DEFAULT '',
    active INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
);
