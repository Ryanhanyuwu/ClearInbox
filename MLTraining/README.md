# ClearInbox SMS model · uci-sms-v1

[Evaluation and precision–recall curves](reports/README.md) · [Machine-readable metrics](reports/metrics.json) · [Dataset attribution](DATASETS.md)

The host and Message Filter Extension share a local Core ML classifier. Training is separate from both iOS targets. No incoming SMS, pasted text, rule, contact or user feedback is a training input. The only download is the public, checksum-pinned UCI archive in the offline training project. No network access is needed to classify messages.

## Reproduce

Use Python 3.12 on Linux or WSL2. From the repository root run the following commands. No Mac is needed to train or serialize the model.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r MLTraining/requirements.txt
export OPENBLAS_NUM_THREADS=1
python MLTraining/test_pipeline.py
python MLTraining/train.py
python MLTraining/report.py
git status --short
```

For a cached copy use `python MLTraining/train.py --archive /path/to/uci.zip`. Only the pinned bytes are accepted. Keep the archive outside Git. Python uses coremltools protobuf serialization. On Linux, coremltools may report missing Apple runtime bindings. Xcode compiles and executes the graph on the macOS runner. Review model, generated constants, fixtures and report together. Increment VERSION for a new model release. Timing numbers and image rendering can vary by machine.

## Data separation

The archive contains 5,574 labeled rows. Validate the SHA-256 digest, member name, UTF-8, labels, nonempty messages and class totals. Collapse messages identical after normalization and drop conflicting groups and messages with no usable text. This retained 5,129 examples. StratifiedGroupKFold with seven folds and seed 823 keeps each digit-normalized template in a single partition. The four training folds contain 2,932 examples. Separate calibration, validation and test folds contain 732, 732 and 733. Assertions check that no template crosses partitions. Similar campaigns with different wording can still cross partitions. There is no sender or chronological holdout.

## Features and deployment

Use the first 2,048 UTF-8 bytes. Lowercase ASCII and split on runs outside a–z and 0–9. Replace each digit run with one zero. Map word unigrams and bigrams and character trigrams and four-grams to binary buckets. Prefix each feature with w, b or c and use wrapping 32-bit FNV-1a modulo 8,188. Reserve the last four positions for HTTP, HTTPS, www. and .com markers in the lowercased raw bytes. L2 normalize the 8,192 positions. No learned vocabulary, unstable language hash, DNS lookup or link expansion is involved.

Train multinomial Naive Bayes, logistic regression and a linear support vector machine with balanced training weights. The SVM tests a margin-based alternative with the same deployment cost. Fit an unweighted sigmoid on the separate calibration fold. Fold scale and intercept into a single double-precision Core ML linear regressor producing the calibrated logit. Swift applies the sigmoid. The Python pipeline verifies the linear reduction, calibration, serialization and held-out sparse scores. Synthetic fixtures compare all active indices and probabilities within 0.000001 in hosted XCTest. Both targets bundle the same graph.

## Selection and decisions

For each model, search upward in 0.001 increments from floors of 0.95, 0.80 and 0.50. Choose the first cutoff satisfying a validation false-positive rate of at most 0%, 0.3% and 1% respectively. This maximizes recall within those constraints. Rank by fewest Balanced validation false positives, then highest recall, lowest validation Brier score and smallest export. All three had one Balanced validation false positive. Logistic regression recovered 77 of 89 spam messages versus 76 for SVM and 65 for NB. The script selects and exports the winner before calculating any test metrics. Test results do not tune the model. Keep a fresh external holdout for future development.

Rules → Adjust thresholds lets users set strictly descending cutoffs in the range 50–100%. Conservative, Balanced and Aggressive default to 95%, 80% and 50%. Invalid saved cutoffs fall back to the evaluated defaults. Custom cutoffs are range-checked only. Explicit overrides, transaction recognition, high phishing risk and the separate promotion preference can change final delivery.

ClassificationEngine.evaluate returns a binary predictedCategory at 0.5, spamProbability, confidence in the more likely binary class, modelVersion, threshold, reasonCodes and finalDecision. Confidence describes the model alone. It does not quantify certainty in a personal override or phishing decision. Missing features, wrong model version or failed inference yield no probability or confidence. Probability rules abstain. Sender, phrase, phishing and other deterministic checks still apply, with normal delivery for uncertainty.

## Limitations

This is historical English-focused SMS data. Modern scams, multilingual text, legitimate marketing and region-specific messages may differ substantially. Hash collisions, truncated text and sparse ASCII can distort scores. No inference is attempted on a featureless message. No production accuracy, physical-device latency or memory guarantee follows from these results. Measure cold and warm latency and memory on signed iPhones before distribution. Avoid printing real messages in tests or diagnostics.
