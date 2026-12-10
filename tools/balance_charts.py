"""Zeichnet Diagramme aus docs/balance/*.csv (nach tests/balance_run.gd)."""
import csv, json, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

def read(p):
    rows = list(csv.DictReader(open(p)))
    return rows

pop = read("docs/balance/einwohner.csv"); prices = read("docs/balance/preise.csv")
regions = {r["id"]: r for r in json.load(open("data/maps/rhein_ruhr.json"))["regions"]}
years = [int(r["year"]) for r in pop]
fig, axes = plt.subplots(1, 2, figsize=(13, 5.2))
ax = axes[0]
cols = plt.cm.tab10.colors
for i, rid in enumerate(["koeln", "elberfeld", "duesseldorf", "essen", "dortmund", "duisburg", "bochum", "muenster"]):
    c = cols[i % 10]
    ax.plot(years, [int(r[rid]) / 1000 for r in pop], color=c, label=rid)
    t = regions[rid]
    if "pop_1880" in t:
        ax.plot([1836, 1880], [t["pop"] / 1000, t["pop_1880"] / 1000], color=c, linestyle=":", linewidth=1)
        ax.scatter([1880], [t["pop_1880"] / 1000], color=c, s=18)
ax.set_title("Einwohner (Tsd.): Linie = Simulation, Punkt = echt 1880")
ax.legend(fontsize=8, ncol=2); ax.grid(alpha=.3)
ax = axes[1]
for i, g in enumerate([k for k in prices[0] if k != "year"]):
    ax.plot([int(r["year"]) for r in prices], [float(r[g]) for r in prices], color=cols[i % 10], label=g)
ax.axhline(1, color="k", linewidth=.8); ax.set_ylim(0, 1.8)
ax.set_title("Preis / Grundpreis"); ax.legend(fontsize=8, ncol=3); ax.grid(alpha=.3)
fig.suptitle("Balance-Lauf 1836–1880 ohne Spieler")
fig.tight_layout(); fig.savefig("docs/balance/balance_1836_1880.png", dpi=110)
print("ok")
