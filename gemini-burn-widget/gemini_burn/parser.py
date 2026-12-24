"""
Módulo de Varredura e Cálculo de Métricas do Antigravity & Gemini Burn.
Lê os registros do Antigravity (~/.gemini/antigravity-ide/brain/) com cache
incremental baseado em mtime e unifica com as chamadas de API salvas no SQLite.
"""

import os
import glob
import json
import re
import threading
from datetime import datetime, timezone, timedelta
from typing import Dict, Any, List, Optional

from . import tracker

# Configuração e caminhos padrão
CONFIG_DIR = os.path.expanduser("~/.gemini-burn")
CONFIG_PATH = os.path.join(CONFIG_DIR, "config.json")
DEFAULT_CONFIG = {
    "daily_request_limit": 500,
    "daily_token_limit": 50_000_000,
    "context_window_limit": 512_000,
    "five_hour_token_limit": 40_000_000,
    "weekly_token_limit": 200_000_000,
    "refresh_interval_sec": 5,
    "always_on_top": True,
    "chars_per_token": 4.0,
    "port": 5678,
    "theme": "dark_modern"
}

# Cache de arquivos para leitura incremental rápida
_FILE_CACHE: Dict[str, Dict[str, Any]] = {}

# Dia selecionado no histórico de 7 dias (None = Hoje / ao vivo)
_SELECTED_DAY_LOCK = threading.Lock()
_SELECTED_DAY: Optional[str] = None


def get_selected_day() -> Optional[str]:
    with _SELECTED_DAY_LOCK:
        return _SELECTED_DAY


def set_selected_day(date_str: Optional[str]) -> Optional[str]:
    global _SELECTED_DAY
    today_key = datetime.now().astimezone().strftime("%Y-%m-%d")
    cleaned = (date_str or "").strip()
    with _SELECTED_DAY_LOCK:
        if not cleaned or cleaned.lower() == "today" or cleaned == today_key:
            _SELECTED_DAY = None
        elif re.fullmatch(r"\d{4}-\d{2}-\d{2}", cleaned):
            # Toggle: clicar no mesmo dia volta para Hoje
            _SELECTED_DAY = None if _SELECTED_DAY == cleaned else cleaned
        return _SELECTED_DAY

def load_config() -> Dict[str, Any]:
    os.makedirs(CONFIG_DIR, exist_ok=True)
    if os.path.exists(CONFIG_PATH):
        try:
            with open(CONFIG_PATH, "r", encoding="utf-8") as f:
                data = json.load(f)
                cfg = DEFAULT_CONFIG.copy()
                cfg.update(data)
                return cfg
        except Exception:
            pass
    # Se não existe, cria padrão
    try:
        with open(CONFIG_PATH, "w", encoding="utf-8") as f:
            json.dump(DEFAULT_CONFIG, f, indent=2)
    except Exception:
        pass
    return DEFAULT_CONFIG.copy()

ALLOWED_CONFIG_KEYS = set(DEFAULT_CONFIG.keys()) | {"pinned"}


def save_config(new_cfg: Dict[str, Any]):
    os.makedirs(CONFIG_DIR, exist_ok=True)
    cfg = load_config()
    if isinstance(new_cfg, dict):
        filtered = {k: v for k, v in new_cfg.items() if k in ALLOWED_CONFIG_KEYS}
        cfg.update(filtered)
    with open(CONFIG_PATH, "w", encoding="utf-8") as f:
        json.dump(cfg, f, indent=2)
    return cfg

def format_tokens(n: int) -> str:
    """Formata contagem de tokens em notação compacta (K, M, B)."""
    if n >= 1_000_000_000:
        return f"{n / 1_000_000_000:.2f}B"
    if n >= 1_000_000:
        return f"{n / 1_000_000:.2f}M"
    if n >= 1_000:
        return f"{n / 1_000:.1f}K"
    return str(n)


def format_reset_countdown(td: timedelta) -> str:
    """Formata tempo restante para reset de janela (ex: 4h 12m ou 6d 2h)."""
    total_secs = max(0, int(td.total_seconds()))
    days = total_secs // 86400
    hours = (total_secs % 86400) // 3600
    mins = (total_secs % 3600) // 60
    if days > 0:
        return f"{days}d {hours}h"
    if hours > 0:
        return f"{hours}h {mins}m"
    return f"{mins}m"

def get_time_ago(dt: datetime) -> str:
    """Gera texto amigável de tempo decorrido em português."""
    now = datetime.now(dt.tzinfo or timezone.utc)
    diff = now - dt
    secs = int(diff.total_seconds())
    if secs < 0:
        return "agora mesmo"
    if secs < 60:
        return f"há {secs}s"
    mins = secs // 60
    if mins < 60:
        return f"há {mins}m"
    hours = mins // 60
    if hours < 24:
        return f"há {hours}h"
    days = hours // 24
    return f"há {days}d"

def parse_transcript_file(file_path: str, chars_per_tok: float = 4.0):
    """
    Analisa um arquivo transcript_full.jsonl ou transcript.jsonl.
    Retorna chamadas detalhadas com timestamp, tokens e modelo.
    """
    global _FILE_CACHE
    mtime = os.path.getmtime(file_path)
    size = os.path.getsize(file_path)

    # Checagem de cache
    cache_entry = _FILE_CACHE.get(file_path)
    if cache_entry and cache_entry["mtime"] == mtime and cache_entry["size"] == size:
        return cache_entry["data"]

    events = []
    tools_count = 0
    models_found = {}
    accumulated_chars = 0
    latest_event_dt = None
    steps_count = 0
    latest_context_tokens = 0
    latest_cache_read = 0
    latest_step_cost = 0.0
    cat_chars = {"assistant": 0, "tool_results": 0, "user_input": 0, "system": 0}
    speed_samples = []
    prev_dt = None

    try:
        with open(file_path, "r", encoding="utf-8", errors="ignore") as f:
            for line in f:
                if not line.strip():
                    continue
                try:
                    row = json.loads(line)
                except Exception:
                    continue

                steps_count += 1
                stype = row.get("type")
                source = row.get("source")
                content = row.get("content") or ""
                thinking = row.get("thinking") or ""
                c_len = len(content) + len(thinking)
                accumulated_chars += c_len

                if stype == "PLANNER_RESPONSE":
                    cat_chars["assistant"] += c_len
                elif stype == "USER_INPUT":
                    cat_chars["user_input"] += c_len
                elif stype == "SYSTEM_MESSAGE":
                    cat_chars["system"] += c_len
                else:
                    cat_chars["tool_results"] += c_len

                # Rastreamento de modelo especificado
                if stype == "USER_INPUT" and "Model Selection" in content:
                    match = re.search(r"Model Selection\` from .*? to ([^\n]+?)\.(?:\s|$)", content)
                    if match:
                        mod = match.group(1).strip()
                        models_found[mod] = models_found.get(mod, 0) + 1

                # Ferramentas executadas pelo agente
                if source == "MODEL" and stype not in ("PLANNER_RESPONSE",):
                    tools_count += 1
                elif stype == "PLANNER_RESPONSE" and isinstance(row.get("tool_calls"), list):
                    tools_count += len(row["tool_calls"])

                row_dt = None
                cat = row.get("created_at")
                if cat:
                    try:
                        row_dt = datetime.fromisoformat(cat.replace("Z", "+00:00")).astimezone()
                    except Exception:
                        row_dt = None

                # Cada resposta do planejador é uma requisição enviada ao Gemini
                if stype == "PLANNER_RESPONSE" and row_dt is not None:
                    dt_local = row_dt
                    if latest_event_dt is None or dt_local > latest_event_dt:
                        latest_event_dt = dt_local

                    # Se o log já contém tokens exatos reportados pelo Antigravity, usa-os
                    if "input_tokens" in row and row["input_tokens"] is not None:
                        in_tokens = int(row.get("input_tokens") or 0)
                        out_tokens = int(row.get("output_tokens") or 0)
                    else:
                        in_tokens = int(accumulated_chars / chars_per_tok)
                        out_tokens = int(c_len / chars_per_tok)

                    cache_read = int(row.get("cache_read_tokens") or 0)
                    total_in = in_tokens + cache_read
                    latest_context_tokens = total_in + out_tokens
                    latest_cache_read = cache_read

                    step_cost = (in_tokens * 0.30 + cache_read * 0.03 + out_tokens * 2.50) / 1_000_000.0
                    latest_step_cost = step_cost

                    if prev_dt is not None and out_tokens > 0:
                        elapsed = (dt_local - prev_dt).total_seconds()
                        if 0.4 <= elapsed <= 120.0:
                            speed_samples.append(out_tokens / elapsed)

                    events.append({
                        "dt": dt_local,
                        "tokens_in": total_in,
                        "tokens_out": out_tokens,
                        "cache_read": cache_read,
                        "total_tokens": total_in + out_tokens,
                        "cost_usd": step_cost
                    })

                if row_dt is not None:
                    prev_dt = row_dt
    except Exception:
        pass

    result = {
        "events": events,
        "tools_count": tools_count,
        "models": models_found,
        "latest_dt": latest_event_dt,
        "steps_count": steps_count,
        "latest_context_tokens": latest_context_tokens,
        "latest_cache_read": latest_cache_read,
        "latest_step_cost": latest_step_cost,
        "cat_chars": cat_chars,
        "speed_samples": speed_samples
    }

    _FILE_CACHE[file_path] = {
        "mtime": mtime,
        "size": size,
        "data": result
    }
    return result

def collect_metrics() -> Dict[str, Any]:
    """Coleta e compila todas as métricas em formato unificado para UI/API."""
    config = load_config()
    chars_per_tok = float(config.get("chars_per_token", 4.0))
    daily_req_limit = int(config.get("daily_request_limit", 500))

    # 1. Localizar todos os diretórios brain do Antigravity (~/.gemini/*/brain + caminhos Windows)
    candidate_dirs = glob.glob(os.path.expanduser(os.path.join("~", ".gemini", "*", "brain")))
    candidate_dirs += [
        os.path.expanduser(os.path.join("~", ".gemini", "antigravity", "brain")),
        os.path.expanduser(os.path.join("~", ".gemini", "antigravity-ide", "brain")),
    ]
    for env_var in ("USERPROFILE", "LOCALAPPDATA", "APPDATA"):
        env_base = os.environ.get(env_var)
        if env_base:
            candidate_dirs += glob.glob(os.path.join(env_base, ".gemini", "*", "brain"))
            candidate_dirs.append(os.path.join(env_base, ".gemini", "antigravity", "brain"))

    brain_dirs: List[str] = []
    seen_dirs = set()
    for path in candidate_dirs:
        norm = os.path.normpath(path)
        if os.path.isdir(norm) and norm not in seen_dirs:
            seen_dirs.add(norm)
            brain_dirs.append(norm)

    # Mapear as conversas ativas/arquivadas unificadas
    conv_map: Dict[str, str] = {}
    for b_dir in brain_dirs:
        for conv_path in glob.glob(os.path.join(b_dir, "*")):
            if not os.path.isdir(conv_path):
                continue
            conv_id = os.path.basename(conv_path)
            logs_dir = os.path.join(conv_path, ".system_generated", "logs")
            if not os.path.exists(logs_dir):
                continue
            tf = os.path.join(logs_dir, "transcript_full.jsonl")
            t = os.path.join(logs_dir, "transcript.jsonl")
            target_file = tf if os.path.exists(tf) else (t if os.path.exists(t) else None)
            if target_file:
                # Se já vimos esse conv_id em outro diretório, mantém o arquivo com mtime mais recente
                if conv_id not in conv_map or os.path.getmtime(target_file) > os.path.getmtime(conv_map[conv_id]):
                    conv_map[conv_id] = target_file

    daily_map = {}
    weekly_map = {}
    all_models = {}
    total_tools = 0
    active_conv_id = None
    active_parsed = None
    latest_activity_dt = None

    now_local = datetime.now().astimezone()
    one_hour_ago = now_local - timedelta(hours=1)
    five_hours_ago = now_local - timedelta(hours=5)
    reqs_last_hour = 0
    tokens_last_hour = 0
    five_h_reqs = 0
    five_h_tokens = 0
    five_h_cost = 0.0
    oldest_5h_dt = None
    today_cost = 0.0
    weekly_cost = 0.0
    all_speed_samples = []

    context_limit = int(config.get("context_window_limit", 512_000))
    five_h_token_limit = int(config.get("five_hour_token_limit", 40_000_000))
    weekly_token_limit = int(config.get("weekly_token_limit", 200_000_000))
    start_of_week_dt = (now_local - timedelta(days=now_local.weekday())).replace(
        hour=0, minute=0, second=0, microsecond=0
    )

    # Processar dados de cada conversa
    for conv_id, t_file in conv_map.items():
        parsed = parse_transcript_file(t_file, chars_per_tok=chars_per_tok)
        
        total_tools += parsed["tools_count"]
        for m_name, count in parsed["models"].items():
            all_models[m_name] = all_models.get(m_name, 0) + count

        if parsed["latest_dt"]:
            if latest_activity_dt is None or parsed["latest_dt"] > latest_activity_dt:
                latest_activity_dt = parsed["latest_dt"]
                active_conv_id = conv_id
                active_parsed = parsed

        for ev in parsed["events"]:
            dt = ev["dt"]
            d_str = dt.strftime("%Y-%m-%d")
            w_str = dt.strftime("%Y-W%W")
            ev_cost = ev.get("cost_usd", 0.0)

            if dt >= one_hour_ago:
                reqs_last_hour += 1
                tokens_last_hour += ev["total_tokens"]

            if dt >= five_hours_ago:
                five_h_reqs += 1
                five_h_tokens += ev["total_tokens"]
                five_h_cost += ev_cost
                if oldest_5h_dt is None or dt < oldest_5h_dt:
                    oldest_5h_dt = dt

            if dt.date() == now_local.date():
                today_cost += ev_cost

            if dt >= start_of_week_dt:
                weekly_cost += ev_cost

            if d_str not in daily_map:
                daily_map[d_str] = {"reqs": 0, "tokens_in": 0, "tokens_out": 0, "cost_usd": 0.0}
            daily_map[d_str]["reqs"] += 1
            daily_map[d_str]["tokens_in"] += ev["tokens_in"]
            daily_map[d_str]["tokens_out"] += ev["tokens_out"]
            daily_map[d_str]["cost_usd"] += ev_cost

            if w_str not in weekly_map:
                weekly_map[w_str] = {"reqs": 0, "tokens_in": 0, "tokens_out": 0}
            weekly_map[w_str]["reqs"] += 1
            weekly_map[w_str]["tokens_in"] += ev["tokens_in"]
            weekly_map[w_str]["tokens_out"] += ev["tokens_out"]

        all_speed_samples.extend(parsed.get("speed_samples", []))

    # 2. Mesclar dados de chamadas manuais/avulsas do SQLite
    try:
        api_summary = tracker.get_api_calls_summary()
        for d_str, val in api_summary["daily"].items():
            if d_str not in daily_map:
                daily_map[d_str] = {"reqs": 0, "tokens_in": 0, "tokens_out": 0, "cost_usd": 0.0}
            daily_map[d_str]["reqs"] += val["reqs"]
            daily_map[d_str]["tokens_in"] += val["tokens_in"]
            daily_map[d_str]["tokens_out"] += val["tokens_out"]
            daily_map[d_str]["cost_usd"] += float(val.get("cost_usd", 0.0))

        for w_str, val in api_summary["weekly"].items():
            if w_str not in weekly_map:
                weekly_map[w_str] = {"reqs": 0, "tokens_in": 0, "tokens_out": 0}
            weekly_map[w_str]["reqs"] += val["reqs"]
            weekly_map[w_str]["tokens_in"] += val["tokens_in"]
            weekly_map[w_str]["tokens_out"] += val["tokens_out"]
    except Exception:
        pass

    # 3. Métricas de Hoje
    today_key = now_local.strftime("%Y-%m-%d")
    t_data = daily_map.get(today_key, {"reqs": 0, "tokens_in": 0, "tokens_out": 0})

    t_in = t_data["tokens_in"]
    t_out = t_data["tokens_out"]
    t_total = t_in + t_out
    daily_pct = min(100.0, round((t_data["reqs"] / max(1, daily_req_limit)) * 100, 1))

    # 4. Histórico dos últimos 7 dias (para mini-gráfico e métrica da semana móvel)
    days_labels = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]
    last_7_days = []
    for i in range(6, -1, -1):
        target_day = now_local - timedelta(days=i)
        t_key = target_day.strftime("%Y-%m-%d")
        day_weekday = days_labels[target_day.weekday()]
        day_stat = daily_map.get(t_key, {"reqs": 0, "tokens_in": 0, "tokens_out": 0, "cost_usd": 0.0})
        is_today = (i == 0)
        d_in = day_stat["tokens_in"]
        d_out = day_stat["tokens_out"]
        d_total = d_in + d_out
        d_pct = min(100.0, round((day_stat["reqs"] / max(1, daily_req_limit)) * 100, 1))
        last_7_days.append({
            "date": t_key,
            "date_short": target_day.strftime("%d/%m"),
            "label": "Hoje" if is_today else day_weekday,
            "reqs": day_stat["reqs"],
            "tokens": d_total,
            "tokens_fmt": format_tokens(d_total),
            "tokens_in_fmt": format_tokens(d_in),
            "tokens_out_fmt": format_tokens(d_out),
            "cost_usd": round(day_stat.get("cost_usd", 0.0), 2),
            "pct": d_pct,
            "is_today": is_today
        })

    # Métricas da Semana Calendário (Inicia na Segunda-feira às 00:00:00 até o momento atual)
    start_of_week_date = (now_local - timedelta(days=now_local.weekday())).date()
    w_reqs = 0
    w_total = 0
    for d_str, d_val in daily_map.items():
        try:
            d_obj = datetime.strptime(d_str, "%Y-%m-%d").date()
            if start_of_week_date <= d_obj <= now_local.date():
                w_reqs += d_val["reqs"]
                w_total += (d_val["tokens_in"] + d_val["tokens_out"])
        except Exception:
            pass

    # Harmonia total de rótulo e cor (Apple HIG):
    # - < 50% (Verde): Ativo ⚡ (ou Ocioso 💤 se sem atividade recente)
    # - 50% a 69% (Amarelo): Moderado ⚡
    # - >= 70% (Vermelho): Fervendo 🔥
    if daily_pct >= 70:
        pace_label = "Fervendo 🔥"
        pace_class = "fire"
    elif daily_pct >= 50:
        pace_label = "Moderado ⚡"
        pace_class = "moderate"
    elif reqs_last_hour > 0:
        pace_label = "Ativo ⚡"
        pace_class = "active"
    else:
        pace_label = "Ocioso 💤"
        pace_class = "idle"

    # Modelo dominante
    model_name = "Gemini 3.8 Flash"
    if all_models:
        model_name = max(all_models.items(), key=lambda x: x[1])[0]

    time_ago_str = get_time_ago(latest_activity_dt) if latest_activity_dt else "nenhuma"

    # 5. Context Window da sessão ativa
    ctx_used = active_parsed["latest_context_tokens"] if active_parsed else 0
    ctx_cache_read = active_parsed["latest_cache_read"] if active_parsed else 0
    ctx_pct = min(100.0, round((ctx_used / max(1, context_limit)) * 100, 1))
    cat_c = active_parsed["cat_chars"] if active_parsed else {"assistant": 0, "tool_results": 0, "user_input": 0, "system": 0}
    total_cat_c = max(1, sum(cat_c.values()))
    ctx_assistant = int(round(ctx_used * (cat_c["assistant"] / total_cat_c)))
    ctx_tools = int(round(ctx_used * (cat_c["tool_results"] / total_cat_c)))
    ctx_user = int(round(ctx_used * (cat_c["user_input"] / total_cat_c)))
    ctx_system = max(0, ctx_used - ctx_assistant - ctx_tools - ctx_user)

    # 6. Quotas (Janela 5h e Semanal)
    five_h_pct = min(100.0, round((five_h_tokens / max(1, five_h_token_limit)) * 100, 1))
    weekly_tok_pct = min(100.0, round((w_total / max(1, weekly_token_limit)) * 100, 1))
    five_h_reset_td = (oldest_5h_dt + timedelta(hours=5) - now_local) if oldest_5h_dt else timedelta(hours=5)
    next_monday_dt = start_of_week_dt + timedelta(days=7)
    weekly_reset_td = next_monday_dt - now_local

    # 7. Performance e Custo
    active_speeds = active_parsed.get("speed_samples", []) if active_parsed else []
    output_speed = round(active_speeds[-1], 1) if active_speeds else 0.0
    avg_speed = round(sum(all_speed_samples) / len(all_speed_samples), 1) if all_speed_samples else 0.0
    step_cost = round(active_parsed.get("latest_step_cost", 0.0), 3) if active_parsed else 0.0
    steps_count = active_parsed.get("steps_count", 0) if active_parsed else 0
    cache_hit_pct = round((ctx_cache_read / max(1, ctx_used)) * 100, 1) if ctx_used > 0 else 0.0

    metrics_result = {
        "status": "connected",
        "updated_at": now_local.strftime("%H:%M:%S"),
        "today": {
            "reqs": t_data["reqs"],
            "tokens_in": t_in,
            "tokens_out": t_out,
            "total_tokens": t_total,
            "tokens_in_fmt": format_tokens(t_in),
            "tokens_out_fmt": format_tokens(t_out),
            "total_tokens_fmt": format_tokens(t_total),
            "limit": daily_req_limit,
            "pct": daily_pct
        },
        "week": {
            "reqs": w_reqs,
            "total_tokens": w_total,
            "total_tokens_fmt": format_tokens(w_total)
        },
        "pace": {
            "reqs_hour": reqs_last_hour,
            "tokens_hour_fmt": format_tokens(tokens_last_hour),
            "label": pace_label,
            "class": pace_class
        },
        "session": {
            "active_conv": active_conv_id or "idle",
            "active_conv_short": (active_conv_id[:8] + "...") if active_conv_id else "idle",
            "model": model_name,
            "tools_count": total_tools,
            "last_active": time_ago_str
        },
        "context_window": {
            "used": ctx_used,
            "used_fmt": format_tokens(ctx_used),
            "limit": context_limit,
            "limit_fmt": format_tokens(context_limit),
            "pct": ctx_pct,
            "cache_read_fmt": format_tokens(ctx_cache_read),
            "cache_hit_pct": cache_hit_pct,
            "breakdown": {
                "assistant": ctx_assistant,
                "assistant_fmt": format_tokens(ctx_assistant),
                "tool_results": ctx_tools,
                "tool_results_fmt": format_tokens(ctx_tools),
                "user_input": ctx_user,
                "user_input_fmt": format_tokens(ctx_user),
                "system": ctx_system,
                "system_fmt": format_tokens(ctx_system)
            }
        },
        "quotas": {
            "five_hour": {
                "reqs": five_h_reqs,
                "tokens": five_h_tokens,
                "tokens_fmt": format_tokens(five_h_tokens),
                "cost_usd": round(five_h_cost, 2),
                "pct": five_h_pct,
                "resets_in": format_reset_countdown(five_h_reset_td)
            },
            "weekly": {
                "reqs": w_reqs,
                "tokens": w_total,
                "tokens_fmt": format_tokens(w_total),
                "cost_usd": round(weekly_cost, 2),
                "pct": weekly_tok_pct,
                "resets_in": format_reset_countdown(weekly_reset_td)
            }
        },
        "performance": {
            "output_speed_tok_s": output_speed,
            "avg_speed_tok_s": avg_speed,
            "step_cost_usd": step_cost,
            "today_cost_usd": round(today_cost, 2),
            "steps_count": steps_count
        },
        "sparkline": last_7_days,
        "selected_day": get_selected_day(),
        "config": config
    }

    # Persiste em cache JSON para consumo instantâneo pela extensão GNOME
    try:
        stats_file = os.path.join(CONFIG_DIR, "stats.json")
        with open(stats_file, "w", encoding="utf-8") as sf:
            json.dump(metrics_result, sf, indent=2)
    except Exception:
        pass

    return metrics_result

