# Nqder AI

AI-powered accessibility platform that helps people with disabilities discover and evaluate accessible places.

## Branches Structure

- `backend/` — Backend services and API
- `frontend-citizen/` — Citizen-facing application
- `frontend-owner/` — Business-owner application
- `docs/` — Technical documentation and API contracts

Project Structure
## Project Structure

```text
nqder-ai/
├── app/                    # Flutter application (M3/M4)
├── functions/              # BACKEND (M2 + AI integration)
│   └── src/
│       ├── ai/             # M1 AI integration
│       ├── matching/       # M2 matching logic
│       ├── evidence/       # M2 evidence and moderation
│       ├── venues/         # M2 venue operations
│       └── improvements/   # M2 improvements
├── contracts/              # Shared API schemas and DTOs
│   ├── features.json
│   ├── schemas/
│   └── fixtures/
├── data/                   # Seed data
└── docs/                   # Documentation
```

## Folder Responsibilities

| Folder | Responsibility |
|---|---|
| `app/` | Flutter mobile application, including citizen and owner interfaces, plus moderator screens. |
| `functions/src/ai/` | AI provider integration and contribution inspection. |
| `functions/src/matching/` | Matching venues against users' accessibility needs. |
| `functions/src/evidence/` | Evidence submission, validation, verification and moderation. |
| `functions/src/venues/` | Venue-related operations and accessibility information. |
| `functions/src/improvements/` | Accessibility improvement suggestions and checklists. |
| `contracts/` | Shared API contracts, schemas, DTOs and test fixtures. |
| `data/` | Initial and demonstration data used to seed the database. |
| `docs/` | Technical documentation, architecture decisions and setup instructions. |
