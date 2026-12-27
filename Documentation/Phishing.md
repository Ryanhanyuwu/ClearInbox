# Offline phishing checks

Analyze and Rules → Custom rules → Preview show the risk tier, contributing signals, explanations and the suggested handling before personal rules. The extension computes the same assessment in memory. It sends only an IdentityLookup action to Messages. No message text, link or assessment is written to shared storage. No link is opened, resolved, expanded or submitted to a service.

## Interpreting a result

| Points | Level | Phishing recommendation |
|---|---|---|
| 0–34 | Low | Normal delivery. A missed scam is still possible. |
| 35–74 | Medium | Keep for review. Verify independently using a known app or contact. |
| 75–100 | High | Request reversible Junk classification. |

These points describe patterns in text. They are neither a probability nor confirmation of malicious activity. The engine cannot verify identity, ownership, a redirect destination or a website's contents. Even a familiar domain can host a harmful page. Never provide credentials based on this rating.

The extension has no separate review queue. Medium and Low leave the decision to the other classification and spam checks. A trusted sender or explicit custom rule can override a High recommendation. A block, spam model or promotion preference may filter lower-risk messages. The risk display remains independent of that decision.

## How it works

Foundation parses candidate links locally. The authority is kept separate from the path, query and user information. A known domain matches only itself or a dot-delimited subdomain. For example, help.apple.com is within apple.com and apple.com.example.invalid is outside it. A known name in a path confers no trust. Brand reference domains are a small local list, not a public suffix database or a guarantee of ownership. Localized sites, third-party payment processors and legitimate shorteners may trigger warnings.

The scanner checks HTTP, numeric hosts, shortened links, disguised separators, selected invisible characters, URL credentials, internationalized labels and Punycode. It compares DNS labels with selected character substitutions and bounded single-edit comparisons. English phrases cover account requests, urgent payments, delivery issues, banking alerts, tax and government demands, and lottery or prize claims. It does not decode every writing system, redirect or encoding.

Only the strongest URL weight counts. An ordinary link adds 20 points, an anomalous one 50, and a possible disguise or brand mismatch 60. Urgency adds 15. Sensitive requests add 35 or 60 with a link. Payment requests add 35 or 60 under pressure. Delivery, banking and government context together add at most 40. Prize claims add 45 and explicit winning or lottery language adds 35. The score caps at 100. Link anomalies alone cannot reach High.

The phishing pass examines up to 16 KiB of UTF-8, 32 candidate tokens and 2,048 bytes per candidate. Truncation is surfaced in the interface. This limits work on the extension path and can miss later links. Alerts are heuristics, and the synthetic test cases do not measure real-world accuracy or device latency.
