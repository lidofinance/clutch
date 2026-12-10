---
type: Register
title: Open decisions
description: Every open item for Clutch, the page that closes it, the agent recommendation where one exists, and who decides.
tags: [decisions, open-questions]
status: stable
review_status: slop
generated:
  by: claude-code/mythos-5.2
  at: 2026-12-10T18:56:57Z
verified: []
sources:
  - id: s1
    resource: /registers/decision-log.md
    title: Decision log — EM's inputs

---

# Open decisions

EM decides every item until 2026-11-23. From that day, EM or YT decides one, until the Treasury Management Committee takes over ([ADR 002](/adr/002-decision-and-review-process.md) decision 14) [s1]. An agent recommendation is a recommendation, not a decision. A closed item leaves this table: [closed-decisions.yaml](closed-decisions.yaml) records it, and the [decision log](decision-log.md) keeps the decider's words (OD-127).

| ID | Question | Closes in | Agent recommendation | Decides |
|---|---|---|---|---|
| OD-168 | What counts as the vault's volume for the guard's threshold, and who reads it? The mandate's text sets a threshold on the volume of a quarter and does not define it. A: the US-dollar value of the orders account's fills in a calendar quarter, read by the orders detector. B: every operator outflow of the Asset Safe in a calendar quarter: deposits, orders and transfers. C: the committee's definition in the mandate's numerical rules. | [ADR 010](/adr/010-pre-execution-screening.md) | A, unless the mandate's numerical rules define it. The fills are on chain, and the orders detector reads them already. Ask the committee whether the quarter is a calendar quarter or a rolling one | EM or YT |
| OD-171 | May the stand owner run a second test stand, on Hoodi? [ADR 015](/adr/015-tests-on-sepolia.md) decision 3 says that a second stand needs a new decision. A: yes, the [Hoodi stand](/specs/hoodi-stand.md), with public transactions only through `hoodi.just` and its guards, under the rules of the Sepolia stand. B: no; the Sepolia stand alone tests the treasury factory, and the Hoodi stand leaves the repository. | [ADR 015](/adr/015-tests-on-sepolia.md) | A. Easy Track deploys and records the treasury factory on Hoodi, so the stand tests the build that Easy Track records | EM or YT |
