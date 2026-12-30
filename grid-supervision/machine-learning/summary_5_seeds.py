"""
summary_5_seeds.py - Repeats the comparison with 5 random seeds and gives the
mean and the standard deviation of the F1 score of each method for each fault.

Why: a single training run can vary by about 0.01. With 5 runs, we know whether
a method is really better or only equivalent.

Usage (in this folder):
    python summary_5_seeds.py            trains everything again (10 to 15 minutes)
    python summary_5_seeds.py --no-train uses the .npy files already in results/

Files written in results/:
    f1_by_noise_level.csv     mean and standard deviation for each noise level
    summary_5_seeds.csv       mean over the 5 noise levels
    summary_5_seeds.png       chart with error bars
The other charts in results/ come from seed 1 (the last run).
"""
import os
import subprocess
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

SEEDS = [2, 3, 4, 5, 1]            # seed 1 last: its charts stay in the folder
METHODS = ["Thresholds", "SVM", "Random Forest", "XGBoost", "LSTM", "CNN-LSTM"]
CLASSES = ["Normal", "Phase loss", "Substation loss", "Under-frequency"]
NOISE_LEVELS = [1, 2, 3, 4, 5]
FOLDER = "results"

if "--no-train" not in sys.argv:
    for k, seed in enumerate(SEEDS, 1):
        print(f"Run {k} / {len(SEEDS)} (seed {seed}) ...", flush=True)
        r = subprocess.run([sys.executable, "compare_models.py", str(seed)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        if r.returncode != 0:
            sys.exit(f"Error during run {k}:\n{r.stderr[-2000:]}")

# seed x method x fault x noise level
F = np.stack([np.load(os.path.join(FOLDER, f"f1_noise_seed{s}.npy")) for s in SEEDS])


def write(name, lines):
    with open(os.path.join(FOLDER, name), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


# ---- each noise level
mean, std = F.mean(0), F.std(0, ddof=1)
lines = ["noise;method;" + ";".join(CLASSES)]
for b, level in enumerate(NOISE_LEVELS):
    print(f"\n================ Noise x{level} (mean F1 +/- standard deviation, 5 runs) ================")
    print(f"{'Method':15s}" + "".join(f"{c:>20s}" for c in CLASSES))
    for a, m in enumerate(METHODS):
        cells = [f"{mean[a, c, b]:.3f} +/- {std[a, c, b]:.3f}" for c in range(4)]
        print(f"{m:15s}" + "".join(f"{v:>20s}" for v in cells))
        lines.append(f"x{level};{m};" + ";".join(cells))
write("f1_by_noise_level.csv", lines)

# ---- mean over the 5 noise levels
F = F.mean(3)
mean, std = F.mean(0), F.std(0, ddof=1)
lines = ["method;fault;mean F1;standard deviation"]
for a, m in enumerate(METHODS):
    for c in range(4):
        lines.append(f"{m};{CLASSES[c]};{mean[a, c]:.3f};{std[a, c]:.3f}")
write("summary_5_seeds.csv", lines)

print("\n================ Best method per fault (all noise levels) ================")
for c in range(4):
    best = int(mean[:, c].argmax())
    # equivalent = the gap is smaller than the standard deviations
    same = [METHODS[a] for a in range(len(METHODS)) if a != best and
            mean[best, c] - mean[a, c] <= max(std[best, c], std[a, c], 0.002)]
    print(f"{CLASSES[c]:17s} -> {METHODS[best]} ({mean[best, c]:.3f} +/- {std[best, c]:.3f})"
          f"   equivalent: {', '.join(same) if same else 'none'}")

fig, ax = plt.subplots(figsize=(11, 5))
width = 0.8 / len(METHODS)
for a, m in enumerate(METHODS):
    ax.bar(np.arange(4) + a * width - 0.4 + width / 2, mean[a], width, yerr=std[a], capsize=3, label=m)
ax.set_xticks(range(4), CLASSES)
ax.set_ylim(0, 1.08)
ax.set_ylabel("Mean F1 score (noise x1 to x5)")
ax.set_title("Comparison per fault - mean and standard deviation over 5 runs")
ax.legend(ncol=3, fontsize=9, loc="lower right")
ax.grid(axis="y", alpha=0.3)
fig.tight_layout()
fig.savefig(os.path.join(FOLDER, "summary_5_seeds.png"), dpi=110)
