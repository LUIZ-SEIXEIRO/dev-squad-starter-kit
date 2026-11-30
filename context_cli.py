#!/usr/bin/env python3
"""CLI leve de gerenciamento do banco de contexto SQLite para economia de tokens."""

import argparse
import json
import sqlite3
import sys
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

DEFAULT_DB = Path("project_context.db")
DEFAULT_SCHEMA = Path("schema.sql")


def connect(db_path: Path) -> sqlite3.Connection:
    conn = sqlite3.connect(str(db_path))
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn


def cmd_init(args: argparse.Namespace) -> None:
    schema_path = Path(args.schema)
    if not schema_path.exists():
        sys.exit(f"Erro: arquivo de esquema nao encontrado: {schema_path}")
    with connect(Path(args.db)) as conn:
        conn.executescript(schema_path.read_text(encoding="utf-8"))
    print(f"Banco inicializado com sucesso em: {Path(args.db).resolve()}")


def cmd_add_demand(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        cur = conn.execute(
            """INSERT INTO demands (project_code, title, track, phase, owner)
               VALUES (?, ?, ?, ?, ?)""",
            (args.project, args.title, args.track, args.phase, args.owner),
        )
        print(json.dumps({"demand_id": cur.lastrowid, "status": "created"}, ensure_ascii=False))


def cmd_add_task(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        cur = conn.execute(
            """INSERT INTO micro_tasks (demand_id, agent, objective, target_files, acceptance_criteria)
               VALUES (?, ?, ?, ?, ?)""",
            (args.demand_id, args.agent, args.objective, args.files, args.criteria),
        )
        print(json.dumps({"micro_task_id": cur.lastrowid, "status": "created"}, ensure_ascii=False))


def cmd_update_task(args: argparse.Namespace) -> None:
    fields = ["updated_at = datetime('now', 'localtime')"]
    values = []
    if args.status:
        fields.append("status = ?")
        values.append(args.status)
    if args.first_pass_qa is not None:
        fields.append("first_pass_qa = ?")
        values.append(args.first_pass_qa)
    if args.add_rework:
        fields.append("rework_count = rework_count + 1")
    values.append(args.task_id)
    with connect(Path(args.db)) as conn:
        conn.execute(f"UPDATE micro_tasks SET {', '.join(fields)} WHERE id = ?", values)
    print(json.dumps({"micro_task_id": args.task_id, "status": "updated"}, ensure_ascii=False))


def cmd_add_decision(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        cur = conn.execute(
            """INSERT INTO decisions (demand_id, topic, decision_summary, rationale, approved_by_user)
               VALUES (?, ?, ?, ?, ?)""",
            (args.demand_id, args.topic, args.summary, args.rationale, 1 if args.approved else 0),
        )
        print(json.dumps({"decision_id": cur.lastrowid, "status": "created"}, ensure_ascii=False))


def cmd_add_bug(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        cur = conn.execute(
            """INSERT INTO bugs (demand_id, micro_task_id, severity, repro_steps, suspected_files, found_by)
               VALUES (?, ?, ?, ?, ?, ?)""",
            (args.demand_id, args.task_id, args.severity, args.repro, args.files, args.found_by),
        )
        print(json.dumps({"bug_id": cur.lastrowid, "status": "created"}, ensure_ascii=False))


def cmd_add_handoff(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        cur = conn.execute(
            """INSERT INTO handoffs (demand_id, from_agent, to_agent, summary_short, artifacts_changed)
               VALUES (?, ?, ?, ?, ?)""",
            (args.demand_id, args.from_agent, args.to_agent, args.summary, args.artifacts),
        )
        print(json.dumps({"handoff_id": cur.lastrowid, "status": "created"}, ensure_ascii=False))


def cmd_add_lesson(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        cur = conn.execute(
            """INSERT INTO lessons (category, rule_text, source_bug_or_event)
               VALUES (?, ?, ?)""",
            (args.category, args.rule, args.source),
        )
        print(json.dumps({"lesson_id": cur.lastrowid, "status": "created"}, ensure_ascii=False))


def cmd_snapshot(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        demands = [
            dict(r)
            for r in conn.execute(
                "SELECT id, project_code, title, track, phase, status FROM demands WHERE status = 'active' ORDER BY id DESC LIMIT 5"
            )
        ]
        open_tasks = [
            dict(r)
            for r in conn.execute(
                "SELECT id, demand_id, agent, objective, status, target_files FROM micro_tasks WHERE status != 'done' ORDER BY id ASC LIMIT 10"
            )
        ]
        open_bugs = [
            dict(r)
            for r in conn.execute(
                "SELECT id, demand_id, severity, repro_steps, found_by FROM bugs WHERE status = 'open' ORDER BY CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END LIMIT 10"
            )
        ]
        recent_decisions = [
            dict(r)
            for r in conn.execute(
                "SELECT id, topic, decision_summary, approved_by_user FROM decisions ORDER BY id DESC LIMIT 5"
            )
        ]
        active_lessons = [
            dict(r)
            for r in conn.execute(
                "SELECT category, rule_text FROM lessons WHERE active = 1 ORDER BY id DESC LIMIT 10"
            )
        ]
    runtime_profile = None
    rt_path = Path("local_runtime.json")
    if rt_path.exists():
        try:
            rt = json.loads(rt_path.read_text(encoding="utf-8"))
            runtime_profile = {
                "profile": rt.get("recommended_profile"),
                "ram_gb": rt.get("hardware", {}).get("ram_total_gb"),
                "preferred_drive": rt.get("hardware", {}).get("preferred_cache_drive"),
            }
        except Exception:
            runtime_profile = None

    payload = {
        "runtime_profile": runtime_profile,
        "active_demands": demands,
        "open_micro_tasks": open_tasks,
        "open_bugs": open_bugs,
        "recent_decisions": recent_decisions,
        "active_lessons": active_lessons,
    }
    print(json.dumps(payload, indent=2, ensure_ascii=False))


def cmd_scorecard(args: argparse.Namespace) -> None:
    with connect(Path(args.db)) as conn:
        qa_stats = conn.execute(
            """SELECT COUNT(*) AS evaluated,
                      COALESCE(SUM(CASE WHEN first_pass_qa = 1 THEN 1 ELSE 0 END), 0) AS passed_first_try,
                      COALESCE(SUM(rework_count), 0) AS total_reworks
               FROM micro_tasks WHERE first_pass_qa IS NOT NULL"""
        ).fetchone()
        bug_stats = conn.execute(
            """SELECT COUNT(*) AS total_bugs,
                      COALESCE(SUM(CASE WHEN severity IN ('critical', 'high') THEN 1 ELSE 0 END), 0) AS critical_high,
                      COALESCE(SUM(CASE WHEN found_by = 'bug-hunter-qa' AND severity IN ('critical', 'high') THEN 1 ELSE 0 END), 0) AS caught_by_bug_hunter
               FROM bugs"""
        ).fetchone()

    evaluated = qa_stats["evaluated"]
    first_pass_rate = round((qa_stats["passed_first_try"] / evaluated) * 100, 1) if evaluated else 0.0
    result = {
        "tasks_evaluated_by_qa": evaluated,
        "first_pass_qa_rate_pct": first_pass_rate,
        "total_rework_rounds": qa_stats["total_reworks"],
        "total_bugs_logged": bug_stats["total_bugs"],
        "critical_high_bugs": bug_stats["critical_high"],
        "critical_high_caught_by_bug_hunter": bug_stats["caught_by_bug_hunter"],
    }
    print(json.dumps(result, indent=2, ensure_ascii=False))


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Gerenciador leve de contexto SQLite para a Dev Squad.")
    p.add_argument("--db", default=str(DEFAULT_DB), help="Caminho do arquivo SQLite.")
    sub = p.add_subparsers(dest="command", required=True)

    s_init = sub.add_parser("init", help="Inicializa o banco SQLite.")
    s_init.add_argument("--schema", default=str(DEFAULT_SCHEMA))
    s_init.set_defaults(func=cmd_init)

    s_dem = sub.add_parser("add-demand", help="Registra uma demanda.")
    s_dem.add_argument("--project", required=True)
    s_dem.add_argument("--title", required=True)
    s_dem.add_argument("--track", choices=["hotfix", "feature", "new_product"], default="feature")
    s_dem.add_argument("--phase", default="discovery")
    s_dem.add_argument("--owner", default="")
    s_dem.set_defaults(func=cmd_add_demand)

    s_task = sub.add_parser("add-task", help="Registra uma micro-task.")
    s_task.add_argument("--demand-id", type=int, required=True)
    s_task.add_argument("--agent", required=True)
    s_task.add_argument("--objective", required=True)
    s_task.add_argument("--files", default="[]")
    s_task.add_argument("--criteria", required=True)
    s_task.set_defaults(func=cmd_add_task)

    s_upd = sub.add_parser("update-task", help="Atualiza status ou metrica QA de uma micro-task.")
    s_upd.add_argument("--task-id", type=int, required=True)
    s_upd.add_argument("--status", choices=["todo", "in_progress", "review", "done", "blocked"])
    s_upd.add_argument("--first-pass-qa", type=int, choices=[0, 1])
    s_upd.add_argument("--add-rework", action="store_true")
    s_upd.set_defaults(func=cmd_update_task)

    s_dec = sub.add_parser("add-decision", help="Registra decisao arquitetural ou executiva.")
    s_dec.add_argument("--demand-id", type=int)
    s_dec.add_argument("--topic", required=True)
    s_dec.add_argument("--summary", required=True)
    s_dec.add_argument("--rationale", default="")
    s_dec.add_argument("--approved", action="store_true")
    s_dec.set_defaults(func=cmd_add_decision)

    s_bug = sub.add_parser("add-bug", help="Registra um bug encontrado.")
    s_bug.add_argument("--demand-id", type=int, required=True)
    s_bug.add_argument("--task-id", type=int)
    s_bug.add_argument("--severity", choices=["critical", "high", "medium", "low"], required=True)
    s_bug.add_argument("--repro", required=True)
    s_bug.add_argument("--files", default="[]")
    s_bug.add_argument("--found-by", default="bug-hunter-qa")
    s_bug.set_defaults(func=cmd_add_bug)

    s_ho = sub.add_parser("add-handoff", help="Registra passagem de bastao curta.")
    s_ho.add_argument("--demand-id", type=int, required=True)
    s_ho.add_argument("--from-agent", required=True)
    s_ho.add_argument("--to-agent", required=True)
    s_ho.add_argument("--summary", required=True)
    s_ho.add_argument("--artifacts", default="[]")
    s_ho.set_defaults(func=cmd_add_handoff)

    s_les = sub.add_parser("add-lesson", help="Registra uma licao aprendida preventiva.")
    s_les.add_argument("--category", default="general")
    s_les.add_argument("--rule", required=True)
    s_les.add_argument("--source", default="")
    s_les.set_defaults(func=cmd_add_lesson)

    s_snap = sub.add_parser("snapshot", help="Exporta snapshot compacto de contexto.")
    s_snap.set_defaults(func=cmd_snapshot)

    s_sc = sub.add_parser("scorecard", help="Exibe indicadores de qualidade do projeto.")
    s_sc.set_defaults(func=cmd_scorecard)

    return p


if __name__ == "__main__":
    parser = build_parser()
    parsed = parser.parse_args()
    parsed.func(parsed)
