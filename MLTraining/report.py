"""Render only aggregate evaluation outputs."""
import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

root = Path(__file__).resolve().parent / "reports"
result = json.loads((root / "metrics.json").read_text())
models = result["models"]
names = dict(NB="Multinomial NB", LR="Logistic regression", SVM="Linear SVM")
rows = ["# Held-out SMS evaluation", "",
        f"**Selected on validation · {names[result['selected']]}**",
        f"Version {result['version']} · {result['system']}", "",
        "## Balanced operating point", "",
        "| Model | Accuracy | Precision | Recall | F1 | False positive rate | FP | FN | Model bytes | Median µs | p95 µs |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"]
fig, axes = plt.subplots(1, 2, figsize=(11, 4.8), layout="constrained")
for (name, entry), color, style in zip(models.items(), ["#996017", "#006e68", "#4259ae"], [":", "-", "--"]):
    t = entry["test"]["balanced"]
    runtime = entry["python_us"]
    rows.append(f"| {names[name]} | {t['accuracy']:.2%} | {t['precision']:.2%} | {t['recall']:.2%} | "
                f"{t['f1']:.4f} | {t['fpr']:.3%} | {t['fp']} | {t['fn']} | {entry['bytes']:,} | "
                f"{runtime['median']:.1f} | {runtime['p95']:.1f} |")
    recall, precision, _ = np.loadtxt(root / (name+".csv"), skiprows=1, delimiter=",").T
    for ax in axes:
        ax.step(recall, precision, where="post", color=color, linestyle=style, linewidth=2,
                label=f"{names[name]}  AP {entry['average_precision']:.3f}")
        ax.scatter(t["recall"], t["precision"], color=color, s=25)
for ax, bounds, title in zip(axes, [(0, 0), (.6, .8)], ["Full precision–recall curve", "High-precision region"]):
    ax.set(xlim=(bounds[0], 1.01), ylim=(bounds[1], 1.01), title=title, xlabel="Recall", ylabel="Precision")
    ax.grid(alpha=.2)
    ax.spines[["top", "right"]].set_visible(False)
axes[0].legend(loc="lower left", frameon=False)
fig.savefig(root / "precision-recall.png", dpi=160)
rows.extend(["", "![Test precision and recall curves](precision-recall.png)", "",
             "Dots mark Balanced. LR and SVM overlap at this operating point. AP denotes average precision.",
             "Timing includes feature extraction and the calibrated sparse dot product, measured one message at a time over three test passes in Python. "
             "It excludes Core ML loading, iPhone execution, UI and rules. Sizes are uncompiled Core ML exports.", "",
             "## Selection and sensitivity", "",
             "| Model | Mode | Cutoff | Validation FP | Validation recall | Test FP | Test TP | Test recall | Test precision |",
             "|---|---|---:|---:|---:|---:|---:|---:|---:|"])
for name, entry in models.items():
    for mode, t in entry["test"].items():
        v = entry["validation"][mode]
        rows.append(f"| {name} | {mode} | {t['threshold']:.3f} | {v['fp']} | {v['recall']:.2%} | "
                    f"{t['fp']} | {t['tp']} | {t['recall']:.2%} | {t['precision']:.2%} |")
rows.extend(["", "The held-out split contains 643 legitimate and 90 spam messages. The validation split contains 643 legitimate and 89 spam messages. "
             "Validation false-positive budgets do not guarantee future performance. Even Conservative flagged one held-out legitimate message. "
             "These metrics evaluate the model alone, before sender overrides, category rules and phishing checks.", "",
             "[Full metrics including Brier scores](metrics.json) · [NB](NB.csv) · [LR](LR.csv) · [SVM](SVM.csv) · [Method and limitations](../README.md)"])
(root / "README.md").write_text("\n".join(rows)+"\n")
