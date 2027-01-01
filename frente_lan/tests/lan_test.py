#!/usr/bin/env python3
"""Prueba de sala LAN: N procesos reales del juego se descubren, eligen anfitrión y juegan con bots.
Uso: tests/lan_test.py [escenario ...]   (GODOT=/ruta/a/godot)
"""
import json, os, signal, subprocess, sys, tempfile, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOM = int(os.environ.get("ROOM", "1")) # salas aisladas: se pueden correr escenarios en paralelo
GODOT = os.environ.get("GODOT", "godot")
fails = 0

def ok(c, what):
    global fails
    print(("  ok     " if c else "  FALLA  ") + what)
    fails += not c

def launch(tmp, name, score, quit_s, wait=2.5, *extra):
    rep = os.path.join(tmp, name + ".json")
    log = open(os.path.join(tmp, name + ".log"), "w")
    p = subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--max-fps", "60", "--", "--auto", "--local", "--pilot",
        f"--room={ROOM}", f"--name={name}", f"--score={score}", f"--quit={quit_s}", f"--wait={wait}", f"--report={rep}", *extra],
        stdout=log, stderr=subprocess.STDOUT)
    return {"p": p, "rep": rep, "log": log.name, "name": name}

def finish(ds):
    out = {}
    for d in ds:
        try: d["p"].wait(90)
        except subprocess.TimeoutExpired: d["p"].kill()
        txt = open(d["log"]).read()
        errs = [l for l in txt.splitlines() if "ERROR" in l]
        ok(not errs, f"{d['name']}: sin errores de ejecución" + ("" if not errs else "\n" + "\n".join(txt.splitlines()[:40])))
        out[d["name"]] = json.load(open(d["rep"])) if os.path.exists(d["rep"]) else {}
    return out

def sala(tmp):
    """REQ-001-1/2/3/5, REQ-002-1, REQ-003-1/2: el más potente es anfitrión; todos ven lo mismo."""
    r = finish([launch(tmp, "Gama-baja", 500, 32), launch(tmp, "Tope", 2600, 32), launch(tmp, "Media", 1200, 32)])
    ok([n for n in r if r[n].get("host")] == ["Tope"], "el más potente es el único anfitrión")
    ok(all(x.get("phase") == "playing" and x.get("humans") == 3 for x in r.values()), "los tres están en la misma partida")
    ok(len({x.get("map") for x in r.values()}) == 1 and len({x.get("soldiers") for x in r.values()}) == 1, "mismo mapa y mismos combatientes")
    ok(all(x.get("mine", 0) >= 2 for x in r.values()), "cada teléfono simula parte de los bots: " + str({n: r[n].get("mine") for n in r}))
    ok(r["Media"].get("states_rx", 0) > 1000, "fluyen estados por la red")
    h, c = r["Tope"]["pos"], r["Media"]["pos"]
    far = [i for i in h if i in c and h[i][2] and c[i][2] and ((h[i][0]-c[i][0])**2 + (h[i][1]-c[i][1])**2)**.5 > 25]
    ok(len(far) <= 1, f"posiciones coincidentes entre teléfonos (desvíos: {far})")
    kb = {n: r[n]["bytes_out"] / r[n]["secs"] / 1024 for n in r}
    ok(kb["Tope"] < 120 and kb["Media"] < 12, "tráfico bajo, KB/s de subida: " + str({n: round(v, 1) for n, v in kb.items()}))
    ok(sum(r["Tope"]["score"]) > 0, f"hay combate: {r['Tope']['score']}")
    print("        simulación ms/paso:", {n: round(r[n]["sim_ms"], 2) for n in r}, "| bajas:", r["Tope"]["score"], "| vehículos usados:", {n: r[n]["stats"]["seats"] for n in r})

def caida(tmp):
    """REQ-001-7: si se apaga el anfitrión, los demás eligen otro y siguen."""
    top = launch(tmp, "Tope", 2600, 60)
    rest = [launch(tmp, "B", 1500, 38), launch(tmp, "C", 900, 38)]
    time.sleep(13)
    top["p"].send_signal(signal.SIGKILL); top["p"].wait()
    r = finish(rest)
    ok(r["B"].get("host") is True and r["C"].get("host") is False, "el segundo más potente toma el lugar")
    ok(all(x.get("phase") == "playing" and x.get("humans") == 2 for x in r.values()), "los que quedan juegan juntos")

def tarde(tmp):
    """REQ-001-5, REQ-003-4: quien llega tarde entra a la partida en curso."""
    a = [launch(tmp, "A", 1000, 30), launch(tmp, "B", 800, 30)]
    time.sleep(11)
    a.append(launch(tmp, "Tarde", 5000, 18))
    r = finish(a)
    ok(r["A"].get("host") is True and r["Tarde"].get("host") is False, "no se roba la partida en curso")
    ok(r["Tarde"].get("soldiers", 0) >= 6 and r["Tarde"].get("map") == r["A"].get("map"), "recibe el estado completo")

def solo(tmp):
    """REQ-003-2, REQ-006-4: un solo teléfono juega contra bots, en los dos escenarios."""
    r = finish([launch(tmp, "Solo", 2000, 40, 1, "--map=" + os.environ.get("MAP", "1"))])["Solo"]
    ok(r.get("host") and r.get("humans") == 1 and r.get("soldiers") == 17, f"completa con bots ({r.get('soldiers')})")
    ok(sum(r.get("score", [0])) >= 3, f"los bots combaten: {r.get('score')}")
    print("        ms/paso:", round(r["sim_ms"], 2), "| vehículos usados:", r["stats"]["seats"])

def vehiculos(tmp):
    """REQ-005-2: cada vehículo se sube, se mueve y (si vuela) despega."""
    global ROOM
    ds = []
    for t in ["buggy", "tank", "heli", "plane", "drone"]:
        ROOM += 1
        ds.append(launch(tmp, t, 400, 42, 1, "--ride=" + t, "--map=1"))
    r = finish(ds)
    for t, x in r.items():
        q = x.get("ride", {})
        ok(q.get("secs", 0) > 4 and q.get("dist", 0) > 30, f"{t}: " + str({k: round(v, 1) for k, v in q.items() if k != "type"}))
    for t, h in {"heli": 12, "plane": 15, "drone": 5}.items():
        ok(r[t]["ride"]["max_alt"] > h, f"{t} vuela")

if __name__ == "__main__":
    for s in sys.argv[1:] or ["sala", "caida", "tarde", "solo", "vehiculos"]:
        print("==", s, "==")
        with tempfile.TemporaryDirectory() as t:
            globals()[s](t)
    print("FALLAS:", fails)
    sys.exit(bool(fails))
