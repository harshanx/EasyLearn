# EasyLearn Screening Schema & Rule-Engine Template (DALI / NIMHANS / PRASHAST)

> [!WARNING]
> **Engineering Template Only**
> This document defines the database models and JSON rule schema structure for integrating standardized screening workflows into EasyLearn's **FastAPI + SQLAlchemy** backend. Numeric cutoffs and verbatim test items are intentionally left as placeholders (`CONFIRM_FROM_OFFICIAL_MANUAL`) until authorized DALI / NIMHANS manuals and psychologist sign-off are obtained.

---

## 1. Proposed SQLAlchemy Models (FastAPI Backend)

Extends existing tables (`users`, `students`, `screenings`, `interventions`, `observation_sessions`) cleanly:

### A. `guardian_consents`
Tracks legal/ethical consent prior to child screening:
- `id`: Integer PK
- `student_id`: ForeignKey(`students.id`), indexed
- `guardian_user_id`: ForeignKey(`users.id`), nullable (if offline written consent recorded by school)
- `consent_type`: String (`"screening_observation"`, `"data_storage"`, `"referral_sharing"`)
- `consent_status`: Enum (`"granted"`, `"withdrawn"`, `"pending"`)
- `language_of_consent`: String
- `recorded_by_user_id`: ForeignKey(`users.id`)
- `signed_at`: DateTime
- `notes`: Text

### B. `clinician_credentials`
Prevents non-clinicians from issuing diagnostic/certification reviews (per RPwD Act / NIMHANS guidelines):
- `id`: Integer PK
- `user_id`: ForeignKey(`users.id`), unique
- `qualification`: String (e.g., `"M.Phil Clinical Psychology"`, `"Special Educator"`)
- `rci_crr_number`: String, nullable (Rehabilitation Council of India Central Rehabilitation Register ID)
- `verification_status`: Enum (`"pending"`, `"verified"`, `"revoked"`)
- `verified_by_admin_id`: ForeignKey(`users.id`), nullable
- `verified_at`: DateTime, nullable

### C. `screening_instruments` (Versioned Definitions)
- `id`: Integer PK
- `code`: String (`"prashast_part1"`, `"dali_jst"`, `"dali_mst"`, `"nimhans_slb"`, `"easylearn_6domain_ml"`)
- `version`: String (e.g., `"1.0"`)
- `title`: String
- `min_grade`: Integer, nullable
- `max_grade`: Integer, nullable
- `min_age`: Integer, nullable
- `supported_languages`: JSON (e.g., `["English", "Hindi", "Kannada", "Marathi", "Malayalam"]`)
- `is_clinical_diagnostic`: Boolean (False for teacher/parent screeners; True only for verified clinician batteries)
- `approval_status`: Enum (`"draft"`, `"expert_approved"`, `"archived"`)
- `definition_json`: JSON (sections, items, response options, scoring rules)

### D. `subtest_scores` (Normalized Child Subtest Results)
Links to `observation_sessions.id` for structured multi-subtest batteries (DALI-DAB / NIMHANS NSB):
- `id`: Integer PK
- `session_id`: ForeignKey(`observation_sessions.id`), indexed
- `domain`: String (`"reading"`, `"spelling"`, `"writing"`, `"arithmetic"`, `"phonological"`, `"auditory_discrimination"`, `"visual_discrimination"`, `"fluency"`, `"rapid_naming"`)
- `subtest_name`: String
- `language_tested`: String
- `raw_score`: Float, nullable
- `error_count`: Integer, nullable
- `time_taken_seconds`: Integer, nullable
- `words_per_minute`: Float, nullable
- `equivalent_grade_level`: Integer, nullable
- `error_tags_json`: JSON (e.g., `["phonetic_cue_error", "reversals", "omits_words"]`)
- `flag_status`: String (`"adequate"`, `"monitor"`, `"at_risk"`, `"lag_3_grades"`, `"unscored"`)

---

## 2. Draft JSON Scoring & Flagging Rule Format

### A. Teacher Screening Rule Template (e.g., DALI JST / MST Structure)
```json
{
  "instrument_code": "dali_jst",
  "version": "draft_template",
  "eligibility": { "grades": [1, 2], "min_observation_months": 3 },
  "response_scale": {
    "never": 0,
    "sometimes": 1,
    "usually": 2
  },
  "scoring": {
    "method": "sum_items",
    "require_all_items": true,
    "flag_threshold_total": "CONFIRM_FROM_OFFICIAL_MANUAL",
    "output_flags": {
      "below_threshold": "no_immediate_flag_monitor",
      "at_or_above_threshold": "at_risk_refer_for_assessment"
    }
  }
}
```

### B. NIMHANS 3-Grade Discrepancy & Exclusion Rule Template
```json
{
  "instrument_code": "nimhans_sld_evaluation",
  "version": "draft_template",
  "eligibility": { "min_age_years": 8, "min_grade": 3, "max_grade": 10 },
  "prerequisites": {
    "iq_minimum_rpwd": 85,
    "adequate_schooling_verified": true,
    "sensory_deficits_ruled_out": true,
    "assessed_in_medium_of_instruction": true
  },
  "lag_calculation": {
    "formula": "enrolled_grade - achieved_grade_equivalent",
    "standard_cutoff_grades": 3,
    "early_grade_exception": "For grades 1-2 or borderline cases, flag 'at_risk_early_remediation' using phonological/error profile rather than strict 3-grade lag (Roopesh, 2021)."
  },
  "core_subtypes": ["dyslexia", "dysgraphia", "dyscalculia"]
}
```

### C. Mapping Flagged Domains to Existing EasyLearn Interventions
When a DALI, PRASHAST, or NIMHANS session flags domain concerns (e.g., `reading`, `writing`, `math`, `attention`, `memory`), EasyLearn can pass those domain keys directly to `POST /api/v1/interventions/recommend` using the student's stored `age` and `grade` — **without** passing checklist scores through the WALS XGBoost classifier.
