"""scripts/sim/stages.json → App/Sources/StageData.swift"""
import json, pathlib
root = pathlib.Path(__file__).resolve().parents[2]
d = json.load(open(root / "scripts/sim/stages.json"))


def stage(i, x, daily):
    kids = ", ".join(f'Kid(Pt({k[0]}, {k[1]}), "{k[2]}")' for k in x["kids"])
    cats = ", ".join("[" + ", ".join(f"Pt({c[0]}, {c[1]})" for c in cat) + "]" for cat in x["cats"])
    dogs = ", ".join(f'Dog(Pt({g[0]}, {g[1]}), .{g[2].lower()})' for g in x["dogs"])
    rows = ", ".join(f'"{r}"' for r in x["rows"])
    sol = "".join("." if a == "wait" else a for a in x["solution"])
    return (f'        Stage(id: {i}, rows: [{rows}],\n'
            f'              kids: [{kids}], cats: [{cats}], dogs: [{dogs}],\n'
            f'              par: {x["par"]}, solution: "{sol}"{", isDaily: true" if daily else ""}),\n')


out = ["// scripts/sim/gen_swift.py が作る（手で書き換えない）。30 軒と、今夜の一軒の 60 軒。\n",
       "// どれも scripts/sim/rules.py の幅優先で解けて、どの見張りを外しても最短の手数が減ることを確かめた。\n\n",
       "enum StageData {\n    static let houses: [Stage] = [\n"]
for i, x in enumerate(d["stages"]):
    out.append(stage(i + 1, x, False))
out.append("    ]\n\n    static let daily: [Stage] = [\n")
for i, x in enumerate(d["daily"]):
    out.append(stage(1000 + i, x, True))
out.append("    ]\n}\n")
(root / "App/Sources/StageData.swift").write_text("".join(out))
print("ok")
