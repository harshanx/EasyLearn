"""Versioned screening instrument catalog & scoring rules (PRASHAST, DALI, NIMHANS)."""

from typing import Any, Dict, List, Optional


def _intake_item(key: str, domain: str, respondent: str, text: str) -> Dict[str, Any]:
    return {'id': key, 'domain': domain, 'respondent': respondent, 'text': text}


def _prashast_item(
    key: str,
    condition: str,
    text: str,
    intervention_domain: Optional[str] = None,
    starred: bool = False,
) -> Dict[str, Any]:
    return {
        'id': key,
        'domain': condition,
        'condition': condition,
        'intervention_domain': intervention_domain,
        'starred': starred,
        'text': text,
    }


DEMO_ITEMS = [
    {'id': 'reading', 'domain': 'Reading', 'intervention_domain': 'reading',
     'text': 'Has the student needed extra time to read familiar classroom text?'},
    {'id': 'writing', 'domain': 'Writing', 'intervention_domain': 'writing',
     'text': 'Has the student needed extra help to put ideas into writing?'},
    {'id': 'math', 'domain': 'Mathematics', 'intervention_domain': 'math',
     'text': 'Has the student needed extra help with recently taught number tasks?'},
]

INTAKE_OPTIONS = ['observed', 'not_observed', 'unsure']
DALI_FREQ_OPTIONS = ['never', 'sometimes', 'usually']
DALI_FREQ_SCORES = {'never': 0, 'sometimes': 1, 'usually': 2}

# Official NCERT PRASHAST Part-1 (63 items, Table 1 condition decoding).
PRASHAST_PART1_ITEMS = [
    # 1.1 - 1.3 Locomotor Disability
    _prashast_item('1.1', 'Locomotor Disability', 'This student has difficulty in walking or needs support to walk/climb stairs.'),
    _prashast_item('1.2', 'Locomotor Disability', 'This student has difficulty in moving/using any part of the body (for example hands for writing, eating, etc.).', 'writing'),
    _prashast_item('1.3', 'Locomotor Disability', 'This student has observable deformity such as missing any body parts, say for example hand/finger/leg.'),
    # 2.1 Leprosy Cured Person
    _prashast_item('2.1', 'Leprosy Cured Person', 'This student experiences numbness (feels nothing/lack of sensation) in hand/feet/leg/arm.'),
    # 3.1 - 3.3 Cerebral Palsy
    _prashast_item('3.1', 'Cerebral Palsy', 'This student has stiffness/floppiness in limbs and/or jerky movement in limbs/jerky walking pattern/involuntary movements.'),
    _prashast_item('3.2', 'Cerebral Palsy', 'This student has problems in self-help skills/defecating/washing/eating/holding and placing objects/cutting/pasting.'),
    _prashast_item('3.3', 'Cerebral Palsy', 'This student has slurred (unclear) speech or drooling.'),
    # 4.1 - 4.2 Dwarfism
    _prashast_item('4.1', 'Dwarfism', 'This student is significantly shorter for his/her age.'),
    _prashast_item('4.2', 'Dwarfism', 'This student has a disproportionately large head/bowed legs/short fingers/neck.'),
    # 5.1 - 5.2 Muscular Dystrophy
    _prashast_item('5.1', 'Muscular Dystrophy', 'This student falls frequently and has difficulty getting up from a lying or sitting position.'),
    _prashast_item('5.2', 'Muscular Dystrophy', 'This student always walks on his/her toes.'),
    # 6.1 Acid Attack Victims
    _prashast_item('6.1', 'Acid Attack Victims', 'This student is an acid attack survivor.'),
    # 7.1 Blindness
    _prashast_item('7.1', 'Blindness', 'This student is unable to see anything using both eyes.'),
    # 8.1 - 8.7 Low Vision
    _prashast_item('8.1', 'Low Vision', 'This student has difficulty in seeing in low lighting or feels the need to move towards the source of light.'),
    _prashast_item('8.2', 'Low Vision', 'This student blinks/rubs his/her eyes frequently or complains about burning sensation or itchiness in or around the eyes/frequent headache.'),
    _prashast_item('8.3', 'Low Vision', 'This student holds a book too far or too close while reading.'),
    _prashast_item('8.4', 'Low Vision', 'This student faces difficulties while reading such as misplaces the line or skips lines in between, omits words, adds words, moves head along the text.', 'reading'),
    _prashast_item('8.5', 'Low Vision', 'This student avoids engaging in activities requiring visual focus such as reading or colouring or writing/copying from blackboard or prefers to copy from peers.', 'writing'),
    _prashast_item('8.6', 'Low Vision', 'This student closes or covers one eye while reading or focusing on close objects.'),
    _prashast_item('8.7', 'Low Vision', 'This student has misaligned eyes (asymmetrical or squint).'),
    # 9.1 - 9.5 Hearing Impairment
    _prashast_item('9.1', 'Hearing Impairment', 'This student turns head to position ear in the direction of the speaker or purposefully watches the face of the speaker during a conversation.'),
    _prashast_item('9.2', 'Hearing Impairment', 'This student does not respond when addressed or called out.', 'attention'),
    _prashast_item('9.3', 'Hearing Impairment', 'This student uses an unusually loud voice while speaking or often mispronounces words.'),
    _prashast_item('9.4', 'Hearing Impairment', 'This student frequently asks for repetition during dictation or verbal instruction.', 'memory'),
    _prashast_item('9.5', 'Hearing Impairment', 'This student has problems in hearing environmental sounds such as the school bell, people calling or is not startled/surprised by loud noises.'),
    # 10.1 - 10.2 Speech and Language Disability
    _prashast_item('10.1', 'Speech and Language Disability', 'This student repeats words or parts of words or speaks in short, fragmented phrases.', 'social'),
    _prashast_item('10.2', 'Speech and Language Disability', 'This student stammers while speaking or speaks incoherently.', 'social'),
    # 11.1 - 11.4 Intellectual Disability
    _prashast_item('11.1', 'Intellectual Disability', 'This student has difficulty in communicating or socializing with others.', 'social'),
    _prashast_item('11.2', 'Intellectual Disability', 'This student is unable to do everyday tasks like finishing homework/following instructions/directions of the teacher or even using the washroom without help.', 'memory'),
    _prashast_item('11.3', 'Intellectual Disability', "This student's behaviour doesn't conform to the context (playground/classroom/home) or accepted social norms, for example, frequently walks out of class or interrupts.", 'social'),
    _prashast_item('11.4', 'Intellectual Disability', 'This student has difficulty in applying what is learnt successfully in one situation/context to another (e.g., solves pen/paper addition but not oral word problems).', 'math'),
    # 12.1 - 12.10 Specific Learning Disabilities
    _prashast_item('12.1', 'Specific Learning Disabilities', 'This student reads or writes slower than the average/expected speed.', 'reading'),
    _prashast_item('12.2', 'Specific Learning Disabilities', 'This student has bad handwriting that lacks clarity even after sufficient practice and exercises.', 'writing'),
    _prashast_item('12.3', 'Specific Learning Disabilities', 'This student has continuous difficulties in understanding the meaning of what is read.', 'reading'),
    _prashast_item('12.4', 'Specific Learning Disabilities', 'This student exhibits difficulty in recalling the spellings of learnt words/grammar/punctuation/organization, even after teaching multiple times.', 'writing'),
    _prashast_item('12.5', 'Specific Learning Disabilities', 'This student has a comparatively short attention span or is unable to concentrate on a task.', 'attention'),
    _prashast_item('12.6', 'Specific Learning Disabilities', 'This student has difficulty in organizing himself/herself to complete a task on time.', 'attention'),
    _prashast_item('12.7', 'Specific Learning Disabilities', 'This student lacks a sense of direction (left-right/up-down/front-back).', 'memory'),
    _prashast_item('12.8', 'Specific Learning Disabilities', 'This student reverses letters or symbols or words or numbers while writing (e.g., q/p, b/d, u/v, w/m) frequently.', 'writing'),
    _prashast_item('12.9', 'Specific Learning Disabilities', 'The errors committed by this student have a particular pattern or consistency.', 'reading'),
    _prashast_item('12.10', 'Specific Learning Disabilities', 'This student has difficulty in understanding mathematical symbols such as +, -, x, ÷.', 'math'),
    # 13.1 - 13.10 Autism Spectrum
    _prashast_item('13.1', 'Autism Spectrum', 'This student has difficulty in making eye contact or looking at the speaker.', 'social'),
    _prashast_item('13.2', 'Autism Spectrum', "This student echoes or repeats words (e.g., asked 'What is your name?' repeats 'What is your name?').", 'social'),
    _prashast_item('13.3', 'Autism Spectrum', 'This student has difficulty in interacting/making friends/playing with peer group/classmates.', 'social'),
    _prashast_item('13.4', 'Autism Spectrum', 'This student finds it difficult to deal with sudden changes in routine (e.g., change in teacher, classroom, timetable, seating).', 'social'),
    _prashast_item('13.5', 'Autism Spectrum', 'This student exhibits repetitive mannerisms like hand flapping, nodding head, finger movement, rocking body, and vocal repetitions.', 'social'),
    _prashast_item('13.6', 'Autism Spectrum', 'This student can count (for example 1-100) but is not able to give two pencils/three pens when asked.', 'math'),
    _prashast_item('13.7', 'Autism Spectrum', 'This student has difficulties in following group instructions and requires specific individual instructions by name.', 'attention'),
    _prashast_item('13.8', 'Autism Spectrum', 'During story telling sessions, this student always appears not to be interested while all others are listening keenly.', 'attention'),
    _prashast_item('13.9', 'Autism Spectrum', 'This student reverses pronouns or avoids using pronouns.', 'social'),
    _prashast_item('13.10', 'Autism Spectrum', 'This student can read fluently and repeat verbatim but is not able to narrate (orally/write) in his/her own words.', 'reading'),
    # 14.1 - 14.8 Mental Illness
    _prashast_item('14.1', 'Mental Illness', 'This student often appears sad or seems withdrawn or has severe mood swings or has trouble focusing/staying seated.', 'attention'),
    _prashast_item('14.2', 'Mental Illness', 'This student has an unexplained weight loss or weight gain.'),
    _prashast_item('14.3', 'Mental Illness', 'This student complains frequently about aches such as headaches and stomach-aches.'),
    _prashast_item('14.4', 'Mental Illness', 'This student often has suicidal thoughts or talk about attempting suicide or indulge in self-harm activities.', starred=True),
    _prashast_item('14.5', 'Mental Illness', 'This student appears to be involved in drugs or alcohol use.'),
    _prashast_item('14.6', 'Mental Illness', 'This student appears to be detached from reality and lives in an imaginary world (not make-believe play).'),
    _prashast_item('14.7', 'Mental Illness', 'This student appears to have intense feelings of fear without any specific reason.'),
    _prashast_item('14.8', 'Mental Illness', 'This student exhibits drastic changes in behaviour or personality, for example fighting frequently or expressing desire to hurt others.', starred=True),
    # 15.1 - 15.2 Multiple Sclerosis
    _prashast_item('15.1', 'Multiple Sclerosis', 'This student gets tremors (rhythmic contraction and relaxation of muscle).', starred=True),
    _prashast_item('15.2', 'Multiple Sclerosis', 'In comparison to other students, this student gets easily tired or fatigued.'),
    # 16.1 Haemophilia
    _prashast_item('16.1', 'Haemophilia', 'This student has unexplained and excessive bleeding from cuts/injuries or deep bruises or frequent nosebleeds without known cause.', starred=True),
    # 17.1 Thalassemia / Sickle Cell Disease
    _prashast_item('17.1', 'Thalassemia / Sickle Cell Disease', 'This student has swelling in abdomen/hands/feet or has frequent fever.'),
]

# Official NCERT PRASHAST Part-2 Validation Checklists (SLD, ASD, ID, Speech & Language)
PRASHAST_PART2_NEURO_ITEMS = [
    # Specific Learning Disabilities (Table 13, 10 items)
    _prashast_item('sld_1', 'Specific Learning Disabilities', 'Is this student comparatively slow in reading or writing?', 'reading'),
    _prashast_item('sld_2', 'Specific Learning Disabilities', 'Does this student have poor handwriting that lacks clarity even after sufficient practice and exercises?', 'writing'),
    _prashast_item('sld_3', 'Specific Learning Disabilities', 'Does this student face difficulty and struggle in remembering numbers, figures, i.e. dates, years or statistical facts?', 'math'),
    _prashast_item('sld_4', 'Specific Learning Disabilities', 'Does this student continuously have trouble in understanding the meaning of what is read?', 'reading'),
    _prashast_item('sld_5', 'Specific Learning Disabilities', 'Does this student face difficulty with spellings of simple words?', 'writing'),
    _prashast_item('sld_6', 'Specific Learning Disabilities', 'Does this student have difficulty with written expression (e.g., grammar, punctuation or organization) even after being taught several times?', 'writing', starred=True),
    _prashast_item('sld_7', 'Specific Learning Disabilities', 'Does this student have a short attention span or unable to concentrate on a task for half or one hour?', 'attention'),
    _prashast_item('sld_8', 'Specific Learning Disabilities', 'Does this student have difficulty in understanding the meaning of time and fail continually to complete assignments on time / organize?', 'memory'),
    _prashast_item('sld_9', 'Specific Learning Disabilities', 'Does this child display an inability to follow directions?', 'memory', starred=True),
    _prashast_item('sld_10', 'Specific Learning Disabilities', 'Does this student reverse letters or symbols while writing (e.g., q/p, b/d, u/v, w/m, +/x, ÷/-) frequently?', 'writing', starred=True),
    # Autism Spectrum Disorder (Table 14, 13 items)
    _prashast_item('asd_1', 'Autism Spectrum Disorder', 'Does this student have difficulty in making eye contact or looking at the speaker?', 'social', starred=True),
    _prashast_item('asd_2', 'Autism Spectrum Disorder', 'Does this student echo or repeat words instead of answering directly?', 'social'),
    _prashast_item('asd_3', 'Autism Spectrum Disorder', 'Does this student have difficulty in playing/interacting/making friends with peer group/classmates?', 'social'),
    _prashast_item('asd_4', 'Autism Spectrum Disorder', 'Does this student appear to be lost in his/her own world?', 'social'),
    _prashast_item('asd_5', 'Autism Spectrum Disorder', 'Does this student find it difficult to cope with sudden changes in routine (timetable, substitute teacher, classroom)?', 'social', starred=True),
    _prashast_item('asd_6', 'Autism Spectrum Disorder', 'Does this student exhibit repetitive mannerisms like hand flapping/nodding head/finger movement/rocking/vocal repetitions?', 'social'),
    _prashast_item('asd_7', 'Autism Spectrum Disorder', 'Does this student show poor awareness of how behaviours affect others, difficulty sharing, or waiting for turn?', 'social'),
    _prashast_item('asd_8', 'Autism Spectrum Disorder', 'Does this student have difficulty following group instructions and need specific individual instructions with details?', 'attention'),
    _prashast_item('asd_9', 'Autism Spectrum Disorder', 'Does this student speak with an abnormal tone or rhythm (sing-song, monotonous, or robot-like speech)?', 'social'),
    _prashast_item('asd_10', 'Autism Spectrum Disorder', 'Does this student have difficulty recognizing nonverbal cues (facial expressions, body postures, tone of voice)?', 'social'),
    _prashast_item('asd_11', 'Autism Spectrum Disorder', 'During storytelling sessions does this student appear not interested while all others are listening keenly?', 'attention', starred=True),
    _prashast_item('asd_12', 'Autism Spectrum Disorder', 'Does this student read fluently and repeat verbatim but is not able to narrate (orally/written) in his/her own words?', 'reading', starred=True),
    _prashast_item('asd_13', 'Autism Spectrum Disorder', 'Does this child reverse pronouns or avoid using pronouns?', 'social'),
    # Intellectual Disability (Table 12, 10 items)
    _prashast_item('id_1', 'Intellectual Disability', 'Does this student seem to be developing more slowly than other children of the same age?', 'memory'),
    _prashast_item('id_2', 'Intellectual Disability', 'Does this student have difficulty in communicating or socialising with others?', 'social'),
    _prashast_item('id_3', 'Intellectual Disability', 'Does this student have problems in remembering things?', 'memory'),
    _prashast_item('id_4', 'Intellectual Disability', 'In comparison to other students, does this student have an inability to connect actions with consequences (e.g. silent gestures)?', 'social', starred=True),
    _prashast_item('id_5', 'Intellectual Disability', 'Does this student have difficulty with problem-solving or logical thinking (e.g. adding, subtracting, multiplying, dividing)?', 'math'),
    _prashast_item('id_6', 'Intellectual Disability', 'Is this student unable to do everyday tasks like finishing homework, following directions, or using the washroom without help?', 'attention'),
    _prashast_item('id_7', 'Intellectual Disability', 'Is this student not able to express emotions and needs?', 'social'),
    _prashast_item('id_8', 'Intellectual Disability', 'Do you think this student has improper eye contact?', 'social'),
    _prashast_item('id_9', 'Intellectual Disability', 'Do you notice repetitive gestures like spinning on a spot or strict object arrangements causing anxiety?', 'social'),
    _prashast_item('id_10', 'Intellectual Disability', 'Does this student react to external changes or pain/temperature stimuli in an unexpected manner?', 'social'),
    # Speech and Language Disabilities (Table 11, 8 items)
    _prashast_item('sld_sp_1', 'Speech and Language Disability', 'Does this student repeat words or parts of words (echolalia)?', 'social'),
    _prashast_item('sld_sp_2', 'Speech and Language Disability', 'Does this student speak in short, fragmented phrases?', 'social'),
    _prashast_item('sld_sp_3', 'Speech and Language Disability', 'Does this student say words in the wrong order (e.g., "blue sky is")?', 'reading'),
    _prashast_item('sld_sp_4', 'Speech and Language Disability', 'Does this student struggle in the use of words or repeat words unnecessarily?', 'reading'),
    _prashast_item('sld_sp_5', 'Speech and Language Disability', 'Does this student have difficulty in imitating speech sounds (e.g., fails to repeat desired word)?', 'reading', starred=True),
    _prashast_item('sld_sp_6', 'Speech and Language Disability', 'Does this student speak unclearly so that sounds run into one another?', 'social', starred=True),
    _prashast_item('sld_sp_7', 'Speech and Language Disability', 'Does this student make repeated syntax/grammatical or semantic mistakes (e.g., "he push him")?', 'writing'),
    _prashast_item('sld_sp_8', 'Speech and Language Disability', 'Does this student use a limited level of vocabulary/speech?', 'reading'),
]

INSTRUMENTS: Dict[str, Dict[str, Any]] = {
    'prashast_part1': {
        'id': 'prashast_part1',
        'version': '1.0',
        'category': 'prashast',
        'title': 'PRASHAST Part-1 · School Preliminary Screening',
        'description': (
            'Official NCERT 63-item teacher checklist across all 21 RPwD disability conditions. '
            'Observe student for 2+ weeks before completing.'
        ),
        'instructions': (
            'Observe the student across academic, social, behavioural, and playground settings for at least 2 weeks. '
            'Mark items observed consistently.'
        ),
        'options': INTAKE_OPTIONS,
        'clinical': False,
        'requires_consent': False,
        'approval_status': 'official_public',
        'items': PRASHAST_PART1_ITEMS,
    },
    'prashast_part2_neuro': {
        'id': 'prashast_part2_neuro',
        'version': '1.0',
        'category': 'prashast',
        'title': 'PRASHAST Part-2 · SLD & Neurodevelopmental Validation',
        'description': (
            'Official NCERT Part-2 checklists for Specific Learning Disabilities, Autism Spectrum Disorder, '
            'Intellectual Disability, and Speech & Language Disability. Starred (*) items trigger urgent review.'
        ),
        'instructions': (
            'For special educators/counsellors validating Part-1 findings over 15+ days across settings. '
            'Obtain parent consent before referral.'
        ),
        'options': INTAKE_OPTIONS,
        'clinical': False,
        'requires_consent': True,
        'approval_status': 'official_public',
        'items': PRASHAST_PART2_NEURO_ITEMS,
    },
    'dali_jst_template': {
        'id': 'dali_jst_template',
        'version': 'template-1',
        'category': 'dali',
        'title': 'DALI Junior Screener Template (Classes 1–2)',
        'description': (
            'Structured 0–2 frequency template across the 5 NBRC JST domains. '
            'Requires authorized NBRC JST kit/cutoffs before clinical deployment.'
        ),
        'instructions': (
            'Rate behaviours observed over at least 3 months in the language of instruction '
            '(0 = Never, 1 = Sometimes, 2 = Usually).'
        ),
        'options': DALI_FREQ_OPTIONS,
        'grades': [1, 2],
        'clinical': False,
        'requires_consent': True,
        'approval_status': 'draft_template',
        'items': [
            {**_intake_item('sound_awareness', 'Sound Awareness', 'Teacher report', 'Difficulty distinguishing rhymes, syllables, or spoken sounds compared to classmates.'), 'intervention_domain': 'reading'},
            {**_intake_item('reading_writing', 'Reading & Writing', 'Teacher report', 'Difficulty recognizing letters, connecting letters to sounds, or writing simple words.'), 'intervention_domain': 'writing'},
            {**_intake_item('number_concepts', 'Number Concepts', 'Teacher report', 'Difficulty with counting, comparing quantities, or basic number concepts.'), 'intervention_domain': 'math'},
            {**_intake_item('communication', 'Communication', 'Teacher report', 'Difficulty understanding multi-step oral instructions or expressing ideas clearly.'), 'intervention_domain': 'social'},
            {**_intake_item('motor_behavior', 'Motor & Behavior', 'Teacher report', 'Difficulty with pencil grip, fine-motor coordination, or classroom attention.'), 'intervention_domain': 'attention'},
        ],
    },
    'dali_mst_template': {
        'id': 'dali_mst_template',
        'version': 'template-1',
        'category': 'dali',
        'title': 'DALI Middle Screener Template (Classes 3–5)',
        'description': (
            'Structured 0–2 frequency template across the 6 NBRC MST domains. '
            'Requires authorized NBRC MST kit/cutoffs before clinical deployment.'
        ),
        'instructions': (
            'Rate behaviours observed over at least 3 months in the language of instruction '
            '(0 = Never, 1 = Sometimes, 2 = Usually).'
        ),
        'options': DALI_FREQ_OPTIONS,
        'grades': [3, 4, 5],
        'clinical': False,
        'requires_consent': True,
        'approval_status': 'draft_template',
        'items': [
            {**_intake_item('reading', 'Reading', 'Teacher report', 'Slow/inaccurate oral reading, line skipping, or poor reading comprehension.'), 'intervention_domain': 'reading'},
            {**_intake_item('writing', 'Writing', 'Teacher report', 'Frequent spelling errors, letter/symbol reversals, or difficulty organizing written text.'), 'intervention_domain': 'writing'},
            {**_intake_item('mathematics', 'Mathematics', 'Teacher report', 'Difficulty with arithmetic operations, word problems, or sequencing steps.'), 'intervention_domain': 'math'},
            {**_intake_item('communication', 'Communication', 'Teacher report', 'Difficulty articulating ideas orally or following multi-step instructions.'), 'intervention_domain': 'social'},
            {**_intake_item('memory', 'Memory', 'Teacher report', 'Forgets recently taught facts, sequences, or multi-part classroom directions.'), 'intervention_domain': 'memory'},
            {**_intake_item('motor_behavior', 'Motor & Behavior', 'Teacher report', 'Slow psychomotor pacing, organization struggles, or distractibility.'), 'intervention_domain': 'attention'},
        ],
    },
    'nimhans_sld_template': {
        'id': 'nimhans_sld_template',
        'version': 'template-1',
        'category': 'nimhans',
        'title': 'NIMHANS SLD Subtest & 3-Grade Lag Record',
        'description': (
            'Structured intake and subtest lag calculator aligned with RPwD Act & Roopesh (2021) review. '
            'Requires authorized NIMHANS NSB manual and RCI-verified psychologist for formal certification.'
        ),
        'instructions': (
            'Verify IQ > 85 prerequisite, adequate schooling, and assessment in 1st language (medium of instruction). '
            'Record subtest grade-equivalents via the subtests endpoint.'
        ),
        'options': ['documented', 'not_documented', 'unsure'],
        'clinical': False,
        'requires_consent': True,
        'approval_status': 'draft_template',
        'items': [
            {**_intake_item('iq_above_85', 'IQ Prerequisite (>85)', 'Clinician check', 'Was average/above-average general intelligence (IQ > 85) documented?'), 'intervention_domain': None},
            {**_intake_item('adequate_schooling', 'Schooling Opportunity', 'Clinician check', 'Has adequate instructional opportunity & motivation been verified?'), 'intervention_domain': None},
            {**_intake_item('assessed_in_l1', 'First Language Assessment', 'Clinician check', 'Was assessment conducted in the child’s primary medium of instruction?'), 'intervention_domain': None},
            {**_intake_item('reading_lag_observed', 'Reading (Dyslexia)', 'Subtest check', 'Were reading fluency/error difficulties observed on graded passages?'), 'intervention_domain': 'reading'},
            {**_intake_item('spelling_writing_lag_observed', 'Spelling & Writing (Dysgraphia)', 'Subtest check', 'Were spelling/written expression difficulties observed?'), 'intervention_domain': 'writing'},
            {**_intake_item('arithmetic_lag_observed', 'Arithmetic (Dyscalculia)', 'Subtest check', 'Were arithmetic computation/problem-solving difficulties observed?'), 'intervention_domain': 'math'},
        ],
    },
    'demo_observation': {
        'id': 'demo_observation',
        'version': '1',
        'category': 'intake',
        'title': 'Classroom observations (demo)',
        'items': DEMO_ITEMS,
        'options': INTAKE_OPTIONS,
        'clinical': False,
        'requires_consent': False,
        'approval_status': 'demo',
        'description': 'Original demonstration questions. No validated score.',
    },
    'nimhans_assessment_record': {
        'id': 'nimhans_assessment_record',
        'version': '1',
        'category': 'nimhans',
        'title': 'NIMHANS assessment record',
        'description': 'Record whether assessment information was supplied by a qualified professional. This form does not administer or score the NIMHANS Index.',
        'items': [
            {'id': 'reading', 'domain': 'Reading', 'intervention_domain': 'reading', 'text': 'Was a professional assessment of reading documented?'},
            {'id': 'writing', 'domain': 'Writing', 'intervention_domain': 'writing', 'text': 'Was a professional assessment of writing documented?'},
            {'id': 'mathematics', 'domain': 'Mathematics', 'intervention_domain': 'math', 'text': 'Was a professional assessment of mathematics documented?'},
            {'id': 'language', 'domain': 'Language', 'intervention_domain': 'social', 'text': 'Was a professional assessment of language documented?'},
        ],
        'options': ['documented', 'not_documented', 'unsure'],
        'clinical': False,
        'requires_consent': False,
        'approval_status': 'demo',
    },
    'nimhans_referral_intake': {
        'id': 'nimhans_referral_intake',
        'version': '1',
        'category': 'nimhans',
        'title': 'NIMHANS referral intake',
        'description': 'Original preparation form for a possible NIMHANS referral. Collect child and teacher observations. This is not the NIMHANS screening tool.',
        'clinical': False,
        'requires_consent': False,
        'approval_status': 'demo',
        'options': INTAKE_OPTIONS,
        'instructions': 'Explain the purpose privately to the child. Record the child interview and teacher report separately.',
        'items': [
            {**_intake_item('child_reading', 'Reading', 'Child interview', 'Does the child report needing help to understand a passage they read?'), 'intervention_domain': 'reading'},
            {**_intake_item('child_writing', 'Writing', 'Child interview', 'Does the child report finding written assignments difficult?'), 'intervention_domain': 'writing'},
            {**_intake_item('child_math', 'Mathematics', 'Child interview', 'Does the child report needing help with classroom number tasks?'), 'intervention_domain': 'math'},
            {**_intake_item('teacher_reading', 'Reading', 'Teacher report', 'Has the teacher observed persistent difficulty reading familiar classroom text?'), 'intervention_domain': 'reading'},
            {**_intake_item('teacher_writing', 'Writing', 'Teacher report', 'Has the teacher observed difficulty expressing ideas in writing?'), 'intervention_domain': 'writing'},
            {**_intake_item('teacher_math', 'Mathematics', 'Teacher report', 'Has the teacher observed difficulty with previously taught number operations?'), 'intervention_domain': 'math'},
        ],
    },
    'dali_junior_preparation': {
        'id': 'dali_junior_preparation',
        'version': '1',
        'category': 'dali',
        'title': 'DALI Junior preparation · Classes 1–2',
        'description': 'Original teacher observation form for referral preparation. Requires the authorized JST for formal screening.',
        'clinical': False,
        'requires_consent': False,
        'approval_status': 'demo',
        'options': INTAKE_OPTIONS,
        'grades': [1, 2],
        'instructions': 'Record observations in the language of instruction. Consider the child’s learning opportunities.',
        'items': [
            {**_intake_item('sounds', 'Sound awareness', 'Teacher report', 'Does the student need extra support with spoken sound activities?'), 'intervention_domain': 'reading'},
            {**_intake_item('print', 'Reading and writing', 'Teacher report', 'Does the student need extra help with letters and familiar written words?'), 'intervention_domain': 'writing'},
            {**_intake_item('numbers', 'Number concepts', 'Teacher report', 'Does the student need extra support with recently taught number concepts?'), 'intervention_domain': 'math'},
        ],
    },
    'dali_middle_preparation': {
        'id': 'dali_middle_preparation',
        'version': '1',
        'category': 'dali',
        'title': 'DALI Middle preparation · Classes 3–5',
        'description': 'Original teacher observation form for referral preparation. Requires the authorized MST for formal screening.',
        'clinical': False,
        'requires_consent': False,
        'approval_status': 'demo',
        'options': INTAKE_OPTIONS,
        'grades': [3, 4, 5],
        'instructions': 'Record classroom observations in the language of instruction and consider prior teaching.',
        'items': [
            {**_intake_item('reading', 'Reading', 'Teacher report', 'Does the student need extra support to read classroom passages?'), 'intervention_domain': 'reading'},
            {**_intake_item('writing', 'Writing', 'Teacher report', 'Does the student need extra support to complete written classroom work?'), 'intervention_domain': 'writing'},
            {**_intake_item('math', 'Mathematics', 'Teacher report', 'Does the student need extra support with taught mathematical problems?'), 'intervention_domain': 'math'},
        ],
    },
}


def compute_score_summary(instrument_id: str, answers: Dict[str, str]) -> Dict[str, Any]:
    """Calculate structured domain counts, decoded conditions, starred alerts, and referral flags."""
    spec = INSTRUMENTS.get(instrument_id)
    if not spec:
        return {}

    items = spec['items']
    domain_counts: Dict[str, int] = {}
    intervention_domains: List[str] = []
    starred_triggered: List[str] = []

    if spec['options'] == DALI_FREQ_OPTIONS:
        total_score = 0
        max_score = len(items) * 2
        for item in items:
            ans = answers.get(item['id'])
            pts = DALI_FREQ_SCORES.get(ans, 0)
            total_score += pts
            if pts > 0:
                dom = item['domain']
                domain_counts[dom] = domain_counts.get(dom, 0) + pts
                idom = item.get('intervention_domain')
                if idom and idom not in intervention_domains:
                    intervention_domains.append(idom)

        referral_status = 'monitor' if total_score > 0 else 'none'
        return {
            'scoring_mode': 'dali_frequency_template',
            'total_score': total_score,
            'max_score': max_score,
            'domain_scores': domain_counts,
            'cutoff_status': 'pending_official_nbrc_manual',
            'recommended_domains': intervention_domains,
            'referral_status': referral_status,
            'summary_text': (
                f'Template score {total_score}/{max_score}. '
                'Official NBRC JST/MST cutoffs require authorized manual verification.'
            ),
        }

    positive_values = {'observed', 'documented'}
    for item in items:
        ans = answers.get(item['id'])
        if ans in positive_values:
            dom = item['domain']
            domain_counts[dom] = domain_counts.get(dom, 0) + 1
            idom = item.get('intervention_domain')
            if idom and idom not in intervention_domains:
                intervention_domains.append(idom)
            if item.get('starred'):
                starred_triggered.append(item['id'])

    sorted_conditions = [
        {'condition': k, 'observed_count': v}
        for k, v in sorted(domain_counts.items(), key=lambda kv: kv[1], reverse=True)
    ]

    if starred_triggered:
        referral_status = 'urgent_escalation'
    elif instrument_id == 'prashast_part1' and domain_counts:
        referral_status = 'part2_validation'
    elif domain_counts:
        referral_status = 'clinical_referral'
    else:
        referral_status = 'none'

    return {
        'scoring_mode': 'checklist_decoding',
        'observed_count': sum(domain_counts.values()),
        'suspected_conditions': sorted_conditions,
        'starred_items_triggered': starred_triggered,
        'urgent_escalation': bool(starred_triggered),
        'recommended_domains': intervention_domains,
        'referral_status': referral_status,
        'summary_text': (
            'Urgent attention: starred (*) priority indicators observed.'
            if starred_triggered
            else (
                f'{len(sorted_conditions)} concern area(s) decoded for follow-up.'
                if sorted_conditions
                else 'No concern areas observed in submitted responses.'
            )
        ),
    }


def evaluate_subtest_lag(
    enrolled_grade: Optional[int],
    equivalent_grade_level: Optional[int],
    error_count: Optional[int] = None,
    time_taken_seconds: Optional[int] = None,
    word_count: Optional[int] = None,
) -> Dict[str, Any]:
    """Compute NIMHANS-style grade discrepancy and processing speed indicators."""
    wpm: Optional[float] = None
    if word_count and time_taken_seconds and time_taken_seconds > 0:
        wpm = round((word_count / time_taken_seconds) * 60.0, 2)

    if enrolled_grade is None or equivalent_grade_level is None:
        return {'words_per_minute': wpm, 'lag_grades': None, 'flag_status': 'unscored'}

    lag = enrolled_grade - equivalent_grade_level
    if enrolled_grade <= 2 and lag >= 1:
        flag = 'at_risk_early_remediation'
    elif lag >= 3:
        flag = 'lag_3_grades'
    elif lag >= 2:
        flag = 'monitor_borderline'
    else:
        flag = 'adequate'

    return {
        'words_per_minute': wpm,
        'lag_grades': lag,
        'flag_status': flag,
    }
