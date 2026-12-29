# EasyLearn screening implementation plan

## Goal

Add a structured, expert-reviewed school screening workflow for possible learning difficulties. Keep screening results separate from clinical diagnosis and official certification.

## Current application

- Flutter has a six-domain rating screen in `features/screening` and a `ScreeningService`.
- FastAPI stores screenings in `screenings` with JSON features, model probabilities and SHAP explanations. The prediction endpoint uses an existing ML model.
- Existing domain ratings and model features do not represent validated DALI or NIMHANS questionnaire responses. Preserve existing records as legacy screenings.

## Instruments and access

1. Obtain authorized DALI Junior Screening Tool (classes 1–2) and Middle Screening Tool (classes 3–5), language-specific forms, handbooks, scoring rules and permission for digital use. The collected DALI folder contains covers only. Contact dalinbrc@gmail.com or NBRC.
2. Obtain the complete NIMHANS SLD screening tool and guidance separately from the expert NIMHANS Index. Confirm intended age range, language, scoring and permitted use with the provider.
3. Treat PRASHAST as a separate school checklist if included later. Confirm its applicable version and permissions.
4. Have a qualified psychologist approve each instrument version, administration procedure, interpretation and referral pathway. Record approval and source provenance.

## Proposed workflow

1. Authorized staff select a student, confirm guardian consent where required, grade, age and language of instruction.
2. Select an eligible instrument and version. Show intended respondent and required observation period from the approved manual.
3. Teacher or authorized service provider records item responses and observations. Support drafts and explicit missing or not-observed values.
4. Backend validates responses and calculates only the approved instrument-specific score. Incomplete or unsupported cases remain unscored.
5. Show domain observations and referral guidance to authorized reviewers. A psychologist can record a review and rationale.
6. Share an appropriate summary with authorized parents and track referral status. Clinical assessment and certification remain separate.

## Backend

- Add versioned instrument definitions, translations, items, response options, eligibility, scoring configuration and approval status.
- Add screening sessions and item responses with instrument version, respondent, language, timestamps, status, scorer version and review history. Store raw answers alongside calculated results.
- Add endpoints for eligible instruments, creating drafts, saving responses, submitting, retrieving results and recording reviews. Use server-side validation and idempotent submission.
- Enforce student-level access and role permissions on every endpoint. Review the current teacher access rule for unassigned students before rollout.
- Use database migrations and preserve existing screening endpoints. Do not route instrument scores through the existing ML predictor without independent validation.

## Flutter

- Add instrument selection and eligibility checks to the existing screening flow.
- Render localized questions from versioned definitions with response labels, progress, save/resume and review before submission.
- Add accessible controls, screen-reader labels, large text support and clear missing-response states.
- Show screening concerns, limitations and next steps in the result screen. Avoid diagnostic labels or unsupported probability claims.
- Add reviewer and parent views with appropriate permissions. Extend localization beyond the current languages as approved translations become available.

## Privacy and safety

- Minimize child data, capture consent and restrict access to assigned personnel and guardians.
- Protect data in transit and at rest, audit access and changes, define retention and deletion procedures, and avoid sensitive data in logs.
- Keep instrument content and scoring rules controlled by version. Avoid exposing restricted materials to unauthorized users.

## Delivery milestones

| Phase | Deliverable | Exit check |
| --- | --- | --- |
| 1. Materials | Authorized forms and expert-reviewed workflow | Rights, eligibility and scoring confirmed |
| 2. Backend | Versioned definitions, sessions, scoring and permissions | Tests match expert-approved examples |
| 3. Flutter | Selection, questionnaire, drafts and reports | End-to-end flow works with accessibility checks |
| 4. Pilot | Supervised use with expert review | Review usability, missing data and referral outcomes |
| 5. Release | Approved workflow and monitoring | Clinical and privacy review completed |

## Verification

- Test grade and language eligibility, boundary scores, missing responses, version stability and repeated submissions.
- Compare scoring against manual examples independently checked by experts.
- Test cross-student access denial, consent restrictions, audit records and report visibility.
- Test Flutter draft recovery, localization, accessibility and API failure handling.
- Evaluate screening performance in the intended population before making claims about accuracy. Review false positives and false negatives with clinicians.

## Immediate next step

Collect the authorized DALI forms and scoring manuals and ask the psychologist which instrument and age groups to pilot first. Build the versioned workflow using synthetic test definitions while access is pending.
