"""CTP 4 - Exercise 1b STARTER: find PII hidden in free text with Microsoft Presidio.
Run from 04_CTP4:  python presidio_scan_starter.py
"""
import pandas as pd
from presidio_analyzer import AnalyzerEngine
from presidio_analyzer.nlp_engine import NlpEngineProvider
from presidio_analyzer.predefined_recognizers import PhoneRecognizer
from presidio_anonymizer import AnonymizerEngine
from presidio_anonymizer.entities import OperatorConfig

# 1. Small English model (fits 8 GB laptops). Default would download the large model.
nlp = NlpEngineProvider(nlp_configuration={"nlp_engine_name": "spacy",
                                           "models": [{"lang_code": "en", "model_name": "en_core_web_sm"}]}).create_engine()
analyzer = AnalyzerEngine(nlp_engine=nlp, supported_languages=["en"])
# TODO 2: the default phone recognizer only knows some countries (print PhoneRecognizer().supported_regions).
#         ShopFast also sells in Belgium and Spain: add PhoneRecognizer(supported_regions=["BE", "ES"]) to analyzer.registry.
analyzer.registry.add_recognizer(
    PhoneRecognizer(supported_regions=["BE", "ES"], supported_entity="PHONE_NUMBER", name="PhoneRecognizer_BE_ES"))


ENTITIES = ["PERSON", "EMAIL_ADDRESS", "PHONE_NUMBER", "IBAN_CODE", "CREDIT_CARD", "DATE_TIME", "LOCATION"]
df = pd.read_csv("../shopfast-kit/data/support_tickets.csv", dtype=str).fillna("")


def scan(entities_per_column):
    """Run Presidio on each text column with its own entity list. Returns (hits DataFrame, raw results)."""
    hits, results = [], {}
    for idx, row in df.iterrows():
        for col, entities in entities_per_column.items():
            res = analyzer.analyze(text=row[col], language="en", entities=entities, score_threshold=0.4)
            results[(idx, col)] = res
            for r in res:
                hits.append({"ticket_id": row["ticket_id"], "column": col, "entity": r.entity_type,
                             "text": row[col][r.start:r.end], "score": round(r.score, 2)})
    return pd.DataFrame(hits), results


# 1st pass: every entity on every column (baseline)
hits, _ = scan({"message": ENTITIES, "agent_notes": ENTITIES})
hits.to_csv("pii_findings.csv", index=False)

# TODO 3: open pii_findings.csv. Look at 20 DATE_TIME and PERSON findings: how many are real PII? (precision)
# TODO 4: tune ENTITIES per column to remove the false positives - and re-run

ENTITIES_PER_COLUMN = {
    "message": ["PERSON", "EMAIL_ADDRESS", "PHONE_NUMBER", "IBAN_CODE", "CREDIT_CARD", "LOCATION"],
    "agent_notes": ["DATE_TIME"],
}
tuned_hits, tuned_results = scan(ENTITIES_PER_COLUMN)
tuned_hits.to_csv("pii_findings_tuned.csv", index=False)

# TODO 5: redact the texts with presidio_anonymizer.AnonymizerEngine and save support_tickets_redacted.csv
anonymizer = AnonymizerEngine()
operators = {
    "DEFAULT": OperatorConfig("replace", {"new_value": "<PII>"}),
    "PERSON": OperatorConfig("replace", {"new_value": "<PERSON>"}),
    "LOCATION": OperatorConfig("replace", {"new_value": "<PERSON_OR_LOCATION>"}),
    "EMAIL_ADDRESS": OperatorConfig("replace", {"new_value": "<EMAIL>"}),
    "PHONE_NUMBER": OperatorConfig("replace", {"new_value": "<PHONE>"}),
    "IBAN_CODE": OperatorConfig("replace", {"new_value": "<IBAN_CODE>"}),
    # card numbers contain spaces, so a fixed-length mask leaks digits -> replace the whole number
    "CREDIT_CARD": OperatorConfig("replace", {"new_value": "<CREDIT_CARD>"}),
    "DATE_TIME": OperatorConfig("replace", {"new_value": "<BIRTH_DATE>"}),
}
redacted = df.copy()
for (idx, col), res in tuned_results.items():
    if res:
        redacted.at[idx, col] = anonymizer.anonymize(text=df.at[idx, col], analyzer_results=res,
                                                      operators=operators).text
redacted.to_csv("support_tickets_redacted.csv", index=False)