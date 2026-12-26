# Clario Product Roadmap

**Product direction:** All-in-one personal life workspace  
**Experience:** Liquid Glass, Persian-first, RTL-first, light theme by default  
**AI position:** Core product capability  
**Delivery principle:** Balanced progress across stability, usefulness, intelligence, and visual quality.

## Product promise

Clario helps a person understand their day, capture commitments, organize personal information, and make better everyday decisions from one private workspace. It must remain useful offline; AI enhances the workflow but never owns or silently mutates user data.

## Product pillars

1. **Plan** — Today dashboard, tasks, calendar, reminders, recurring work, focus sessions.
2. **Remember** — Notes, events, habits, goals, searchable personal archive.
3. **Understand** — AI planning, natural-language capture, summaries, and contextual answers.
4. **Manage** — Personal finance, budgets, savings goals, and lightweight daily utilities.
5. **Trust** — Offline-first storage, export/restore, transparent permissions, and privacy controls.

## Delivery roadmap

### Release 2.3 — Foundation and reliability
- Preserve the existing local data format while adding migration boundaries.
- Make persistence, backup/restore, alarms, and app lifecycle behavior testable.
- Add CI checks for static analysis and unit tests.
- Document known security debt and avoid expanding exposure of embedded credentials.

### Release 2.4 — Unified daily workflow
- Consolidate Today as the entry point for tasks, events, habits, focus, and quick capture.
- Add recurring-task semantics and predictable reminder behavior.
- Improve calendar navigation and cross-links between tasks and events.
- Keep all primary workflows available without a network connection.

### Release 2.5 — AI as a core assistant
- Context-aware daily planning based on the user's actual Clario data.
- Smart Add: turn natural language into a proposed task/event, with user review before saving.
- Weekly review: summarize completed work, open commitments, and habit consistency.
- AI settings must expose provider status, errors, and data-sharing behavior.
- AI must not silently create, edit, or delete records; the user remains the final authority.

### Release 2.6 — Personal management
- Finance tracking with explicit income/expense categories and budget periods.
- Savings goals and progress summaries.
- Habit and wellness tracking with opt-in data entry.
- Utilities remain modular and must not crowd the primary navigation.

### Release 3.0 — Coherent Life OS
- Modular feature boundaries and versioned data migrations.
- Customizable dashboard cards and improved Liquid Glass motion/material system.
- Optional widgets and carefully scoped sync.
- A privacy and security review before cloud sync or expanded AI context.

## Balanced prioritization

| Priority | Workstream | Why now | Exit condition |
|---|---|---|---|
| P0 | Reliability and data integrity | Feature growth is unsafe without it | Persistence, backup, alarms, CI verified |
| P1 | Today and capture | Highest-frequency user workflow | Tasks/events/habits accessible from one flow |
| P1 | AI planning and Smart Add | Makes AI useful inside the product | Suggestions are reviewable and never silently saved |
| P2 | Finance and goals | Extends the all-in-one promise | Clear categories, totals, and export |
| P2 | Liquid Glass refinement | Product identity and usability | Consistent components, readable contrast, reduced-motion fallback |
| P3 | Sync and widgets | Valuable but raises complexity and privacy risk | Threat model, conflict strategy, and migration plan approved |

## Architecture guardrails

- **Offline-first:** local workflows must not depend on AI or network availability.
- **Single source of truth:** feature screens read/write through shared domain services, not duplicate storage logic.
- **Migration-safe:** do not replace the current JSON store until an import/export migration path is tested.
- **AI boundary:** send only the minimum context needed for a request; clearly disclose remote processing and never include secrets in prompts.
- **Human confirmation:** AI outputs are proposals. Persisting a change requires an explicit user action.
- **Visual system:** use shared Liquid Glass primitives and preserve legibility, RTL layout, accessibility, and a flat/reduced-motion fallback.
- **Release discipline:** every feature branch must pass analysis/tests; APK builds are separate release validation and must be confirmed before claiming an installable build.

## Known risks to resolve before public distribution

- Provider credentials currently embedded in the client source and tracked signing material require rotation/removal before a production release. Ignore rules alone do not remove already tracked files or erase repository history.
- The current JSON-backed store needs corruption recovery, schema versioning, and backup/restore tests before major schema changes.
- Direct client-to-provider AI calls expose provider credentials and user prompts to third-party services. A server-side proxy or user-supplied key model needs a documented threat model.
- AI provider/model availability and free-tier quotas are volatile; the app must fail gracefully and keep core workflows usable.
