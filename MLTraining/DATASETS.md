# Data attribution and scope

**Used for uci-sms-v1** — Almeida, T. and Hidalgo, J. (2011). [SMS Spam Collection](https://doi.org/10.24432/C5CC84). UCI Machine Learning Repository. The [UCI dataset page](https://archive.ics.uci.edu/dataset/228/sms+spam+collection) lists [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Retain attribution and license links with redistribution. No endorsement is implied.

[Original archive](https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip) SHA-256
`1587ea43e58e82b14ff1f5425c88e17f8496bfcdb67a583dbff9eefaf9963ce3`

Changes include ASCII normalization, deduplication, digit grouping, feature hashing, grouped splits, model fitting, calibration and aggregate reporting. The raw public corpus may contain personal details. Do not publish example records or add them to app fixtures. The repository contains derived numeric weights, aggregate evaluation data and invented parity messages.

**Considered for future email work** — [UCI Spambase](https://archive.ics.uci.edu/dataset/94/spambase), [DOI](https://doi.org/10.24432/C53G6X), also listed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Excluded because its precomputed email attributes are incompatible with this SMS text feature pipeline.
