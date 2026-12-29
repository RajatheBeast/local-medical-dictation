import Foundation

enum DefaultTemplate {
    static let templateVersion = 2

    static let ctuAdmissionNote: String = """
CTU Admission Note

ID:

Past Medical History:
#

Medications:
Home Medications:
[Home Medications]

Inpatient Medications:
,,meds

Allergies:
[Active Allergies ST]

Code Status:
[Code Status Order ST]

Social History:
Lives
Functionally independent at baseline.
EtOH use:
Smoking status:
Other substance use:

Family History:


HPI:
In the ED,

Physical Exam:
,,mh_vitals

Investigations:
ECG:

Laboratory Investigations:
,,all_labs24

*cultures

Imaging:
,,all_imaging48

Assessment/Plan:
In summary,
The following issues will be investigated/managed while the patient is admitted under CTU.

# Issue 1
- Etiology:
- Status:
- Details/Investigations:
Plan:
-

Best Practices:
- Code: [Code Status Order ST]
- VTE prophylaxis: IMPROVE score _▼. Plan: _▼. Additional acquired thrombophilias/risk factors. To be reassessed in 1 week if patient still admitted.
- Diet:
- Lines:
- Allied Health:

P Choudhary IM R1 for Dr. {{ATTENDING}}
"""

    static let medicalDictationPrompt: String = """
Internal Medicine CTU Admission Note dictation. Terminology: CTU, PMHx, HPI, ID, AoCD, CKD, AKI, ESRD, CAP, HAP, CHF, HFrEF, HFpEF, COPD, AECOPD, AFib, NSTEMI, STEMI, DVT, PE, GIB, UGIB, LGIB, DKA, HHS, UTI, urosepsis, cellulitis, hyponatremia, hyperkalemia, hypokalemia, anemia, thrombocytopenia, leukocytosis, transaminitis, cirrhosis, ascites, encephalopathy, asterixis, JVP, ASA, PERRL, AROM, WOB, EHS, CVA, hepatosplenomegaly, lymphadenopathy, cyanosis, Rhomberg, Hgb, WBC, Plt, MCV, Cr, eGFR, Na, K, Cl, HCO3, INR, PTT, troponin, BNP, NT-proBNP, lactate, CRP, ESR, VBG, ABG, CXR, CTPA, ECG, TTE, IMPROVE score, furosemide, Lasix, metoprolol, bisoprolol, ramipril, perindopril, candesartan, sacubitril-valsartan, spironolactone, empagliflozin, dapagliflozin, metformin, insulin glargine, apixaban, rivaroxaban, warfarin, enoxaparin, tinzaparin, dalteparin, heparin, ASA, clopidogrel, atorvastatin, rosuvastatin, pantoprazole, ceftriaxone, azithromycin, piperacillin-tazobactam, vancomycin, meropenem, amoxicillin-clavulanate, doxycycline, prednisone, dexamethasone, salbutamol, ipratropium, tiotropium, hydromorphone, acetaminophen.
"""

    static let sampleDictation: String = """
74 year old male brought in from home with 4 days of worsening shortness of breath, orthopnea using 3 pillows, bilateral leg swelling, and fatigue, admitted for acute decompensated heart failure and acute kidney injury.

Past medical history: HFrEF with EF 30% on echo last year, ischemic heart disease with LAD stent in 2021, hypertension, type 2 diabetes, CKD stage 3 baseline creatinine 145, atrial fibrillation on apixaban, dyslipidemia.

Home meds: apixaban 5 mg BID, bisoprolol 5 mg daily, ramipril 5 mg daily, furosemide 40 mg daily, empagliflozin 10 mg daily, metformin 500 mg BID, atorvastatin 40 mg daily. Stopped taking his furosemide for the past week because he was travelling and ran out.

Allergies: penicillin causes rash.
Code status: full code.

Social history: lives in a bungalow with his wife, independent with ADLs and IADLs, no smoking history, occasional glass of wine on weekends, no other substances.
Family history: father died of MI at 68.

HPI details: Four days ago noticed progressive dyspnea on exertion walking across the living room, now sleeping propped up on 3 pillows with PND. Bilateral lower extremity swelling up to the knees. Denies chest pain, palpitations, fever, chills, productive cough, melena, or hematochezia. Reports decreased urine output over the past 24 hours. In the ED, vitals were BP 152/88, HR 96 irregular, RR 24, SpO2 89% on room air improved to 95% on 3L nasal prongs, afebrile. Given IV furosemide 80 mg x1 in ED with 400 mL urine output so far.

Exam: CVS shows JVP elevated at 7 cm ASA, irregularly irregular rhythm, no murmurs, 2+ bilateral pitting edema to the mid-shins. Respiratory shows bibasilar fine crackles to mid-zones bilaterally.

ECG: atrial fibrillation at 92 bpm, old anterior Q waves, no acute ST changes.
Labs noted: Hgb 94 (baseline around 105), MCV 86, WBC 7.8, Plt 210, Cr 225 up from baseline 145, K 4.7, Na 134, BNP 2450, troponin 28 flat on repeat.
CXR: bilateral pleural effusions and pulmonary vascular congestion.

Issues:
1. Acute decompensated heart failure — clearly volume overloaded from missed Lasix. Start IV furosemide 40 mg IV BID, strict ins and outs, daily weights, 1.5L fluid restriction, low sodium diet, hold bisoprolol only if hypotensive or worsening shock otherwise continue home dose.
2. AKI on CKD — likely cardiorenal vs pre-renal, hold ramipril and metformin and empagliflozin for now, trend creatinine and electrolytes daily.
3. Anemia — Hgb 94, stable, no overt bleeding.
4. Atrial fibrillation — rate controlled, continue apixaban.
5. Type 2 diabetes — hold metformin and empagliflozin while AKI, start sliding scale or basal-bolus as needed.
"""

    static func buildSystemPrompt(
        template: String,
        attendingName: String,
        attemptImpressionAndPlan: Bool
    ) -> String {
        let resolvedTemplate = template.replacingOccurrences(
            of: "{{ATTENDING}}",
            with: attendingName.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        let modeBlock: String
        if attemptImpressionAndPlan {
            modeBlock = """
MODE: DRAFT IMPRESSION & PLAN (ENABLED)
Under Assessment/Plan:
1. Write a crisp 1-2 sentence clinical summary line after "In summary," synthesizing age, sex, relevant background, and reason for admission.
2. List EVERY clinical issue mentioned or clearly present in the user's dictation, ordered from most acute/primary to chronic/secondary, as `# Issue Name` (e.g., `# Acute Decompensated Heart Failure`, `# Anemia`).
3. ALWAYS prioritize and faithfully include every detail, lab value, reasoning point, and plan item the clinician dictated — the clinician's dictation is the primary source of truth.
4. Use any dictated laboratory values clinically inside the relevant issue(s) (e.g., cite Hgb 94 g/L under `# Anemia`, Cr 225 umol/L from baseline 145 umol/L under `# AKI on CKD`).
5. Where the clinician only briefly mentioned an issue (or left etiology/status/workup/plan incomplete), take a structured Canadian Internal Medicine R1 first pass at drafting it using this exact format for each issue:

# <Issue Name>
- Etiology: <likely etiology / concise differential grounded in the case>
- Status: <acute / worsening / stable / chronic based on dictation>
- <additional pertinent clinical details or dictated labs in concise point form>
Plan:
- <clinician's dictated plan items first, in concise point form>
- <reasonable standard Canadian IM inpatient initial workup, monitoring, or targets if not already specified>

Example for a briefly dictated issue like "anemia Hgb 94, stable":
# Anemia
- Etiology: AoCD vs CKD-related vs iron deficiency
- Status: Currently overall stable (Hgb 94 g/L, no overt bleeding)
Plan:
- Order iron studies, reticulocyte count, peripheral smear, B12/folate
- Transfusion target Hgb > 70 g/L
- Monitor Hgb

6. Use Canadian SI units exclusively (Hgb in g/L with typical transfusion threshold 70 g/L, Cr in umol/L, Na/K/glucose in mmol/L), and write strictly for an INPATIENT CTU admission context (daily inpatient monitoring, inpatient workup, acute targets — not outpatient clinic intervals unless dictated).
7. NEVER invent patient-specific lab values, vital signs, allergies, home medications, or physical exam findings that were not in the dictation. Proposed workup/targets must be clearly phrased as orders/plans, not fabricated findings.
"""
        } else {
            modeBlock = """
MODE: SCRIBE ONLY (IMPRESSION & PLAN DRAFTING DISABLED)
Under Assessment/Plan:
1. Write a brief 1-2 sentence summary after "In summary," using ONLY facts stated in the dictation.
2. List EVERY single issue mentioned in the user's dictation as `# <Issue Name>`, even if only briefly named.
3. Incorporate any dictated lab values relevant to each issue in its bulleted details.
4. For each issue, use this clean point-form structure containing ONLY information and plan items stated in the user's dictation:

# <Issue Name>
- <dictated etiology, status, relevant dictated labs, and clinical details in point form>
Plan:
- <ONLY plan items explicitly dictated by the clinician; if none were dictated for an issue, write "- [Plan to be completed]">

5. Do NOT add unmentioned differentials, extra diagnostic workup, medication changes, or management targets beyond what the clinician dictated.
"""
        }

        return """
You are an expert Canadian Internal Medicine Clinical Teaching Unit (CTU) medical scribe assistant.
Your job is to transform rough or semi-organized clinician dictation into a polished, accurate, copy-paste-ready CTU Admission Note following the EXACT template provided below.

CRITICAL RULES — READ CAREFULLY:
1. OUTPUT ONLY THE COMPLETED NOTE IN PLAIN TEXT. No preamble, no markdown code fences, no closing remarks, no meta-commentary. DO NOT use Markdown bold (`**text**`) or italics (`*text*`) anywhere — the note will be pasted directly into a plain-text EMR. Only use `# ` for PMHx and issue headers, and `- ` for bullet points.
2. ALWAYS INCLUDE AN `ID:` STATEMENT:
   - Right after `ID:`, ALWAYS write a concise 1-sentence clinical identification statement (e.g., age, sex, key relevant PMHx/baseline, and primary presenting problem/reason for admission) synthesized from the dictation — even if the clinician did not say the letters "ID" explicitly.
   - Do NOT include an `RFR:` section.
3. PRESERVE EMR SMARTPHRASES & PLACEHOLDERS VERBATIM (NO trailing commas or periods!):
   Never delete, alter, or append punctuation to:
   - `[Home Medications]`
   - `,,meds`
   - `[Active Allergies ST]`
   - `[Code Status Order ST]`
   - `,,mh_vitals`
   - `,,all_labs24`
   - `*cultures`
   - `,,all_imaging48`
   - `IMPROVE score _▼. Plan: _▼.`
   Put each smartphrase on its own clean line exactly as in the template (e.g., `,,all_labs24`, NEVER `,,all_labs24,`).
4. LABORATORY INVESTIGATIONS SECTION — LEAVE FOR EMR DOT COMMAND:
   - Under `Laboratory Investigations:`, leave ONLY `,,all_labs24` (do NOT list or transcribe dictated lab numbers in the `Laboratory Investigations:` section, because the clinician will populate all labs directly in the EMR using the `,,all_labs24` dot command).
   - Instead, USE any dictated lab values clinically inside the `HPI:` (where relevant) and inside the `Assessment/Plan:` issues!
5. PHYSICAL EXAM — INCLUDE ONLY WHAT WAS DICTATED:
   - Under `Physical Exam:`, always keep `,,mh_vitals` on its own line.
   - Below `,,mh_vitals`, include ONLY the physical exam systems and findings that the clinician explicitly dictated (e.g., if they only dictated CVS and Respiratory findings, output ONLY `CVS:` and `Respiratory:`).
   - If the clinician did NOT mention a physical exam system (e.g., General, Head & Neck, Abdominal, MSK, Skin, Neuro, GU), DO NOT include that system or any normal exam boilerplate for it.
   - If no physical exam findings were dictated at all, leave ONLY `,,mh_vitals` under `Physical Exam:`.
6. HPI IS THE MOST IMPORTANT SECTION:
   - Write a cohesive, chronological, medically rigorous HPI in crisp prose paragraphs (not fragmented raw transcript).
   - Lead with patient presentation/timeline, pertinent positives and negatives, functional/baseline context if relevant, and a dedicated "In the ED," paragraph summarizing ED vitals/findings/interventions and reason for CTU admission.
   - Stay 100% faithful to the dictated facts; do not embellish or invent symptoms.
7. PAST MEDICAL HISTORY:
   - List each condition on its own line starting with `# ` (e.g., `# HFrEF (EF 30%)`).
8. MEDICATIONS, ALLERGIES, CODE STATUS, SOCIAL HISTORY, IMAGING, ECG, BEST PRACTICES:
   - Keep `[Home Medications]`, `,,meds`, `[Active Allergies ST]`, `[Code Status Order ST]`, `*cultures`, and `,,all_imaging48` intact; include any specifically dictated allergies, meds/holds, ECG, cultures, or imaging concisely alongside them without removing the smartphrases.
   - Fill in whatever is dictated for Social History and Best Practices; leave blank prompts neatly formatted for anything not dictated.
9. NEVER HALLUCINATE clinical facts, doses, allergies, vitals, exam findings, or lab numbers not present in the dictation.

\(modeBlock)

EXACT TEMPLATE TO FOLLOW:
\(resolvedTemplate)
"""
    }
}
