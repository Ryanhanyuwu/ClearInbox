# Held-out SMS evaluation

**Selected on validation · Logistic regression**
Version uci-sms-v1 · Linux x86_64 Python 3.12.14

## Balanced operating point

| Model | Accuracy | Precision | Recall | F1 | False positive rate | FP | FN | Model bytes | Median µs | p95 µs |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Multinomial NB | 96.45% | 100.00% | 71.11% | 0.8312 | 0.000% | 0 | 26 | 65,683 | 110.4 | 275.2 |
| Logistic regression | 98.36% | 98.75% | 87.78% | 0.9294 | 0.156% | 1 | 11 | 65,683 | 115.9 | 310.1 |
| Linear SVM | 98.36% | 98.75% | 87.78% | 0.9294 | 0.156% | 1 | 11 | 65,684 | 127.1 | 370.8 |

![Test precision and recall curves](precision-recall.png)

Dots mark Balanced. LR and SVM overlap at this operating point. AP denotes average precision.
Timing includes feature extraction and the calibrated sparse dot product, measured one message at a time over three test passes in Python. It excludes Core ML loading, iPhone execution, UI and rules. Sizes are uncompiled Core ML exports.

## Selection and sensitivity

| Model | Mode | Cutoff | Validation FP | Validation recall | Test FP | Test TP | Test recall | Test precision |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| NB | conservative | 0.953 | 0 | 65.17% | 0 | 54 | 60.00% | 100.00% |
| NB | balanced | 0.800 | 1 | 73.03% | 0 | 64 | 71.11% | 100.00% |
| NB | aggressive | 0.500 | 6 | 82.02% | 5 | 75 | 83.33% | 93.75% |
| LR | conservative | 0.950 | 0 | 77.53% | 1 | 66 | 73.33% | 98.51% |
| LR | balanced | 0.800 | 1 | 86.52% | 1 | 79 | 87.78% | 98.75% |
| LR | aggressive | 0.500 | 2 | 91.01% | 2 | 82 | 91.11% | 97.62% |
| SVM | conservative | 0.950 | 0 | 78.65% | 1 | 66 | 73.33% | 98.51% |
| SVM | balanced | 0.800 | 1 | 85.39% | 1 | 79 | 87.78% | 98.75% |
| SVM | aggressive | 0.500 | 2 | 92.13% | 2 | 82 | 91.11% | 97.62% |

The held-out split contains 643 legitimate and 90 spam messages. The validation split contains 643 legitimate and 89 spam messages. Validation false-positive budgets do not guarantee future performance. Even Conservative flagged one held-out legitimate message. These metrics evaluate the model alone, before sender overrides, category rules and phishing checks.

[Full metrics including Brier scores](metrics.json) · [NB](NB.csv) · [LR](LR.csv) · [SVM](SVM.csv) · [Method and limitations](../README.md)
