"""
compare_models.py - Fault diagnosis on a 3-zone grid with machine learning.

Compares 6 methods on dataset.mat, which is built by ../matlab/ml_build_dataset.m:
    0. Thresholds     (same logic as the S7-1500 PLC)  -> reference
    1. SVM            (classical ML)
    2. Random Forest  (classical ML, set of trees)
    3. XGBoost        (classical ML, boosting)
    4. LSTM           (deep learning, reads the curve over time)
    5. CNN-LSTM       (hybrid deep learning)

Usage (in this folder):
    python compare_models.py [seed]

Files written in results/:
    scores_per_fault.csv        precision / recall / F1 of each method for each fault
    noise_per_fault.csv         F1 of each fault when the noise goes from x1 to x5
    f1_per_fault.png            comparison chart
    confusion_<method>.png      confusion matrices
    noise_per_fault.png         F1 against the sensor noise
    detection_time.png          detection rate against the time since the fault
    feature_importance.png      which measurements matter most (Random Forest)
    f1_noise_seed<seed>.npy     used by summary_5_seeds.py
"""
import os
import sys

os.environ["TF_CPP_MIN_LOG_LEVEL"] = "2"
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import scipy.io as sio
import tensorflow as tf
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import confusion_matrix, precision_recall_fscore_support
from sklearn.model_selection import GridSearchCV, GroupKFold, GroupShuffleSplit, StratifiedGroupKFold
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.svm import SVC
from tensorflow import keras
from xgboost import XGBClassifier

SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 1   # summary_5_seeds.py tries 5 of them
np.random.seed(SEED)
tf.random.set_seed(SEED)
CLASSES = ["Normal", "Phase loss", "Substation loss", "Under-frequency"]
SIGNALS = ["V1", "V2", "V3", "Unbalance", "Freq"]
NOISE_LEVELS = [1, 2, 3, 4, 5]            # sensor noise x1 .. x5
FOLDER = "results"
os.makedirs(FOLDER, exist_ok=True)


def save_figure(fig, name):
    fig.tight_layout()
    fig.savefig(os.path.join(FOLDER, name), dpi=110)
    plt.close(fig)


def save_text(name, lines):
    with open(os.path.join(FOLDER, name), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


# ------------------------------------------------------------------- data
base = sio.loadmat("dataset.mat")
X = base["X"].astype(np.float32)           # N x 30 x 5
y = base["y"].ravel().astype(int)          # 0..3
meta = base["meta"]
dt = float(np.squeeze(base["dt"]))
W = X.shape[1]
n_after = np.where(meta[:, 1] > 0, W + 1 - meta[:, 1], 0)   # samples after the fault
print(f"Dataset: {X.shape[0]} windows of {W} samples, {X.shape[2]} signals")

# Split GROUPED by simulation: all the windows that come from one Simulink
# simulation (same hour, column 1 of meta) go EITHER to training OR to test.
# Otherwise the test set would contain near-copies of the training windows (leakage).
groups = np.round(meta[:, 0] * 6).astype(int)         # hour -> simulation number
sgkf = StratifiedGroupKFold(n_splits=3, shuffle=True, random_state=SEED)
i_train, i_test = next(sgkf.split(X, y, groups))      # ~2/3 training, ~1/3 test
assert not set(groups[i_train]) & set(groups[i_test])
print(f"Training: {len(i_train)} windows   Test: {len(i_test)} windows "
      f"({len(set(groups[i_test]))} hours never seen in training)\n")

# validation set of the neural networks (early stopping): also split by simulation
gss = GroupShuffleSplit(n_splits=1, test_size=0.15, random_state=SEED)
j_fit, j_val = next(gss.split(i_train, groups=groups[i_train]))
i_fit, i_val = i_train[j_fit], i_train[j_val]

rng = np.random.default_rng(SEED)
sigma = np.array([0.5, 0.5, 0.5, 0.2, 0.01], dtype=np.float32)   # normal sensor noise


def add_noise(Xw, factor):
    """Raise the sensor noise to `factor` times its normal level."""
    Xn = Xw.copy()
    if factor > 1:
        Xn += (np.sqrt(factor**2 - 1) * sigma * rng.standard_normal(Xn.shape)).astype(np.float32)
        Xn[:, :, 3] = np.abs(Xn[:, :, 3])
    return Xn


def features(Xw):
    """Features of each signal for the classical models (8 x 5 = 40)."""
    d = np.diff(Xw, axis=1)
    f = [Xw.mean(1), Xw.std(1), Xw.min(1), Xw.max(1), Xw[:, 0], Xw[:, -1],
         Xw[:, -1] - Xw[:, 0], np.abs(d).max(1)]
    return np.concatenate(f, axis=1)


def thresholds(Xw):
    """Same logic as FB_Surveillance in the PLC (EN 50160 / ENTSO-E limits)."""
    v, unbalance, f = Xw[:, :, 0:3], Xw[:, :, 3], Xw[:, :, 4]
    p = np.zeros(len(Xw), dtype=int)
    p[(f < 49.0).any(1)] = 3
    p[(unbalance > 3.0).any(1)] = 1
    p[(v < 10.0).any((1, 2))] = 2
    return p


# scaling of the curves for deep learning (statistics of the training set only)
mu = X[i_train].reshape(-1, 5).mean(0)
sd = X[i_train].reshape(-1, 5).std(0) + 1e-6


def scale(Xw):
    return (Xw - mu) / sd


def lstm():
    return keras.Sequential([
        keras.Input((W, 5)),
        keras.layers.LSTM(64),
        keras.layers.Dropout(0.2),
        keras.layers.Dense(32, activation="relu"),
        keras.layers.Dense(4, activation="softmax")])


def cnn_lstm():
    return keras.Sequential([
        keras.Input((W, 5)),
        keras.layers.Conv1D(32, 3, padding="same", activation="relu"),
        keras.layers.MaxPooling1D(2),
        keras.layers.LSTM(64),
        keras.layers.Dropout(0.2),
        keras.layers.Dense(32, activation="relu"),
        keras.layers.Dense(4, activation="softmax")])


def train_network(build):
    m = build()
    m.compile(optimizer=keras.optimizers.Adam(1e-3),
              loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    stop = keras.callbacks.EarlyStopping(patience=8, restore_best_weights=True)
    m.fit(scale(X[i_fit]), y[i_fit], validation_data=(scale(X[i_val]), y[i_val]),
          epochs=80, batch_size=32, callbacks=[stop], verbose=0)
    return lambda Xw: m.predict(scale(Xw), verbose=0).argmax(1)


# ---------------------------------------------------------------- methods
F_train = features(X[i_train])
methods = {"Thresholds": thresholds}


def tune(name, model, grid):
    """Grid search with cross-validation grouped by simulation, on the training
    set only: the test set is never seen."""
    print(f"Training {name} (grid search) ...")
    gs = GridSearchCV(model, grid, scoring="f1_macro", cv=GroupKFold(n_splits=3), n_jobs=-1)
    gs.fit(F_train, y[i_train], groups=groups[i_train])
    print(f"   best settings: {gs.best_params_}")
    return gs.best_estimator_


svm = tune("SVM", make_pipeline(StandardScaler(), SVC(random_state=SEED)),
           {"svc__C": [1, 10, 100], "svc__gamma": ["scale", 0.01, 0.1]})
methods["SVM"] = lambda Xw: svm.predict(features(Xw))

rf = tune("Random Forest", RandomForestClassifier(n_estimators=300, random_state=SEED),
          {"max_depth": [None, 10], "min_samples_leaf": [1, 3]})
methods["Random Forest"] = lambda Xw: rf.predict(features(Xw))

xgb = tune("XGBoost", XGBClassifier(n_estimators=300, random_state=SEED, verbosity=0),
           {"max_depth": [3, 6], "learning_rate": [0.05, 0.2]})
methods["XGBoost"] = lambda Xw: xgb.predict(features(Xw))

print("Training LSTM ...")
methods["LSTM"] = train_network(lstm)

print("Training CNN-LSTM ...")
methods["CNN-LSTM"] = train_network(cnn_lstm)
names = list(methods)

# ------------------------------------------------- scores with normal noise
Xt, yt = X[i_test], y[i_test]
pred = {n: methods[n](Xt) for n in names}

lines = ["method;fault;precision;recall;F1"]
F1 = np.zeros((len(names), 4))
for a, n in enumerate(names):
    p, r, f, _ = precision_recall_fscore_support(yt, pred[n], labels=range(4), average=None, zero_division=0)
    F1[a] = f
    for c in range(4):
        lines.append(f"{n};{CLASSES[c]};{p[c]:.3f};{r[c]:.3f};{f[c]:.3f}")
save_text("scores_per_fault.csv", lines)

print("\n================ F1 score per fault (test set) ================")
print(f"{'Method':15s}" + "".join(f"{c:>17s}" for c in CLASSES) + f"{'Mean':>10s}")
for a, n in enumerate(names):
    print(f"{n:15s}" + "".join(f"{v:17.3f}" for v in F1[a]) + f"{F1[a].mean():10.3f}")

fig, ax = plt.subplots(figsize=(10, 5))
width = 0.8 / len(names)
for a, n in enumerate(names):
    ax.bar(np.arange(4) + a * width - 0.4 + width / 2, F1[a], width, label=n)
ax.set_xticks(range(4), CLASSES)
ax.set_ylim(0, 1.05)
ax.set_ylabel("F1 score")
ax.set_title("Comparison of the methods per fault (test set, normal noise)")
ax.legend(ncol=3, fontsize=9, loc="lower right")
ax.grid(axis="y", alpha=0.3)
save_figure(fig, "f1_per_fault.png")

for n in names:
    cm = confusion_matrix(yt, pred[n], labels=range(4))
    fig, ax = plt.subplots(figsize=(5.5, 4.5))
    ax.imshow(cm, cmap="Blues")
    for i in range(4):
        for j in range(4):
            ax.text(j, i, cm[i, j], ha="center", va="center",
                    color="white" if cm[i, j] > cm.max() / 2 else "black")
    ax.set_xticks(range(4), CLASSES, rotation=25, ha="right", fontsize=8)
    ax.set_yticks(range(4), CLASSES, fontsize=8)
    ax.set_xlabel("Predicted fault")
    ax.set_ylabel("Real fault")
    ax.set_title(f"Confusion matrix - {n}")
    save_figure(fig, f"confusion_{n.replace(' ', '_')}.png")

# ------------------------------------------------ scores with more noise
F1n = np.zeros((len(names), 4, len(NOISE_LEVELS)))
for b, factor in enumerate(NOISE_LEVELS):
    Xb = add_noise(Xt, factor)
    for a, n in enumerate(names):
        F1n[a, :, b] = precision_recall_fscore_support(yt, methods[n](Xb), labels=range(4),
                                                       average=None, zero_division=0)[2]
np.save(os.path.join(FOLDER, f"f1_noise_seed{SEED}.npy"), F1n)   # for summary_5_seeds.py

lines = ["method;fault;" + ";".join(f"noise x{f}" for f in NOISE_LEVELS) + ";mean"]
print("\n================ F1 score per fault, noise x1 -> x5 ================")
for c in range(4):
    print(CLASSES[c])
    for a, n in enumerate(names):
        print(f"   {n:15s}" + "".join(f"{v:7.2f}" for v in F1n[a, c]) + f"   mean {F1n[a, c].mean():.3f}")
        lines.append(f"{n};{CLASSES[c]};" + ";".join(f"{v:.3f}" for v in F1n[a, c]) + f";{F1n[a, c].mean():.3f}")
save_text("noise_per_fault.csv", lines)

fig, axs = plt.subplots(1, 4, figsize=(17, 4.5), sharey=True)
for c in range(4):
    for a, n in enumerate(names):
        axs[c].plot([f"x{f}" for f in NOISE_LEVELS], F1n[a, c], marker="o", label=n)
    axs[c].set_title(CLASSES[c])
    axs[c].set_xlabel("Sensor noise")
    axs[c].grid(alpha=0.3)
axs[0].set_ylabel("F1 score")
axs[0].set_ylim(0, 1.05)
axs[3].legend(fontsize=8)
save_figure(fig, "noise_per_fault.png")

# -------------------------------- detection rate against the time since the fault
na = n_after[i_test]
ranges = [(2, 4), (5, 8), (9, 14), (15, 25)]
labels = [f"{a*dt:.1f}-{b*dt:.1f} s" for a, b in ranges]
fig, axs = plt.subplots(1, 3, figsize=(14, 4.5), sharey=True)
print("\n================ Detection rate, by time since the fault ================")
for k, c in enumerate([1, 2, 3]):
    print(CLASSES[c])
    for n in names:
        rates = []
        for a, b in ranges:
            m = (yt == c) & (na >= a) & (na <= b)
            rates.append((pred[n][m] == c).mean() if m.any() else np.nan)
        axs[k].plot(labels, rates, marker="o", label=n)
        print(f"   {n:15s}" + "".join(f"{t:8.2f}" for t in rates))
    axs[k].set_title(CLASSES[c])
    axs[k].set_xlabel("Time since the fault")
    axs[k].grid(alpha=0.3)
axs[0].set_ylabel("Detection rate")
axs[0].set_ylim(0, 1.05)
axs[2].legend(fontsize=8)
save_figure(fig, "detection_time.png")

# ------------------------------------------- importance of the measurements
importance = rf.feature_importances_.reshape(8, 5).sum(0)
fig, ax = plt.subplots(figsize=(6, 4))
ax.bar(SIGNALS, importance / importance.sum())
ax.set_ylabel("Relative importance")
ax.set_title("Importance of the measurements (Random Forest)")
save_figure(fig, "feature_importance.png")

print(f"\nDone. All the results are in {FOLDER}/")
