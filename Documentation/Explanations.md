# Why a message was classified

In Analyze, type or use the system Paste menu, optionally supply a sender, and tap Check message. The assessment shows the final category, the deciding reason and a suggested next step. No pasteboard polling, link retrieval, external AI or text generation is used. Editing the input invalidates the result. Rules → Custom rules → Preview uses the same result view without counting the check.

## Decision evidence

ClassificationEngine records the reason at the branch that chooses the category. The first code identifies that branch. Supporting codes describe only dependencies used by that branch. A trusted sender, blocked sender, saved phrase or promotion preference can decide the outcome independently of the model. Matching lower-priority rules appear as overridden. An All rule uses every condition. An Any rule records the first successful condition in order. A category condition carries the evidence behind the original Balanced classification, including its own cutoff when applicable.

Model decisions compare an unrounded calibrated probability with the selected cutoff. A promotion, conversational or uncertain fallback reached after this comparison records modelBelowThreshold. A verification code or high phishing assessment can decide earlier. Missing input, missing estimates and failed incoming checks have distinct codes. Missing estimates never display as zero.

The independently displayed spam estimate and observed phishing indicators can disagree with the final decision. A sender on the trusted list can still be impersonated. Risk guidance encourages independent verification in that case. A historical calibration score cannot prove that an individual message is safe or malicious.

## Technical details

Expand Technical details to see the reason codes, their sources, any applied model cutoff and model version. The host app measures the logistic model’s contributions only on demand. For each active group it scores that group alone, keeping the original normalization, and subtracts the all-zero intercept. Shared hash buckets count once in a separate group. The intercept plus group contributions must reconstruct the original probability after the sigmoid within 0.000001. Otherwise the view omits the breakdown. Positive and negative log-odds changes describe the model, even when a personal rule overrides it. Hashed features cannot reliably identify an individual word or intent.

## Privacy and future integrations

The report is transient and may contain private inputs. Never log, persist or export it. Manual checks can increment optional aggregate counters. The IdentityLookup extension creates only an in-memory decision and returns a supported action to iOS. It has no explanation storage, history or export path.

DecisionRecord is a versioned Codable projection for a future authorized provider. It separates contributing reasons from observed indicators and excludes message contents, sender, URLs, user rule names and condition values. Rule and condition UUIDs and scores may still be sensitive. No provider currently saves this record. Any future storage needs authorization, provider isolation, retention and deletion controls.
