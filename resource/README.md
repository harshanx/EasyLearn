# EasyLearn Screening Resources (`resource/`)

Collected and organized on **2026-12-29** from official institutional portals, open-access peer-reviewed publications, and existing workspace files.

> [!IMPORTANT]
> **Copyright & Clinical Licensing Boundary**
> - **PRASHAST** (`NCERT_PRASHAST_Checklist.pdf`) is a public NCERT school screening booklet.
> - **DALI** questionnaires (JST/MST) and **NIMHANS Index for Specific Learning Disability (NSB)** test stimuli/norms are **copyrighted instruments**. Only publicly hosted open-access papers, remediation PDFs, sample profile images, and reference templates are stored here. Obtain authorized forms and written digital-use permission before embedding verbatim items or official diagnostic cutoffs in production.

---

## Folder Inventory

| Path | Type | Source / Access Status |
| :--- | :--- | :--- |
| [README.md](README.md) | Index & Contacts | Master catalog of collected resources and official procurement channels |
| [easylearn_screening_schema_and_rules_template.md](easylearn_screening_schema_and_rules_template.md) | Engineering Reference | FastAPI/SQLAlchemy schema & JSON scoring template for consent, RCI clinician review, DALI/NIMHANS/PRASHAST |
| [dali/DALI_Portal_and_Framework_Reference.md](dali/DALI_Portal_and_Framework_Reference.md) | Reference Notes | Verified findings from NBRC DALI portals (`14.139.62.11/DALI/`, `dali.biodb.in`, `nbrc.sciencecentral.in/741/`) |
| [dali/DALI_English_Remediation_Guidelines.pdf](dali/DALI_English_Remediation_Guidelines.pdf) | Official PDF (5.96 MB) | Publicly hosted by NBRC Digital DALI (`https://dali.biodb.in/DALI/2/img/English_remediation.pdf`) |
| [dali/DALI_Hindi_Remediation_Guidelines.pdf](dali/DALI_Hindi_Remediation_Guidelines.pdf) | Official PDF (6.04 MB) | Publicly hosted by NBRC Digital DALI (`https://dali.biodb.in/DALI/2/img/Hindi_remediation.pdf`) |
| [dali/DALI_Sample_Language_Performance_Profile.png](dali/DALI_Sample_Language_Performance_Profile.png) | Sample Output Image | Public sample profile from `http://14.139.62.11/DALI/profile.php` |
| `dali/previews/*.png` | Preview Covers | Copies of public NBRC cover previews (`JST_form.png`, `JST_manual.png`, `MST_form.png`, `MST_manual.png`) |
| [nimhans/Roopesh_2021_NIMHANS_SLD_Battery_Review.pdf](nimhans/Roopesh_2021_NIMHANS_SLD_Battery_Review.pdf) | Open-Access Review PDF | Roopesh B. N. (2021), *Indian Journal of Mental Health*, 8(1):6–27 |
| [nimhans/NIMHANS_SLD_and_RPwD_Reference.md](nimhans/NIMHANS_SLD_and_RPwD_Reference.md) | Clinical & Policy Summary | Synthesized from Roopesh (2021) and Tom et al. (2025, `PMC11966623`, CC BY-NC 4.0) |
| [prashast/NCERT_PRASHAST_Checklist.pdf](prashast/NCERT_PRASHAST_Checklist.pdf) | Official NCERT PDF (3.53 MB) | Copied from `tmp/NCERT_PRASHAST_download.pdf` |

---

## Official Portals & Procurement Contacts

### 1. DALI (Dyslexia Assessment for Languages of India) — NBRC
- **NBRC DALI Portal:** http://14.139.62.11/DALI/ (Overview: `details.php`, Previews: `details2.php`, Registration: `registration_dali.php`)
- **Digital DALI Platform:** https://dali.biodb.in/d3/screening (Screening tools sit behind `login.php`; Remediation PDFs are public on `/d3/remediation`)
- **DALI-DAB Validation Record:** https://nbrc.sciencecentral.in/741/ (Rao et al., 2021, *Annals of Dyslexia* 71:439–457; PubMed: https://pubmed.ncbi.nlm.nih.gov/33909225/)
- **Contact for Kits & Software Permission:** `dalinbrc@gmail.com` (and technical query address shown on `dali.biodb.in`: `mks.nbrc@gov.in`)

### 2. NIMHANS Index for Specific Learning Disabilities (NSB)
- **Official Publications Page:** https://www.nimhans.ac.in/sections/publications
- **Department of Publication Contact:**
  - Email: `publicn@nimhans.ac.in`, `publication@nimhans.net`
  - Phone: `080-26995036`
  - Address: Department of Publication, NIMHANS Administrative Block, Hosur Road / Marigowda Road, Bengaluru – 560029, Karnataka
- **Open-Access Clinical & Regulatory Literature:**
  - Subtests, scoring pitfalls & 3-grade lag review: https://indianmentalhealth.com/pdf/2021/vol-8-issue1/5.%20Review%20Article_Specific%20Learning%20Disability.pdf
  - RPwD Act certification & policy review (CC BY-NC 4.0): https://pmc.ncbi.nlm.nih.gov/articles/PMC11966623/

### 3. PRASHAST (Pre-Assessment Holistic Screening Tool) — NCERT
- **Included Locally:** `prashast/NCERT_PRASHAST_Checklist.pdf`
- **Official Flipbook:** https://ncert.nic.in/flipbook/DSCS_booklet/#page=1
- **Official Helpdesk:** `prashast.helpdesk@ciet.nic.in`
