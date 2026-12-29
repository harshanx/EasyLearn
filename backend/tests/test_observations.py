import unittest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool
from app.database import Base, get_db
from app.auth import get_current_active_user
from app.models import User, UserRole, Student
from app.api.observations import router
from app.services.screening_instruments import INSTRUMENTS


class ObservationTests(unittest.TestCase):
    def setUp(self):
        self.engine = create_engine('sqlite://', connect_args={'check_same_thread': False}, poolclass=StaticPool)
        Base.metadata.create_all(self.engine)
        self.db = sessionmaker(bind=self.engine)
        with self.db() as db:
            db.add_all([
                User(id=1, username='teacher', email='teacher@example.test', hashed_password='x', role=UserRole.TEACHER),
                User(id=2, username='admin', email='admin@example.test', hashed_password='x', role=UserRole.ADMIN),
                User(id=3, username='parent', email='parent@example.test', hashed_password='x', role=UserRole.PARENT),
                User(id=4, username='clinician', email='clin@example.test', hashed_password='x', role=UserRole.TEACHER),
                Student(id=1, student_id='S1', full_name='Test student', teacher_id=1, parent_id=3, grade='4'),
                Student(id=2, student_id='S2', full_name='Other student'),
                Student(id=3, student_id='S3', full_name='Sixth Grader', teacher_id=1, grade='6'),
            ])
            db.commit()
        self.user = User(id=1, role=UserRole.TEACHER)
        app = FastAPI()
        app.include_router(router)

        def database():
            with self.db() as db:
                yield db

        app.dependency_overrides[get_db] = database
        app.dependency_overrides[get_current_active_user] = lambda: self.user
        self.client = TestClient(app)

    def tearDown(self):
        self.client.close()
        self.engine.dispose()

    def test_draft_submit_review(self):
        self.assertEqual(self.client.post('/sessions', json={'student_id': 2}).status_code, 403)
        response = self.client.post('/sessions', json={'student_id': 1})
        self.assertEqual(response.status_code, 201)
        sid = response.json()['id']
        self.assertEqual(self.client.put(f'/sessions/{sid}', json={'answers': {}, 'submit': True}).status_code, 422)
        answers = {'reading': 'observed', 'writing': 'unsure', 'math': 'not_observed'}
        response = self.client.put(f'/sessions/{sid}', json={'answers': answers, 'submit': True})
        self.assertEqual(response.json()['status'], 'submitted')
        self.assertEqual(response.json()['observed_domains'], ['Reading'])
        self.assertEqual(self.client.post(f'/sessions/{sid}/review', json={'note': 'Review'}).status_code, 403)
        self.user = User(id=2, role=UserRole.ADMIN)
        response = self.client.post(f'/sessions/{sid}/review', json={'note': 'Refer for assessment'})
        self.assertEqual(response.json()['status'], 'reviewed')
        self.assertEqual(self.client.put(f'/sessions/{sid}', json={'answers': answers}).status_code, 403)

    def test_nimhans_record_uses_its_own_fields(self):
        specs = self.client.get('/instruments').json()
        spec = next(s for s in specs if s['id'] == 'nimhans_assessment_record')
        self.assertFalse(spec['clinical'])
        self.assertEqual(self.client.post('/sessions', json={
            'student_id': 1, 'instrument': 'unknown'
        }).status_code, 422)
        response = self.client.post('/sessions', json={
            'student_id': 1, 'instrument': spec['id'], 'answers': {'reading': 'documented'}
        })
        self.assertEqual(response.status_code, 201)
        sid = response.json()['id']
        self.assertEqual(self.client.put(f'/sessions/{sid}', json={
            'answers': {'reading': 'observed'}
        }).status_code, 422)
        self.assertEqual(self.client.put(f'/sessions/{sid}', json={
            'answers': {'reading': 'documented'}, 'submit': True
        }).status_code, 422)
        answers = {item['id']: 'unsure' for item in spec['items']}
        answers['reading'] = 'documented'
        result = self.client.put(f'/sessions/{sid}', json={'answers': answers, 'submit': True})
        self.assertEqual(result.json()['status'], 'submitted')
        self.assertEqual(result.json()['observed_domains'], ['Reading'])
        self.assertEqual(self.client.get('/sessions?student_id=2').status_code, 403)

    def test_preparation_forms_require_language_and_matching_grade(self):
        base = {'student_id': 1, 'instrument': 'dali_middle_preparation'}
        self.assertEqual(self.client.post('/sessions', json=base).status_code, 422)
        self.assertEqual(self.client.post('/sessions', json={
            **base, 'instrument': 'dali_junior_preparation', 'language': 'English'
        }).status_code, 422)
        result = self.client.post('/sessions', json={**base, 'language': 'Kannada'})
        self.assertEqual(result.status_code, 201)
        self.assertEqual(result.json()['language'], 'Kannada')
        self.assertEqual(result.json()['grade'], '4')
        self.assertEqual(self.client.post('/sessions', json={
            'student_id': 1, 'instrument': 'nimhans_referral_intake', 'language': 'English',
            'answers': {'child_reading': 'observed'}, 'submit': True
        }).status_code, 422)

    def test_prashast_part1_and_part2_consent_and_starred_escalation(self):
        part1_items = INSTRUMENTS['prashast_part1']['items']
        self.assertEqual(len(part1_items), 63)
        p1_answers = {item['id']: 'not_observed' for item in part1_items}
        p1_answers['12.1'] = 'observed'
        p1_answers['12.8'] = 'observed'

        res1 = self.client.post('/sessions', json={
            'student_id': 1,
            'instrument': 'prashast_part1',
            'language': 'English',
            'answers': p1_answers,
            'submit': True,
        })
        self.assertEqual(res1.status_code, 201)
        data1 = res1.json()
        self.assertEqual(data1['referral_status'], 'part2_validation')
        self.assertEqual(data1['score_summary']['suspected_conditions'][0]['condition'], 'Specific Learning Disabilities')
        self.assertIn('reading', data1['recommended_domains'])
        self.assertIn('writing', data1['recommended_domains'])

        # PRASHAST Part-2 requires guardian consent on submit
        part2_items = INSTRUMENTS['prashast_part2_neuro']['items']
        p2_answers = {item['id']: 'not_observed' for item in part2_items}
        p2_answers['sld_10'] = 'observed'  # Starred item (*)

        blocked = self.client.post('/sessions', json={
            'student_id': 1,
            'instrument': 'prashast_part2_neuro',
            'language': 'English',
            'answers': p2_answers,
            'submit': True,
        })
        self.assertEqual(blocked.status_code, 422)

        # Record parent consent, then submit
        self.user = User(id=3, role=UserRole.PARENT, full_name='Parent Name')
        consent = self.client.post('/consents', json={
            'student_id': 1,
            'consent_type': 'prashast_part2',
            'consent_status': 'granted',
        })
        self.assertEqual(consent.status_code, 201)

        self.user = User(id=1, role=UserRole.TEACHER)
        res2 = self.client.post('/sessions', json={
            'student_id': 1,
            'instrument': 'prashast_part2_neuro',
            'language': 'English',
            'answers': p2_answers,
            'submit': True,
        })
        self.assertEqual(res2.status_code, 201)
        data2 = res2.json()
        self.assertEqual(data2['referral_status'], 'urgent_escalation')
        self.assertTrue(data2['score_summary']['urgent_escalation'])
        self.assertIn('sld_10', data2['score_summary']['starred_items_triggered'])

        # Parent can read submitted sessions for their child
        self.user = User(id=3, role=UserRole.PARENT)
        parent_sessions = self.client.get('/sessions?student_id=1')
        self.assertEqual(parent_sessions.status_code, 200)
        self.assertEqual(len(parent_sessions.json()), 2)

    def test_dali_frequency_template_and_nimhans_3_grade_lag(self):
        # DALI MST 0-2 frequency scorer (Grade 4 student)
        mst_items = INSTRUMENTS['dali_mst_template']['items']
        mst_answers = {item['id']: 'sometimes' for item in mst_items}
        mst_answers['reading'] = 'usually'

        self.user = User(id=3, role=UserRole.PARENT, full_name='Parent Name')
        self.client.post('/consents', json={'student_id': 1, 'consent_status': 'granted'})
        self.user = User(id=1, role=UserRole.TEACHER)

        res_dali = self.client.post('/sessions', json={
            'student_id': 1,
            'instrument': 'dali_mst_template',
            'language': 'English',
            'answers': mst_answers,
            'submit': True,
        })
        self.assertEqual(res_dali.status_code, 201)
        self.assertEqual(res_dali.json()['score_summary']['total_score'], 7)
        self.assertEqual(res_dali.json()['score_summary']['cutoff_status'], 'pending_official_nbrc_manual')

        # NIMHANS 3-grade lag calculation on 6th grader performing at 3rd grade
        self.user = User(id=2, role=UserRole.ADMIN)
        self.client.post('/consents', json={'student_id': 3, 'consent_status': 'granted'})
        self.user = User(id=1, role=UserRole.TEACHER)

        nim_items = INSTRUMENTS['nimhans_sld_template']['items']
        nim_answers = {item['id']: 'documented' for item in nim_items}
        res_nim = self.client.post('/sessions', json={
            'student_id': 3,
            'instrument': 'nimhans_sld_template',
            'language': 'English',
            'answers': nim_answers,
            'submit': True,
        })
        self.assertEqual(res_nim.status_code, 201)
        sid = res_nim.json()['id']

        sub = self.client.post(f'/sessions/{sid}/subtests', json={
            'domain': 'reading',
            'subtest_name': 'Graded Passage Reading',
            'language_tested': 'English',
            'error_count': 9,
            'time_taken_seconds': 180,
            'word_count': 150,
            'equivalent_grade_level': 3,
            'error_tags': ['can_not_use_phonetic_cues', 'omits_words'],
        })
        self.assertEqual(sub.status_code, 201)
        sub_data = sub.json()
        self.assertEqual(sub_data['lag_grades'], 3)
        self.assertEqual(sub_data['flag_status'], 'lag_3_grades')
        self.assertAlmostEqual(sub_data['words_per_minute'], 50.0)
