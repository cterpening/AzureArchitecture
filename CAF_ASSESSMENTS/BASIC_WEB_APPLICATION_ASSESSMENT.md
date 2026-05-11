# Basic Web Application - CAF Assessment (Rapid)

**Status**: 🟡 **75% Compliance** | Staging-Ready
**Pillars**: Security 9/12 | Reliability 5/8 | Ops 8/8 | Performance 6/6 | Cost 1/4 = **29/38**

## Summary
App Service + SQL Database basic pattern. Strong ops/performance, needs security hardening (no auditing, threat detection, network isolation) and multi-region DR.

## Critical Gaps
- SQL auditing & threat detection (HIGH, 1h)
- Network isolation/private endpoints (HIGH, 2h)
- Diagnostic settings (HIGH, 1h)
- Multi-region DR (MEDIUM, 2d)
- Cost monitoring (MEDIUM, 15m)

## Recommendation
🟡 **STAGING READY** — Deploy to staging. Execute security gaps (4h) before production.

## Cost
- Dev: $30-60/month
- Prod: $200-500/month
- Savings: $50-100/month via reserved capacity