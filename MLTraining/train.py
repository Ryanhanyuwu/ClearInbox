"""Train using only the pinned UCI archive. No app input or private data."""
import argparse
import hashlib
import io
import json
import platform
import time
import urllib.request
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np
from scipy.sparse import csr_matrix
from scipy.special import expit
from sklearn import metrics
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import StratifiedGroupKFold
from sklearn.naive_bayes import MultinomialNB
from sklearn.preprocessing import normalize
from sklearn.svm import LinearSVC
from sklearn.utils.class_weight import compute_sample_weight
from coremltools.proto import Model_pb2, FeatureTypes_pb2
from features import indices, template, normalized, WIDTH

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "reports"
URL = "https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip"
SHA = "1587ea43e58e82b14ff1f5425c88e17f8496bfcdb67a583dbff9eefaf9963ce3"
VERSION = "uci-sms-v1"


def dataset(blob):
    if hashlib.sha256(blob).hexdigest() != SHA:
        raise ValueError("Unexpected UCI archive digest")
    raw = zipfile.ZipFile(io.BytesIO(blob)).read("SMSSpamCollection").decode("utf8")
    table = defaultdict(dict)
    counts = Counter()
    for line in raw.split("\n"):
        if not line:
            continue
        label, text = line.split("\t", 1)
        if label not in ("ham", "spam") or not text.strip():
            raise ValueError("Invalid row")
        counts[label] += 1
        table[normalized(text)][int(label == "spam")] = text
    if counts != {"ham": 4827, "spam": 747}:
        raise ValueError("Unexpected label distribution")
    rows = [next(iter(values.items())) for key, values in table.items() if key and len(values) == 1]
    labels, texts = zip(*rows)
    return list(texts), np.array(labels), dict(raw=dict(counts), retained=len(rows),
        conflicting_keys=sum(len(v) > 1 for v in table.values()), removed=sum(counts.values())-len(rows))


def partition(texts, y):
    groups = [template(t) for t in texts]
    folds = [ix for _, ix in StratifiedGroupKFold(7, shuffle=True, random_state=823).split(texts, y, groups)]
    split = dict(train=np.concatenate(folds[:4]), calibration=folds[4], validation=folds[5], test=folds[6])
    seen = set()
    for ix in split.values():
        keys = {groups[i] for i in ix}
        assert not keys & seen and len(set(y[ix])) == 2
        seen.update(keys)
    return split


def vectorize(texts):
    rows = [indices(t) for t in texts]
    columns = [j for row in rows for j in row]
    offsets = np.cumsum([0]+list(map(len, rows)))
    return normalize(csr_matrix((np.ones(len(columns)), columns, offsets), shape=(len(rows), WIDTH)))


def fit(estimator, X, y, split):
    train, cal = split["train"], split["calibration"]
    estimator.fit(X[train], y[train], sample_weight=compute_sample_weight("balanced", y[train]))
    if isinstance(estimator, MultinomialNB):
        w = estimator.feature_log_prob_[1] - estimator.feature_log_prob_[0]
        b = estimator.class_log_prior_[1] - estimator.class_log_prior_[0]
        np.testing.assert_allclose(expit(X[cal] @ w + b), estimator.predict_proba(X[cal])[:, 1], atol=1e-10)
    else:
        w, b = estimator.coef_[0], estimator.intercept_[0]
        np.testing.assert_allclose(X[cal] @ w + b, estimator.decision_function(X[cal]), atol=1e-10)
    scores = (X[cal] @ w + b).reshape(-1, 1)
    sigmoid = LogisticRegression(C=100, solver="lbfgs", tol=1e-9).fit(scores, y[cal])
    scale = sigmoid.coef_[0, 0]
    w, b = w * scale, b * scale + sigmoid.intercept_[0]
    np.testing.assert_allclose(expit(X[cal] @ w + b), sigmoid.predict_proba(scores)[:, 1], atol=1e-10)
    return w, float(b)


def export(w, b, name):
    model = Model_pb2.Model(specificationVersion=1)
    desc = model.description
    desc.metadata.versionString = VERSION
    desc.metadata.shortDescription = name + " calibrated spam logit, UCI SMS Spam Collection CC BY 4.0"
    array = desc.input.add(name="features").type.multiArrayType
    array.shape.append(WIDTH)
    array.dataType = FeatureTypes_pb2.ArrayFeatureType.DOUBLE
    desc.output.add(name="logit").type.doubleType.SetInParent()
    desc.predictedFeatureName = "logit"
    model.glmRegressor.weights.add().value.extend(w)
    model.glmRegressor.offset.append(b)
    blob = model.SerializeToString(deterministic=True)
    reg = Model_pb2.Model.FromString(blob).glmRegressor
    np.testing.assert_array_equal(reg.weights[0].value, w)
    assert reg.offset[0] == b
    return blob


def evaluate(y, p, threshold):
    labels = p >= threshold
    tn, fp, fn, tp = map(int, metrics.confusion_matrix(y, labels, labels=[0, 1]).ravel())
    def ratio(a, b):
        return a / b if b else 0.
    return dict(threshold=threshold, tn=tn, fp=fp, fn=fn, tp=tp, accuracy=(tn+tp)/len(y),
                precision=ratio(tp, tp+fp), recall=ratio(tp, tp+fn),
                f1=ratio(2*tp, 2*tp+fp+fn), fpr=ratio(fp, tn+fp))


def thresholds(y, p):
    # Choose the highest recall under each predeclared safety budget.
    out = {}
    for level, floor, budget in [("conservative", 0.95, 0), ("balanced", 0.80, 0.003),
                                  ("aggressive", 0.50, 0.01)]:
        for tick in range(round(floor*1000), 1001):
            threshold = tick / 1000
            if (p[y == 0] >= threshold).mean() <= budget:
                out[level] = evaluate(y, p, threshold)
                break
        if level not in out:
            raise ValueError("Cannot meet validation false positive budget")
    return out


def predict(text, w, b):
    ix = indices(text)
    return float(expit(b + sum(w[i] for i in ix) / max(1, len(ix))**0.5))


def artifacts(name, blob, weights, levels):
    (ROOT.parent / "Core/Risk.mlmodel").write_bytes(blob)
    defaults = [m["threshold"] for m in levels.values()]
    (ROOT.parent / "Core/ModelDefaults.swift").write_text(
        '// Generated by MLTraining/train.py\nenum ModelDefaults {\n'
        f'    static let version = "{VERSION}"\n    static let thresholds: [Double] = {defaults}\n}}\n')
    examples = ["Lunch at 12?", "WIN cash NOW! Call 5551234 www.example.invalid",
                "Café 🚲 £50.00", "HTTP://x.com https://y.invalid", "a a a", "123-456",
                "Free ringtone! Text CLAIM to 12345 to win a cash prize now", "你好"]
    tests = [dict(text=t, indices=indices(t), probability=predict(t, *weights) if indices(t) else None)
             for t in examples]
    (ROOT.parent / "Tests/Parity.json").write_text(json.dumps(tests, ensure_ascii=False, separators=(",", ":"))+"\n")


def main(blob):
    OUT.mkdir(exist_ok=True)
    texts, y, info = dataset(blob)
    split = partition(texts, y)
    X = vectorize(texts)
    info["splits"] = {k: dict(ham=int(sum(y[ix] == 0)), spam=int(sum(y[ix]))) for k, ix in split.items()}
    models = {"NB": MultinomialNB(alpha=0.1), "LR": LogisticRegression(C=10, solver="liblinear", random_state=1),
              "SVM": LinearSVC(C=1, dual=True, random_state=1, max_iter=5000)}
    fitted, report = {}, {}
    val = split["validation"]
    for name, estimator in models.items():
        w, b = fit(estimator, X, y, split)
        data = export(w, b, name)
        fitted[name] = (w, b, data)
        probs = expit(X[val] @ w + b)
        levels = thresholds(y[val], probs)
        report[name] = dict(validation=levels, bytes=len(data), validation_brier=metrics.brier_score_loss(y[val], probs))
    def rank(name):
        row = report[name]["validation"]["balanced"]
        return (row["fp"], -row["recall"], report[name]["validation_brier"], report[name]["bytes"])
    winner = min(models, key=rank)
    # Freeze deployment before computing any test scores.
    w, b, data = fitted[winner]
    artifacts(winner, data, (w, b), report[winner]["validation"])
    test = split["test"]
    for name, (w, b, _) in fitted.items():
        p = expit(X[test] @ w + b)
        entry = report[name]
        entry["test"] = {k: evaluate(y[test], p, row["threshold"]) for k, row in entry["validation"].items()}
        entry["test_brier"] = metrics.brier_score_loss(y[test], p)
        entry["average_precision"] = metrics.average_precision_score(y[test], p)
        precision, recall, cut = metrics.precision_recall_curve(y[test], p)
        np.savetxt(OUT / (name+".csv"), np.column_stack([recall, precision, np.r_[cut, np.nan]]),
                   header="recall,precision,threshold", comments="", delimiter=",", fmt="%.10g")
        times = []
        for _ in range(3):
            for idx, expected in zip(test, p):
                start = time.perf_counter_ns()
                actual = predict(texts[idx], w, b)
                times.append((time.perf_counter_ns()-start)/1000)
                assert abs(actual-expected) < 1e-8
        entry["python_us"] = dict(median=float(np.median(times)), p95=float(np.percentile(times, 95)))
        print(name, entry["validation"]["balanced"], entry["test"]["balanced"], entry["python_us"])
    result = dict(dataset=info, version=VERSION, selected=winner, models=report,
                  system=platform.system()+" "+platform.machine()+" Python "+platform.python_version())
    (OUT / "metrics.json").write_text(json.dumps(result, indent=2)+"\n")
    print(info, winner)


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--archive", type=Path)
    path = args.parse_args().archive
    main(path.read_bytes() if path else urllib.request.urlopen(URL, timeout=60).read())
