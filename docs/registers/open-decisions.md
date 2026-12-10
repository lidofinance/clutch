---
type: Register
title: Open decisions
description: Every open item for Clutch, the page that closes it, the agent recommendation where one exists, and who decides.
tags: [decisions, open-questions]
status: stable
review_status: slop
generated:
  by: claude-code/mythos-5.2
  at: 2026-12-10T19:16:32Z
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
| OD-172 | Does the enabling vote pay the vault's initial funding? [ADR 014](/adr/014-funding-by-top-up-motions.md) decision 14 says that it does (OD-161). The mandate's forum post says that the vote moves no funds and that the initial top-up is an Easy Track motion. A: follow the post. The vote registers the top-up factories and pays nothing, and the initial funding comes by top-up motions after the vote, as OD-142 chose first. The fork rehearsal's vote loses its payments. B: keep decision 14, and ask the mandate's drafters to correct the post. | [ADR 014](/adr/014-funding-by-top-up-motions.md) | A. The post is the text that LDO holders vote on, and the design worked this way before OD-161 | EM or YT |
| OD-173 | Is Twyne in the launch scope? [ADR 011](/adr/011-launch-scope.md) decision 16 says that it is not (OD-162). The mandate's forum post lists Twyne among what the vault can use at launch. A: keep the rule of decision 16 and change its words. The mandate authorizes Twyne, the launch policy holds no permission for it, and an onboarding motion adds it after the check against the ban on borrowing. The post treats Lido Lend in the same way. B: build Twyne for launch. Its permissions, monitoring and exits enter the policy of the enabling vote. C: ask the mandate's drafters to take Twyne out of the post's launch list. | [ADR 011](/adr/011-launch-scope.md) | A. It needs no new build before the vote, and the post's list also holds Lido Lend, which a motion adds after launch | EM or YT |
