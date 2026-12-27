# Roadmap

1. Validate the prototype on macOS CI and a signed iPhone. Confirm policy sharing, offline filtering and recovery before distribution.
2. Evaluate on independently labeled public or synthetic examples. Measure missed scams and legitimate messages flagged by language and sensitivity. Add regression cases for spoofing and legitimate account alerts. Review accessibility, app icons, privacy disclosures and signing before TestFlight.
3. Add optional Gmail API support followed by Microsoft Graph. Use minimum OAuth scopes, Keychain, revocation and reversible labels. Preview verified unsubscribe destinations and require explicit consent before acting.
4. Consider FastAPI and PostgreSQL only if an opt-in email feature needs them. Document retention, deletion and authorization first. Keep SMS fully local.
