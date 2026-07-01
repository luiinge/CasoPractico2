#!/usr/bin/env python3
"""
Todo List — app de demostración para AKS con persistencia en SQLite.
Los datos se guardan en /data/todos.db (montado como PVC en Kubernetes).
Si el pod se reinicia, los todos siguen ahí porque el fichero persiste en el disco.
"""

import json
import os
import sqlite3
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT     = int(os.getenv("PORT", 8080))
DATA_DIR = "/data"
DB_PATH  = os.path.join(DATA_DIR, "todos.db")


# ---------------------------------------------------------------------------
# Base de datos
# ---------------------------------------------------------------------------

def get_db():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row  # devuelve filas como dicts
    return conn


def init_db():
    os.makedirs(DATA_DIR, exist_ok=True)
    with get_db() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS todos (
                id          INTEGER PRIMARY KEY AUTOINCREMENT,
                title       TEXT NOT NULL,
                description TEXT,
                created_at  TEXT DEFAULT (datetime('now'))
            )
        """)
    print("Base de datos inicializada.", flush=True)


# ---------------------------------------------------------------------------
# HTML de la interfaz
# ---------------------------------------------------------------------------

HTML = """<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Todo List — CP2</title>
  <style>
    *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

    body {
      min-height: 100vh;
      background: linear-gradient(135deg, #0f0c29, #302b63, #24243e);
      font-family: 'Segoe UI', system-ui, sans-serif;
      color: #fff;
      padding: 2rem;
    }

    h1 {
      text-align: center;
      font-size: 1.8rem;
      margin-bottom: 0.4rem;
      background: linear-gradient(90deg, #a78bfa, #67e8f9);
      -webkit-background-clip: text;
      -webkit-text-fill-color: transparent;
      background-clip: text;
    }

    .subtitle {
      text-align: center;
      font-size: 0.8rem;
      color: rgba(255,255,255,0.35);
      margin-bottom: 2rem;
      letter-spacing: 0.05em;
    }

    .card {
      background: rgba(255,255,255,0.07);
      border: 1px solid rgba(255,255,255,0.15);
      border-radius: 16px;
      padding: 1.5rem;
      max-width: 640px;
      margin: 0 auto 1.5rem;
    }

    .form-row { display: flex; flex-direction: column; gap: 0.75rem; }

    input, textarea {
      background: rgba(255,255,255,0.08);
      border: 1px solid rgba(255,255,255,0.2);
      border-radius: 8px;
      padding: 0.6rem 0.9rem;
      color: #fff;
      font-size: 0.95rem;
      width: 100%;
      outline: none;
      transition: border-color 0.2s;
    }
    input:focus, textarea:focus { border-color: #a78bfa; }
    textarea { resize: vertical; min-height: 70px; }
    ::placeholder { color: rgba(255,255,255,0.35); }

    button.add {
      background: linear-gradient(90deg, #6c63ff, #3ecfcf);
      border: none;
      border-radius: 8px;
      padding: 0.65rem 1.5rem;
      color: #fff;
      font-size: 0.95rem;
      font-weight: 600;
      cursor: pointer;
      align-self: flex-end;
      transition: opacity 0.2s;
    }
    button.add:hover { opacity: 0.85; }

    .todo-item {
      display: flex;
      justify-content: space-between;
      align-items: flex-start;
      gap: 1rem;
      padding: 1rem 0;
      border-bottom: 1px solid rgba(255,255,255,0.08);
    }
    .todo-item:last-child { border-bottom: none; }

    .todo-title { font-weight: 600; margin-bottom: 0.2rem; }
    .todo-desc  { font-size: 0.85rem; color: rgba(255,255,255,0.6); }
    .todo-date  { font-size: 0.72rem; color: rgba(255,255,255,0.3); margin-top: 0.3rem; }

    button.del {
      background: rgba(239,68,68,0.2);
      border: 1px solid rgba(239,68,68,0.4);
      border-radius: 6px;
      color: #fca5a5;
      font-size: 0.8rem;
      padding: 0.3rem 0.7rem;
      cursor: pointer;
      white-space: nowrap;
      flex-shrink: 0;
      transition: background 0.2s;
    }
    button.del:hover { background: rgba(239,68,68,0.4); }

    .empty { text-align: center; color: rgba(255,255,255,0.3); padding: 1.5rem 0; }

    .todo-item.removing { opacity: 0; transition: opacity 0.2s; }
    button.add:disabled { opacity: 0.5; cursor: not-allowed; }

    .spinner {
      display: inline-block;
      width: 14px; height: 14px;
      border: 2px solid rgba(255,255,255,0.3);
      border-top-color: #fff;
      border-radius: 50%;
      animation: spin 0.6s linear infinite;
      vertical-align: middle;
      margin-right: 6px;
    }
    @keyframes spin { to { transform: rotate(360deg); } }
  </style>
</head>
<body>
  <h1>Todo List</h1>
  <p class="subtitle">Caso Práctico 2 · Luis Iñesta Gelabert · AKS + PVC</p>

  <div class="card">
    <div class="form-row">
      <input id="title"       type="text"     placeholder="Título">
      <textarea id="desc"                     placeholder="Descripción (opcional)"></textarea>
      <button class="add" onclick="addTodo()">Añadir</button>
    </div>
  </div>

  <div class="card" id="list-card">
    <div id="list"><div class="empty"><span class="spinner"></span>Cargando...</div></div>
  </div>

  <script>
    // Carga inicial desde el servidor
    async function load() {
      const res  = await fetch('/api/todos');
      const data = await res.json();
      render(data);
    }

    // Renderiza el array de todos en el DOM
    function render(todos) {
      const list = document.getElementById('list');
      if (!todos.length) {
        list.innerHTML = '<div class="empty">No hay tareas todavía.</div>';
        return;
      }
      list.innerHTML = todos.map(t => `
        <div class="todo-item" id="item-${t.id}">
          <div>
            <div class="todo-title">${esc(t.title)}</div>
            <div class="todo-desc">${esc(t.description || '')}</div>
            <div class="todo-date">${t.created_at || 'ahora'}</div>
          </div>
          <button class="del" onclick="del(${t.id}, this)">Eliminar</button>
        </div>`).join('');
    }

    async function addTodo() {
      const titleEl = document.getElementById('title');
      const descEl  = document.getElementById('desc');
      const btn     = document.querySelector('button.add');
      const title   = titleEl.value.trim();
      const desc    = descEl.value.trim();
      if (!title) return;

      // Actualización optimista: añadir al DOM antes de que responda el servidor
      const tempId  = 'temp-' + Date.now();
      const list    = document.getElementById('list');
      const empty   = list.querySelector('.empty');
      if (empty) empty.remove();
      const div = document.createElement('div');
      div.className = 'todo-item';
      div.id = 'item-' + tempId;
      div.innerHTML = `
        <div>
          <div class="todo-title">${esc(title)}</div>
          <div class="todo-desc">${esc(desc)}</div>
          <div class="todo-date">ahora</div>
        </div>
        <button class="del" disabled>Eliminar</button>`;
      list.prepend(div);

      titleEl.value = '';
      descEl.value  = '';
      btn.disabled  = true;

      // Llamada al servidor en segundo plano
      const res  = await fetch('/api/todos', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ title, description: desc })
      });
      const data = await res.json();

      // Reemplazar el item temporal con el real (ID correcto y fecha real)
      const real = document.getElementById('item-' + tempId);
      if (real) {
        real.id = 'item-' + data.id;
        real.querySelector('button.del').disabled = false;
        real.querySelector('button.del').setAttribute('onclick', `del(${data.id}, this)`);
        real.querySelector('.todo-date').textContent = data.created_at || 'ahora';
      }

      btn.disabled = false;
    }

    async function del(id, btn) {
      const item = document.getElementById('item-' + id);

      // Actualización optimista: ocultar el item antes de que responda el servidor
      if (item) {
        item.classList.add('removing');
        setTimeout(() => item.remove(), 200);
      }

      // Comprobar si la lista ha quedado vacía
      setTimeout(() => {
        const list = document.getElementById('list');
        if (!list.querySelector('.todo-item')) {
          list.innerHTML = '<div class="empty">No hay tareas todavía.</div>';
        }
      }, 250);

      // Llamada al servidor en segundo plano
      fetch(`/api/todos/${id}`, { method: 'DELETE' });
    }

    function esc(s) {
      return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
    }

    load();
  </script>
</body>
</html>"""


# ---------------------------------------------------------------------------
# Servidor HTTP
# ---------------------------------------------------------------------------

class Handler(BaseHTTPRequestHandler):

    def log_message(self, fmt, *args):
        print(fmt % args, flush=True)

    # --- helpers -----------------------------------------------------------

    def send_json(self, data, status=200):
        body = json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", len(body))
        self.end_headers()
        self.wfile.write(body)

    def read_json(self):
        length = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(length))

    # --- GET ---------------------------------------------------------------

    def do_GET(self):
        if self.path == "/":
            body = HTML.encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", len(body))
            self.end_headers()
            self.wfile.write(body)

        elif self.path == "/api/todos":
            with get_db() as conn:
                rows = conn.execute(
                    "SELECT id, title, description, created_at FROM todos ORDER BY id DESC"
                ).fetchall()
            self.send_json([dict(r) for r in rows])

        else:
            self.send_json({"error": "Not found"}, 404)

    # --- POST --------------------------------------------------------------

    def do_POST(self):
        if self.path == "/api/todos":
            data = self.read_json()
            title = (data.get("title") or "").strip()
            desc  = (data.get("description") or "").strip()
            if not title:
                self.send_json({"error": "title es obligatorio"}, 400)
                return
            with get_db() as conn:
                cur = conn.execute(
                    "INSERT INTO todos (title, description) VALUES (?, ?)", (title, desc)
                )
                todo_id = cur.lastrowid
            self.send_json({"id": todo_id, "title": title, "description": desc}, 201)
        else:
            self.send_json({"error": "Not found"}, 404)

    # --- DELETE ------------------------------------------------------------

    def do_DELETE(self):
        # Ruta esperada: /api/todos/<id>
        parts = self.path.strip("/").split("/")
        if len(parts) == 3 and parts[0] == "api" and parts[1] == "todos":
            try:
                todo_id = int(parts[2])
            except ValueError:
                self.send_json({"error": "ID inválido"}, 400)
                return
            with get_db() as conn:
                conn.execute("DELETE FROM todos WHERE id = ?", (todo_id,))
            self.send_json({"deleted": todo_id})
        else:
            self.send_json({"error": "Not found"}, 404)


# ---------------------------------------------------------------------------

if __name__ == "__main__":
    init_db()
    print(f"Servidor escuchando en :{PORT}", flush=True)
    HTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
