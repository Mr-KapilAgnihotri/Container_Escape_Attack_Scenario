import os
import sqlite3
import subprocess
from flask import Flask, request, render_template, redirect, url_for, session

app = Flask(__name__)

app.secret_key = os.environ.get("SECRET_KEY", "dev-only-not-secret")

app.config.update(
    SESSION_COOKIE_SAMESITE="None",
    SESSION_COOKIE_SECURE=True,
)

DB_PATH = os.path.join(os.path.dirname(__file__), "users.db")

def init_db():
    # user table creation with vuln 1
    conn = sqlite3.connect(DB_PATH)
    conn.execute(
        "CREATE TABLE IF NOT EXISTS users (username TEXT PRIMARY KEY, password TEXT)"
    )
    # Weak default credentials
    conn.execute("INSERT OR IGNORE INTO users VALUES (?, ?)", ("admin", "admin123"))
    conn.commit()
    conn.close()


@app.route("/", methods=["GET", "POST"])
def login():
    error = None
    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")
        conn = sqlite3.connect(DB_PATH)
        # Login is NOT SQL-injectable.
        cur = conn.execute(
            "SELECT username FROM users WHERE username = ? AND password = ?",
            (username, password),
        )
        row = cur.fetchone()
        conn.close()
        if row:
            session["user"] = username
            return redirect(url_for("diagnostics"))
        error = "Invalid credentials"
    return render_template("login.html", error=error)



@app.route("/diagnostics", methods=["GET", "POST"])
def diagnostics():
    """The diagnostics tool. Vuln 2 (command injection) lives here."""
    if "user" not in session:
        return redirect(url_for("login"))

    output = None
    if request.method == "POST":
        host = request.form.get("host", "")
        for bad in [";", "&&"]:
            host = host.replace(bad, "")
        # The injection point for shell command.
        cmd = "ping -c 1 " + host
        try:
            result = subprocess.run(
                cmd, shell=True, capture_output=True, text=True, timeout=10
            )
            output = result.stdout + result.stderr
        except subprocess.TimeoutExpired:
            output = "Diagnostic timed out."

    # Flag1 - on getting past the login(Vuln1).a flag is showen on the dashboard and its value is injected per deployment via the FLAG_1 env var.
    flag1 = os.environ.get("FLAG_1", "FLAG1_PLACEHOLDER")
    return render_template(
        "diagnostics.html", output=output, user=session["user"], flag1=flag1
    )


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))



# Seed the DB at import so it works under gunicorn too.
init_db()
# Local test without Docker.
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)

